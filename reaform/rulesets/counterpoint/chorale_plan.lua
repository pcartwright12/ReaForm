-- Chapter 8. Plan the phrase goals before selecting any inner voices.
local Study=require("reaform.rulesets.counterpoint.study")
local Plan={}
local names={"I","ii","iii","IV","V","vi","vii"}
local function harmony(label,root,third,fifth,seventh)
    local h={name=label,root=root%12,third=third%12,fifth=fifth%12,
        seventh=seventh and seventh%12}
    h.pcs={[h.root]=true,[h.third]=true,[h.fifth]=true}
    if seventh then h.pcs[h.seventh]=true end
    return h
end
local function dominant(label,t)
    local v=harmony(label,t+7,t+11,t+14)
    local v7=harmony(label.."7",t+7,t+11,t+14,t+17)
    v.goal,v7.goal=t%12,t%12
    return v,v7
end
local function phrases(s,c)
    local ends=Study.list(c.phrase_ends or "")
    if #ends==0 then
        for i,e in ipairs(s.notes) do if e.fermata then ends[#ends+1]=i end end
    end
    if ends[#ends]~=s.n then ends[#ends+1]=s.n end
    local cad={}
    for token in (c.cadences or ""):gmatch("[^,%s]+") do cad[#cad+1]=token end
    assert(#cad<=#ends,"More cadences than phrases")
    if c.regions then
        local names={}
        for name in c.regions:gmatch("[^,%s]+") do names[#names+1]=name end
        assert(#names==#ends and names[#ends]=="home","Choose a key per phrase and return home")
        s.regions={}
        local first=1
        local pivots={}
        for _,i in ipairs(Study.list(c.pivots or "")) do
            assert(i>=2 and i<s.n and not pivots[i],"Choose distinct pivot positions")
            pivots[i]=true
        end
        for k,last in ipairs(ends) do
            assert(last<=s.n and last>=first+2,"Use three or more notes per phrase")
            local name=names[k]
            local target=assert(({home={0,s.mode},dominant={7,"major"},subdominant={5,s.mode},
                relative=s.mode=="minor" and {3,"major"} or {-3,"minor"}})[name],"Unknown key region")
            local t=s.notes[first].start
            local ref={id="phrase",events={},duration=s.notes[last].start+s.notes[last].duration-t}
            for j=first,last do
                local e=require("reaform.utils.data").copy(s.notes[j])
                e.start,e.fermata=e.start-t,nil
                ref.events[#ref.events+1]=e
            end
            local key=Plan.prepare({reference=ref,mode=target[2],tonic=s.tonic+target[1],
                tonic_name=name=="home" and c.tonic_name or nil,cadences=cad[k],figuration=c.figuration})
            key.region=name
            local pivot
            for j=first,last do
                if pivots[j] then
                    assert(not pivot and j>first and j<last-1,"Choose one interior pivot before each cadence")
                    pivot=j
                end
            end
            local old
            if pivot then
                local prev=s.regions[first-1] or s
                assert(prev.tonic~=key.tonic or prev.mode~=key.mode,"A pivot needs a new key")
                old=Plan.prepare({reference=ref,mode=prev.mode,tonic=prev.tonic,cadences="authentic"})
                old.region=prev.region or "home"
                local shared={}
                for _,a in ipairs(old.h) do for _,b in ipairs(key.h) do
                    if a.root==b.root and a.third==b.third and a.fifth==b.fifth
                        and not a.goal and not b.goal and (a.fifth-a.root)%12==7 then
                        shared[#shared+1]=b
                    end
                end end
                assert(#shared>0,"No common stable triad")
                key.plan[pivot-first+1]=shared
                s.pivots[pivot]=true
            end
            for j=first,last do
                local p=j-first+1
                local localKey=pivot and j<pivot and old or key
                s.plan[j],s.rootOnly[j],s.ends[j]=localKey.plan[p],localKey.rootOnly[p],localKey.ends[p]
                s.regions[j]=localKey
            end
            first=last+1
        end
        return
    end
    local start=1
    for k,stop in ipairs(ends) do
        assert(stop<=s.n and stop>=start+2,"Use ordered phrase ends with at least three notes per phrase")
        local kind=cad[k] or "auto"
        local pc=s.notes[stop].pitch%12
        local h=s.h
        if kind=="auto" then
            if h[1].pcs[pc] then
                local pen=s.notes[stop-1].pitch%12
                kind=h.v7.pcs[pen] and "authentic" or "plagal"
            elseif stop<s.n and h[5].pcs[pc] then kind="half"
            elseif stop<s.n then kind="deceptive"
            else error("Finish on a tonic chord tone or supply a cadence plan") end
        end
        local before,last
        if kind=="authentic" then before,last={h[5],h.v7},{h[1]}
        elseif kind=="half" then before,last={h[1],h[2],h[4],h[6]},{h[5]}
        elseif kind=="plagal" then before,last={h[4]},{h[1]}
        elseif kind=="deceptive" then before,last={h[5],h.v7},{h[6]}
        elseif kind=="picardy" then before,last={h[5],h.v7},{harmony("I",s.tonic,s.tonic+4,s.tonic+7)}
        elseif kind=="dominant" or kind=="relative" then
            local root=kind=="dominant" and s.tonic+7 or s.tonic+(s.mode=="minor" and 3 or 9)
            local third=kind=="relative" and s.mode=="major" and 3 or 4
            before={dominant(kind=="dominant" and "V/V" or "V/rel",root)}
            last={harmony(kind,root,root+third,root+7)}
        else error("Unknown cadence "..kind) end
        -- Spell local leading tones by destination, and retain the tonic's
        -- third letter when raising the final third in minor.
        for _,harmony in ipairs(before) do
            if harmony.goal then
                s.key.letters[harmony.third]=(s.key.letters[harmony.goal]-2)%7+1
            end
        end
        if kind=="picardy" and s.mode=="minor" then
            s.key.letters[(s.tonic+4)%12]=s.key.letters[(s.tonic+3)%12]
        end
        s.plan[stop-1],s.plan[stop]=before,last
        s.rootOnly[stop],s.rootOnly[stop-1]=true,kind~="half"
        s.ends[stop]=kind
        start=stop+1
    end
end
function Plan.prepare(c)
    local s=Study.source(c)
    assert(s.mode=="major" or s.mode=="minor","Choose major or minor for a tonal chorale")
    s.figure=c.figuration or "flow"
    assert(({plain=true,flow=true,suspensions=true})[s.figure],"Choose plain, flow or suspensions")
    s.voices,s.h,s.plan,s.rootOnly,s.ends,s.rows,s.lookup=4,{},{},{},{},{},{}
    for d=1,7 do
        local r=s.pitch[d-1]
        local third=s.pitch[d+1]
        local fifth=s.pitch[d+3]
        local label=third-r==3 and names[d]:lower() or names[d]:upper()
        s.h[d]=harmony(label,r,third,fifth)
        s.h[d].degree=d
    end
    s.h[5],s.h.v7=dominant("V",s.tonic)
    s.h[5].degree,s.h.v7.degree=5,5
    for i,e in ipairs(s.notes) do
        assert(e.pitch>=57 and e.pitch<=81,"Soprano outside MIDI 57–81 at note "..i)
        s.grid[i]={bar=i,start=e.start}
        s.plan[i]={s.h[1],s.h[2],s.h[3],s.h[4],s.h[5],s.h[6],s.h[7],s.h.v7}
    end
    if s.h[1].pcs[s.notes[1].pitch%12] then s.plan[1]={s.h[1]}; s.rootOnly[1]=true end
    s.pivots,s.sustain,s.applied={},{},{}
    assert(not c.pivots or c.regions,"Pivots require phrase keys")
    phrases(s,c)
    for _,i in ipairs(Study.list(c.applied or "")) do
        assert(i>1 and i<s.n-1 and not s.ends[i-1] and not s.ends[i] and not s.ends[i+1]
            and not s.pivots[i] and not s.pivots[i+1] and not s.applied[i-1] and not s.applied[i+1],
            "Place V/V inside a phrase before a free dominant")
        local localKey=s.regions and s.regions[i] or s
        local h=localKey.h
        local valid=false
        for _,a in ipairs(s.plan[i+1]) do if a==h[5] then valid=true end end
        assert(valid,"Applied dominant conflicts with cadence")
        local v,v7=dominant("V/V",localKey.tonic+7)
        localKey.key.letters[v.third]=(localKey.key.letters[v.goal]-2)%7+1
        s.plan[i],s.plan[i+1],s.applied[i]={v,v7},{h[5]},true
    end
    for _,i in ipairs(Study.list(c.sustain or "")) do
        assert(i>1 and i<s.n and not s.ends[i-1] and not s.ends[i] and not s.ends[i+1]
            and not s.pivots[i] and not s.applied[i] and not s.applied[i-1],"Continue harmony inside a phrase")
        s.sustain[i]=true
    end
    return s
end
local function key(a) return table.concat(a,",") end
local ranges={{36,60},{45,67},{50,74}}
local function enumerate(s,i)
    local rows,lookup={},{}
    local soprano=s.notes[i].pitch
    for _,h in ipairs(s.plan[i]) do
        local a={[4]=soprano}
        local function insert(v)
            if v==0 then
                local pcs={}
                for _,p in ipairs(a) do pcs[p%12]=(pcs[p%12] or 0)+1 end
                if not pcs[h.root] or not pcs[h.third] or h.seventh and pcs[h.seventh]~=1 then return end
                if not pcs[h.fifth] and not (h.seventh or s.ends[i] and pcs[h.root]==3) then return end
                if (pcs[((s.regions and s.regions[i] or s).tonic+11)%12] or 0)>1 or h.goal and pcs[h.third]>1 then return end
                local bass=a[1]%12
                if bass~=h.root and (s.rootOnly[i] or bass~=h.third) then return end
                if (h.fifth-h.root)%12==6 and bass~=h.third then return end
                local id=key(a)
                if not lookup[id] then
                    local row={table.unpack(a)}
                    rows[#rows+1]=row
                    lookup[id]=h
                end
                return
            end
            local nextPitch=a[v+1]
            for p=math.max(ranges[v][1],nextPitch-(v==1 and 19 or 12)),math.min(ranges[v][2],nextPitch-1) do
                if h.pcs[p%12] then a[v]=p; insert(v-1) end
            end
        end
        if h.pcs[soprano%12] then insert(3) end
    end
    s.rows[i],s.lookup[i]=rows,lookup
end
function Plan.get(s,i,a)
    if not s.rows[i] then enumerate(s,i) end
    return s.lookup[i][key(a)]
end
function Plan.domain(s,q,i)
    if not s.rows[i] then enumerate(s,i) end
    assert(#s.rows[i]>0,"No voicing at soprano note "..i..". Check the phrase cadence and register.")
    return s.rows[i]
end
return Plan
