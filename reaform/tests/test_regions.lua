local R=require("main")
local L=require("reaform.rulesets.line")
local function run()
    local notes={60,62,64,65,64,62,60, 62,69,71,72,71,69,67,
        65,67,69,70,69,67,65, 64,65,67,69,67,65,64,62,60}
    local ref=L.render(L.state({},#notes,1),notes,{})
    local c={seed=1,reference=ref,phrase_ends="7,14,21",regions="home,dominant,subdominant,home",
        cadences="authentic,authentic,authentic,authentic"}
    local r=R.generate("harmonize",c)
    assert(r.ok,not r.ok and r.errors[1].details.reason)
    c.candidate=r.data.generated.properties
    local result=R.evaluate("harmonize",c)
    assert(result.ok,not result.ok and (result.errors[1].details.reason or result.errors[1].message))
    assert(result.data.evaluation.passed)
    local top,ends={},{}
    local sharp,flat=false,false
    for _,e in ipairs(c.candidate.events) do
        if e.channel==3 then
            assert(e.pitch==notes[e.start+1] and e.duration==1)
            top[#top+1]=e.pitch
            if e.fermata then ends[#ends+1]=e.region end
        end
        if e.start>=7 and e.start<14 and e.spelling:match("^F#") then sharp=true end
        if e.start>=14 and e.start<21 and e.spelling:match("^Bb") then flat=true end
    end
    assert(sharp and flat and #top==30 and table.concat(ends,",")==c.regions)
    c.regions="home,dominant"
    assert(not R.generate("harmonize",c).ok)
    return {name="Four-phrase local key plan",count=4}
end
return {run=run}
