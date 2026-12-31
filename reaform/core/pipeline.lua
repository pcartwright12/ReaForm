local Result = require("reaform.utils.result")
local Validation = require("reaform.utils.validation")
local Ids = require("reaform.core.ids")

local Pipeline = {}
Pipeline.VERSION = 1
Pipeline.ORDER = { "generate", "transform", "evaluate" }

function Pipeline.fail(code, message, field)
    return Result.fail({ { code = "pipeline." .. code, message = message, field = field, severity = "error" } })
end

-- Pipeline settings and history must survive JSON without executing code.
local function json_safe(value, ancestors)
    local kind = type(value)
    if kind == "nil" or kind == "string" or kind == "boolean" then return true end
    if kind == "number" then return value == value and value ~= math.huge and value ~= -math.huge end
    if kind ~= "table" or getmetatable(value) ~= nil or ancestors[value] then return false end
    ancestors[value] = true
    local array = Validation.is_array(value)
    for key, item in pairs(value) do
        if (not array and type(key) ~= "string") or not json_safe(item, ancestors) then
            ancestors[value] = nil
            return false
        end
    end
    ancestors[value] = nil
    return true
end

function Pipeline.validate(snapshot)
    if type(snapshot) ~= "table" or not json_safe(snapshot, {}) then
        return Pipeline.fail("invalid_snapshot", "Pipeline must contain only JSON-safe data.")
    end
    if snapshot.schema_version ~= Pipeline.VERSION then
        return Pipeline.fail("unsupported_version", "Unsupported pipeline schema version.", "schema_version")
    end
    if not Validation.is_non_empty_string(snapshot.id) or not Validation.is_non_empty_string(snapshot.title)
        or not Validation.is_array(snapshot.stages) or #snapshot.stages ~= 3 then
        return Pipeline.fail("invalid_snapshot", "Pipeline requires an id, title, and three stages.")
    end
    if not Validation.is_array(snapshot.edges) or #snapshot.edges ~= 2 then
        return Pipeline.fail("invalid_edges", "This version requires Generate → Transform → Evaluate.", "edges")
    end
    for index, kind in ipairs(Pipeline.ORDER) do
        local stage = snapshot.stages[index]
        if type(stage) ~= "table" or stage.id ~= kind or stage.kind ~= kind
            or not Validation.is_non_empty_string(stage.ruleset_id) or type(stage.parameters) ~= "table"
            or not Validation.is_array(stage.history) then
            return Pipeline.fail("invalid_stage", "Invalid " .. kind .. " stage configuration.", kind)
        end
        if stage.transform_id ~= nil and not Validation.is_non_empty_string(stage.transform_id) then
            return Pipeline.fail("invalid_transform", "Transform id must be a non-empty string.", kind)
        end
        if stage.status ~= "idle" and stage.status ~= "stale" and stage.status ~= "success" and stage.status ~= "error" then
            return Pipeline.fail("invalid_status", "Invalid stage execution status.", kind)
        end
        if next(stage.parameters) ~= nil and Validation.is_array(stage.parameters) then
            return Pipeline.fail("invalid_parameters", "Stage parameters must be a JSON object with named settings.", kind)
        end
        for _, run in ipairs(stage.history) do
            if type(run) ~= "table" or not Validation.is_non_empty_string(run.run_id)
                or (run.status ~= "success" and run.status ~= "error") then
                return Pipeline.fail("invalid_history", "Stage history contains an invalid run record.", kind)
            end
        end
        for _, field in ipairs({ "output_object_id", "analysis_id" }) do
            if stage[field] ~= nil and not Validation.is_non_empty_string(stage[field]) then
                return Pipeline.fail("invalid_reference", "Output references must be non-empty ids.", field)
            end
        end
        if index < 3 then
            local edge = snapshot.edges[index]
            if type(edge) ~= "table" or edge.id ~= kind .. "_to_" .. Pipeline.ORDER[index + 1]
                or edge.from ~= kind or edge.to ~= Pipeline.ORDER[index + 1] then
                return Pipeline.fail("invalid_edges", "Pipeline connections must follow stage order.", "edges")
            end
        end
    end
    local selected = snapshot.selected_stage_id
    if selected ~= "generate" and selected ~= "transform" and selected ~= "evaluate" then
        return Pipeline.fail("invalid_selection", "Select an existing pipeline stage.", "selected_stage_id")
    end
    return Result.ok(Validation.copy_table(snapshot))
end

function Pipeline.new(options)
    options = options or {}
    local snapshot = {
        schema_version = Pipeline.VERSION,
        id = Ids.generate("pipeline"), title = options.title or "Composition Pipeline",
        selected_stage_id = "generate", stages = {}, edges = {},
    }
    for index, kind in ipairs(Pipeline.ORDER) do
        snapshot.stages[index] = {
            id = kind, kind = kind, ruleset_id = options.ruleset_id or "serialism.basic_row",
            parameters = {}, status = "idle", history = {},
        }
        if index < 3 then
            snapshot.edges[index] = { id = kind .. "_to_" .. Pipeline.ORDER[index + 1],
                from = kind, to = Pipeline.ORDER[index + 1] }
        end
    end
    snapshot.stages[2].transform_id = options.transform_id or "serial.retrograde"
    return Pipeline.validate(snapshot)
end

return Pipeline
