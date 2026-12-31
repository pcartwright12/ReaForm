return function(T,add)
local I,N,C=T.int,T.num,T.pick
local channel=I("channel","MIDI channel",1,1,16)
local count=I("count","Parts",2,1,16)
local function assign(n,ch,name)
    T.route(n,ch)
    n.on.voice_id=name
end
add("allocate","Automatic voice separation and allocation",{I("limit","Maximum voices",16,1,16),channel},
    "Assign each note to the closest available non-overlapping voice, opening new channels as needed.",function(_,line,s)
    local voices={}
    for _,g in ipairs(T.groups(line)) do
        table.sort(g,function(a,b) return a.pitch<b.pitch end)
        for _,n in ipairs(g) do
            local best,cost
            for i,v in ipairs(voices) do
                if v.finish<=n.start+1e-9 and v.start~=n.start then
                    local d=math.abs(n.pitch-v.pitch)
                    if not best or d<cost then best,cost=i,d end
                end
            end
            best=best or #voices+1
            assert(best<=s.limit and s.channel+best-1<=16,"Not enough free MIDI channels for the polyphony")
            voices[best]={finish=n.start+n.duration,pitch=n.pitch,start=n.start}
            assign(n,s.channel+best-1,"Voice "..best)
        end
    end
end)
add("instrument","Instrument assignment",{T.text("name","Instrument name","Piano"),channel,I("program","Program (1–128, 0 skips)",0,0,128)},
    "Label the part, route notes and optionally send a program change. Configure the instrument in REAPER.",function(m,line,s,remove)
    assert(s.name:find("%S"),"Enter an instrument name")
    m.instrument=s.name
    m.assigned=m.assigned or {}
    m.assigned.Instrument=s.name
    for _,n in ipairs(line) do T.route(n,s.channel);n.on.instrument=s.name end
    if s.program>0 then
        for _,e in ipairs(m.events) do
            if e.kind=="midi" and e.start==0 and tonumber(e.message_hex:sub(1,2),16)==191+s.channel then remove({on=e}) end
        end
        T.message(T.writer(m,"program"),0,191+s.channel,s.program-1)
        table.insert(m.events,1,table.remove(m.events))
    end
end)
local offsets={["B-flat clarinet"]=-2,["A clarinet"]=-3,["Horn in F"]=-7,["E-flat alto sax"]=-9,
    ["B-flat tenor sax"]=-14,Piccolo=12,["Double bass"]=-12,Guitar=-12}
