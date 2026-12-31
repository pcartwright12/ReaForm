local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Graph = require("reaform.core.composition_graph")
local Material = require("reaform.core.material")
local Action = require("reaform.core.action_reference")
local Engine = {}
local Transform = require("reaform.engine.transform_runner")
local function check_constraints(material, operation)
    local conflicts = {}
    if operation.fixed_duration and math.abs(material.duration - operation.fixed_duration) > 1e-9 then
        conflicts[#conflicts + 1] = { code = "fixed_duration", expected = operation.fixed_duration, actual = material.duration }
    end
    if operation.pitch_min or operation.pitch_max then
        for _, event in ipairs(material.events) do
            local pitch = event.pitch
            if event.kind == "midi" and type(event.message_hex) == "string" and #event.message_hex >= 6 then
                local status = tonumber(event.message_hex:sub(1, 2), 16)
                if status and status & 0xF0 == 0x90 then pitch = tonumber(event.message_hex:sub(3, 4), 16) end
            end
            if pitch and (pitch < (operation.pitch_min or 0) or pitch > (operation.pitch_max or 127)) then
                conflicts[#conflicts + 1] = { code = "instrument_range", event_id = event.id, pitch = pitch }
            end
        end
    end
    if #conflicts > 0 then return Data.fail("composition.constraint_conflict", "Relational update conflicts with a fixed musical constraint.", { conflicts = conflicts }) end
    return Result.ok(material)
end
function Engine.evaluate(state, roots, options)
    options = options or {}
    local provider=options.generators or require("reaform.core.generator_registry").current()
    local checked = Graph.validate(state.graph,provider)
    if not checked.ok then return checked end
    local candidate = Data.copy(state)
    local previous_statuses = Data.copy(state.statuses)
    local dirty = Graph.affected(candidate.graph, roots, false)
    local execute = options.all and dirty or Graph.affected(candidate.graph, roots, true)
    local diagnostics, recomputed, authored_only = {}, {}, {}
    for id in pairs(dirty) do candidate.statuses[id] = { state = candidate.outputs[id] and "stale" or "idle" } end
    for _, id in ipairs(checked.data.order) do
        if execute[id] then
            local node, inputs, blocked, upstream_changed = checked.data.nodes[id], {}, nil, false
            local controls={}
            local morph,morphEdge
            for _, edge in ipairs(Graph.inputs(candidate.graph, id,true)) do
                if edge.enabled ~= false then
                    local output, status
                    if edge.mode == "pinned" then
                        local revision = options.revision and options.revision(edge.revision_id)
                        if revision and revision.ok then output = revision.data.state.outputs[edge.from]; status = { state = "ready" } end
                    else output, status = candidate.outputs[edge.from], candidate.statuses[edge.from] end
                    if edge.mode ~= "pinned" and execute[edge.from] then upstream_changed = true end
                    if not output or not status or status.state ~= "ready" then blocked = edge.from; break end
                    if edge.morph then morph,morphEdge=output,edge.id
                    elseif edge.parameter then controls[edge.parameter]=output
                    else inputs[#inputs + 1] = { material = Data.copy(output), edge_id = edge.id, gap_before = edge.gap_before, port = edge.port, output=edge.output, relationship=edge.relationship } end
                end
            end
            local executed, receipt, assessment
            if not blocked and next(controls) then
                local ok,op=pcall(provider.controls.resolve,node.operation,controls)
                if ok then node=Data.copy(node);node.operation=op
                else executed=Data.fail("control.value",tostring(op)) end
            end
            if executed then -- invalid parameter
            elseif blocked then executed = Data.fail("composition.blocked_input", "An upstream result is stale or unresolved.", { node_id = blocked })
            elseif options.authored_outputs and options.authored_outputs[id] and not upstream_changed then
                executed = Material.validate(options.authored_outputs[id])
                authored_only[id] = true
            elseif node.operation.kind == "source" then executed = Material.validate(candidate.sources[id])
            elseif node.operation.kind == "action" then
                local previous_error = previous_statuses[id] and previous_statuses[id].error
                local protected = {}; for _, binding in ipairs(candidate.bindings) do protected[#protected + 1] = binding.project_id end
                local action = Action.execute(node.operation.action, inputs[1].material, options.host,
                    { interactive = options.interactive_node_id == id,
                        protected_project_ids = protected,
                        resume_receipt = previous_error and previous_error.metadata and previous_error.metadata.receipt })
                if action.ok then
                    executed, receipt = Result.ok(action.data.material), action.data.receipt
                    if receipt.resolved.fingerprint and not node.operation.action.expected_fingerprint then
                        Graph.node(candidate.graph, id).operation.action.expected_fingerprint = receipt.resolved.fingerprint
                    end
                else
                    executed = action
                    local pending = action.errors[1] and action.errors[1].metadata
                    if pending and pending.resolved and pending.resolved.fingerprint and not node.operation.action.expected_fingerprint then
                        Graph.node(candidate.graph, id).operation.action.expected_fingerprint = pending.resolved.fingerprint
                    end
                end
            elseif node.operation.kind=="evaluate" then
                executed,assessment=provider.evaluate_card(node.operation,inputs)
            elseif node.operation.kind == "definition" or node.operation.kind == "reference" then
                executed = Material.validate(inputs[1].material)
            else
                executed,assessment=Transform.run(node.operation,inputs,id,provider,morph)
            end
            if executed.ok then
                executed.data.id = id
                if node.operation.instrument then executed.data.instrument = node.operation.instrument end
                if node.operation.track_id then executed.data.track_id = node.operation.track_id end
                if not (options.authored_outputs and options.authored_outputs[id] and not upstream_changed) then
                    candidate.generated[id] = Data.copy(executed.data)
                    executed = Material.apply_overlay(executed.data, candidate.manual[id] and candidate.manual[id].overlay)
                end
                if executed.ok then executed = check_constraints(executed.data, node.operation) end
            end
            if executed.ok then
                candidate.outputs[id] = executed.data
                candidate.statuses[id] = { state = "ready", assessment=assessment }
                local refs = {}; for _, input in ipairs(inputs) do refs[#refs + 1] = { edge_id = input.edge_id,
                    material_id = input.material.id, fingerprint = Data.fingerprint(input.material) } end
                if morph then refs[#refs+1]={edge_id=morphEdge,material_id=morph.id,fingerprint=Data.fingerprint(morph),morph=true} end
                candidate.provenance[id] = { inputs = refs, action = receipt, kind = options.authored_outputs and options.authored_outputs[id] and "authored" or "derived" }
                recomputed[#recomputed + 1] = id
            else
                local error_record = executed.errors[1]
                local state_name = (error_record.code == "action.interaction_required" or error_record.code == "action.interaction_pending") and "waiting" or "conflict"
                candidate.statuses[id] = { state = state_name, error = Data.copy(error_record) }
                diagnostics[#diagnostics + 1] = { node_id = id, error = Data.copy(error_record) }
            end
        end
    end
    return Result.ok({ state = candidate, diagnostics = diagnostics, recomputed = recomputed, affected = dirty, authored_only = authored_only })
end
return Engine
