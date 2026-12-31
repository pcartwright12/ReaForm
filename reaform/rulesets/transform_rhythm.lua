return function(T,add)
local I,N,C=T.int,T.num,T.pick
local beat=N("beat","Beat unit",1,0.001,1024)
local function ratio(m,line,s,_,paired)
    T.warp(m,line,paired,function(t) return t*s.into/s.count end)
end
add("metric_modulation","Metric modulation",{N("count","Old pulse length in beats",1,0.001,256),N("into","New pulse length in beats",1.5,0.001,256)},
    "Rescale the material by the new pulse divided by the old pulse. Project tempo stays fixed.",ratio)
add("tuplet","Tuplet transformation",{I("count","Notes in group",3,1,64),I("into","In the time of",2,1,64)},
    "Fit each group into a new time span. For triplets use 3 in the time of 2.",function(m,line,s,remove,paired)
    ratio(m,line,s,remove,paired)
    for _,n in ipairs(line) do n.on.tuplet={count=s.count,into=s.into} end
end)
add("phase","Phase shifting",{I("cycles","Cycles",4,2,128),N("offset","Drift per cycle in beats",0.125,-256,256),I("channel","Drifting channel (0 chooses a free channel)",0,0,16)},
    "Repeat a reference against a second copy that starts progressively earlier or later.",function(m,line,s,_,paired)
    local clone=T.clone(m,"phase")
    local d=m.duration
    assert(d+s.offset>0,"Drift must leave a positive cycle length")
    local used={}
    for _,n in ipairs(line) do used[T.channel(n)+1]=true end
    local channel=s.channel
    if channel==0 then
        for ch=1,16 do if not used[ch] then channel=ch;break end end
    end
    assert(channel>0 and not used[channel],"Choose an unused channel for the drifting part")
    local aux={}
    for _,e in ipairs(m.events) do if not paired[e] and not T.terminal(e,m) then aux[#aux+1]=e end end
    for j=0,s.cycles-1 do
        for _,n in ipairs(line) do
            if j>0 then T.timing(T.copyNote(clone,n,"ref"..j),j*d+n.start,n.duration) end
            local q=T.copyNote(clone,n,"drift"..j)
            T.route(q,channel)
            T.timing(q,j*(d+s.offset)+n.start,n.duration)
        end
        if j>0 then for _,e in ipairs(aux) do clone(e,j).start=e.start+j*d end end
    end
    m.duration=d*s.cycles+math.max(0,s.offset*(s.cycles-1))
end)
for _,direction in ipairs({1,-1}) do
    local plus=direction==1
    add(plus and "add_rhythm" or "subtract_rhythm",plus and "Additive rhythm" or "Subtractive rhythm",
        {beat,I("every","Change every Nth beat unit",2,1,1024),N("amount","Amount in beats",0.25,0.0001,1024)},
        "Stretch or contract the selected pulses, moving later events with them.",function(m,line,s,_,paired)
        assert(plus or s.amount<s.beat,"Subtract less than one beat unit")
        local period=s.beat*s.every
        T.warp(m,line,paired,function(t)
            local complete=math.floor(t/period)
            local partial=math.max(0,(t%period-period+s.beat)/s.beat)
            return t+direction*s.amount*(complete+partial)
        end)
    end)
end
add("accents","Accent redistribution",{T.text("pattern","Repeating velocity percentages","120 80 100 80"),I("offset","Pattern offset",0,-100000,100000)},
    "Apply the same accent to all notes starting together.",function(_,line,s)
    local pattern=T.list(s.pattern,1,400)
    for i,g in ipairs(T.groups(line)) do
        for _,n in ipairs(g) do T.velocity(n,n.velocity*pattern[1+(i-1+s.offset)%#pattern]/100) end
    end
end)
local function points(m,mode)
    local points={0}
    local list=mode=="Attacks" and T.groups(assert(T.notes(m))) or mode=="Phrases" and m.phrases or m.anchors
    assert(list and #list>0,"Both inputs need "..mode)
    for _,e in ipairs(list) do
        local t=type(e)=="number" and e or e.start or e.beat
        assert(t and t>=0 and t<=m.duration,"Invalid alignment point")
        if t>0 and t<m.duration then points[#points+1]=t end
    end
    points[#points+1]=m.duration
    table.sort(points)
    for i=2,#points do assert(points[i]>points[i-1],"Alignment points must be distinct") end
    return points
end
add("structural_alignment","Structural alignment",{C("mode","Match",{"Attacks","Phrases","Anchors","Duration","Beats","Measures"}),
    N("unit","Beat length in quarter notes",1,0.001,64),I("meter","Beats per measure",4,1,64)},
    "Connect Guide. Map matching landmarks in order, scaling the time between them.",function(m,line,s,_,paired,inputs)
    local guide=inputs.Guide.material
    assert(m.duration>0 and guide.duration>0,"Use positive durations")
    if s.mode=="Beats" or s.mode=="Measures" then
        local first=assert(T.notes(guide))[1]
        local origin=first and first.start or 0
        local period=s.unit*(s.mode=="Measures" and s.meter or 1)
        for _,n in ipairs(line) do
            local a=math.max(0,origin+T.round((n.start-origin)/period)*period)
            T.timing(n,a,n.duration)
            m.duration=math.max(m.duration,a+n.duration)
        end
        return
    end
    if s.mode=="Duration" then return ratio(m,line,{count=m.duration,into=guide.duration},nil,paired) end
    local a,b=points(m,s.mode),points(guide,s.mode)
    assert(#a==#b,"Use the same number of interior landmarks")
    T.warp(m,line,paired,function(t)
        local lo,hi=1,#a
        while hi>lo+1 do
            local i=(lo+hi)//2
            if a[i]<=t then lo=i else hi=i end
        end
        return b[lo]+(t-a[lo])/(a[hi]-a[lo])*(b[hi]-b[lo])
    end)
end,"Guide")
end