add("instrument_transpose","Instrument-aware transposition",{C("instrument","Instrument",{"B-flat clarinet","A clarinet","Horn in F","E-flat alto sax","B-flat tenor sax","Piccolo","Double bass","Guitar","Custom"}),
    C("direction","Conversion",{"Concert to written","Written to concert"}),I("custom","Custom sounding offset (semitones)",-2,-127,127)},
    "Convert written and concert pitches using the selected transposition.",function(m,line,s)
    local delta=(offsets[s.instrument] or s.custom)*(s.direction=="Concert to written" and -1 or 1)
    for _,n in ipairs(line) do T.pitch(n,n.pitch+delta) end
    m.instrument=s.instrument
    m.assigned=m.assigned or {}
    m.assigned.Instrument=s.instrument
    m.assigned.Key,m.key_signature=nil,nil
end)
add("double","Voice doubling",{I("source","Source channel (0 for all)",0,0,16),I("target","Doubling channel",2,1,16),
    I("interval","Semitone interval",12,-127,127),I("level","Velocity (%)",80,1,300),T.text("name","Doubling instrument","Doubling part")},
    "Retain the original and add an independently routed transposition.",function(m,line,s)
    local clone=T.clone(m,"double")
    for _,n in ipairs(line) do
        if s.source==0 or T.channel(n)+1==s.source then
            local q=T.copyNote(clone,n,1)
            assign(q,s.target,s.name)
            q.on.instrument=s.name
            T.pitch(q,n.pitch+s.interval)
            T.velocity(q,n.velocity*s.level/100)
        end
    end
end)
add("divisi","Divisi",{count,channel,C("order","First part",{"Lowest","Highest"})},
    "Split simultaneous chord tones across successive section channels by pitch rank.",function(_,line,s)
    assert(s.channel+s.count-1<=16,"Choose a lower starting channel")
    for _,g in ipairs(T.groups(line)) do
        table.sort(g,function(a,b) return a.pitch<b.pitch end)
        for i,n in ipairs(g) do
            local rank=s.order=="Lowest" and i-1 or #g-i
            local part=rank%s.count
            assign(n,s.channel+part,"Divisi "..(part+1))
        end
    end
end)
add("register_opt","Register optimization",{I("low","Lowest pitch",48,0,127),I("high","Highest pitch",84,0,127),I("center","Preferred pitch",64,0,127),
    N("smooth","Motion weight",1,0,100)},
    "Balance register and melodic continuity within each voice, preserving pitch classes.",function(_,line,s)
    for _,part in ipairs(T.lanes(line,"By voice")) do
        local prev
        for _,n in ipairs(part) do
            local best,cost
            for p=s.low,s.high do
                if p%12==n.pitch%12 then
                    local d=math.abs(p-s.center)+s.smooth*math.abs(p-(prev or p))
                    if not cost or d<cost then best,cost=p,d end
                end
            end
            prev=assert(best,"Register has no matching octave")
            T.pitch(n,best)
        end
    end
end)
add("redistribute","Instrument redistribution",{T.text("parts","Instrument names separated by commas","Flute, Clarinet"),channel,
    C("mode","Distribute by",{"Attack","Pitch band","Phrase"}),I("split","Lowest band boundary",60,0,127),N("beats","Fallback phrase beats",4,0.001,1024)},
    "Route material across a named bank of channels. Additional pitch bands span octaves.",function(m,line,s)
    local names={}
    for name in s.parts:gmatch("[^,]+") do
        local clean=name:match("^%s*(.-)%s*$")
        if clean~="" then names[#names+1]=clean end
    end
    assert(#names>0 and #names+s.channel-1<=16,"Choose names that fit the available channels")
    local spans=s.mode=="Phrase" and T.spans(m,s.beats)
    local index=1
    for i,g in ipairs(T.groups(line)) do
        if spans then while spans[index+1] and spans[index+1].start<=g.start do index=index+1 end end
        for _,n in ipairs(g) do
            local part=1+((spans and index or i)-1)%#names
            if s.mode=="Pitch band" then part=math.max(1,math.min(#names,2+math.floor((n.pitch-s.split)/12))) end
            assign(n,s.channel+part-1,names[part])
            n.on.instrument=names[part]
        end
    end
    m.assigned=m.assigned or {}
    m.assigned.Instrument=names
end)
add("distribute_motif","Motif distribution across structural anchors",{C("mode","Placement",{"Guide attacks","Phrase starts","Anchors"}),
    C("fit","Timing",{"Fit to next point","Original length"}),C("pitch","Pitch",{"Follow guide","Original pitch"})},
    "Place Material at guide landmarks. Pitched landmarks can set the motif's first pitch.",function(m,line,s,remove,paired,inputs)
    local guide=inputs.Guide.material
    local points=s.mode=="Guide attacks" and T.groups(assert(T.notes(guide))) or s.mode=="Phrase starts" and guide.phrases or guide.anchors
    assert(points and #points>0 and #line>0 and m.duration>0,"Choose a sounding motif and guide with landmarks")
    local clone=T.clone(m,"motif")
    local other={}
    for _,e in ipairs(m.events) do
        if not paired[e] and not T.terminal(e,m) then other[#other+1]=e end
        remove({on=e})
    end
    local function at(p) return type(p)=="number" and p or p.start or p.beat end
    local length=guide.duration
    for i,p in ipairs(points) do
        local a,b=at(p),points[i+1] and at(points[i+1]) or guide.duration
        assert(a>=0 and b>a,"Choose increasing landmarks inside the guide")
        local ratio=s.fit=="Fit to next point" and (b-a)/m.duration or 1
        local target=type(p)=="table" and (p.pitch or p[1] and p[1].pitch)
        local delta=s.pitch=="Follow guide" and target and target-line[1].pitch or 0
        for _,n in ipairs(line) do
            local q=T.copyNote(clone,n,i)
            T.pitch(q,n.pitch+delta)
            T.timing(q,a+n.start*ratio,n.duration*ratio)
        end
        for _,e in ipairs(other) do clone(e,i).start=a+e.start*ratio end
        length=math.max(length,a+m.duration*ratio)
    end
    m.duration=length
end,"Guide")
end
