local R=require("main")
local S=require("reaform.rulesets.spelling")
local Line=require("reaform.rulesets.line")
local Material=require("reaform.core.material")
local H=require("reaform.rulesets.counterpoint.sonority")
local Figures=require("reaform.rulesets.counterpoint.figures")
local function generate(key,c)
    local result=R.generate(key,c)
    assert(result.ok,key.." "..tostring(result.errors[1] and result.errors[1].details.reason))
    return result.data.generated.properties
end
local function evaluate(key,c)
    local result=R.evaluate(key,c)
    assert(result.ok,key.." could not be evaluated")
    return result.data.evaluation
end
local function finding(e,id)
    for _,d in ipairs(e.metadata.diagnostics) do if d.id==id then return d.detail.positions end end
end
local function run()
    local count=0
    for _,mode in ipairs({"major","minor","dorian","phrygian","lydian","mixolydian"}) do
        for tonic=60,71 do
            local k=Line.state({mode=mode,tonic=tonic},1,1).key
            for p=0,127 do
                local name=S.name(k,p)
                assert(S.read(name)==p,mode.." "..tonic.." "..p.." "..name)
            end
            count=count+1
        end
    end
    local sharp=Line.state({tonic=61,tonic_name="C#"},1,1).key
    local flat=Line.state({tonic=61,tonic_name="Db"},1,1).key
    assert(S.name(sharp,60)=="B#3" and S.name(flat,60)=="C4")
    assert(S.name(sharp,61)=="C#4" and S.name(flat,61)=="Db4")
    assert(S.read("C♭4")==59 and S.read({letter="B",accidental=1,octave=3})==60)
    assert(not S.read("Q4") and not S.read("D#b4") and not S.read("C"))
    assert(not R.generate("cantus",{tonic=60,tonic_name="F#"}).ok)
    local minor=Line.state({tonic=68,tonic_name="G#",mode="minor"},1,1).key
    assert(S.name(minor,67)=="F##4" and S.name(minor,65)=="E#4")
    assert(select(2,S.interval("Ab4","B4"))=="augmented" and select(2,S.interval("G#4","B4"))=="minor")
    count=count+7
    local ref=generate("cantus",{seed=1})
    local spelled=generate("cantus",{tonic=61,tonic_name="Db",seed=1})
    assert(spelled.key_signature=="Db" and spelled.events[1].spelling=="Db4")
    spelled.events[1].spelling="C#4"
    local review=evaluate("cantus",{tonic=61,tonic_name="Db",candidate=spelled})
    assert(not review.passed and finding(review,"pitch.spelling")[1]==1)
    spelled.events[1].spelling=nil
    assert(evaluate("cantus",{tonic=61,tonic_name="Db",candidate=spelled}).passed)
    count=count+3
    local state=Line.state({},4,.25)
    state.beat=1
    for _,slot in ipairs(state.grid) do slot.bar=1 end
    local function consonance(j) return j~=2 end
    assert(Figures.exception(state,{72,71,67,69},4,consonance)=="cambiata")
    assert(Figures.exception(state,{72,71,67,65},4,consonance)==false)
    assert(Figures.exception(state,{72,74,71,72},4,consonance)=="double_neighbor")
    assert(Figures.exception(state,{72,74,71,69},4,consonance)==false)
    assert(not R.generate("species_31",{reference=ref,figure="cambiata"}).ok)
    assert(not R.generate("species_5",{reference=ref,rhythm="unknown"}).ok)
    count=count+6
    for _,key in ipairs({"species_3","species_5","combined"}) do
        for _,figure in ipairs({"cambiata","double_neighbor"}) do
            local c={reference=ref,figure=figure,ratio=4}
            c.candidate=generate(key,c)
            local notes={}
            for _,e in ipairs(c.candidate.events) do
                if e.start>=1 and e.start<2 and e.figure==figure then notes[#notes+1]=e end
            end
            assert(#notes==4 and evaluate(key,c).passed)
            local changed=Material.variation(c.candidate,"shift",{transpose=1}).data
            assert(not changed.key_signature)
            for _,e in ipairs(changed.events) do assert(not e.figure and not e.spelling) end
            notes[4].pitch=notes[3].pitch
            notes[4].spelling=nil
            local bad=evaluate(key,c)
            assert(not bad.passed and finding(bad,"ornament.figure"))
            count=count+1
        end
    end
    for _,key in ipairs({"species_5","combined"}) do
        local c={reference=ref,texture=5,decorate_cadence=true,rhythm="turn, running, halves, quarters, eighths, short_long"}
        local m=generate(key,c)
        local n=0
        for _,e in ipairs(m.events) do if e.figure=="decorated_resolution" then n=n+1 end end
        assert(n==3 and evaluate(key,{reference=ref,texture=5,candidate=m}).passed)
        for _,rhythm in ipairs({"flow","tie,turn,short_long","quarters"}) do
            local candidate=generate(key,{reference=ref,texture=5,rhythm=rhythm})
            local result=evaluate(key,{reference=ref,texture=5,candidate=candidate})
            assert(result.passed)
            assert((finding(result,"ornament.rhythm")~=nil)==(rhythm=="quarters"))
        end
        count=count+4
    end
    assert(H.motion({48,52,57},{50,53,59},true))
    assert(not H.motion({48,52,55},{50,53,57},true))
    assert(not H.motion({48,55,64},{50,54,69},true))
    local c={fit_combined=true,cantus_voice=3,moving_voice=2,texture=4,seed=1}
    local planned=generate("cantus",c)
    c.candidate=planned
    assert(evaluate("cantus",c).passed)
    local settings={reference=planned,cantus_voice=3,moving_voice=2,texture=4}
    settings.candidate=generate("combined",settings)
    assert(evaluate("combined",settings).passed)
    for _,e in ipairs(settings.candidate.events) do
        assert(S.read(e.spelling)==e.pitch)
        if e.channel==2 then assert(e.pitch==planned.events[e.start+1].pitch) end
    end
    return {name="musicianship",count=count+5}
end
return {run=run}
