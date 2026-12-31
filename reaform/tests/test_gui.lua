local Gui = require("reaper.gui_imgui")
local Presenter = require("reaper.gui_presenter")
local Theme = require("reaper.theme_adapter")
local Color = require("reaper.color_utils")

local function app(options)
    local result = Gui.create_app(options)
    assert(result.ok, "GUI app creation failed")
    return result.data
end

-- Model ReaImGui's scope contract: false Begin/BeginChild already closes its
-- scope. This deliberately differs from upstream Dear ImGui's C++ behavior.
local function renderer_api(options)
    options = options or {}
    local state = { stack = {}, colors = 0, vars = 0, disabled = {}, children = {}, text = {} }
    local api = {}
    setmetatable(api, { __index = function(_, name)
        if name:match("^ImGui_Col_") or name:match("^ImGui_StyleVar_") then
            return function() return name end
        end
        error("Unexpected API access: " .. name)
    end })
    function api.ImGui_PushStyleColor(_, _, color)
        assert(math.type(color) == "integer", "style color must be packed RGBA")
        state.colors = state.colors + 1
    end
    function api.ImGui_PopStyleColor(_, n) state.colors = state.colors - n end
    function api.ImGui_PushStyleVar() state.vars = state.vars + 1 end
    function api.ImGui_PopStyleVar(_, n) state.vars = state.vars - n end
    function api.ImGui_Cond_FirstUseEver() return 4 end
    function api.ImGui_SetNextWindowSize() end
    function api.ImGui_Begin()
        if options.visible == false then return false, options.open ~= false end
        state.stack[#state.stack + 1] = "window"
        return true, options.open ~= false
    end
    function api.ImGui_End()
        assert(table.remove(state.stack) == "window", "unbalanced window scope")
    end
    function api.ImGui_BeginChild(_, id, w, h, flags)
        assert(type(flags) == "number", "BeginChild requires numeric child flags")
        state.children[id] = { w = w, h = h }
        if options.hidden_child == id then return false end
        state.stack[#state.stack + 1] = id
        return true
    end
    function api.ImGui_EndChild()
        local id = table.remove(state.stack)
        assert(id and id ~= "window", "unbalanced child scope")
    end
    function api.ImGui_GetContentRegionAvail()
        local in_controls = state.stack[#state.stack] == "##controls"
        return in_controls and 364 or (options.width or 980), options.height or 600
    end
    function api.ImGui_BeginDisabled(_, disabled)
        state.disabled[#state.disabled + 1] = disabled
    end
    function api.ImGui_EndDisabled()
        assert(#state.disabled > 0, "unbalanced disabled scope")
        table.remove(state.disabled)
    end
    function api.ImGui_Button(_, label)
        for _, disabled in ipairs(state.disabled) do
            if disabled then return false end
        end
        if options.click == label then options.click = nil; return true end
        return false
    end
    function api.ImGui_Text(_, text) state.text[#state.text + 1] = text end
    api.ImGui_TextWrapped = api.ImGui_Text
    api.ImGui_TextDisabled = api.ImGui_Text
    function api.ImGui_Separator() end
    function api.ImGui_Dummy() end
    function api.ImGui_SameLine() end
    function api.GetThemeColor() return -1 end
    return api, state
end

local function frame(options)
    local instance = app()
    local api, state = renderer_api(options)
    instance.api, instance.ctx = api, {}
    Gui.render_frame(instance)
    assert(#state.stack == 0, "frame leaked a window scope")
    assert(#state.disabled == 0, "frame leaked a disabled scope")
    assert(state.colors == 0 and state.vars == 0, "frame leaked style pushes")
    return instance, state
end

local tests = {
    function()
        local Font=require("reaper.theme_font")
        local bytes=string.pack("<i4i4i4i4i4BB",-15,0,0,0,700,1,0)..string.rep(string.char(0),6).."Calibri"..string.char(0)
        local hex=bytes:gsub(".",function(ch) return string.format("%02X",ch:byte()) end)
        local spec=Font.parse("lb_font2="..hex)
        assert(spec.name=="Calibri" and spec.bold and spec.italic and spec.size==15)
        assert(not Font.parse("lb_font=BAD"))
        local path="first"
        local saved=Font.read
        local reads,attached,detached=0,0,0
        Font.read=function(file) reads=reads+1; if file=="first" then return spec end end
        local api={theme_path=function() return path end,
            ImGui_FontFlags_Bold=function() return 1 end,ImGui_FontFlags_Italic=function() return 2 end,
            ImGui_CreateFont=function(name,flags) assert(name=="Calibri" and flags==3);return {} end,
            ImGui_Attach=function() attached=attached+1 end,ImGui_Detach=function() detached=detached+1 end,
            ImGui_PushFont=function(_,_,size) assert(size==15) end}
        local state,ctx=Theme.new_state(),{}
        assert(Theme.push_font(state,api,ctx) and Theme.push_font(state,api,ctx))
        path="second"
        assert(not Theme.push_font(state,api,ctx) and not state.font)
        Font.read=saved
        assert(reads==2 and attached==1 and detached==1)
    end,
    function()
        local workbench=require("reaper.composition_workbench")
        local colors={col_main_bg=0x202020,col_main_text=0xEEEEEE,col_toolbar_text_on=0xFFEE55}
        local app={theme=Theme.new_state(),api={GetThemeColor=function(k) return colors[k] or -1 end}}
        local a=workbench.tokens(app)
        assert(app.theme.graph.canvas==0x202020FF and app.theme.graph.text==0xEEEEEEFF)
        assert(a==workbench.tokens(app))
        colors.col_main_bg,colors.col_main_text=0xFFFFFF,0
        assert(workbench.tokens(app)~=a and app.theme.graph.text==0x000000FF)
        assert(app.theme.graph.canvas==0xFFFFFFFF)
    end,
    function()
        local instance = app()
        local vm = Presenter.get_view_model(instance.presenter_state)
        assert(#vm.rulesets == require("main").builtin_count() and vm.can_cycle_ruleset and vm.can_generate)
        assert(not vm.can_evaluate and not vm.can_apply_transform)
        vm.rulesets[1].name = "changed"
        vm.output_lines[1] = "changed"
        local fresh = Presenter.get_view_model(instance.presenter_state)
        assert(fresh.rulesets[1].name ~= "changed" and fresh.output_lines[1] ~= "changed")
    end,
    function()
        local state = app().presenter_state
        for _, ruleset in ipairs(state.rulesets) do
            assert(Presenter.select_ruleset(state, ruleset.id).ok)
            assert(not Presenter.get_view_model(state).can_apply_transform)
            assert(Presenter.generate(state, {}).ok, "generate: " .. ruleset.id)
            local vm = Presenter.get_view_model(state)
            assert(vm.can_evaluate)
            assert(Presenter.evaluate(state, {}).ok, "evaluate: " .. ruleset.id)
            if #vm.transforms > 0 then
                assert(vm.can_apply_transform)
                assert(Presenter.apply_transform(state).ok, "transform: " .. ruleset.id)
                assert(state.output_lines[1] == "Transform" and state.status == "ok")
            else
                assert(not vm.can_apply_transform)
                local transformed = Presenter.apply_transform(state)
                assert(not transformed.ok and transformed.errors[1].code == "presenter.no_transforms")
            end
        end
    end,
    function()
        local tokens = Theme.derive_missing_tokens(Theme.build_tokens(nil))
        for _, name in ipairs({ "tab_bg", "tab_hover", "tab_active", "title_bg", "title_bg_active" }) do
            assert(Color.contrast_ratio(tokens.text, tokens[name]) >= 4.5, name .. " text contrast")
        end
    end,
    function()
        local colors = { col_main_bg = 0x333333 - 0x80000000, col_main_text = 0xDDDDDD,
            col_main_editbk = 0x323232, col_buttonbg = 0xCCCCCC - 0x80000000, col_tracklistbg = 0x202020 }
        local sampled = Theme.read_reaper_theme({ GetThemeColor = function(key) return colors[key] or -1 end })
        local tokens = Theme.derive_missing_tokens(Theme.build_tokens(sampled))
        assert(math.abs(tokens.window_bg.r - 0.2) < 1e-8, "signed theme colors must retain RGB")
        for _, field in ipairs({ "window_bg", "panel_bg", "surface_bg", "button_bg", "header_bg", "tab_bg", "tab_hover", "tab_active", "title_bg_active" }) do
            assert(Color.contrast_ratio(tokens.text, tokens[field]) >= 4.5, field .. " live theme contrast")
        end
    end,
    function()
        local instance = app()
        local state = instance.presenter_state
        assert(Presenter.generate(state).ok)
        assert(Presenter.evaluate(state).ok)
        local generated = instance.workflow.get_last_generated_object().data
        assert(Presenter.select_ruleset(state, state.active_ruleset_id).ok)
        assert(instance.workflow.get_last_generated_object().data.id == generated.id,
            "reselecting the same ruleset should retain session results")
        assert(instance.workflow.get_last_evaluation().data ~= nil)

        assert(Presenter.select_ruleset(state, "serialism.basic_row").ok)
        assert(instance.workflow.get_last_generated_object().data == nil)
        assert(instance.workflow.get_last_evaluation().data == nil)
        local vm = Presenter.get_view_model(state)
        assert(not vm.can_evaluate and not vm.can_apply_transform,
            "changing rulesets must disable actions until new material exists")
        local stored = instance.workflow.list_objects()
        assert(stored.ok and #stored.data == 1 and stored.data[1].id == generated.id,
            "switching rulesets must preserve objects in the registry")
        local transformed = Presenter.apply_transform(state)
        assert(not transformed.ok and transformed.errors[1].code == "workflow.missing_transform_input")
        assert(Presenter.generate(state).ok)
        assert(Presenter.get_view_model(state).can_apply_transform)
    end,
    function()
        local state = app().presenter_state
        assert(Presenter.cycle_ruleset(state, -1).ok)
        assert(state.selected_ruleset_index == #state.rulesets)
        assert(Presenter.cycle_ruleset(state, 1).ok)
        assert(state.selected_ruleset_index == 1)
        assert(Presenter.select_ruleset(state, "serialism.basic_row").ok)
        Presenter.cycle_transform(state, -1)
        assert(state.selected_transform_index == #state.transforms)
        Presenter.cycle_transform(state, 1)
        assert(state.selected_transform_index == 1)
    end,
    function()
        local state = app().presenter_state
        assert(Presenter.select_ruleset(state, "serialism.basic_row").ok)
        assert(not Presenter.apply_transform(state).ok)
        assert(state.status == "error")
        assert(table.concat(state.output_lines, "\n"):find("workflow.missing_transform_input", 1, true))
        assert(Presenter.generate(state).ok)
        assert(state.status == "ok" and state.output_lines[1] == "Generate")
    end,
    function()
        local instance = app({ bootstrap_builtins = false })
        local vm = Presenter.get_view_model(instance.presenter_state)
        assert(vm.ruleset_label == "None" and vm.transform_label == "None")
        assert(not vm.can_generate and not vm.can_evaluate and not vm.can_apply_transform)
    end,
    function()
        local row = {}
        for i = 1, 100 do row[i] = i end
        local lines = Presenter.format_result("Result", row, { { code = "warning", message = "test" } })
        assert(#lines < 20 and table.concat(lines, "\n"):find("warning: test", 1, true))
        local cyclic = {}; cyclic.self = cyclic
        assert(#Presenter.format_result("Result", cyclic) < 20, "cyclic output should be bounded")
    end,
    function()
        local tokens = Theme.derive_missing_tokens(Theme.build_tokens(nil))
        for name, token in pairs(tokens) do
            for _, channel in ipairs({ "r", "g", "b", "a" }) do
                assert(token[channel] >= 0 and token[channel] <= 1, name .. "." .. channel)
            end
        end
        tokens.text.r = 0.9
        assert(Theme.build_tokens({}).text.r ~= 0.9, "default tokens must be independent")
    end,
    function()
        local sample_color = 0x332211
        local api = { GetThemeColor = function(key)
            return key == "col_main_bg" and sample_color or -1
        end }
        local state = Theme.new_state()
        local first = Theme.refresh_if_needed(state, api)
        assert(first.changed and math.abs(first.tokens.window_bg.r - 0x11 / 255) < 1e-8)
        assert(not Theme.refresh_if_needed(state, api).changed)
        sample_color = 0x665544
        assert(Theme.refresh_if_needed(state, api).changed)
        assert(Theme.refresh_if_needed(state, nil).changed, "unavailable host should restore defaults")
    end,
    function()
        assert(Color.to_imgui_u32({ r = 1, g = 0, b = 0.5, a = 0 }) == 0xFF008000)
        assert(Color.contrast_ratio({ r = 1, g = 1, b = 1 }, { r = 0, g = 0, b = 0 }) == 21)
    end,
    function()
        local _, state = frame({ width = 980, height = 500 })
        assert(state.children["##controls"].h == 0, "controls must use remaining height, not width")
        assert(state.children["##controls"].w == 380)
    end,
    function()
        local _, state = frame({ width = 600, height = 500 })
        assert(state.children["##controls"].w == 0 and state.children["##controls"].h == 260)
    end,
    function()
        frame({ visible = false })
        frame({ hidden_child = "##controls" })
        frame({ hidden_child = "##output" })
        frame({ hidden_child = "##output_scroll" })
        local instance = frame({ open = false })
        assert(instance.open == false)
    end,
    function()
        local instance, state = frame({ click = "Generate" })
        assert(instance.presenter_state.status == "ok")
        assert(table.concat(state.text, "\n"):find("Generate", 1, true), "output should update within the clicked frame")
        local idle = frame({ click = "Apply Transform" })
        assert(idle.presenter_state.status == "ready", "disabled transform must not dispatch")
    end,
}

return { run = function()
    for index, test in ipairs(tests) do
        local ok, err = pcall(test)
        assert(ok, "GUI test " .. index .. ": " .. tostring(err))
    end
    return { name = "test_gui", count = #tests }
end }
