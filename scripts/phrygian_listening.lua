-- Replay the published inputs and verify every take before rendering.
local R=require("main")
local M=require("scripts.pair_cases")
local copy=require("reaform.utils.data").copy
local function read(name)
    local t={}
    for row in io.lines("output/pair-phrygian"..name..".tsv") do
        local id,data=row:match("^(phrygian\t%S+\t%d\t%d)\t(.+)")
        if id then
            t[id]={}
            for s in data:gmatch("%S+") do table.insert(t[id],s) end
        end
    end
    return t
end
local main,extra=read(""),read("-ranges")
local dir="output/phrygian-listening/"
local out=assert(io.open(dir.."events.tsv","w"))
local key=assert(io.open(dir.."key.tsv","w"))
key:write("take\tmode\tpair\tcf\tmoving\tplan\tlow\thigh\tcantus\n")
local n,k=0,0
M.each(function(c,id)
    if c.mode~="phrygian" then return end
    n=n+1
    c.phrygian_cadence=true
    local function take(tag,lo,hi)
        local opts=copy(c)
        opts.low,opts.high=tonumber(lo),tonumber(hi)
        if tag=="joint" then
            local plan=copy(c)
            plan.seed,plan.reference,plan.fit_combined,plan.joint_pair=3,nil,true,true
            plan.partner_low,plan.partner_high=opts.low,opts.high
            opts.reference=assert(R.generate("cantus",plan).data.generated.properties)
            plan.candidate=opts.reference
            assert(R.evaluate("cantus",plan).data.evaluation.passed)
        end
        local m=assert(R.generate("combined",opts).data.generated.properties)
        opts.candidate=m
        assert(R.evaluate("combined",opts).data.evaluation.passed)
        local name=string.format("%02d-%s",n,tag)
        key:write(table.concat({name,id,tag,lo,hi,M.notes(opts.reference)},"\t"),"\n")
        local a,b={},{}
        for _,e in ipairs(m.events) do
            out:write(table.concat({name,m.duration,e.channel,e.start,e.duration,e.pitch,e.velocity},"\t"),"\n")
            if e.start<9 and e.start+e.duration==9 then a[e.channel+1]=e.pitch end
            if e.start==9 then b[e.channel+1]=e.pitch end
        end
        if tag~="expanded" then
            assert(M.notes(opts.reference)==main[id][4])
            assert(table.concat(a,",")==main[id][5] and table.concat(b,",")==main[id][6])
        end
        k=k+1
    end
    take(main[id][1],main[id][2],main[id][3])
    if extra[id] then take("expanded",extra[id][1],extra[id][2]) end
end)
assert(n==30 and k==45)
key:close()
out:close()
print(n,k)
