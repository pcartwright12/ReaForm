-- Find narrow, unsatisfiable test ranges adjacent to known legal ranges.
-- Re-read the inspector message and independently replay its changes.
local R=require("main")
local Library=require("reaform.rulesets.library")
local Advice=require("reaform.rulesets.counterpoint.range_advice")
local Data=require("reaform.utils.data")
local count=0
local function check(key,c,lower)
    local ref=c.reference
    c.reference=nil
    local original=Data.copy(ref)
    local spec=R.load_ruleset(key)
    local function works(bound)
        local q=Data.copy(c)
        q[lower and "low" or "high"]=bound
        q.reference=ref
        local ok,value=pcall(Advice.generate,spec,q)
        assert(ok or tostring(value):find("No solution",1,true),tostring(value))
        return ok
    end
    local good,bad=c.low,c.high
    if not lower then good,bad=bad,good end
    assert(works(good) and not works(bad))
    while math.abs(bad-good)>1 do
        local mid=math.floor((bad+good)/2)
        if works(mid) then good=mid else bad=mid end
    end
    c[lower and "low" or "high"]=bad
    local op={kind="generate",ruleset=key,options=c}
    local before=Data.copy(op)
    local failed=Library.run(op,ref)
    assert(not failed.ok and Data.equal(before,op) and Data.equal(ref,original))
    local msg=failed.errors[1].message
    local field,from,to=msg:match("(%a+) pitch from MIDI (%d+) to (%d+) %(1 semitone%)")
    assert(field,msg)
    local edit=Data.copy(op)
    local name=field=="Lowest" and "low" or "high"
    assert(edit.options[name]==tonumber(from))
    edit.options[name]=tonumber(to)
    local result=Library.run(edit,ref)
    assert(result.ok and Library.run(edit,ref,result.data).data.evaluation.passed)
    assert(Data.equal(original,ref))
    count=count+1
    print(key,c.cantus_voice or (c.below and "below" or "above"),c.moving_voice or "-",
        c.texture and "texture"..c.texture or c.ratio or "-",name,from,to)
end
for _,below in ipairs({false,true}) do
    local ref=R.generate("cantus",{seed=1,fit_fourth=below and "below" or "above"}).data.generated.properties
    for _,key in ipairs({"counterpoint","species_2","species_3","species_31","species_4","species_5"}) do
        check(key,{profile="textbook_v1",seed=1,low=41,high=79,below=below,reference=ref},below)
    end
end
for cf=1,3 do for mv=1,3 do if mv~=cf then
    for kind=1,6 do
        local c={profile="textbook_v1",seed=1,cantus_voice=cf,moving_voice=mv}
        if kind<=4 then c.ratio=kind else c.texture=kind-1 end
        local plan=Data.copy(c)
        plan.fit_combined,plan.partner_low,plan.partner_high=true,31,89
        c.reference=assert(R.generate("cantus",plan).data.generated.properties)
        c.low,c.high=31,89
        check("combined",c,cf==3 or cf==2 and mv==1)
    end
end end end
assert(count==48)
print("Verified",count,"placements")
