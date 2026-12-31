local R=require("main")
local Library=require("reaform.rulesets.library")
local Data=require("reaform.utils.data")
local graph=require("reaform.tests.test_parity_release").graph
local Oracle=require("reaform.tests.support.three_oracle")
local endings=require("reaform.tests.support.cadence_oracle")
local edition="salzer_schachter_1989"

local function accepted(key,c,m)
    local trial=Data.copy(c)
    trial.candidate=m
    local r=R.evaluate(key,trial)
    return r.ok and r.data.evaluation.passed
end
local function generate(key,c)
    local before=Data.copy(c)
    local r=R.generate(key,c)
    assert(r.ok,key.." "..tostring(not r.ok and r.errors[1].details.reason))
    local m=r.data.generated.properties
    assert(Data.equal(c,before) and accepted(key,c,m),key.." failed replay")
    return m
end
local function chord(m,t)
    local q,seen,n={},{},0
    for _,e in ipairs(m.events) do
        if e.start<=t and t<e.start+e.duration then
            q[e.channel+1]=e.pitch
            if not seen[e.pitch%12] then n=n+1; seen[e.pitch%12]=true end
        end
    end
    return q,n
end
local function ranges()
    local count=0
    for _,row in ipairs({{"major",60,1},{"major",60,4},{"major",65,2},{"minor",62,1},{"dorian",60,3}}) do
        local mode,tonic,seed=table.unpack(row)
        for _,direction in ipairs({"auto","down","up"}) do
            local c={profile=edition,mode=mode,tonic=tonic,seed=seed,fit_combined=true,
                cantus_voice=3,moving_voice=1,ratio=2}
            if direction~="auto" then c.ascending=direction=="up" end
            if c.ascending then
                -- With a leading-tone cantus both penultimate sonorities must
                -- be complete. The independent complete-chord oracle applies.
                for total=0,4 do for down=0,total do
                    assert(endings(mode,3,1,19+down,-1,19+total-down).legal==0)
                end end
                local original=Data.copy(c)
                local failed=R.generate("cantus",c)
                assert(not failed.ok and Data.equal(c,original))
                assert(failed.errors[1].details.reason:find("from MIDI "..(tonic-19).." to "..(tonic-24),1,true))
                c.partner_low=tonic-24
            end
            local ref=generate("cantus",c)
            local opts={reference=ref,mode=mode,tonic=tonic,seed=1,profile=edition,
                cantus_voice=3,moving_voice=1,ratio=2,low=c.partner_low}
            local study=generate("combined",opts)
            local pitches={}
            for j,e in ipairs(ref.events) do pitches[j]=e.pitch end
            assert(pitches[9]==tonic+(c.ascending and -1 or 2))
            for _,e in ipairs(study.events) do
                assert(e.pitch>=(c.partner_low or tonic-19) and e.pitch<=tonic+19)
            end
            -- Independently check every chord and transition without the
            -- v1 complete-accent filter. Then test the edition cadence.
            Oracle.verify({mode=mode,tonic=tonic,ref=pitches,cf=3,mv=1,kind=2,legacy=true},study)
            local a,n=chord(study,8)
            local b,k=chord(study,8.5)
            assert(k==3 and a[2]==b[2] and a[3]==b[3] and a[1]~=b[1])
            if c.ascending then assert(n==3)
            else
                assert(n==2 and (b[1]-tonic)%12==11 and chord(study,9)[1]==b[1]+1)
                opts.profile="textbook_v1"
                assert(not accepted("combined",opts,study))
            end
            count=count+1
        end
    end
    return count
end
local function run()
    local count=ranges()
    local Line=require("reaform.rulesets.line")
    local opening={seed=6,profile=edition,reference=Line.render(Line.state({},8,1),{60,59,57,60,64,65,62,60},{})}
    local upper=generate("counterpoint",opening)
    assert(upper.events[1].pitch==60)
    opening.profile="textbook_v1"
    assert(not accepted("counterpoint",opening,upper))
    local alt={profile=edition,mode="minor",tonic=62,seed=1,cantus_voice=1,moving_voice=3,ratio=2,fit_combined=true}
    assert(generate("cantus",alt).events[9].pitch==61)
    alt.ascending=false
    local locked=R.generate("cantus",alt)
    assert(not locked.ok and locked.errors[1].details.reason:find("descending approach",1,true))
    count=count+3
    local ref=generate("cantus",{seed=3,profile=edition})
    local function check(key,c)
        c.seed,c.profile=1,edition
        assert(Library.valid_options(c))
        local m=graph(key,c,ref)
        count=count+1
        return m
    end
    for _,kind in ipairs({2,3}) do
        local unit=kind==2 and .5 or .25
        assert(check("species_"..kind,{pickup=true}).events[1].start==unit)
        local trio=check("combined",{pickup=true,ratio=1/unit})
        assert(not chord(trio,0)[3] and chord(trio,unit)[3])
    end
    for _,beat in ipairs({1,3}) do
        local m=check("species_3",{figure="ascending_cambiata",figure_bar=2,figure_beat=beat})
        local i=4+beat
        local e=m.events
        assert(e[i].figure=="cambiata" and e[i].pitch<e[i+1].pitch and e[i+1].pitch<e[i+2].pitch
            and e[i+2].pitch>e[i+3].pitch)
        assert(not accepted("species_3",{reference=ref,profile="textbook_v1"},m))
    end
    local fourth=check("species_4",{break_bar=4})
    assert(fourth.events[3].duration==.5 and fourth.events[4].start==3 and fourth.events[5].duration==1)
    assert(not accepted("species_4",{reference=ref,profile="textbook_v1"},fourth))
    check("combined",{texture=4,break_bar=4})
    for _,name in ipairs({"short_long","turn","running","eighths"}) do
        assert(not R.generate("species_5",{reference=ref,profile=edition,rhythm=name}).ok)
        count=count+1
    end
    local old=generate("species_5",{reference=ref,seed=1,profile="textbook_v1"})
    assert(not accepted("species_5",{reference=ref,profile=edition},old))
    check("species_5",{rhythm="tied_quarters,quarters"})
    check("species_5",{rhythm="early_pair,late_pair"})
    check("species_5",{rhythm="flow"})
    check("species_5",{})
    check("combined",{texture=5})
    check("combined",{pair="5+5"})
    local crossing=check("combined",{cantus_voice=3,moving_voice=2,ratio=4,cross_bar=4})
    for i=0,3 do
        local a=chord(crossing,3+i/4)
        assert(a[2]<a[1] and a[1]<a[3])
    end
    assert(not accepted("combined",{reference=ref,profile=edition,ratio=4,cantus_voice=3,moving_voice=2},crossing))
    for _,pair in ipairs({"2+2","2+3","2+4","3+4","5+5"}) do
        local study=check("combined",{pair=pair,imitate=pair=="5+5"})
        local attacks={0,0,0}
        for _,e in ipairs(study.events) do attacks[e.channel+1]=attacks[e.channel+1]+1 end
        assert(attacks[2]==10 and attacks[3]>10 and attacks[1]>=10)
        if pair=="5+5" then
            assert(not chord(study,0)[1] and chord(study,1)[1])
            local a=chord(study,.5)[3]-chord(study,0)[3]
            local b=chord(study,1.5)[1]-chord(study,1)[1]
            assert(a*b>0 and math.abs(math.abs(a)-math.abs(b))<=1)
        end
    end
    return {name="Salzer and Schachter 1989",count=count}
end
return {run=run}
