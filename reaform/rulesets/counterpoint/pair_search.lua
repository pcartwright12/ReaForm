-- Exact feasibility for fixed-rank, non-imitative Chapter 9 grids.
-- Independent of combined.lua's candidate lists, backward links and search
-- budget. Share the hard predicates with evaluation, never the soft scores.
local H=require("reaform.rulesets.counterpoint.sonority")
local V=require("reaform.rulesets.counterpoint.voice")
local Line=require("reaform.rulesets.line")
local M={}
function M.supports(c)
    return c.profile=="salzer_schachter_1989" and c.pair and not c.imitate
        and not c.budget and not next(c.rules or {}) and not c.cross_bar
        and not c.texture and (not c.break_bar or c.pair=="2+4" or c.pair=="3+4")
end

-- Enumerate integer pitches including the penultimate inflection. The
-- cantus need not itself be inside the two added voices' range.
local function candidates(s,i)
    local slot=s.grid[i]
    local q,a,rows={},{},{}
    local function fill(v)
        if v==4 then
            q[i]=a
            for _,id in ipairs({"combined.scale","VOICE-CROSS-1","FS3-DBL","FS3-OPEN"}) do
                if not s.required[id](s,q,i) then return end
            end
            if i==s.n-1 and not s.required["combined.cadence"](s,q,i) then return end
            if i==s.n and not H.opening(a,s.tonic) then return end
            if slot.strong and not slot.suspended and not H.classify(a) then return end
            rows[#rows+1]={a[1],a[2],a[3]}
        elseif v==s.cf then
            a[v]=s.ref[slot.bar]
            fill(v+1)
        elseif v==slot.rest then
            a[v]=false
            fill(v+1)
        else
            for p=s.low,s.high do
                local pc=(p-s.tonic)%12
                if s.scale[pc] or slot.bar==s.base-1 and pc==11 then
                    a[v]=p
                    fill(v+1)
                end
            end
        end
    end
    fill(1)
    return rows
end

local function interval(s,a,v,w)
    if not a[v] or not a[w] then return -1 end
    return (s.key.letters[a[w]%12]-s.key.letters[a[v]%12])%7
end
local function state(s,q,i,full)
    local prev=q[i-1]
    local bar=s.grid[i-1].bar
    local accent=q[s.downbeat[bar]]
    local key={prev[s.moving] or -1,prev[s.support] or -1,accent[s.moving] or -1,accent[s.support] or -1}
    -- P.valid can inspect the approach to a dissonance, even when
    -- intervening slices in another part subdivide the held note.
    for v,kind in pairs(s.parts) do
        if kind~=4 and prev[v] and (not V.consonant(prev[v]-prev[s.cf])
            or s.interaction and s.pair=="2+3" and v==s.support and not H.classify(prev)) then
            local j=i-1
            while j>1 and not s.grid[j].lengths[v] do j=j-1 end
            key[#key+1]=j>1 and q[j-1][v] or -1
        end
    end
    if full then
        for v=1,2 do for w=v+1,3 do
            local distance=interval(s,accent,v,w)
            local n=1
            while n<3 and bar>n and interval(s,q[s.downbeat[bar-n]],v,w)==distance do n=n+1 end
            key[#key+1]=n
        end end
        local a=bar>1 and q[s.downbeat[bar-1]]
        local form=a and H.classify(a)
        key[#key+1]=form and form~="pair" and not H.complete(a) and 1 or 0
    end
    return table.concat(key,",")
end

function M.solve(s,plan)
    local rows,edges,q={},{},{}
    local stats={states=0,trials=0,furthest=0}
    local hard=s.required
    for i=1,s.n do
        if plan then
            local slot=s.grid[i]
            rows[i]={}
            for _,p in ipairs(plan.pitches[slot.bar]) do
                s.ref[slot.bar]=p
                for _,a in ipairs(candidates(s,i)) do rows[i][#rows[i]+1]=a end
            end
        else rows[i]=candidates(s,i) end
        if #rows[i]==0 then stats.empty=i; return nil,stats end
    end
    local function choices(i)
        if i==1 then return rows[1] end
        local a=q[i-1]
        if edges[a] then return edges[a] end
        local out={}
        local slot=s.grid[i]
        for _,b in ipairs(rows[i]) do
            local ok=not plan or not slot.strong or Line.allowed(b[s.cf]-a[s.cf])
            for v=1,3 do
                if not slot.lengths[v] and a[v]~=b[v] then ok=false; break end
                if v~=s.cf and slot.lengths[v] and a[v] and not Line.allowed(b[v]-a[v]) then ok=false; break end
            end
            if ok then
                q[i]=b
                if hard["VOICE-OVERLAP-1"](s,q,i) and hard["pitch.spelling"](s,q,i)
                    and H.motion(a,b,false) and (i~=s.n or hard["combined.cadence"](s,q,i)) then
                    out[#out+1]=b
                end
            end
        end
        edges[a]=out
        return out
    end
    local loose,live={},{}
    local function visit(i,dead,full)
        if i>s.n then return true end
        local key=i==1 and "start" or state(s,q,i,full)
        if plan and i>1 then
            local bar=s.grid[i-1].bar
            local p=q[i-1][s.cf]
            local localKey=state(s,q,i,false).."/"..p
            if full and loose[i] and loose[i][localKey] then return false end
            if full and s.grid[i].strong then
                live[i]=live[i] or {}
                if not live[i][localKey] then
                    if not visit(i,loose,false) then return false end
                    live[i][localKey]=true
                end
            end
            key=full and key.."/"..table.concat(s.ref,",",1,bar) or localKey
        end
        dead[i]=dead[i] or {}
        if dead[i][key] then return false end
        stats.states=stats.states+1
        stats.furthest=math.max(stats.furthest,i)
        for _,b in ipairs(choices(i)) do
            stats.trials=stats.trials+1
            q[i]=b
            local slot=s.grid[i]
            if plan then s.ref[slot.bar]=b[s.cf] end
            if (not plan or not full or not slot.strong or plan.accept(s.ref,slot.bar))
                and hard["combined.sonority"](s,q,i) and hard["combined.motion"](s,q,i)
                and (not full or hard["FS3-INC"](s,q,i) and hard["FS3-VARIETY"](s,q,i))
                and visit(i+1,dead,full) then return true end
        end
        dead[i][key]=true
        return false
    end
    -- A dead end in the larger local transition graph is conclusive.
    -- A witness must also pass every longer-history condition.
    if not visit(1,loose,false) then stats.proof="local"; return nil,stats end
    for i=1,s.n do
        if plan or not hard["FS3-INC"](s,q,i) or not hard["FS3-VARIETY"](s,q,i) then
            if not visit(1,{},true) then stats.proof="structural"; return nil,stats end
            break
        end
    end
    for i=1,s.n do for id,test in pairs(hard) do
        assert(test(s,q,i),id.." failed at "..i)
    end end
    return q,stats
end
return M
