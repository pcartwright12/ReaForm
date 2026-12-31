local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Graph = require("reaform.core.composition_graph")
local Ids = require("reaform.core.ids")
local Workspace = require("reaform.core.composition_workspace")
local Material = require("reaform.core.material")
local Properties = require("reaform.core.property_composition")
local Midi = require("reaform.core.midi_snapshot")
local Canvas = require("reaform.core.composition_canvas")
local Presenter = {}
local labels = {}; for id, workspace in pairs(Workspace.definitions) do labels[id] = workspace.label end
local priority = { ready = 0, idle = 1, stale = 2, waiting = 3, conflict = 4 }
function Presenter.create(workflow, options)
    options = options or {}
    local presenter = { workflow = workflow, selected_phase = "materials", selected_node_id = nil,
        inspected_revision_id = nil, message = "Start in any workspace. Return to ideas, form, and sound whenever the music needs it." }
    local cached_id, cached_state, cached_compare_key, cached_compare, headers_id, headers
    local fingerprints, previews = {}, {}
    local function preview_data(value, depth)
        depth = depth or 0
        if type(value) == "string" then return #value > 700 and value:sub(1, 700) .. " …" or value end
        if type(value) ~= "table" then return value end
        if depth >= 4 then return "[Saved in full document]" end
        local preview, count = {}, 0
        for key, entry in pairs(value) do
            count = count + 1; if count > 32 then break end
            preview[key] = preview_data(entry, depth + 1)
        end
        return preview
    end
    local function material_preview(material)
        if not material then return nil end
        local preview = {}
        for key, value in pairs(material) do if key ~= "events" then preview[key] = preview_data(value) end end
        preview.events = {}
        for index = 1, math.min(32, #material.events) do preview.events[index] = preview_data(material.events[index]) end
        return preview
    end
    local function state()
        local id = presenter.inspected_revision_id or workflow.head_id()
        if cached_id ~= id then
            local revision = workflow.get_revision(id)
            if revision.ok then cached_id, cached_state, fingerprints, previews = id, revision.data.state, {}, {} end
        end
        return cached_state
    end
    function presenter.audition_source(id)
        local composition = state()
        local node = Graph.node(composition.graph, id)
        if node and (composition.statuses[id] or {}).state == "ready" and composition.outputs[id] then
            return Data.copy(composition.outputs[id]), node.label, cached_id
        end
    end
    local function selection()
        local composition = state()
        local node = Graph.node(composition.graph, presenter.selected_node_id)
        if not node or node.phase ~= presenter.selected_phase then
            node = nil
            for _, candidate in ipairs(composition.graph.nodes) do if candidate.phase == presenter.selected_phase then node = candidate; break end end
            presenter.selected_node_id = node and node.id or nil
        end
        return node
    end
    function presenter.notify(result, success_message)
        if not result.ok then presenter.message = result.errors[1] and result.errors[1].message or "Operation failed."; presenter.error = true
        elseif type(result.data) == "table" and result.data.diagnostics and #result.data.diagnostics > 0 then
            presenter.message, presenter.error = "Revision recorded with unresolved stages. Inspect the highlighted stages.", true
        elseif result.warnings and #result.warnings > 0 then
            presenter.message, presenter.error = (success_message or "Composition updated.") .. " " .. result.warnings[1].message, true
        else presenter.message, presenter.error = success_message or "Composition updated.", false end
        return result
    end
    local function before()
        if presenter.inspected_revision_id and presenter.inspected_revision_id ~= workflow.head_id() then
            return Data.fail("presenter.historical_view", "Return to the current revision before editing, or branch from this revision.")
        end
        if options.before_execute then return options.before_execute() end
        return Result.ok(true)
    end
    function presenter.select_phase(phase)
        if not labels[phase] then return Data.fail("presenter.phase", "Unknown composition phase.") end
        presenter.selected_phase = phase; selection(); return Result.ok(true)
    end
    function presenter.select_node(id)
        local node = Graph.node(state().graph, id)
        if not node then return Data.fail("presenter.node", "Unknown composition stage.") end
        presenter.selected_phase, presenter.selected_node_id = node.phase, id
        return Result.ok(true)
    end
    function presenter.inspect_revision(id)
        if id and not workflow.get_revision(id).ok then return Data.fail("presenter.revision", "Unknown revision.") end
        presenter.inspected_revision_id, cached_id = id, nil; selection(); return Result.ok(true)
    end
    function presenter.dispatch(changes, execution)
        if type(changes) ~= "table" then return presenter.notify(Data.fail("presenter.changes", "Changes must be an array.")) end
        local environment_only = #changes > 0
        for _, change in ipairs(changes) do if change.kind ~= "environment" then environment_only = false end end
        local checked = environment_only and Result.ok(true) or before()
        if not checked.ok then return presenter.notify(checked) end
        if environment_only and presenter.inspected_revision_id and presenter.inspected_revision_id ~= workflow.head_id() then
            return presenter.notify(Data.fail("presenter.historical_view", "Return to the current revision before editing."))
        end
        local result = workflow.apply(changes, execution)
        if result.ok then presenter.inspected_revision_id, cached_id = nil, nil; selection() end
        return presenter.notify(result)
    end
    function presenter.run(id)
        local checked = before(); if not checked.ok then return presenter.notify(checked) end
        return presenter.notify(workflow.run(id, id ~= nil), id and "Stage run recorded." or "Composition run recorded.")
    end
    function presenter.restore(id)
        if options.before_execute then local checked = options.before_execute(); if not checked.ok then return presenter.notify(checked) end end
        local result = workflow.restore(id)
        if result.ok then presenter.inspected_revision_id, cached_id = nil, nil; selection() end
        return presenter.notify(result, "Restored as a new revision; intervening history is preserved.")
    end
    function presenter.branch(name, from_id)
        return presenter.notify(workflow.branch(name, from_id or presenter.inspected_revision_id), "Branch created. Choose it to switch compositions.")
    end
    function presenter.checkout(name)
        if options.before_execute then local checked = options.before_execute(); if not checked.ok then return presenter.notify(checked) end end
        local result = workflow.checkout(name)
        if result.ok then presenter.inspected_revision_id, cached_id = nil, nil; selection() end
        return presenter.notify(result, "Branch switched and linked outputs synchronized.")
    end
    function presenter.annotate(id, phase, label, musical)
        local result = presenter.dispatch({ { kind = "annotate", node_id = id, phase = phase, label = label, musical = musical } })
        if result.ok then presenter.select_node(id) end
        return result
    end
    function presenter.canvas(command)
        local planned = Canvas.plan(workflow.snapshot(), command)
        if not planned.ok then return presenter.notify(planned) end
        local result = presenter.dispatch(planned.data.changes)
        if result.ok then
            if planned.data.selected_node_id then presenter.select_node(planned.data.selected_node_id) end
            result.data.canvas_selection = { page_id = planned.data.page_id, palette_id = planned.data.palette_id }
        end
        return result
    end
    function presenter.review(id, decision, notes)
        local current = workflow.snapshot()
        local node = Graph.node(current.graph, id)
        if not node then return presenter.notify(Data.fail("presenter.node", "Choose material to review.")) end
        local musical = Data.copy(node.musical or {})
        musical.review_state, musical.review_notes = decision, notes
        musical.reviewed_fingerprint = current.outputs[id] and Data.fingerprint(current.outputs[id]) or nil
        return presenter.annotate(id, nil, nil, musical)
    end
    function presenter.add_note(id, note)
        local safe = Data.check(note); if not safe.ok then return presenter.notify(safe) end
        local current = workflow.snapshot()
        local material = current.sources[id]
        if not material then return presenter.notify(Data.fail("presenter.source", "Choose source material to sketch notes.")) end
        for _, binding in ipairs(current.bindings) do
            if binding.node_id == id and binding.role == "source" then
                return presenter.notify(Data.fail("presenter.linked_source", "Edit the linked MIDI source and capture its changes."))
            end
        end
        if type(note) ~= "table" or type(note.start) ~= "number" or type(note.duration) ~= "number"
            or note.start < 0 or note.duration <= 0 then
            return presenter.notify(Data.fail("presenter.invalid_note", "Give the note a nonnegative start and a positive length in beats."))
        end
        note = Data.copy(note); note.id, note.kind = Ids.generate("note"), "note"
        local checked = Midi.render({ id = id, duration = note.start + note.duration, events = { note } }, 960)
        if not checked.ok then return presenter.notify(checked) end
        material.events[#material.events + 1] = note
        material.duration = math.max(material.duration, note.start + note.duration)
        return presenter.dispatch({ { kind = "source_edit", node_id = id, material = material } })
    end
    function presenter.add_workspace(name)
        local graph = workflow.snapshot().graph
        graph.workspaces = graph.workspaces or {}
        graph.workspaces[#graph.workspaces + 1] = name
        return presenter.dispatch({ { kind = "graph", graph = graph } })
    end
    function presenter.make_independent(id)
        local current = workflow.snapshot()
        local node = Graph.node(current.graph, id)
        if not node or node.operation.kind ~= "reference" or (current.statuses[id] or {}).state ~= "ready" then
            return presenter.notify(Data.fail("reference.copy", "Only a ready reference can become independent."))
        end
        node.operation, node.label = { kind = "source" }, node.label .. " copy"
        for i, edge in ipairs(current.graph.edges) do if edge.to == id then table.remove(current.graph.edges, i); break end end
        return presenter.dispatch({ { kind = "graph", graph = current.graph, sources = { [id] = current.outputs[id] } } })
    end
    function presenter.add_stage(kind, phase, label, parent_id, settings)
        settings = settings or {}
        local current = workflow.snapshot()
        local id = Ids.generate("stage")
        local operation
        if kind == "source" then operation = { kind = "source" }
        elseif kind == "action" then operation = { kind = "action", action = { identifier = "_CHOOSE_ACTION", section = "midi",
            scope = "linked_midi", execution = "interactive", selection = { mode = "all" } } }
        else operation = { kind = kind } end
        if settings.operation then
            if settings.operation.kind ~= kind then return presenter.notify(Data.fail("presenter.operation", "The operation must match its node type.")) end
            operation = Data.copy(settings.operation)
        end
        local parent = Graph.node(current.graph, parent_id or presenter.selected_node_id)
        current.graph.nodes[#current.graph.nodes + 1] = { id = id, phase = phase, label = label,
            workspace = settings.workspace or (parent and parent.workspace),
            operation = operation, musical = Data.copy(settings.musical), graph_scope = settings.graph_scope }
        local sources = {}
        if kind == "source" then
            local checked = Material.validate(settings.material or { id = id, duration = 4, events = {} })
            if not checked.ok then return presenter.notify(checked) end
            sources[id] = checked.data
            sources[id].id = id
        else
            if not settings.no_parent then parent_id = parent_id or presenter.selected_node_id end
            if not parent_id and kind ~= "generate" and kind ~= "parallel" and kind ~= "sequence" and kind ~= "compose" and kind~="evaluate" and kind~="process" then return presenter.notify(Data.fail("presenter.input", "Select an input stage first.")) end
            if parent_id then current.graph.edges[#current.graph.edges + 1] = { id = Ids.generate("edge"), from = parent_id, to = id, mode = "auto", port = kind=="process" and "Material" or kind == "compose" and "Pitch" or kind=="evaluate" and "Candidate" or nil } end
        end
        local changes = { { kind = "graph", graph = current.graph, sources = sources } }
        if settings.binding then
            local binding = Data.copy(settings.binding); binding.node_id = id
            changes[#changes + 1] = { kind = "bind", binding = binding }
        end
        local result = presenter.dispatch(changes)
        if result.ok then presenter.select_node(id) end
        return result
    end
    function presenter.remove_stage(id)
        local current = workflow.snapshot()
        for _, edge in ipairs(current.graph.edges) do
            if edge.from == id then return presenter.notify(Data.fail("presenter.dependents", "Reconnect or remove dependent stages before removing their source.")) end
        end
        for i=#(current.graph.groups or {}),1,-1 do
            local f=current.graph.groups[i]
            if f.members[id] then
                f.members[id]=nil; f.size=f.size-1
                if f.size<2 then table.remove(current.graph.groups,i) end
            end
        end
        for index = #current.graph.nodes, 1, -1 do if current.graph.nodes[index].id == id then table.remove(current.graph.nodes, index) end end
        for index = #current.graph.edges, 1, -1 do if current.graph.edges[index].to == id then table.remove(current.graph.edges, index) end end
        return presenter.dispatch({ { kind = "graph", graph = current.graph } })
    end
    function presenter.connect(from, to, port, output)
        local current = workflow.snapshot()
        local node = Graph.node(current.graph, to)
        if not node then return presenter.notify(Data.fail("presenter.node", "Connection target is missing.")) end
        if node.operation.kind == "source" then return presenter.notify(Data.fail("presenter.source", "Material sources do not accept incoming connections.")) end
        local provider=require("reaform.core.generator_registry").current()
        if node.operation.kind=="generate" and provider.check_input then
            local checked=provider.check_input(node.operation.ruleset,current.outputs[from])
            if not checked.ok then return presenter.notify(checked) end
        end
        local nextOrder
        if node.operation.kind == "compose" or node.operation.kind=="evaluate" or node.operation.kind=="process" then
            if not port then return presenter.notify(Data.fail("compose.port", "Choose a named input on the card.")) end
            for i, edge in ipairs(current.graph.edges) do
                if edge.to == to and edge.port == port then table.remove(current.graph.edges, i); break end
            end
        elseif node.operation.kind=="generate" and provider.accepts_inputs
            and provider.accepts_inputs(node.operation.ruleset,1) then
            -- Variable input providers preserve their other links and their ordering.
            local inputs=Graph.inputs(current.graph,to)
            for i,edge in ipairs(inputs) do edge.order=i end
            nextOrder=#inputs+1
        elseif node.operation.kind ~= "sequence" and node.operation.kind ~= "parallel" then
            for index = #current.graph.edges, 1, -1 do
                local edge=current.graph.edges[index]
                if edge.to==to and not edge.parameter and not edge.morph then table.remove(current.graph.edges,index) end
            end
        end
        current.graph.edges[#current.graph.edges + 1] = { id = Ids.generate("edge"), from = from, to = to, mode = "auto", port = port, order=nextOrder, output=output }
        return presenter.dispatch({ { kind = "graph", graph = current.graph } })
    end
    function presenter.view_model()
        local composition, node = state(), selection()
        local phases, nodes = {}, {}
        for _, phase in ipairs(Graph.PHASES) do
            local status, count = "idle", 0
            for _, item in ipairs(composition.graph.nodes) do if item.phase == phase then
                local current = (composition.statuses[item.id] or {}).state or "idle"
                if count == 0 or priority[current] > priority[status] then status = current end
                count = count + 1
                if phase == presenter.selected_phase then nodes[#nodes + 1] = { id = item.id, label = item.label, kind = item.operation.kind,
                    status = current, selected = item.id == presenter.selected_node_id, manual = composition.manual[item.id] ~= nil } end
            end end
            phases[#phases + 1] = { id = phase, kind = phase, label = labels[phase], status = status, count = count }
        end
        local guide = { id = composition.id .. "_guide", title = composition.title, stages = phases, edges = {}, selected_stage_id = presenter.selected_phase }
        local flow = { id = composition.id .. "_stages", title = "Composition map: material dependencies", stages = {}, edges = Data.copy(composition.graph.edges), selected_stage_id = presenter.selected_node_id }
        for _, edge in ipairs(flow.edges) do
            local target = Graph.node(composition.graph, edge.to)
            edge.label = (edge.port or (target.operation.kind == "sequence" and "Sequence input" or "Derived from")) .. " / " .. edge.mode
            if target.operation.kind == "sequence" then
                edge.label = edge.label .. " / order " .. (edge.order or 0)
                if edge.enabled == false then edge.label = edge.label .. " / omitted" end
                if (edge.gap_before or 0) > 0 then edge.label = edge.label .. " / " .. edge.gap_before .. " beats silence" end
            end
        end
        for _, item in ipairs(composition.graph.nodes) do
            local musical = item.musical or {}
            local context = (musical.level and musical.level ~= "unspecified" and " [" .. musical.level .. "]" or "")
            if musical.role and musical.role ~= "" then context = context .. "\n" .. musical.role end
            flow.stages[#flow.stages + 1] = { id = item.id, kind = item.operation.kind, label = item.label .. context,
                status = (composition.statuses[item.id] or {}).state or "idle" }
        end
        local detail
        if node then
            detail = { node = Data.copy(node), material = material_preview(composition.outputs[node.id]),
                event_count = composition.outputs[node.id] and #composition.outputs[node.id].events or 0,
                status = preview_data(composition.statuses[node.id] or { state = "idle" }), authored = composition.manual[node.id] ~= nil,
                incoming = Data.copy(Graph.inputs(composition.graph, node.id)), provenance = preview_data(composition.provenance[node.id]), bindings = {} }
            local output, musical = composition.outputs[node.id], node.musical or {}
            if output and musical.reviewed_fingerprint and not fingerprints[node.id] then fingerprints[node.id] = Data.fingerprint(output) end
            detail.review_current = output ~= nil and detail.status.state == "ready" and musical.reviewed_fingerprint ~= nil
                and musical.reviewed_fingerprint == fingerprints[node.id]
            for _, binding in ipairs(composition.bindings) do if binding.node_id == node.id then detail.bindings[#detail.bindings + 1] = Data.copy(binding) end end
        end
        local compare_key = tostring(presenter.inspected_revision_id) .. "/" .. workflow.head_id()
        if compare_key ~= cached_compare_key then
            cached_compare_key = compare_key
            cached_compare = presenter.inspected_revision_id and workflow.compare(presenter.inspected_revision_id, workflow.head_id()).data or {}
        end
        if headers_id ~= workflow.head_id() then headers_id, headers = workflow.head_id(), workflow.revision_headers() end
        local changes = {}; for index = 1, math.min(40, #cached_compare) do changes[index] = preview_data(cached_compare[index]) end
        local book = Canvas.default(composition)
        local catalog = {}
        for _, item in ipairs(composition.graph.nodes) do
            local material = composition.outputs[item.id] or composition.sources[item.id]
            if material and not previews[item.id] then
                local notes = Properties.notes(material) or {}
                local preview = { count = #notes, duration = material.duration, key_signature = material.key_signature }
                for i = 1, math.min(64, #notes) do
                    local n = notes[i]
                    preview[i] = { start = n.start, duration = n.duration, pitch = n.pitch, spelling=n.on.spelling }
                end
                preview.key = Data.canonical(preview)
                previews[item.id] = preview
            end
            catalog[#catalog + 1] = { id = item.id, label = item.label, kind = item.operation.kind, role = item.canvas_role,
                preview = Data.copy(previews[item.id]), workspace = Graph.workspace(item),
                level = (item.musical or {}).level, duration = material and material.duration or 0,
                event_count = material and #material.events or 0, status = (composition.statuses[item.id] or {}).state or "idle" }
        end
        return { title = composition.title, brief = composition.brief or "", workspace = Data.copy(Workspace.definitions[presenter.selected_phase]),
            guide = guide, flow = flow, phases = phases, nodes = nodes, detail = detail,
            sketchbook = book, catalog = catalog, canvas_location = Canvas.location(book, composition.graph, presenter.selected_node_id),
            musical_flow = Canvas.diagram(composition, presenter.selected_node_id, false),
            recipe_flow = Canvas.diagram(composition, presenter.selected_node_id, true),
            graph = Data.copy(composition.graph), environment = Data.copy(composition.environment or {}),
            selected_phase = presenter.selected_phase, selected_node_id = presenter.selected_node_id,
            current_branch = workflow.current_branch(), branches = workflow.branches(), revisions = Data.copy(headers),
            current_revision_id = workflow.head_id(), inspected_revision_id = presenter.inspected_revision_id,
            historical = presenter.inspected_revision_id ~= nil and presenter.inspected_revision_id ~= workflow.head_id(),
            changes = changes, change_count = #cached_compare, message = presenter.message, error = presenter.error, recovery = workflow.recovery() }
    end
    selection()
    return presenter
end
return Presenter
