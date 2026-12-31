local graph=require("reaform.tests.test_parity_release").graph
local L=require("reaform.rulesets.line")
local R=require("main")
local function run()
    local notes={60,64,67,69,67,64,66,69,67, 67,71,72,69,67,66,67,62,60}
    local ref=L.render(L.state({},#notes,1),notes,{})
    local c={seed=1,profile="salzer_schachter_1989",regions="dominant,home",phrase_ends="9",
        pivots="4,12",applied="15",sustain="2",cadences="authentic,authentic"}
    local m=graph("harmonize",c,ref)
    local top={}
    for _,e in ipairs(m.events) do
        if e.channel==3 then top[e.start+1]=e; assert(e.pitch==notes[e.start+1]) end
    end
    assert(top[4].pivot and top[12].pivot and top[3].region=="home" and top[4].region=="dominant")
    assert(top[11].region=="dominant" and top[12].region=="home")
    assert(top[15].harmony:find("V/V") and top[15].spelling:find("F#") and top[16].harmony:find("V"))
    assert(top[1].harmony=="I" and top[2].harmony:match("^I6?$"))
    c.reference,c.pivots=ref,"8"
    assert(not R.generate("harmonize",c).ok)
    return {name="Common chords, rhythmic holds and secondary dominant",count=5}
end
return {run=run}
