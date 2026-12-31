local R=require("main")
local graph=require("reaform.tests.test_parity_release").graph
local Data=require("reaform.utils.data")
local profile="salzer_schachter_1989"
local function rejected(key,c,ref,m,id)
    local t=Data.copy(c)
    t.reference,t.candidate=ref,m
    local r=R.evaluate(key,t)
    assert(r.ok and not r.data.evaluation.passed)
    for _,d in ipairs(r.data.evaluation.metadata.diagnostics) do
        if d.id==id and #d.detail.positions>0 then return end
    end
    error("Expected "..id)
end
local function imitation(ref)
    local count=0
    for _,c in ipairs({{answer="strict",entries="0,7,14,21"},{answer="tonal",entries="0,4"},
        {answer="inversion"},{entries="0,-7",timing="augmentation"},{timing="diminution"},
        {entry_delay=2,entries="0,7"}}) do
        c.seed,c.profile=1,profile
        local m=graph("imitation",c,ref)
        local v=c.entries=="0,-7" and 0 or 1
        local notes={}
        for _,e in ipairs(m.events) do if e.channel==v then notes[#notes+1]=e end end
        assert(notes[1].start==(c.entry_delay or 4))
        local rate=c.timing=="augmentation" and 2 or c.timing=="diminution" and .5 or 1
        for j=1,4 do
            assert(notes[j].duration==rate)
            if c.answer=="strict" then assert(notes[j].pitch==ref.events[j].pitch+12) end
        end
        if c.answer=="inversion" then assert((notes[2].pitch-notes[1].pitch)*(ref.events[2].pitch-ref.events[1].pitch)<0) end
        notes[2].pitch=notes[2].pitch+1
        rejected("imitation",c,ref,m,"imitation.entry")
        count=count+1
    end
    local Study=require("reaform.rulesets.counterpoint.study")
    local s=Study.source({reference=ref})
    assert(Study.answer(s,67,60,4,"tonal")==72 and Study.answer(s,67,60,4,"strict")==74)
    graph("combined",{profile=profile,seed=1,pair="5+5",imitate=true,answer_bars=2},ref)
    return count+2
end
local function prolonged(ref)
    local spec=R.load_ruleset("prolonged")
    local n=0
    for _,name in ipairs({"auto","neighbor","chromatic","alternation","unfold","dominant","suspension","passing"}) do
        local plan,source={},ref
        for j=1,10 do plan[j]="plain" end
        if name=="suspension" then plan[3]=name
        elseif name=="dominant" then plan[1]=name
        elseif name=="passing" then
            source=Data.copy(ref)
            source.events[2].pitch=64
            source.events[2].spelling=nil
            plan[1]=name
        else plan={name} end
        local c={profile=profile,seed=1,elaboration=table.concat(plan,",")}
        local m=graph("prolonged",c,source)
        local reduced=spec.reduce({reference=source,elaboration=c.elaboration},m)
        assert(#reduced.events==3*#source.events)
        for i,e in ipairs(source.events) do
            local top=reduced.events[i*3]
            assert(top.pitch==e.pitch and top.start==e.start and top.duration==e.duration)
        end
        if name=="suspension" then
            local held
            for _,e in ipairs(m.events) do
                if e.channel==1 and e.start<2 and e.start+e.duration>2 then held=e end
            end
            local split=Data.copy(assert(held))
            split.id,split.start,split.duration="reattack",2,held.start+held.duration-2
            held.duration=2-held.start
            m.events[#m.events+1]=split
            rejected("prolonged",c,source,m,"prolonged.surface")
        elseif name=="neighbor" then
            for _,e in ipairs(m.events) do if e.start==.5 and e.channel==2 then e.pitch=e.pitch+5 end end
            rejected("prolonged",c,source,m,"prolonged.surface")
        end
        n=n+1
    end
    return n
end
local function chorales()
    local Line=require("reaform.rulesets.line")
    local cases={
        {{60,62,64,62,67,69,71,72,71,69,67,65,64,62,60},"4,8","half,authentic,authentic"},
        {{60,62,64,69,67,65,64,62,60},"5","dominant,authentic"},
        {{62,64,65,67,69,67,65,64,62},"","picardy","minor"},
        {{60,62,64,65,67,69,67,65,64,62,60},"6","deceptive,authentic"},
        {{60,62,64,65,64,65,60},"","plagal"},
        {{60,62,64,71,69,67,65,64,62,60},"5","relative,authentic"},
    }
    local figures={}
    for j,row in ipairs(cases) do
        local notes,ends,cad,mode=table.unpack(row)
        local c={profile=profile,seed=1,tonic=mode and 62 or 60,mode=mode,phrase_ends=ends,cadences=cad}
        local ref=Line.render(Line.state(c,#notes,1),notes,{})
        local m=graph("harmonize",c,ref)
        local top,goals,third={},{}
        for _,e in ipairs(m.events) do
            if e.channel==3 then
                top[#top+1]=e
                if e.fermata then goals[#goals+1]=e.cadence end
                assert(e.harmony and e.start==#top-1 and e.duration==1 and e.pitch==notes[#top])
            end
            if e.start+e.duration==m.duration and e.pitch%12==6 and e.spelling:match("^F#") then third=true end
            if e.figure then figures[e.figure]=true end
        end
        assert(#top==#notes and table.concat(goals,",")==cad)
        if mode then assert(third,"Raised third in D minor") end
        if j==1 then
            top[5].pitch=top[5].pitch-1
            rejected("harmonize",c,ref,m,"chorale.melody")
            c.figuration="plain"
            graph("harmonize",c,ref)
            c.figuration="suspensions"
            local ties=graph("harmonize",c,ref)
            for _,event in ipairs(ties.events) do if event.figure then figures[event.figure]=true end end
            c.phrase_ends="8,4"
            c.reference=ref
            assert(not R.generate("harmonize",c).ok)
        end
    end
    assert(figures.passing and figures.suspension and figures.resolution)
    return #cases+4
end
local function run()
    local ref=R.generate("cantus",{seed=3,profile=profile}).data.generated.properties
    local count=imitation(ref)+prolonged(ref)+chorales()
    return {name="Advanced studies",count=count}
end
return {run=run}
