-- Read-only, onset-ordered projections shared by generated and imported material.
local D=require("reaform.utils.data")
local Notes=require("reaform.core.property_composition").notes
local Spec=require("reaform.rulesets.material_spec")
local V={names=Spec.names}
function V.midi(m)
    if m.midi_source then return D.copy(m.midi_source) end
    local result=require("reaform.core.midi_snapshot").render(m,960,0)
    if not result.ok then return {format="unavailable",reason=result.errors[1].message} end
    return {format="reaper",hex=result.data,ticks_per_beat=960,origin_ppq=0,length_beats=m.duration}
end
function V.read(m,report)
    local notes=assert(Notes(m),"Pair all MIDI attacks with releases first")
    local out,seen,ends={}, {},{}
    for _,name in ipairs(V.names) do out[name]={} end
    out.Material=D.copy(m)
    out.MIDI=V.midi(m)
    out.Duration=m.duration
    out.Density=m.duration>0 and #notes/m.duration or 0
    Spec.context(m,out,report)
    for _,name in ipairs({"Phrases","Sections","Anchors"}) do out[name]=D.copy(m[name:lower()] or {}) end
    local last,untilBeat=nil,0
    for i,n in ipairs(notes) do
        local p,t=n.pitch,n.start
        out.Pitch[i],out["Pitch class"][i]=p,p%12
        out.Register[i]=p//12-1
        out.Dynamics[i]=n.velocity/127
        if i>1 then out["Attack spacing"][i-1]=t-notes[i-1].start end
        out.Onsets[i],out.Durations[i],out.Velocity[i]=t,n.duration,n.velocity
        out.Channels[i]=n.on.channel or (n.off and tonumber(n.on.message_hex:sub(1,2),16)%16 or 0)
        out.Spelling[i]=n.on.spelling or ""
        out.Rhythm[i]={start=t,duration=n.duration}
        local span=(notes[i+1] and notes[i+1].start or m.duration)-t
        out.Articulation[i]=span>0 and n.duration/span or false
        if last then
            local step=p-last
            out.Intervals[i-1],out.Contour[i-1]=step,step==0 and 0 or (step>0 and 1 or -1)
        end
        if not seen[p] then seen[p]=true; table.insert(out.Collection,p) end
        if t>untilBeat then table.insert(out.Rests,{start=untilBeat,duration=t-untilBeat}) end
        untilBeat=math.max(untilBeat,t+n.duration)
        local sets=out["Vertical sets"]
        if not sets[#sets] or sets[#sets].start~=t then
            local pitches,active={},{}
            for _,x in ipairs(ends) do
                if x.start+x.duration>t then table.insert(active,x);table.insert(pitches,x.pitch) end
            end
            ends=active
            table.insert(sets,{start=t,pitches=pitches})
        end
        table.insert(ends,n)
        table.insert(sets[#sets].pitches,p)
        out.Polyphony[#sets]=#sets[#sets].pitches
        last=p
    end
    if untilBeat<m.duration then table.insert(out.Rests,{start=untilBeat,duration=m.duration-untilBeat}) end
    table.sort(out.Collection)
    if last then out.Range={out.Collection[1],out.Collection[#out.Collection]} end
    for _,event in ipairs(m.events) do
        if event.kind=="midi" and #event.message_hex>=4 then
            local h=event.message_hex
            local status=tonumber(h:sub(1,2),16)
            local k,a,b=status>>4,tonumber(h:sub(3,4),16),tonumber(h:sub(5,6),16)
            local x={start=event.start,channel=status&15}
            if k==14 and b then
                x.value=a+128*b-8192;table.insert(out["Pitch bend"],x)
            elseif k==13 or k==10 and b then
                x.pitch=k==10 and a or nil;x.value=k==10 and b or a;table.insert(out.Aftertouch,x)
            end
        end
        if event.kind=="midi" and event.message_hex:match("^[a-eA-E]") then table.insert(out.Controllers,D.copy(event)) end
    end
    Spec.layer(m,notes,out)
    return out
end
return V
