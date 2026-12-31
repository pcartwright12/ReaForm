local function run()
local S=require("reaform.rulesets.material_spec")
local D=require("reaform.utils.data")
local F=require("reaper.card_midi")
local Midi=require("reaform.core.midi_snapshot")
local M=require("reaform.core.material")
local P=require("reaform.core.persistence")
local function replay(v) return assert(P.decode_value(P.encode_value(v).data).data) end
local line=M.demo()
local model=S.material(line)
model.events[1].pitch=12
assert(line.events[1].pitch==60 and model.beats==4)
local function track(msg) return string.pack(">c4I4","MTrk",#msg)..msg end
local smf=string.pack(">c4I4I2I2I2","MThd",6,1,2,480)..track(string.char(0,255,81,3,7,161,32,0,255,47,0))
    ..track(string.char(0,255,3,3).."ABC"..string.char(0,240,3,1,2,247,0,144,65,98,127,128,65,41,0,255,47,0))
local imported=replay(F.decode(smf))
assert(F.encode(imported)==smf)
local changed=D.copy(imported)
changed.events[1].pitch=66
assert(F.encode(changed)~=smf)
local hex=assert(Midi.encode({{ppq=12,flags=3,message_hex="903c64"},{ppq=5,flags=82,message_hex="b00101"},
    {ppq=80,flags=0,message_hex="803c25"},{ppq=80,flags=0,message_hex=""}}).data)
local captured=assert(Midi.material({midi_hex=hex,ticks_per_beat=960,length_beats=1},"raw").data)
assert(Midi.render(replay(captured),960).data==hex)
local n=4
local categories={}
for _,name in ipairs(S.names) do
    local d=S.by_name[name]
    assert(d.name==name and not categories[name])
    categories[name]=d.family
end
assert(categories.MIDI=="Streams" and categories.Contour=="Pitch" and #S.names==48)
n=n+2
for _,d in pairs(S.by_name) do assert(#d.definition>12) end
assert(S.by_name.Contour.definition:find("Sign"))
n=n+2
for _,d in pairs(S.by_name) do assert(d.kind and d.axis and d.unit) end
assert(S.accepts("Pitch",127) and not S.accepts("Pitch",128) and not S.accepts("Channels",2.5))
assert(S.accepts("Onsets",-1) and not S.accepts("Duration",-1))
assert(not S.accepts("Density",math.huge))
n=n+4
local V=require("reaform.rulesets.material_views")
local dirty=S.affected("Pitch")
assert(dirty.Contour and dirty["Vertical intervals"] and not dirty.Density)
local a=V.read(line)
local modified=D.copy(line)
modified.events[2].pitch=56
local b=V.read(modified)
assert(b.Contour[1]==-1 and a.Contour[1]==1 and D.equal(a.Rhythm,b.Rhythm))
assert(a.Register[1]==4 and a.Dynamics[1]==90/127)
assert(V.midi(captured).hex==hex)
local cc=D.copy(captured)
table.insert(cc.events,{kind="midi",id="bend",message_hex="e30040",start=.2})
table.insert(cc.events,{kind="midi",id="pressure",message_hex="a34130",start=.3})
assert(V.read(cc)["Pitch bend"][1].value==0 and V.read(cc).Aftertouch[1].value==48)
n=n+5
local poly=D.copy(line)
poly.events[1].voice_id="upper"
poly.events[2].voice_id="upper"
poly.events[3].voice_id="bass"
poly.events[3].start=0
poly.meter="3/4"
poly.sections={{id="A",start=0,duration=4}}
poly.phrases={{id="a",parent="A",start=0,duration=2}}
assert(S.hierarchy(poly)[1].children[1].id=="a")
local q=V.read(poly)
assert(q["Voice count"]==2 and q["Voice motion"][1].intervals[1]==4)
assert(q.Polyphony[2]==2 and q["Voice spacing"][2][1]==3 and q["Vertical intervals"][1][1]==7)
assert(q["Metric position"][3].beat==2)
poly.phrases[1].parent="a"
assert(not pcall(S.hierarchy,poly))
n=n+5
local L=require("reaform.rulesets.library")
local destination=L.processes.index.destination.create()
local function direct(m)
    local i={port="Material",output="MIDI",material=m}
    assert(L.ports.valid({},destination,i))
    return assert(L.processes.execute(destination,{i}).data)
end
assert(F.encode(direct(changed))==smf)
local native=direct(captured)
assert(Midi.render(native,960).data==hex)
local B=require("reaform.core.midi_binding")
local binding={writable=true,role="output",ownership={contents=true}}
local desired=assert(B.desired(binding,{ticks_per_beat=960},native).data)
assert(desired.midi_hex==hex)
assert(not B.desired(binding,{ticks_per_beat=480},native).ok)
local altered=D.copy(desired)
altered.midi_hex=hex:sub(1,8).."02"..hex:sub(11)
assert(not B.owned_equal(binding,altered,desired))
assert(not L.ports.valid({},destination,{port="Material",output="Pitch"}))
n=n+6
local function align(mode,i,count,t) return S.align(mode,i,count,3,t,line,line,a.Onsets) end
assert(align("Cycle",4,7,1)==1 and align("Stretch",4,7,1)==2)
assert(align("Beat",1,2,2)==3 and align("Time",2,2,1)==2)
assert(not pcall(align,"Exact",1,2,0) and align("Exact",2,3,0)==2)
local subject={phrases={{start=1,duration=6}}}
local guide={phrases={{start=0,duration=3}}}
assert(S.align("Phrase",1,1,3,5,subject,guide,{0,1,2})==3)
assert(not pcall(align,"Phrase",1,1,0))
n=n+5
local tagged=D.copy(imported)
tagged.assigned={Key="D minor",Meter="3/8"}
tagged.interpretations={tonality={key="F major",confidence=.6}}
local projection=V.read(tagged,{passed=true})
assert(projection.Key=="D minor" and projection.Interpretations.tonality.key=="F major")
assert(projection.Interpretations.current.passed and not tagged.interpretations.current)
projection.Interpretations.tonality.key="C"
assert(tagged.interpretations.tonality.key=="F major" and F.encode(tagged)==smf)
assert(#S.catalog()==48 and projection.Meter=="3/8")
for _,descriptor in ipairs(S.catalog()) do assert(projection[descriptor.name]~=nil,descriptor.name) end
local graph={nodes={{id="s",phase="materials",label="Input",operation={kind="source"}},
    {id="analysis",phase="development",label="Inspect",operation=L.processes.index.pitch_stats.create()},
    {id="out",phase="development",label="Destination",operation=destination}},
    edges={{id="one",from="s",to="analysis",mode="auto",port="Material"},
           {id="two",from="analysis",to="out",mode="auto",port="Material",output="MIDI"}}}
local function route(m)
    local state={graph=graph,sources={s=m},outputs={},generated={},statuses={},provenance={},manual={}}
    local evaluated=require("reaform.engine.relational_engine").evaluate(replay(state),{"s"},{generators=L})
    assert(evaluated.ok,evaluated.errors[1] and evaluated.errors[1].message)
    return replay(evaluated.data.state.outputs.out)
end
assert(F.encode(route(imported))==smf)
assert(Midi.render(route(captured),960).data==hex)
n=n+7
return {name="Musical material specification",count=n}
end
return {run=run}
