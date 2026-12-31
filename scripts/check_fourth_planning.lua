local R=require("main")
for _,mode in ipairs({"major","minor","dorian"}) do
    for _,side in ipairs({"above","below"}) do
        local solved,distinct,seen=0,0,{}
        local failures={}
        local start=os.clock()
        for seed=1,tonumber(arg[1]) or 32 do
            local c={seed=seed,mode=mode,fit_fourth=side}
            local cf=R.generate("cantus",c)
            if cf.ok then
                local ref=cf.data.generated.properties
                local key=require("reaform.utils.data").fingerprint(ref)
                if not seen[key] then distinct=distinct+1; seen[key]=true end
                local params={reference=ref,mode=mode,below=side=="below",seed=seed}
                local cp=R.generate("species_4",params)
                assert(cp.ok)
                params.candidate=cp.data.generated.properties
                assert(R.evaluate("species_4",params).data.evaluation.passed)
                solved=solved+1
            else failures[#failures+1]=seed end
        end
        print(mode,side,solved,distinct,math.floor(1000*(os.clock()-start)),table.concat(failures,","))
    end
end
