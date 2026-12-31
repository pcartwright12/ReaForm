-- Concept B: a native node workbench. All musical and host mutations are
-- queued through the existing presenter after the ImGui frame has ended.
local Data = require("reaform.utils.data")
local Graph = require("reaform.core.composition_graph")
local View = require("reaform.workflows.graph_workbench")
local Settings = require("reaform.core.transformation_settings")
local Theme = require("reaper.theme_adapter")
local Score = require("reaper.scorewright_preview")
local Workbench = {}
local Color=require("reaper.color_utils")
local palette
local function graph_palette(t)
    local pack=Color.to_imgui_u32
    local mix=Color.lerp
    local panel=t.panel_bg
    local result={canvas=pack(t.window_bg),panel=pack(panel),grid=pack(mix(t.window_bg,t.text,.12)),
        border=pack(t.border),text=pack(t.text),muted=pack(t.text_muted),
        active=pack(t.tab_active),hover=pack(t.button_hover),button=pack(t.button_bg),
        keys=pack(t.input_bg),beat=pack(mix(panel,t.text,.32))}
    for key,base in pairs({material=t.accent,operation=t.cursor or t.text,group=t.selection_bg,
            error=t.alert or t.text,definition=t.play or t.accent}) do
        local tone=Color.with_alpha(base,1)
        local fill=mix(panel,tone,.08)
        for i=0,10 do
            local candidate=mix(tone,t.text,i/10)
            if Color.contrast_ratio(candidate,fill)>=4.5 and Color.contrast_ratio(candidate,t.window_bg)>=3 then
                result[key]=pack(candidate)
                break
            end
        end
        result[key]=result[key] or result.text
        result[key.."Fill"]=pack(Color.contrast_ratio(t.text,fill)>=4.5 and fill or panel)
    end
    result.Pitch,result.Rhythm,result.Dynamics=result.material,result.operation,result.group
    return result
end
function Workbench.tokens(app)
    local state=app and app.theme or Theme.new_state()
    local refreshed=Theme.refresh_if_needed(state,app and app.api)
    if refreshed.changed or not state.graph then state.graph=graph_palette(refreshed.tokens) end
    palette=state.graph
    return refreshed.tokens
end
function Workbench.apply_style(app)
    local api, ctx = app.api, app.ctx
    api.ImGui_PushStyleVar(ctx, api.ImGui_StyleVar_FramePadding(), 8, 5)
    api.ImGui_PushStyleVar(ctx, api.ImGui_StyleVar_ItemSpacing(), 8, 7)
    api.ImGui_PushStyleVar(ctx, api.ImGui_StyleVar_FrameRounding(), 5)
    api.ImGui_PushStyleVar(ctx, api.ImGui_StyleVar_ChildRounding(), 7)
    return 4
end
local function text(app, value) app.api.ImGui_TextWrapped(app.ctx, value) end
local function muted(app, value)
    app.api.ImGui_PushStyleColor(app.ctx, app.api.ImGui_Col_Text(), palette.muted)
    app.api.ImGui_TextWrapped(app.ctx, value)
    app.api.ImGui_PopStyleColor(app.ctx, 1)
end
local function button(app, label, fn, width)
    if app.api.ImGui_Button(app.ctx, label, width or 0) then fn() end
end
local function queue(app, fn) app.enqueue(fn) end
local function blocked(vm) return vm.historical or vm.recovery ~= nil end
local function child(app, id, w, h, draw, flags)
    if app.api.ImGui_BeginChild(app.ctx, id, w, h, 0, flags or 0) then draw(); app.api.ImGui_EndChild(app.ctx) end
