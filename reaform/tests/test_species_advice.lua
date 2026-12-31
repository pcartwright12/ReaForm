local R=require("main")
local Advice=require("reaform.rulesets.counterpoint.range_advice")
local Data=require("reaform.utils.data")
local Library=require("reaform.rulesets.library")

local function run()
    local ref=R.generate("cantus",{seed=3}).data.generated.properties
    local c={reference=ref,seed=1,profile="textbook_v1",ratio=1,cantus_voice=2,moving_voice=3,low=49,high=67}
    local before=Data.copy(c)
    local result=R.generate("combined",c)
    local reason=result.errors[1].details.reason
    assert(reason:find("49 to 47 and raise Highest pitch from MIDI 67 to 69 (4 semitones)",1,true),reason)
    assert(Data.equal(c,before))
    local spec=R.load_ruleset("combined")
    for cost=0,3 do for down=0,cost do
        local trial=Data.copy(c)
        trial.low,trial.high=c.low-down,c.high+cost-down
        assert(Advice.verify(spec,trial)==false)
    end end
    local edit=Data.copy(c)
    edit.low,edit.high=47,69
    assert(Advice.verify(spec,edit))
    local count=1
    for _,options in ipairs({
        {fit_fourth="above",partner_high=71},
        {fit_combined=true,cantus_voice=1,moving_voice=2,ratio=2,partner_high=76}
    }) do
        options.seed,options.profile=1,"textbook_v1"
        local op={kind="generate",ruleset="cantus",options=options}
        local saved=Data.copy(op)
        local failed=Library.run(op)
        local label=options.fit_fourth and "Partner" or "Combined"
        local high=options.partner_high
        assert(failed.errors[1].message:find(label.." highest pitch from MIDI "..high.." to "..(high+1),1,true))
        assert(Data.equal(op,saved))
        local retry=Data.copy(op)
        retry.options.partner_high=high+1
        local cf=assert(Library.run(retry).data)
        assert(Library.run(retry,nil,cf).data.evaluation.passed)
        local partner={kind="generate",ruleset=options.fit_fourth and "species_4" or "combined",
            options={seed=1,profile=options.profile,high=high+1,cantus_voice=options.cantus_voice,
                moving_voice=options.moving_voice,ratio=options.ratio}}
        local m=assert(Library.run(partner,cf).data)
        assert(Library.run(partner,cf,m).data.evaluation.passed)
        count=count+1
    end
    -- No larger claim after an inconclusive smaller trial.
    local calls=0
    assert(Advice.search({low=0,high=125},nil,function(trial)
        calls=calls+1
        if trial.high==127 then return true end
    end)=="" and calls==1)
    assert(Advice.search({low=0,high=127},nil,function() calls=calls+1 end)=="" and calls==1)
    -- A generator returning an invalid unison is insufficient evidence.
    assert(Advice.verify(R.load_ruleset("counterpoint"),{reference=ref},
        function() return {properties=ref} end)==nil)
    local invalid=R.generate("cantus",{fit_fourth="above",partner_low=72,partner_high=71})
    assert(invalid.errors[1].details.reason:find("Invalid pitch range",1,true))
    return {name="Species range verification",count=count+4}
end
return {run=run}
