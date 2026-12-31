local cases=require("scripts.pair_cases")
local out=assert(io.open("output/pair-rhythms.tsv","w"))
out:write("mode\tpair\tcf\tmoving\ttrials\tverified\n")
local alternatives={
    ["2+2"]={"lead_rest","answer_rest"},
    ["2+3"]={"lead_rest","answer_rest"},
    ["2+4"]={3,4,5,6,7,8},
    ["3+4"]={3,4,5,6,7,8},
    ["5+5"]={"reverse","sparse","mirror"},
}
cases.each(function(c,id)
    local good={}
    local choices=alternatives[c.pair]
    for _,option in ipairs(choices) do
        if type(option)=="number" then c.break_bar=option else c.pair_rhythm=option end
        if cases.solve(c) then good[#good+1]=option end
    end
    out:write(id,"\t",#choices,"\t",#good>0 and table.concat(good,",") or "-","\n")
    out:flush()
end)
out:close()
