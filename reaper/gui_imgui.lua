-- reaper/gui_imgui.lua
-- ReaImGui renderer for ReaForm.
-- Replaces the manual gfx renderer in reaper/gui_main.lua with a proper
-- ImGui-based window that follows the active REAPER theme.
--
-- Requires: ReaImGui 0.9+ (install via ReaPack).
-- Requires REAPER 6.44+ with the ReaImGui extension.
--
-- Module dependencies:
--   reaform.workflows.session_workflow
--   reaform.utils.result
--   reaper.theme_adapter
--   reaper.imgui_style
--   reaper.gui_presenter

local function get_script_directory()
    local source = debug.getinfo(1, "S").source
    if type(source) ~= "string" or source:sub(1, 1) ~= "@" then
        return "."
    end
    local script_path = source:sub(2)
    local normalized  = script_path:gsub("\\", "/")
    local directory   = normalized:match("^(.*)/[^/]+$")
    return directory or "."
end

local function get_repository_root(script_directory)
    local root = script_directory:gsub("/reaper$", "")
    return root ~= "" and root or "."
end

local function prepend_package_path(base_directory)
    package.path = table.concat({
        base_directory .. "/?.lua",
        base_directory .. "/?/init.lua",
        "./?.lua",
        "./?/init.lua",
        package.path,
    }, ";")
end

prepend_package_path(get_repository_root(get_script_directory()))

local SessionWorkflow = require("reaform.workflows.session_workflow")
local Result          = require("reaform.utils.result")
local ThemeAdapter    = require("reaper.theme_adapter")
local ImGuiStyle      = require("reaper.imgui_style")
local GuiPresenter    = require("reaper.gui_presenter")
local ImGuiApi        = require("reaper.imgui_api")

local GuiImGui = {}

-- ─── Layout constants ─────────────────────────────────────────────────────────

local CONTROLS_PANEL_WIDTH = 380     -- left-panel fixed width in pixels
local SECTION_SPACING      = 10      -- vertical gap between UI sections
local BUTTON_HEIGHT        = 26      -- default action button height

-- ─── Internal rendering helpers ──────────────────────────────────────────────

-- Render a section heading (label + separator).
local function render_section_header(ctx, reaper_api, label)
    reaper_api.ImGui_Text(ctx, label)
    reaper_api.ImGui_Separator(ctx)
end

-- Render a cycle-selector row: [<] [>] label.
-- Returns "prev", "next", or nil depending on which button was clicked.
local function render_cycle_row(ctx, reaper_api, label, id, can_cycle)
    local clicked = nil

    if not can_cycle then
        reaper_api.ImGui_BeginDisabled(ctx, true)
    end

    if reaper_api.ImGui_Button(ctx, "< ##" .. id .. "_prev", 22, BUTTON_HEIGHT) then
        clicked = "prev"
    end
    reaper_api.ImGui_SameLine(ctx)

    if reaper_api.ImGui_Button(ctx, "> ##" .. id .. "_next", 22, BUTTON_HEIGHT) then
        clicked = "next"
    end

    if not can_cycle then
        reaper_api.ImGui_EndDisabled(ctx)
    end
    reaper_api.ImGui_SameLine(ctx)
    reaper_api.ImGui_TextWrapped(ctx, label)

    return clicked
end

-- ─── Panel renderers ─────────────────────────────────────────────────────────

