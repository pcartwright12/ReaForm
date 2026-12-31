local infer=require("reaform.rulesets.counterpoint.reduction")
local function score(top,bass,middle)
    local m={id="study",duration=#top,events={}}
    for i,p in ipairs(top) do
        for v,k in ipairs({bass and bass[i] or 48,middle and middle[i] or 52,p}) do
            m.events[#m.events+1]={kind="note",pitch=k,start=i-1,duration=1,velocity=80,channel=v-1,id=i.."-"..v}
        end
    end
    return m
end
local function run()
    local m=score({55,57,58,57,55})
    local r=infer(m)
    assert(#r.levels==2 and r.levels[1].removed[1].role=="chromatic neighbor")
    assert(r.levels[2].removed[1].role=="neighbor" and #r.material.events==6 and #m.events==15)
    assert(require("reaform.core.material").validate(r.material).ok)
    assert(infer(score({55,57,59},{48,50,52},{52,53,55})).surface[1].interval==7)
    assert(infer(score({55,57,55},{48,50,48},{52,53,52})).levels[1]==nil)
    assert(infer(score({55,56,57})).levels[1].removed[1].role=="passing")
    assert(infer(score({55,60,55})).levels[1].removed[1].role=="unfolding")
    local tied=score({65,65,64},{53,48,48},{57,55,55})
    tied.events[3].duration=2
    table.remove(tied.events,6)
    local s=infer(tied)
    assert(s.levels[1].removed[1].role=="suspension" and s.material.events[6].start==1)
    assert(infer(score({67,64,67},nil,{52,55,52})).levels[1].removed[1].role=="voice exchange")
    return {name="Independent reductions",count=9}
end
return {run=run}
