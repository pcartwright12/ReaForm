local D=require("reaform.utils.data")
local M=require("reaform.core.material")
local Midi=require("reaform.core.midi_snapshot")
local Options=require("reaform.core.transform_options")
local Runner=require("reaform.engine.transform_runner")
local Engine=require("reaform.engine.relational_engine")
local Graph=require("reaform.core.composition_graph")
local L=require("reaform.rulesets.library")
local V=require("reaform.rulesets.material_views")
local P=require("reaform.core.persistence")
local function ok(r) assert(r.ok,r.errors[1] and r.errors[1].message);return r.data end
local function run()
    require("reaform.core.generator_registry").install(L)
    local count=0
    local function check(v,msg) assert(v,msg);count=count+1 end
    local function eq(a,b) check(D.equal(a,b),D.canonical(a).." expected "..D.canonical(b)) end
    local function pitches(m) return V.read(m).Pitch end
    local demo=M.demo()
    local op={kind="relation",transpose=12}
    local function transform(o,m,other,recipe)
        local r=D.copy(recipe or op)
        r.mechanisms=o
        return ok(Runner.run(r,{{material=m or demo,port="Material",edge_id="a"}},"out",L,other))
    end
    eq(transform({strength=0}),demo)
    eq(transform({probability=0}),demo)
    eq(transform({threshold=4}),demo)
    eq(pitches(transform({strength=50})),{66,70,73})
    eq(pitches(transform({low=61,condition="Weak beats",strength=0,strength_end=100,finish=4})),{60,67,73})
    eq(pitches(transform({first=1,last=2})),{60,76,67})
    eq(pitches(transform({condition="Strong beats",meter=2})),{72,64,79})
    eq(pitches(transform({condition="Rising"})),{60,76,79})
    eq(pitches(transform({condition="Falling"})),{60,64,67})
    eq(pitches(transform({keep_pitch=true})),{60,64,67})
    eq(pitches(transform({iterations=2})),{84,88,91})
    eq(pitches(transform({parameter="transpose",target=0,finish=2})),{72,70,67})
    local extreme=M.demo()
    extreme.events[3].pitch=127
    eq(pitches(transform({high=70},extreme)),{72,76,127})
    local scale=L.processes.index.diatonic.create()
    scale.settings.steps=0
    scale.mechanisms={parameter="steps",target=7,finish=2}
    eq(pitches(ok(L.processes.execute(scale,{{port="Material",material=demo}}))),{60,71,79})
    local pedal=transform({strength=100,strength_end=0,finish=1},demo,nil,L.processes.index.sustain.create())
    local sustain={}
    for _,e in ipairs(pedal.events) do if e.kind=="midi" then sustain[#sustain+1]=e.message_hex end end
    eq(sustain[1],"b0407f")
    eq(sustain[#sustain],"b04000")
    eq(pitches(transform({strength=0,strength_end=100,finish=2,curve="Steps"})),{60,76,79})
    local down=transform({},nil,nil,{kind="relation",transpose=-12})
    eq(pitches(transform({finish=2},demo,down)),{72,64,55})
    eq(pitches(transform({morph=100,morph_end=100},demo,down)),{48,52,55})
    local repeated={kind="relation",repeats=2}
    eq(#transform({keep_count=true},demo,nil,repeated).events,3)
    local faded=transform({strength=50},demo,nil,repeated)
    eq(V.read(faded).Velocity,{90,90,90,45,45,45})
    eq(V.read(transform({keep_lengths=true},demo,nil,{kind="relation",duration_scale=2})).Durations,{1,1,2})
    eq(V.read(transform({keep_onsets=true},demo,nil,{kind="relation",duration_scale=2})).Onsets,{0,1,2})
    local line=ok(M.realize(demo,"long",1,10))
    local a=transform({seed=9,probability=50},line)
    eq(a,transform({seed=9,probability=50},line))
    check(not D.equal(a,transform({seed=10,probability=50},line)))
    local raw=ok(Midi.material({midi_hex=ok(Midi.render(demo,960)),ticks_per_beat=960,length_beats=4},"raw"))
    raw.events[3].selected=true
    raw.events[#raw.events+1]={kind="midi",id="pedal",start=0,message_hex="b0407f"}
    local selected=transform({condition="Selected in MIDI",strength=50},raw)
    eq(pitches(selected),{60,70,67})
    check(Midi.render(selected,960).ok)
    local cc=transform({keep_messages=true},raw,nil,L.processes.index.cc_shape.create())
    eq(#cc.events,#raw.events)
    local named=M.demo()
    named.events[2].voice_id="upper"
    named.events[2].velocity=30
    named.events[2].channel=1
    eq(pitches(transform({voice="upper",maximum=40,channel=2},named)),{60,76,67})
    local locked=M.demo()
    locked.events[2].locked=true
    eq(pitches(transform({strength=50},locked)),{66,64,73})
    local unlock=L.processes.index.lock.create()
    unlock.settings.action="Unlock"
    unlock.settings.by="All"
    eq(transform({},locked,nil,unlock),demo)
    local total=0
    local function exercise(recipe,ports)
        local inputs={}
        for i,port in ipairs(ports) do
            inputs[i]={edge_id="e"..i,port=port or nil,material=demo}
        end
        local original=D.copy(inputs)
        local function render(settings)
            local copy=D.copy(recipe)
            copy.mechanisms=settings
            local r=Runner.run(copy,inputs,"out",L)
            check(r.ok,(copy.ruleset or copy.kind).." / "..(r.errors[1] and r.errors[1].message or ""))
            return r.data
        end
        check(Options.supports(recipe,L))
        eq(render(nil),render({}))
        local mix=render({strength=45})
        check(Midi.render(mix,960).ok,recipe.ruleset or recipe.kind)
        local selective=render({condition="Weak beats",keep_onsets=true,keep_lengths=true,probability=70,
            seed=23,strength=0,strength_end=100,finish=32,low=61})
        check(Midi.render(selective,960).ok,recipe.ruleset or recipe.kind)
        local repeated=render({iterations=2})
        check(Midi.render(repeated,960).ok,recipe.ruleset or recipe.kind)
        eq(inputs,original)
        total=total+1
    end
    for _,d in ipairs(L.processes.list) do if d.family=="Transform" then exercise(d.create(),d.ports) end end
    for _,group in ipairs(require("reaform.workflows.graph_workbench").library) do
        for _,v in ipairs(group.items) do if v.kind=="relation" then exercise(v.operation,{false}) end end
    end
    exercise({kind="parallel"},{false,false})
    exercise({kind="sequence"},{false,false})
    exercise({kind="compose"},{"Pitch","Rhythm"})
    exercise({kind="compose",dynamics=true},{"Pitch","Rhythm","Dynamics"})
    for _,key in ipairs({"harmony_net","duet_net"}) do
        exercise(require("reaform.rulesets.card_catalog").by_key[key].create(),{})
    end
    eq(total,82)
    local graph={nodes={{id="s",label="Source",phase="materials",operation={kind="source"}},
        {id="a",label="A",phase="development",operation={kind="relation",transpose=12,mechanisms={finish=2}}},
        {id="b",label="B",phase="development",operation={kind="relation",transpose=-12}}},
        edges={{id="sa",from="s",to="a",mode="auto"},{id="sb",from="s",to="b",mode="auto"},
        {id="ba",from="b",to="a",mode="auto",morph=true}}}
    local state={graph=graph,statuses={},sources={s=demo},generated={},outputs={},provenance={},manual={}}
    local out=ok(Engine.evaluate(state,{"s"})).state
    eq(pitches(out.outputs.a),{72,64,55})
    eq(#Graph.inputs(graph,"a"),1)
    eq(#out.provenance.a.inputs,2)
    local saved=ok(P.decode_value(ok(P.encode_value(out))))
    saved.graph.nodes[3].operation.transpose=0
    eq(pitches(ok(Engine.evaluate(saved,{"b"})).state.outputs.a),{72,70,67})
    graph.nodes[3].operation.mechanisms={}
    graph.edges[4]={id="ab",from="a",to="b",mode="auto",morph=true}
    check(not Graph.validate(graph).ok)
    graph.edges[4]=nil
    graph.nodes[2].operation.mechanisms.iterations=0
    check(not Graph.validate(graph).ok)
    local Gui=require("reaper.composition_main")
    local fake=require("reaform.tests.support.composition_ui_fake")
    local app=ok(Gui.create_app({example="graph",load=false,autosave=false}))
    local function frame(options)
        local api,st,draw=fake.create(options or {})
        app.api,app.ctx,app.mermaid=api,{},draw
        Gui.render_frame(app);st.assert_balanced();app.process_pending()
        return app.presenter.selected_node_id
    end
    local source=frame({click="+ Source"})
    for _,e in ipairs(demo.events) do ok(app.presenter.add_note(source,e)) end
    local function add(label)
        app.presenter.select_node(source)
        return frame({select={["##operation"]="Transform",["##technique"]=label},click="+ Transform"})
    end
    local target=add("Invert")
    local id=add("Transpose")
    local k="graph/"..id.."/mechanisms/"
    frame({click="Transform controls"})
    frame({numbers={["##"..k.."strength"]=50},select={["##"..k.."branch"]="Invert##"..target},click="Apply transform controls"})
    local vm=app.presenter.view_model()
    check(vm.detail.node.operation.mechanisms,app.presenter.message)
    eq(vm.detail.node.operation.mechanisms.strength,50)
    eq(#Graph.inputs(vm.graph,id,true),2)
    frame({checks={["Select notes##"..k.."selection"]=true,["Apply conditionally##"..k.."conditions"]=true,
        ["Vary over time##"..k.."ramp"]=true,["Preserve properties##"..k.."preserve"]=true,
        ["Onsets##"..k.."keep_onsets"]=true},
        numbers={["##"..k.."low"]=61,["##"..k.."finish"]=32,["##"..k.."probability"]=70,
            ["##"..k.."strength_end"]=100,["##"..k.."target/transpose"]=2},
        select={["##"..k.."condition"]="Weak beats",["##"..k.."parameter"]="Transpose##transpose"},
        click="Apply transform controls"})
    local controls=app.presenter.view_model().detail.node.operation.mechanisms
    eq(controls.condition,"Weak beats")
    eq(controls.low,61)
    eq(controls.finish,32)
    eq(controls.strength_end,100)
    eq(controls.keep_onsets,true)
    eq(controls.target,2)
    frame({click="Remove transform controls"})
    eq(#Graph.inputs(app.workflow.snapshot().graph,id,true),1)
    check(not app.presenter.view_model().detail.node.operation.mechanisms)
    return {name="Shared transformation mechanisms",count=count}
end
return {run=run}
