local R=require("main")
local library=require("reaform.rulesets.library")
for _,spec in ipairs(library) do
    local success,unique,seen,reason=0,0,{}
    local exhausted,alternate=0,0
    local start=os.clock()
    for seed=1,tonumber(arg[1]) or 8 do
        local c={seed=seed}
        if arg[3]=="textbook_v1" then c.profile=arg[3] end
        if spec.reference then c.reference=R.generate("cantus",{seed=seed}).data.generated.properties end
        local result=R.generate(spec.key,c)
        if arg[2]=="verbose" then
            local pitches={}
            if result.ok then
                for _,e in ipairs(result.data.generated.properties.events) do pitches[#pitches+1]=e.pitch end
            end
            print(seed,table.concat(pitches,","),result.ok and "" or (result.errors[1].details or {}).reason)
        end
        if result.ok then
            c.candidate=result.data.generated.properties
            local e=R.evaluate(spec.key,c)
            assert(e.ok and e.data.evaluation.passed,spec.key.." failed at seed "..seed)
            local fingerprint=require("reaform.utils.data").fingerprint(c.candidate)
            if not seen[fingerprint] then unique=unique+1; seen[fingerprint]=true end
            success=success+1
        else
            if arg[2]=="failures" then print(spec.key,seed) end
            local err=result.errors[1]
            if ((err.details or {}).reason or ""):find("budget") then exhausted=exhausted+1 end
            if spec.reference and spec.key~="combined" then
                c.below=true
                local lower=R.generate(spec.key,c)
                if lower.ok then
                    c.candidate=lower.data.generated.properties
                    assert(R.evaluate(spec.key,c).data.evaluation.passed)
                    alternate=alternate+1
                end
            end
            reason=reason or (err.details or {}).reason or err.message
        end
    end
    print(spec.key,success,unique,"budget",exhausted,"below",alternate,"ms",math.floor((os.clock()-start)*1000),reason or "")
end
