local R=require("main")
local graph=require("reaform.tests.test_parity_release").graph
local function run()
    local c={cycle="variations",profile="salzer_schachter_1989",seed=4}
    local m=graph("historical",c)
    local bass,turns,resolutions={},{0,0,0},0
    for _,e in ipairs(m.events) do
        if e.channel==0 then bass[#bass+1]=e.pitch end
        if e.figure=="turn" then turns[e.channel+1]=turns[e.channel+1]+1 end
        if e.figure=="resolution" then resolutions=resolutions+1 end
    end
    assert(m.duration==53 and #bass==49 and resolutions==4 and turns[2]>0 and turns[3]>0)
    for i=9,48 do assert(bass[i]==bass[i-8]) end
    c.candidate=m
    for _,e in ipairs(m.events) do
        if e.figure=="resolution" then e.pitch=e.pitch+2; break end
    end
    assert(not R.evaluate("historical",c).data.evaluation.passed)
    return {name="Six ground variations",count=3}
end
return {run=run}
