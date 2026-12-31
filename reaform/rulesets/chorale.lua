local Line=require("reaform.rulesets.line")
local Voices=require("reaform.rulesets.voices")
local ranges={{40,60},{48,67},{55,74},{60,81}}
local rules=Voices.rules()
local function add(...) rules[#rules+1]=Line.rule(...) end
add("satb.range","Keep voices in SATB ranges",function(s,q,i)
    for v,p in ipairs(q[i]) do if p<ranges[v][1] or p>ranges[v][2] then return false end end
    return true
end)
add("satb.spacing","At most an octave between adjacent upper voices",function(s,q,i)
    local a=q[i]
    return a[4]-a[3]<=12 and a[3]-a[2]<=12 and a[2]-a[1]<=19
end)
add("satb.triad","Complete the specified root-position triad",function(s,q,i)
    local chord=s.chords[i]
    local present={}
    for _,p in ipairs(q[i]) do
        if not chord[p%12] then return false end
        present[p%12]=true
    end
    for pc in pairs(chord) do if not present[pc] then return false end end
    return q[i][1]%12==s.roots[i]
end)
add("satb.leading","Do not double the leading tone",function(s,q,i)
    local count=0
    for _,p in ipairs(q[i]) do if (p-s.tonic)%12==11 then count=count+1 end end
    return count<=1
end)
add("satb.resolve","Resolve the dominant leading tone up into the tonic",function(s,q,i)
    if i==1 or s.degrees[i-1]~=5 or s.degrees[i]~=1 then return true end
    for v,p in ipairs(q[i-1]) do
        if (p-s.tonic)%12==11 and q[i][v]~=p+1 then return false end
    end
    return true
end)
add("satb.leaps","Avoid upper leaps over a fifth and bass leaps over an octave",function(s,q,i)
    if i==1 then return true end
    for v,p in ipairs(q[i]) do if math.abs(p-q[i-1][v])>(v==1 and 12 or 7) then return false end end
    return true
end)
add("satb.double","Prefer doubling the root",function(s,q,i)
    for v=2,4 do if q[i][v]%12==s.roots[i] then return true end end
    return false
end,"preference",0.7)
local function prepare(c)
    local degrees=c.degrees or {1,4,5,1}
    assert(#degrees>=1 and #degrees<=32,"Expected 1–32 chords")
    local s=Line.state(c,#degrees,c.beat or 1)
    s.voices,s.duration,s.chords,s.roots,s.degrees=4,s.beat*s.n,{},{},degrees
    local scale={}
    for pc=0,11 do if s.scale[pc] then scale[#scale+1]=(s.tonic+pc)%12 end end
    for i,d in ipairs(degrees) do
        assert(scale[d],"Use scale degrees 1–7")
        s.grid[i].lengths={s.beat,s.beat,s.beat,s.beat}
        s.roots[i]=scale[d]
        s.chords[i]={[scale[d]]=true,[scale[(d+1)%7+1]]=true,[scale[(d+3)%7+1]]=true}
    end
    return s
end
local function domain(s,q,i)
    local choices={}
    local function append(v,partial)
        if v==5 then choices[#choices+1]={table.unpack(partial)}; return end
        for p=ranges[v][1],ranges[v][2] do
            if (v==1 and p%12==s.roots[i] or v>1 and s.chords[i][p%12] and p>partial[v-1]) then
                partial[v]=p
                append(v+1,partial)
            end
        end
    end
    append(1,{})
    return choices
end
return require("reaform.rulesets.compile").compile({shape="voices",
    id="chorale.satb",name="SATB chorale",domain_name="chorale",path="reaform.rulesets.chorale",
    rules=rules,prepare=prepare,domain=domain,read=Voices.read,render=Voices.render,
    prefix_key=function(s,q,i) return i.."/"..table.concat(q[i-1] or {},",") end
})
