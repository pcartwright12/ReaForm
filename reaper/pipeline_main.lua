-- Run this script in REAPER with ReaImGui 0.10+ and stackedit_reaimgui.
local source = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/")
local directory = source:match("^(.*)/[^/]+$") or "."
local root = directory:gsub("/reaper$", "")
package.path = root .. "/?.lua;" .. root .. "/?/init.lua;" .. package.path

local Workflow = require("reaform.workflows.pipeline_workflow")
local Graph = require("reaper.pipeline_graph")
local Api = require("reaper.imgui_api")
local Theme = require("reaper.theme_adapter")
local Style = require("reaper.imgui_style")
local Presenter = require("reaper.gui_presenter")
local Result = require("reaform.utils.result")
local Persistence = require("reaform.core.persistence")
local Pipeline = require("reaform.core.pipeline")
local PipelineGui = {}

local function show_result(app, result, message)
    app.message = result.ok and message or (result.errors[1] and result.errors[1].message or "Action failed.")
end

function PipelineGui.create_app(options)
    options = options or {}
    local created = Workflow.create(options)
    if not created.ok then return created end
    return Result.ok({ workflow = created.data, parameter_text = {}, history_selection = {},
        path = options.path or root .. "/pipeline_state_session.json", theme = Theme.new_state(),
        message = "Select a stage to configure or inspect it. Run Pipeline executes all three stages.",
        width = options.width or 1100, height = options.height or 760, open = true })
end

local function inspector(app)
    local api, ctx = app.api, app.ctx
    local snapshot = app.workflow.get_snapshot().data
    local detail = app.workflow.inspect(snapshot.selected_stage_id).data
    local stage = detail.stage
    api.ImGui_Separator(ctx)
    api.ImGui_Text(ctx, "Selected stage: " .. stage.kind .. " (" .. stage.status .. ")")
    api.ImGui_TextWrapped(ctx, "Changing settings keeps previous output for inspection and marks dependent results stale.")

    if api.ImGui_BeginCombo(ctx, "Ruleset", stage.ruleset_id) then
        for _, ruleset in ipairs(app.workflow.list_rulesets().data or {}) do
            if api.ImGui_Selectable(ctx, ruleset.name .. "##" .. ruleset.id, ruleset.id == stage.ruleset_id) then
                show_result(app, app.workflow.configure(stage.id, { ruleset_id = ruleset.id }), "Ruleset updated.")
            end
        end
        api.ImGui_EndCombo(ctx)
    end
    -- Refresh after edits before rendering transform choices and enabled state.
    detail = app.workflow.inspect(stage.id).data
    stage = detail.stage
    if stage.kind == "transform" then
        local transforms = app.workflow.list_transforms(stage.id).data or {}
        if #transforms == 0 then api.ImGui_TextWrapped(ctx, "This ruleset has no transforms. Choose one that provides a compatible transform.") end
        if api.ImGui_BeginCombo(ctx, "Transform", stage.transform_id or "Choose a transform") then
            for _, transform in ipairs(transforms) do
                if api.ImGui_Selectable(ctx, transform.id, transform.id == stage.transform_id) then
                    show_result(app, app.workflow.configure(stage.id, { transform_id = transform.id }), "Transform updated.")
                end
            end
            api.ImGui_EndCombo(ctx)
        end
    end
    local parameter_text = app.parameter_text[stage.id] or Persistence.encode_value(stage.parameters).data
    local _, edited = api.ImGui_InputText(ctx, "Parameters (JSON object)", parameter_text)
    app.parameter_text[stage.id] = edited
    if api.ImGui_Button(ctx, "Apply Parameters") then
        local parsed = Persistence.decode_value(edited)
        if parsed.ok then
            if type(parsed.data) ~= "table" then parsed = Pipeline.fail("invalid_parameters", "Parameters must be a JSON object.")
            else parsed = app.workflow.configure(stage.id, { parameters = parsed.data }) end
        end
        show_result(app, parsed, "Parameters updated.")
    end
    api.ImGui_SameLine(ctx)
    api.ImGui_BeginDisabled(ctx, not app.workflow.can_run(stage.id))
    if api.ImGui_Button(ctx, "Run Selected Stage") then
        show_result(app, app.workflow.run_stage(stage.id), "Stage completed.")
    end
    api.ImGui_EndDisabled(ctx)
    local current = app.workflow.inspect(stage.id).data
    local selected_run = app.history_selection[stage.id]
    if api.ImGui_BeginCombo(ctx, "Inspect run", selected_run and ("Run " .. selected_run) or "Current output") then
        if api.ImGui_Selectable(ctx, "Current output", selected_run == nil) then app.history_selection[stage.id] = nil end
        for index, run in ipairs(current.stage.history) do
            if api.ImGui_Selectable(ctx, "Run " .. index .. " — " .. run.status, selected_run == index) then
                app.history_selection[stage.id] = index
            end
        end
        api.ImGui_EndCombo(ctx)
    end
    detail = app.workflow.inspect(stage.id, app.history_selection[stage.id]).data or current
    local output = { configuration = { ruleset_id = detail.stage.ruleset_id,
        transform_id = detail.stage.transform_id, parameters = detail.stage.parameters },
        status = detail.stage.status, previous_runs = #detail.stage.history,
        inspected_run = detail.run, material = detail.material, analysis = detail.analysis, error = detail.stage.last_error }
    if api.ImGui_BeginChild(ctx, "##stage_output", 0, 0, 0, 0) then
        for _, line in ipairs(Presenter.format_result("Stage output", output)) do
            api.ImGui_Text(ctx, line)
        end
        api.ImGui_EndChild(ctx)
    end
