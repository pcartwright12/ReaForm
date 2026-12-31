local ReaForm = require("main")
local Pipeline = require("reaform.core.pipeline")
local Validation = require("reaform.utils.validation")
local Result = require("reaform.utils.result")
local Ids = require("reaform.core.ids")

local Workflow = {}
local function contains(values, value)
    for _, item in ipairs(values or {}) do if item == value then return true end end
    return false
end

local function same(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for key, value in pairs(a) do if not same(value, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end

function Workflow.create(options)
    options = options or {}
    local initial = options.snapshot and Pipeline.validate(options.snapshot) or Pipeline.new(options)
    if not initial.ok then return initial end
    if options.reset_state == true then ReaForm.reset_state() end
    if options.bootstrap_builtins ~= false then
        local bootstrapped = ReaForm.register_builtin_rulesets()
        if not bootstrapped.ok then return bootstrapped end
    end
    local state = initial.data
    -- Imported cache results are inspectable history until explicitly rerun.
    if options.snapshot then
        for _, stage in ipairs(state.stages) do
            stage.status = (stage.output_object_id or stage.analysis_id) and "stale" or "idle"
        end
    end
    local workflow = {}
    local function find(id)
        for index, stage in ipairs(state.stages) do
            if stage.id == id then return stage, index end
        end
    end
    local function invalidate(index)
        for i = index, #state.stages do
            local stage = state.stages[i]
            stage.status = (stage.output_object_id or stage.analysis_id) and "stale" or "idle"
            stage.last_error = nil
        end
    end

    function workflow.get_snapshot() return Result.ok(Validation.copy_table(state)) end
    function workflow.select_stage(id)
        if not find(id) then return Pipeline.fail("unknown_stage", "Unknown pipeline stage.", "stage_id") end
        state.selected_stage_id = id
        return workflow.get_snapshot()
    end
    function workflow.list_rulesets() return ReaForm.registries.rulesets.list_rulesets() end
    function workflow.list_transforms(id)
        local stage = find(id or "transform")
        if not stage then return Pipeline.fail("unknown_stage", "Unknown pipeline stage.") end
        return ReaForm.registries.transforms.list_transforms({ ruleset_id = stage.ruleset_id })
    end
    function workflow.configure(id, patch)
        local stage, index = find(id)
        if not stage then return Pipeline.fail("unknown_stage", "Unknown pipeline stage.") end
        if type(patch) ~= "table" then return Pipeline.fail("invalid_settings", "Settings must be a table.") end
        local next_state = Validation.copy_table(state)
        local candidate = next_state.stages[index]
        for key, value in pairs(patch) do
            if key ~= "ruleset_id" and key ~= "transform_id" and key ~= "parameters" then
                return Pipeline.fail("invalid_settings", "Unsupported stage setting: " .. tostring(key))
            end
            if key == "transform_id" and stage.kind ~= "transform" then
                return Pipeline.fail("invalid_settings", "Only the Transform stage accepts a transform id.")
            end
            -- Validate before copying a possibly cyclic value.
            candidate[key] = value
        end
        local checked = Pipeline.validate(next_state)
        if not checked.ok then return checked end
        candidate = checked.data.stages[index]
        local resolved = ReaForm.resolve_ruleset(candidate.ruleset_id)
        if not resolved.ok then return resolved end
        candidate.ruleset_id = resolved.data.id
        if candidate.kind == "transform" and candidate.transform_id then
            local transform = ReaForm.resolve_transform(candidate.transform_id)
            if patch.transform_id ~= nil and (not transform.ok or transform.data.ruleset_id ~= candidate.ruleset_id) then
                return Pipeline.fail("transform_ruleset_mismatch", "Choose a transform belonging to this stage's ruleset.")
            end
            if not transform.ok or transform.data.ruleset_id ~= candidate.ruleset_id then candidate.transform_id = nil end
        end
        if not same(stage, candidate) then
            state.stages[index] = candidate
            invalidate(index)
        end
        return workflow.get_snapshot()
    end

    local function input_for(index)
        if index == 1 then return Result.ok(nil) end
        local parent = state.stages[index - 1]
        if parent.status ~= "success" or not parent.output_object_id then
            return Pipeline.fail("stale_input", "Run the preceding stage successfully before this stage.", parent.id)
        end
        return ReaForm.registries.objects.get_object(parent.output_object_id)
    end
    function workflow.can_run(id)
        local stage, index = find(id)
        if not stage then return false end
        if stage.kind == "transform" and not stage.transform_id then return false end
        return input_for(index).ok
    end

    local function store_material(stage, object, input, run_id)
        if type(object) ~= "table" then return Pipeline.fail("invalid_output", "Stage must produce a musical object.") end
        local material = Validation.copy_table(object)
        local original_id = material.id
        repeat material.id = Ids.generate("pipeline_object")
        until not ReaForm.registries.objects.get_object(material.id).ok
        material.ruleset_scope = stage.ruleset_id
        material.created_by_module = "pipeline_workflow"
        material.source = "pipeline"
        material.metadata = material.metadata or {}
        material.metadata.pipeline = { pipeline_id = state.id, stage_id = stage.id, run_id = run_id,
            source_object_id = original_id, input_object_id = input and input.id }
        if input then
            material.parent_ids = { input.id }
            material.transformations_applied = Validation.copy_table(input.transformations_applied or {})
            material.transformations_applied[#material.transformations_applied + 1] = stage.transform_id
        end
        local stored = ReaForm.registries.objects.create_object(material.object_type or material.type, material)
        if not stored.ok then return stored end
        if input then
            local related = ReaForm.registries.relationships.create_relationship("transforms_from", stored.data.id, input.id,
                { pipeline_id = state.id, stage_id = stage.id, run_id = run_id, transform_id = stage.transform_id })
            if not related.ok then return related end
        end
        return stored
    end

    function workflow.run_stage(id)
        local stage, index = find(id)
        if not stage then return Pipeline.fail("unknown_stage", "Unknown pipeline stage.") end
        local input = input_for(index)
        if not input.ok then return input end
        invalidate(index)
        local run_id = Ids.generate("pipeline_run")
        local function failed(result)
            stage.status = "error"
            stage.last_error = Validation.copy_table(result.errors[1])
            stage.history[#stage.history + 1] = { run_id = run_id, status = "error", error = stage.last_error,
                ruleset_id = stage.ruleset_id, transform_id = stage.transform_id,
                parameters = Validation.copy_table(stage.parameters), input_object_id = input.data and input.data.id }
            return result
        end
        local resolved = ReaForm.resolve_ruleset(stage.ruleset_id)
        if not resolved.ok then return failed(resolved) end
        local ruleset = resolved.data
        if input.data and not contains(ruleset.object_types or ruleset.supported_object_types, input.data.object_type) then
            return failed(Pipeline.fail("incompatible_input", "The preceding stage's object type is not supported by this ruleset."))
        end
        local context = Validation.copy_table(stage.parameters)
        context.target = Validation.copy_table(input.data)
        context.pipeline_id, context.stage_id, context.run_id = state.id, stage.id, run_id
        local executed
        if stage.kind == "generate" then
            executed = ReaForm.generate(ruleset, context)
        elseif stage.kind == "transform" then
            local transform = ReaForm.resolve_transform(stage.transform_id)
            if not transform.ok then return failed(transform) end
            if transform.data.ruleset_id ~= ruleset.id or not contains(transform.data.input_types, input.data.object_type) then
                return failed(Pipeline.fail("incompatible_transform", "Transform ruleset or input type does not match this stage."))
            end
            executed = ReaForm.apply_transform(transform.data, Validation.copy_table(input.data), context)
            if executed.ok and (type(executed.data.output) ~= "table"
                or not contains(transform.data.output_types, executed.data.output.object_type or executed.data.output.type)) then
                return failed(Pipeline.fail("invalid_output_type", "Transform produced an undeclared output type."))
            end
        else
            executed = ReaForm.evaluate(ruleset, context)
        end
        if not executed.ok then return failed(executed) end
        local output
        if stage.kind == "evaluate" then
            output = ReaForm.registries.analyses.store_analysis({ target_id = input.data.id, ruleset_id = ruleset.id,
                pipeline_id = state.id, stage_id = stage.id, run_id = run_id, result = executed.data })
        else
            local material = stage.kind == "generate" and executed.data.generated or executed.data.output
            if type(material) ~= "table" or not contains(ruleset.object_types or ruleset.supported_object_types,
                material.object_type or material.type) then
                return failed(Pipeline.fail("invalid_output_type", "Stage produced an object outside its ruleset."))
            end
            output = store_material(stage, material, input.data, run_id)
        end
        if not output.ok then return failed(output) end
        stage.status, stage.last_error = "success", nil
        if stage.kind == "evaluate" then stage.analysis_id = output.data.id
        else stage.output_object_id = output.data.id end
        stage.history[#stage.history + 1] = {
            run_id = run_id, status = "success", ruleset_id = ruleset.id, transform_id = stage.transform_id,
            parameters = Validation.copy_table(stage.parameters), input_object_id = input.data and input.data.id,
            output_object_id = stage.kind ~= "evaluate" and output.data.id or nil,
            analysis_id = stage.kind == "evaluate" and output.data.id or nil,
            warnings = Validation.copy_table(executed.warnings), completed_at = Ids.timestamp(),
        }
        return Result.ok(Validation.copy_table(stage), executed.warnings)
    end
    function workflow.run_all()
        for _, kind in ipairs(Pipeline.ORDER) do
            local result = workflow.run_stage(kind)
            if not result.ok then return result end
        end
        return workflow.get_snapshot()
    end
    function workflow.inspect(id, history_index)
        local stage = find(id or state.selected_stage_id)
        if not stage then return Pipeline.fail("unknown_stage", "Unknown pipeline stage.") end
        local record = stage
        if history_index ~= nil then
            record = stage.history[history_index]
            if type(record) ~= "table" then return Pipeline.fail("unknown_run", "Unknown stage run.") end
        end
        local result = { stage = Validation.copy_table(stage), run = Validation.copy_table(record) }
        if record.output_object_id then
            result.material = ReaForm.registries.objects.get_object(record.output_object_id).data
        end
        if record.analysis_id then
            for _, analysis in ipairs(ReaForm.registries.analyses.list_analyses().data) do
                if analysis.id == record.analysis_id then result.analysis = analysis end
            end
        end
        return Result.ok(result)
    end
    function workflow.save(path)
        if not Validation.is_non_empty_string(path) then return Pipeline.fail("invalid_path", "Choose a save path.") end
        return ReaForm.persistence.save_project(path, { pipeline = state })
    end
    function workflow.load(path)
        if not Validation.is_non_empty_string(path) then return Pipeline.fail("invalid_path", "Choose a load path.") end
        local saved = ReaForm.persistence.load_project(path)
        if not saved.ok then return saved end
        local metadata = saved.data.metadata
        local checked = Pipeline.validate(type(metadata) == "table" and metadata.pipeline or nil)
        if not checked.ok then return checked end
        local imported = ReaForm.import_project(saved.data)
        if not imported.ok then return imported end
        state = checked.data
        -- Never trust a saved execution cache against newly loaded code.
        invalidate(1)
        return workflow.get_snapshot()
    end
    return Result.ok(workflow)
end

return Workflow
