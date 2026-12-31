local R=require("main")
local Line=require("reaform.rulesets.line")
local V=require("reaform.rulesets.counterpoint.voice")
local H=require("reaform.rulesets.counterpoint.sonority")
local Data=require("reaform.utils.data")
local fixtures=require("reaform.tests.support.reafux_first")
local function material(pitches)
    return Line.render(Line.state({},#pitches,1),pitches,{})
end
local function evaluate(key,c)
    local r=R.evaluate(key,c)
    assert(r.ok,key.." evaluation failed")
    local findings={}
    for _,item in ipairs(r.data.evaluation.metadata.diagnostics) do findings[item.id]=item.detail.positions end
    return r.data.evaluation.passed,findings
end
local function generate(key,c)
    local r=R.generate(key,c)
    assert(r.ok,key.." failed to generate")
    return r.data.generated.properties
end
local function run()
    local tests=0
    for seed,row in pairs(fixtures) do
        local passed,f=evaluate("counterpoint",{reference=material(row[1]),candidate=material(row[2])})
        assert(not passed and f["FS2-RHY"] and f["CF-MEL-1"])
        assert((f["FS2-REG"]~=nil)==(seed~=4))
        assert((f["FS2-CAD"]~=nil)==(seed~=4))
        if seed==3 then assert(f["FS2-OPEN"] and f["FS2-MOTION"]) end
        tests=tests+1
    end
    local cf=material(fixtures[4][1])
    assert(evaluate("cantus",{candidate=cf}),"An ascending minor sixth is legal")
    local cp=material(fixtures[4][2])
    for _,i in ipairs({6,3}) do
        cp.events[i-1].duration=2
        table.remove(cp.events,i)
    end
    assert(evaluate("counterpoint",{reference=cf,candidate=cp}),"Two true ties should pass")
    cp.events[2].duration=3
    assert(not R.evaluate("counterpoint",{reference=cf,candidate=cp}).ok)
    tests=tests+3
    for _,case in ipairs({{71,69,60,"7-6"},{65,64,60,"4-3"},{74,72,60,"9-8"},
        {58,56,60,"2-3"},{46,44,60,"9-10"},{71,72,60},{71,67,60},{66,65,60},{62,60,60}}) do
        assert(V.suspension(case[1],case[2],case[3])==case[4])
        tests=tests+1
    end
    for _,case in ipairs({{{60,64,67},"major"},{{60,63,67},"minor"},{{64,67,72},"major6"},
        {{63,67,72},"minor6"},{{62,65,71},"diminished6"},{{59,62,65}},{{60,64,68}},{{55,60,64}}}) do
        assert(H.classify(case[1])==case[2])
        tests=tests+1
    end
    assert(not H.motion({48,55,64},{50,57,65},true))
    assert(not H.motion({48,55,64},{50,54,69},true))
    assert(H.penultimate({55,62,71},60) and not H.penultimate({55,62,67},60))
    tests=tests+3
    for _,mode in ipairs({"major","minor","dorian"}) do
        for _,side in ipairs({"above","below"}) do
            local options={fit_fourth=side,mode=mode,seed=8}
            local ref=generate("cantus",options)
            local original=Data.copy(ref)
            local c={reference=ref,mode=mode,below=side=="below",seed=9}
            local line=generate("species_4",c)
            assert(Data.equal(original,ref))
            c.candidate=line
            assert(evaluate("species_4",c))
            local n=#line.events
            assert(line.events[1].start==0.5 and line.events[n-1].duration==0.5)
            assert(line.events[n-1].pitch%12==11 and line.events[n].pitch%12==0)
            for i=1,n-2 do
                local e=line.events[i]
                assert(e.start==i-0.5 and e.duration==1)
                assert(V.consonant(e.pitch-ref.events[i].pitch))
                local support=ref.events[i+1].pitch
                if not V.consonant(e.pitch-support) then
                    assert(line.events[i+1].pitch<e.pitch and e.pitch-line.events[i+1].pitch<=2)
                end
            end
            tests=tests+1
        end
    end
    for _,mode in ipairs({"minor","major"}) do
        local m=generate("cantus",{ascending=true,mode=mode,seed=3})
        assert(m.events[9].pitch==59 and evaluate("cantus",{candidate=m,mode=mode}))
        tests=tests+1
    end
    for _,ranks in ipairs({{1,2},{1,3},{2,1},{2,3},{3,2}}) do
        local c={cantus_voice=ranks[1],moving_voice=ranks[2]}
        c.candidate=generate("combined",c)
        assert(evaluate("combined",c))
        tests=tests+1
    end
    assert(not R.generate("combined",{cantus_voice=1,moving_voice=1}).ok)
    local oracle=require("reaform.tests.support.fourth_oracle")
    for seed,pitches in ipairs(require("reaform.tests.support.fourth_references")) do
        for _,below in ipairs({false,true}) do
            local expected=oracle(pitches,not below)>0
            local r=R.generate("species_4",{reference=material(pitches),below=below,seed=seed})
            assert(r.ok==expected,"Fourth species feasibility disagrees at seed "..seed)
            if not r.ok then assert(r.errors[1].details.reason:find("No solution",1,true)) end
            tests=tests+1
        end
    end
    return {name="textbook",count=tests+1}
end
return {run=run}
