local Line=require("reaform.rulesets.line")
local V=require("reaform.rulesets.counterpoint.voice")
local Search=require("reaform.rulesets.compile")
local Figures=require("reaform.rulesets.counterpoint.figures")
local names={ [2]="Second species",[3]="Third species",[4]="Fourth species",[5]="Fifth species",[31]="Three against one" }
local ids={[2]="SS2-VERT",[3]="TS2-DIS",[4]="FO2-SUS",[5]="FI2-DIS",[31]="T31-DIS"}

local prepare=require("reaform.rulesets.counterpoint.grid")
return function(kind)
    local rules=V.rules()
    -- Hidden perfects in the embellished surface are advisory. The structural
    -- framework still rejects parallel perfects independently.
    for _,rule in ipairs(rules) do
        if rule.id=="FS2-MOTION" then rule.level="warning" end
        -- In syncopation one voice is stationary at each change. Compare the
        -- accented framework separately and report parallel preparations.
        if kind==4 and rule.id=="FS2-PERF" then rule.level="warning" end
        -- A weak-beat entry follows a rest, unlike a first-species downbeat.
        -- Consonance is mandatory, the conventional perfect opening preferred.
        if kind==4 and rule.id=="FS2-OPEN" then rule.level="preference" end
    end
    local function add(...) rules[#rules+1]=Line.rule(...) end
    if kind==5 then
        add("ornament.rhythm","Vary the rhythm after two identical bars",Figures.varied,"warning")
    end
    local function consonances(s,q)
        return function(j) return V.consonant(V.interval(s,q,j)) end
    end
    if kind==3 or kind==5 then
        add("ornament.figure","Complete the chosen figure in its assigned bar",function(s,q,i)
            return Figures.required(s,q,i,consonances(s,q))
        end)
    end
    add(ids[kind],"Prepare dissonances and resolve them by step",function(s,q,i)
        local slot,prev=s.grid[i],s.grid[i-1]
        if s.edition then
            if kind==4 and i==1 and not (V.interval(s,q,i)==12 or V.interval(s,q,i)==(s.sign==1 and 7 or 0)) then return false end
            if kind==5 and not Figures.eighth(s,q,i) then return false end
        end
        if kind==3 or kind==5 then
            local valid=Figures.exception(s,q,i,consonances(s,q))
            if valid~=nil then return valid~=false end
            if slot.decoration then
                if not Figures.decorate(s,q,i,consonances(s,q)) then return false end
                if slot.decoration==1 then
                    return V.suspension(q[i-1],q[i],s.ref[slot.bar])~=nil
                end
                return true
            end
        end
        if prev and prev.held then
            local d=q[i-1]-s.ref[prev.bar+1]
            if not V.consonant(d) and (d*s.sign<=0 or not V.suspension(q[i-1],q[i],s.ref[prev.bar+1])) then return false end
        end
        if prev and not V.consonant(V.interval(s,q,i-1)) then
            if i<3 then return false end
            local into,out=q[i-1]-q[i-2],q[i]-q[i-1]
            if not Line.step(out) or not V.consonant(V.interval(s,q,i)) then return false end
            local neighbor=kind==3 or kind==31 and s.neighbors or kind==5 and prev.duration<s.beat/2
            if into*out<0 and not (neighbor and q[i]==q[i-2]) then return false end
        end
        if V.consonant(V.interval(s,q,i)) then return true end
        if kind==4 and s.edition and i>1 and i<s.n-1 and not slot.held and not slot.strong then
            -- The untied half before an interruption can pass by step (p.86).
            -- It cannot replace the required resolution of a dissonant tie.
            return s.grid[i+1].strong and V.consonant(q[i-1]-s.ref[slot.bar]) and Line.step(q[i]-q[i-1])
        end
        return i>1 and i<s.n and kind~=4 and not slot.strong and not slot.held
            and not prev.held and Line.step(q[i]-q[i-1])
    end)
    add("structural.motion","Avoid parallel perfects between structural positions",function(s,q,i)
        local slot=s.grid[i]
        if not (slot.strong or slot.held) or slot.bar==1 then return true end
        for j=i-1,1,-1 do
            local prior=s.grid[j]
            if prior.strong or prior.held then
                local bar=prior.bar+(prior.held and 1 or 0)
                local from,to=s.ref[bar],s.ref[slot.bar+(slot.held and 1 or 0)]
                if V.parallel(from,q[j],to,q[i]) then return false end
                local arrival=math.abs(to-q[i])%12
                if (kind==2 or kind==31 and s.textbook or kind==4 and s.edition and not slot.held and i<s.n) and (arrival==0 or arrival==7) then return (to-from)*(q[i]-q[j])<=0 end
                return true
            end
        end
        return true
    end)
    add("held.order","Held notes remain on their side of the moving reference",function(s,q,i)
        local slot=s.grid[i]
        return not slot.held or (q[i]-s.ref[slot.bar+1])*s.sign>=0
    end)
    if kind==4 or kind==5 then
        add("FO2-MEL","Prefer a predominantly stepwise reduced line",function(s,q,i)
            if i~=s.n then return true end
            local steps=0
            for j=2,i do if Line.step(q[j]-q[j-1]) then steps=steps+1 end end
            return steps*2>i-1
        end,"warning")
        add("FO2-PAIR","Check the untied approach to the final perfect interval",function(s,q,i)
            return i~=s.n or (q[i]-q[i-1])*(s.ref[s.base]-s.ref[s.base-1])<=0
        end)
        add("FO2-CAD","Sound the leading tone before the last tonic",function(s,q,i)
            return i~=s.n-1 or (q[i]-s.tonic)%12==11
        end)
        add("suspension","Favor a prepared accented dissonance",function(s,q,i)
            local slot=s.grid[i]
            return not slot.held or not V.consonant(q[i]-s.ref[slot.bar+1])
        end,"preference",1)
    end
    local spec=Search.compile({shape="line",id="counterpoint.species_"..kind,name=names[kind],
        domain_name="counterpoint",
        locate=require("reaform.rulesets.counterpoint.location"),
        path="reaform.rulesets.counterpoint.species_"..kind,rules=rules,
        prepare=function(c)
            local s=prepare(c,kind)
            s.textbook=s.edition or c.profile=="textbook_v1"
            s.neighbors=c.neighbors==true
            s.track_steps=(((c.rules or {})["FO2-MEL"] or {}).level=="error")
            return s
        end,
        -- The next transition reads two local pitches and the last structural pitch.
        prefix_key=function(s,q,i)
            local anchor=0
            for j=i-1,1,-1 do
                if s.grid[j].strong or s.grid[j].held then anchor=q[j]; break end
            end
            local steps=0
            if s.track_steps then
                for j=2,i-1 do if Line.step(q[j]-q[j-1]) then steps=steps+1 end end
            end
            return table.concat({i,q[i-1] or -1,q[i-2] or -1,q[i-3] or -1,anchor,steps},":")
        end,
        domain=Line.domain,read=Line.read,render=function(s,q,c)
            local m=Line.render(s,q,c)
            return Figures.label(s,q,m,consonances(s,q))
        end})
    return require("reaform.rulesets.counterpoint.range_advice").attach(spec)
end
