local R=require("main")
local spec=R.load_ruleset("combined")
local function run(label,c)
    local row={label}
    for _,data in ipairs({1,2,3,4,5,6}) do
        c.ratio=data<=4 and data or nil
        c.texture=data>4 and data-1 or nil
        local r=R.generate(spec,c)
        if r.ok then
            c.candidate=r.data.generated.properties
            local e=R.evaluate(spec,c)
            assert(e.ok and e.data.evaluation.passed)
            c.candidate=nil
            row[#row+1]="ok"
        else
            local reason=r.errors[1].details.reason
            assert(reason:find("No solution") or reason:find("budget"),reason)
            row[#row+1]=reason:match("position (%d+)") or "none"
        end
    end
    print(table.concat(row," "))
end
if arg[1]=="planned" then
    for cf=1,3 do for mv=1,3 do if cf~=mv then
        local row={cf.."/"..mv}
        for kind=1,6 do
            local c={cantus_voice=cf,moving_voice=mv,seed=1,fit_combined=true}
            if kind<5 then c.ratio=kind else c.texture=kind-1 end
            local r=R.generate("cantus",c)
            assert(r.ok,r.errors[1] and r.errors[1].details.reason)
            c.reference=r.data.generated.properties
            c.fit_combined=nil
            local result=R.generate(spec,c)
            assert(result.ok)
            c.candidate=result.data.generated.properties
            assert(R.evaluate(spec,c).data.evaluation.passed)
            row[#row+1]="ok"
        end
        print(table.concat(row," "))
    end end end
elseif arg[1]=="coverage" then
    for cf=1,3 do for mv=1,3 do if cf~=mv then
        local row={cf.."/"..mv}
        for kind=1,6 do
            local found="-"
            for seed=1,tonumber(arg[2]) or 32 do
                local c={cantus_voice=cf,moving_voice=mv,reference=R.generate("cantus",{seed=seed}).data.generated.properties}
                if kind<5 then c.ratio=kind else c.texture=kind-1 end
                local result=R.generate(spec,c)
                if result.ok then
                    c.candidate=result.data.generated.properties
                    assert(R.evaluate(spec,c).data.evaluation.passed)
                    found=seed
                    break
                else
                    local reason=result.errors[1].details.reason
                    if reason:find("budget") then print("budget",cf,mv,kind,seed)
                    else assert(reason:find("No solution",1,true),reason) end
                end
            end
            assert(found~="-","No passing reference for "..row[1].." column "..kind)
            row[#row+1]=found
        end
        print(table.concat(row," "))
    end end end
elseif arg[1]=="rules" then
    run("all",{})
    for _,rule in ipairs(spec.constraints) do
        run(rule.id,{rules={[rule.id]={level="off"}}})
    end
else
    for cf=1,3 do for mv=1,3 do if cf~=mv then
        run(cf.."/"..mv,{cantus_voice=cf,moving_voice=mv})
    end end end
end
