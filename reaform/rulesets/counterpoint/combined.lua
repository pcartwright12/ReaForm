local Line=require("reaform.rulesets.line")
local V=require("reaform.rulesets.counterpoint.voice")
local Voices=require("reaform.rulesets.voices")
local Harmony=require("reaform.rulesets.counterpoint.sonority")
local Pairs=require("reaform.rulesets.counterpoint.paired")
local rules=Voices.rules()
-- Preserve channel identity for horizontal motion. During a written crossing
-- only vertical functions use the actual sounding bass.
local function crossed(s,bar)
    return s.cross==bar or s.second_cross==bar
end
local function vertical(s,a)
    if s.cross and a[1] and a[2] and a[1]>a[2] then return {a[2],a[1],a[3]} end
    return a
end
local function formOf(s,a) return Harmony.classify(vertical(s,a)) end
local function motion(s,a,b,first)
    if s.cross and (vertical(s,a)~=a or vertical(s,b)~=b) then
        if not Voices.motion(a,b) then return false end
        local bass=b[1]<b[2] and 1 or 2
        local interval=(b[3]-b[bass])%12
        return interval~=0 and interval~=7 or (b[3]-a[3])*(b[bass]-a[bass])<=0
    end
    return Harmony.motion(a,b,first)
end
local function add(...) rules[#rules+1]=Line.rule(...) end
local Figures=require("reaform.rulesets.counterpoint.figures")
for _,r in ipairs(rules) do
    if r.id=="VOICE-OVERLAP-1" then r.level="error" end
    if r.id=="VOICE-CROSS-1" or r.id=="VOICE-OVERLAP-1" then
        local test,order=r.test,r.id=="VOICE-CROSS-1"
        r.test=function(s,q,i)
            if not s.cross then return test(s,q,i) end
            local a,b=q[i-1],q[i]
            if order and crossed(s,s.grid[i].bar) then return b[2]<b[1] and b[1]<b[3] end
            if not order and i>1 and (crossed(s,s.grid[i].bar) or crossed(s,s.grid[i-1].bar)) then
                return math.max(a[1],a[2])<=b[3] and math.max(b[1],b[2])<=a[3]
            end
            return test(s,q,i)
        end
    end
end
add("combined.reference","Preserve the selected cantus voice",function(s,q,i)
    return q[i][s.cf]==s.ref[s.grid[i].bar]
end)
local function supported(s,chord)
    local a,b=chord[s.cf],chord[s.support]
    return V.consonant(a-b) or (s.moving==1 or s.cross and chord[2]<chord[1]) and math.abs(a-b)%12==5
end
local function resolves(s,a,b)
    local v=s.moving
    if b[v]>=a[v] then return false end
    for _,w in ipairs({s.support,s.cf}) do
        if not V.consonant(a[v]-a[w]) and not V.suspension(a[v],b[v],a[w]) then return false end
    end
    return true
end
local function consonances(s,q)
    return function(j) return formOf(s,q[j])~=nil end
end
add("ornament.rhythm","Vary the rhythm after two identical bars",Figures.varied,"warning")
add("ornament.figure","Complete the chosen four-note figure",function(s,q,i)
    return Figures.required(s,q,i,consonances(s,q))
end)
local function needsComplete(s,slot,a)
    if s.full_accents and slot.strong and slot.bar>1 and slot.bar<s.base then return true end
    if s.edition and not s.pair and not s.texture and s.ratio==2 and slot.bar==s.base-1 then
        for _,p in ipairs(a) do
            if p and (p-s.tonic)%12==11 then return true end
        end
    end
    return false
end
add("combined.sonority","Require triadic support or a controlled moving dissonance",function(s,q,i)
    local slot,prev=s.grid[i],s.grid[i-1]
    local v=s.moving
    if s.pair then return Pairs.valid(s,q,i) end
    if s.edition and s.texture==5 and not Figures.eighth(s,q,i) then return false end
    local form=formOf(s,q[i])
    if needsComplete(s,slot,q[i]) and not Harmony.complete(q[i]) then return false end
    -- p.55 permits the second half to supply the missing chord member.
    -- Require a complete arrival or a controlled passing tone.
    if s.edition and not s.texture and s.ratio==2 and not slot.strong and i>2
        and not Harmony.complete(q[i-1]) and form and not Harmony.complete(q[i]) then return false end
    if slot.decoration then
        if not Figures.decorate(s,q,i,consonances(s,q)) then return false end
        if slot.decoration==1 and formOf(s,q[i-1]) then return false end
        if slot.decoration==2 then return supported(s,q[i]) end
        if slot.decoration==3 then return true end
    end
    local valid=Figures.exception(s,q,i,consonances(s,q))
    if valid~=nil then return valid~=false and (form~=nil or supported(s,q[i])) end
    if prev and not formOf(s,q[i-1]) then
        if not q[i-1][v] then return false end
        local out=q[i][v]-q[i-1][v]
        if not form or not Line.step(out) then return false end
        if prev.suspended then
            return resolves(s,q[i-1],q[i]) and (q[i-1][s.support]~=q[i-2][s.support]
                or q[i-1][s.cf]~=q[i-2][s.cf])
        end
        if i<3 or not q[i-2][v] then return false end
        local into=q[i-1][v]-q[i-2][v]
        local neighbor=not s.texture and (s.ratio==4 or s.ratio==3 and s.neighbors)
            or s.texture==5 and prev.lengths[v]<s.beat/2
        return into*out>0 or neighbor and q[i][v]==q[i-2][v]
    end
    if form then return true end
    if not supported(s,q[i]) or i==1 or not q[i-1][v] then return false end
    if slot.suspended then return formOf(s,q[i-1])~=nil end
    return not slot.strong and not slot.preparation and Line.step(q[i][v]-q[i-1][v])
end)
add("combined.motion","Control hidden and parallel perfects across the framework",function(s,q,i)
    if i==1 then return true end
    local first=s.ratio==1 and not s.texture
    if not motion(s,q[i-1],q[i],first) then return false end
    local slot=s.grid[i]
    if not slot.strong then return true end
    local prior=s.downbeat[slot.bar-1]
    -- Parallel perfects remain forbidden between accented positions. A
    -- hidden approach requires simultaneous movement into the arrival.
    if slot.suspended then return Voices.motion(q[prior],q[i]) end
    return motion(s,q[prior],q[i],first)
end)
add("combined.melody","Keep the moving and support parts singable",function(s,q,i)
    if i==1 then return true end
    for _,v in ipairs({s.support,s.moving}) do
        if q[i-1][v] and s.grid[i].lengths[v] then
            local d=q[i][v]-q[i-1][v]
            if not Line.allowed(d) and not (d==0 and v==s.support and not s.pair) then return false end
        end
    end
    return true
end)
add("combined.spacing","Flag gaps larger than a tenth between adjacent voices",function(s,q,i)
    for v=2,3 do
        if q[i][v] and q[i][v-1] and q[i][v]-q[i][v-1]>16 then return false end
    end
    return true
end,"info")
local function preceding_attacks(s,i,v)
    local first,second
    for j=i-1,1,-1 do
        if s.grid[j].lengths[v] then
            if first then second=j; break end
            first=j
        end
    end
    return first,second
end
add("combined.recovery","Reverse direction after a large leap in either added line",function(s,q,i)
    for _,v in ipairs({s.moving,s.support}) do
        if s.grid[i].lengths[v] then
            local a,b=preceding_attacks(s,i,v)
            if b then
                local leap=q[a][v]-q[b][v]
                if math.abs(leap)>4 and leap*(q[i][v]-q[a][v])>=0 then return false end
            end
        end
    end
    return true
end,"warning")
add("combined.scale","Keep added voices in the selected scale and range",function(s,q,i)
    for _,v in ipairs({s.support,s.moving}) do
        local p=q[i][v]
        if p then
            local pc=(p-s.tonic)%12
            local inflected=not s.phrygian_cadence and s.grid[i].bar==s.base-1 and pc==11
            if (not s.scale[pc] and not inflected) or p<s.low or p>s.high then return false end
        end
    end
    return true
end)
local function interval_kind(s,chord,v,w)
    if not chord[v] or not chord[w] then return -1 end
    return (s.key.letters[chord[w]%12]-s.key.letters[chord[v]%12])%7
end
add("FS3-VARIETY","Limit runs of the same structural interval to three in each pair",function(s,q,i)
    local slot=s.grid[i]
    if not slot.strong or slot.bar<4 then return true end
    for v=1,2 do for w=v+1,3 do
        local kind=interval_kind(s,q[i],v,w)
        local run=true
        for bar=slot.bar-3,slot.bar-1 do
            if interval_kind(s,q[s.downbeat[bar]],v,w)~=kind then run=false; break end
        end
        if run then return false end
    end end
    return true
end)
add("FS3-BASS","Prefer doubling the bass in incomplete chords",function(s,q,i)
    local a,b,c=table.unpack(q[i])
    return not a or not b or not c or (c-b)%12~=0 or (b-a)%12==0
end,"preference")
add("FS3-DBL","Do not double the leading tone",function(s,q,i)
    local count=0
    for _,p in ipairs(q[i]) do if p and (p-s.tonic)%12==(s.phrygian_cadence and 1 or 11) then count=count+1 end end
    return count<2
end)
add("FS3-INC","Limit incomplete structural chords and reserve open octaves for boundaries",function(s,q,i)
    local slot=s.grid[i]
    local form=formOf(s,q[i])
    if not form or form=="pair" or Harmony.complete(vertical(s,q[i])) then return true end
    if i==1 or i==s.n then return form~="sixth" end
    if form=="octaves" then return false end
    if not slot.strong or slot.bar<3 then return true end
    for bar=slot.bar-2,slot.bar-1 do
        local a=q[s.downbeat[bar]]
        if Harmony.complete(vertical(s,a)) or not formOf(s,a) or formOf(s,a)=="pair" then return true end
    end
    return false
end)
add("FS3-OPEN","Open with tonic below and double only tonic",function(s,q,i)
    return i~=1 or Harmony.opening(q[i],s.tonic)
end)
add("combined.cadence","Complete degrees two and seven before closing on tonic",function(s,q,i)
    -- pp. 10, 33, 403. Pair natural VII with descending II. Complete
    -- the pair as a triad and resolve both steps in their own registers.
    if s.phrygian_cadence then
        if i==s.n-1 then
            local a=q[i]
            local pcs={}
            for _,p in ipairs(a) do pcs[(p-s.tonic)%12]=true end
            return pcs[1] and pcs[10] and pcs[5] and Harmony.complete(a)
        end
        if i~=s.n then return true end
        if not Harmony.opening(q[i],s.tonic) then return false end
        for v,p in ipairs(q[i-1]) do
            local pc=(p-s.tonic)%12
            local d=q[i][v]-p
            if pc==1 and d~=-1 or pc==10 and d~=2 then return false end
            if pc==5 and d~=-2 and not (v==2 and d==2) then return false end
        end
        return true
    end
    if i==s.n-1 then return Harmony.penultimate(q[i],s.tonic) end
    if i~=s.n then return true end
    if not Harmony.opening(q[i],s.tonic) then return false end
    for v,p in ipairs(q[i-1]) do
        if (p-s.tonic)%12==11 and q[i][v]~=p+1 then return false end
    end
    return true
end)
local function prepare(c)
    local s=V.prepare(c)
    s.phrygian_cadence=Pairs.phrygian(c)
    s.required={}
    for _,r in ipairs(rules) do
        local override=(c.rules or {})[r.id] or {}
        if (override.level or r.level or "error")=="error" then s.required[r.id]=r.test end
    end
    s.voices,s.duration,s.ratio=3,s.beat*s.base,c.ratio or 2
    s.full_accents=c.profile=="textbook_v1" and not c.texture and (s.ratio==2 or s.ratio==4)
    assert(c.texture or s.ratio==1 or s.ratio==2 or s.ratio==3 or s.ratio==4,"Invalid division")
    s.grid,s.downbeat={},{}
    if c.second_cross then
        assert(s.edition and c.cross_bar and math.tointeger(c.second_cross)
            and c.second_cross>=c.cross_bar+2 and c.second_cross<=s.base-2,"Separate the two interior crossing bars")
        s.second_cross=c.second_cross
    end
    if c.pair then return Pairs.setup(s,c) end
    if s.edition and c.cross_bar then
        assert(not c.texture and s.ratio==4 and (c.moving_voice or 3)==2 and not c.pickup
            and math.tointeger(c.cross_bar) and c.cross_bar>=2 and c.cross_bar<=s.base-2,
            "Use an interior crossing bar with middle third species and no pickup")
        s.cross=c.cross_bar
    end
    local moving
    if c.texture then
        assert(c.texture==4 or c.texture==5,"Choose syncopated or florid texture")
        moving=require("reaform.rulesets.counterpoint.grid")(c,c.texture,c.moving_voice or 3).grid
    end
    local cursor=1
    for bar=1,s.base do
        s.downbeat[bar]=#s.grid+1
        if moving then
            local first=moving[cursor]
            if not first.strong then
                s.grid[#s.grid+1]={bar=bar,strong=true,start=(bar-1)*s.beat,lengths={s.beat,s.beat},suspended=bar>1}
            end
            while moving[cursor] and moving[cursor].bar==bar do
                local event=moving[cursor]
                local held=event.strong and s.beat or nil
                s.grid[#s.grid+1]={bar=bar,strong=event.strong,start=event.start,repetitive=event.repetitive,
                    lengths={held,held,event.duration},preparation=event.held,decoration=event.decoration}
                cursor=cursor+1
            end
        else
            local count=bar==s.base and 1 or s.ratio
            for j=0,count-1 do
                local held=j==0 and s.beat or nil
                local rest=bar==1 and j==0 and (count==3 or s.edition and count>1) and c.pickup
                s.grid[#s.grid+1]={bar=bar,strong=j==0,start=(bar-1+j/count)*s.beat,
                    lengths={held,held,not rest and s.beat/count or nil}}
            end
        end
    end
    s.cf,s.moving,s.texture=c.cantus_voice or 2,c.moving_voice or 3,c.texture
    s.neighbors=c.neighbors
    Figures.configure(s,c,c.texture or (s.ratio==4 and 3 or 2))
    for _,rank in ipairs({s.cf,s.moving}) do assert(rank==1 or rank==2 or rank==3,"Invalid voice rank") end
    assert(s.cf~=s.moving,"Choose distinct cantus and moving voices")
    s.support=6-s.cf-s.moving
    s.boundary_unison=true
    for _,slot in ipairs(s.grid) do
        local support,active=slot.lengths[1],slot.lengths[3]
        slot.lengths={[s.cf]=support,[s.support]=support,[s.moving]=active}
    end
    s.n=#s.grid
    return s
end
local function enumerate(s,i)
    local slot=s.grid[i]
    local cf=s.ref[slot.bar]
    local values=not s.phrygian_cadence and slot.bar==s.base-1 and s.inflections[11] or s.values
    local choices={}
    local boundary=i==1 or i==s.n
    local function rank(v)
        if crossed(s,slot.bar) and v<3 then return 3-v end
        return v
    end
    local function pitches(v)
        if slot.rest==v then return {false} end
        if i==1 and not slot.lengths[v] then return {false} end
        local list={}
        for _,p in ipairs(values) do
            if (p-cf)*(rank(v)-rank(s.cf))>0 or boundary and p==cf then list[#list+1]=p end
        end
        return list
    end
    local moving=pitches(s.moving)
    for _,a in ipairs(pitches(s.support)) do
        for _,b in ipairs(moving) do
            if not a or not b or (b-a)*(rank(s.moving)-rank(s.support))>0 or boundary and b==a then
                choices[#choices+1]={[s.cf]=cf,[s.support]=a,[s.moving]=b}
            end
        end
    end
    return choices
end
-- Eliminate dead ends backwards. Only predicates whose whole input fits
-- into this one slice or transition may prune here. Longer histories and
-- preference scores are evaluated by the ordinary forward search.
local function prepare_paths(s,first)
    first=first or 1
    local rows,links={},{}
    local hard=s.required
    local q={}
    local function passes(id,i)
        return not hard[id] or hard[id](s,q,i)
    end
    local function connects(i,a,b)
        local slot=s.grid[i]
        for v=1,3 do if not slot.lengths[v] and a[v]~=b[v] then return false end end
        q[i-1],q[i]=a,b
        if not passes("combined.melody",i) or not passes("pitch.spelling",i) or not passes("VOICE-OVERLAP-1",i)
            or not passes("FS3-MOTION",i) then return false end
        if hard["combined.motion"] and not motion(s,a,b,s.ratio==1 and not s.texture) then return false end
        if i==s.n and not passes("combined.cadence",i) then return false end
        if s.pair and hard["combined.sonority"] and s.grid[i].strong and not s.grid[i].suspended
            and not formOf(s,b) then return false end
        if not s.pair and hard["combined.sonority"] and Figures.position(s,i)~=3 then
            local v=s.moving
            if not formOf(s,a) then
                if not formOf(s,b) or not Line.step(b[v]-a[v]) then return false end
                if s.grid[i-1].suspended and not resolves(s,a,b) then return false end
            elseif not formOf(s,b) and not slot.suspended then
                if not a[v] or not Line.step(b[v]-a[v]) then return false end
            end
        end
        return true
    end
    -- Before retaining an accented chord, verify that at least one path
    -- through the intervening weak notes can reach a legal next accent.
    local function reaches_accent(i,a)
        if not hard["combined.motion"] or not s.grid[i].strong or i==s.n then return true end
        local visited={}
        local function walk(j,chord)
            if visited[chord] then return false end
            visited[chord]=true
            for _,b in ipairs(links[chord]) do
                if s.grid[j].strong then
                    if s.grid[j].suspended then
                        if Voices.motion(a,b) then return true end
                    elseif motion(s,a,b,s.ratio==1 and not s.texture) then return true end
                elseif walk(j+1,b) then return true end
            end
            return false
        end
        return walk(i+1,a)
    end
    for i=s.n,first,-1 do
        local slot=s.grid[i]
        rows[i]={}
        local next_slot=s.grid[i+1]
        local held
        if next_slot then
            if not next_slot.lengths[s.moving] then held=s.moving
            elseif not next_slot.lengths[s.support] then held=s.support end
        end
        local buckets={}
        if held then
            for _,b in ipairs(rows[i+1]) do
                local key=b[held]
                buckets[key]=buckets[key] or {}
                table.insert(buckets[key],b)
            end
        end
        for _,a in ipairs(enumerate(s,i)) do
            q[i]=a
            if passes("FS3-DBL",i) and passes("FS3-OPEN",i) and passes("combined.scale",i)
                and (not hard["combined.sonority"] or not needsComplete(s,slot,a) or Harmony.complete(a))
                and (not hard["FS3-INC"] or i==1 or i==s.n or formOf(s,a)~="octaves")
                and (i~=s.n-1 or passes("combined.cadence",i))
                and (not hard["combined.sonority"] or formOf(s,a)
                    or s.pair and i>1 and (slot.suspended or not slot.strong)
                    or i>1 and (slot.suspended or not slot.strong and not slot.preparation) and supported(s,a)) then
                local nexts={}
                local candidates=rows[i+1]
                if held then candidates=buckets[a[held]] end
                for _,b in ipairs(candidates or {}) do
                    if connects(i+1,a,b) then nexts[#nexts+1]=b end
                end
                if i==s.n or #nexts>0 then
                    links[a]=nexts
                    if reaches_accent(i,a) then rows[i][#rows[i]+1]=a else links[a]=nil end
                end
            end
        end
        if #rows[i]==0 then return {},{} end
    end
    return rows[first],links
end
local function domain(s,q,i)
    if not s.links then s.initial,s.links=prepare_paths(s) end
    return i==1 and s.initial or s.links[q[i-1]]
end
local combined=require("reaform.rulesets.compile").compile({shape="voices",
    domain_name="counterpoint",
    locate=require("reaform.rulesets.counterpoint.location"),
    id="counterpoint.combined",name="Combined species",path="reaform.rulesets.counterpoint.combined",
    prepare=prepare,domain=domain,rules=rules,read=Voices.read,render=function(s,q,c)
        if s.pair then return Voices.render(s,q,c) end
        return Figures.label(s,q,Voices.render(s,q,c),consonances(s,q))
    end,
    prefix_key=function(s,q,i)
        local bar=s.grid[i].bar
        local parts={i}
        if s.answer_bars and bar<=s.answer_bars+1 and bar>=2 then
            parts[#parts+1]=q[1][s.moving]
            if i>s.downbeat[2] then parts[#parts+1]=q[s.downbeat[2]][s.support] end
        end
        if s.pair then
            for j=math.max(1,i-6),i-1 do
                for v=1,3 do parts[#parts+1]=q[j][v] or -1 end
            end
        end
        if s.required["combined.recovery"] then
            for _,v in ipairs({s.support,s.moving}) do
                local a,b=preceding_attacks(s,i,v)
                parts[#parts+1]=a and q[a][v] or -1
                parts[#parts+1]=b and q[b][v] or -1
            end
        end
        for j=math.max(1,i-(Figures.position(s,i)==4 and 3 or 2)),i-1 do
            for _,p in ipairs(q[j]) do parts[#parts+1]=p or -1 end
        end
        local previous=s.grid[i].strong and bar-1 or bar
        if s.required["FS3-VARIETY"] and previous>=2 then
            for v=1,2 do for w=v+1,3 do
                local kind=interval_kind(s,q[s.downbeat[previous]],v,w)
                local run=1
                for k=previous-1,math.max(1,previous-2),-1 do
                    if interval_kind(s,q[s.downbeat[k]],v,w)~=kind then break end
                    run=run+1
                end
                parts[#parts+1]=run
            end end
        end
        for k=previous-1,previous do
            local j=s.downbeat[k]
            if j and j<i then
                if k==previous then
                    for _,p in ipairs(q[j]) do parts[#parts+1]=p or -1 end
                else
                    parts[#parts+1]=formOf(s,q[j]) or "suspended"
                end
            end
        end
        return table.concat(parts,"/")
    end
})
-- Starting at the penultimate downbeat leaves all earlier bars unrestricted.
-- An empty suffix proves infeasibility. A surviving suffix is only a hint.
function combined.cadence_possible(c)
    local s=prepare(c)
    local starts=prepare_paths(s,s.downbeat[s.base-1])
    return #starts>0
end
local Exact=require("reaform.rulesets.counterpoint.pair_search")
function combined.plan_pair(c,plan)
    assert(Exact.supports(c),"Unsupported paired planning settings")
    local s=prepare(c)
    local q,stats=Exact.solve(s,plan)
    if not q then return nil,nil,stats end
    return s.ref,Voices.render(s,q,c),stats
end
function combined.pair_feasibility(c)
    assert(Exact.supports(c),"Unsupported exact pair settings")
    local s=prepare(c)
    local q,stats=Exact.solve(s)
    if q then return Voices.render(s,q,c),stats end
    return nil,stats
end
-- Keep the original seeded path, range probes and partner planning intact.
-- Reconsider failed fixed-reference generations only. A caller who sets
-- an explicit budget or overrides a policy retains the original behavior.
local Advice=require("reaform.rulesets.counterpoint.range_advice")
Advice.attach(combined,true)
local original=combined.generator_strategy
combined.generator_strategy=function(c)
    if not Exact.supports(c) then return original(c) end
    local ok,value=pcall(original,c)
    if ok then return value end
    local reason=tostring(value)
    local timeout=reason:find("Search budget exhausted",1,true)
    if not timeout and not reason:find("No solution for these inputs",1,true) then error(value,0) end
    local m,stats=combined.pair_feasibility(c)
    if m then
        local trial=require("reaform.utils.data").copy(c)
        trial.candidate=m
        local verdict=require("reaform.engine.evaluator").evaluate(combined,trial)
        assert(verdict.ok and verdict.data.evaluation.passed,"Invalid paired counterpoint witness")
        return {id=m.id,type="Material",properties=m,relationships={}}
    end
    if timeout then reason="No solution for these inputs and constraints" end
    local where=stats.empty or stats.furthest
    error(reason:gsub("%.$","")..". No legal paired path for this fixed cantus and range (position "..where..").",0)
end
return combined
