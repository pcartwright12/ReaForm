return function(T,add)
local I,C=T.int,T.pick
local low,high=I("low","Lowest MIDI pitch",48,0,127),I("high","Highest MIDI pitch",84,0,127)
local collection=T.text("classes","Allowed pitch classes (C = 0)","0 2 4 5 7 9 11")
local maxLeap=I("leap","Maximum leap in semitones",7,0,127)
local function allowed(s)
    local pcs={}
    for _,pc in ipairs(T.list(s.classes,0,11)) do pcs[pc]=true end
    return pcs
end
local function enforce(line,lo,hi,rule)
    for _,n in ipairs(line) do
        local v=T.nearest(n.pitch,lo,hi,function(p) return rule(n,p) end)
        assert(not n.on.locked or v==n.pitch,"A locked note violates the constraint")
        T.pitch(n,v)
    end
end
add("range_enforce","Pitch range enforcement",{low,high,C("mode","Method",{"Octaves","Clamp"})},
    "Fit pitches into a register by octaves or clamp to the nearest boundary.",function(_,line,s)
    enforce(line,s.low,s.high,function(n,p) return s.mode=="Clamp" or p%12==n.pitch%12 end)
end)
add("collection_enforce","Pitch collection enforcement",{collection},
    "Snap to the nearest permitted pitch class. Ties go downward.",function(_,line,s)
    local pcs=allowed(s)
    enforce(line,0,127,function(_,p) return pcs[p%12] end)
end)
add("harmony_enforce","Harmonic constraint enforcement",{T.chord,T.beats},
    "Move pitches to the closest tone in the active chord at each attack.",function(_,line,s)
    local at=T.progression(s)
    enforce(line,0,127,function(n,p) return at(n.start)[p%12] end)
end)
-- Minimum total semitone displacement under a melodic leap bound.
-- A sliding minimum keeps transition work linear in the MIDI range.
local function solve(part,s,pcs,at)
    local costs,parents={},{}
    local lo,hi=s.low or 0,s.high or 127
    assert(lo<=hi,"Invalid pitch range")
    for i,n in ipairs(part) do
        local row,links,queue={}, {}, {}
        local first,last,nextPitch=1,0,lo
        local chord=at and at(n.start)
        for p=lo,hi do
            while nextPitch<=math.min(hi,p+s.leap) do
                if costs[nextPitch] then
                    while last>=first and costs[queue[last]]>costs[nextPitch] do last=last-1 end
                    last=last+1
                    queue[last]=nextPitch
                end
                nextPitch=nextPitch+1
            end
            while first<=last and queue[first]<p-s.leap do first=first+1 end
            local prev=first<=last and queue[first]
            local possible=(not pcs or pcs[p%12]) and (not chord or chord[p%12])
                and (not n.on.locked or p==n.pitch) and (s.mode~="Octaves" or p%12==n.pitch%12)
            if possible and (i==1 or prev) then
                row[p]=math.abs(p-n.pitch)+(prev and costs[prev] or 0)
                links[p]=string.char(prev or 0)
            else links[p]="\0" end
        end
        assert(next(row),"No solution. Check locks, pitch limits, chords and leap size")
        parents[i]=table.concat(links,"",lo,hi)
        costs=row
    end
    local best
    for p=lo,hi do if costs[p] and (not best or costs[p]<costs[best]) then best=p end end
    for i=#part,1,-1 do
        T.pitch(part[i],best)
        best=parents[i]:byte(best-lo+1)
    end
end
add("voice_enforce","Voice-leading constraint enforcement",{maxLeap,C("mode","Pitch changes",{"Octaves","Any pitch"})},
    "Limit successive leaps per voice while minimizing total pitch changes. Separate chords into voices first.",function(_,line,s)
    for _,part in ipairs(T.lanes(line,"By voice")) do solve(part,s) end
end)
add("repair","Automatic violation repair",{low,high,collection,maxLeap,C("harmony","Chord constraint",{"Off","On"}),T.chord,T.beats},
    "Find the least pitch movement satisfying register, collection, leap, lock and optional chord constraints.",function(_,line,s)
    local pcs=allowed(s)
    local at=s.harmony=="On" and T.progression(s)
    for _,part in ipairs(T.lanes(line,"By voice")) do solve(part,s,pcs,at) end
end)
add("lock","Selective note locking and preservation",{C("action","Action",{"Lock","Unlock"}),C("by","Match",{"Note indices","Pitch","Channel","All"}),
    T.text("indices","One-based note indices","1"),I("pitch","MIDI pitch",60,0,127),I("channel","MIDI channel",1,1,16)},
    "Preserve selected notes through note edits. Unlock before removing or moving a locked phrase.",function(_,line,s)
    local indices={}
    if s.by=="Note indices" then for _,i in ipairs(T.list(s.indices,1,#line)) do indices[i]=true end end
    for i,n in ipairs(line) do
        if indices[i] or s.by=="All" or s.by=="Pitch" and n.pitch==s.pitch or s.by=="Channel" and T.channel(n)+1==s.channel then
            n.on.locked=s.action=="Lock" or nil
            if n.off then n.off.locked=n.on.locked end
        end
    end
end)
end
