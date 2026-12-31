local R=require("main")
local Line=require("reaform.rulesets.line")
local rows=require("reaform.tests.support.fourth_references")
local oracle=require("reaform.tests.support.fourth_oracle")
local blocked={0,0}
local cases={{"default"}}
for _,rule in ipairs(R.load_ruleset("species_4").constraints) do
    cases[#cases+1]={rule.id,[rule.id]={level="off"}}
end
for _,case in ipairs(cases) do
    local label=table.remove(case,1)
    local above,below,either,limited=0,0,0,0
    local failed={}
    for seed,pitches in ipairs(rows) do
        local reference=Line.render(Line.state({},#pitches,1),pitches,{})
        local solved=false
        for _,lower in ipairs({false,true}) do
            local c={reference=reference,seed=seed,below=lower,rules=case}
            local r=R.generate("species_4",c)
            if label=="default" then
                local count,prefixes=oracle(pitches,not lower)
                assert((count>0)==r.ok,"Oracle disagreement at "..seed.." lower="..tostring(lower))
                if prefixes>0 and count==0 then
                    local index=lower and 2 or 1
                    blocked[index]=blocked[index]+1
                end
                if arg[1]=="verbose" then print(seed,lower and "below" or "above",prefixes,count) end
            end
            if r.ok then
                c.candidate=r.data.generated.properties
                assert(R.evaluate("species_4",c).data.evaluation.passed)
                if lower then below=below+1 else above=above+1 end
                solved=true
            elseif (r.errors[1].details.reason or ""):find("budget") then limited=limited+1 end
        end
        if solved then either=either+1 else failed[#failed+1]=seed end
    end
    print(label,above,below,either,limited,label=="default" and table.concat(failed,",") or "")
end
print("Valid eight-note prefixes, no legal close",blocked[1],blocked[2])