-- Render the left-hand controls panel: ruleset picker, actions, transform picker.
function GuiImGui.render_controls_panel(app, vm, panel_width, panel_height)
    local ctx        = app.ctx
    local reaper_api = app.api or rawget(_G, "reaper")
    panel_width = panel_width or CONTROLS_PANEL_WIDTH
    panel_height = panel_height or 0

    -- Zero height fills the remaining vertical space in the side-by-side
    -- layout; narrow windows use a fixed-height controls panel above output.
    if reaper_api.ImGui_BeginChild(ctx, "##controls", panel_width, panel_height, 0, 0) then

        -- ── RuleSet section ──────────────────────────────────────────────────
        render_section_header(ctx, reaper_api, "RuleSet")
        reaper_api.ImGui_Dummy(ctx, 0, 2)

        local rs_action = render_cycle_row(
            ctx, reaper_api, vm.ruleset_label, "rs", vm.can_cycle_ruleset)
        if rs_action == "prev" then
            GuiPresenter.cycle_ruleset(app.presenter_state, -1)
        elseif rs_action == "next" then
            GuiPresenter.cycle_ruleset(app.presenter_state, 1)
        end
        vm = GuiPresenter.get_view_model(app.presenter_state)

        reaper_api.ImGui_Dummy(ctx, 0, SECTION_SPACING)

        -- ── Action buttons ───────────────────────────────────────────────────
        render_section_header(ctx, reaper_api, "Actions")
        reaper_api.ImGui_Dummy(ctx, 0, 2)

        local content_width = reaper_api.ImGui_GetContentRegionAvail(ctx)
        local btn_w = math.max(1, math.floor((content_width - 6) / 2))
        reaper_api.ImGui_BeginDisabled(ctx, not vm.can_generate)
        if reaper_api.ImGui_Button(ctx, "Generate", btn_w, BUTTON_HEIGHT) then
            GuiPresenter.generate(app.presenter_state, {})
        end
        reaper_api.ImGui_EndDisabled(ctx)
        vm = GuiPresenter.get_view_model(app.presenter_state)
        reaper_api.ImGui_SameLine(ctx)
        reaper_api.ImGui_BeginDisabled(ctx, not vm.can_evaluate)
        if reaper_api.ImGui_Button(ctx, "Evaluate", btn_w, BUTTON_HEIGHT) then
            GuiPresenter.evaluate(app.presenter_state, {})
        end
        reaper_api.ImGui_EndDisabled(ctx)

        reaper_api.ImGui_Dummy(ctx, 0, SECTION_SPACING)

        -- ── Transform section ────────────────────────────────────────────────
        render_section_header(ctx, reaper_api, "Transform")
        reaper_api.ImGui_Dummy(ctx, 0, 2)

        local tr_action = render_cycle_row(
            ctx, reaper_api, vm.transform_label, "tr", vm.can_cycle_transform)
        if tr_action == "prev" then
            GuiPresenter.cycle_transform(app.presenter_state, -1)
        elseif tr_action == "next" then
            GuiPresenter.cycle_transform(app.presenter_state, 1)
        end

        reaper_api.ImGui_Dummy(ctx, 0, 4)

        if not vm.can_apply_transform then
            reaper_api.ImGui_BeginDisabled(ctx, true)
        end
        if reaper_api.ImGui_Button(ctx, "Apply Transform", content_width, BUTTON_HEIGHT) then
            GuiPresenter.apply_transform(app.presenter_state)
        end
        if not vm.can_apply_transform then
            reaper_api.ImGui_EndDisabled(ctx)
        end

        reaper_api.ImGui_EndChild(ctx)
    end
end

-- Render the right-hand output panel: scrollable structured output.
function GuiImGui.render_output_panel(app, vm)
    local ctx        = app.ctx
    local reaper_api = app.api or rawget(_G, "reaper")
    if reaper_api.ImGui_BeginChild(ctx, "##output", 0, 0, 0, 0) then
        render_section_header(ctx, reaper_api, "Output")
        reaper_api.ImGui_Dummy(ctx, 0, 2)

        -- Status indicator on the same row as separator.
        if vm.status == "error" then
            reaper_api.ImGui_TextDisabled(ctx, "(last action failed)")
        end

        -- Scrollable output region.
        if reaper_api.ImGui_BeginChild(ctx, "##output_scroll", 0, 0, 0, 0) then
            for _, line in ipairs(vm.output_lines) do
                reaper_api.ImGui_Text(ctx, tostring(line))
            end
            reaper_api.ImGui_EndChild(ctx)
        end
        reaper_api.ImGui_EndChild(ctx)
    end
end

-- ─── Frame loop ───────────────────────────────────────────────────────────────

-- Render one complete frame: refresh theme, apply style, draw window content.
function GuiImGui.render_frame(app)
    local reaper_api = app.api or rawget(_G, "reaper")
    local ctx        = app.ctx
    if ctx == nil or reaper_api == nil then
        return
    end

    local font=ThemeAdapter.push_font(app.theme_state,reaper_api,ctx)
    -- Refresh theme tokens when the active REAPER theme has changed.
    ThemeAdapter.refresh_if_needed(app.theme_state, reaper_api, nil)
    local tokens = app.theme_state.tokens

    -- Push style colors and vars before the main window Begin call.
    local color_count = ImGuiStyle.apply_theme_tokens(ctx, reaper_api, tokens)
    local var_count   = ImGuiStyle.apply_context_defaults(ctx, reaper_api)

    -- Set the initial window size on first display.
    reaper_api.ImGui_SetNextWindowSize(ctx, app.width, app.height,
        reaper_api.ImGui_Cond_FirstUseEver())

    local visible, open = reaper_api.ImGui_Begin(ctx, app.title, true)
    app.open = open

    if visible then
        -- Get the view-model snapshot for this frame.
        local vm = GuiPresenter.get_view_model(app.presenter_state)

        -- Left controls panel.
        local avail_w = reaper_api.ImGui_GetContentRegionAvail(ctx)
        local stacked = avail_w < 760
        GuiImGui.render_controls_panel(app, vm,
            stacked and 0 or CONTROLS_PANEL_WIDTH, stacked and 260 or 0)
        if not stacked then
            reaper_api.ImGui_SameLine(ctx)
        end

        -- Right output panel fills the remaining width.
        GuiImGui.render_output_panel(app, GuiPresenter.get_view_model(app.presenter_state))
        reaper_api.ImGui_End(ctx)
    end

    -- Pop style after End (safe; the window has already been finalized).
    reaper_api.ImGui_PopStyleColor(ctx, color_count)
    reaper_api.ImGui_PopStyleVar(ctx, var_count)
    if font then reaper_api.ImGui_PopFont(ctx) end
