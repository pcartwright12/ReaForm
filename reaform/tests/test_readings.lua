local infer=require("reaform.rulesets.counterpoint.reduction")
local graph=require("reaform.tests.test_parity_release").graph
local function run()
    local c={seed=1,profile="salzer_schachter_1989",elaboration="nested,plain,neighbor"}
    local m=graph("prolonged",c,require("reaform.tests.test_whole").corpus()[6][2])
    local a=infer(m)
    assert(#a.levels>=1)
    local s={id="ambiguous",duration=6,events={}}
    for i,top in ipairs({55,57,55,57,60,57}) do
        for v,p in ipairs({i==6 and 50 or 48,i==6 and 53 or 52,top}) do
            s.events[#s.events+1]={id="n"..i..v,kind="note",channel=v-1,pitch=p,velocity=80,start=i-1,duration=1}
        end
    end
    local early,late=infer(s),infer(s,{prefer_later=true})
    assert(early.levels[1].removed[1].time==1 and late.levels[1].removed[1].time==2)
    local held=infer(s,{retain_times={2}})
    assert(#held.surface==0 and held.framework.parallels[1].from==2 and held.framework.parallels[1].to==5)
    for _,l in ipairs(held.levels) do for _,r in ipairs(l.removed) do assert(r.time~=2) end end
    assert(not pcall(infer,s,{retain_times={.5}}))
    return {name="Nested prolongation and competing readings",count=5}
end
return {run=run}
