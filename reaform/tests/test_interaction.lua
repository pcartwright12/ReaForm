local R=require("main")
local P=require("reaform.rulesets.counterpoint.paired")
local function run()
    local c={seed=1,delays="4,2",continuation=4}
    c.candidate=assert(R.generate("imitation",c).data).generated.properties
    assert(c.candidate.duration==16 and R.evaluate("imitation",c).data.evaluation.passed)
    local last={0,4,6}
    for _,e in ipairs(c.candidate.events) do
        local v=e.channel+1
        assert(last[v]==e.start)
        last[v]=e.start+e.duration
    end
    for _,t in ipairs(last) do assert(t==16) end
    assert(not R.generate("imitation",{delays="4",seed=1}).ok)
    local s={pair="2+3",interaction=true,parts={[2]=2,[3]=3},cf=1,moving=2,support=3,n=9,
        grid={{lengths={1,.5,.25},strong=true},{lengths={[3]=.25}},
        {lengths={[2]=.5,[3]=.25}},{lengths={[3]=.25}}}}
    -- Held C, E moving to G, upper C-D-E. The accented D must continue.
    local q={{48,52,55},{48,52,60},{48,55,62},{48,55,64}}
    assert(P.valid(s,q,3) and P.valid(s,q,4))
    q[4][3]=60
    assert(not P.valid(s,q,4))
    s.pair="2+2"
    s.parts[3]=2
    s.grid[3].lengths[3]=.5
    q[3][3]=64
    assert(P.valid(s,q,3))
    q[3][3]=60
    assert(not P.valid(s,q,3))
    return {name="Combined interaction and staggered overlap",count=6}
end
return {run=run}
