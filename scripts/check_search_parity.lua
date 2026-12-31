-- Test-only capture of the public compiler input. Leave loaded modules intact.
local oracle=require("reaform.tests.support.three_oracle")
local data=require("reaform.utils.data")
local material=require("reaform.tests.support.parity_cases").material
local R=require("main")
local env=setmetatable({require=function(name)
    if name=="reaform.engine.rule_search" then return {compile=function(spec) return spec end} end
    return require(name)
end},{__index=_G})
local spec=assert(loadfile("reaform/rulesets/counterpoint/combined.lua","t",env))()
local function enumerate(c,prune,memo)
    local s=spec.prepare(c)
    local all,failed,q={},{},{}
    local function visit(i,path)
        if i>s.n then all[path]=true; return true end
        local key=spec.prefix_key(s,q,i)
        if memo and failed[key] then return false end
        local domain={}
        if prune then domain=spec.domain(s,q,i)
        else
            for _,x in ipairs(s.values) do for _,y in ipairs(s.values) do
                domain[#domain+1]={[s.cf]=s.ref[i],[s.support]=x,[s.moving]=y}
            end end
        end
        local found=false
        for _,x in ipairs(domain) do
            q[i]=x
            local pass=true
            for _,rule in ipairs(spec.rules) do
                if s.required[rule.id] and not rule.test(s,q,i) then pass=false; break end
            end
            if pass and visit(i+1,path.."/"..table.concat(x,",")) then found=true end
        end
        q[i]=nil
        if not found then failed[key]=true end
        return found
    end
    visit(1,"")
    return all
end
local cases,paths,empty=0,0,0
for cf=1,3 do for mv=1,3 do if cf~=mv then
    for _,low in ipairs({48,57,60}) do for _,doubled in ipairs({false,true}) do for _,recovery in ipairs({false,true}) do
        local model={ref={60,62,60},cf=cf,mv=mv,low=low,high=72,kind=1,allow_double=doubled}
        model.recovery=recovery
        local expected=oracle.enumerate(model,true)
        local c={reference=material(model.ref),cantus_voice=cf,moving_voice=mv,ratio=1,
            low=low,high=72,profile="textbook_v1",rules=doubled and {["FS3-DBL"]={level="off"}} or {}}
        if recovery then c.rules["combined.recovery"]={level="error"} end
        for _,prune in ipairs({false,true}) do for _,memo in ipairs({false,true}) do
            local set=enumerate(c,prune,memo)
            assert(data.equal(expected,set),table.concat({cf,mv,low,tostring(prune),tostring(memo)},"/"))
        end end
        local r=R.generate("combined",c)
        assert(r.ok==(next(expected)~=nil))
        if r.ok then
            c.candidate=r.data.generated.properties
            oracle.verify(model,c.candidate)
            assert(R.evaluate("combined",c).data.evaluation.passed)
        else
            assert(r.errors[1].details.reason:find("No solution",1,true))
            empty=empty+1
        end
        cases=cases+1
        for _ in pairs(expected) do paths=paths+1 end
    end end end
end end end
assert(empty>0 and empty<cases)
print(cases,"cases",cases*4,"set comparisons",empty,"empty",paths,"solutions")
