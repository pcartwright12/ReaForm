local function run()
local D=require("reaform.utils.data")
local L=require("reaform.rulesets.library")
require("reaform.core.generator_registry").install(L)
local V=require("reaform.rulesets.material_views")
local M=require("reaform.core.material")
local line=M.demo()
local views=V.read(line)
assert(D.equal(views.Intervals,{4,3}) and D.equal(views.Range,{60,67}))
assert(D.equal(views.Contour,{1,1}) and views.Duration==4)
views.Material.events[1].pitch=0
assert(line.events[1].pitch==60)
local n=3
local G=require("reaform.core.composition_graph")
local graph={nodes={{id="s",label="Source",phase="materials",operation={kind="source"}},
    {id="c",label="Combine",phase="development",operation={kind="compose"}}},
    edges={{id="a",mode="auto",from="s",to="c",output="Pitch",port="Pitch"},
           {id="b",mode="auto",from="s",to="c",output="Rhythm",port="Rhythm"}}}
assert(G.validate(graph).ok)
graph.edges[1].output="Duration"
assert(not G.validate(graph).ok)
graph.edges[1].output="Pitch"
assert(D.equal(L.ports.project(line,"Pitch"),{60,64,67}))
n=n+3
local P=L.processes
local input={{port="Material",material=line}}
local pass,report=P.execute(P.index.pitch_stats.create(),input)
assert(pass.ok and D.equal(pass.data,line) and #report.findings==3)
assert(P.execute(P.index.channel.create(),input).data.events[1].channel==0)
assert(P.execute(P.index.velocity.create(),input).data.events[1].velocity==72)
assert(loadfile("reaper/composition_workbench.lua"))
n=n+3
local guide=D.copy(line)
guide.events[1].pitch=72
local link={port="Pitch",material=guide,relationship={align="Stretch",behavior="Influence",weight=50}}
local mapped=P.index.follow_Pitch.create()
assert(P.execute(mapped,{input[1],link}).data.events[1].pitch==66)
link.relationship.behavior="Require"
assert(not P.execute(mapped,{input[1],link}).ok)
assert(L.ports.valid({},mapped,link))
link.relationship.weight=101
assert(not L.ports.valid({},mapped,link))
n=n+4
local Groups=require("reaform.workflows.card_groups")
local f=Groups.add(graph,"Phrase",{s=true,c=true},"Composition")
local view=require("reaform.workflows.graph_workbench")
local function project(id) return Groups.project(view.project({graph=graph,catalog={}}),graph,"Composition",id) end
assert(#project().nodes==1 and #project(f.id).nodes==2)
Groups.save(graph,f,{s=line})
local copy=Groups.insert(graph,graph.templates[1],"Composition")
assert(next(copy) and #graph.nodes==4 and G.validate(graph).ok)
assert(#project().nodes==2 and #graph.edges==4)
n=n+3
local control=P.index.control.create()
control.settings.mode,control.settings.values="Curve","50 100"
local driven={nodes={{id="s",phase="materials",label="Line",operation={kind="source"}},
    {id="v",phase="development",label="Velocity",operation=P.index.velocity.create()},
    {id="k",phase="development",label="Control",operation=control}},
    edges={{from="s",to="v",mode="auto",port="Material",id="m"},
           {from="k",to="v",mode="auto",parameter="percent",id="k1"}}}
local function realize(g)
    return require("reaform.engine.relational_engine").evaluate({graph=g,sources={s=line},outputs={},generated={},statuses={},manual={},provenance={}},{"s","k"})
end
local result=realize(driven)
assert(result.ok and result.data.state.outputs.v.events[1].velocity==45)
assert(result.data.state.outputs.v.events[3].velocity==68)
assert(D.equal(driven.nodes[2].operation.settings,{percent=80}))
driven.edges[2].parameter="seed"
assert(not G.validate(driven).ok)
assert(loadfile("reaper/composition_workbench.lua"))
n=n+4
local file=require("reaper.card_midi")
local decoded=file.decode(file.encode(line))
assert(M.validate(decoded).ok and D.equal(V.read(decoded).Pitch,views.Pitch))
assert(D.equal(V.read(decoded).Rhythm,views.Rhythm))
assert(not pcall(file.decode,"bad"))
local destination=P.index.destination.create()
assert(D.equal(P.execute(destination,input).data,line))
local target=D.copy(driven)
target.nodes[1].operation=destination
assert(not G.validate(target).ok)
local Gui=require("reaper.composition_main")
local fake=require("reaform.tests.support.composition_ui_fake")
local app=assert(Gui.create_app({example="graph",load=false,autosave=false}).data)
local function frame(opt)
    local api,state,draw=fake.create(opt or {})
    app.api,app.ctx,app.mermaid=api,{},draw
    Gui.render_frame(app);state.assert_balanced();app.process_pending()
    return app.presenter.selected_node_id
end
local source=frame({click="+ Source"})
assert(app.presenter.add_note(source,line.events[1]).ok)
local function add(family,method,parent)
    if parent then app.presenter.select_node(parent) end
    local id=frame({select={["##operation"]=family,["##technique"]=method},click="+ "..family})
    frame()
    assert(id~=parent and app.presenter.audition_source(id),method)
    return id
end
local analysis=add("Analyze","Pitch and intervals",source)
local gain=add("Transform","Shape velocity",analysis)
local knob=add("Control","Numeric control")
app.presenter.select_node(gain)
frame({select={["percent##control"]="Numeric control##drive/"..knob}})
assert(app.presenter.audition_source(gain).events[1].velocity==1)
local out=add("Output","MIDI destination",gain)
assert(D.equal(app.presenter.audition_source(out).events,app.presenter.audition_source(gain).events))
assert(not app.presenter.connect(out,gain,"Material").ok)
local before=app.workflow.snapshot()
frame({checks={["Manage groups"]=true,["Pitch and intervals##member/"..analysis]=true,
    ["Shape velocity##member/"..gain]=true},click="Group checked cards"})
local after=app.workflow.snapshot()
assert(after.graph.groups and #after.graph.groups==1 and D.equal(before.outputs,after.outputs))
frame()
local persistence=require("reaform.core.persistence")
local replay=persistence.decode_value(persistence.encode_value(after).data).data
assert(G.validate(replay.graph).ok and D.equal(replay.graph.edges,after.graph.edges))
n=n+7
n=n+5
local portable=Groups.decode(Groups.encode(graph.templates[1]))
local fresh={nodes={},edges={}}
local copied=Groups.insert(fresh,portable,"Composition")
assert(next(copied) and G.validate(fresh).ok and #fresh.nodes==2)
assert(not pcall(Groups.decode,"{}"))
local bad=D.copy(portable)
bad.nodes[1].operation.kind="action"
assert(not pcall(Groups.encode,bad))
for _,name in ipairs(V.names) do
    local op=P.index.inspect.create()
    local check={material=line,port="Material",output=name}
    assert(L.ports.valid({},op,check) and P.execute(op,{check}).ok)
end
local interval=P.index.follow_Intervals.create()
local follow=P.execute(interval,{input[1],{port="Intervals",material=line}})
assert(follow.ok and D.equal(V.read(follow.data).Pitch,{60,64,67}))
n=n+5
local oldgraph=D.copy(graph)
assert(not pcall(Groups.add,graph,"bad",{s=true},"Composition"))
assert(D.equal(graph,oldgraph))
local ctrl=require("reaform.rulesets.card_controls")
local pattern=ctrl.parse({mode="Pattern",values="20 50",seed=2})
assert(ctrl.sample(pattern,3,0)==20)
local random=ctrl.parse({mode="Random",values="5 10 15",seed=42})
assert(ctrl.sample(random,4,0)==ctrl.sample(random,4,0))
local state=app.workflow.snapshot()
local family=G.node(state.graph,out)
assert(family.operation.ruleset=="destination" and #state.bindings==0)
local replayed=require("reaform.engine.relational_engine").evaluate(replay,{source,knob})
assert(replayed.ok and D.equal(replayed.data.state.outputs[out],after.outputs[out]))
n=n+5
local native=require("reaform.tests.support.reaper_api_fake").create()
local project=native.current
project.cursor=3.25
local original=native.fixture.take.midi
app=assert(Gui.create_app({example="graph",mode="reaper",api=native,load=false,autosave=false}).data)
local idea=frame({click="+ Source"})
assert(app.presenter.add_note(idea,line.events[1]).ok)
local dest=add("Output","MIDI destination",idea)
local selected="Create MIDI item on selected track"
local new="Create MIDI item on new track"
frame({click=selected})
assert(app.presenter.error and #project.items==1 and #app.workflow.snapshot().bindings==0,app.presenter.message)
native.fixture.track.selected=true
local write=native.MIDI_SetAllEvts
native.MIDI_SetAllEvts=function(take,bytes)
    native.MIDI_SetAllEvts=write
    return false
end
frame({click=new})
assert(app.presenter.error and #project.tracks==1 and #project.items==1 and native.undo_depth==0)
assert(#app.workflow.snapshot().bindings==0 and not app.workflow.recovery())
frame({click=selected})
local linked=app.workflow.snapshot().bindings[1]
assert(linked and linked.node_id==dest and linked.item_id==project.items[2].guid,app.presenter.message)
assert(project.items[2].track==native.fixture.track and project.items[2].position==project.cursor and project.items[2].loop==0)
assert(linked.ownership.contents and linked.ownership.duration and not linked.ownership.track and not linked.ownership.position)
local previous=project.items[2].takes[1].midi
assert(#previous>0 and app.presenter.add_note(idea,line.events[2]).ok)
assert(#project.items==2 and project.items[2].takes[1].midi~=previous)
app.presenter.select_node(dest)
native.fixture.track.selected=false
frame({click=new})
assert(#project.tracks==2 and #project.items==3 and project.items[3].track==project.tracks[2],app.presenter.message)
assert(project.items[3].takes[1].midi==project.items[2].takes[1].midi and #app.workflow.snapshot().bindings==2)
assert(native.fixture.take.midi==original and native.fixture.item.selected and native.undo_depth==0)
n=n+6
return {name="Six-card workbench",count=n}
end
return {run=run}
