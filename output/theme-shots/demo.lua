local dir=debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)/demo.lua")
local root=dir:match("^(.*)/output/theme%-shots")
package.path=root.."/?.lua;"..package.path
local start=reaper.time_precise()
local function begin()
if reaper.time_precise()-start<2 then reaper.defer(begin) return end
local app=require("reaper.composition_main").run({load=false,autosave=false,example="graph",path="Evening Sketch.json",width=1430,height=905,force_size=true,window_position={30,40}})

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
 if mode=="pipeline" or mode=="action" then
 app.open=false
 local function nextwindow(name)
 local gui=require("reaper."..name)
 local api=require("reaper.imgui_api").load(reaper,name=="gui_imgui" and "0.9" or "0.10")
 local instance=assert(gui.create_app({api=api,load=false,autosave=false,path="ReaForm.json"}).data)
 instance.api=api
 instance.ctx=api.ImGui_CreateContext("Theme preview "..name)
 instance.mermaid=app.mermaid
 local function render()
 local file=io.open(dir.."/view.txt","r")
 local which=file:read("*l");file:close()
 if which=="done" then return end
 if which=="action" and name=="pipeline_main" then nextwindow("gui_imgui");return end
 api.ImGui_SetNextWindowPos(instance.ctx,80,60,api.ImGui_Cond_Once())
 gui.render_frame(instance)
 if instance.open then reaper.defer(render) end
 end
 reaper.defer(render)
 end
 nextwindow("pipeline_main")
 return
 end
 if mode=="open" then
 local d=app.drafts[prefix.."studio/"]
 if d then d.filter="step";d.rules=D.copy(edited.options.rules) end
 end
 end
 reaper.defer(frame)
end
local child=a.ImGui_BeginChild
a.ImGui_BeginChild=function(ctx,key,...)
 local visible=child(ctx,key,...)
 if visible and key=="##graph_inspector" and app.drafts["graph/"..app.presenter.selected_node_id.."/rules"] then
 a.ImGui_SetScrollY(ctx,720)
 end
 return visible
end
reaper.defer(frame)
end
begin()

