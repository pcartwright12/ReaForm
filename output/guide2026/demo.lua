local dir=debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)/demo.lua")
local root=dir:match("^(.*)/output/guide2026")
package.path=root.."/?.lua;"..package.path
local start=reaper.time_precise()
local function begin()
if reaper.time_precise()-start<2 then reaper.defer(begin) return end
local app=require("reaper.composition_main").run({load=false,autosave=false,example="graph",path="Evening Sketch.json",width=1430,height=905,force_size=true,window_position={30,40}})
app.window_title="ReaForm Composition###GuideDemo"
local a,c=app.api,app.ctx
local S=require("reaform.rulesets.studio")
local D=require("reaform.utils.data")
local UI=require("reaper.ruleset_studio")
local op={kind="generate",ruleset="cantus",options={profile="textbook_v1",seed=3,rules={}}}
local edited=D.copy(op)
edited.options.rules={step={limit=3,weight=2}}
local preset=S.make("cantus","Wider steps",edited.options.rules)
app.presets={preset}
local takes=S.compare(edited,nil,{})
local count=0
local function frame()
 if not app.open then return end
 count=count+1
 local f=io.open(dir.."/view.txt","r")
 local mode=f and f:read("*l") or "graph"
 if f then f:close() end
 if mode=="done" then app.open=false return end
 if count==4 then assert(app.presenter.add_stage("generate","development","Cantus firmus",nil,{workspace="Motifs",operation=op,no_parent=true}).ok) end
 if count>6 then
 local id=app.presenter.selected_node_id
 local prefix="graph/"..id.."/"
 app.drafts[prefix.."rules"]=mode=="open"
 app.graph_ui.query=mode=="duet" and "first" or "cantus"
 if count==9 then app.graph_ui.reveal=id end
 if mode=="duet" and not app.duet then
 app.duet=true
 assert(app.presenter.add_stage("generate","development","First species",id,{workspace="Motifs",operation={kind="generate",ruleset="counterpoint",options={profile="textbook_v1",seed=1}}}).ok)
 app.graph_ui.reveal=app.presenter.selected_node_id
 end
 if mode=="history" then app.canvas_ui.surface="History / Compare" elseif mode=="setup" then app.canvas_ui.surface="Project / Setup" else app.canvas_ui.surface="Graph" end
 if mode=="transform" and not app.showing then
 app.showing=true
 app.graph_ui.query=""
 Wb=require("reaper.composition_workbench")
 Wb.navigate(app,app.presenter.view_model(),"Composition","phrase")
 app.graph_ui.path={"section_a","phrase"}
 app.presenter.select_node("augment")
 local operation=D.copy(app.presenter.view_model().detail.node.operation)
 operation.duration_scale=3
 app.presenter.dispatch({{kind="configure",node_id="augment",operation=operation}})
 app.graph_ui.fit=true
 end
 if mode=="transform" then app.graph_ui.query="" end
 if mode=="arrange" then
 app.open=false
 local second=require("reaper.composition_main").run({example="palette",load=false,autosave=false,width=1430,height=905,force_size=true,window_position={50,60}})
 local function show()
 if not second.open then return end
 second.canvas_ui.surface="Arrange Piece"
 local file=io.open(dir.."/view.txt","r")
 if file then if file:read("*l")=="done" then second.open=false end;file:close() end
 reaper.defer(show)
 end
 reaper.defer(show);return
 end
 if mode=="one" or mode=="two" then
 local W=require("reaper.composition_workbench")
 local Style=require("reaper.imgui_style")
 local font=require("reaper.theme_adapter").push_font(app.theme,a,c)
 local colors=Style.apply_theme_tokens(c,a,W.tokens(app))
 local vars=Style.apply_context_defaults(c,a)+W.apply_style(app)
 a.ImGui_SetNextWindowSize(c,1190,820)
 a.ImGui_SetNextWindowPos(c,130,70)
 if a.ImGui_Begin(c,"Ruleset Studio - Guide") then
 for i,tab in ipairs(mode=="one" and {"Rules","New condition","Presets"} or {"Blend","Compare","Rules"}) do
 if i>1 then a.ImGui_SameLine(c) end
 local key=mode..i
 if a.ImGui_BeginChild(c,key,383,780) then
 local d=app.drafts[key.."studio/"]
 if d then
 d.tab=tab
 d.filter="step"
 d.title=preset.name
 d.preset=preset
 d.selected={step=true}
 d.newName="ceiling"; d.metric="pitch"; d.value=64
 d.interpolate=true
 if tab=="Compare" then d.first={};d.preview=takes;d.token=D.fingerprint({edited,{},false}) end
 if tab=="Blend" then d.rules={} end
 end
 a.ImGui_Text(c,"Ruleset Studio")
 UI.draw(app,D.copy(op),{id=id,operation=tab=="Blend" and op or edited},key,function() end,true)
 a.ImGui_EndChild(c)
 end
 end
 a.ImGui_End(c)
 end
 a.ImGui_PopStyleVar(c,vars);a.ImGui_PopStyleColor(c,colors)
 if font then a.ImGui_PopFont(c) end
 end
 end
 reaper.defer(frame)
end
reaper.defer(frame)
end
begin()
