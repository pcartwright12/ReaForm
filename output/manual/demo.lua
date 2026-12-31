local dir=debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)/demo.lua")
local root=dir:match("^(.*)/output/manual")
package.path=root.."/?.lua;"..package.path
local start=reaper.time_precise()
local function begin()
if reaper.time_precise()-start<2 then reaper.defer(begin) return end
local G=require("reaper.composition_main")
local R=require("reaform.rulesets.networks")
local function launch(example)
return G.run({load=false,autosave=false,example=example,path="Evening Sketch.json",width=1480,height=948,force_size=true,window_position={40,40}})
end
local app=launch("graph")
local count,mode,scroll,prev=0,"harmony",0
local child=app.api.ImGui_BeginChild
app.api.ImGui_BeginChild=function(ctx,key,...)
 local visible=child(ctx,key,...)
 if visible and key=="##graph_inspector" then app.api.ImGui_SetScrollY(ctx,scroll) end
 return visible
end
local function add(key,label)
 local r=app.presenter.add_stage("generate","development",label,nil,{workspace="Motifs",operation={kind="generate",ruleset=key,options=R.options(key)},no_parent=true})
 assert(r.ok)
 app.graph_ui.reveal=app.presenter.selected_node_id
end
local function frame()
 if not app.open then return end
 count=count+1
 local f=io.open(dir.."/view.txt","r")
 if f then mode=f:read("*l") or mode;f:close() end
 if mode=="done" then app.open=false return end
 if count==4 then add("harmony_net","Harmony network") end
 if count>5 then
 if mode=="palette" and not app.alt then
 app.open=false;app=launch("palette");app.alt=true
 elseif app.alt then
 app.canvas_ui.surface=({arrange="Arrange Piece",map="Composition Map",orchestrate="Orchestrate",inspector="Inspector"})[mode] or "Palette & Canvas"
 else
 if mode=="duet" and not app.duet then app.duet=true;add("duet_net","Structural duet") end
 app.graph_ui.query=app.duet and "duet" or "harmony"
 local id=app.presenter.selected_node_id
 local d=app.drafts["graph/"..id.."/network"]
 scroll=({harmony=189,evidence=185,duet=186,motif=190,form=850,takes=990,links=396})[mode] or 0
 if d then
 if not app.duet then
 d.card=mode=="evidence" and "idea" or "xyz"
 d.link=mode=="evidence" and "evidence" or mode=="links" and "movement" or "function"
 else
 d.card=mode=="motif" and "M1" or "cantus"
 d.link="mapM1"
 d.first,d.last=3,5
 if mode=="form" then
 d.o.plan=R.plan()
 d.o.plan.sections={{first=0,last=4,repeats=1},{first=6,last=9,repeats=2},{first=0,last=4,repeats=1}}
 else d.o.plan=nil end
 if mode=="takes" and prev~=mode then d.takes=R.explore("duet_net",d.o,3,5);d.base=require("reaform.utils.data").copy(d.o) end
 end
 end
 end
 end
 prev=mode
 reaper.defer(frame)
end
reaper.defer(frame)
end
begin()
