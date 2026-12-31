local graph=require("reaform.tests.test_parity_release").graph
local R=require("main")
local function run()
    for _,style in ipairs({"entries","ground","tenths"}) do
        for _,mode in ipairs({"major","minor"}) do
            local c={seed=2,profile="salzer_schachter_1989",cycle=style,mode=mode}
            local m=graph("historical",c)
            local by={{},{},{}}
            for _,e in ipairs(m.events) do table.insert(by[e.channel+1],e) end
            if style=="entries" then
                for i=3,30 do assert(by[3][i].pitch==by[2][i-2].pitch+12) end
            elseif style=="ground" then
                for i=5,16 do assert(by[1][i].pitch==by[1][i-4].pitch) end
                for i=25,32 do assert(by[2][i].pitch==by[2][i-24].pitch) end
            else
                local n=0
                for _,e in ipairs(by[2]) do
                    if e.figure=="resolution" then n=n+1 end
                end
                assert(n==16)
            end
            m.events[#m.events].pitch=m.events[#m.events].pitch+2
            c.candidate=m
            assert(not R.evaluate("historical",c).data.evaluation.passed)
        end
    end
    return {name="Integrated historical studies",count=6}
end
return {run=run}
