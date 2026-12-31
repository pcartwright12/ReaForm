local Line=require("reaform.rulesets.line")
return require("reaform.rulesets.compile").compile({shape="line",
    id="serialism.twelve_tone", name="Twelve-tone row",domain_name="serialism",
    path="reaform.rulesets.serialism.twelve_tone",
    prepare=function(c)
        local s=Line.state({},12,c.beat or 1)
        s.values={}
        for p=60,71 do s.values[#s.values+1]=p end
        return s
    end,
    rules={
        Line.rule("row.unique","Each pitch class occurs exactly once",function(_,q,i)
            for j=1,i-1 do if q[j]%12==q[i]%12 then return false end end
            return true
        end)
    },
    read=Line.read,render=Line.render,domain=Line.domain
})
