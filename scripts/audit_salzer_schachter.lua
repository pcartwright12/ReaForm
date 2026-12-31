-- Diagnostic comparisons only. No recipe edits or runtime policy overrides.
local R=require("main")
local Grid=require("reaform.rulesets.counterpoint.grid")
local Figures=require("reaform.rulesets.counterpoint.figures")
local Data=require("reaform.utils.data")
local function sonority(m,t)
    local pitches={}
    for _,e in ipairs(m.events) do
        if e.kind=="note" and e.start<=t and t<e.start+e.duration then
            pitches[e.pitch%12]=true
        end
    end
    local count=0
    for _ in pairs(pitches) do count=count+1 end
    return count
end
local function generated(key,c)
    local r=R.generate(key,c)
    if not r.ok then return nil,r.errors[1].details.reason end
    local m=r.data.generated.properties
    local check=Data.copy(c)
    check.candidate=m
    assert(R.evaluate(key,check).data.evaluation.passed)
    return m
end

-- Compare a descending approach in both profiles, keeping every other
-- parameter and the actual generated material identical for evaluation.
for _,row in ipairs({{"major",60,1},{"major",60,4},{"major",65,2},{"minor",62,1},{"dorian",60,3}}) do
    local mode,tonic,seed=table.unpack(row)
    local c={mode=mode,tonic=tonic,seed=seed,fit_combined=true,ascending=false,
        cantus_voice=3,moving_voice=1,ratio=2}
    local ref,reason=generated("cantus",c)
    if ref then
        local opts={reference=ref,seed=1,mode=mode,tonic=tonic,cantus_voice=3,moving_voice=1,ratio=2}
        local study=assert(generated("combined",opts))
        opts.profile,opts.candidate="textbook_v1",study
        local verdict=R.evaluate("combined",opts).data.evaluation
        local failures={}
        for _,d in ipairs(verdict.metadata.diagnostics) do
            if d.detail.level=="error" and #d.detail.positions>0 then
                failures[#failures+1]=d.id.."@"..table.concat(d.detail.positions,",")
            end
        end
        print("p55",mode,tonic,seed,"legacy passed","v1 passed",verdict.passed,table.concat(failures," "))
        local t=study.duration-2
        print("penultimate bar, distinct pitch classes",sonority(study,t),sonority(study,t+.5))
    else
        print("p55",mode,tonic,seed,"no legacy witness",reason)
    end
end

local ref=assert(generated("cantus",{seed=3}))
local c={reference=ref,profile="textbook_v1",seed=1,pickup=true}
for _,kind in ipairs({2,3,31}) do
    print("pp51,71,77",kind,"first attack",Grid(c,kind).grid[1].start)
end
local s=Grid(c,3)
s.figure,s.figure_bar="cambiata",1
local function consonant(i) return i~=2 end
for _,dir in ipairs({-1,1}) do
    print("p63","step direction",dir,"figure onset accepted",
        Figures.required(s,{60,60+dir},2,consonant))
end
local count=0
for _,slot in ipairs(Grid(c,4).grid) do
    if slot.strong and slot.bar<#ref.events then count=count+1 end
end
print("p86","pre-final downbeat attacks",count)
c.pickup=nil
local m=assert(generated("species_5",c))
for bar=2,#ref.events-3 do
    local rhythm={}
    for _,e in ipairs(m.events) do
        if e.kind=="note" and math.floor(e.start)==bar-1 then rhythm[#rhythm+1]=e.duration end
    end
    if rhythm[1]==.25 and rhythm[2]==.25 and rhythm[3]==.5 then
        print("p103","v1 accepted two quarters then an untied half in bar",bar)
    end
end
