-- Finish the range proof beyond the normal advice window. Test the
-- maximum box first. Failure there rules out every contained interval.
local cases=require("scripts.pair_cases")
local narrow={}
for row in io.lines("output/pair-ranges.tsv") do
    local id,answer=row:match("^(%S+\t%S+\t%d\t%d)\t(.+)$")
    if id then narrow[id]=answer end
end
local out=assert(io.open("output/pair-minima.tsv","w"))
out:write("mode\tpair\tcf\tmoving\tminimum\tlow\thigh\n")
cases.each(function(c,id)
    local function record(answer)
        out:write(id,"\t",answer,"\n")
        out:flush()
    end
    local a=assert(narrow[id])
    if not a:match("^over12") then return record(a) end
    local left=c.cantus_voice==1 and 0 or 41
    local right=c.cantus_voice==3 and 0 or 48
    local function possible(lo,hi)
        c.low,c.high=41-lo,79+hi
        return cases.solve(c)
    end
    if not possible(left,right) then return record("none\t-\t-") end
    local best=left+right+1
    local result
    for down=0,left do
        if down>=best then break end
        local lo,hi=math.max(0,13-down),math.min(right,best-down-1)
        if lo<=hi and possible(down,hi) then
            while lo<hi do
                local mid=(lo+hi)//2
                if possible(down,mid) then hi=mid else lo=mid+1 end
            end
            best=down+hi
            result=table.concat({best,41-down,79+hi},"\t")
        end
    end
    record(assert(result))
end)
out:close()
