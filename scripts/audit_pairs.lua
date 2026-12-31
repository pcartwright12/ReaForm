local R=require("main")
local spec=R.load_ruleset("combined")
local advice=require("reaform.rulesets.counterpoint.range_advice")
local Data=require("reaform.utils.data")
local old={}
for row in io.lines("output/pair-matrix.tsv") do
    local mode,pair,cf,mv,status=row:match("^(%S+)%s+(%S+)%s+(%d)%s+(%d)%s+(.+)$")
    old[mode..pair..cf..mv]=status=="pass" and "pass" or status=="budget" and "budget" or "none"
end
local file=assert(io.open(arg and arg[1]=="--review" and "output/whole-review/replay.tsv" or "output/pair-proof.tsv","w"))
file:write("mode\tpair\tcf\tmoving\tbefore\tresult\tstates\ttrials\tposition\tcantus\n")
for _,pair in ipairs({"2+4","3+4","2+2","2+3","5+5"}) do
    for _,mode in ipairs({"major","minor","dorian","phrygian","lydian","mixolydian"}) do
        local ref=R.generate("cantus",{mode=mode,seed=3,profile="salzer_schachter_1989"}).data.generated.properties
        local pitches={}
        for _,e in ipairs(ref.events) do pitches[#pitches+1]=e.pitch end
        for cf=1,3 do for mv=1,3 do if cf~=mv then
            local c={mode=mode,profile="salzer_schachter_1989",pair=pair,seed=1,interaction=true,
                cantus_voice=cf,moving_voice=mv,reference=ref}
            local before=assert(old[mode..pair..cf..mv])
            if before=="pass" then
                local original=advice.generate(spec,c).properties
                assert(Data.equal(original,spec.generator_strategy(c).properties),"Changed successful take")
            end
            local m,stats=spec.pair_feasibility(c)
            if m then
                c.candidate=m
                assert(R.evaluate("combined",c).data.evaluation.passed)
            else assert(before~="pass","Lost existing solution") end
            file:write(table.concat({mode,pair,cf,mv,before,m and "pass" or stats.proof or "domain",
                stats.states,stats.trials,stats.empty or stats.furthest,table.concat(pitches,",")},"\t"),"\n")
            file:flush()
        end end end
    end
end
file:close()
