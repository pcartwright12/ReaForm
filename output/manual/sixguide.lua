local root=debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)/output/manual/")
local dir=root.."/output/manual/"
package.path=root.."/?.lua;"..package.path
local start=reaper.time_precise()
local function begin()
 if reaper.time_precise()-start<2 then reaper.defer(begin);return end
 local app=require("reaper.composition_main").run({load=false,autosave=false,example="graph",path="Studio study.json",width=1480,height=948,force_size=true,window_position={40,40}})
 local P=require("reaform.rulesets.processes").index
 local C=require("reaform.rulesets.card_catalog").by_key
 local function add(name,op,parent,m)
  local result=app.presenter.add_stage(op.kind,"development",name,parent,{workspace="Motifs",no_parent=not parent,operation=op,material=m})
  assert(result.ok,result.errors[1] and result.errors[1].message)
  return app.presenter.selected_node_id
 end
 local ids={}
 local count,prev,scroll=0,"",0
 local child=app.api.ImGui_BeginChild
 app.api.ImGui_BeginChild=function(ctx,key,...)
  local visible=child(ctx,key,...)
  if visible and key=="##graph_inspector" then app.api.ImGui_SetScrollY(ctx,scroll) end
  return visible
 end
 local function setup()
  local line=require("reaform.core.material").demo()
  ids.sketch=add("Opening line",{kind="source"},nil,line)
  ids.gen=add("Cantus firmus",C.cantus.create())
  ids.partner=add("First species",C.counterpoint.create(),ids.gen)
  ids.layer=add("Study duet",{kind="parallel"},ids.gen)
  assert(app.presenter.connect(ids.partner,ids.layer).ok)
  ids.follow=add("Follow Contour",P.follow_Contour.create(),ids.sketch)
  assert(app.presenter.connect(ids.gen,ids.follow,"Contour","Contour").ok)
  ids.stats=add("Pitch and intervals",P.pitch_stats.create(),ids.follow)
  ids.gain=add("Shape velocity",P.velocity.create(),ids.stats)
  local o=P.control.create()
  o.settings.mode,o.settings.values="Curve","55 110 80"
  ids.knob=add("Phrase dynamics",o)
  local graph=app.workflow.snapshot().graph
  table.insert(graph.edges,{id="env",parameter="percent",mode="auto",from=ids.knob,to=ids.gain})
  for _,e in ipairs(graph.edges) do if e.to==ids.follow and e.port=="Contour" then e.relationship={behavior="Influence",weight=75,align="Stretch"} end end
  assert(app.presenter.dispatch({{kind="graph",graph=graph}}).ok)
  ids.sink=add("Performed line",P.destination.create(),ids.gain)
  local midi=require("reaper.card_midi")
  ids.filein=add("Study.mid",{kind="source"},nil,midi.decode(midi.encode(line)))
  ids.trans=add("Transpose +7",{kind="relation",transpose=7},ids.filein)
  ids.edited=add("Edited material",P.destination.create(),ids.trans)
  ids.raw=add("Original MIDI",P.destination.create(),ids.trans)
  assert(app.presenter.connect(ids.trans,ids.raw,"Material","MIDI").ok)
  ids.props=ids.sketch;ids.switch=ids.gen;ids.overview=ids.follow;ids.group=ids.gain
 end
 local function tick()
  if not app.open then return end
  count=count+1
  if count==4 then setup() end
  if count>4 then
   local file=io.open(dir.."sixview.txt","r")
   local mode=file and file:read("*l") or "overview";if file then file:close() end
   if mode=="done" or reaper.time_precise()-start>1600 then app.open=false;return end
   local id=ids[mode] or ids.follow
   local u=app.graph_ui
   if mode~=prev then
    app.presenter.select_node(id)
    u.reveal=id;u.query="";u.workspace="Motifs";u.path={}
    u.operation=({stats="analyze",sink="output",raw="output",edited="output",knob="control"})[mode] or "transform"
    u.source_mode=mode=="filein" and "MIDI file" or "Custom MIDI"
    u.transform_key=mode=="gain" and "velocity" or "follow_Contour"
    u.analyze_key="pitch_stats";u.generate_key=mode=="partner" and "counterpoint" or "cantus"
    u.groups_open=mode=="group"
    app.drafts["properties/"..ids.sketch]=mode=="props"
    app.drafts["properties/"..ids.filein]=mode=="filein"
    u.property=mode=="filein" and "MIDI" or "Contour"
    if mode=="group" and not u.made then
      local state=app.workflow.snapshot()
      local G=require("reaform.workflows.card_groups")
      local g=G.add(state.graph,"Shape phrase",{[ids.stats]=true,[ids.gain]=true},"Motifs")
      G.save(state.graph,g,state.sources)
      assert(app.presenter.dispatch({{kind="graph",graph=state.graph}}).ok)
      u.made=true
    end
    prev=mode
   end
   scroll=({follow=176,gen=112,group=0})[mode] or 0
   app.drafts["graph/"..ids.sketch.."/notes"]=mode=="sketch"
   if mode=="switch" then u.choice="twelve_tone" end
  end
  reaper.defer(tick)
 end
 reaper.defer(tick)
end
begin()
