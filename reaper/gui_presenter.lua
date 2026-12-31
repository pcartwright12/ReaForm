-- reaper/gui_presenter.lua
-- View-model layer between the SessionWorkflow and the ImGui renderer.
-- Owns: display state, action dispatch, output formatting, view-model snapshot.
-- No REAPER or ImGui dependency; safe to require outside REAPER for tests.
-- Requires: reaform.utils.result, reaform.utils.validation

local Result     = require("reaform.utils.result")
local Validation = require("reaform.utils.validation")

local GuiPresenter = {}

-- ─── Output formatting (moved from reaper/gui_main.lua) ──────────────────────

local function format_scalar(value)
    if type(value) == "string" then
        return "\"" .. value .. "\""
    end
    return tostring(value)
end

local function serialize_lines(value, depth, lines, prefix)
    depth  = depth  or 0
    prefix = prefix or ""

    if depth > 3 then
        lines[#lines + 1] = prefix .. "..."
        return
    end

    if type(value) ~= "table" then
        lines[#lines + 1] = prefix .. format_scalar(value)
        return
    end

    local is_array = Validation.is_array(value)
    local keys = {}
    if is_array then
        for index = 1, math.min(#value, 8) do
            keys[#keys + 1] = index
        end
    else
        for key, _ in pairs(value) do
            keys[#keys + 1] = key
        end
        table.sort(keys, function(a, b)
            return tostring(a) < tostring(b)
        end)
    end

    lines[#lines + 1] = prefix .. (is_array and "[" or "{")
    for _, key in ipairs(keys) do
        local entry_prefix = prefix .. "  " .. (is_array and "- " or tostring(key) .. ": ")
        if type(value[key]) == "table" then
            lines[#lines + 1] = entry_prefix
            serialize_lines(value[key], depth + 1, lines, prefix .. "    ")
        else
            lines[#lines + 1] = entry_prefix .. format_scalar(value[key])
        end
    end
    if is_array and #value > #keys then
        lines[#lines + 1] = prefix .. "  - ..."
    end
    lines[#lines + 1] = prefix .. (is_array and "]" or "}")
end

-- Build a flat list of display lines from a successful result payload.
-- Exported so tests and alternative renderers can reuse it.
function GuiPresenter.format_result(title, payload, warnings)
    local lines = { title }
    if type(warnings) == "table" and #warnings > 0 then
        lines[#lines + 1] = "Warnings:"
        for _, warning in ipairs(warnings) do
            lines[#lines + 1] = "- " .. tostring(warning.code) .. ": " .. tostring(warning.message)
        end
    end
    serialize_lines(payload, 0, lines, "")
    return lines
end

-- Build a flat list of display lines from an error record.
-- Exported for reuse by the renderer.
function GuiPresenter.format_error(error_record)
    if type(error_record) ~= "table" then
        return { "No error details available." }
    end
    local lines = {
        "Error",
        tostring(error_record.code) .. ": " .. tostring(error_record.message),
    }
    if error_record.field ~= nil then
        lines[#lines + 1] = "Field: " .. tostring(error_record.field)
    end
    return lines
end

-- ─── Internal state helpers ───────────────────────────────────────────────────

local function clamp(value, lower, upper)
    if value < lower then return lower end
    if value > upper then return upper end
    return value
end

local function ruleset_label(rulesets, index)
    if #rulesets == 0 then
        return "None"
    end
    local rs = rulesets[index]
    local name = rs and tostring(rs.name or rs.id) or "?"
    return name .. " (" .. tostring(index) .. "/" .. tostring(#rulesets) .. ")"
end

local function transform_label(transforms, index)
    if #transforms == 0 then
        return "None"
    end
    local tr = transforms[index]
    local name = tr and tostring(tr.id) or "?"
    return name .. " (" .. tostring(index) .. "/" .. tostring(#transforms) .. ")"
end

local function set_output(app_state, lines)
    app_state.output_lines = Validation.ensure_array(lines)
    if #app_state.output_lines == 0 then
        app_state.output_lines = { "" }
    end
end

local function handle_result(app_state, title, result, payload_key)
    if result.ok then
        local payload = result.data
        if payload_key ~= nil and type(payload) == "table" then
            payload = payload[payload_key] or payload
        end
        set_output(app_state, GuiPresenter.format_result(title, payload, result.warnings))
        app_state.status = "ok"
    else
        local err = result.errors and result.errors[1]
        set_output(app_state, GuiPresenter.format_error(err))
        app_state.status = "error"
    end
end

-- ─── Public API ───────────────────────────────────────────────────────────────

-- Create the initial presenter state table.
-- workflow: the session workflow object from SessionWorkflow.create().data
-- options:  optional { width, height } overrides
-- Returns a Result; on success .data is the state table.
function GuiPresenter.build_initial_state(workflow, options)
    local settings = Validation.copy_table(options or {})

    local rulesets_result = workflow.list_rulesets()
    if not rulesets_result.ok then
        return rulesets_result
    end

    local rulesets = rulesets_result.data or {}
    local active_ruleset_id = nil

    if #rulesets > 0 then
        local selected = workflow.select_ruleset(rulesets[1].id)
        if not selected.ok then
            return selected
        end
        active_ruleset_id = selected.data.active_ruleset_id
    end

    local transforms_result = workflow.list_transforms()
    local transforms = (transforms_result.ok and transforms_result.data) or {}

    -- Resolve initial selected_ruleset_index from active_ruleset_id.
    local selected_ruleset_index = 1
    if Validation.is_non_empty_string(active_ruleset_id) then
        for i, rs in ipairs(rulesets) do
            if rs.id == active_ruleset_id then
                selected_ruleset_index = i
                break
            end
        end
    end

    local app_state = {
        workflow                 = workflow,
        active_ruleset_id        = active_ruleset_id,
        rulesets                 = rulesets,
        selected_ruleset_index   = selected_ruleset_index,
        transforms               = transforms,
        selected_transform_index = 1,
        output_lines             = { "ReaForm ready." },
        status                   = "ready",
        title                    = settings.title or "ReaForm",
    }

    return Result.ok(app_state, rulesets_result.warnings)
end

-- Sync the rulesets list from the workflow into app_state.
-- Returns a Result.
function GuiPresenter.refresh_rulesets(app_state)
    local listed = app_state.workflow.list_rulesets()
    if not listed.ok then
        return listed
    end
    app_state.rulesets = listed.data or {}
    app_state.selected_ruleset_index = clamp(
        app_state.selected_ruleset_index, 1, math.max(1, #app_state.rulesets))
    return listed
end

-- Sync the transforms list for the active ruleset into app_state.
-- Returns a Result.
function GuiPresenter.refresh_transforms(app_state)
    local listed = app_state.workflow.list_transforms()
    if not listed.ok then
        app_state.transforms = {}
        return listed
    end
    app_state.transforms = listed.data or {}
    app_state.selected_transform_index = clamp(
        app_state.selected_transform_index, 1, math.max(1, #app_state.transforms))
    return listed
end

-- Select a ruleset by its id or name string.
-- Updates app_state and output lines.  Returns a Result.
function GuiPresenter.select_ruleset(app_state, ruleset_reference)
    local selected = app_state.workflow.select_ruleset(ruleset_reference)
    if selected.ok then
        app_state.active_ruleset_id = selected.data.active_ruleset_id
        for i, rs in ipairs(app_state.rulesets) do
            if rs.id == app_state.active_ruleset_id then
                app_state.selected_ruleset_index = i
                break
            end
        end
        app_state.selected_transform_index = 1
        GuiPresenter.refresh_transforms(app_state)
        handle_result(app_state, "Active RuleSet", selected, nil)
    else
        handle_result(app_state, "Select RuleSet Failed", selected, nil)
    end
    return selected
end

-- Cycle the selected ruleset by delta (+1 or -1).
-- Wraps around the list.  Returns a Result.
function GuiPresenter.cycle_ruleset(app_state, delta)
    if #app_state.rulesets == 0 then
        return Result.ok({})
    end
    local new_index = ((app_state.selected_ruleset_index - 1 + delta)
        % #app_state.rulesets) + 1
    local ruleset = app_state.rulesets[new_index]
    return GuiPresenter.select_ruleset(app_state, ruleset.id)
end

-- Select a transform by its list index.
function GuiPresenter.select_transform(app_state, index)
    if #app_state.transforms == 0 then
        return
    end
    app_state.selected_transform_index = clamp(index, 1, #app_state.transforms)
end

-- Cycle the selected transform by delta (+1 or -1).
function GuiPresenter.cycle_transform(app_state, delta)
    if #app_state.transforms == 0 then
        return
    end
    local new_index = ((app_state.selected_transform_index - 1 + delta)
        % #app_state.transforms) + 1
    app_state.selected_transform_index = new_index
    local transform = app_state.transforms[new_index]
    set_output(app_state, {
        "Selected Transform",
        tostring(transform.id),
        "Ruleset: " .. tostring(transform.ruleset_id),
    })
    app_state.status = "ok"
end

-- Trigger the workflow generate action.
-- Returns a Result.
function GuiPresenter.generate(app_state, context)
    local generated = app_state.workflow.generate(context or {})
    GuiPresenter.refresh_transforms(app_state)
    handle_result(app_state, "Generate", generated, "generated_object")
    return generated
end

-- Trigger the workflow evaluate action.
-- Returns a Result.
function GuiPresenter.evaluate(app_state, context)
    local evaluated = app_state.workflow.evaluate(context or {})
    handle_result(app_state, "Evaluate", evaluated, "evaluation")
    return evaluated
end

-- Trigger the workflow apply_transform action on the currently selected transform.
-- Returns a Result.
function GuiPresenter.apply_transform(app_state)
    if #app_state.transforms == 0 then
        set_output(app_state, { "No transforms are available for the active ruleset." })
        app_state.status = "error"
        return Result.fail({ { code = "presenter.no_transforms",
                               message = "No transforms available.", severity = "error" } })
    end
    local transform = app_state.transforms[app_state.selected_transform_index]
    local transformed = app_state.workflow.apply_transform(transform.id)
    handle_result(app_state, "Transform", transformed, "transformed_object")
    return transformed
end

-- Return a read-only view-model snapshot for the renderer.
-- The renderer must not mutate the returned table.
function GuiPresenter.get_view_model(app_state)
    local rulesets   = app_state.rulesets   or {}
    local transforms = app_state.transforms or {}
    local rs_index   = app_state.selected_ruleset_index   or 1
    local tr_index   = app_state.selected_transform_index or 1
    local target = app_state.workflow.get_last_generated_object()
    local has_target = target.ok and type(target.data) == "table"

    return {
        title                    = app_state.title or "ReaForm",
        rulesets                 = Validation.copy_table(rulesets),
        ruleset_label            = ruleset_label(rulesets, rs_index),
        selected_ruleset_index   = rs_index,
        can_cycle_ruleset        = #rulesets > 1,
        transforms               = Validation.copy_table(transforms),
        transform_label          = transform_label(transforms, tr_index),
        selected_transform_index = tr_index,
        can_cycle_transform      = #transforms > 1,
        can_generate             = #rulesets > 0,
        can_evaluate             = #rulesets > 0 and has_target,
        can_apply_transform      = #transforms > 0 and has_target,
        output_lines             = Validation.copy_table(app_state.output_lines or {}),
        status                   = app_state.status or "ready",
    }
end

return GuiPresenter
