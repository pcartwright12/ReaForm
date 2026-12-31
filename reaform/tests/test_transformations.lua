local D=require("reaform.utils.data")
local P=require("reaform.rulesets.processes")
local M=require("reaform.core.material")
local Midi=require("reaform.core.midi_snapshot")
local V=require("reaform.rulesets.material_views")
local File=require("reaform.core.persistence")
local function run()
    local count=0
    local function check(value,message)
        assert(value,message)
        count=count+1
    end
    local line=M.demo()
    local function apply(key,settings,source,reject)
        local op=P.index[key].create()
        for k,v in pairs(settings or {}) do op.settings[k]=v end
        local m=source or line
        local original=D.copy(m)
        local result=P.execute(op,{{port="Material",material=m}})
        assert(D.equal(original,m),"Modified input to "..key)
        if reject then check(not result.ok,key);return end
        assert(result.ok,result.errors[1] and result.errors[1].message)
        return result.data
    end
    local function pitches(m) return V.read(m).Pitch end
    check(D.equal(pitches(apply("diatonic",{steps=2})),{64,67,71}))
    check(D.equal(pitches(apply("diatonic",{steps=-1})),{59,62,65}))
    check(D.equal(pitches(apply("diatonic",{mode="Natural minor",steps=2})),{63,68,70}))
    check(D.equal(pitches(apply("diatonic",{tonic="G",steps=1})),{62,66,69}))
    apply("diatonic",{steps=70},nil,true)
    local frag=apply("fragment",{start=0.5,length=2})
    check(D.equal(V.read(frag).Durations,{0.5,1,0.5}) and frag.duration==2)
    check(D.equal(V.read(frag).Onsets,{0,0.5,1.5}))
    local annotated=D.copy(line)
    annotated.phrases={{start=0,duration=2},{start=2,duration=2}}
    check(D.equal(apply("fragment",{start=1},annotated).phrases,{{start=0,duration=1},{start=1,duration=1}}))
    apply("fragment",{start=4},nil,true)
    local early=apply("displace",{offset=-1.5})
    check(early.duration==2.5 and #early.events==2 and early.events[1].duration==0.5)
    check(apply("displace").duration==4.5)
    local loose=D.copy(line)
    loose.events[1].start=0.2
    check(apply("quantize",{grid=1,strength=50},loose).events[1].start==0.1)
    check(apply("quantize",{grid=1,target="Onsets and releases"},loose).events[1].duration==1)
    apply("quantize",{grid=0},nil,true)
    check(D.equal(pitches(apply("ornament",{minimum=2})),{60,64,67,69,67}))
    check(D.equal(pitches(apply("ornament",{every=3,pattern="Turn"})),{62,60,58,60,64,67}))
    local v=apply("variation",{chance=100,seed=43})
    check(v.events[1].pitch==60 and v.events[2].pitch~=64 and v.events[3].pitch==67)
    check(D.equal(v,apply("variation",{chance=100,seed=43})))
    check(D.equal(apply("variation",{chance=0}),line))
    check(D.equal(V.read(apply("articulation",{gate=50})).Durations,{0.5,0.5,1}))
    local poly=D.copy(line)
    poly.events[2].channel,poly.events[2].start=1,0
    check(apply("articulation",{basis="Next attack in voice",gate=100},poly).events[1].duration==2)
    check(D.equal(pitches(apply("voice_edit",{channel=2},poly)),{64}))
    local assigned=apply("voice_edit",{by="Pitch range",high=63,action="Assign voice ID",name="Bass"},poly)
    check(V.read(assigned).Voices[1].id=="Bass")
    check(D.equal(pitches(apply("voice_edit",{by="Voice ID",voice="Bass",action="Transpose"},assigned)),{72,64,67}))
    check(D.equal(pitches(apply("voice_edit",{action="Mute",channel=2},poly)),{60,67}))
    apply("voice_edit",{channel=16},poly,true)

    local hex=Midi.encode({{ppq=0,flags=3,message_hex="913c50"},{ppq=240,flags=0,message_hex="b10160"},
        {ppq=960,flags=0,message_hex="813c12"},{ppq=960,flags=0,message_hex="914050"},
        {ppq=1920,flags=0,message_hex="914000"}}).data
    local raw=Midi.material({midi_hex=hex,ticks_per_beat=960,length_beats=2},"raw").data
    local clipped=apply("fragment",{start=0.25,length=1},raw)
    check(D.equal(V.read(clipped).Durations,{0.75,0.25}) and clipped.events[2].start==0)
    local up=apply("voice_edit",{channel=2,action="Transpose"},raw)
    check(up.events[1].message_hex=="914850" and up.events[3].message_hex=="814812" and up.events[5].message_hex=="914c00")
    check(up.events[2].message_hex=="b10160" and up.events[1].selected and up.events[1].flags==2)
    check(apply("articulation",{gate=50},raw).events[3].start==0.5)
    local decorated=apply("ornament",{},raw)
    check(D.equal(pitches(decorated),{60,62,60,64,66,64}))
    check(V.midi(decorated).hex==hex and Midi.render(decorated,960).data~=hex)
    local terminal=D.copy(raw)
    terminal.events[6]={kind="midi",id="tail",start=2,message_hex="b07b00"}
    check(apply("articulation",{gate=150},terminal).events[6].start==2.5)
    local bad=D.copy(raw)
    table.remove(bad.events)
    apply("quantize",{},bad,true)

    local function equal(a,b) check(D.equal(a,b),D.canonical(a).." expected "..D.canonical(b)) end
    equal(pitches(apply("pitch_rotation")),{64,67,60})
    equal(pitches(apply("pitch_rotation",{shift=-4})),{67,60,64})
    equal(pitches(apply("pitch_rotation",{scope="By voice"},poly)),{67,64,60})
    local rhythm=apply("rhythm_rotation")
    equal(pitches(rhythm),{60,64,67})
    equal(V.read(rhythm).Onsets,{0,1,3})
    equal(V.read(rhythm).Durations,{1,2,1})
    equal(V.read(apply("rhythm_rotation",{shift=-1},rhythm)).Onsets,{0,1,2})
    local chord=D.copy(poly)
    chord.events[3].start=1
    local moved=apply("rhythm_rotation",{},chord)
    equal(V.read(moved).Onsets,{0,0,3})
    equal(V.read(moved).Durations,{2,2,1})
    local custom={method="Custom",order="3, 1, 2"}
    local perm=apply("permutation",custom)
    equal(pitches(perm),{67,60,64})
    equal(V.read(perm).Onsets,{0,2,3})
    equal(perm.events[1].id,line.events[3].id)
    equal(apply("permutation",{method="Custom",order="2 3 1",target="Rhythm"}),rhythm)
    equal(pitches(apply("permutation",{method="Custom",order="2 1"},chord)),{67,60,64})
    equal(apply("permutation",{seed=400}),apply("permutation",{seed=400}))
    apply("permutation",{method="Custom",order="1 1 3"},nil,true)
    apply("permutation",{method="Custom",order="1 2"},nil,true)
    equal(pitches(apply("interval_expansion")),{60,68,74})
    equal(pitches(apply("interval_expansion",{anchor="Last"})),{53,61,67})
    equal(pitches(apply("interval_compression")),{60,62,64})
    equal(pitches(apply("interval_compression",{anchor="Last"})),{63,65,67})
    equal(pitches(apply("interval_compression",{factor=0})),{60,60,60})
    equal(pitches(apply("interval_expansion",{scope="By voice"},poly)),{60,64,74})
    apply("interval_expansion",{factor=25},nil,true)
    apply("interval_compression",{factor=1.1},nil,true)
    local minor=apply("modal_remap")
    equal(pitches(minor),{60,63,67})
    equal(V.read(minor).Key,"C Natural minor")
    equal(pitches(apply("modal_remap",{toTonic="D"})),{62,65,69})
    local chromatic=D.copy(line)
    chromatic.events[1].pitch=61
    check(apply("modal_remap",{toTonic="D"},chromatic).events[1].pitch==63)
    check(apply("modal_remap",{toTonic="D",chromatic="Keep pitch"},chromatic).events[1].pitch==61)
    check(apply("modal_remap",{toTonic="D",chromatic="Lower to scale degree"},chromatic).events[1].pitch==62)
    equal(pitches(apply("pitch_class_substitution",{from="C",to="B"})),{59,64,67})
    equal(pitches(apply("pitch_class_substitution",{from="C",to="B",direction="Up"})),{71,64,67})
    equal(pitches(apply("pitch_class_substitution",{from="G",to="Ab",direction="Down"})),{60,64,56})
    local filled=apply("interpolate")
    equal(pitches(filled),{60,62,64,66,67})
    equal(V.read(filled).Onsets,{0,0.5,1,1.5,2})
    equal(V.read(filled).Durations,{0.5,0.5,0.5,0.5,2})
    equal(pitches(apply("interpolate",{count=10})),{60,61,62,63,64,65,66,67})
    equal(pitches(apply("interpolate",{scope="By voice"},poly)),{60,64,64,67})
    apply("interpolate",{},poly,true)
    local rotated=apply("pitch_rotation",{},raw)
    check(rotated.events[1].message_hex=="914050" and rotated.events[3].message_hex=="814012")
    local inserted=apply("interpolate",{},raw)
    equal(pitches(inserted),{60,62,64})
    check(inserted.events[2].message_hex=="b10160" and V.midi(inserted).hex==hex)
    local reordered=apply("permutation",{method="Custom",order="2 1"},raw)
    equal(pitches(reordered),{64,60})
    check(reordered.events[2].message_hex=="b10160" and reordered.events[5].message_hex=="813c12")
    check(reordered.events[3].message_hex=="914000" and reordered.events[4].message_hex=="913c50")
    local descending=apply("permutation",{method="Custom",order="3 2 1"},line)
    equal(pitches(apply("interpolate",{},descending)),{67,65,64,62,60})
    equal(pitches(apply("interval_compression",{},descending)),{67,65,63})
    local empty={id="empty",events={},duration=1}
    equal(apply("interval_expansion",{},empty),empty)

    -- Exercise the actual Transform menu, inspector, and graph serialization.
    local Gui=require("reaper.composition_main")
    local fake=require("reaform.tests.support.composition_ui_fake")
    local app=assert(Gui.create_app({example="graph",load=false,autosave=false}).data)
    local function frame(options)
        local api,state,draw=fake.create(options or {})
        app.api,app.ctx,app.mermaid=api,{},draw
        Gui.render_frame(app);state.assert_balanced();app.process_pending()
        return app.presenter.selected_node_id
    end
    local source=frame({click="+ Source"})
    for _,e in ipairs(line.events) do assert(app.presenter.add_note(source,e).ok) end
    for _,key in ipairs({"diatonic","fragment","displace","quantize","ornament","variation","articulation","voice_edit",
        "pitch_rotation","rhythm_rotation","permutation","interval_expansion","interval_compression",
        "modal_remap","pitch_class_substitution","interpolate"}) do
        local def=P.index[key]
        app.presenter.select_node(source)
        local id=frame({select={["##operation"]="Transform",["##technique"]=def.label},click="+ Transform"})
        frame()
        local op=app.presenter.view_model().detail.node.operation
        check(op.ruleset==key and app.presenter.audition_source(id),key.." menu")
        check(P.valid(File.decode_value(File.encode_value(op).data).data),key.." settings")
        local prefix="##graph/"..id.."/"..key.."/"
        if key=="diatonic" then
            frame({numbers={[prefix.."steps"]=2},select={[prefix.."mode"]="Natural minor"},click="Apply settings"})
            check(app.presenter.audition_source(id).events[1].pitch==63,"Scale inspector")
        elseif key=="permutation" then
            frame({select={[prefix.."method"]="Custom",[prefix.."target"]="Pitches"},
                inputs={[prefix.."order"]="2 3 1"},click="Apply settings"})
            equal(pitches(app.presenter.audition_source(id)),{64,67,60})
        elseif key=="voice_edit" then
            frame({select={[prefix.."action"]="Assign voice ID"},inputs={[prefix.."name"]="Lead"},click="Apply settings"})
            check(app.presenter.audition_source(id).events[1].voice_id=="Lead","Voice inspector")
        end
    end
    return {name="Musical transformations",count=count}
end
return {run=run}
