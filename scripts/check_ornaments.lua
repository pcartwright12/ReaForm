local R=require("main")
for _,key in ipairs({"species_3","species_5","combined"}) do
    for _,name in ipairs({"cambiata","double_neighbor","decorated_resolution"}) do
        local cadence=name=="decorated_resolution"
        if key~="species_3" or not cadence then
            local found=false
            for seed=1,8 do
                local c={reference=R.generate("cantus",{seed=seed}).data.generated.properties}
                if key=="combined" then
                    if cadence then c.texture=5 else c.ratio=4 end
                end
                if cadence then c.decorate_cadence=true else c.figure=name end
                local r=R.generate(key,c)
                if r.ok then
                    c.candidate=r.data.generated.properties
                    local n=0
                    for _,e in ipairs(c.candidate.events) do if e.figure==name then n=n+1 end end
                    assert(n>=(cadence and 3 or 4))
                    assert(R.evaluate(key,c).data.evaluation.passed)
                    print(key,name,seed,n)
                    found=true
                    break
                else print(key,name,seed,r.errors[1].details.reason) end
            end
            assert(found,name)
        end
    end
end