end

function PipelineGui.render_frame(app)
    local api, ctx = app.api, app.ctx
    local font=Theme.push_font(app.theme,api,ctx)
    local tokens = Theme.refresh_if_needed(app.theme, api).tokens
    local colors = Style.apply_theme_tokens(ctx, api, tokens)
    local vars = Style.apply_context_defaults(ctx, api)
    api.ImGui_SetNextWindowSize(ctx, app.width, app.height, api.ImGui_Cond_FirstUseEver())
    local visible, open = api.ImGui_Begin(ctx, "ReaForm Pipeline", true)
    app.open = open
    if visible then
        if api.ImGui_Button(ctx, "Run Pipeline") then
            show_result(app, app.workflow.run_all(), "Pipeline completed.")
        end
        local _, path = api.ImGui_InputText(ctx, "Project file", app.path)
        app.path = path
        if api.ImGui_Button(ctx, "Save Pipeline") then show_result(app, app.workflow.save(app.path), "Pipeline saved.") end
        api.ImGui_SameLine(ctx)
        if api.ImGui_Button(ctx, "Load Pipeline") then
            local loaded = app.workflow.load(app.path)
            if loaded.ok then app.parameter_text, app.history_selection = {}, {} end
            show_result(app, loaded, "Pipeline loaded. Saved results are stale until rerun.")
        end
        api.ImGui_TextWrapped(ctx, app.message)
        if api.ImGui_BeginChild(ctx, "##pipeline_graph", 0, 230, 0, 0) then
            if app.mermaid.SetNextDiagramFont and font then
                app.mermaid.SetNextDiagramFont(ctx,app.theme.font,app.theme.size)
            end
            local selected, result = Graph.draw(ctx, app.workflow.get_snapshot().data, app.mermaid)
            if selected then app.workflow.select_stage(selected) end
            for _, diagnostic in ipairs(result.diagnostics or {}) do api.ImGui_TextWrapped(ctx, tostring(diagnostic)) end
            api.ImGui_EndChild(ctx)
        end
        inspector(app)
        api.ImGui_End(ctx)
    end
    api.ImGui_PopStyleVar(ctx, vars)
    api.ImGui_PopStyleColor(ctx, colors)
    if font then api.ImGui_PopFont(ctx) end
end

function PipelineGui.run(options)
    local host = rawget(_G, "reaper")
    assert(host, "Run reaper/pipeline_main.lua inside REAPER.")
    if type(host.ImGui_CreateContext) ~= "function" or type(host.ImGui_GetBuiltinPath) ~= "function" then
        host.MB("ReaForm Pipeline requires ReaImGui 0.10 or newer.", "ReaForm Pipeline", 0)
        return
    end
    -- stackedit's current positional builders use the 0.10 font/style API.
    local ok, api = pcall(Api.load, host, "0.10")
    if not ok then host.MB("ReaImGui 0.10 could not be loaded: " .. tostring(api), "ReaForm Pipeline", 0); return end
    local dependency = Graph.load(options)
    if not dependency.ok then host.MB(dependency.errors[1].message, "ReaForm Pipeline", 0); return end
    local created = PipelineGui.create_app(options)
    if not created.ok then host.MB(created.errors[1].message, "ReaForm Pipeline", 0); return end
    local app = created.data
    app.api, app.mermaid, app.ctx = api, dependency.data, api.ImGui_CreateContext("ReaForm Pipeline")
    local function loop()
        PipelineGui.render_frame(app)
        if app.open then api.defer(loop) else app.ctx = nil end
    end
    api.defer(loop)
    return app
end

if ... == nil then PipelineGui.run() end
return PipelineGui
