-- Reproduce the 30 cases via the public API, with a separate interval check.
local R=require("main")
local M=require("scripts.pair_cases")
local Data=require("reaform.utils.data")
local function generate(key,c)
    local before=Data.copy(c)
    local result=R.generate(key,c)
    assert(result.ok,result.errors[1] and result.errors[1].details.reason)
    local m=result.data.generated.properties
    local check=Data.copy(c)
    check.candidate=m
    assert(R.evaluate(key,check).data.evaluation.passed)
    assert(Data.equal(c,before))
    return m
end
local rows={"mode\tpair\tcf\tmoving\tplan\tlow\thigh\tcantus\tpenultimate\tfinal"}
M.each(function(c,id)
    if c.mode~="phrygian" then return end
    assert(not M.solve(c))
    c.phrygian_cadence=true
    local tag="original"
    if not M.solve(c) then
        tag="joint"
        local plan=Data.copy(c)
        plan.reference,plan.seed,plan.fit_combined,plan.joint_pair=nil,3,true,true
        for low=41,29,-1 do
            -- Only a new scale pitch can change the candidate sets.
            if ({[5]=true,[3]=true,[1]=true,[0]=true,[10]=true,[8]=true,[7]=true})[low%12] then
                plan.partner_low=low
                local r=R.generate("cantus",plan)
                if r.ok then
                    c.low=low
                    c.reference=r.data.generated.properties
                    local check=Data.copy(plan)
                    check.candidate=c.reference
                    assert(R.evaluate("cantus",check).data.evaluation.passed)
                    break
                end
                assert(r.errors[1].details.reason:find("No compatible cantus",1,true))
            end
        end
        assert(c.low,id)
    end
    local m=generate("combined",c)
    local a,b,n={},{},0
    for _,e in ipairs(m.events) do
        local v=e.channel+1
        if v==c.cantus_voice then
            n=n+1
            assert(e.start==n-1 and e.duration==1 and e.pitch==c.reference.events[n].pitch)
        else assert(e.pitch>=(c.low or 41) and e.pitch<=79) end
        if e.start<9 and e.start+e.duration==9 then a[v]=e.pitch end
        if e.start==9 then b[v]=e.pitch end
    end
    assert(n==10 and b[1]%12==0)
    local seen={}
    for v=1,3 do
        local pc,d=a[v]%12,b[v]-a[v]
        assert(not seen[pc])
        seen[pc]=true
        assert(pc==1 and d==-1 or pc==10 and d==2 or pc==5 and (d==-2 or v==2 and d==2))
    end
    local row=table.concat({id,tag,c.low or 41,79,M.notes(c.reference),table.concat(a,","),table.concat(b,",")},"\t")
    rows[#rows+1]=row
    print(row)
    io.flush()
end)
assert(#rows==31)
local out=assert(io.open("output/pair-phrygian.tsv","wb"))
out:write(table.concat(rows,"\n"),"\n")
out:close()
