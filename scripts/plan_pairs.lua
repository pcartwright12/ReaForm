local M=require("scripts.pair_cases")
local R=require("main")
local out=assert(io.open("output/pair-plans.tsv","w"))
out:write("mode\tpair\tcf\tmoving\tseed\tdirection\tcantus\n")
M.each(function(c,id)
    local function report(seed,direction,notes)
        out:write(id,"\t",seed,"\t",direction,"\t",notes,"\n")
        out:flush()
    end
    if c.mode=="phrygian" then return report("-","-","no degree two in partner scale") end
    local tried={}
    for k=0,15 do
        for _,up in ipairs({false,true}) do
            local opts={mode=c.mode,profile=c.profile,seed=3+k,ascending=up}
            local ref=R.generate("cantus",opts)
            if ref.ok then
                c.reference=ref.data.generated.properties
                local notes=M.notes(c.reference)
                if not tried[notes] then
                    tried[notes]=true
                    if M.solve(c) then
                        opts.candidate=c.reference
                        assert(R.evaluate("cantus",opts).data.evaluation.passed)
                        return report(opts.seed,up and "up" or "down",notes)
                    end
                end
            end
        end
    end
    report("-","-","unresolved")
end)
out:close()
