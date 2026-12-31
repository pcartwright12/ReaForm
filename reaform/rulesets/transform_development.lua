local D=require("reaform.utils.data")
return function(T,add)
local I,N,C=T.int,T.num,T.pick
local copies=I("copies","Total statements",3,2,128)
local semis=I("step","Semitones per statement",2,-127,127)
local function repeatLine(m,line,s,remove,paired,mode)
    local groups=T.groups(line)
    assert(#groups>0,"Connect a sounding motif")
    local clone=T.clone(m,mode)
    local write=T.writer(m,mode)
    local other={}
    for _,e in ipairs(m.events) do
        if not paired[e] and not T.terminal(e,m) then other[#other+1]=e end
    end
    local length=m.duration
    for j=1,s.copies-1 do
        local start=m.duration
        local first,last=1,#groups
        if mode=="extension" then first=math.max(1,#groups-s.tail+1) end
        if mode=="liquidation" then
            last=math.max(1,#groups-j*s.drop)
            if s.keep=="End" then first,last=#groups-last+1,#groups end
        end
        local a=first==1 and 0 or groups[first].start
        local b=groups[last+1] and groups[last+1].start or length
        local ratio=mode=="progressive" and 1+(s.ratio-1)*j/(s.copies-1) or 1
        assert(b>a,"Choose a motif with positive duration")
        local delta=mode=="progressive" and T.round(s.final*j/(s.copies-1)) or (s.step or 0)*j
        for k=first,last do
            for _,n in ipairs(groups[k]) do
                local q=T.copyNote(clone,n,j)
                T.timing(q,start+(n.start-a)*ratio,math.min(b-n.start,n.duration)*ratio)
                T.pitch(q,n.pitch+delta)
                if mode=="progressive" then T.velocity(q,n.velocity*(1+(s.level/100-1)*j/(s.copies-1))) end
            end
        end
        for _,e in ipairs(other) do
            if e.start>=a and e.start<b then
                local c=write(D.copy(e))
                c.start=start+(e.start-a)*ratio
            end
        end
        m.duration=start+(b-a)*ratio
    end
end
for _,spec in ipairs({
    {"extension","Extension",{copies,I("tail","Final attacks to develop",2,1,100000),semis},"Continue the motif by repeating and transposing its ending."},
    {"sequential","Sequential development",{copies,semis},"Restate the whole motif at successive transpositions."},
    {"liquidation","Liquidation",{copies,I("drop","Attacks removed per repeat",1,1,100000),C("keep","Retain",{"Beginning","End"})},"Reduce the motif to a single attack over successive statements."},
    {"progressive","Progressive transformation",{copies,I("final","Final transposition",5,-127,127),N("ratio","Final time multiplier",0.5,0.01,16),N("level","Final velocity (%)",70,1,400)},"Interpolate pitch offset, time scale and dynamics across repeats."}
}) do
    add(spec[1],spec[2],spec[3],spec[4],function(m,line,s,remove,paired)
        repeatLine(m,line,s,remove,paired,spec[1])
    end)
end
add("reduction","Melodic reduction",{N("beat","Structural beat spacing",2,0.001,1024),N("min","Keep notes at least this long",2,0,1024)},
    "Keep endpoints, long notes and attacks on the structural grid in each voice.",function(_,line,s,remove)
    for _,part in ipairs(T.lanes(line,"By voice")) do
        for i=2,#part-1 do
            local n=part[i]
            if math.abs(n.start/s.beat-T.round(n.start/s.beat))>1e-7 and n.duration<s.min then remove(n) end
        end
    end
end)
add("selective_pitch","Selective pitch substitution",{I("from","Exact MIDI pitch",64,0,127),I("to","Replacement pitch",65,0,127),I("occurrence","Occurrence (0 for all)",0,0,100000)},
    "Replace just one register or a specific occurrence within it.",function(_,line,s)
    local count=0
    for _,n in ipairs(line) do
        if n.pitch==s.from then
            count=count+1
            if s.occurrence==0 or s.occurrence==count then T.pitch(n,s.to) end
        end
    end
end)
add("diatonic_interpolation","Diatonic interpolation",{T.scale[1],T.scale[2],I("count","Maximum passing notes",3,1,74)},
    "Fill leaps with scale tones in each voice. Assign simultaneous notes to separate voices.",function(m,line,s)
    local clone=T.clone(m,"passing")
    for _,part in ipairs(T.lanes(line,"By voice")) do
        for i=1,#part-1 do
            local n,b=part[i],part[i+1]
            assert(b.start>n.start,"Separate simultaneous notes into voices first")
            local dir=b.pitch>n.pitch and 1 or -1
            local pitches={}
            for p=n.pitch+dir,b.pitch-dir,dir do
                local _,alter=T.locate(p,T.classes[s.tonic],T.modes[s.mode])
                if alter==0 then pitches[#pitches+1]=p end
            end
            local count=math.min(s.count,#pitches)
            local span=math.min(n.duration,b.start-n.start)
            if count>0 and span>0 then
                local d=span/(count+1)
                for j=1,count do
                    local q=T.copyNote(clone,n,j)
                    T.pitch(q,pitches[T.round(j*(#pitches+1)/(count+1))])
                    T.timing(q,n.start+j*d,d)
                end
                T.timing(n,n.start,d)
            end
        end
    end
end)
-- Index once per input. Reordered phrases use binary searches into the timeline.
local function timeline(m)
    local paired={}
    local entries=assert(T.notes(m),"Pair all MIDI notes")
    for _,n in ipairs(entries) do
        paired[n.on]=true
        if n.off then paired[n.off]=true end
    end
    for i,e in ipairs(m.events) do
        if not paired[e] and not T.terminal(e,m) then entries[#entries+1]={start=e.start,event=e} end
    end
    for i,entry in ipairs(entries) do entry.order=i end
    table.sort(entries,function(a,b)
        if a.start==b.start then return a.order<b.order end
        return a.start<b.start
    end)
    return entries
end
local function segment(entries,start,stop,at,write,clip)
    local lo,hi=1,#entries+1
    while lo<hi do
        local mid=(lo+hi)//2
        if entries[mid].start<start then lo=mid+1 else hi=mid end
    end
    for i=lo,#entries do
        local n=entries[i]
        if n.start>=stop then break end
        if n.event then
            write(D.copy(n.event)).start=at+n.start-start
        else
            local q={on=write(D.copy(n.on)),off=n.off and write(D.copy(n.off))}
            T.timing(q,at+n.start-start,clip and math.min(n.duration,stop-n.start) or n.duration)
        end
    end
end
local function boundary(line,at)
    local group={}
    for _,n in ipairs(line) do
        if n.start==at then group[#group+1]=n end
    end
    table.sort(group,function(a,b) return a.pitch<b.pitch end)
    return group
end
local function setPitch(n,p)
    assert(n.pitch==p or not n.on.locked,"Unlock the affected note before changing its pitch")
    T.pitch(n,p)
end
local function matchJoin(a,b,mode)
    local left,right=boundary(a,a[#a].start),boundary(b,b[1].start)
    assert(#left==#right,"The joining attacks need the same number of notes")
    local shift=right[1].pitch-left[1].pitch
    for i,n in ipairs(left) do
        local target=right[i]
        if mode=="Preserve A" then setPitch(target,n.pitch)
        elseif mode=="Preserve B" then setPitch(n,target.pitch)
        elseif mode=="Require match" then
            assert(n.pitch==target.pitch,("Joining pitches differ (A %d, B %d)"):format(n.pitch,target.pitch))
        else
            assert(target.pitch-n.pitch==shift,"The joining chords cannot match with a single transposition")
        end
    end
    if mode=="Transpose A" or mode=="Transpose B" then
        local moveA=mode=="Transpose A"
        local delta=moveA and shift or -shift
        for _,n in ipairs(moveA and a or b) do setPitch(n,n.pitch+delta) end
    end
end
local joins={"Shared attack","Preserve A","Preserve B","Transpose A","Transpose B","Require match","Timed overlap"}
add("elision","Elision",{C("mode","Join",joins),N("overlap","Timed overlap (beats)",1,0,10000)},
    "A is Material. B is Second.",function(m,line,s,remove,_,inputs)
    local other=D.copy(inputs.Second.material)
    local second=assert(T.notes(other),"Pair the MIDI notes in Second before joining")
    local at=m.duration
    if s.mode=="Timed overlap" then
        at=at-s.overlap
    elseif #line==0 or #second==0 then
        error("Both phrases need notes")
    elseif s.mode=="Shared attack" then
        local last=line[#line].start
        at=last-second[1].start
        for _,n in ipairs(line) do if n.start==last then remove(n) end end
    else
        matchJoin(line,second,s.mode)
    end
    assert(at>=0,"Overlap exceeds the first phrase")
    local write=T.writer(m,"elision")
    if s.mode=="Shared attack" or s.mode=="Timed overlap" then
        segment(timeline(other),0,other.duration,at,write)
    else
        -- A's terminal messages follow the combined clip. Keep B's other
        -- messages, including controllers at its end, in their original order.
        for _,e in ipairs(other.events) do
            if not T.terminal(e,other) then write(e).start=at+e.start end
        end
    end
    m.duration=math.max(m.duration,at+other.duration)
end,"Second")
local width=N("beats","Fallback phrase length in beats",2,0.001,10000)
local function arrange(m,blocks)
    local out={events={}}
    local write=T.writer(out,"phrase")
    local t,spans,index=0,{},{}
    for _,block in ipairs(blocks) do
        local span=block.span
        assert(span.start>=0 and span.duration>0,"Invalid phrase span")
        index[block.source]=index[block.source] or timeline(block.source)
        segment(index[block.source],span.start,span.start+span.duration,t,write,true)
        spans[#spans+1]={id="phrase"..#spans,start=t,duration=span.duration}
        t=t+span.duration
    end
    m.events,m.duration,m.phrases=out.events,t,spans
    m.sections,m.anchors,m.boundaries,m.groups=nil,nil,nil,nil
end
add("interleave","Interleaving",{width},"Alternate phrases from Material and Second, keeping any remaining phrases.",function(m,_,s,_,_,inputs)
    local b=inputs.Second.material
    local left,right=T.spans(m,s.beats),T.spans(b,s.beats)
    local blocks={}
    for i=1,math.max(#left,#right) do
        if left[i] then blocks[#blocks+1]={source=m,span=left[i]} end
        if right[i] then blocks[#blocks+1]={source=b,span=right[i]} end
    end
    arrange(m,blocks)
end,"Second")
add("phrase_reorder","Phrase reordering",{width,C("method","Order",{"Reverse","Shuffle","Custom"}),I("seed","Shuffle seed",1,0,2147483647),T.text("order","Custom phrase indices","2 1")},
    "Reorder authored phrases or equal beat windows. Clip notes at phrase ends.",function(m,_,s)
    local spans=T.spans(m,s.beats)
    local blocks={}
    if s.method=="Reverse" then
        for i=#spans,1,-1 do blocks[#blocks+1]={source=m,span=spans[i]} end
    else
        for _,i in ipairs(T.ordering(#spans,s)) do blocks[#blocks+1]={source=m,span=spans[i]} end
    end
    arrange(m,blocks)
end)
end
