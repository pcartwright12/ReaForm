local R=require("main")
local Data=require("reaform.utils.data")
local Oracle=require("reaform.tests.support.three_oracle")
local cadence=require("reaform.tests.support.cadence_oracle")
local Cases=require("reaform.tests.support.parity_cases")
local fixed={60,62,64,62,64,65,64,57,62,60}
local count=0
local env=setmetatable({require=function(name)
    if name=="reaform.engine.rule_search" then
        return {compile=function(spec)
            local domain=spec.domain
            spec.domain=function(...)
                local row=domain(...)
                count=count+#row
                return row
            end
            return require(name).compile(spec)
        end}
    end
    return require(name)
end},{__index=_G})
local measured=assert(loadfile("reaform/rulesets/counterpoint/combined.lua","t",env))()
local function run(mode,tonic,seed,planning,low,high)
    local standard=(low or tonic-19)==tonic-19 and (high or tonic+19)==tonic+19
    local ok,proved,limit,other,alternate,unique,seen=0,0,0,0,0,0,{}
    local max,slow,started=0,"",os.clock()
    local refs={}
    if planning then
        for n=seed,seed+15 do
            local result=R.generate("cantus",{seed=n,mode=mode,tonic=tonic,profile="textbook_v1"})
            if result.ok then
                local key=Data.fingerprint(result.data.generated.properties)
                refs[key]=refs[key] or n-seed
            end
        end
    end
    for cf=1,3 do for mv=1,3 do if cf~=mv then
        for kind=1,6 do
            local c={seed=seed,mode=mode,tonic=tonic,profile="textbook_v1",cantus_voice=cf,moving_voice=mv}
            if kind<=4 then c.ratio=kind else c.texture=kind-1 end
            if planning then
                c.fit_combined=true
                c.partner_low,c.partner_high=low,high
                local plan=R.generate("cantus",c)
                if plan.ok then
                    c.reference=plan.data.generated.properties
                    local key=Data.fingerprint(c.reference)
                    if not refs[key] then alternate=alternate+1 end
                    c.candidate=c.reference
                    assert(R.evaluate("cantus",c).data.evaluation.passed)
                    c.candidate=nil
                    if not seen[key] then seen[key]=true; unique=unique+1 end
                else
                    local reason=plan.errors[1].details.reason
                    if reason:find("No legal 2:1 cadence",1,true) then
                        assert(kind==2 and standard,reason)
                        for _,approach in ipairs({2,-1}) do
                            assert(cadence(mode,cf,mv,19,approach).legal==0,reason)
                        end
                        proved=proved+1
                        print("infeasible cadence",mode,seed,cf,mv,kind)
                    else
                        assert(reason:find("planning limit",1,true),reason)
                        limit=limit+1
                        print("plan limit",mode,seed,cf,mv,kind)
                    end
                end
                c.fit_combined=nil
            else c.reference=Cases.material(fixed) end
            if c.reference then
                c.seed,c.low,c.high=1,low,high
                local model={ref={},cf=cf,mv=mv,kind=kind,mode=mode,tonic=tonic}
                for j,e in ipairs(c.reference.events) do model.ref[j]=e.pitch end
                local before=Data.fingerprint(c.reference)
                count=0
                local r=R.generate(measured,c)
                if count>max then max=count; slow=cf.."/"..mv.."/"..kind end
                assert(Data.fingerprint(c.reference)==before)
                if r.ok then
                    c.candidate=r.data.generated.properties
                    assert(R.evaluate("combined",c).data.evaluation.passed)
                    Oracle.verify(model,c.candidate)
                    ok=ok+1
                else
                    local reason=r.errors[1].details.reason
                    assert(reason:find("No solution",1,true) or reason:find("budget",1,true),reason)
                    if not planning and not next((Oracle.enumerate(model))) then proved=proved+1
                    else other=other+1; print("failure",cf,mv,kind,reason) end
                end
            end
        end
    end end end
    print(planning and "planned" or "fixed",mode,tonic,seed,low or tonic-19,high or tonic+19,"pass",ok,"proved",proved,"plan_limit",limit,
        "other",other,"distinct",unique,"alternate",alternate,"maxCandidates",max,slow,"ms",math.floor((os.clock()-started)*1000))
    assert(ok+proved==36)
    if planning then assert(proved==(standard and 1 or 0)) end
end
run("major",60,1,false)
run("major",60,1,true)
run("major",60,1,true,31,89)
if arg[1]=="extended" then
    run("major",60,4,true)
    run("minor",62,1,true)
    run("dorian",60,3,true)
    run("major",65,2,true,46,84)
    run("minor",62,1,true,33,91)
    run("dorian",60,3,true,31,89)
end
