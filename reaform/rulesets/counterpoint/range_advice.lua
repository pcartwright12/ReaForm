-- Counterpoint-only trial generation. Internal partner checks bypass this
-- decorator so a failed probe cannot recursively launch more suggestions.
local Data=require("reaform.utils.data")
local Advice={}
local raw=setmetatable({},{__mode="k"})

function Advice.generate(spec,c)
    return (raw[spec] or spec.generator_strategy)(c)
end

local function empty(reason)
    return tostring(reason):find("No solution for these inputs and constraints",1,true)~=nil
end

-- Three results: a verified material, false for exhausted candidates, nil for
-- an inconclusive search. A timeout can never establish a minimum.
function Advice.verify(spec,c,generate)
    local ok,value=pcall(generate or raw[spec] or spec.generator_strategy,c)
    if not ok then
        if empty(value) then return false end
        return nil
    end
    local check=Data.copy(c)
    check.candidate=value.properties
    local result=require("reaform.rulesets.compile").evaluate(spec,check)
    if result.ok and result.data.evaluation.passed then return value.properties end
end

local function message(kind,low,high,down,up)
    local prefix=kind=="combined" and "Combined " or kind=="fourth" and "Partner " or ""
    local changes={}
    if down>0 then
        local label=prefix=="" and "Lowest pitch" or prefix.."lowest pitch"
        changes[#changes+1]=string.format("lower %s from MIDI %d to %d",label,low,low-down)
    end
    if up>0 then
        local label=prefix=="" and "Highest pitch" or prefix.."highest pitch"
        changes[#changes+1]=string.format("raise %s from MIDI %d to %d",label,high,high+up)
    end
    local cost=down+up
    local suffix=down==0 and " Keep the lower limit at "..low.."." or
        up==0 and " Keep the upper limit at "..high.."." or ""
    if kind then
        local name=kind=="fourth" and "Fourth species" or "Combined species"
        suffix=suffix.." Use the same limits on the "..name.." card."
    end
    return string.format(" The smallest adjustment is to %s (%d semitone%s).%s No settings changed.",
        table.concat(changes," and "),cost,cost==1 and "" or "s",suffix)
end

-- Search in increasing total semitones. Prefer changing one endpoint on a
-- tie. No larger total can be suggested after an unresolved smaller one.
function Advice.search(c,kind,probe,limits)
    local tonic=c.tonic or 60
    local lk,hk=kind and "partner_low" or "low",kind and "partner_high" or "high"
    local low=c[lk] or math.max(0,tonic-19)
    local high=c[hk] or math.min(127,tonic+19)
    local downMax=math.min(low,12)
    local upMax=math.min(127-high,12)
    if limits then
        downMax=math.min(downMax,math.max(0,low-limits[1]))
        upMax=math.min(upMax,math.max(0,limits[2]-high))
    end
    for total=1,math.min(12,downMax+upMax) do
        local uncertain=false
        for j=0,total do
            local down=j==0 and total or j-1
            local up=total-down
            if down<=downMax and up<=upMax then
                local trial=Data.copy(c)
                trial[lk],trial[hk]=low-down,high+up
                local ok,answer=pcall(probe,trial)
                if ok and answer then return message(kind,low,high,down,up) end
                if not ok or answer==nil then uncertain=true end
            end
        end
        if uncertain then break end
    end
    return ""
end

local function fixed(spec,c,combined)
    local ref=c.reference or require("reaform.rulesets.counterpoint.cantus").generator_strategy({seed=3}).properties
    local lo,hi=127,0
    for _,e in ipairs(ref.events) do
        if e.kind=="note" then lo=math.min(lo,e.pitch); hi=math.max(hi,e.pitch) end
    end
    local function hard(id) return (((c.rules or {})[id] or {}).level or "error")=="error" end
    local limits={0,127}
    if combined then
        if c.cantus_voice==3 then limits[2]=hi end
        if c.cantus_voice==1 and not c.cross_bar then limits[1]=lo end
    else
        if hard("VOICE-CROSS-1") then
            if c.below then limits[2]=hi else limits[1]=lo end
        end
        if hard("FS2-REG") then
            limits[1]=math.max(limits[1],lo-19)
            limits[2]=math.min(limits[2],hi+19)
        end
    end
    return Advice.search(c,nil,function(trial)
        return Advice.verify(spec,trial)
    end,limits)
end

function Advice.attach(spec,combined)
    local generate=spec.generator_strategy
    raw[spec]=generate
    spec.generator_strategy=function(c)
        local ok,value=pcall(generate,c)
        if ok then return value end
        if empty(value) then
            local hint=fixed(spec,c,combined)
            if hint~="" then error(tostring(value).."."..hint,0) end
        end
        error(value,0)
    end
    return spec
end
return Advice