end
function Workbench.ensure(app, vm)
    if not app.graph_ui or app.graph_ui.document_id ~= vm.flow.id then
        app.graph_ui = { document_id = vm.flow.id, path = {}, views = {}, query = "", automatic = true,
            workspace = "Composition", locations = {}, library = true, inspector = true, tool = "Select", section = "Selection" }
        -- Fresh musical example opens at the phrase to demonstrate development.
        if app.example == "graph" and Graph.node(vm.graph, "phrase") then app.graph_ui.path = { "section_a", "phrase" } end
    end
    local ui, valid = app.graph_ui, {}
    local found = false
    for _, name in ipairs(Graph.workspaces(vm.graph)) do if name == ui.workspace then found = true end end
    if not found then ui.workspace, ui.path, ui.connect_from = "Composition", {}, nil end
    for _, id in ipairs(ui.path) do if View.is_group(Graph.node(vm.graph, id)) then valid[#valid + 1] = id else break end end
    ui.path = valid
    return ui
end
local function scope(ui) return ui.path[#ui.path] end
function Workbench.navigate(app, vm, space, id)
    local ui = app.graph_ui
    ui.locations[ui.workspace] = { path = ui.path, selection = app.presenter.selected_node_id }
    local previous = ui.locations[space] or {}
    ui.workspace, ui.section, ui.connect_from, ui.new_definition = space, "Selection", nil, nil
    ui.bundle,ui.output=nil,nil
    ui.path = id and {} or previous.path or {}
    local target = Graph.node(vm.graph, id or previous.selection)
    if target and Graph.workspace(target) == space then
        if id and target.graph_scope then ui.path = { target.graph_scope } end
    else
        target = nil
        for _, node in ipairs(vm.graph.nodes) do
            if Graph.workspace(node) == space then
                target = target or node
                if node.operation.kind == "reference" or node.operation.kind == "definition" then target = node; break end
            end
        end
    end
    if target then app.presenter.select_node(target.id) end
end
local navigate = Workbench.navigate
local function jump(app, vm, id)
    navigate(app, vm, Graph.workspace(Graph.node(vm.graph, id)), id)
    app.graph_ui.reveal = id
end
function Workbench.open(app, id)
    local ui = app.graph_ui
    if id == scope(ui) then return end
    ui.path[#ui.path + 1] = id
    ui.connect_from = nil
    app.presenter.select_node(id)
end
local function field(app, key, label, value, kind)
    local current = app.drafts[key]; if current == nil then current = value end
    app.api.ImGui_SetNextItemWidth(app.ctx, -1)
    muted(app, label)
    local changed, updated
    if kind == "number" then changed, updated = app.api.ImGui_InputDouble(app.ctx, "##" .. key, current or 0, 0, 0, "%g")
    elseif kind == "integer" then changed, updated = app.api.ImGui_InputInt(app.ctx, "##" .. key, current or 0)
    else changed, updated = app.api.ImGui_InputText(app.ctx, "##" .. key, tostring(current or "")) end
    app.drafts[key] = updated
    return updated, changed and current ~= updated
end
local function check(app, key, label, value)
    local current = app.drafts[key]; if current == nil then current = value == true end
    local changed, updated = app.api.ImGui_Checkbox(app.ctx, label .. "##" .. key, current)
    app.drafts[key] = updated; return updated, changed
end
function Workbench.add(app, item)
    local vm, ui = app.presenter.view_model(), app.graph_ui
    local parent, owner, space = vm.selected_node_id, scope(ui), ui.workspace
    if not vm.detail or Graph.workspace(vm.detail.node) ~= space or vm.detail.node.operation.kind == "definition"
        or parent == owner and item.kind ~= "definition" then parent = nil end
    if item.root or (vm.detail and (vm.detail.node.operation.ruleset=="control" or vm.detail.node.operation.ruleset=="destination")) then parent=nil end
    if item.kind == "reference" then parent = item.definition end
    if item.kind == "definition" and parent == owner then owner = nil end
    local phase = (item.kind == "source" or item.capture) and "materials" or "development"
    queue(app, function()
        local settings = { operation = item.operation, workspace = space, graph_scope = owner, no_parent = parent == nil,
            musical = item.level and { level = item.level } or nil }
        if item.capture then
            if app.mode ~= "reaper" then return Data.fail("workbench.capture", "Choose Linked REAPER in Project / Setup to capture MIDI.") end
            local binding = app.host.binding_from_selected("capture", "source")
            if not binding.ok then return binding end
            settings.binding = binding.data
        end
        local result = app.presenter.add_stage(item.capture and "source" or item.kind, phase, item.capture and "Captured Idea" or item.label, parent, settings)
        if result.ok then ui.section, ui.reveal, ui.new_definition = "Selection", app.presenter.selected_node_id, nil end
        return result
    end)
end
local Cards = require("reaform.rulesets.card_catalog")
local Change = require("reaform.workflows.card_change")
local function choose_card(app, label, current)
    local api,ctx=app.api,app.ctx
    api.ImGui_SetNextItemWidth(ctx,-1)
    if api.ImGui_BeginCombo(ctx,label,Cards.by_key[current].name) then
        for _,d in ipairs(Cards.list) do
            if api.ImGui_Selectable(ctx,d.name,d.key==current) then current=d.key end
        end
        api.ImGui_EndCombo(ctx)
    end
    return current
end
local Generators = require("reaform.rulesets.library")
require("reaform.core.generator_registry").install(Generators)
local joinHelp={
    ["Shared attack"]="Replace A's last attack with B's first, sounding it once.",
    ["Preserve A"]="Change only B's first pitch to match A's last. Keep both attacks.",
    ["Preserve B"]="Change only A's last pitch to match B's first. Keep both attacks.",
    ["Transpose A"]="Shift all of A to match B's first pitch. Keep both attacks.",
    ["Transpose B"]="Shift all of B to match A's last pitch. Keep both attacks.",
    ["Require match"]="Keep both attacks unchanged. Report a conflict if their pitches differ.",
    ["Timed overlap"]="Start B this many beats before A ends."
}
local function operations(app,vm,local_selection)
    local ui,api,ctx=app.graph_ui,app.api,app.ctx
    local function select_one(label,items,key)
        local selected=items[1]
        for _,item in ipairs(items) do if item.id==key then selected=item end end
        api.ImGui_SetNextItemWidth(ctx,-1)
        if api.ImGui_BeginCombo(ctx,label,selected.label) then
            for _,item in ipairs(items) do
                if api.ImGui_Selectable(ctx,item.label,item==selected) then selected=item end
            end
            api.ImGui_EndCombo(ctx)
        end
        return selected
    end
    local groups={
        {id="transform",label="Transform",items={}},
        {id="analyze",label="Analyze",items={}},
        {id="control",label="Control",items={}},
        {id="output",label="Output",items={}}
    }
    local lists={}
    for _,group in ipairs(groups) do lists[group.label]=group.items end
    local transforms=lists.Transform
    for _,group in ipairs(View.library) do
        for _,item in ipairs(group.items) do
            if item.kind=="relation" or item.id=="layer" or item.id=="arrange" then
                table.insert(transforms,item)
            end
        end
    end
    table.insert(transforms,{id="notes",label="Pitch + Rhythm",kind="compose"})
    table.insert(transforms,{id="expression",label="Pitch + Rhythm + Dynamics",kind="compose",operation={kind="compose",dynamics=true}})
    for _,d in ipairs(Generators.processes.list) do
        local list=lists[d.family]
        list[#list+1]={id=d.key,label=d.label,kind="process",operation=d.create(),root=#d.ports==0,category=d.category}
    end
    for _,d in ipairs(Cards.list) do
        if d.network or d.evaluate then
            local items=d.network and transforms or lists.Analyze
            items[#items+1]={id=d.key,label=d.name,descriptor=d}
        end
    end
    local group=select_one("##operation",groups,ui.operation)
    ui.operation=group.id
    if group.id=="transform" then
        local options={{id="all",label="All transformations"}}
        local seen={}
        for _,entry in ipairs(transforms) do
            local name=entry.category or "Core transformations"
            if not seen[name] then
                options[#options+1]={id=name,label=name}
                seen[name]=true
            end
        end
        ui.family=select_one("##transform_family",options,ui.family).id
        if ui.family~="all" then
            group.items={}
            for _,entry in ipairs(transforms) do
                if (entry.category or "Core transformations")==ui.family then table.insert(group.items,entry) end
            end
        end
    end
    local item=select_one("##technique",group.items,ui[group.id.."_key"])
    ui[group.id.."_key"]=item.id
    api.ImGui_BeginDisabled(ctx,item.kind=="relation" and (not local_selection or vm.selected_node_id==scope(ui)) or false)
    button(app,"+ "..group.label,function()
        if not item.descriptor then Workbench.add(app,item);return end
        local op=item.descriptor.create()
        local parent=local_selection and vm.selected_node_id or nil
        if item.descriptor.network then parent=nil
        else
            op.kind="evaluate"
            local selected=vm.detail and vm.detail.node.operation
            if parent and selected.kind=="generate" and selected.ruleset==item.id then op.options=Data.copy(selected.options) end
        end
        queue(app,function()
            local result=app.presenter.add_stage(op.kind,"development",group.label.." / "..item.label,parent,
                {operation=op,no_parent=not parent,workspace=ui.workspace,graph_scope=scope(ui)})
            if result.ok then ui.section,ui.reveal="Selection",app.presenter.selected_node_id end
            return result
        end)
    end,-1)
    api.ImGui_EndDisabled(ctx)
end
local function library(app, vm)
    local api, ctx, ui = app.api, app.ctx, app.graph_ui
    text(app, "ADD NODE")
    api.ImGui_SetNextItemWidth(ctx, -1)
    local _, query = api.ImGui_InputText(ctx, "##node_library_search", ui.query); ui.query = query
    muted(app, "Search musical building blocks")
    local needle = query:lower()
    api.ImGui_BeginDisabled(ctx, blocked(vm))
    api.ImGui_Separator(ctx); text(app, "Published Material")
    local has_example = false
    for _, space in ipairs(Graph.workspaces(vm.graph)) do
        local shown = false
        for _, item in ipairs(vm.catalog) do
            if item.workspace == "Motifs" or item.workspace == "Phrases" then has_example = true end
            if item.kind == "definition" and item.workspace == space and item.label:lower():find(needle, 1, true) then
                if not shown then muted(app, space); shown = true end
                button(app, "◇ " .. item.label .. "##reference/" .. item.id, function()
                    Workbench.add(app, { kind = "reference", label = item.label, definition = item.id })
                end, -1)
            end
        end
    end
    if not has_example and ui.workspace == "Motifs" then
        button(app, "Add Motifs + Phrases example", function() queue(app, function()
            local graph, sources = app.workflow.snapshot().graph, {}
            local first = require("examples.workspace_graph").add(graph, sources)
            local result = app.presenter.dispatch({ { kind = "graph", graph = graph, sources = sources } })
            if result.ok then app.presenter.select_node(first); ui.fit = true end
            return result
        end) end, -1)
    end
    local local_selection = vm.detail and vm.detail.node.operation.ruleset~="control" and vm.detail.node.operation.ruleset~="destination" and Graph.workspace(vm.detail.node) == ui.workspace and vm.detail.node.operation.kind ~= "definition"
    api.ImGui_BeginDisabled(ctx, not local_selection)
    button(app, "Define Material", function()
        ui.new_definition = not ui.new_definition
        app.drafts.definition_name = nil
    end, -1)
    if ui.new_definition and local_selection then
        local name = field(app, "definition_name", "Publish " .. vm.detail.node.label .. " as", vm.detail.node.label)
        if api.ImGui_BeginCombo(ctx,"Publish output",ui.publish_output or "Material") then
            for _,o in ipairs(require("reaform.rulesets.material_views").names) do
                if api.ImGui_Selectable(ctx,o,ui.publish_output==o) then ui.publish_output=o end
            end
            api.ImGui_EndCombo(ctx)
        end
        button(app, "Publish to library", function()
            local recipe={kind="definition"}
            if ui.publish_output~="Material" then recipe.property=ui.publish_output end
            Workbench.add(app,{kind="definition",label=name,operation=recipe})
            ui.publish_output=nil
        end,-1)
    end
    api.ImGui_EndDisabled(ctx)
    api.ImGui_Separator(ctx);text(app,"Source")
    if api.ImGui_BeginCombo(ctx,"##source_mode",ui.source_mode or "Custom MIDI") then
        for _,mode in ipairs({"Custom MIDI","REAPER MIDI item","MIDI file"}) do
            if api.ImGui_Selectable(ctx,mode,ui.source_mode==mode) then ui.source_mode=mode end
        end
        api.ImGui_EndCombo(ctx)
    end
    local file
    if ui.source_mode=="MIDI file" then file=field(app,"source_file","MIDI file path","") end
    button(app,"+ Source",function()
        if file then
            queue(app,function()
                local result=require("reaper.card_midi").read(file)
                if not result.ok then return result end
                return app.presenter.add_stage("source","materials",file:match("[^/\\]+$") or "Imported MIDI",nil,
                    {workspace=ui.workspace,graph_scope=scope(ui),material=result.data,no_parent=true})
            end)
        else
            Workbench.add(app,{kind="source",label="Custom MIDI",capture=ui.source_mode=="REAPER MIDI item",root=true})
        end
    end,-1)
    api.ImGui_Separator(ctx); text(app, "Generate")
    api.ImGui_BeginDisabled(ctx,blocked(vm))
    ui.generate_key=choose_card(app,"##new_ruleset",ui.generate_key or "cantus")
    local choice=Cards.by_key[ui.generate_key]
    if choice.min>0 then
        muted(app,choice.inputs[1].name.." required")
        if local_selection then
            local _,v=api.ImGui_Checkbox(ctx,"Use selected input",ui.use_selection==true)
            ui.use_selection=v
        end
    end
    local function add_generator(d,use_selection)
        local parent=d.min>0 and use_selection and local_selection and vm.selected_node_id or nil
        local recipe=d.create()
        if not parent and d.min>0 then recipe.await_input=true end
        queue(app,function()
            local result=app.presenter.add_stage("generate","development",d.name,parent,{
                no_parent=not parent,workspace=ui.workspace,graph_scope=scope(ui),operation=recipe})
            if result.ok then ui.section,ui.reveal="Selection",app.presenter.selected_node_id end
            return result
        end)
    end
    button(app,"+ Generate",function() add_generator(choice,ui.use_selection) end,-1)
    api.ImGui_EndDisabled(ctx)
    api.ImGui_Separator(ctx)
    text(app,"Transform / Analyze / Control / Output")
    operations(app,vm,local_selection)
    require("reaper.card_groups")(app,vm)
    for _, category in ipairs(View.library) do
        api.ImGui_Separator(ctx); text(app, category.label)
        for _, item in ipairs(category.items) do if needle == "" or item.label:lower():find(needle, 1, true) then
            local needs_parent = item.kind == "relation" or item.kind == "action"
            api.ImGui_BeginDisabled(ctx, item.capture and app.mode ~= "reaper" or needs_parent and (not local_selection or vm.selected_node_id == scope(ui)))
            button(app, item.label .. "##add/" .. item.id, function() Workbench.add(app, item) end, -1)
            api.ImGui_EndDisabled(ctx)
        end end
    end
    api.ImGui_EndDisabled(ctx)
    if app.mode == "demo" then muted(app, "MIDI Capture: enable Linked REAPER in Project / Setup.") end
    api.ImGui_Separator(ctx); text(app, "Reusable Material")
    for _, item in ipairs(vm.catalog) do
        if item.kind == "source" and item.workspace == ui.workspace and (needle == "" or item.label:lower():find(needle, 1, true)) then
            button(app, item.label .. "##material/" .. item.id, function() app.presenter.select_node(item.id) end, -1)
        end
    end
    api.ImGui_Separator(ctx); text(app,"Generator shortcuts")
    for _,d in ipairs(Cards.list) do
        if d.name:lower():find(needle,1,true) then
            api.ImGui_BeginDisabled(ctx,blocked(vm) or (d.min>0 and not local_selection) or false)
            button(app,d.name.."##generate/"..d.key,function() add_generator(d,true) end,-1)
            api.ImGui_EndDisabled(ctx)
        end
    end
end
local function linked_settings(app, vm, node, inputs)
    local api, ctx = app.api, app.ctx
    if node.operation.kind == "reference" then
        local edge = inputs[1]
        local definition = Graph.node(vm.graph, edge.from)
        muted(app, "Workspace  /  " .. Graph.workspace(definition))
        button(app, "Open definition##" .. node.id, function() jump(app, vm, definition.id) end, -1)
        api.ImGui_BeginDisabled(ctx, blocked(vm))
        local pinned = edge.mode == "pinned"
        if api.ImGui_BeginCombo(ctx, "Mode", pinned and "Pinned" or "Linked") then
            for _, mode in ipairs({ "Linked", "Pinned" }) do
                if api.ImGui_Selectable(ctx, mode, pinned == (mode == "Pinned")) and pinned ~= (mode == "Pinned") then
                    queue(app, function() return app.presenter.dispatch({ { kind = "edge", edge_id = edge.id,
                        mode = mode == "Pinned" and "pinned" or "auto", revision_id = mode == "Pinned" and vm.current_revision_id or nil } }) end)
                end
            end
            api.ImGui_EndCombo(ctx)
        end
        if pinned then muted(app, "Revision " .. edge.revision_id) end
        button(app, "Make independent copy", function() queue(app, function() return app.presenter.make_independent(node.id) end) end, -1)
        api.ImGui_EndDisabled(ctx)
    else
        muted(app, "Published in " .. Graph.workspace(node))
    end
    text(app, "Used by")
    local count = 0
    for _, edge in ipairs(vm.graph.edges) do
        if edge.from == node.id then
            local target = Graph.node(vm.graph, edge.to)
            local label = target.operation.kind == "reference" and "Show reference / " .. Graph.workspace(target)
                or target.label .. (edge.port and " / " .. edge.port or "")
            count = count + 1
            button(app, label .. "##usage/" .. target.id .. "/" .. edge.id, function() jump(app, vm, target.id) end, -1)
            if target.operation.kind == "reference" then
                for _, use in ipairs(vm.graph.edges) do if use.from == target.id then
                    muted(app, Graph.node(vm.graph, use.to).label .. (use.port and " / " .. use.port or ""))
                end end
            end
        end
    end
    if count == 0 then muted(app, "No uses yet") end
    api.ImGui_Separator(ctx)
end
local function property_outputs(app,node,base,vm)
    local api,ctx,ui=app.api,app.ctx,app.graph_ui
    button(app,"Connect MIDI unchanged",function()
        ui.connect_from,ui.output=node.id,"MIDI"
    end,-1)
    local declared
    if node.operation.kind=="reference" then
        local graph=vm.graph
        local edge=Graph.inputs(graph,node.id)[1]
        local parent=edge and Graph.node(graph,edge.from)
        declared=parent and parent.operation.property
        if declared then
            button(app,"Connect published "..declared,function() ui.connect_from,ui.output=node.id,declared end,-1)
        end
    end
    if not check(app,"properties/"..node.id,"Show properties",false) then return end
    local names=require("reaform.rulesets.material_views").names
    local selected=ui.property or "Pitch"
    if api.ImGui_BeginCombo(ctx,"Output property",selected) then
        for _,name in ipairs(names) do
            if api.ImGui_Selectable(ctx,name,name==selected) then selected=name end
        end
        api.ImGui_EndCombo(ctx)
    end
    ui.property=selected
    local descriptor=require("reaform.rulesets.material_spec").by_name[selected]
    muted(app,descriptor.origin.." / "..descriptor.axis.." / "..descriptor.unit)
    muted(app,descriptor.definition)
    if ui.property_base~=base..selected then
        local material=app.presenter.audition_source(node.id)
        ui.property_preview=material and Generators.ports.describe(material,selected,vm.detail.status.assessment) or "Waiting for material"
        ui.property_base=base..selected
    end
    muted(app,ui.property_preview)
    button(app,"Connect "..selected.." output",function()
        ui.connect_from,ui.output=node.id,selected
    end,-1)
end
local function selected_settings(app, vm)
    local api, ctx, ui, detail = app.api, app.ctx, app.graph_ui, vm.detail
    local node, operation = detail.node, Data.copy(detail.node.operation)
    local hx, hy = api.ImGui_GetCursorScreenPos(ctx)
    local hw = api.ImGui_GetContentRegionAvail(ctx)
    local tint = View.is_group(node) and palette.group or operation.kind == "source" and palette.material or palette.operation
    local fill = View.is_group(node) and palette.groupFill or operation.kind == "source" and palette.materialFill or palette.operationFill
    if operation.kind == "definition" then tint, fill = palette.definition, palette.definitionFill
    elseif operation.kind == "reference" then tint, fill = palette.Pitch, palette.materialFill end
    local dl = api.ImGui_GetWindowDrawList(ctx)
    api.ImGui_DrawList_AddRectFilled(dl, hx, hy, hx + hw, hy + 44, fill, 7)
    api.ImGui_DrawList_AddRect(dl, hx, hy, hx + hw, hy + 44, tint, 7)
    api.ImGui_DrawList_PushClipRect(dl, hx + 10, hy, hx + hw - 10, hy + 44, true)
    api.ImGui_DrawList_AddText(dl, hx + 12, hy + 14, palette.text, node.label)
    api.ImGui_DrawList_PopClipRect(dl)
    api.ImGui_Dummy(ctx, hw, 44)
    local roles = { definition = "Definition", reference = "Reference", compose = "Transform / Combine properties", source = "Source", generate="Generate", evaluate="Analyze", relation="Transform", parallel="Transform / Layer",sequence="Transform / Sequence",process="Card settings" }
    muted(app, roles[operation.kind] or View.is_group(node) and "Musical group" or "Settings relative to source")
    local status = string.format("%g beats  /  %d events  /  %s", detail.material and detail.material.duration or 0, detail.event_count, detail.status.state)
    text(app, status)
    local active = app.player.active
    api.ImGui_BeginDisabled(ctx, detail.status.state ~= "ready")
    button(app, "Play##audition", function() app.audition(node.id, false) end)
    api.ImGui_SameLine(ctx)
    button(app, "Loop##audition", function() app.audition(node.id, true) end)
    api.ImGui_EndDisabled(ctx)
    api.ImGui_SameLine(ctx)
    api.ImGui_BeginDisabled(ctx, not active)
    button(app, "Stop##audition", app.player.stop)
    api.ImGui_EndDisabled(ctx)
    if detail.status.error then text(app, detail.status.error.message or "This material needs attention.") end
    api.ImGui_Separator(ctx)
    if View.is_group(node) and node.id ~= scope(ui) then button(app, "Open Graph##inspector", function() Workbench.open(app, node.id) end, -1) end
    if operation.kind == "definition" or operation.kind == "reference" then linked_settings(app, vm, node, detail.incoming) end
    if #detail.incoming > 0 and operation.kind ~= "reference" and operation.kind ~= "compose" then
        muted(app, "Source")
        for _, edge in ipairs(detail.incoming) do
            local source = Graph.node(vm.graph, edge.from)
            button(app, (edge.output and edge.output.." / " or "") .. (edge.port and edge.port .. " / " or "") .. source.label .. "##source/" .. edge.id, function() app.presenter.select_node(source.id) end, -1)
        end
    end
    local base = Data.fingerprint({ node.id, node.operation, vm.historical, node.label, vm.current_revision_id })
    -- Widget IDs stay stable across automatic commits so typing a multi-digit
    -- value retains focus. Only draft values reset on selection/history changes.
    local prefix = "graph/" .. node.id .. "/"
    if ui.settings_base ~= base then
        for key in pairs(app.drafts) do if key:sub(1, #prefix) == prefix then app.drafts[key] = nil end end
        ui.settings_base = base
    end
    api.ImGui_BeginDisabled(ctx, blocked(vm))
    local name = operation.kind == "reference" and node.label or field(app, prefix .. "label", "Name", node.label)
    if name ~= node.label then
        button(app, "Rename", function() queue(app, function() return app.presenter.annotate(node.id, nil, name) end) end)
    end
    if operation.kind=="source" and #detail.bindings==0 and check(app,prefix.."notes","Edit MIDI",false) then
        local note={pitch=field(app,prefix.."pitch","Pitch",60,"integer"),
            start=field(app,prefix.."start","Start beat",0,"number"),
            duration=field(app,prefix.."length","Length",1,"number"),
            velocity=field(app,prefix.."velocity","Velocity",90,"integer"),
            channel=field(app,prefix.."channel","Channel (1-16)",1,"integer")-1}
        button(app,"Add note",function() queue(app,function() return app.presenter.add_note(node.id,note) end) end,-1)
        button(app,"Edit source data",function() ui.section="Advanced" end,-1)
    end
    if operation.kind~="definition" and operation.ruleset~="destination" and operation.ruleset~="control" then property_outputs(app,node,base,vm) end
    for _,parameter in ipairs(Generators.controls.targets(operation)) do
        local linked
        for _,e in ipairs(vm.graph.edges) do if e.parameter==parameter and e.to==node.id then linked=e end end
        local choices={}
        for _,v in ipairs(vm.graph.nodes) do
            if Graph.workspace(v)==ui.workspace and Generators.controls.valid(v.operation,operation,parameter) then choices[#choices+1]=v end
        end
        if #choices>0 and api.ImGui_BeginCombo(ctx,parameter.."##control",linked and Graph.node(vm.graph,linked.from).label or "Local") then
            local function assign(id)
                queue(app,function()
                    local graph=app.workflow.snapshot().graph
                    for i,edge in ipairs(graph.edges) do
                        if edge.to==node.id and edge.parameter==parameter then table.remove(graph.edges,i);break end
                    end
                    if id then table.insert(graph.edges,{from=id,to=node.id,parameter=parameter,mode="auto",
                        id=require("reaform.core.ids").generate("edge")}) end
                    return app.presenter.dispatch({{kind="graph",graph=graph}},{require_ready=node.id})
                end)
            end
            if api.ImGui_Selectable(ctx,"Local",not linked) and linked then assign(nil) end
            for _,v in ipairs(choices) do
                if api.ImGui_Selectable(ctx,v.label.."##drive/"..v.id,linked and linked.from==v.id or false) then assign(v.id) end
            end
            api.ImGui_EndCombo(ctx)
        end
    end
    require("reaper.transform_inspector")(app,vm,node,Generators,prefix,field,check,muted,button)
    local dirty = false
    local function read(key, label, value, kind)
        local updated, changed = field(app, prefix .. key, label, value, kind)
        dirty = dirty or changed; return updated
    end
    if operation.kind=="generate" then
        if ui.choice_base~=base then ui.choice_base,ui.choice,ui.input_key=base,operation.ruleset,nil end
        local capability=Cards.by_key[operation.ruleset]
        muted(app,"Output / "..capability.output.name)
        local role=capability.inputs[1]
        if role then muted(app,role.name..(role.required and " / required" or " / optional, connect more lines to add motifs")) end
        if role and role.required and #detail.incoming==0 then
            api.ImGui_SetNextItemWidth(ctx,-1)
            if api.ImGui_BeginCombo(ctx,"##required","Connect "..role.name) then
                for _,v in ipairs(vm.graph.nodes) do
                    if v.id~=node.id and Graph.workspace(v)==ui.workspace and v.operation.kind~="definition"
                        and api.ImGui_Selectable(ctx,v.label.."##input/"..v.id,false) then
                        queue(app,function() return app.presenter.connect(v.id,node.id) end)
                    end
                end
                api.ImGui_EndCombo(ctx)
            end
        end
        text(app,"Ruleset")
        ui.choice=choose_card(app,"##active_ruleset",ui.choice)
        if ui.choice~=operation.ruleset then
            local proposed=Cards.by_key[ui.choice]
            if ui.input_key~=base..ui.choice then ui.input_key,ui.input_id=base..ui.choice,nil end
            if proposed.min==1 then
                local source=ui.input_id and Graph.node(vm.graph,ui.input_id)
                if api.ImGui_BeginCombo(ctx,proposed.inputs[1].name,source and source.label or "Keep or restore input") then
                    if api.ImGui_Selectable(ctx,"Keep or restore input",not source) then ui.input_id=nil end
                    for _,v in ipairs(vm.graph.nodes) do
                        if v.id~=node.id and Graph.workspace(v)==ui.workspace and v.operation.kind~="definition"
                            and api.ImGui_Selectable(ctx,v.label.."##switch/"..v.id,v==source) then ui.input_id=v.id end
                    end
                    api.ImGui_EndCombo(ctx)
                end
            end
            local proposal,message=Change.preview(vm.graph,node.id,ui.choice,ui.input_id)
            text(app,message)
            muted(app,"Applying uses saved settings or defaults. Save any rule draft first.")
            if proposal then
                muted(app,"Output / "..proposed.output.name)

                button(app,"Apply ruleset change",function()
                    queue(app,function() if app.workflow.head_id()~=vm.current_revision_id then
                        return Data.fail("card.stale","Review the updated connections before applying.")
                    end
                    return app.presenter.dispatch({{kind="graph",graph=proposal}},{require_ready=node.id}) end)
                end,-1)
            end
            button(app,"Cancel change",function() ui.choice,ui.input_key=operation.ruleset,nil end,-1)
            api.ImGui_EndDisabled(ctx)
            return
        end
    end
    if operation.kind=="evaluate" then
        text(app,"Analyze / "..Cards.by_key[operation.ruleset].name)
        local report=detail.status.assessment
        if report then
            text(app,(report.passed and "Passed" or "Failed").." / Score "..report.score)
            for _,finding in ipairs(report.findings or {}) do text(app,finding) end
        end
        muted(app,"Candidate passes through unchanged. Connect the named inputs on the graph.")
    end
    if operation.kind=="process" then
        for _,name in ipairs(Graph.ports(node)) do
            local current
            for _,e in ipairs(detail.incoming) do if e.port==name then current=Graph.node(vm.graph,e.from) end end
            if api.ImGui_BeginCombo(ctx,name.."##process",current and current.label or "Choose material") then
                for _,v in ipairs(vm.graph.nodes) do
                    if v.id~=node.id and Graph.workspace(v)==ui.workspace and v.operation.kind~="definition"
                        and api.ImGui_Selectable(ctx,v.label.."##process/"..v.id,v==current) and v~=current then
                        queue(app,function() return app.presenter.connect(v.id,node.id,name) end)
                    end
                end
                api.ImGui_EndCombo(ctx)
            end
        end
        local def=Generators.processes.index[operation.ruleset]
        text(app,def.family.." / "..def.label)
        if def.family=="Output" then
            if app.mode=="reaper" then
                muted(app,"Create and link at the active project's edit cursor. ReaForm updates MIDI contents and duration. Existing links stay active.")
                api.ImGui_BeginDisabled(ctx,blocked(vm) or detail.status.state~="ready")
                local function create(target)
                    queue(app,function()
                        local material=app.presenter.audition_source(node.id)
                        if app.mode~="reaper" or not material then return Data.fail("workbench.output","Choose a ready Output in Linked REAPER mode.") end
                        local result=app.host.create_output(node.id,material.duration,target,function(binding)
                            return app.presenter.dispatch({{kind="bind",binding=binding}},{require_ready=node.id})
                        end)
                        return app.presenter.notify(result,"Created and linked MIDI item at the edit cursor.")
                    end)
                end
                button(app,"Create MIDI item on selected track",function() create("selected") end,-1)
                button(app,"Create MIDI item on new track",function() create("new") end,-1)
                api.ImGui_EndDisabled(ctx)
            else
                muted(app,"Choose Linked REAPER in Project / Setup to create a MIDI item.")
            end
            muted(app,"Linking an existing item can immediately replace owned fields.")
            button(app,"Choose REAPER MIDI item",function() ui.section="MIDI Links" end,-1)
            local raw=detail.incoming[1] and detail.incoming[1].output=="MIDI"
            muted(app,raw and "Exact MIDI. Use .mid for original files or .reapermidi for native event bytes." or "Material output follows musical edits.")
            local path=field(app,prefix.."export","New MIDI file path","")
            button(app,"Export MIDI file",function()
                queue(app,function() return require("reaper.card_midi").write(path,app.presenter.audition_source(node.id)) end)
            end,-1)
        elseif def.family=="Control" then
            local s=operation.settings
            local id=prefix.."controlMode"
            s.mode=app.drafts[id] or s.mode
            if api.ImGui_BeginCombo(ctx,"Mode",s.mode) then
                for _,mode in ipairs({"Constant","Pattern","Curve","Random"}) do
                    if api.ImGui_Selectable(ctx,mode,s.mode==mode) then s.mode,app.drafts[id]=mode,mode end
                end
                api.ImGui_EndCombo(ctx)
            end
            s.values=read("values","Values separated by spaces",s.values)
            s.seed=read("controlSeed","Random seed",s.seed,"integer")
            muted(app,"Assign this control in the target inspector. Shape velocity accepts curves and patterns.")
        elseif def.fields then
            local s=operation.settings
            if def.help then muted(app,def.help) end
            for _,fieldDef in ipairs(def.fields) do
                local key,label,kind=fieldDef[1],fieldDef[2],fieldDef[4]
                local hidden=operation.ruleset=="voice_edit" and (
                    key=="channel" and s.by~="MIDI channel" or key=="voice" and s.by~="Voice ID"
                    or (key=="low" or key=="high") and s.by~="Pitch range"
                    or key=="semitones" and s.action~="Transpose" or key=="name" and s.action~="Assign voice ID")
                if operation.ruleset=="permutation" or operation.ruleset=="phrase_reorder" then
                    hidden=key=="order" and s.method~="Custom" or key=="seed" and s.method~="Shuffle"
                elseif operation.ruleset=="lock" then
                    hidden=key=="pitch" and s.by~="Pitch" or key=="channel" and s.by~="Channel"
                        or key=="indices" and s.by~="Note indices"
                elseif operation.ruleset=="repair" then
                    hidden=(key=="chords" or key=="beats") and s.harmony=="Off"
                elseif operation.ruleset=="structural_alignment" then
                    hidden=key=="meter" and s.mode~="Measures" or key=="unit" and s.mode~="Measures" and s.mode~="Beats"
                elseif operation.ruleset=="redistribute" then
                    hidden=key=="split" and s.mode~="Pitch band" or key=="beats" and s.mode~="Phrase"
                elseif operation.ruleset=="instrument_transpose" then
                    hidden=key=="custom" and s.instrument~="Custom"
                elseif operation.ruleset=="elision" then
                    hidden=key=="overlap" and s.mode~="Timed overlap"
                end
                if not hidden then
                    local id=operation.ruleset.."/"..key
                    if type(kind)=="table" then
                        local draft=prefix..id
                        s[key]=app.drafts[draft] or s[key]
                        muted(app,label)
                        api.ImGui_SetNextItemWidth(ctx,-1)
                        if api.ImGui_BeginCombo(ctx,"##"..draft,s[key]) then
                            for _,choice in ipairs(kind) do
                                if api.ImGui_Selectable(ctx,choice,choice==s[key]) then
                                    app.drafts[draft],s[key]=choice,choice
                                end
                            end
                            api.ImGui_EndCombo(ctx)
                        end
                    else
                        s[key]=read(id,label,s[key],kind)
                    end
                    if operation.ruleset=="elision" and key=="mode" then muted(app,joinHelp[s.mode] or "Choose a join.") end
                end
            end
        else
            for k,value in pairs(operation.settings) do
                operation.settings[k]=read("option/"..k,k,value,"number")
            end
        end
        for _,edge in ipairs(detail.incoming) do
            if edge.port and operation.ruleset=="follow_"..edge.port then
                local rel=Data.copy(edge.relationship or {behavior="Supply",align="Cycle",weight=75})
                text(app,edge.port.." connection")
                local function pick(key,choices)
                    local id=prefix.."link/"..key
                    local selected=app.drafts[id] or rel[key]
                    if api.ImGui_BeginCombo(ctx,key,selected) then
                        for _,v in ipairs(choices) do
                            if api.ImGui_Selectable(ctx,v,v==selected) then app.drafts[id],selected=v,v end
                        end
                        api.ImGui_EndCombo(ctx)
                    end
                    rel[key]=selected
                end
                pick("behavior",{"Supply","Require","Influence"})
                pick("align",require("reaform.rulesets.material_spec").alignments)
                if rel.behavior=="Influence" then rel.weight=read("weight","Strength (%)",rel.weight,"number") end
                button(app,"Apply relationship",function()
                    local graph=Data.copy(vm.graph)
                    for _,v in ipairs(graph.edges) do if v.id==edge.id then v.relationship=rel end end
                    queue(app,function() return app.presenter.dispatch({{kind="graph",graph=graph}}) end)
                end,-1)
            end
        end
        local report=detail.status.assessment
        if report then for _,x in ipairs(report.findings or {}) do text(app,x) end end
        if def.family~="Output" then button(app,"Apply settings",function()
            queue(app,function() return app.presenter.dispatch({{kind="configure",node_id=node.id,operation=operation}}) end)
        end,-1) end
    elseif operation.kind=="generate" and Cards.by_key[operation.ruleset].network then
        require("reaper.network_inspector").draw(app,node,prefix,detail.incoming)
    elseif operation.kind == "generate" or operation.kind=="evaluate" then
        local opts = operation.options
        local spec = Generators.get(operation.ruleset)
        require("reaper.generator_parameters")(app,spec,opts,prefix,read,check,muted,text)
        opts.rules = opts.rules or {}
        local function selected_input()
            local edge, reference = detail.incoming[1]
            if operation.kind=="evaluate" then
                edge=nil
                for _,v in ipairs(detail.incoming) do if v.port~="Candidate" then edge=v end end
            end
            if edge and edge.mode=="pinned" then
                local rev = app.workflow.get_revision(edge.revision_id)
                if rev.ok then reference=rev.data.state.outputs[edge.from] end
            elseif edge then reference=app.presenter.audition_source(edge.from) end
            return reference
        end
        api.ImGui_Separator(ctx)
        text(app,"Ruleset Studio")
        local show_rules = check(app, prefix.."rules", "Configure rules", false)
        local studio_valid=require("reaper.ruleset_studio").draw(app,operation,node,prefix,selected_input,show_rules)
        local function apply(next_seed)
            if not studio_valid then return end
            if next_seed then opts.seed = opts.seed+1 end
            queue(app, function() return app.presenter.dispatch({{kind="configure", node_id=node.id, operation=operation}}) end)
        end
        if operation.kind=="evaluate" then
            button(app,"Evaluate with settings",function() apply(false) end,-1)
            api.ImGui_EndDisabled(ctx)
            return
        end
        button(app, "Generate with settings", function() apply(false) end, -1)
        button(app, "Regenerate with next seed", function() apply(true) end, -1)
        if detail.status.state=="ready" then
            if not spec.chromatic and check(app,prefix.."spelled","Show written pitches and figures",false) then
                local take=app.presenter.audition_source(node.id)
                if take then
                    muted(app,"Key signature  "..(take.key_signature or "unspecified"))
                    for _,e in ipairs(take.events) do
                        if e.kind=="note" then
                            text(app,string.format("%g   V%d   %s   %s",e.start,(e.channel or 0)+1,
                                tostring(e.spelling or e.pitch), (e.figure or e.harmony or "")..(e.cadence and "  "..e.cadence or "")))
                        end
                    end
                end
            end
            button(app, "Keep independent take", function()
                local take = app.presenter.audition_source(node.id)
                queue(app, function()
                    return app.presenter.add_stage("source", "materials", node.label.." take "..node.operation.options.seed,
                        nil, {material=take, workspace=ui.workspace, graph_scope=node.graph_scope})
                end)
            end, -1)
            if spec.key=="prolonged" then
                local function infer_reading(later)
                    local take=app.presenter.audition_source(node.id)
                    if not take then return end
                    local options=require("reaform.utils.data").copy(node.operation.options)
                    options.prefer_later=later
                    local ok,report=pcall(require(spec.module).infer,take,options)
                    if not ok then vm.message=tostring(report); return end
                    if #report.levels==0 then vm.message="No supported reduction found"; return end
                    queue(app,function()
                        return app.presenter.add_stage("source","materials",node.label..(later and " later reading " or " inferred ")..#report.levels,nil,
                            {material=report.material,workspace=ui.workspace,graph_scope=node.graph_scope})
                    end)
                end
                button(app,"Infer reduction from notes",function() infer_reading(false) end,-1)
                button(app,"Infer with later figures first",function() infer_reading(true) end,-1)
                button(app,"Keep structural reduction",function()
                    local source=selected_input()
                    local take=app.presenter.audition_source(node.id)
                    if not source or not take then return end
                    -- Use the saved operation. Inspector drafts may differ from this take.
                    local options=Data.copy(node.operation.options)
                    options.reference=source
                    local reduced=require(spec.module).reduce(options,take)
                    queue(app,function()
                        return app.presenter.add_stage("source","materials",node.label.." reduction",nil,
                            {material=reduced,workspace=ui.workspace,graph_scope=node.graph_scope})
                    end)
                end,-1)
            end
            local function evaluate(id)
                local reference=selected_input()
                local result = Generators.run(operation,reference,app.presenter.audition_source(id))
                ui.review = {base=base, result=result, label=Graph.node(vm.graph,id).label}
                if id~=node.id then
                    ui.review.current=Generators.run(operation,reference,app.presenter.audition_source(node.id))
                end
            end
            button(app, "Evaluate current take", function() evaluate(node.id) end, -1)
            if api.ImGui_BeginCombo(ctx, "##compare/"..node.id, "Compare another result") then
                for _,other in ipairs(vm.graph.nodes) do
                    if other.id~=node.id and api.ImGui_Selectable(ctx,other.label.."##compare/"..other.id,false)
                        and app.presenter.audition_source(other.id) then
                        evaluate(other.id)
                    end
                end
                api.ImGui_EndCombo(ctx)
            end
            if ui.review and ui.review.base==base then
                local result = ui.review.result
                if ui.review.current and ui.review.current.ok then text(app,"Current score "..ui.review.current.data.evaluation.score) end
                muted(app,ui.review.label)
                if not result.ok then
                    local err=result.errors[1]
                    text(app, tostring((err.details or {}).reason or err.message))
                else
                    local report=result.data.evaluation
                    text(app, (report.passed and "Passed" or "Failed").." / Score "..report.score)
                    for _,finding in ipairs(report.metadata.diagnostics) do
                        local places={}
                        for _,loc in ipairs(finding.detail.locations or {}) do
                            places[#places+1]=string.format("bar %d + %g (V%s)",loc.bar,loc.offset,table.concat(loc.voices,"/"))
                        end
                        text(app, finding.id.." ("..finding.detail.level..") "..finding.detail.description.." at "..table.concat(#places>0 and places or finding.detail.positions,", "))
                    end
                end
            end
        end
    elseif operation.kind == "relation" then
        api.ImGui_Separator(ctx)
        operation.duration_scale = read("time", "Time ratio (2 = twice as long)", operation.duration_scale or 1, "number")
        operation.transpose = read("transpose", "Transpose (semitones)", operation.transpose or 0, "integer")
        operation.repeats = read("repeats", "Repeats", operation.repeats or 1, "integer")
        local changed
        operation.bypass, changed = check(app, prefix .. "bypass", "Bypass", operation.bypass); dirty = dirty or changed
        button(app, ui.more_settings and "Fewer Transformations" or "More Transformations", function() ui.more_settings = not ui.more_settings end)
        if ui.more_settings or operation.inversion_axis ~= nil or operation.retrograde then
            operation.retrograde, changed = check(app, prefix .. "retrograde", "Retrograde", operation.retrograde); dirty = dirty or changed
            local invert; invert, changed = check(app, prefix .. "invert", "Invert", operation.inversion_axis ~= nil); dirty = dirty or changed
            local axis = read("axis", "Inversion axis (MIDI pitch)", operation.inversion_axis or 60, "integer")
            operation.inversion_axis = invert and axis or nil
            operation.leading_silence = read("leading", "Rest before (beats)", operation.leading_silence or 0, "number")
            operation.ending_silence = read("ending", "Rest after (beats)", operation.ending_silence or 0, "number")
        end
    elseif operation.kind == "sequence" or operation.kind == "parallel" then
        muted(app, operation.kind == "parallel" and "Inputs play together." or "Inputs play in their connection order.")
        if operation.kind == "sequence" then operation.repeats = read("repeats", "Repeats", operation.repeats or 1, "integer") end
    elseif operation.kind == "source" then
        muted(app, "Edit notes in REAPER, then capture linked edits.")
    elseif operation.kind == "compose" then
        for _, name in ipairs(Graph.ports(node)) do
            local current
            for _, edge in ipairs(detail.incoming) do if edge.port == name then current = Graph.node(vm.graph, edge.from) end end
            api.ImGui_PushStyleColor(ctx, api.ImGui_Col_Text(), palette[name])
            text(app, name)
            api.ImGui_PopStyleColor(ctx, 1)
            api.ImGui_SetNextItemWidth(ctx, -1)
            if api.ImGui_BeginCombo(ctx, "##compose/" .. name, current and current.label or "Choose material") then
                for _, candidate in ipairs(vm.graph.nodes) do
                    if candidate.id ~= node.id and Graph.workspace(candidate) == ui.workspace and candidate.operation.kind ~= "definition"
                        and api.ImGui_Selectable(ctx, candidate.label .. "##" .. candidate.id, candidate == current) and candidate ~= current then
                        queue(app, function() return app.presenter.connect(candidate.id, node.id, name) end)
                    end
                end
                api.ImGui_EndCombo(ctx)
            end
        end
        muted(app, "Rhythm sets timing and length. Pitch and dynamics cycle in note order.")
        if not operation.dynamics then
            button(app, "+ Add Dynamics", function()
                operation.dynamics = true
                queue(app, function() return app.presenter.dispatch({ { kind = "configure", node_id = node.id, operation = operation } }) end)
            end, -1)
        else
            button(app, "Remove Dynamics", function() queue(app, function()
                local graph = app.workflow.snapshot().graph
                Graph.node(graph, node.id).operation.dynamics = nil
                for i, edge in ipairs(graph.edges) do
                    if edge.to == node.id and edge.port == "Dynamics" then table.remove(graph.edges, i); break end
                end
                return app.presenter.dispatch({ { kind = "graph", graph = graph } })
            end) end, -1)
        end
    elseif operation.kind == "action" then
        text(app, "Action: " .. tostring(operation.action.identifier))
        button(app, "Edit Action Recipe", function() ui.section = "Advanced" end, -1)
    end
    if operation.kind == "relation" or operation.kind == "sequence" then
        local changed, automatic = api.ImGui_Checkbox(ctx, "Auto update", ui.automatic); ui.automatic = automatic
        local differs = not Data.equal(Settings.normalize(operation), Settings.normalize(node.operation))
        local apply = differs and automatic and (dirty or changed)
        if differs then muted(app, "Pending settings") end
        if not automatic or differs then
            if api.ImGui_Button(ctx, "Apply Changes") then apply = differs end
            api.ImGui_SameLine(ctx)
            if api.ImGui_Button(ctx, "Revert") then
                for key in pairs(app.drafts) do if key:sub(1, #prefix) == prefix then app.drafts[key] = nil end end
                apply = false
            end
        end
        if operation.kind == "relation" and api.ImGui_Button(ctx, "Reset Transformations") then
            operation, apply = Settings.reset(node.operation), true
        end
        if apply then
            local updated = Data.copy(operation)
            queue(app, function() return app.presenter.dispatch({ { kind = "configure", node_id = node.id, operation = updated } }) end)
        end
    end
    api.ImGui_Separator(ctx)
    button(app, "Run Selected", function() queue(app, function() return app.presenter.run(node.id) end) end, -1)
    api.ImGui_EndDisabled(ctx)
    local listening
    for _, binding in ipairs(detail.bindings) do if not listening or binding.role == "output" then listening = binding end end
    api.ImGui_BeginDisabled(ctx, blocked(vm) or not listening or app.mode ~= "reaper" or detail.status.state ~= "ready")
    button(app, "Listen in REAPER", function() local id = listening.id; queue(app, function() return app.listen(id) end) end, -1)
    api.ImGui_EndDisabled(ctx)
    button(app, "MIDI Links / Output", function() ui.section = "MIDI Links" end, -1)
    if not listening then muted(app, "Link MIDI for project playback or output. Play and Loop use the built-in preview sound.") end
    if operation.kind == "sequence" then button(app, "Input Order / Connections", function() ui.section = "Connections" end, -1) end
end
local function inspector(app, vm, panels)
    local api, ctx, ui = app.api, app.ctx, app.graph_ui
    text(app, "INSPECTOR")
    if not vm.detail or Graph.workspace(vm.detail.node) ~= ui.workspace then
        muted(app, "Select a node, add material or choose a published definition to create a linked reference here.")
        return
    end
    api.ImGui_SetNextItemWidth(ctx, -1)
    if api.ImGui_BeginCombo(ctx, "##inspector_section", ui.section) then
        for _, section in ipairs({ "Selection", "MIDI Links", "Connections", "Advanced", "Listen / Review" }) do
            if api.ImGui_Selectable(ctx, section, section == ui.section) then ui.section = section end
        end
        api.ImGui_EndCombo(ctx)
    end
    api.ImGui_Separator(ctx)
    if ui.section == "Selection" then selected_settings(app, vm)
    elseif panels[ui.section] then panels[ui.section](app, vm) end
end
local function crop(api, ctx, value, width)
    value = tostring(value):gsub("[\r\n]", " ")
    if api.ImGui_CalcTextSize(ctx, value) <= width then return value end
    while #value > 0 and api.ImGui_CalcTextSize(ctx, value .. "...") > width do
        local last = utf8.offset(value, -1); value = value:sub(1, (last or 1) - 1)
    end
    return value .. "..."
end
local black_keys = { [1] = true, [3] = true, [6] = true, [8] = true, [10] = true }
local function piano_roll(api, dl, notes, left, top, width, height, color)
    local beats = math.min(8, notes.duration)
    if beats <= 0 then return end
    local low, high = 128, -1
    for _, note in ipairs(notes) do
        if note.start < beats and note.start + note.duration > 0 and note.duration > 0 then
            low, high = math.min(low, note.pitch), math.max(high, note.pitch)
        end
    end
    if high < low then return end
    local rows = math.min(128, math.max(12, high - low + 3))
    low = math.max(0, math.min(128 - rows, math.floor((low + high - rows + 1) / 2)))
    local step, keys = height / rows, width * .075
    local start, finish = left + keys, left + width
    local unit = (finish - start) / beats
    local function row(pitch) return top + (low + rows - 1 - pitch) * step end
    api.ImGui_DrawList_AddRectFilled(dl, left, top, finish, top + height, palette.panel)
    if step >= 2 then
        for pitch = low, low + rows - 1 do
            local y = row(pitch)
            local black = black_keys[pitch % 12]
            if black then api.ImGui_DrawList_AddRectFilled(dl, start, y, finish, y + step, palette.keys) end
            api.ImGui_DrawList_AddRectFilled(dl, left, y, start - 1, y + step - .5, black and palette.beat or palette.muted)
        end
    end
    for beat = 0, math.ceil(beats) - 1 do
        local x = start + beat * unit
        api.ImGui_DrawList_AddLine(dl, x, top, x, top + height, beat % 4 == 0 and palette.beat or palette.grid)
    end
    for _, note in ipairs(notes) do
        local a, b = math.max(0, note.start), math.min(beats, note.start + note.duration)
        if b > a then
            local x, y = start + a * unit, row(note.pitch)
            api.ImGui_DrawList_AddRectFilled(dl, x, y, math.min(finish, math.max(x + 1, start + b * unit - 1)),
                math.min(top + height, y + math.max(1, step - .6)), color, 1)
        end
    end
end

local function canvas(app, vm, scene)
    local api, ctx, ui = app.api, app.ctx, app.graph_ui
    local x, y = api.ImGui_GetCursorScreenPos(ctx)
    local w, h = api.ImGui_GetContentRegionAvail(ctx); w, h = math.max(1, w), math.max(1, h)
    local key = scene.scope_id or ("workspace/" .. ui.workspace)
    local notation = app.scores and not ui.piano_roll
    if notation then Score.begin_frame(app.scores) end
    local view = ui.views[key]
    if not view then view = { zoom = 1, positions = {}, fit = true }; ui.views[key] = view end
    if ui.fit then view.fit, ui.fit = true, false end
    if view.fit then
        view.zoom = math.max(0.30, math.min(1, (w - 64) / scene.width, (h - 150) / scene.height))
        view.pan_x, view.pan_y = (w - scene.width * view.zoom) / 2, math.max(28, (h - scene.height * view.zoom) / 2 - 20)
        view.positions, view.fit = {}, false
    end
    if ui.reveal then
        local pos = view.positions[ui.reveal] or scene.by_id[ui.reveal]
        if pos then
            local px, py = view.pan_x + pos.x * view.zoom, view.pan_y + pos.y * view.zoom
            if px < 8 or px + scene.card_width * view.zoom > w - 8 then
                view.pan_x = w / 2 - (pos.x + scene.card_width / 2) * view.zoom
            end
            if py < 8 or py + scene.card_height * view.zoom > h - 8 then
                view.pan_y = h / 2 - (pos.y + scene.card_height / 2) * view.zoom
            end
        end
        ui.reveal = nil
    end
    local dl = api.ImGui_GetWindowDrawList(ctx)
    api.ImGui_InvisibleButton(ctx, "##musical_graph_canvas", w, h)
    local hovered = api.ImGui_IsItemHovered(ctx)
    local mx, my = api.ImGui_GetMousePos(ctx)
    local zoom = view.zoom
    local geometry, hit, port, transport = {}, nil, nil, nil
    local loop_width = api.ImGui_CalcTextSize(ctx, "Loop")
    local stop_width = api.ImGui_CalcTextSize(ctx, "Stop")
    local control_width = math.max(loop_width, stop_width) + 12
    for _, node in ipairs(scene.nodes) do
        local pos = view.positions[node.id] or node
        local rect = { x = x + view.pan_x + pos.x * zoom, y = y + view.pan_y + pos.y * zoom,
            w = scene.card_width * zoom, h = scene.card_height * zoom, node = node, inputs = {} }
        local incoming = {}
        for _,edge in ipairs(scene.edges) do
            if edge.to==node.id then
                if edge.morph then rect.morph=rect.y+rect.h-12*zoom
                else incoming[#incoming+1]=edge end
            end
        end
        if node.ports then
            for index, name in ipairs(node.ports) do rect.inputs[name] = rect.y + zoom * (19 + index * 26) end
        end
        for index, edge in ipairs(incoming) do if not edge.port then
            rect.inputs[edge.id] = rect.y + rect.h * (.5 + (index - (#incoming + 1) / 2) * math.min(.24, .65 / math.max(1, #incoming)))
        end end
        geometry[node.id] = rect
        if node.status == "ready" and rect.w >= 2 * control_width + 85 then
            rect.controls = rect.x + rect.w - 12 - 2 * control_width
        end
        if hovered and mx >= rect.x - 9 and mx <= rect.x + rect.w + 9 and my >= rect.y and my <= rect.y + rect.h then
            hit = rect
            transport = nil
            if rect.controls and mx >= rect.controls and mx < rect.controls + 2 * control_width
                and my >= rect.y + 3 and my < rect.y + 27 * zoom then
                transport = mx < rect.controls + control_width and "play" or "loop"
            end
            local cy = rect.y + rect.h / 2
            port = nil
            if not node.terminal and not node.control and node.kind ~= "definition" and math.abs(my - cy) < 13 and math.abs(mx - rect.x - rect.w) < 13 then port = "out"
            elseif node.ports and mx < rect.x + rect.w * .65 then
                for name, py in pairs(rect.inputs) do if math.abs(my - py) <= 12 * zoom then port = name end end
            elseif node.kind ~= "source" and node.kind ~= "reference" and (node.kind~="generate" or node.input_role) and math.abs(mx - rect.x) < 13 then
                if #incoming == 0 and math.abs(my - cy) < 13 then port = "in" end
                for _, py in pairs(rect.inputs) do if math.abs(my - py) < 13 then port = "in" end end
            end
        end
    end
    if hovered then
        local wheel = api.ImGui_GetMouseWheel(ctx)
        if wheel ~= 0 then
            local next_zoom = math.max(.25, math.min(1.6, zoom * (1.12 ^ wheel)))
            view.pan_x = mx - x - (mx - x - view.pan_x) * next_zoom / zoom
            view.pan_y = my - y - (my - y - view.pan_y) * next_zoom / zoom
            view.zoom = next_zoom
        end
        if api.ImGui_IsMouseClicked(ctx, 0) then
            if hit and hit.node.bundle then
                if api.ImGui_IsMouseDoubleClicked(ctx,0) then
                    ui.bundle,ui.fit,ui.connect_from=hit.node.bundle,true,nil
                else ui.groups_open=true end
            elseif hit then
                app.presenter.select_node(hit.node.id)
                if transport then
                    local active = app.player.active
                    if transport == "play" and active and active.id == hit.node.id then app.player.stop()
                    else app.audition(hit.node.id, transport == "loop") end
                elseif hit.node.kind=="compose" and #hit.node.ports == 2 and zoom >= .75 and my > hit.y + 88 * zoom and my < hit.y + 112 * zoom and not blocked(vm) then
                    local id = hit.node.id
                    queue(app, function() return app.presenter.dispatch({ { kind = "configure", node_id = id,
                        operation = { kind = "compose", dynamics = true } } }) end)
                elseif ui.connect_from and ui.connect_from ~= hit.node.id and (port and port ~= "out" or ui.tool == "Connect")
                    and not blocked(vm) then
                    local from, to, property = ui.connect_from, hit.node.id, hit.node.ports and port
                    local output=ui.output
                    queue(app, function() return app.presenter.connect(from,to,property,output) end)
                    ui.connect_from,ui.output=nil,nil
                elseif (port == "out" or ui.tool == "Connect") and hit.node.kind ~= "definition" and not blocked(vm) then
                    ui.connect_from,ui.output = hit.node.id,nil
                else
                    view.drag = { id = hit.node.id, mx = mx, my = my,
                        x = (view.positions[hit.node.id] or hit.node).x, y = (view.positions[hit.node.id] or hit.node).y }
                    if api.ImGui_IsMouseDoubleClicked(ctx, 0) then
                        if hit.node.bundle then ui.bundle,ui.fit=hit.node.bundle,true elseif hit.node.expandable then Workbench.open(app, hit.node.id)
                        elseif hit.node.definition then jump(app, vm, hit.node.definition) end
                    end
                end
            else
                ui.connect_from = nil
                view.drag = { mx = mx, my = my, x = view.pan_x, y = view.pan_y }
            end
        end
        if api.ImGui_IsMouseClicked(ctx, 2) then view.drag = { mx = mx, my = my, x = view.pan_x, y = view.pan_y, middle = true } end
    end
    if view.drag then
        local drag = view.drag
        if api.ImGui_IsMouseDown(ctx, drag.middle and 2 or 0) then
            if drag.id then view.positions[drag.id] = { x = drag.x + (mx - drag.mx) / zoom, y = drag.y + (my - drag.my) / zoom }
            else view.pan_x, view.pan_y = drag.x + mx - drag.mx, drag.y + my - drag.my end
        else view.drag = nil end
    end
    api.ImGui_DrawList_PushClipRect(dl, x, y, x + w, y + h, true)
    api.ImGui_DrawList_AddRectFilled(dl, x, y, x + w, y + h, palette.canvas)
    local spacing = math.max(14, 24 * zoom)
    for gx = x + view.pan_x % spacing, x + w, spacing do
        for gy = y + view.pan_y % spacing, y + h, spacing do api.ImGui_DrawList_AddCircleFilled(dl, gx, gy, .8, palette.grid) end
    end
    local function wire(x1, y1, x2, y2, color, thickness)
        local bend = math.max(35, math.abs(x2 - x1) * .45)
        api.ImGui_DrawList_AddBezierCubic(dl, x1, y1, x1 + bend, y1, x2 - bend, y2, x2, y2, color, thickness or 2)
    end
    for _, edge in ipairs(scene.edges) do
        local a, b = geometry[edge.from], geometry[edge.to]
        local color = edge.enabled == false and palette.border or edge.mode == "pinned" and palette.group or edge.mode == "manual" and palette.muted or palette[ b.node.color ]
        local endpoint=edge.morph and b.morph or b.inputs[edge.port or edge.id]
        wire(a.x + a.w, a.y + a.h / 2, b.x, endpoint or b.y + b.h / 2, edge.morph and palette.definition or palette[edge.port] or color)
    end
    for _, node in ipairs(scene.nodes) do
        local r, color = geometry[node.id], palette[node.color]
        local selected = app.presenter.selected_node_id == node.id
        local fill = node.color == "operation" and palette.operationFill or node.color == "group" and palette.groupFill or palette.materialFill
        if node.kind == "definition" then fill = palette.definitionFill end
        api.ImGui_DrawList_AddRectFilled(dl, r.x, r.y, r.x + r.w, r.y + r.h, fill, 7)
        api.ImGui_DrawList_AddRect(dl, r.x, r.y, r.x + r.w, r.y + r.h, color, 7, 0, selected and 2.5 or 1.2)
        api.ImGui_DrawList_PushClipRect(dl, r.x + 9, r.y + 3, r.x + r.w - 8, r.y + r.h - 3, true)
        local function label(dy, value, tint) api.ImGui_DrawList_AddText(dl, r.x + 12, r.y + dy * zoom, tint or palette.text, crop(api, ctx, value, r.w - 24)) end
        local terminal = node.kind == "definition"
        local reference = node.kind == "reference"
        local material = terminal or reference or node.kind == "source" or node.kind=="generate"
        local image, problem
        if zoom >= .48 and node.status == "ready" and node.preview and r.x < x + w and r.x + r.w > x and r.y < y + h and r.y + r.h > y then
            if notation then image, problem = Score.image(app.scores, api, node.preview) end
            local top = r.y + (node.ports and 112 or 57) * zoom
            if image then
                api.ImGui_DrawList_AddImage(dl, image, r.x + 12 * zoom, top, r.x + r.w - 12 * zoom, top + 72 * zoom,
                    0, 0, 1, 1, terminal and palette.definition or palette.text)
            elseif not notation or problem then
                piano_roll(api, dl, node.preview, r.x + 12 * zoom, top, r.w - 24 * zoom, 72 * zoom, color)
            end
        end
        local title = (terminal and "◆ " or reference and "◇ " or "") .. node.label
        local active = app.player.active
        local playing = active and active.id == node.id
        if r.controls then
            title = crop(api, ctx, title, r.controls - r.x - 17)
            for index, action in ipairs({ "play", "loop" }) do
                local left = r.controls + (index - 1) * control_width
                local selected_control = playing and (index == 1 or active.loop)
                local tint = selected_control and palette.active or hit == r and transport == action and palette.hover or palette.button
                api.ImGui_DrawList_AddRectFilled(dl, left, r.y + 4, left + control_width - 2, r.y + 27 * zoom, tint, 3)
                api.ImGui_DrawList_AddText(dl, left + 5, r.y + 8 * zoom, palette.text, index == 2 and "Loop" or playing and "Stop" or "Play")
            end
        end
        if playing then
            local fraction = active.job and active.progress or active.position / active.seconds
            local bottom = r.y + r.h - 5
            api.ImGui_DrawList_AddLine(dl, r.x + 12, bottom, r.x + 12 + (r.w - 24) * fraction, bottom, palette.definition, 2)
            local beat = active.position * active.bpm / 60
            if not notation and not active.job and beat < math.min(node.duration, 8) and zoom >= .48 then
                local px = r.x + 12 * zoom + (r.w - 24 * zoom) * (.075 + .925 * beat / math.min(node.duration, 8))
                local top = r.y + (node.ports and 112 or 57) * zoom
                api.ImGui_DrawList_AddLine(dl, px, top, px, top + 72 * zoom, palette.text, 1.5)
            end
        end
        label(8, title)
        if node.bundle then
            label(45,node.summary)
            label(100,"Double-click to open",palette.group)
        elseif node.ports then
            if node.kind=="evaluate" then label(92,node.status,palette.muted) end
            for _, name in ipairs(node.ports) do label((r.inputs[name] - r.y) / zoom - 8, name, palette[name]) end
            if node.kind=="compose" and #node.ports == 2 and zoom >= .75 then label(93, "+ Add Dynamics", palette.muted) end
        elseif zoom >= .60 and material then
            local summary = terminal and (#node.uses > 0 and "Definition / Used in " .. node.uses[1] or "Definition / Published") or node.summary
            label(31, reference and "Reference / " .. summary or summary, color)
            local notes = node.preview or {}
            label(151, node.status == "ready" and string.format("%g beats / %d notes", node.duration, notes.count or 0) or node.status,
                node.status == "conflict" and palette.error or palette.muted)
        elseif zoom >= .48 then
            label(31, node.summary, palette.muted)
            label(137, string.format("%g beats  /  %s", node.duration, node.status), node.status == "conflict" and palette.error or palette.muted)
            if zoom >= .78 and node.expandable then label(163, "Open graph >", color) end
        end
        api.ImGui_DrawList_PopClipRect(dl)
        if r.morph then
            api.ImGui_DrawList_AddCircleFilled(dl,r.x,r.morph,4.5,palette.definition)
        end
        if node.input_role and zoom>=.60 then
            label(130,node.input_role.name..(node.input_role.required and " (required)" or " (+)"),palette.Pitch)
        end
        if node.kind ~= "bundle" and node.kind ~= "source" and not reference and (node.kind~="generate" or node.input_role) then
            if next(r.inputs) then for name, py in pairs(r.inputs) do api.ImGui_DrawList_AddCircleFilled(dl, r.x, py, 4.5, palette[name] or color) end
            else api.ImGui_DrawList_AddCircleFilled(dl, r.x, r.y + r.h / 2, 4.5, color) end
        end
        if not terminal and not node.bundle and not node.terminal then api.ImGui_DrawList_AddCircleFilled(dl, r.x + r.w, r.y + r.h / 2, 4.5, palette.text) end
    end
    if #scene.nodes == 0 then api.ImGui_DrawList_AddText(dl, x + 28, y + 40, palette.muted, "Capture a MIDI idea or add material from the library.") end
    if ui.connect_from and geometry[ui.connect_from] then
        local a = geometry[ui.connect_from]; wire(a.x + a.w, a.y + a.h / 2, mx, my, palette.operation)
    end
    -- A compact, clickable overview of the current view, including dragged cards.
    local map_w, map_h = math.min(184, w * .32), 96
    local map_x, map_y = x + 14, y + h - map_h - 14
    api.ImGui_DrawList_AddRectFilled(dl, map_x, map_y, map_x + map_w, map_y + map_h, palette.panel, 5)
    api.ImGui_DrawList_AddRect(dl, map_x, map_y, map_x + map_w, map_y + map_h, palette.border, 5)
    local min_x, min_y, max_x, max_y = 0, 0, scene.width, scene.height
    for _, node in ipairs(scene.nodes) do
        local pos = view.positions[node.id] or node
        min_x, min_y = math.min(min_x, pos.x), math.min(min_y, pos.y)
        max_x, max_y = math.max(max_x, pos.x + scene.card_width), math.max(max_y, pos.y + scene.card_height)
    end
    local ratio = math.min((map_w - 20) / (max_x - min_x), (map_h - 20) / (max_y - min_y))
    local function map_point(px, py) return map_x + 10 + (px - min_x) * ratio, map_y + 10 + (py - min_y) * ratio end
    for _, edge in ipairs(scene.edges) do
        local a, b = view.positions[edge.from] or scene.by_id[edge.from], view.positions[edge.to] or scene.by_id[edge.to]
        local ax, ay = map_point(a.x + scene.card_width, a.y + scene.card_height / 2)
        local bx, by = map_point(b.x, b.y + scene.card_height / 2)
        api.ImGui_DrawList_AddLine(dl, ax, ay, bx, by, palette.border)
    end
    for _, node in ipairs(scene.nodes) do
        local p = view.positions[node.id] or node; local px, py = map_point(p.x, p.y)
        api.ImGui_DrawList_AddRectFilled(dl, px, py, px + scene.card_width * ratio, py + scene.card_height * ratio, palette[node.color], 2)
    end
    if hovered and mx >= map_x and mx <= map_x + map_w and my >= map_y and my <= map_y + map_h and api.ImGui_IsMouseClicked(ctx, 0) then
        view.pan_x = w / 2 - (min_x + (mx - map_x - 10) / ratio) * zoom
        view.pan_y = h / 2 - (min_y + (my - map_y - 10) / ratio) * zoom
        view.drag = nil; ui.connect_from = nil
    elseif zoom >= .78 and hovered and hit and not port and api.ImGui_IsMouseClicked(ctx, 0) and my > hit.y + hit.h * .78 then
        if hit.node.bundle then ui.bundle,ui.fit=hit.node.bundle,true elseif hit.node.expandable then Workbench.open(app, hit.node.id)
        end
        view.drag = nil
    end
    api.ImGui_DrawList_AddText(dl, x + w - 150, y + h - 25, palette.muted, string.format("%d%%  /  scroll to zoom", math.floor(zoom * 100 + .5)))
    api.ImGui_DrawList_PopClipRect(dl)
    ui.last_scene, ui.last_geometry = scene, geometry
end
local function toolbar(app, vm)
    local api, ctx, ui = app.api, app.ctx, app.graph_ui
    text(app, "ReaForm"); api.ImGui_SameLine(ctx)
    button(app, "Open / Setup", function() app.canvas_ui.surface = "Project / Setup" end)
    api.ImGui_SameLine(ctx)
    button(app, "Save", function() queue(app, function() return app.workflow.save(app.workflow.autosave_path() or app.path) end) end)
    api.ImGui_SameLine(ctx)
    button(app, "History", function() app.canvas_ui.surface = "History / Compare" end)
    api.ImGui_SameLine(ctx)
    button(app, ui.tool .. "##graph_tool", function() ui.tool = ui.tool == "Select" and "Connect" or "Select"; ui.connect_from = nil end)
    api.ImGui_SameLine(ctx)
    api.ImGui_BeginDisabled(ctx, blocked(vm))
    button(app, "Run All", function() queue(app, function() return app.presenter.run() end) end)
    api.ImGui_EndDisabled(ctx)
    api.ImGui_SameLine(ctx)
    api.ImGui_BeginDisabled(ctx, app.mode ~= "reaper" and not app.player.active)
    button(app, app.player.active and "Stop Preview##global" or "Stop Listening##global", function()
        if app.player.active then app.player.stop()
        else queue(app, function() return app.host.stop_listening() end) end
    end)
    api.ImGui_EndDisabled(ctx)
    api.ImGui_SameLine(ctx)
    button(app, "Panels", function() ui.library = not ui.library end)
    api.ImGui_SameLine(ctx)
    button(app, "Inspector", function() ui.inspector = not ui.inspector end)
    api.ImGui_Separator(ctx)
end
local function tabs(app, vm, width)
    local api, ctx, ui = app.api, app.ctx, app.graph_ui
    local used = 0
    for _, name in ipairs(Graph.workspaces(vm.graph)) do
        local size = math.min(width - 8, api.ImGui_CalcTextSize(ctx, name) + 24)
        if used > 0 and used + size < width then api.ImGui_SameLine(ctx) else used = 0 end
        used = used + size
        local active = ui.workspace == name
        if active then
            api.ImGui_PushStyleColor(ctx, api.ImGui_Col_Button(), palette.active)
            api.ImGui_PushStyleColor(ctx, api.ImGui_Col_Text(), palette.text)
        end
        button(app, crop(api, ctx, name, size - 16) .. "##workspace/" .. name, function() navigate(app, vm, name) end)
        if active then api.ImGui_PopStyleColor(ctx, 2) end
    end
    if used + 36 < width then api.ImGui_SameLine(ctx) end
    api.ImGui_BeginDisabled(ctx, blocked(vm))
    button(app, "+##workspace", function() ui.new_space = not ui.new_space end)
    if ui.new_space then
        local name = field(app, "workspace_name", "Workspace name", ""):match("^%s*(.-)%s*$")
        button(app, "Create workspace", function() queue(app, function()
            local result = app.presenter.add_workspace(name)
            if result.ok then ui.new_space = false; navigate(app, app.presenter.view_model(), name) end
            return result
        end) end)
    end
    api.ImGui_EndDisabled(ctx)
end
function Workbench.draw(app, vm, panels)
    local api, ctx = app.api, app.ctx
    local ui = Workbench.ensure(app, vm)
    toolbar(app, vm)
    local w, h = api.ImGui_GetContentRegionAvail(ctx)
    local height = math.max(200, h - 36)
    local left = ui.library and math.min(224, math.max(175, w * .165)) or 0
    local right = ui.inspector and math.min(330, math.max(265, w * .235)) or 0
    local middle = math.max(210, w - left - right - (left > 0 and 8 or 0) - (right > 0 and 8 or 0))
    if left > 0 then child(app, "##graph_library", left, height, function() library(app, vm) end); api.ImGui_SameLine(ctx) end
    child(app, "##graph_workspace", middle, height, function()
        tabs(app, vm, middle)
        if vm.graph.groups and #vm.graph.groups>0 then
            if ui.bundle then button(app,"All cards",function() ui.bundle,ui.fit=nil,true end) end
            for _,group in ipairs(vm.graph.groups) do if group.space==ui.workspace then
                button(app,(ui.bundle==group.id and "> " or "")..group.label.."##groupTab/"..group.id,function()
                    ui.bundle,ui.fit,ui.connect_from=group.id,true,nil
                end)
                api.ImGui_SameLine(ctx)
            end end
        end
        if #ui.path > 0 or ui.workspace == "Composition" then
        button(app, (ui.workspace == "Composition" and vm.title or ui.workspace) .. "##graph_home", function()
            ui.path, ui.connect_from = {}, nil
            local outgoing = {}; for _, edge in ipairs(vm.graph.edges) do outgoing[edge.from] = true end
            for _, node in ipairs(vm.graph.nodes) do if Graph.workspace(node) == ui.workspace and not outgoing[node.id] and View.is_group(node) then app.presenter.select_node(node.id); break end end
        end)
        for index, id in ipairs(ui.path) do
            api.ImGui_SameLine(ctx)
            local node = Graph.node(vm.graph, id)
            button(app, "> " .. node.label .. "##crumb/" .. id, function()
                for at = #ui.path, index + 1, -1 do table.remove(ui.path, at) end
                ui.connect_from = nil; app.presenter.select_node(id)
            end)
        end
        end
        button(app, "Fit Graph", function() ui.fit = true end)
        for _, mode in ipairs({ "Notation", "Piano Roll" }) do
            api.ImGui_SameLine(ctx)
            local roll = mode == "Piano Roll"
            local active = roll == (not app.scores or ui.piano_roll == true)
            api.ImGui_BeginDisabled(ctx, not roll and not app.scores)
            if active then
                api.ImGui_PushStyleColor(ctx, api.ImGui_Col_Button(), palette.active)
                api.ImGui_PushStyleColor(ctx, api.ImGui_Col_Text(), palette.text)
            end
            button(app, mode, function()
                if not active and roll then Score.release(app.scores, api) end
                ui.piano_roll = roll
            end)
            if active then api.ImGui_PopStyleColor(ctx, 2) end
            api.ImGui_EndDisabled(ctx)
        end
        api.ImGui_SameLine(ctx)
        muted(app, ui.connect_from and ("Connect "..(ui.output or "Material").." to an input") or ui.tool == "Connect" and "Click a source, then a destination"
            or not app.scores and "Notation requires ScoreWright SDK v1"
            or "First 8 beats  /  Scroll to zoom")
        local scene = View.project(vm, scope(ui), ui.workspace)
        if vm.graph.groups then require("reaform.workflows.card_groups").project(scene,vm.graph,ui.workspace,ui.bundle) end
        child(app, "##node_graph", 0, 0, function() canvas(app, vm, scene) end,
            api.ImGui_WindowFlags_NoScrollbar() | api.ImGui_WindowFlags_NoScrollWithMouse())
    end)
    if right > 0 then
        api.ImGui_SameLine(ctx)
        child(app, "##graph_inspector", right, height, function() inspector(app, app.presenter.view_model(), panels) end)
    end
    api.ImGui_Separator(ctx)
    local mode = app.mode == "reaper" and "Linked REAPER" or "Offline example"
    local status = vm.historical and "History: editing disabled" or vm.recovery and "MIDI recovery required" or vm.message
    local active = app.player.active
    if active and not vm.error then
        status = string.format("%s  /  %s  /  %g BPM  /  %.1f of %.1f s",
            active.job and "Preparing" or active.loop and "Looping" or "Playing", active.label, active.bpm, active.position, active.seconds)
    end
    if rawget(api, "ImGui_IsKeyPressed") and api.ImGui_IsWindowFocused(ctx, api.ImGui_FocusedFlags_ChildWindows())
        and not api.ImGui_IsAnyItemActive(ctx) and api.ImGui_IsKeyPressed(ctx, api.ImGui_Key_Space(), false) then
        if active then app.player.stop()
        elseif vm.detail and Graph.workspace(vm.detail.node) == ui.workspace then app.audition(vm.selected_node_id, false) end
    end
    text(app, mode .. "  /  " .. vm.current_branch .. "   |   " .. status)
end
return Workbench
