local function run()
local C=require("reaform.rulesets.card_catalog")
local L=require("reaform.rulesets.library")
local n=0
for _,d in ipairs(C.list) do
    local a=d.create()
    assert(L.valid_options(a.options,d.key) and d.min==L.input_count(d.key))
    a.options.seed=94
    assert(d.create().options.seed~=94)
    n=n+1
end
assert(n==#L+#L.networks and C.by_key.species_2.inputs[1].required)
require("reaform.core.generator_registry").install(L)
local Change=require("reaform.workflows.card_change")
local graph={nodes={{id="g",phase="development",label="Cantus firmus",operation=C.by_key.cantus.create()}},edges={}}
graph.nodes[1].operation.options.seed=17
local nextGraph=assert(Change.preview(graph,"g","twelve_tone"))
assert(graph.nodes[1].operation.ruleset=="cantus")
assert(Change.preview(nextGraph,"g","cantus").nodes[1].operation.options.seed==17)
assert(loadfile("reaper/composition_workbench.lua"))
n=n+1
local G=require("reaform.core.composition_graph")
local waiting=C.by_key.species_2.create()
local empty={nodes={{id="a",phase="development",label="Partner",operation=waiting}},edges={}}
assert(not G.validate(empty).ok)
waiting.await_input=true
assert(G.validate(empty).ok and not L.run(waiting).ok)
graph.nodes[2]={id="s",phase="materials",label="Line",operation={kind="source"}}
local linked=assert(Change.preview(graph,"g","species_2","s"))
linked.edges[1].mode="pinned"
linked.edges[1].revision_id="rev"
local switched=assert(Change.preview(linked,"g","counterpoint"))
assert(switched.edges[1].revision_id=="rev")
local detached=assert(Change.preview(switched,"g","cantus"))
assert(#detached.edges==0)
assert(Change.preview(detached,"g","counterpoint").edges[1].revision_id=="rev")
n=n+4
local line=require("reaform.core.material").demo()
assert(L.check_input("species_2",line).ok)
line.events[2].start=0
assert(not L.check_input("species_2",line).ok)
local Gui=require("reaper.composition_main")
local fake=require("reaform.tests.support.composition_ui_fake")
local app=assert(Gui.create_app({example="graph",load=false,autosave=false}).data)
local function frame(options)
    local api,state,graph=fake.create(options)
    app.api,app.ctx,app.mermaid=api,{},graph
    Gui.render_frame(app);state.assert_balanced();app.process_pending()
end
frame({select={["##new_ruleset"]="Cantus firmus"},click="+ Generate"})
local cf=app.presenter.selected_node_id
assert(app.presenter.audition_source(cf))
frame({select={["##new_ruleset"]="Second species"},click="+ Generate"})
local cp=app.presenter.selected_node_id
assert(cp~=cf and not app.presenter.audition_source(cp))
frame({select={["##required"]="Cantus firmus##input/"..cf}})
assert(app.presenter.audition_source(cp))
n=n+3
local studio=require("reaform.rulesets.studio")
app.presenter.select_node(cf)
app.presets={}
local policy={["user.ceiling"]={metric="pitch",operator="<=",value=64,level="preference",weight=1}}
studio.save(app.presets,"cantus","Ceiling",policy)
frame({select={["##policy/"..cf]="Ceiling / v1 / cantus"}})
local function recipe(id) return G.node(app.workflow.snapshot().graph,id).operation end
assert(not recipe(cf).options.rules)
frame({click="Generate with settings"})
assert(require("reaform.utils.data").equal(recipe(cf).options.rules,policy))
assert(recipe(cf).options.profile=="textbook_v1" and recipe(cf).options.seed==3)
n=n+2
local D=require("reaform.utils.data")
local original=app.workflow.snapshot()
local cpInput=G.inputs(original.graph,cp)[1]
frame({select={["##active_ruleset"]="First species"},click="Apply ruleset change"})
assert(recipe(cf).ruleset=="cantus")
frame({click="Cancel change"})
app.presenter.select_node(cp)
frame({select={["##active_ruleset"]="First species"},click="Apply ruleset change"})
assert(recipe(cp).ruleset=="counterpoint")
assert(D.equal(cpInput,G.inputs(app.workflow.snapshot().graph,cp)[1]))
frame({select={["##active_ruleset"]="Twelve-tone row"},click="Apply ruleset change"})
assert(recipe(cp).ruleset=="twelve_tone")
local P=require("reaform.core.persistence")
local replay=P.decode_value(P.encode_value(app.workflow.snapshot()).data).data
assert(D.equal(cpInput,G.inputs(assert(Change.preview(replay.graph,cp,"species_2")),cp)[1]))
local invalid=D.copy(replay.graph)
G.node(invalid,cp).operation=C.by_key.species_2.create()
G.node(invalid,cp).operation.await_input=true
local head=app.workflow.head_id()
assert(not app.presenter.dispatch({{kind="graph",graph=invalid}},{require_ready=cp}).ok)
assert(head==app.workflow.head_id() and app.presenter.audition_source(cp))
n=n+5
local function add(kind,method,parent)
    app.presenter.select_node(parent or cf)
    frame({select={["##operation"]=kind,["##technique"]=method},click="+ "..kind})
    local id=app.presenter.selected_node_id
    assert(id~=(parent or cf),kind)
    frame({})
    return id
end
local trans=add("Transform","Augment")
assert(app.presenter.audition_source(trans).duration==2*app.presenter.audition_source(cf).duration)
local mix=add("Transform","Pitch + Rhythm + Dynamics")
assert(recipe(mix).dynamics and app.presenter.connect(cf,mix,"Rhythm").ok)
assert(app.presenter.connect(trans,mix,"Dynamics").ok and app.presenter.audition_source(mix))
local net=add("Transform","Harmony network")
assert(#app.presenter.audition_source(net).events==12)
local ev=add("Analyze","Cantus firmus")
local assessment=app.workflow.snapshot().statuses[ev].assessment
assert(assessment and assessment.passed)
assert(D.equal(app.presenter.audition_source(ev).events,app.presenter.audition_source(cf).events))
app.presenter.select_node(cf)
frame({click="Second species##generate/species_2"})
local second=app.presenter.selected_node_id
local paired=add("Analyze","Second species",second)
assert(not app.presenter.audition_source(paired))
assert(app.presenter.connect(cf,paired,"Cantus firmus").ok)
assert(app.workflow.snapshot().statuses[paired].assessment.passed)
frame({click="Evaluate with settings"})
n=n+6
local multi=D.copy(graph)
multi.nodes[1].operation=C.by_key.duet_net.create()
multi.nodes[3]={id="b",phase="materials",label="Other",operation={kind="source"}}
multi.edges={{id="one",from="b",to="g",mode="manual",order=1},
    {id="two",from="s",to="g",mode="pinned",revision_id="earlier",order=2}}
local solo=assert(Change.preview(multi,"g","species_2","s"))
local restored=assert(Change.preview(solo,"g","duet_net"))
assert(D.equal(restored.edges,multi.edges))
assert(D.equal(restored.nodes[1].operation,multi.nodes[1].operation))
n=n+1
local saved=P.decode_value(P.encode_value(app.workflow.snapshot()).data).data
local evaluation=require("reaform.engine.relational_engine").evaluate(saved,{paired})
assert(evaluation.ok and evaluation.data.state.statuses[paired].assessment.passed)
local changed=G.node(saved.graph,paired)
changed.operation.options.rules={["user.never"]={metric="pitch",operator="<=",value=0,level="error"}}
local negative=require("reaform.engine.relational_engine").evaluate(saved,{paired})
assert(negative.ok and not negative.data.state.statuses[paired].assessment.passed)
assert(D.equal(negative.data.state.outputs[paired].events,saved.outputs[second].events))
n=n+2
return {name="Generic cards",count=n}
end
return {run=run}
