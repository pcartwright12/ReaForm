local function progression(T,s)
    local chords={}
    local qualities={[""]={0,4,7},maj={0,4,7},m={0,3,7},dim={0,3,6},aug={0,4,8},
        ["7"]={0,4,7,10},maj7={0,4,7,11},m7={0,3,7,10},sus4={0,5,7}}
    for name in s.chords:gmatch("[^,%s]+") do
        local letter,accidental,quality=name:match("^([A-G])([#b]?)(.*)$")
        assert(letter and qualities[quality],"Use chord symbols such as C Am F G7")
        local root=(T.classes[letter]+(accidental=="#" and 1 or accidental=="b" and -1 or 0))%12
        local chord={root=root,tones=qualities[quality],name=name}
        for _,v in ipairs(chord.tones) do chord[(root+v)%12]=true end
        chords[#chords+1]=chord
    end
    assert(#chords>0,"Enter a chord progression")
    return function(t) return chords[1+math.floor(t/s.beats)%#chords] end
end
local function sorted(g)
    table.sort(g,function(a,b) return a.pitch<b.pitch end)
    return g
end
-- Minimize total movement to the previous ordered voicing, keeping the
-- pitch class of each chord member and prohibiting voice crossings.
local function voiceLead(T,line,s)
    local previous={}
    for _,g in ipairs(T.groups(line)) do
        sorted(g)
        local rows={}
        for i,n in ipairs(g) do
            local row={}
            local target=previous[i] or n.pitch
            for p=s.low,s.high do
                if p%12==n.pitch%12 and (not n.on.locked or n.pitch==p) then
                    local cost=math.abs(target-p)
                    if i==1 then row[p]={cost=cost}
                    else
                        for q=s.low,p-1 do
                            local prior=rows[i-1][q]
                            if prior and (not row[p] or prior.cost+cost<row[p].cost) then
                                row[p]={cost=prior.cost+cost,prev=q}
                            end
                        end
                    end
                end
            end
            rows[i]=row
        end
        local best
        for p=s.low,s.high do
            local v=rows[#g][p]
            if v and (not best or v.cost<rows[#g][best].cost) then best=p end
        end
        assert(best,"No ordered voicing fits the range")
        previous={}
        for i=#g,1,-1 do
            T.pitch(g[i],best)
            previous[i]=best
            best=rows[i][best].prev
        end
    end
end
return function(T,add)
local I,N,C=T.int,T.num,T.pick
local chord=T.text("chords","Chord symbols","C Am F G7")
local beats=N("beats","Beats per chord",2,0.001,100000)
local channel=I("channel","Added MIDI channel",2,1,16)
T.chord,T.beats,T.progression=chord,beats,function(s) return progression(T,s) end
add("reharmonize","Reharmonization",{chord,beats,I("bass","Lowest root pitch",36,0,96),channel,I("velocity","Chord velocity",60,1,127)},
    "Add a repeating progression under the source. Supports major, m, dim, aug, sus4, 7, maj7 and m7.",function(m,_,s)
    local at=progression(T,s)
    local write=T.writer(m,"harmony")
    local harmony={}
    for i=0,math.ceil(m.duration/s.beats-1e-10)-1 do
        local t=i*s.beats
        local c=at(t)
        local root=s.bass+(c.root-s.bass)%12
        local length=math.min(s.beats,m.duration-t)
        for _,v in ipairs(c.tones) do T.emit(write,t,length,root+v,s.velocity,s.channel) end
        harmony[#harmony+1]={start=t,duration=length,chord=c.name}
    end
    m.assigned=m.assigned or {}
    m.assigned.Harmony=harmony
end)
add("chord_substitution","Chord substitution",{T.text("source","Replace chord","C"),T.text("replacement","New chord","Am")},
    "Replace simultaneous notes matching the full source chord in any inversion.",function(m,line,s,remove)
    local function parse(name)
        assert(not name:find("[,%s]"),"Enter a single chord")
        return progression(T,{chords=name,beats=1})(0)
    end
    local from,to=parse(s.source),parse(s.replacement)
    local clone=T.clone(m,"chord")
    for i,g in ipairs(T.groups(line)) do
        local seen,match={},true
        for _,n in ipairs(g) do
            seen[n.pitch%12]=true
            if not from[n.pitch%12] then match=false end
        end
        for _,v in ipairs(from.tones) do if not seen[(from.root+v)%12] then match=false end end
        if match then
            sorted(g)
            local root=g[1].pitch+(to.root-g[1].pitch+6)%12-6
            for j=#g+1,#to.tones do g[j]=T.copyNote(clone,g[1],i.."/"..j) end
            for j,n in ipairs(g) do
                if j>#to.tones then remove(n) else T.pitch(n,root+to.tones[j]) end
            end
            m.harmony=nil
            if m.assigned then m.assigned.Harmony=nil end
        end
    end
end)
add("voice_lead","Voice-leading optimization",{I("low","Lowest MIDI pitch",36,0,127),I("high","Highest MIDI pitch",96,0,127)},
    "Choose octave placements that minimize motion from the preceding chord without crossing.",function(_,line,s)
    voiceLead(T,line,s)
end)
add("resolve","Dissonance resolution",{chord,beats,N("fraction","Resolution starts at (%)",50,1,99),C("direction","Resolve",{"Nearest","Down","Up"})},
    "Split non-chord notes and resolve the second part into the current chord.",function(m,line,s)
    local at=progression(T,s)
    local clone=T.clone(m,"resolve")
    for _,n in ipairs(line) do
        local c=at(n.start)
        if not c[n.pitch%12] and not n.on.locked and n.duration>0 then
            local v=T.nearest(n.pitch,0,127,function(p)
                return c[p%12] and (s.direction=="Nearest" or s.direction=="Up" and p>n.pitch or s.direction=="Down" and p<n.pitch)
            end)
            local q=T.copyNote(clone,n,1)
            local d=n.duration*s.fraction/100
            T.pitch(q,v)
            T.timing(n,n.start,d)
            T.timing(q,n.start+d,n.duration-d)
        end
    end
end)
add("imitate","Imitation",{N("delay","Entry delay in beats",2,0,10000),I("interval","Semitone interval",7,-127,127),
    N("scale","Answer duration multiplier",1,0.01,32),channel,C("shape","Answer",{"Direct","Inverted","Retrograde"})},
    "Layer a delayed answer against the source motif.",function(m,line,s)
    local length=m.duration
    local clone=T.clone(m,"answer")
    for _,n in ipairs(line) do
        local q=T.copyNote(clone,n,1)
        local p=s.shape=="Inverted" and 2*line[1].pitch-n.pitch or n.pitch
        local t=s.shape=="Retrograde" and length-n.start-n.duration or n.start
        T.pitch(q,p+s.interval)
        T.timing(q,s.delay+t*s.scale,n.duration*s.scale)
        T.route(q,s.channel)
        q.on.voice_id="Answer"
    end
    m.duration=math.max(length,s.delay+length*s.scale)
end)
add("elaborate","Melodic elaboration",{T.scale[1],T.scale[2],N("minimum","Minimum duration in beats",1,0,1024),I("steps","Neighbor distance in degrees",1,1,7)},
    "Decorate structural notes with a scale neighbor leading toward the next pitch and a return.",function(m,line,s)
    local clone=T.clone(m,"elaborate")
    for _,part in ipairs(T.lanes(line,"By voice")) do
        for i,n in ipairs(part) do
            if n.duration>=s.minimum and n.duration>0 and not n.on.locked then
                local dir=part[i+1] and part[i+1].pitch<n.pitch and -1 or 1
                local q,r=T.copyNote(clone,n,1),T.copyNote(clone,n,2)
                local d=n.duration/4
                T.timing(n,n.start,2*d)
                T.timing(q,n.start+2*d,d)
                T.timing(r,n.start+3*d,d)
                T.pitch(q,T.degree(n.pitch,dir*s.steps,s))
            end
        end
    end
end)
add("harmonic_reduction","Harmonic reduction",{beats,I("bass","Lowest root pitch",36,0,96),channel,C("texture","Output",{"Triads","Roots"})},
    "Fit a major or minor triad per window using sounding durations. Replace notes with the reduction.",function(m,line,s,remove)
    local scores={}
    local windows=math.ceil(m.duration/s.beats)
    assert(windows<=100000,"Choose longer harmonic windows")
    for _,n in ipairs(line) do
        remove(n)
        local a,b=n.start,n.start+n.duration
        local pc=n.pitch%12
        for k=math.max(0,math.floor(a/s.beats)),math.min(windows,math.ceil(b/s.beats))-1 do
            local v=scores[k] or {}
            scores[k]=v
            v[pc]=(v[pc] or 0)+math.min(b,(k+1)*s.beats)-math.max(a,k*s.beats)
        end
    end
    local write=T.writer(m,"reduction")
    local harmony={}
    for k=0,windows-1 do
        local v=scores[k]
        if v then
            local best,root,third=-1
            for r=0,11 do
                for t=4,3,-1 do
                    local score=(v[r] or 0)*1.1+(v[(r+t)%12] or 0)+(v[(r+7)%12] or 0)
                    if score>best then best,root,third=score,r,t end
                end
            end
            local p=s.bass+(root-s.bass)%12
            local t=k*s.beats
            local d=math.min(s.beats,m.duration-t)
            for _,offset in ipairs(s.texture=="Triads" and {0,third,7} or {0}) do
                T.emit(write,t,d,p+offset,75,s.channel)
            end
            harmony[#harmony+1]={start=t,duration=d,root=root,quality=third==3 and "minor" or "major"}
        end
    end
    m.assigned=m.assigned or {}
    m.assigned.Harmony=harmony
end)
end
