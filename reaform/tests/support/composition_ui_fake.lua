-- Scope-checking immediate-mode renderer. No native API is imported or called.
local Fake = {}
function Fake.create(options)
    options = options or {}
    local state = { stack = {}, disabled = {}, colors = 0, vars = 0, text = {}, buttons = {}, guide = {}, bars = {}, seen_tabs = {} }
    local api = setmetatable({GetResourcePath=false,GetUserFileNameForRead=false}, { __index = function(_, name)
        if name:match("^ImGui_Col_") or name:match("^ImGui_StyleVar_") then return function() return name end end
        if name:match("^ImGui_DrawList_Add") then return function(_, _, _, _, value) if type(value) == "string" then state.text[#state.text + 1] = value end end end
        error("Unexpected API access: " .. name)
    end })
    local function push(scope) state.stack[#state.stack + 1] = scope end
    local function pop(scope) assert(table.remove(state.stack) == scope, "unbalanced " .. scope) end
    local function disabled() for _, value in ipairs(state.disabled) do if value then return true end end; return false end
    function api.ImGui_PushStyleColor(_, _, color) assert(math.type(color) == "integer"); state.colors = state.colors + 1 end
    function api.ImGui_PopStyleColor(_, count) state.colors = state.colors - count end
    function api.ImGui_PushStyleVar() state.vars = state.vars + 1 end
    function api.ImGui_PopStyleVar(_, count) state.vars = state.vars - count end
    function api.ImGui_Cond_FirstUseEver() return 4 end
    function api.ImGui_Cond_Once() return 2 end
    function api.ImGui_SetNextWindowSize() end
    function api.ImGui_Begin(_, title)
        state.window_title = title
        if options.visible == false then return false, options.open ~= false end
        push("window")
        return true, options.open ~= false
    end
    function api.ImGui_End() pop("window") end
    function api.ImGui_BeginChild(_, id, _, _, flags) assert(type(flags) == "number"); if options.hidden_child == id then return false end; push("child"); return true end
    function api.ImGui_EndChild() pop("child") end
    function api.ImGui_BeginTabBar(_, id) if options.hidden_tabs then return false end; push("tabs"); state.bars[#state.bars + 1] = id; state.seen_tabs[#state.bars] = false; return true end
    function api.ImGui_EndTabBar() pop("tabs"); state.seen_tabs[#state.bars] = nil; table.remove(state.bars) end
    function api.ImGui_BeginTabItem(_, label, _, flags)
        local bar = state.bars[#state.bars]
        if bar == "##composition_views" then
            if label ~= (options.tab or "Stage") then return false end
        elseif not (flags == 1 or options.active_tab == label or not options.active_tab and not state.seen_tabs[#state.bars]) then return false end
        state.seen_tabs[#state.bars] = true; push("tab"); return true
    end
    function api.ImGui_EndTabItem() pop("tab") end
    function api.ImGui_BeginCombo(_, label) if not options.select or not options.select[label] then return false end; push("combo"); state.combo = label; return true end
    function api.ImGui_EndCombo() pop("combo"); state.combo = nil end
    function api.ImGui_Selectable(_, label)
        local choice = options.select[state.combo]
        if not disabled() and label == choice then options.select[state.combo] = nil; return true end
        return false
    end
    function api.ImGui_BeginDisabled(_, value) state.disabled[#state.disabled + 1] = value end
    function api.ImGui_EndDisabled() assert(#state.disabled > 0); table.remove(state.disabled) end
    function api.ImGui_Button(_, label)
        state.last_item = label
        state.buttons[label] = not disabled()
        if not disabled() and options.phase and label:match("##workspace/(.+)$") == options.phase then options.phase = nil; return true end
        if not disabled() and options.click == label then options.click = nil; return true end
        return false
    end
    function api.ImGui_InputText(_, label, value) local replacement = (options.inputs or {})[label]; if disabled() or replacement == nil then return false, value end; return replacement ~= value, replacement end
    api.ImGui_InputTextMultiline = api.ImGui_InputText
    function api.ImGui_InputDouble(_, label, value) local replacement = (options.numbers or {})[label]; if disabled() or replacement == nil then return false, value end; return replacement ~= value, replacement end
    api.ImGui_InputInt, api.ImGui_SliderInt = api.ImGui_InputDouble, api.ImGui_InputDouble
    function api.ImGui_GetContentRegionAvail() return options.width or 1200, options.height or 610 end
    function api.ImGui_SetNextItemWidth() end
    function api.ImGui_Dummy() end
    function api.ImGui_GetCursorScreenPos() return 0, 0 end
    function api.ImGui_GetWindowDrawList() return {} end
    function api.ImGui_InvisibleButton(_, label) state.last_item = label; return false end
    function api.ImGui_IsItemHovered() return options.hover == true end
    function api.ImGui_GetMousePos() return options.mouse_x or -100, options.mouse_y or -100 end
    function api.ImGui_GetMouseWheel() return options.wheel or 0, 0 end
    function api.ImGui_IsMouseClicked(_, which) return options.mouse_click == which end
    function api.ImGui_IsMouseDoubleClicked(_, which) return options.double_click == which end
    function api.ImGui_IsMouseDown(_, which) return options.mouse_down == which end
    function api.ImGui_CalcTextSize(_, value) return (utf8.len(value) or #value) * 7, 14 end
    function api.ImGui_DrawList_PushClipRect() push("clip") end
    function api.ImGui_DrawList_PopClipRect() pop("clip") end
    function api.ImGui_WindowFlags_NoScrollbar() return 2 end
    function api.ImGui_WindowFlags_NoScrollWithMouse() return 4 end
    function api.ImGui_WindowFlags_HorizontalScrollbar() return 1 end
    function api.ImGui_TabItemFlags_SetSelected() return 1 end
    function api.ImGui_BeginDragDropSource() return false end
    function api.ImGui_SetDragDropPayload() end
    function api.ImGui_EndDragDropSource() end
    function api.ImGui_BeginDragDropTarget()
        if not disabled() and (options.drops or {})[state.last_item] then state.drop_item = state.last_item; push("drop"); return true end
        return false
    end
    function api.ImGui_AcceptDragDropPayload(_, kind)
        local drop = (options.drops or {})[state.drop_item]
        if drop and drop.kind == kind then options.drops[state.drop_item] = nil; return true, drop.value end
        return false, ""
    end
    function api.ImGui_EndDragDropTarget() state.drop_item = nil; pop("drop") end
    function api.ImGui_Checkbox(_, label, value) local replacement = (options.checks or {})[label]; if disabled() or replacement == nil then return false, value end; return replacement ~= value, replacement end
    function api.ImGui_Text(_, value) state.text[#state.text + 1] = value end
    api.ImGui_TextWrapped, api.ImGui_TextDisabled = api.ImGui_Text, api.ImGui_Text
    function api.ImGui_Separator() end
    function api.ImGui_SameLine() end
    function api.GetThemeColor() return -1 end
    local graph = {
        Direction_LeftToRight = function() return 1 end,
        BeginFlowchart = function() push("graph"); state.guide = {}; return true end,
        FlowchartNode = function(_, id, label) state.guide[#state.guide + 1] = { id = id, label = label }; return options.phase == id end,
        FlowchartEdge = function() end,
        EndFlowchart = function() pop("graph") end,
        GetDiagramResult = function() return { diagnostics = {} } end,
    }
    function state.assert_balanced()
        assert(#state.stack == 0 and #state.disabled == 0 and state.colors == 0 and state.vars == 0, "unbalanced renderer scope")
    end
    return api, state, graph
end
return Fake
