local R=require("main")
local graph=require("reaform.tests.test_parity_release").graph
local Data=require("reaform.utils.data")
local function run()
    local profile="salzer_schachter_1989"
    local c={profile=profile,mode="major",pair="2+4",cantus_voice=1,moving_voice=2,
        fit_combined=true,joint_pair=true,seed=3,interaction=true}
    local original=Data.copy(c)
    local ref=graph("cantus",c)
    assert(Data.equal(c,original) and #ref.events==10)
    c.fit_combined,c.joint_pair,c.seed=nil,nil,1
    local m=graph("combined",c,ref)
    assert(m.duration==ref.duration)
    c.mode="phrygian"
    assert(not R.load_ruleset("cantus").plan_pair(c))
    c.mode,c.cantus_voice,c.moving_voice,c.break_bar="lydian",2,3,3
    local line=R.generate("cantus",{seed=3,profile=profile,mode="lydian"}).data.generated.properties
    local alt=graph("combined",c,line)
    local seen={}
    for _,e in ipairs(alt.events) do
        if e.channel==0 then seen[e.start]=e.duration end
    end
    assert(seen[1.5]==.5 and seen[2]==.5 and seen[2.5]==1)
    c.reference,c.break_bar=line,nil
    assert(not R.load_ruleset("combined").pair_feasibility(c))
    c.mode,c.pair,c.cantus_voice,c.moving_voice="major","3+4",3,1
    c.reference=R.generate("cantus",{profile=profile,seed=3}).data.generated.properties
    local spec=R.load_ruleset("combined")
    assert(not spec.pair_feasibility(c))
    c.low=40
    assert(spec.pair_feasibility(c))
    c.low,c.break_bar=nil,8
    assert(spec.pair_feasibility(c))
    c.break_bar,c.cantus_voice,c.moving_voice=nil,2,3
    for _,row in ipairs({{"2+2","lead_rest"},{"2+3","answer_rest"},{"5+5","reverse"},
            {"5+5","sparse"},{"5+5","mirror"}}) do
        c.pair,c.pair_rhythm=row[1],row[2]
        local take=assert(spec.pair_feasibility(c),row[2])
        local trial=Data.copy(c)
        trial.candidate=take
        assert(R.evaluate("combined",trial).data.evaluation.passed)
    end
    return {name="Joint plans, ranges and Chapter 9 rhythms",count=13}
end
return {run=run}
