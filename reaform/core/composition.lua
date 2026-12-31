local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Graph = require("reaform.core.composition_graph")
local Material = require("reaform.core.material")
local Action = require("reaform.core.action_reference")
local Binding = require("reaform.core.midi_binding")
local Ids = require("reaform.core.ids")
local Validation = require("reaform.utils.validation")
local Canvas = require("reaform.core.composition_canvas")
local Composition = {}
function Composition.validate(state)
    local safe = Data.check(state)
    if not safe.ok then return safe end
    if type(state) ~= "table" or state.schema_version ~= 1 or type(state.id) ~= "string" or state.id == ""
        or type(state.title) ~= "string" or type(state.sources) ~= "table" or type(state.outputs) ~= "table"
        or type(state.generated) ~= "table" or type(state.statuses) ~= "table" or type(state.manual) ~= "table"
        or type(state.bindings) ~= "table" or type(state.binding_snapshots) ~= "table" or type(state.provenance) ~= "table" then
        return Data.fail("composition.invalid", "Invalid composition state.")
    end
    local graph = Graph.validate(state.graph)
    if not graph.ok then return graph end
    local sketchbook = Canvas.validate(state.sketchbook, state.graph)
    if not sketchbook.ok then return sketchbook end
    if state.brief ~= nil and type(state.brief) ~= "string" then return Data.fail("composition.invalid_brief", "Composition intent must be text.") end
    if state.environment ~= nil then
        if type(state.environment) ~= "table" then return Data.fail("composition.invalid_environment", "Execution environment must be an object.") end
        if state.environment.mode ~= nil and state.environment.mode ~= "demo" and state.environment.mode ~= "reaper" then
            return Data.fail("composition.invalid_environment", "Execution mode must be demo or reaper.")
        end
        if state.environment.workspace_binding and not Binding.validate(state.environment.workspace_binding).ok then
            return Data.fail("composition.invalid_environment", "Invalid scratch workspace binding.")
        end
    end
    for _, node in ipairs(state.graph.nodes) do
        local operation = node.operation
        for _, field in ipairs({ "duration_scale", "repeats", "fixed_duration", "pitch_min", "pitch_max", "trailing_silence", "transpose", "inversion_axis", "leading_silence", "ending_silence" }) do
            if operation[field] ~= nil and type(operation[field]) ~= "number" then
                return Data.fail("composition.invalid_setting", "Musical timing/range settings must be numeric.", { field = field })
            end
        end
        for _, field in ipairs({ "retrograde", "trim_start", "trim_end", "bypass" }) do
            if operation[field] ~= nil and type(operation[field]) ~= "boolean" then return Data.fail("composition.invalid_setting", "Clip options must be true or false.") end
        end
        if operation.bypass ~= nil and operation.kind ~= "relation" then return Data.fail("composition.invalid_setting", "Transformation bypass belongs to a variation recipe.") end
        if operation.transpose and operation.transpose % 1 ~= 0 then return Data.fail("composition.invalid_setting", "Transpose uses whole semitones.") end
        for _, field in ipairs({ "leading_silence", "ending_silence" }) do
            if operation[field] and operation[field] < 0 then return Data.fail("composition.invalid_setting", "Clip silence must be nonnegative.") end
        end
        if operation.trailing_silence ~= nil and (operation.kind ~= "sequence" or operation.trailing_silence < 0) then
            return Data.fail("composition.invalid_setting", "Ending silence requires an ordered arrangement and nonnegative beats.")
        end
        if operation.fixed_duration ~= nil and operation.fixed_duration < 0 then return Data.fail("composition.invalid_setting", "Required duration must be nonnegative.") end
        for _, field in ipairs({ "pitch_min", "pitch_max" }) do
            local value = operation[field]
            if value ~= nil and (value < 0 or value > 127 or value % 1 ~= 0) then
                return Data.fail("composition.invalid_setting", "Instrument range must use whole MIDI pitches from 0 to 127.")
            end
        end
        if operation.pitch_min and operation.pitch_max and operation.pitch_min > operation.pitch_max then
            return Data.fail("composition.invalid_setting", "Lowest pitch must not exceed highest pitch.")
        end
        if operation.kind == "action" then
            local checked = Action.validate(operation.action)
            if not checked.ok then return checked end
        end
        if operation.kind == "source" and not state.sources[node.id] then return Data.fail("composition.missing_source", "Source material is missing.") end
    end
    for _, collection in ipairs({ state.sources, state.outputs, state.generated }) do
        for id, material in pairs(collection) do
            if not graph.data.nodes[id] then return Data.fail("composition.orphan_material", "Material belongs to an unknown graph node.") end
            local checked = Material.validate(material)
            if not checked.ok then return checked end
        end
    end
    if not Validation.is_array(state.bindings) then return Data.fail("composition.invalid_bindings", "Bindings must be an array.") end
    for id, status in pairs(state.statuses) do
        if not graph.data.nodes[id] or type(status) ~= "table" or (status.state ~= "ready" and status.state ~= "idle"
            and status.state ~= "stale" and status.state ~= "conflict" and status.state ~= "waiting") then
            return Data.fail("composition.invalid_status", "Invalid node status.")
        end
    end
    for id, record in pairs(state.manual) do
        if not graph.data.nodes[id] or type(record) ~= "table" or not Material.validate(record.base).ok or not Material.validate(record.edited).ok then
            return Data.fail("composition.invalid_manual_edit", "Manual edit snapshots are invalid.")
        end
        local overlay = Material.overlay(record.base, record.edited)
        if not overlay.ok or not Data.equal(overlay.data, record.overlay) then return Data.fail("composition.invalid_manual_edit", "Manual edit patch does not match its snapshots.") end
    end
    local binding_ids, targets, source_nodes = {}, {}, {}
    for _, binding in ipairs(state.bindings) do
        local checked = Binding.validate(binding)
        if not checked.ok then return checked end
        local node = graph.data.nodes[binding.node_id]
        local target = binding.project_id .. "/" .. binding.item_id .. "/" .. binding.take_id
        if not node or binding_ids[binding.id] or targets[target] or binding.role == "source" and source_nodes[binding.node_id] then
            return Data.fail("composition.binding_collision", "Binding identity, target, or source capture is duplicated.")
        end
        if binding.role == "source" and node.operation.kind ~= "source" then return Data.fail("composition.invalid_source_binding", "Source capture bindings must belong to source nodes.") end
        if state.environment and state.environment.workspace_binding and state.environment.workspace_binding.project_id == binding.project_id then
            return Data.fail("composition.workspace_collision", "Linked composition material and action scratch workspace must belong to different projects.")
        end
        binding_ids[binding.id], targets[target] = true, true
        if binding.role == "source" then source_nodes[binding.node_id] = true end
        if state.binding_snapshots[binding.id] then
            local snapshot = Binding.validate_snapshot(state.binding_snapshots[binding.id], binding)
            if not snapshot.ok then return snapshot end
        end
    end
    return Result.ok(Data.copy(state))
