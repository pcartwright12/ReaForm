local C={}
function C.extract(material)
    local pitches,starts={},{}
    for _,e in ipairs(material.events) do
        local pitch=e.kind=="note" and e.pitch
        if e.kind=="midi" and #e.message_hex>=6 and tonumber(e.message_hex:sub(1,2),16)&0xf0==0x90
            and tonumber(e.message_hex:sub(5,6),16)>0 then pitch=tonumber(e.message_hex:sub(3,4),16) end
        if pitch then
        assert(not starts[#starts] or e.start>starts[#starts],"Choose a single ordered line")
        pitches[#pitches+1]=pitch;starts[#starts+1]=e.start
    end end
    assert(#pitches>0 and #pitches<=64,"Use 1 to 64 notes")
    local spans={}
    for i,t in ipairs(starts) do spans[i]=(starts[i+1] or material.duration)-t;assert(spans[i]>0) end
    return {pitches=pitches,spans=spans}
end
function C.map(motif,pitch,mode,sign)
    local anchor=1
    for i,x in ipairs(motif.pitches) do
        local d=sign*(x-motif.pitches[anchor])
        if mode=="peak" and d>0 or mode=="trough" and d<0 or mode=="last" then anchor=i end
    end
    local length=0
    for _,span in ipairs(motif.spans) do length=length+span end
    local line={anchor=anchor,notes={}}
    local t=0
    for i,x in ipairs(motif.pitches) do
        local p=pitch+sign*(x-motif.pitches[anchor])
        assert(p>=0 and p<=127,"Motif leaves MIDI range")
        line.notes[i]={start=t/length,duration=motif.spans[i]/length,pitch=p}
        t=t+motif.spans[i]
    end
    return line
end
return C
