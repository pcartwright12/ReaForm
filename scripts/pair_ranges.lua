local cases=require("scripts.pair_cases")
local path="output/pair-ranges.tsv"
local file=assert(io.open(path,"w"))
file:write("mode\tpair\tcf\tmoving\tminimum\tlow\thigh\n")
cases.each(function(c,id)
    local function record(cost,lo,hi)
        file:write(id,"\t",cost,"\t",lo or "-","\t",hi or "-","\n")
        file:flush()
    end
    if c.mode=="phrygian" then return record("cadence") end
    -- Only a new in-mode pitch can change the domain.
    local scale=require("reaform.rulesets.line").state(c,10,1).scale
    local function legal(p) return scale[p%12] or p%12==11 end
    for cost=1,12 do
        for down=0,cost do
            local up=cost-down
            if (down==0 or c.cantus_voice~=1 and legal(41-down))
                and (up==0 or c.cantus_voice~=3 and legal(79+up)) then
                c.low,c.high=41-down,79+up
                if cases.solve(c) then return record(cost,c.low,c.high) end
            end
        end
    end
    record("over12")
end)
file:close()
