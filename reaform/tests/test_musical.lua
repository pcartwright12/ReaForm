local R=require("main")
local function generate(name,c)
    local r=R.generate(name,c)
    if not r.ok then error(name.." "..((r.errors[1].details or {}).reason or r.errors[1].message)) end
    local m=r.data.generated.properties
    assert(require("reaform.core.material").validate(m).ok)
    c.candidate=m
    local e=R.evaluate(name,c)
    assert(e.ok and e.data.evaluation.passed,"Self-evaluation failed for "..name)
    c.candidate=nil
    return m
end
local function run()
    local count=0
    for _,mode in ipairs({"major","minor","dorian"}) do
        for seed=1,12 do
            local a=generate("cantus",{seed=seed,mode=mode})
            local b=generate("cantus",{seed=seed,mode=mode})
            for i,e in ipairs(a.events) do assert(e.pitch==b.events[i].pitch) end
            count=count+1
        end
    end
    assert(not R.generate("cantus",{length=7}).ok)
    assert(not R.generate("cantus",{low=60,high=60}).ok)
    assert(not R.generate("cantus",{budget=1}).ok)
    local m=generate("cantus",{})
    m.events[1].pitch=61
    assert(not R.evaluate("cantus",{candidate=m}).data.evaluation.passed)
    local Line=require("reaform.rulesets.line")
    local function line(q) return Line.render(Line.state({},#q,1),q,{}) end
    local ref=line({60,62,64,65,64,62,60})
    for _,below in ipairs({false,true}) do
        generate("counterpoint",{reference=ref,below=below,low=48,high=79})
    end
    local function misses(pitches,rule)
        local e=R.evaluate("counterpoint",{reference=ref,candidate=line(pitches)})
        for _,id in ipairs(e.data.evaluation.failed_rule_ids) do if id==rule then return true end end
    end
    assert(misses({67,65,67,69,67,65,72},"FS2-CAD"))
    assert(misses({67,69,67,69,67,71,72},"FS2-PERF"))
    assert(misses({72,74,67,69,67,71,72},"FS2-PERF"))
    assert(misses({62,65,67,69,67,71,72},"FS2-VERT"))
    local seen={}
    for seed=1,32 do
        local row=generate("twelve_tone",{seed=seed})
        local pcs,key={},{}
        for _,e in ipairs(row.events) do
            assert(not pcs[e.pitch%12])
            pcs[e.pitch%12]=true
            key[#key+1]=e.pitch
        end
        seen[table.concat(key,",")]=true
    end
    local distinct=0
    for _ in pairs(seen) do distinct=distinct+1 end
    assert(distinct>24)
    local row=generate("twelve_tone",{})
    row.events[2].pitch=row.events[1].pitch+12
    for _,level in ipairs({"error","off","warning","info","preference"}) do
        local report=R.evaluate("twelve_tone",{candidate=row,rules={["row.unique"]={level=level,weight=3}}}).data.evaluation
        assert(report.passed==(level~="error"))
        if level=="warning" then assert(report.score==-3 and report.classification=="soft_warning") end
        if level=="info" then assert(report.classification=="advisory_notice") end
        if level=="off" then assert(#report.metadata.diagnostics==0) end
    end
    for kind,size in pairs({[2]=19,[3]=37,[4]=10,[5]=25,[31]=28}) do
        local m=generate("species_"..kind,{})
        assert(#m.events==size,kind.." got "..#m.events)
        assert(m.duration==10 and m.events[#m.events].duration==1)
    end
    local function rejects(key,c,id)
        local e=R.evaluate(key,c)
        assert(e.ok,key.." validation crashed")
        for _,failed in ipairs(e.data.evaluation.failed_rule_ids) do if failed==id then return end end
        error("Expected "..id)
    end
    local fourth=generate("species_4",{})
    assert(fourth.events[1].start==0.5 and fourth.events[1].duration==1)
    fourth.events[1].pitch=72
    fourth.events[2].pitch=74
    rejects("species_4",{candidate=fourth},"FO2-SUS")
    fourth.events[1].duration=0.5
    assert(not R.evaluate("species_4",{candidate=fourth}).ok)
    local second=generate("species_2",{})
    second.events[2].pitch=62
    rejects("species_2",{candidate=second},"SS2-VERT")
    local third=generate("species_3",{})
    third.events[1].pitch=66
    rejects("species_3",{candidate=third},"TS2-DIS")
    local fifth=generate("species_5",{})
    local eighth=false
    for _,event in ipairs(fifth.events) do if event.duration==0.125 then eighth=true end end
    assert(eighth and fifth.events[1].start==0.5)
    for ratio=1,4 do
        local combined=generate("combined",{ratio=ratio})
        assert(#combined.events==21+9*ratio)
        combined.events[1].pitch=80
        rejects("combined",{candidate=combined,ratio=ratio},"VOICE-CROSS-1")
    end
    local satb=generate("chorale",{})
    assert(#satb.events==16)
    satb.events[1].pitch=49
    rejects("chorale",{candidate=satb},"satb.triad")
    local custom=generate("chorale",{degrees={1,6,4,5,1},beat=2})
    assert(custom.duration==10 and #custom.events==20)
    assert(not R.generate("chorale",{degrees={0}}).ok)
    for n=8,16 do
        local line_result=generate("cantus",{length=n,seed=3,beat=2})
        assert(#line_result.events==n and line_result.duration==2*n)
        assert(line_result.events[n-1].pitch==62)
    end
    local unrestricted=generate("cantus",{low=60,high=60,rules={range={level="off"}}})
    rejects("cantus",{candidate=unrestricted,low=60,high=60},"range")
    local disabled=generate("twelve_tone",{rules={["row.unique"]={level="off"}}})
    rejects("twelve_tone",{candidate=disabled},"row.unique")
    for _,texture in ipairs({4,5}) do
        local result=generate("combined",{texture=texture})
        assert(#result.events==(texture==4 and 30 or 45))
        assert(result.events[3].channel==2 and result.events[3].start==0.5)
    end
    return {name="musical",count=count+78}
end
return {run=run}
