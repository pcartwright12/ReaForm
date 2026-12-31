-- Melody-led, phrase-aware SATB. The earlier chord-list generator is separate.
local Plan=require("reaform.rulesets.counterpoint.chorale_plan")
local Study=require("reaform.rulesets.counterpoint.study")
local Line=require("reaform.rulesets.line")
local Voices=require("reaform.rulesets.voices")
local V=require("reaform.rulesets.counterpoint.voice")
local Spelling=require("reaform.rulesets.spelling")
local rules=Voices.rules()
for _,rule in ipairs(rules) do
    if rule.id=="pitch.spelling" then
        local original=rule.test
        rule.test=function(s,q,i)
            if not s.regions then return original(s,q,i) end
            if s.misspelled[i] then return false end
            if i==1 then return true end
            for v=1,4 do
                local _,quality=Spelling.interval(Spelling.name(s.regions[i-1].key,q[i-1][v]),
                    Spelling.name(s.regions[i].key,q[i][v]))
                if quality=="augmented" or quality=="diminished" then return false end
            end
            return true
        end
    end
end
local function add(...) rules[#rules+1]=Line.rule(...) end
local function interval(a,b) return math.abs(a-b)%12 end
local function allowed(a)
    for v=1,3 do
        if a[v]>=a[v+1] or a[v+1]-a[v]>(v==1 and 19 or 12) then return false end
    end
    return true
end
local function same(a,b)
    for v=1,4 do if a[v]~=b[v] then return false end end
    return true
end
local function transition(s,a,b,i)
    local h,k=Plan.get(s,i-1,a),Plan.get(s,i,b)
    if not h or not k then return false end
    if s.sustain[i] and (h.root~=k.root or h.third~=k.third or h.fifth~=k.fifth or h.seventh~=k.seventh) then return false end
    for v=1,4 do
        local d=b[v]-a[v]
        if math.abs(d)>(v==1 and 12 or 7) then return false end
        if h.goal and not s.ends[i-1] then
            if a[v]%12==h.third and k.root~=h.root and d~=1 then return false end
            if h.seventh==a[v]%12 and not (d<0 and Line.step(d)) then return false end
        end
    end
    -- Avoid exposed perfects approached with a leaping soprano.
    local dist=interval(b[1],b[4])
    local top=b[4]-a[4]
    if (dist==7 or dist==0) and math.abs(top)>2 and top*(b[1]-a[1])>0 then return false end
    if not s.ends[i-1] then
        if h.seventh and k.root~=h.goal and not (s.ends[i]=="deceptive") then return false end
        if h.degree==5 and k.degree==4 and not s.ends[i] then return false end
    end
    return Voices.motion(a,b)
end
add("chorale.melody","Preserve the soprano pitches, timing and attacks",function(s,q,i)
    local a=q[i]
    return a[4]==s.notes[i].pitch and (not a.attacks or a.attacks[4])
end)
add("chorale.plan","Use an admissible chord, inversion and doubling at each phrase position",function(s,q,i)
    return Plan.get(s,i,q[i])~=nil
end)
add("chorale.connection","Resolve tendencies and connect phrases without exposed perfects",function(s,q,i)
    return i==1 or transition(s,q[i-1],q[i],i)
end)
add("chorale.direction","Prefer predominant to dominant and dominant to tonic",function(s,q,i)
    if i==1 or s.ends[i-1] then return true end
    local a,b=Plan.get(s,i-1,q[i-1]),Plan.get(s,i,q[i])
    if not a or not b then return false end
    return a.goal==b.root or b.degree==5 and (a.degree==2 or a.degree==4)
end,"preference",2)
add("chorale.independence","Favor contrary outer motion and a changing bass",function(s,q,i)
    if i>1 and (next(s.applied) or next(s.pivots) or next(s.sustain)) then
        if (q[i][2]-q[i-1][2])*(q[i][3]-q[i-1][3])>0 then return false end
        if s.sustain[i] then return true end
    end
    return i==1 or (q[i][1]-q[i-1][1])*(q[i][4]-q[i-1][4])<0
end,"preference",1.5)
-- For each structural chord one optional surface slice precedes or follows
-- it. No ornaments continue across a marked phrase ending.
local function ornament(s,q,i)
    local region=s.regions and s.regions[i] or s
    local a=q[i]
    if s.figure=="plain" or s.ends[i] then return a,nil end
    if i>1 and not s.ends[i-1] then
        local prev=q[i-1]
        for v=2,3 do
            if V.suspension(prev[v],a[v],a[1]) and V.consonant(prev[v]-prev[1]) then
                local hold={table.unpack(a)}
                hold[v]=prev[v]
                if allowed(hold) and Voices.motion(prev,hold) then return hold,"suspension",v end
            end
        end
    end
    if s.figure=="flow" and i<s.n then
        local b=q[i+1]
        for v=1,3 do
            local d,e=region.degree[a[v]],region.degree[b[v]]
            if d and e and math.abs(e-d)==2 then
                local mid={table.unpack(a)}
                mid[v]=region.pitch[(d+e)/2]
                if allowed(mid) and Voices.motion(mid,b)
                    and Spelling.melodic(region.key,a[v],mid[v]) and Spelling.melodic(region.key,mid[v],b[v]) then
                    return mid,"passing",v
                end
            end
        end
    end
    return a,nil
end
-- At a passing arrival a simultaneous suspension would remove the note
-- of preparation. Reserve that slice for the resolution of the passing line.
local function surface(s,q)
    local flat,seq,meta={}, {},{}
    for i,a in ipairs(q) do
        local e=s.notes[i]
        local other,kind,v=ornament(s,q,i)
        if kind=="suspension" and meta[i-1] and meta[i-1].kind=="passing" then other,kind,v=a end
        local held=kind=="suspension"
        meta[i]={kind=kind,voice=v}
        flat[#flat+1]={start=e.start,anchor=not held,style=kind,attack={[4]=true}}
        if s.regions then
            flat[#flat].key=s.regions[i].key
            if s.ends[i-1] then flat[#flat].attack={true,true,true,true} end
        end
        seq[#seq+1]=held and other or a
        flat[#flat+1]={start=e.start+e.duration/2,anchor=held,style=kind}
        if s.regions then flat[#flat].key=s.regions[i].key end
        seq[#seq+1]=held and a or other
    end
    return {grid=flat,voices=4,duration=s.duration,key=s.key,misspelled={}},seq,meta
end
local function render(s,q,c)
    local state,notes,meta=surface(s,q)
    local m=Study.render(state,notes,c)
    local bar=1
    for _,e in ipairs(m.events) do
        while s.notes[bar+1] and e.start>=s.notes[bar+1].start do bar=bar+1 end
        if e.channel==3 then
            local h=Plan.get(s,bar,q[bar])
            if s.pivots[bar] then e.pivot=true end
            e.harmony=h.name
            if q[bar][1]%12==h.third then
                e.harmony=h.seventh and h.name:gsub("7$","65") or h.name.."6"
            end
            e.cadence=s.ends[bar]
            if s.regions then e.region=s.regions[bar].region end
            e.fermata=s.ends[bar] and true or nil
        end
        if meta[bar].voice~=e.channel+1 then e.figure=nil end
        if meta[bar].kind=="suspension" and meta[bar].voice==e.channel+1 then
            e.figure="resolution"
        end
        if e.channel==1 or e.channel==2 then
            for j=bar+1,#s.notes do
                if s.notes[j].start>=e.start+e.duration then break end
                if meta[j].kind=="suspension" and meta[j].voice==e.channel+1 then e.figure="suspension" end
            end
        end
    end
    return m
end
local function read(s,m)
    local state={grid={},voices=4,key=s.key,duration=s.duration,misspelled={}}
    for i,e in ipairs(s.notes) do
        state.grid[#state.grid+1]={start=e.start}
        state.grid[#state.grid+1]={start=e.start+e.duration/2}
        if s.regions then
            state.grid[#state.grid].key=s.regions[i].key
            state.grid[#state.grid-1].key=s.regions[i].key
        end
    end
    local slices=Study.read(state,m)
    local q={}
    for i=1,s.n do
        local a,b=slices[2*i-1],slices[2*i]
        local held=false
        for v=2,3 do
            if not a.attacks[v] and b.attacks[v] and V.suspension(a[v],b[v],a[1]) then held=true end
        end
        q[i]={table.unpack(held and b or a)}
        q[i].attacks=a.attacks
        s.misspelled[i]=state.misspelled[2*i-1] or state.misspelled[2*i]
    end
    local _,expected,meta=surface(s,q)
    s.errors={}
    for i=1,s.n do
        local a,b=slices[2*i-1],slices[2*i]
        local d=meta[i]
        s.errors[i]=not same(a,expected[2*i-1]) or not same(b,expected[2*i]) or b.attacks[4]
            or d.kind=="suspension" and a.attacks[d.voice]
    end
    return q
end
add("chorale.surface","Respect the planned passing notes, tied suspensions and phrase boundaries",function(s,q,i)
    return not s.errors or not s.errors[i]
end)
return require("reaform.rulesets.compile").compile({shape="voices",
    id="chorale.harmonize",name="Harmonize soprano",domain_name="chorale",path="reaform.rulesets.counterpoint.harmonize",
    rules=rules,prepare=Plan.prepare,domain=Plan.domain,read=read,render=render,
    locate=require("reaform.rulesets.counterpoint.location"),
    prefix_key=function(s,q,i) return i.."/"..table.concat(q[i-1] or {},",") end
})
