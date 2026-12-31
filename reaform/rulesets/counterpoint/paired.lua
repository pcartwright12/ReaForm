-- Salzer & Schachter, ch. 9. Merge the two independent attack grids.
-- A missing attack sustains the same channel, including through a barline.
local Line=require("reaform.rulesets.line")
local V=require("reaform.rulesets.counterpoint.voice")
local H=require("reaform.rulesets.counterpoint.sonority")
local Grid=require("reaform.rulesets.counterpoint.grid")
local P={}
local kinds={["2+2"]={2,2},["2+3"]={2,3},["2+4"]={2,4},["3+4"]={3,4},["5+5"]={5,5}}
function P.phrygian(c)
    if not c.phrygian_cadence then return false end
    assert(c.phrygian_cadence==true and c.mode=="phrygian" and c.profile=="salzer_schachter_1989"
        and kinds[c.pair] and not c.imitate and not c.fit_fourth,"Choose a non-imitative 1989 Phrygian pair")
    return true
end
function P.setup(s,c)
    local pair=assert(kinds[c.pair],"Choose 2+2, 2+3, 2+4, 3+4 or 5+5")
    assert(s.edition and not c.cross_bar,"Choose the 1989 edition and fixed ranks for paired species")
    s.pair,s.imitate=c.pair,c.imitate and c.pair=="5+5"
    if s.imitate and c.answer_bars then
        s.answer_bars,s.answer=c.answer_bars,c.answer or "diatonic"
        assert(math.tointeger(s.answer_bars) and s.answer_bars>=1 and s.answer_bars<=s.base-3,"Leave two bars after the answer")
        assert(({diatonic=true,strict=true,tonal=true,inversion=true})[s.answer],"Unknown imitation")
        require("reaform.rulesets.counterpoint.study").scale(s)
    end
    s.ratio=2
    s.cf,s.moving=c.cantus_voice or 2,c.moving_voice or 3
    local function rank(v) return v==1 or v==2 or v==3 end
    assert(rank(s.cf) and rank(s.moving) and s.cf~=s.moving,"Choose distinct voice ranks")
    s.support=6-s.cf-s.moving
    s.boundary_unison=true
    s.parts={[s.moving]=pair[1],[s.support]=pair[2]}
    s.interaction=c.interaction
    local variant=c.pair_rhythm
    local pickup
    if variant then
        if pair[2]==5 then
            assert(not s.imitate and (variant=="exchange" or variant=="reverse" or variant=="sparse" or variant=="mirror"),
                "Choose exchange, reverse, sparse or mirror without imitation")
        else
            assert(pair[2]~=4 and (variant=="lead_rest" or variant=="answer_rest"),
                "Choose lead_rest or answer_rest for 2+2 or 2+3")
            pickup=variant=="lead_rest" and s.moving or s.support
        end
    end
    local times,slots={},{}
    local function attack(t,v,d)
        if not slots[t] then
            times[#times+1]=t
            slots[t]={bar=math.floor(t)+1,start=t*s.beat,strong=t%1==0,lengths={}}
        end
        slots[t].lengths[v]=d*s.beat
    end
    for j=0,s.base-1 do attack(j,s.cf,1) end
    for v,kind in pairs(s.parts) do
        if kind==5 then
            assert(s.base>=6,"Use at least six bars for paired florid lines")
            -- Staggered entry repeats the leader's opening half notes one bar later.
            local answer=v==s.support and s.imitate
            for j=answer and 1 or 0,s.base-2 do
                local cell={.5,.5}
                if j>=(answer and 2 or 1) and j<s.base-2 then
                    local lead=(j%2==0)==(v==s.moving)
                    if answer and s.answer_bars and j<=s.answer_bars then lead=(j-1)%2==0 end
                    cell=lead and {.5,.25,.25} or {.25,.25,.25,.25}
                    -- pp. 351-352. Alternate the faster part, retaining
                    -- the original opening and cadential half notes.
                    if variant=="exchange" then
                        cell=lead and {.5,.5} or {.25,.25,.25,.25}
                    elseif variant=="reverse" then
                        cell=lead and {.25,.25,.25,.25} or {.5,.25,.25}
                    elseif variant then
                        local slow=lead==(variant=="sparse")
                        cell=slow and {.5,.5} or {.5,.25,.25}
                    end
                end
                local t=j
                for _,d in ipairs(cell) do attack(t,v,d); t=t+d end
            end
            attack(s.base-1,v,1)
        else
            local opts={reference=c.reference,mode=c.mode,tonic=c.tonic,tonic_name=c.tonic_name,
                profile=c.profile,break_bar=c.break_bar,second_break=c.second_break,pickup=v==pickup}
            for _,e in ipairs(Grid(opts,kind).grid) do attack(e.start/s.beat,v,e.duration/s.beat) end
        end
    end
    table.sort(times)
    for i,t in ipairs(times) do
        local slot=slots[t]
        s.grid[i]=slot
        if slot.strong then s.downbeat[slot.bar]=i end
        if i==1 and pickup then slot.rest=pickup end
        if (s.imitate and slot.bar==1) or (pair[2]==4 and t<.5) then slot.rest=s.support end
        if pair[2]==4 and slot.strong and i>1 and not slot.lengths[s.support] then slot.suspended=true end
    end
    if s.answer_bars then
        local source={}
        for i,slot in ipairs(s.grid) do
            if slot.lengths[s.moving] then source[math.floor(slot.start/s.beat*4+.5)]=i end
            if slot.lengths[s.support] and slot.bar<=s.answer_bars+1 then
                slot.echo=assert(source[math.floor(slot.start/s.beat*4+.5)-4])
            end
        end
    end
    s.n=#times
    return s
end

local function approach(s,q,i,v)
    if not s.grid[i].lengths[v] then return end
    for j=i-1,1,-1 do
        if s.grid[j].lengths[v] then return q[i][v]-q[j][v] end
    end
end
function P.valid(s,q,i)
    local slot,a=s.grid[i],q[i]
    local x,y=s.moving,s.support
    if slot.rest and a[slot.rest] then return false end
    if slot.echo then
        local lead,entry=q[1][x],q[s.downbeat[2]][y]
        local shift=s.degree[entry]-s.degree[lead]
        if s.answer=="tonal" and shift%7~=4 then return false end
        if a[y]~=require("reaform.rulesets.counterpoint.study").answer(s,q[slot.echo][x],lead,shift,s.answer) then return false end
    elseif s.imitate and slot.bar==2 and slot.start==1.5*s.beat then
        local d=q[2][x]-q[1][x]
        local e=a[y]-q[s.downbeat[2]][y]
        if d*e<=0 or math.abs(math.abs(d)-math.abs(e))>1 then return false end
        local letters=s.key.letters
        if (letters[q[2][x]%12]-letters[q[1][x]%12])%7~=
            (letters[a[y]%12]-letters[q[s.downbeat[2]][y]%12])%7 then return false end
    end
    -- Equal subdivisions need mutual consonance even when dissonant against CF.
    if a[x] and a[y] and slot.lengths[x]==slot.lengths[y] and not V.consonant(a[x]-a[y]) then return false end
    if s.interaction and s.pair=="2+3" and a[x] and a[y] then
        -- pp. 335-342. On quarter three a dissonant quarter must pass
        -- through, with a stable half note against the cantus. Inspect
        -- the outgoing step when the fourth quarter arrives.
        if slot.lengths[x] and not slot.strong and not H.classify(a) then
            local dx,dy=approach(s,q,i,x),approach(s,q,i,y)
            if not V.consonant(a[y]-a[s.cf]) and not (dy and Line.step(dy)) then return false end
            if not V.consonant(a[x]-a[s.cf]) then
                if not (dx and Line.step(dx) and V.consonant(a[x]-a[y])) then return false end
            elseif not (dy and Line.step(dy)) then return false end
        elseif i>2 and not slot.lengths[x] and s.grid[i-1].lengths[x]
            and not s.grid[i-1].strong and not H.classify(q[i-1])
            and V.consonant(q[i-1][x]-q[i-1][s.cf]) then
            local d=approach(s,q,i,y)
            if not d or not Line.step(d) or d*approach(s,q,i-1,y)<=0 then return false end
        end
    end
    for v,kind in pairs(s.parts) do
        local d=approach(s,q,i,v)
        if a[v] and slot.strong and (kind==2 or kind==3)
            and not V.consonant(a[v]-a[s.cf]) then return false end
        if d and not Line.allowed(d) then return false end
        if d and not V.consonant(q[i-1][v]-q[i-1][s.cf]) then
            if not Line.step(d) then return false end
            if kind==4 then
                if d>=0 or not V.suspension(q[i-1][v],a[v],q[i-1][s.cf]) then return false end
            else
                local j=i-1
                while j>1 and not s.grid[j].lengths[v] do j=j-1 end
                local into=approach(s,q,j,v)
                if not into or not Line.step(into) or (into*d<0 and (kind==2 or into~=-d)) then return false end
            end
            if not V.consonant(a[v]-a[s.cf]) then return false end
        end
    end
    if s.parts[y]==4 and slot.lengths[y] and i>1 then
        local j=s.downbeat[slot.bar]
        if s.grid[j].suspended and not H.classify(q[j]) then
            if not H.classify(a) or not Line.step(a[y]-q[j][y]) or a[y]>=q[j][y] then return false end
        end
    end
    if H.classify(a) then return true end
    if not a[x] or not a[y] or i==1 or i>=s.n-1 then return false end
    if slot.suspended then
        return V.consonant(a[x]-a[s.cf]) and H.classify(q[i-1])~=nil
    end
    if slot.strong or s.parts[y]==4 and slot.start>=(slot.bar-.5)*s.beat then return false end
    local dissonant=false
    for v,kind in pairs(s.parts) do
        if not V.consonant(a[v]-a[s.cf]) then
            local d=approach(s,q,i,v)
            if kind==4 or d and not Line.step(d) then return false end
            dissonant=true
        end
    end
    if s.interaction and s.pair=="2+3" and not dissonant and not V.consonant(a[x]-a[y]) then
        local d=approach(s,q,i,y)
        return d and Line.step(d) and true or false
    end
    return dissonant
end
return P
