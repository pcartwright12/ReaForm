-- Common pitch and source handling for the optional 1989 studies.
local Line=require("reaform.rulesets.line")
local S={}
function S.source(c)
    -- The standalone presenter cycles every built-in without a graph.
    -- Graph recipes still require their one explicit incoming edge.
    local m=c.reference or require("reaform.rulesets.counterpoint.cantus").generator_strategy({
        seed=3,tonic=c.tonic,tonic_name=c.tonic_name,mode=c.mode}).properties
    local notes=Line.notes(m)
    local t=0
    for _,e in ipairs(notes) do
        assert(math.abs(e.start-t)<1e-6,"Use contiguous notes in one voice")
        t=t+e.duration
    end
    assert(math.abs(t-m.duration)<1e-6,"Unexpected silence after the melody")
    local s=Line.state(c,#notes,notes[1].duration)
    s.notes,s.duration=notes,t
    return S.scale(s)
end
function S.scale(s)
    s.degree,s.pitch={},{}
    local n=0
    for p=s.tonic,s.tonic+11 do
        if s.scale[(p-s.tonic)%12] then
            for k=-11,11 do
                s.degree[p+12*k]=n+7*k
                s.pitch[n+7*k]=p+12*k
            end
            n=n+1
        end
    end
    return s
end
function S.list(str)
    local result={}
    for token in str:gmatch("[^,%s]+") do
        result[#result+1]=assert(math.tointeger(token),"Use comma-separated integers")
    end
    return result
end
function S.answer(s,p,first,steps,kind)
    local a,b=assert(s.degree[p],"Subject outside mode"),assert(s.degree[first],"Entry outside mode")
    if kind=="strict" then return p+s.pitch[b+steps]-first end
    local d=kind=="inversion" and 2*b-a or a
    if kind=="tonal" and steps%7==4 and a%7==4 then d=d-1 end
    return s.pitch[d+steps]
end
-- A vertical slice may be a held event in one voice and an attack in another.
-- Use the sounding pitches for rules, and retain attack information for ties.
local Spell=require("reaform.rulesets.spelling")
function S.read(s,m)
    assert(math.abs(m.duration-s.duration)<1e-6,"Wrong study duration")
    local by,seq={},{}
    for v=1,s.voices do by[v]={} end
    assert(require("reaform.core.material").validate(m).ok,"Invalid material")
    local sorted={}
    for _,e in ipairs(m.events) do
        assert(e.kind=="note","Only note events belong in a study")
        sorted[#sorted+1]=e
    end
    table.sort(sorted,function(a,b) return a.start<b.start end)
    for _,e in ipairs(sorted) do
        local list=assert(by[(e.channel or 0)+1],"Unknown voice")
        local last=list[#list]
        assert(e.duration>0 and math.abs(e.start-(last and last.start+last.duration or 0))<1e-6,"Voice has gap or overlap")
        list[#list+1]=e
    end
    local nextNote={}
    for i,slot in ipairs(s.grid) do
        local row={attacks={}}
        for v,list in ipairs(by) do
            local j=nextNote[v] or 1
            local e=assert(list[j],"Missing voice")
            if e.start+e.duration<=slot.start+1e-7 then
                j=j+1
                e=assert(list[j],"Truncated voice")
            end
            nextNote[v]=j
            local stop=s.grid[i+1] and s.grid[i+1].start or s.duration
            assert(e.start<=slot.start+1e-7 and e.start+e.duration>=stop-1e-7,"Off-grid change")
            row[v]=e.pitch
            row.attacks[v]=math.abs(e.start-slot.start)<1e-7
            if not Spell.matches(slot.key or s.key,e) then s.misspelled[i]=true end
        end
        seq[i]=row
    end
    for v,list in ipairs(by) do
        local e=list[#list]
        assert(nextNote[v]==#list and math.abs(e.start+e.duration-m.duration)<1e-6,"Extra notes or overhang")
    end
    return seq
end
function S.render(s,q,c)
    local events,last={},{}
    for i,slot in ipairs(s.grid) do
        local stop=s.grid[i+1] and s.grid[i+1].start or s.duration
        for v=1,s.voices do
            local p=q[i][v]
            if last[v] and p==last[v].pitch and not (slot.attack and slot.attack[v]) then
                last[v].duration=stop-last[v].start
            else
                local e={kind="note",pitch=p,channel=v-1,start=slot.start,duration=stop-slot.start,
                    spelling=Spell.name(slot.key or s.key,p),velocity=slot.anchor and 86 or 76,id="v"..v.."n"..i}
                if not slot.anchor then e.figure=slot.style end
                events[#events+1]=e
                last[v]=e
            end
        end
    end
    return {id=c.id or "generated",key_signature=s.key.signature,duration=s.duration,events=events}
end
return S