end
function Composition.demo()
    local motif = Material.demo()
    local state = { schema_version = 1, id = Ids.generate("composition"), title = "Responsive Composition",
        graph = { nodes = {
            { id = "motif", phase = "materials", label = "Motif", musical = { level = "motif", intent = "A seed to explore and vary." }, operation = { kind = "source" } },
            { id = "development", phase = "development", label = "Augmented motif", operation = { kind = "action", action = {
                identifier = "_REAFORM_EXAMPLE_AUGMENT", section = "midi", scope = "linked_midi", execution = "automatic", selection = { mode = "all" },
            } } },
            { id = "form", phase = "arrangement", label = "Two occurrences", musical = { level = "phrase", role = "Presentation and repetition" }, operation = { kind = "sequence", repeats = 2 } },
            { id = "orchestration", phase = "orchestration", label = "Instrumental realization", operation = { kind = "relation", instrument = "Clarinet" } },
        }, edges = {
            { id = "material_development", from = "motif", to = "development", mode = "auto" },
            { id = "development_form", from = "development", to = "form", mode = "auto" },
            { id = "form_orchestration", from = "form", to = "orchestration", mode = "auto" },
        } }, sources = { motif = motif }, outputs = { motif = Data.copy(motif) }, generated = { motif = Data.copy(motif) },
        statuses = { motif = { state = "ready" } }, manual = {}, bindings = {}, binding_snapshots = {}, provenance = {},
    }
    return Composition.validate(state)
end
return Composition
