-- Only the nine failed joint plans outside Phrygian remain. All have
-- the cantus on the bottom, so a lower floor cannot add a partner pitch.
local M=require("scripts.pair_cases")
local spec=require("main").load_ruleset("cantus")
local out=assert(io.open("output/pair-joint-ranges.tsv","w"))
out:write("mode\tpair\tcf\tmoving\tminimum\thigh\tcantus\n")
local failed={}
for line in io.lines("output/pair-joint.tsv") do
    local id,result=line:match("^(%S+\t%S+\t%d\t%d)\t(%S+)")
    if id and (result=="local" or result=="structural") then failed[id]=true end
end
M.each(function(c,id)
    if not failed[id] then return end
    assert(c.cantus_voice==1)
    c.reference=nil
    local scale=require("reaform.rulesets.line").state(c,10,1).scale
    for high=80,127 do
        if scale[high%12] or high%12==11 then
            c.partner_high=high
            local ref=spec.plan_pair(c)
            if ref then
                out:write(id,"\t",high-79,"\t",high,"\t",M.notes(ref),"\n")
                out:flush()
                return
            end
        end
    end
    out:write(id,"\tnone\t-\t-\n")
    out:flush()
end)
out:close()
