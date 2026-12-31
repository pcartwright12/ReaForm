local R=require("main")
local out=assert(io.open("output/pair-matrix-current.tsv","w"))
local total,pass=0,0
for _,mode in ipairs({"major","minor","dorian","phrygian","lydian","mixolydian"}) do
    local r=R.generate("cantus",{mode=mode,seed=3,profile="salzer_schachter_1989"})
    for _,pair in ipairs({"2+2","2+3","2+4","3+4","5+5"}) do
        for cf=1,3 do for mv=1,3 do if cf~=mv then
            local c={mode=mode,profile="salzer_schachter_1989",pair=pair,seed=1,interaction=true,
                cantus_voice=cf,moving_voice=mv,reference=r.ok and r.data.generated.properties}
            local result=r.ok and R.generate("combined",c) or r
            local status="pass"
            if result.ok then
                c.candidate=result.data.generated.properties
                assert(R.evaluate("combined",c).data.evaluation.passed)
                pass=pass+1
            else
                local reason=tostring((result.errors[1].details or {}).reason or result.errors[1].message)
                status=not r.ok and "reference unavailable" or reason:find("budget") and "budget" or reason
            end
            total=total+1
            out:write(table.concat({mode,pair,cf,mv,status},"\t"),"\n")
            out:flush()
        end end end
    end
end
out:close()
print(pass,total)
