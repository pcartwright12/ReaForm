-- Follow up on the nine non-Phrygian cases still unresolved after
-- independent single changes. Keep results separate from fixed lines.
local M=require("scripts.pair_cases")
local spec=require("main").load_ruleset("cantus")
local out=assert(io.open("output/pair-combinations.tsv","w"))
out:write("mode\tpair\tcf\tmoving\toption\tcantus\n")
local failed={}
for line in io.lines("output/pair-joint.tsv") do
    local id,result=line:match("^(%S+\t%S+\t%d\t%d)\t(%S+)")
    if id and (result=="local" or result=="structural") then failed[id]=true end
end
M.each(function(c,id)
    if not failed[id] then return end
    c.reference=nil
    local options=c.pair=="2+2" and {"lead_rest","answer_rest"}
        or c.pair=="3+4" and {3,4,5,6,7,8} or {"reverse","sparse","mirror"}
    for _,variant in ipairs(options) do
        if type(variant)=="number" then c.break_bar=variant else c.pair_rhythm=variant end
        local ref=spec.plan_pair(c)
        if ref then
            out:write(id,"\t",variant,"\t",M.notes(ref),"\n")
            out:flush()
            return
        end
    end
    out:write(id,"\t-\t-\n")
    out:flush()
end)
out:close()
