local R=require("main")
local Data=require("reaform.utils.data")
local Oracle=require("reaform.tests.support.three_oracle")
local endings=require("reaform.tests.support.cadence_oracle")
local Library=require("reaform.rulesets.library")
-- Frozen from the nine pre-fix default-register limits.
local trials={
    {"major",60,1,3,1,2},{"major",60,4,3,1,2},{"major",65,2,3,1,2},
    {"minor",62,1,3,1,2},{"dorian",60,3,3,1,2},
    {"minor",62,1,1,2,2},{"minor",62,1,1,3,2},
    {"dorian",60,3,1,2,2},{"dorian",60,3,3,1,5},
}
local function verify(c,kind,ref)
    local pitches={}
    for i,e in ipairs(ref.events) do pitches[i]=e.pitch end
    assert(#pitches==10 and pitches[10]==c.tonic)
    assert(pitches[9]==c.tonic+(c.mode=="minor" and -1 or 2))
    local review=Data.copy(c)
    review.candidate=ref
    assert(R.evaluate("cantus",review).data.evaluation.passed)
    local op={kind="generate",ruleset="combined",options=Data.copy(c)}
    op.options.fit_combined=nil
    op.options.seed=1
    local before=Data.copy(ref)
    local m=assert(Library.run(op,ref).data)
    assert(Data.equal(before,ref))
    assert(Library.run(op,ref,m).data.evaluation.passed)
    for _,e in ipairs(m.events) do
        assert(math.abs(e.pitch-c.tonic)<=19)
        if e.channel==c.cantus_voice-1 then assert(pitches[1+e.start]==e.pitch) end
    end
    Oracle.verify({mode=c.mode,tonic=c.tonic,cf=c.cantus_voice,mv=c.moving_voice,kind=kind,ref=pitches},m)
end
local function run()
    local solved,impossible=0,0
    for _,row in ipairs(trials) do
        local mode,tonic,seed,cf,mv,kind=table.unpack(row)
        local c={profile="textbook_v1",fit_combined=true,seed=seed,mode=mode,tonic=tonic,
            cantus_voice=cf,moving_voice=mv}
        if kind==2 then c.ratio=2 else c.texture=4 end
        local original=Data.copy(c)
        local result=R.generate("cantus",c)
        assert(Data.equal(c,original))
        if cf==3 and kind==2 then
            assert(not result.ok and result.errors[1].details.reason:find("No legal 2:1 cadence with either approach",1,true))
            for _,step in ipairs({2,-1}) do
                assert(endings(mode,cf,mv,19,step).legal==0)
            end
            assert(endings(mode,cf,mv,29).legal>0)
            impossible=impossible+1
        else
            assert(result.ok)
            local ref=result.data.generated.properties
            verify(c,kind,ref)
            assert(Data.equal(ref,R.generate("cantus",c).data.generated.properties))
            if mode=="minor" then
                assert(endings(mode,cf,mv,19).legal==0 and endings(mode,cf,mv,19,-1).legal>0)
                c.ascending=false
                local locked=R.generate("cantus",c)
                assert(not locked.ok and locked.errors[1].details.reason:find("descending approach",1,true))
                c.ascending=true
                assert(Data.equal(ref,R.generate("cantus",c).data.generated.properties))
            else
                c.ascending=false
                assert(Data.equal(ref,R.generate("cantus",c).data.generated.properties))
            end
            solved=solved+1
        end
    end
    assert(solved==4 and impossible==5)
    return {name="Default-range planning",count=#trials}
end
return {run=run}
