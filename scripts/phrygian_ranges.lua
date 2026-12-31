-- Optional original-cantus alternatives. Only changed scale pitches
-- are relevant, and for an outer cantus only one endpoint can help.
local M=require("scripts.pair_cases")
local R=require("main")
local scale={[0]=true,[1]=true,[3]=true,[5]=true,[7]=true,[8]=true,[10]=true}
local rows={"mode\tpair\tcf\tmoving\tlow\thigh\tminimum"}
M.each(function(c,id)
    if c.mode~="phrygian" then return end
    c.phrygian_cadence=true
    if M.solve(c) then return end
    for cost=1,12 do
        for down=0,cost do
            local lo,hi=41-down,79+cost-down
            if (down==0 or c.cantus_voice~=1 and scale[lo%12])
                and (down==cost or c.cantus_voice~=3 and scale[hi%12]) then
                c.low,c.high=lo,hi
                if M.solve(c) then
                    c.candidate=assert(R.generate("combined",c).data.generated.properties)
                    assert(R.evaluate("combined",c).data.evaluation.passed)
                    local row=table.concat({id,lo,hi,cost},"\t")
                    print(row)
                    io.flush()
                    rows[#rows+1]=row
                    return
                end
            end
        end
    end
end)
local out=assert(io.open("output/pair-phrygian-ranges.tsv","wb"))
out:write(table.concat(rows,"\n"),"\n")
out:close()