end

-- Deferred frame loop.  Called every REAPER timer tick via reaper.defer.
local function loop(app)
    local reaper_api = app.api or rawget(_G, "reaper")
    if reaper_api == nil then
        return
    end

    GuiImGui.render_frame(app)

    if app.open then
        reaper_api.defer(function() loop(app) end)
    else
        if app.ctx ~= nil then
            -- ReaImGui releases unused contexts automatically (no DestroyContext
            -- in the pinned 0.9 API). Stop deferring and release our reference.
            app.ctx = nil
        end
    end
end

-- ─── Public API ───────────────────────────────────────────────────────────────

-- Create the app state table without opening the ImGui window.
-- options:
--   reset_state       (bool, default true)  — reset workflow registries on start
--   bootstrap_builtins (bool, default true)  — register built-in rulesets
--   width             (number, default 980) — initial window width
--   height            (number, default 700) — initial window height
--   title             (string)              — window title override
--
-- Returns a Result; on success .data is the app state table.
function GuiImGui.create_app(options)
    options = options or {}

    local workflow_result = SessionWorkflow.create({
        reset_state       = options.reset_state ~= false,
        bootstrap_builtins = options.bootstrap_builtins ~= false,
    })
    if not workflow_result.ok then
        return workflow_result
    end

    local workflow = workflow_result.data

    local presenter_result = GuiPresenter.build_initial_state(workflow, {
        title = options.title,
    })
    if not presenter_result.ok then
        return presenter_result
    end

    local app = {
        title           = options.title or presenter_result.data.title or "ReaForm",
        width           = options.width  or 980,
        height          = options.height or 700,
        workflow        = workflow,
        presenter_state = presenter_result.data,
        theme_state     = ThemeAdapter.new_state(),
        ctx             = nil,   -- set by run()
        open            = false,
    }

    local warnings = Result.merge_warnings(
        workflow_result.warnings, presenter_result.warnings)
    return Result.ok(app, warnings)
end

-- Entry point: create the workflow, open the ImGui window, and start the loop.
-- options: same as create_app.
function GuiImGui.run(options)
    local reaper_api = rawget(_G, "reaper")
    if reaper_api == nil then
        error("REAPER reaper API is required to run reaper/gui_imgui.lua", 2)
    end

    -- Verify ReaImGui is installed before attempting anything further.
    if type(reaper_api.ImGui_CreateContext) ~= "function" then
        reaper_api.MB(
            "ReaImGui is not installed.\n\nPlease install it via ReaPack:\n"
            .. "Extensions > ReaPack > Browse packages > search 'ReaImGui'",
            "ReaForm — missing dependency",
            0
        )
        return
    end

    local loaded, api = pcall(ImGuiApi.load, reaper_api, "0.9")
    if not loaded then
        reaper_api.MB("ReaForm requires ReaImGui 0.9 or newer.\n\n" .. tostring(api),
            "ReaForm — incompatible dependency", 0)
        return
    end

    local created = GuiImGui.create_app(options)
    if not created.ok then
        local msg = created.errors and created.errors[1]
            and created.errors[1].message or "Failed to create ReaForm app."
        reaper_api.MB(msg, "ReaForm — startup error", 0)
        return
    end

    local app = created.data
    app.api = api
    reaper_api = api
    app.ctx  = reaper_api.ImGui_CreateContext(app.title)
    app.open = true

    -- Perform an initial theme load before the first frame.
    ThemeAdapter.refresh_if_needed(app.theme_state, reaper_api, nil)

    reaper_api.defer(function() loop(app) end)
    return app
end

-- ─── Standalone entry ─────────────────────────────────────────────────────────

if ... == nil then
    GuiImGui.run()
end

return GuiImGui
