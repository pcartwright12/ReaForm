local R=require("main")
local index=require("reaform.rulesets.counterpoint.history_index")
local profile="salzer_schachter_1989"
local function generate(key,c)
    c.profile=profile
    local r=R.generate(key,c)
    assert(r.ok,key.." failed to generate")
    c.candidate=r.data.generated.properties
    assert(R.evaluate(key,c).data.evaluation.passed,key.." failed evaluation")
    return c.candidate
end
return function(play)
    for i in ipairs(index) do play(string.format("10-%02d",i),generate("historical",{example=i,seed=1})) end
    local ref=generate("cantus",{seed=3})
    play("imitation",generate("imitation",{reference=ref,seed=1}))
    local plan={reference=ref,seed=1,elaboration="neighbor,unfold,suspension,auto,chromatic,auto,auto,auto,auto"}
    local foreground=generate("prolonged",plan)
    play("reduction",R.load_ruleset("prolonged").reduce(plan,foreground))
    play("foreground",foreground)
    play("chorale",generate("harmonize",{reference=ref,seed=1,phrase_ends="4",cadences="half,authentic"}))
    for _,texture in ipairs({4,5}) do
        local opts={seed=1,fit_combined=true,texture=texture,cantus_voice=texture==4 and 3 or 2,
            moving_voice=texture==4 and 2 or 3,decorate_cadence=texture==5}
        local line=generate("cantus",opts)
        opts.reference,opts.fit_combined,opts.candidate=line,nil,nil
        play("species-"..texture,generate("combined",opts))
    end
    for j,row in ipairs({{"major",60,1},{"major",60,4},{"major",65,2},{"minor",62,1},{"dorian",60,3}}) do
        local c={mode=row[1],tonic=row[2],seed=row[3],fit_combined=true,cantus_voice=3,moving_voice=1,ratio=2}
        local line=generate("cantus",c)
        c.seed,c.reference,c.fit_combined,c.candidate=1,line,nil,nil
        play("range-"..j,generate("combined",c))
    end
end
