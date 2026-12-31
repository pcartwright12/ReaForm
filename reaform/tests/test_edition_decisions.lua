-- Original local decisions. Expected judgments are literal, never fitted
-- to a generated solution. Each checks one issue, not an entire exercise.
local V=require("reaform.rulesets.counterpoint.voice")
local F=require("reaform.rulesets.counterpoint.figures")
local H=require("reaform.rulesets.counterpoint.sonority")
local function run()
    local n=0
    local function check(page,issue,expected,actual)
        assert(expected==actual,("p.%s %s expected %s got %s"):format(page,issue,tostring(expected),tostring(actual)))
        n=n+1
    end
    for _,r in ipairs({
        {48,55,50,57,false},{48,55,50,53,true},{48,60,50,62,false},
        {48,60,50,60,true},{48,67,50,69,false},{48,67,50,57,true}
    }) do check("5-7","parallel perfect",r[5],not V.parallel(r[1],r[2],r[3],r[4])) end
    for _,r in ipairs({
        {65,64,60,"4-3"},{65,62,60},{71,69,60,"7-6"},{71,72,60},
        {74,72,60,"9-8"},{62,60,60},{58,57,60,"2-3"},{58,59,60}
    }) do check("77-86","resolution",r[4],V.suspension(r[1],r[2],r[3])) end
    local s={beat=1,grid={{duration=.25},{duration=.125},{duration=.125},{duration=.25}}}
    for _,r in ipairs({{60,64,65,67,true},{60,65,67,69,false},{60,62,65,64,false},
        {60,62,64,67,false},{65,62,60,59,true}}) do
        check("102-103","paired eighths",r[5],F.eighth(s,r,2) and F.eighth(s,r,3) and F.eighth(s,r,4))
    end
    for _,r in ipairs({{{48,52,55},true},{{52,55,60},true},{{55,60,64},false},
        {{48,48,55},false},{{48,51,55},true},{{48,53,55},false}}) do
        check("51-55","complete support",r[2],H.complete(r[1]))
    end
    return {name="Independent edition decisions",count=n}
end
return {run=run}
