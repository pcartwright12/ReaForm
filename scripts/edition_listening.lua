-- Seed identities are disclosed only in the separate key file.
local R=require("main")
local L=require("reaform.rulesets.line")
local out=assert(io.open("output/edition-listening/events.tsv","w"))
local key=assert(io.open("output/edition-listening/key.tsv","w"))
local notes={60,62,64,65,64,62,60,62,69,71,72,71,69,67,
    65,67,69,70,69,67,65,64,65,67,69,67,65,64,62,60}
local ref=L.render(L.state({},#notes,1),notes,{})
local rows={
    {"historical",{cycle="entries"}},{"historical",{cycle="ground"}},
    {"historical",{cycle="tenths"}},{"imitation",{delays="4,2",continuation=4}},
    {"harmonize",{reference=ref,phrase_ends="7,14,21",regions="home,dominant,subdominant,home",
        cadences="authentic,authentic,authentic,authentic"}},
    {"prolonged",{elaboration="neighbor,unfold,suspension,auto,chromatic,auto,auto,auto,auto"}}
}
math.randomseed(os.time())
for i,row in ipairs(rows) do
    local seeds=math.random(2)==1 and {1,7} or {7,1}
    for j,seed in ipairs(seeds) do
        local c=require("reaform.utils.data").copy(row[2])
        c.profile,c.seed="salzer_schachter_1989",seed
        local r=R.generate(row[1],c)
        assert(r.ok,not r.ok and r.errors[1].details.reason)
        c.candidate=r.data.generated.properties
        assert(R.evaluate(row[1],c).data.evaluation.passed)
        local id=i..(j==1 and "A" or "B")
        key:write(id,"\t",c.cycle or row[1],"\t",seed,"\n")
        for _,e in ipairs(c.candidate.events) do
            out:write(table.concat({id,c.candidate.duration,e.channel,e.start,e.duration,e.pitch,e.velocity},"\t"),"\n")
        end
    end
end
out:close()
key:close()
