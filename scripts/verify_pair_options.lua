-- Verify the published choices through public generation and evaluation.
local M=require("scripts.pair_cases")
local R=require("main")
local Data=require("reaform.utils.data")
local function load_report(name)
    local t={}
    for line in io.lines("output/pair-"..name..".tsv") do
        local id,rest=line:match("^(%S+\t%S+\t%d\t%d)\t(.+)")
        if id then
            t[id]={}
            for item in rest:gmatch("%S+") do table.insert(t[id],item) end
        end
    end
    return t
end
local function generate(key,c)
    local before=Data.copy(c)
    local r=R.generate(key,c)
    assert(r.ok,not r.ok and r.errors[1].details.reason)
    local m=r.data.generated.properties
    local trial=Data.copy(c)
    trial.candidate=m
    assert(R.evaluate(key,trial).data.evaluation.passed)
    assert(Data.equal(c,before))
    return m
end
local joint,minima,rhythm=load_report("joint"),load_report("minima"),load_report("rhythms")
local extra,expanded=load_report("combinations"),load_report("joint-ranges")
local out=assert(io.open("output/pair-verified.tsv","w"))
out:write("mode\tpair\tcf\tmoving\tverified_options\n")
M.each(function(c,id)
    local verified={}
    local function attempt(tag,lo,hi,variant,notes)
        local opts=Data.copy(c)
        opts.low,opts.high=lo,hi
        if variant then
            if tonumber(variant) then opts.break_bar=tonumber(variant) else opts.pair_rhythm=variant end
        end
        if notes then
            local plan=Data.copy(opts)
            plan.reference,plan.seed,plan.fit_combined,plan.joint_pair=nil,3,true,true
            plan.low,plan.high,plan.partner_low,plan.partner_high=nil,nil,lo,hi
            opts.reference=generate("cantus",plan)
            assert(M.notes(opts.reference)==notes,id)
        end
        local result=generate("combined",opts)
        local n=0
        for _,e in ipairs(result.events) do
            if e.channel+1==opts.cantus_voice then
                n=n+1
                assert(e.pitch==opts.reference.events[n].pitch and e.start==n-1 and e.duration==1)
            else
                assert(e.pitch>=(lo or 41) and e.pitch<=(hi or 79))
            end
        end
        assert(n==10)
        verified[#verified+1]=tag
    end
    if joint[id][1]=="pass" then attempt("plan",nil,nil,nil,joint[id][3]) end
    local a=minima[id]
    if tonumber(a[1]) then attempt("range",tonumber(a[2]),tonumber(a[3])) end
    if rhythm[id][2]~="-" then
        for option in rhythm[id][2]:gmatch("[^,]+") do attempt("rhythm",nil,nil,option) end
    end
    if extra[id] and extra[id][1]~="-" then attempt("plan+rhythm",nil,nil,extra[id][1],extra[id][2]) end
    if expanded[id] and tonumber(expanded[id][1]) then attempt("plan+range",41,tonumber(expanded[id][2]),nil,expanded[id][3]) end
    out:write(id,"\t",#verified==0 and "-" or table.concat(verified,","),"\n")
    out:flush()
end)
out:close()
