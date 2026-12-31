-- A projection of canonical composition nodes, never a second musical model.
-- Opening a group changes the view; it does not copy or realize its material.
local Graph = require("reaform.core.composition_graph")
local Settings = require("reaform.core.transformation_settings")
local View = {}
View.card_width, View.card_height = 238, 194
function View.is_group(node)
    return node and (node.operation.kind == "parallel" or node.operation.kind == "sequence")
end
function View.project(vm, scope_id, workspace)
    local card_width, card_height = View.card_width, View.card_height
    local graph, visible = vm.graph, {}
    local scope = Graph.node(graph, scope_id)
    workspace = workspace or (scope and Graph.workspace(scope)) or "Composition"
    if not View.is_group(scope) then scope, scope_id = nil, nil end
    local function visit(id, expand)
        if visible[id] then return end
        local node = Graph.node(graph, id); if not node then return end
        if Graph.workspace(node) ~= workspace then return end
        visible[id] = true
        if node.operation.kind == "reference" then return end
        if View.is_group(node) and not expand and node.canvas_role ~= "row" then return end
        for _, edge in ipairs(Graph.inputs(graph, id,true)) do visit(edge.from, false) end
    end
    if scope then visit(scope_id, true)
    else
        local outgoing = {}; for _, edge in ipairs(graph.edges) do outgoing[edge.from] = true end
        for _, node in ipairs(graph.nodes) do
            if node.operation.kind == "definition" or not outgoing[node.id] then visit(node.id, true) end
        end
    end
    for _, node in ipairs(graph.nodes) do
        if node.graph_scope == scope_id and (scope_id ~= nil or node.operation.kind == "reference" or #Graph.inputs(graph, node.id) == 0) then visit(node.id, false) end
    end
    for _,f in ipairs(graph.groups or {}) do
        if f.space==workspace and not scope_id then
            for id in pairs(f.members) do visit(id,true) end
        end
    end
    local catalog = {}; for _, item in ipairs(vm.catalog) do catalog[item.id] = item end
    local nodes, edges, by_id = {}, {}, {}
    for _, node in ipairs(graph.nodes) do if visible[node.id] then
        local item = catalog[node.id] or {}
        local group = View.is_group(node)
        local transformed = node.operation.kind == "relation" and Settings.summary(node.operation) ~= "Source unchanged"
        local inputs = Graph.inputs(graph, node.id)
        local detail = group and (node.operation.kind == "parallel" and "Layered parts" or "Ordered material")
            or node.operation.kind == "source" and "Source material"
            or node.operation.kind == "generate" and ("Seed " .. tostring(node.operation.options.seed or 1))
            or node.operation.kind == "action" and "REAPER action"
            or transformed and Settings.summary(node.operation) or "Linked material"
        local card = { id = node.id, label = node.label, kind = node.operation.kind,
            group = group, expandable = group and node.id ~= scope_id,
            color = group and "group" or (transformed or node.operation.kind == "action") and "operation" or "material",
            summary = detail, duration = item.duration or 0, status = item.status or "idle",
            event_count = item.event_count or 0, input_count = #inputs }
        card.preview = item.preview
        if card.kind == "definition" then
            card.color = "definition"
            card.uses = {}
            for _, edge in ipairs(graph.edges) do
                if edge.from == node.id then card.uses[#card.uses + 1] = Graph.workspace(Graph.node(graph, edge.to)) end
            end
        elseif card.kind == "reference" then
            card.definition = inputs[1].from
            card.summary = (inputs[1].mode == "pinned" and "Pinned from " or "From ") .. Graph.workspace(Graph.node(graph, card.definition))
        elseif card.kind == "generate" then
            local provider=require("reaform.core.generator_registry").current()
            local d=provider.describe and provider.describe(node.operation.ruleset)
            if d then
                card.input_role,card.output_role=d.inputs[1],d.output
                card.summary=d.name.." / "..d.output.name
            end
        elseif card.kind == "compose" or card.kind=="evaluate" or card.kind=="process" then
            card.ports = Graph.ports(node)
            if card.kind=="process" then
                local d=require("reaform.core.generator_registry").current().processes.index[node.operation.ruleset]
                card.terminal=d.family=="Output"
                card.control=d.family=="Control"
                if card.control then card.ports=nil;card.summary=node.operation.settings.mode end
            end
        end
        nodes[#nodes + 1], by_id[node.id] = card, card
    end end
    for _, edge in ipairs(graph.edges) do
        if visible[edge.from] and visible[edge.to] and by_id[edge.to].kind ~= "reference" then edges[#edges + 1] = edge end
    end
    -- Deterministic longest-path layers; display order breaks ties consistently.
    local checked = assert(Graph.validate(graph).data)
    local depth, layers = {}, {}
    for _, id in ipairs(checked.order) do if visible[id] then
        local column = 0
        for _, edge in ipairs(edges) do if edge.to == id then column = math.max(column, (depth[edge.from] or 0) + 1) end end
        depth[id] = column
        layers[column + 1] = layers[column + 1] or {}
        layers[column + 1][#layers[column + 1] + 1] = by_id[id]
    end end
    local max_rows = 1; for _, layer in ipairs(layers) do max_rows = math.max(max_rows, #layer) end
    for column, layer in ipairs(layers) do
        local order = {}; for index, node in ipairs(layer) do order[node.id] = index end
        local function barycenter(node)
            local sum, count = 0, 0
            for _, edge in ipairs(edges) do if edge.to == node.id then
                sum, count = sum + (by_id[edge.from].y or 0), count + 1
            end end
            return count > 0 and sum / count or 0
        end
        table.sort(layer, function(a, b)
            local ay, by = barycenter(a), barycenter(b)
            return ay < by or ay == by and order[a.id] < order[b.id]
        end)
        for row, node in ipairs(layer) do
            node.x = (column - 1) * (card_width + 62)
            node.y = (row - 1) * (card_height + 54) + (max_rows - #layer) * (card_height + 54) / 2
        end
    end
    return { scope_id = scope_id, scope = scope, nodes = nodes, edges = edges, by_id = by_id,
        card_width = card_width, width = math.max(1, #layers) * (card_width + 62) - 62,
        card_height = card_height, height = max_rows * (card_height + 54) - 54 }
end
View.library = {
    { label = "Musical Material", items = {
        { id = "capture", label = "MIDI Capture", capture = true },
        { id = "source", label = "Empty Material", kind = "source" },
        { id = "phrase", label = "Phrase", kind = "parallel", level = "phrase" },
        { id = "section", label = "Section", kind = "sequence", level = "section" },
    } },
    { label = "Transformations", items = {
        { id = "augment", label = "Augment", kind = "relation", operation = { kind = "relation", duration_scale = 2 } },
        { id = "invert", label = "Invert", kind = "relation", operation = { kind = "relation", inversion_axis = 60 } },
        { id = "transpose", label = "Transpose", kind = "relation", operation = { kind = "relation", transpose = 7 } },
        { id = "retrograde", label = "Retrograde", kind = "relation", operation = { kind = "relation", retrograde = true } },
        { id = "repeat", label = "Repeat", kind = "relation", operation = { kind = "relation", repeats = 2 } },
        { id = "action", label = "REAPER Action", kind = "action" },
    } },
    { label = "Combine", items = {
        { id = "compose", label = "Compose", kind = "compose" },
        { id = "layer", label = "Layer Parts", kind = "parallel" },
        { id = "arrange", label = "Arrange in Sequence", kind = "sequence" },
    } },
}
return View
