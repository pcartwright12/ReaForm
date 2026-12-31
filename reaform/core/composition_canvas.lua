-- Musical palette/canvas projection over the composition DAG. Clips are distinct
-- realizations, so repeating a source never duplicates graph edges or identities.
local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Validation = require("reaform.utils.validation")
local Graph = require("reaform.core.composition_graph")
local Material = require("reaform.core.material")
local Ids = require("reaform.core.ids")
local Settings = require("reaform.core.transformation_settings")
local Canvas = {}
Canvas.categories = { "phrases", "harmony", "rhythm", "sections" }
local function fail(message) return Data.fail("canvas.invalid", message) end
local function find(values, id) for _, value in ipairs(values or {}) do if value.id == id then return value end end end
local function named(value) return type(value) == "string" and value:match("%S") ~= nil end
local function category(value) for _, name in ipairs(Canvas.categories) do if value == name then return true end end end
local function append_node(state, label, kind, phase, role, level)
    local id = Ids.generate(role)
    local node = { id = id, label = label, phase = phase, canvas_role = role, operation = { kind = kind }, musical = { level = level } }
    state.graph.nodes[#state.graph.nodes + 1] = node
    return node
end
local function append_edge(state, from, to, order)
    local edge = { id = Ids.generate("edge"), from = from, to = to, mode = "auto", order = order }
    state.graph.edges[#state.graph.edges + 1] = edge; return edge
end
local function normalize_order(graph, row_id)
    for index, edge in ipairs(Graph.inputs(graph, row_id)) do edge.order = index end
end
function Canvas.default(state)
    if state.sketchbook then return Data.copy(state.sketchbook) end
    local palette, pages = { id = "materials", label = "Materials", node_ids = {} }, {}
    for _, node in ipairs(state.graph.nodes) do
        if node.operation.kind == "source" then palette.node_ids[#palette.node_ids + 1] = node.id end
        if node.operation.kind == "sequence" and node.canvas_role ~= "clip" then
            pages[#pages + 1] = { id = node.id, label = node.label, category = (node.musical or {}).level == "section" and "sections" or "phrases",
                output_id = node.id, row_ids = { node.id } }
        end
    end
    return { palettes = { palette }, pages = pages }
end
function Canvas.validate(book, graph)
    if book == nil then return Result.ok(true) end
    if type(book) ~= "table" or not Validation.is_array(book.palettes) or not Validation.is_array(book.pages) or #book.palettes == 0 then
        return fail("A sketchbook needs palette and canvas tab arrays and at least one palette.")
    end
    local seen, rows, outputs = {}, {}, {}
    for _, palette in ipairs(book.palettes) do
        if type(palette) ~= "table" or not named(palette.id) or seen[palette.id] or not named(palette.label) or not Validation.is_array(palette.node_ids) then return fail("Invalid palette tab.") end
        seen[palette.id] = true
        local members = {}
        for _, id in ipairs(palette.node_ids) do
            if not Graph.node(graph, id) or members[id] then return fail("Palette material is missing or duplicated.") end
            members[id] = true
        end
    end
    for _, page in ipairs(book.pages) do
        if type(page) ~= "table" or not named(page.id) or seen[page.id] or not named(page.label) or not category(page.category)
            or not Validation.is_array(page.row_ids) or #page.row_ids == 0 then return fail("Invalid canvas tab.") end
        seen[page.id] = true
        local output = Graph.node(graph, page.output_id)
        if not output or outputs[output.id] or (output.operation.kind ~= "parallel" and output.operation.kind ~= "sequence") then return fail("Canvas output is missing or shared by two tabs.") end
        outputs[output.id] = true
        if output.operation.kind == "sequence" and (#page.row_ids ~= 1 or page.row_ids[1] ~= output.id) then return fail("Legacy canvas output must be its only row.") end
        for _, id in ipairs(page.row_ids) do
            local row = Graph.node(graph, id)
            if not row or row.operation.kind ~= "sequence" or rows[id] then return fail("Canvas rows must be distinct ordered sequences.") end
            rows[id] = true
            if output.operation.kind == "parallel" then
                local connected = false
                for _, edge in ipairs(Graph.inputs(graph, output.id)) do if edge.from == id then connected = true end end
                if not connected then return fail("A canvas row must feed its canvas output.") end
            end
        end
        if output.operation.kind == "parallel" then
            local owned = {}; for _, id in ipairs(page.row_ids) do owned[id] = true end
            for _, edge in ipairs(Graph.inputs(graph, output.id)) do if not owned[edge.from] then return fail("Every canvas voice must have a visible row.") end end
        end
    end
    if book.flow_id then
        local flow = Graph.node(graph, book.flow_id)
        if not flow or flow.operation.kind ~= "sequence" or rows[flow.id] or outputs[flow.id] then return fail("Piece flow must have its own ordered sequence.") end
    end
    return Result.ok(true)
end
local function row_in(book, id)
    if book.flow_id == id then return true end
    for _, page in ipairs(book.pages) do for _, row in ipairs(page.row_ids) do if row == id then return true end end end
    return false
end
function Canvas.plan(original, command)
    local safe = Data.check(command); if not safe.ok then return safe end
    if type(command) ~= "table" then return fail("Choose a canvas action.") end
    local state, changes = Data.copy(original), {}
    local book = Canvas.default(state); state.sketchbook = book
    local selected, selected_page, selected_palette
    local changed_graph = true
    local page = command.page_id and find(book.pages, command.page_id)
    if command.kind == "add_palette" then
        if not named(command.label) then return fail("Name the palette tab.") end
        local palette = { id = Ids.generate("palette"), label = command.label, node_ids = {} }
        book.palettes[#book.palettes + 1] = palette; selected_palette = palette.id; changed_graph = false
    elseif command.kind == "rename_palette" then
        local palette = find(book.palettes, command.palette_id)
        if not palette or not named(command.label) then return fail("Choose a palette and a name.") end
        palette.label = command.label; changed_graph = false
    elseif command.kind == "add_source" then
        local palette = find(book.palettes, command.palette_id or book.palettes[1].id)
        if not palette or not named(command.label) then return fail("Choose a palette and name the material.") end
        local node = append_node(state, command.label, "source", "materials", "material", command.level or "motif")
        local checked = Material.validate(command.material or { id = node.id, duration = 4, events = {} }); if not checked.ok then return checked end
        checked.data.id = node.id; state.sources[node.id] = checked.data
        palette.node_ids[#palette.node_ids + 1] = node.id
        selected, selected_palette = node.id, palette.id
    elseif command.kind == "file_material" then
        local palette = find(book.palettes, command.palette_id)
        if not palette or not Graph.node(state.graph, command.node_id) then return fail("Choose material and a palette tab.") end
        local exists = false; for _, id in ipairs(palette.node_ids) do if id == command.node_id then exists = true end end
        if not exists then palette.node_ids[#palette.node_ids + 1] = command.node_id end
        changed_graph = false; selected_palette = palette.id
    elseif command.kind == "add_page" then
        if not named(command.label) or not category(command.category) then return fail("Name the canvas and choose its musical category.") end
        local level = ({ sections = "section", phrases = "phrase", harmony = "harmonic field", rhythm = "rhythm" })[command.category]
        local output = append_node(state, command.label, "parallel", "development", "canvas", level)
        local row = append_node(state, "Melody", "sequence", "development", "row", "phrase")
        append_edge(state, row.id, output.id, 1)
        page = { id = Ids.generate("canvas"), label = command.label, category = command.category, output_id = output.id, row_ids = { row.id } }
        book.pages[#book.pages + 1] = page
        selected, selected_page = row.id, page.id
    elseif command.kind == "add_row" then
        if not page or not named(command.label) then return fail("Choose a canvas tab and name its musical row.") end
        local output = Graph.node(state.graph, page.output_id)
        if output.operation.kind ~= "parallel" then
            local grouped = append_node(state, page.label, "parallel", output.phase, "canvas", "phrase")
            for _, edge in ipairs(state.graph.edges) do if edge.from == output.id and edge.mode ~= "pinned" then edge.from = grouped.id end end
            append_edge(state, output.id, grouped.id, 1); page.output_id = grouped.id
        end
        local row = append_node(state, command.label, "sequence", "development", "row", "phrase")
        page.row_ids[#page.row_ids + 1] = row.id; append_edge(state, row.id, page.output_id, #page.row_ids)
        selected, selected_page = row.id, page.id
    elseif command.kind == "rename_page" or command.kind == "rename_row" then
        if not named(command.label) then return fail("Enter a musical name.") end
        if command.kind == "rename_page" then
            if not page then return fail("Choose a canvas tab.") end
            page.label = command.label; selected = page.output_id; selected_page = page.id
        else
            if not row_in(book, command.row_id) then return fail("Choose a musical row.") end
            selected = command.row_id
        end
        Graph.node(state.graph, selected).label = command.label
    elseif command.kind == "create_flow" then
        if book.flow_id then return fail("The piece already has a section flow.") end
        local flow = append_node(state, command.label or "Piece", "sequence", "arrangement", "flow", "piece")
        book.flow_id, selected = flow.id, flow.id
    elseif command.kind == "place" or command.kind == "duplicate" then
        if not row_in(book, command.row_id) then return fail("Choose a canvas row or the piece flow.") end
        local source = Graph.node(state.graph, command.source_id)
        if not source then return fail("Choose material from the palette or another canvas.") end
        local clip = append_node(state, command.label or source.label, "relation", "development", "clip", (source.musical or {}).level or "motif")
        if command.kind == "duplicate" and source.canvas_role == "clip" then
            clip.operation = Data.copy(source.operation)
            local incoming = Graph.inputs(state.graph, source.id)[1]
            local edge = append_edge(state, incoming.from, clip.id)
            edge.mode, edge.revision_id = incoming.mode, incoming.revision_id
        else
            local reference = append_edge(state, source.id, clip.id)
            if command.kind == "duplicate" then
                for _, edge in ipairs(Graph.inputs(state.graph, command.row_id)) do
                    if edge.from == source.id then reference.mode, reference.revision_id = edge.mode, edge.revision_id; break end
                end
            end
        end
        normalize_order(state.graph, command.row_id)
        local inputs = Graph.inputs(state.graph, command.row_id)
        local position = command.index or #inputs + 1
        if type(position) ~= "number" or position % 1 ~= 0 or position < 1 or position > #inputs + 1 then return fail("Invalid clip position.") end
        for _, edge in ipairs(inputs) do if edge.order >= position then edge.order = edge.order + 1 end end
        append_edge(state, clip.id, command.row_id, position); selected = clip.id
    elseif command.kind == "move" or command.kind == "remove" then
        if not row_in(book, command.row_id) or not row_in(book, command.from_row_id or command.row_id) then return fail("Choose musical rows.") end
        local old_row, edge = command.from_row_id or command.row_id
        for _, candidate in ipairs(Graph.inputs(state.graph, old_row)) do if candidate.from == command.clip_id then edge = candidate; break end end
        if not edge then return fail("This clip is no longer in the row.") end
        if command.kind == "remove" then
            for index = #state.graph.edges, 1, -1 do if state.graph.edges[index].id == edge.id then table.remove(state.graph.edges, index) end end
            local node = Graph.node(state.graph, command.clip_id)
            if node.canvas_role == "clip" then
                for _, other in ipairs(state.graph.edges) do if other.from == node.id then return fail("This clip is referenced elsewhere. Remove those references first.") end end
                for index = #state.graph.edges, 1, -1 do if state.graph.edges[index].to == node.id then table.remove(state.graph.edges, index) end end
                for index = #state.graph.nodes, 1, -1 do if state.graph.nodes[index].id == node.id then table.remove(state.graph.nodes, index) end end
                for _, palette in ipairs(book.palettes) do for index = #palette.node_ids, 1, -1 do if palette.node_ids[index] == node.id then table.remove(palette.node_ids, index) end end end
            end
            selected = old_row
        else
            normalize_order(state.graph, command.row_id)
            local targets = Graph.inputs(state.graph, command.row_id)
            local position = command.index or #targets + 1
            if type(position) ~= "number" or position % 1 ~= 0 or position < 1 or position > #targets + 1 then return fail("Invalid clip position.") end
            local ordered = {}
            for index, item in ipairs(targets) do
                if index == position then ordered[#ordered + 1] = edge end
                if item ~= edge then ordered[#ordered + 1] = item end
            end
            if position == #targets + 1 then ordered[#ordered + 1] = edge end
            edge.to = command.row_id
            for index, item in ipairs(ordered) do item.order = index end
            selected = edge.from
        end
        normalize_order(state.graph, old_row); if old_row ~= command.row_id then normalize_order(state.graph, command.row_id) end
    elseif command.kind == "transform" then
        if not row_in(book, command.row_id) then return fail("Choose a musical row.") end
        local row_edge
        for _, edge in ipairs(Graph.inputs(state.graph, command.row_id)) do if edge.from == command.clip_id then row_edge = edge; break end end
        if not row_edge then return fail("Select a clip in this row.") end
        local clip = Graph.node(state.graph, command.clip_id)
        if clip.canvas_role ~= "clip" then
            local source_id = clip.id
            clip = append_node(state, clip.label, "relation", "development", "clip", (clip.musical or {}).level or "motif")
            local reference = append_edge(state, source_id, clip.id)
            reference.mode, reference.revision_id = row_edge.mode, row_edge.revision_id
            row_edge.from, row_edge.mode, row_edge.revision_id = clip.id, "auto", nil
        end
        local operation = Data.copy(command.operation)
        if type(operation) ~= "table" or operation.kind ~= "relation" then return fail("Clip edits require a musical variation recipe.") end
        clip.operation = operation
        if command.label ~= nil then if not named(command.label) then return fail("Name the clip.") end; clip.label = command.label end
        selected = clip.id
    else return fail("Unknown canvas action.") end
    local validated = Graph.validate(state.graph); if not validated.ok then return validated end
    local layout = Canvas.validate(book, state.graph); if not layout.ok then return layout end
    if changed_graph then
        local sources = {}; for id, material in pairs(state.sources) do if not original.sources[id] then sources[id] = material end end
        changes[#changes + 1] = { kind = "graph", graph = state.graph, sources = sources }
    end
    changes[#changes + 1] = { kind = "sketchbook", sketchbook = book }
    if command.binding then
        if command.kind ~= "add_source" then return fail("Capture must create a material source.") end
        local binding = Data.copy(command.binding); binding.node_id = selected
        changes[#changes + 1] = { kind = "bind", binding = binding }
    end
    return Result.ok({ changes = changes, selected_node_id = selected, page_id = selected_page, palette_id = selected_palette })
end
function Canvas.location(book, graph, id, row_hint)
    for _, page in ipairs(book.pages) do
        if not row_hint and page.output_id == id then return { page_id = page.id, node_id = id } end
        for _, row_id in ipairs(page.row_ids) do
            if not row_hint or row_hint == row_id then
                if row_id == id then return { page_id = page.id, row_id = row_id } end
                for index, edge in ipairs(Graph.inputs(graph, row_id)) do if edge.from == id then return { page_id = page.id, row_id = row_id, clip_id = id, index = index } end end
            end
        end
    end
    if book.flow_id and (not row_hint or row_hint == book.flow_id) then
        if book.flow_id == id then return { row_id = id, flow = true } end
        for index, edge in ipairs(Graph.inputs(graph, book.flow_id)) do if edge.from == id then return { row_id = book.flow_id, clip_id = id, index = index, flow = true } end end
    end
end
function Canvas.diagram(state, selected, detailed)
    local snapshot = { id = state.id .. (detailed and "_recipes" or "_music"), title = detailed and "Material relationships" or "Musical structure", stages = {}, edges = {}, selected_stage_id = selected }
    for _, node in ipairs(state.graph.nodes) do
        if detailed or node.canvas_role ~= "clip" then
            local level = (node.musical or {}).level
            snapshot.stages[#snapshot.stages + 1] = { id = node.id, kind = node.operation.kind,
                label = node.label .. (level and level ~= "unspecified" and "\n" .. level or "")
                    .. (node.canvas_role == "clip" and ("\n" .. Settings.summary(node.operation)) or ""), status = (state.statuses[node.id] or {}).state or "idle" }
        elseif node.id == selected then
            local source = Graph.inputs(state.graph, node.id)[1].from
            while Graph.node(state.graph, source).canvas_role == "clip" do source = Graph.inputs(state.graph, source)[1].from end
            snapshot.selected_stage_id = source
        end
    end
    for _, edge in ipairs(state.graph.edges) do
        local from, target = Graph.node(state.graph, edge.from), Graph.node(state.graph, edge.to)
        if detailed or target.canvas_role ~= "clip" then
            local source, label = edge.from, "derived from"
            if not detailed and from.canvas_role == "clip" then
                source = Graph.inputs(state.graph, from.id)[1].from
                -- Nested clip references are legal; resolve to a visible source.
                while Graph.node(state.graph, source).canvas_role == "clip" do source = Graph.inputs(state.graph, source)[1].from end
                label = "position " .. (edge.order or 1)
                label = label .. " / " .. Settings.summary(from.operation)
            elseif target.operation.kind == "parallel" then label = "voice in"
            elseif target.operation.kind == "sequence" then label = "position " .. (edge.order or 1) end
            snapshot.edges[#snapshot.edges + 1] = { id = edge.id, from = source, to = edge.to, label = label .. (edge.enabled == false and " / omitted" or "") }
        end
    end
    return snapshot
end
return Canvas
