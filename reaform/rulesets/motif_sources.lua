local C=require("reaform.rulesets.contour")
local L=require("reaform.rulesets.library")
local Sources={}
function Sources.row(seed)
    local result=L.run({ruleset="twelve_tone",options={seed=seed}})
    assert(result.ok,result.errors[1] and result.errors[1].message)
    return C.extract(result.data)
end
function Sources.pulses(count,steps)
    assert(count>=1 and steps>=count and steps<=128,"Use at least one step per pitch, up to 128")
    local spans={}
    for i=1,count do spans[i]=math.floor(i*steps/count)-math.floor((i-1)*steps/count) end
    return spans
end
return Sources
