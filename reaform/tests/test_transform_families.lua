local D=require("reaform.utils.data")
local P=require("reaform.rulesets.processes")
local M=require("reaform.core.material")
local V=require("reaform.rulesets.material_views")
local Midi=require("reaform.core.midi_snapshot")
local F=require("reaform.core.persistence")
local notes=require("reaform.core.property_composition").notes
local function run()
    local count=0
    local function check(v,msg) assert(v,msg or "Check failed");count=count+1 end
    local function eq(a,b) check(D.equal(a,b),D.canonical(a).." expected "..D.canonical(b)) end
    local function ok(r) assert(r.ok,r.errors[1] and r.errors[1].message);return r.data end
    local demo=M.demo()
    local raw=ok(Midi.material({midi_hex=ok(Midi.render(demo,960)),ticks_per_beat=960,length_beats=4},"raw"))
    local function apply(key,settings,m,other,reject)
        local d=P.index[key]
        local op=d.create()
        for k,v in pairs(settings or {}) do op.settings[k]=v end
        m=m or demo
        local copy=D.copy(m)
        local inputs={{port="Material",material=m}}
        if other then inputs[2]={port=d.ports[2],material=other} end
        local r=P.execute(op,inputs)
        assert(D.equal(m,copy),key.." changed its input")
        if reject then check(not r.ok,key.." should fail");return end
        return ok(r)
    end
    local function pitches(m) return V.read(m).Pitch end
    local function messages(m)
        local list={}
        for _,e in ipairs(m.events) do if e.kind=="midi" then list[#list+1]=e.message_hex end end
        return list
    end
    local total=0
    for _,d in ipairs(P.list) do
        if d.category then
            total=total+1
            local result=apply(d.key,nil,demo,d.ports[2] and demo)
            local native=apply(d.key,nil,raw,d.ports[2] and raw)
            check(M.validate(result).ok and Midi.render(result,960).ok,d.key)
            check(M.validate(native).ok and Midi.render(native,960).ok,d.key)
            eq(pitches(result),pitches(native))
            eq(V.midi(native),raw.midi_source)
            check(P.valid(ok(F.decode_value(ok(F.encode_value(d.create()))))),d.key.." persistence")
            if d.ports[2] then apply(d.key,nil,demo,nil,true) end
        end
    end
    eq(total,48)
    eq(pitches(apply("extension")),{60,64,67,66,69,68,71})
    eq(pitches(apply("sequential",{copies=2,step=-2})),{60,64,67,58,62,65})
    eq(pitches(apply("liquidation")),{60,64,67,60,64,60})
    eq(apply("progressive").duration,9)
    eq(pitches(apply("reduction")),{60,67})
    eq(pitches(apply("selective_pitch")),{60,65,67})
    eq(pitches(apply("diatonic_interpolation")),{60,62,64,65,67})
    eq(pitches(apply("elision",nil,demo,demo)),{60,64,60,64,67})
    local joins={
        ["Preserve A"]={60,64,67,67,64,67},
        ["Preserve B"]={60,64,60,60,64,67},
        ["Transpose A"]={53,57,60,60,64,67},
        ["Transpose B"]={60,64,67,67,71,74},
    }
    for mode,expected in pairs(joins) do
        for _,source in ipairs({demo,raw}) do
            local second=D.copy(source)
            local joined=apply("elision",{mode=mode},source,second)
            eq(second,source)
            eq(pitches(joined),expected)
            eq(V.read(joined).Onsets,{0,1,2,4,5,6})
            eq(joined.duration,8)
            local replay=ok(Midi.material({midi_hex=ok(Midi.render(joined,960)),ticks_per_beat=960,length_beats=8},"joined"))
            eq(pitches(replay),expected)
        end
    end
    local matching=M.demo()
    matching.events[1].pitch=67
    eq(pitches(apply("elision",{mode="Require match"},demo,matching)),{60,64,67,67,64,67})
    apply("elision",{mode="Require match"},demo,demo,true)
    eq(V.read(apply("elision",{mode="Timed overlap",overlap=0.5},demo,demo)).Onsets,{0,1,2,3.5,4.5,5.5})
    local high=M.demo()
    high.events[2].pitch=125
    apply("elision",{mode="Transpose B"},demo,high,true)
    apply("elision",{mode="Preserve A"},demo,apply("lock",nil,raw),true)
    local left,right=M.demo(),M.demo()
    left.events[2].start=2
    right.events[2].start=0
    right.events[2].pitch=63
    eq(pitches(apply("elision",{mode="Transpose A"},left,right)),{56,60,63,60,63,67})
    right.events[2].pitch=64
    apply("elision",{mode="Transpose A"},left,right,true)
    apply("elision",{mode="Preserve A"},left,demo,true)
    local delayed=D.copy(raw)
    delayed.duration=5
    for _,e in ipairs(delayed.events) do e.start=e.start+1 end
    delayed.events[#delayed.events+1]={id="pedal",kind="midi",start=5,message_hex="b04000"}
    local preserved=apply("elision",{mode="Preserve A"},raw,delayed)
    eq(V.read(preserved).Onsets,{0,1,2,5,6,7})
    eq(preserved.events[#preserved.events].message_hex,"b04000")
    eq(pitches(apply("interleave",nil,demo,demo)),{60,64,60,64,67,67})
    eq(pitches(apply("phrase_reorder")),{67,60,64})
    eq(apply("metric_modulation").duration,6)
    eq(apply("tuplet").duration,8/3)
    eq(apply("phase").duration,16.375)
    apply("phase",{channel=1},demo,nil,true)
    eq(apply("add_rhythm").duration,4.5)
    eq(apply("subtract_rhythm").duration,3.5)
    apply("subtract_rhythm",{amount=1},demo,nil,true)
    eq(V.read(apply("accents")).Velocity,{108,72,90})
    local guide=M.demo()
    guide.events[2].start=0.75
    eq(V.read(apply("structural_alignment",nil,demo,guide)).Onsets,{0,0.75,2})
    eq(V.read(apply("structural_alignment",{mode="Beats"},guide,demo)).Onsets,{0,1,2})
    eq(V.read(apply("structural_alignment",{mode="Measures",meter=2},guide,demo)).Onsets,{0,0,2})
    local marked=M.demo()
    marked.anchors={0,1,2}
    guide.anchors={0,0.5,2}
    eq(apply("structural_alignment",{mode="Anchors"},marked,guide).anchors,guide.anchors)
    local many={id="long",duration=2000,events={}}
    for i=1,2000 do many.events[i]={id="long"..i,kind="note",pitch=60+i%5,start=i-1,duration=1} end
    local reversed=apply("phrase_reorder",{beats=1},many)
    eq(#reversed.events,2000)
    eq(reversed.events[1].pitch,many.events[2000].pitch)
    local chord=M.demo()
    for _,e in ipairs(chord.events) do e.start=0;e.duration=4 end
    eq(#notes(apply("reharmonize")),9)
    eq(pitches(apply("chord_substitution",nil,chord)),{57,60,64})
    eq(pitches(apply("harmonic_reduction",{beats=4},chord)),{36,40,43})
    local leap=M.demo()
    leap.events[2].pitch=86
    eq(pitches(apply("voice_lead",nil,leap)),{60,62,67})
    eq(pitches(apply("resolve",{chords="C"},leap)),{60,86,84,67})
    eq(#notes(apply("imitate")),6)
    eq(#notes(apply("elaborate")),9)
    apply("reharmonize",{chords="H"},demo,nil,true)
    eq(apply("timing_humanize"),apply("timing_humanize"))
    check(not D.equal(apply("velocity_humanize"),demo))
    eq(apply("swing",{beat=2,percent=60}).events[2].start,1.2)
    check(apply("rubato").events[2].start>1)
    eq(apply("agogic").events[1].duration,1.15)
    eq(apply("phrase_dynamics").events[3].velocity,108)
    eq(messages(apply("cc_shape",{step=2})),{"b00b40","b00b6e","b00b46"})
    eq(messages(apply("sustain",{beat=4})),{"b0407f","b04000"})
    eq(pitches(apply("keyswitch")),{24,60,24,64,24,67})
    eq(messages(apply("bend",{from=-8192,step=2,depth=0})),{"e00000","e00020","e00040"})
    eq(V.read(apply("allocate",nil,chord)).Channels,{0,1,2})
    apply("allocate",{limit=2},chord,nil,true)
    eq(messages(apply("instrument",{program=42,channel=3})),{"c229"})
    eq(pitches(apply("instrument_transpose")),{62,66,69})
    eq(#notes(apply("double")),6)
    eq(V.read(apply("divisi",nil,chord)).Channels,{0,1,0})
    eq(pitches(apply("register_opt",nil,leap)),{60,62,67})
    eq(V.read(apply("redistribute")).Channels,{0,1,0})
    eq(#notes(apply("distribute_motif",nil,demo,guide)),9)
    eq(pitches(apply("range_enforce",{low=60,high=72},leap)),{60,62,67})
    eq(pitches(apply("collection_enforce",{classes="0"})),{60,60,72})
    eq(pitches(apply("harmony_enforce",{chords="C"},leap)),{60,84,67})
    eq(pitches(apply("voice_enforce",nil,leap)),{60,62,67})
    local locked=apply("lock",{indices="1 3"},leap)
    eq(pitches(apply("repair",{leap=4},locked)),{60,64,67})
    apply("repair",{leap=2},locked,nil,true)
    apply("range_enforce",{low=70},locked,nil,true)
    eq(pitches(apply("diatonic",nil,locked)),{60,88,67})
    eq(pitches(ok(M.variation(locked,"transposed",{transpose=1}))),{60,87,67})
    local unlocked=apply("lock",{by="All",action="Unlock"},locked)
    eq(unlocked,leap)
    eq(pitches(apply("diatonic",nil,apply("lock",nil,raw))),{60,65,69})
    local native=D.copy(raw)
    native.duration=4.000000000000001
    native.events[#native.events+1]={kind="midi",id="terminal",start=4,message_hex="b07b00"}
    local reduced=apply("liquidation",nil,native)
    eq(reduced.events[#reduced.events].start,reduced.duration)
    eq(reduced.events[#reduced.events].message_hex,"b07b00")
    local Gui=require("reaper.composition_main")
    local fake=require("reaform.tests.support.composition_ui_fake")
    local function frame(app,options)
        local api,state,draw=fake.create(options or {})
        app.api,app.ctx,app.mermaid=api,{},draw
        Gui.render_frame(app);state.assert_balanced();app.process_pending()
        return app.presenter.selected_node_id
    end
    for _,d in ipairs(P.list) do
        if d.category then
            local app=ok(Gui.create_app({example="graph",load=false,autosave=false}))
            local source=frame(app,{click="+ Source"})
            for _,e in ipairs(demo.events) do ok(app.presenter.add_note(source,e)) end
            local id=frame(app,{select={["##operation"]="Transform",["##transform_family"]=d.category,["##technique"]=d.label},click="+ Transform"})
            frame(app)
            check(app.presenter.view_model().detail.node.operation.ruleset==d.key,d.label)
            if d.ports[2] then ok(app.presenter.connect(source,id,d.ports[2])) end
            frame(app,{click="Apply settings"})
            check(app.presenter.audition_source(id),d.label.." inspector")
            if d.key=="elision" then
                local combo="##graph/"..id.."/elision/mode"
                for _,mode in ipairs(d.fields[1][4]) do
                    frame(app,{select={[combo]=mode},click="Apply settings"})
                    local current=app.presenter.view_model().detail.node.operation
                    eq(ok(F.decode_value(ok(F.encode_value(current)))).settings.mode,mode)
                    check((app.presenter.audition_source(id)~=nil)==(mode~="Require match"),mode)
                end
            end
        end
    end
    return {name="Expanded Transform families",count=count}
end
return {run=run}
