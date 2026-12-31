local R=require("main")
local graph=require("reaform.tests.test_parity_release").graph
local Data=require("reaform.utils.data")
local function run()
    local c={profile="salzer_schachter_1989",mode="phrygian",pair="2+4",seed=3,
        phrygian_cadence=true,fit_combined=true,joint_pair=true,cantus_voice=1,moving_voice=2}
    local ref=graph("cantus",c)
    assert(ref.events[9].pitch==58)
    c.fit_combined,c.joint_pair,c.seed=nil,nil,1
    local m=graph("combined",c,ref)
    c.reference,c.candidate=ref,m
    local function fails(opts,id)
        for _,failure in ipairs(R.evaluate("combined",opts).data.evaluation.failed_rule_ids) do
            if failure==id then return true end
        end
    end
    local old=Data.copy(c)
    old.phrygian_cadence=nil
    assert(fails(old,"combined.cadence"))
    local function change(time,pc,delta,rule)
        local bad=Data.copy(c)
        for _,e in ipairs(bad.candidate.events) do
            if e.start<=time and e.start+e.duration>time and e.pitch%12==pc then
                e.pitch=e.pitch+delta
                assert(fails(bad,rule))
                return
            end
        end
        error("Missing test note")
    end
    change(8.9,1,-2,"combined.scale")
    change(8.9,5,-4,"FS3-DBL")
    change(8.9,5,-4,"combined.cadence")
    change(9,0,12,"combined.cadence")
    c.mode="major"
    assert(not pcall(R.load_ruleset("combined").pair_feasibility,c))
    c.mode,c.tonic,c.pair,c.cantus_voice,c.moving_voice="phrygian",64,"2+2",3,1
    c.reference,c.candidate,c.fit_combined,c.joint_pair=nil,nil,true,true
    local e=graph("cantus",c)
    assert(e.events[9].pitch==62)
    c.fit_combined,c.joint_pair=nil,nil
    graph("combined",c,e)
    return {name="Phrygian paired cadences, validation and replay",count=10}
end
return {run=run}
