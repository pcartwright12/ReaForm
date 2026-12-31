local R=require("main")
local L=require("reaform.rulesets.line")
local dir="output/whole-review/"
local events=assert(io.open(dir.."events.tsv","w"))
local written=assert(io.open(dir.."written.tsv","w"))
local function take(id,key,c)
    c.profile="salzer_schachter_1989"
    local m=R.generate(key,c).data.generated.properties
    c.candidate=m
    assert(R.evaluate(key,c).data.evaluation.passed)
    for _,e in ipairs(m.events) do
        events:write(table.concat({id,m.duration,e.channel,e.start,e.duration,e.pitch,e.velocity},"\t"),"\n")
        written:write(table.concat({id,e.channel,e.start,e.duration,e.pitch,e.spelling,e.harmony or "-"},"\t"),"\n")
    end
    return m
end
local notes={60,64,67,69,67,64,66,69,67,67,71,72,69,67,66,67,62,60}
for i,seed in ipairs({4,15}) do
    take("Ground"..i,"historical",{seed=seed,cycle="variations"})
    take("Chorale"..i,"harmonize",{seed=seed,reference=L.render(L.state({},#notes,1),notes,{}),
        regions="dominant,home",phrase_ends="9",pivots="4,12",applied="15",sustain="2",
        cadences="authentic,authentic",figuration=i==1 and "flow" or "plain"})
end
take("Nested","prolonged",{seed=1,elaboration="nested,plain,neighbor",
    reference=require("reaform.tests.test_whole").corpus()[6][2]})
local ref=R.generate("cantus",{profile="salzer_schachter_1989",seed=3,tonic=62,length=12}).data.generated.properties
take("Breaks","combined",{seed=1,tonic=62,reference=ref,texture=4,break_bar=4,second_break=7})
written:close()
events:close()
