local R=require("main")
local combined=R.load_ruleset("combined")
local M={}
function M.each(fn)
    local n=0
    for line in io.lines("output/pair-proof.tsv") do
        local mode,pair,cf,mv,_,result=line:match("^(%S+)%s+(%S+)%s+(%d)%s+(%d)%s+(%S+)%s+(%S+)")
        if mode and result~="pass" then
            local c={mode=mode,pair=pair,cantus_voice=tonumber(cf),moving_voice=tonumber(mv),
                seed=1,profile="salzer_schachter_1989",interaction=true}
            local ref=R.generate("cantus",{mode=mode,seed=3,profile=c.profile}).data.generated.properties
            assert(M.notes(ref)==line:match("([^%s]+)$"))
            c.reference=ref
            fn(c,table.concat({mode,pair,cf,mv},"\t"))
            n=n+1
        end
    end
    assert(n==101)
end
function M.notes(m)
    local a={}
    for _,e in ipairs(m.events) do a[#a+1]=e.pitch end
    return table.concat(a,",")
end
function M.solve(c)
    local m,stats=combined.pair_feasibility(c)
    if m then
        local trial=require("reaform.utils.data").copy(c)
        trial.candidate=m
        assert(R.evaluate("combined",trial).data.evaluation.passed)
    end
    return m,stats
end
return M
