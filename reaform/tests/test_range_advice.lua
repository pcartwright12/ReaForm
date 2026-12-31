local R=require("main")
local Data=require("reaform.utils.data")
local Library=require("reaform.rulesets.library")
local Oracle=require("reaform.tests.support.three_oracle")
local endings=require("reaform.tests.support.cadence_oracle")
local function run()
    local count=0
    for _,row in ipairs({{"major",60,1},{"major",60,4},{"major",65,2},{"minor",62,1},{"dorian",60,3}}) do
        local mode,tonic,seed=table.unpack(row)
        local low,high=tonic-19,tonic+19
        -- Exhaust every split of the extra semitones, including an unchanged
        -- lower bound. Check both cadence directions independently.
        for _,step in ipairs({-1,2}) do
            local delta=step==-1 and 5 or 6
            for total=0,delta do for down=0,total do
                local hits=endings(mode,3,1,19+down,step,19+total-down).legal
                assert((hits>0)==(down==delta))
            end end
            local c={profile="textbook_v1",mode=mode,tonic=tonic,seed=seed,fit_combined=true,
                cantus_voice=3,moving_voice=1,ratio=2}
            if step==2 then c.ascending=false end
            local original=Data.copy(c)
            local r=R.generate("cantus",c)
            local expected=string.format("from MIDI %d to %d (%d semitones)",low,low-delta,delta)
            assert(not r.ok and r.errors[1].details.reason:find(expected,1,true))
            assert(Data.equal(c,original))
            -- Simulate the user explicitly changing only the suggested field.
            c.partner_low=low-delta
            local ref=assert(R.generate("cantus",c).data.generated.properties)
            assert(ref.events[9].pitch==tonic+step)
            c.candidate=ref
            assert(R.evaluate("cantus",c).data.evaluation.passed)
            local op={kind="generate",ruleset="combined",options={seed=1,mode=mode,tonic=tonic,
                profile="textbook_v1",cantus_voice=3,moving_voice=1,ratio=2,low=low,high=high}}
            local before=Data.copy(ref)
            local failed=Library.run(op,ref)
            assert(not failed.ok and failed.errors[1].message:find(expected,1,true))
            assert(op.options.low==low and op.options.high==high and Data.equal(ref,before))
            op.options.low=low-delta
            local m=assert(Library.run(op,ref).data)
            assert(Library.run(op,ref,m).data.evaluation.passed)
            local pitches,min={},128
            for j,e in ipairs(ref.events) do pitches[j]=e.pitch end
            for _,e in ipairs(m.events) do min=math.min(min,e.pitch); assert(e.pitch<=high) end
            assert(min==low-delta)
            Oracle.verify({mode=mode,tonic=tonic,ref=pitches,cf=3,mv=1,kind=2},m)
            count=count+1
        end
    end
    return {name="Minimum range suggestions",count=count}
end
return {run=run}
