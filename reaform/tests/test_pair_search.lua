local R=require("main")
local graph=require("reaform.tests.test_parity_release").graph
local Data=require("reaform.utils.data")
local profile="salzer_schachter_1989"
local function run()
    local spec=R.load_ruleset("combined")
    local function input(mode,pair,cf,moving)
        local ref=R.generate("cantus",{mode=mode,profile=profile,seed=3}).data.generated.properties
        return {profile=profile,seed=1,interaction=true,pair=pair,mode=mode,
            cantus_voice=cf,moving_voice=moving},ref
    end
    for _,case in ipairs({{"mixolydian","2+4",2,3},{"major","3+4",2,1},
        {"mixolydian","3+4",2,1},{"major","5+5",3,1}}) do
        local c,ref=input(table.unpack(case))
        local saved=Data.copy(ref)
        local m=graph("combined",c,ref)
        assert(Data.equal(ref,saved) and not c.low and not c.high and not c.rules)
        local count=0
        for _,e in ipairs(m.events) do
            if e.channel+1==c.cantus_voice then
                count=count+1
                local original=ref.events[count]
                assert(e.pitch==original.pitch and e.start==original.start and e.duration==original.duration)
            else assert(e.pitch>=41 and e.pitch<=79) end
        end
        assert(count==#ref.events)
    end
    for _,pair in ipairs({"2+4","3+4","2+2","2+3","5+5"}) do
        local c,ref=input("phrygian",pair,2,1)
        c.reference=ref
        local m,stats=spec.pair_feasibility(c)
        assert(not m and stats.empty and stats.states==0)
    end
    local c,ref=input("major","2+4",1,2)
    c.reference=ref
    local m,stats=spec.pair_feasibility(c)
    assert(not m and stats.proof=="local" and stats.states>0)
    c.budget=1
    assert(not pcall(spec.pair_feasibility,c))
    c.budget,c.rules=nil,{["combined.motion"]={level="warning"}}
    assert(not pcall(spec.pair_feasibility,c))
    return {name="Chapter 9 exact pair search",count=12}
end
return {run=run}
