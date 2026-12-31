-- Default registers and automatic cadence direction. Keep v1's independent
-- matrix separate because its rhythmic grid and accent policy differ.
local R=require("main")
local Data=require("reaform.utils.data")
local function replay(key,opts)
    local original=Data.copy(opts)
    local r=R.generate(key,opts)
    assert(Data.equal(original,opts))
    if not r.ok then return nil,r.errors[1].details.reason end
    local trial=Data.copy(opts)
    trial.candidate=r.data.generated.properties
    assert(R.evaluate(key,trial).data.evaluation.passed,key.." replay")
    for _,e in ipairs(trial.candidate.events) do
        assert(math.abs(e.pitch-opts.tonic)<=19,"Unexpected register expansion")
    end
    return trial.candidate
end
local total=0
for _,row in ipairs({{"major",60,1},{"major",60,4},{"major",65,2},{"minor",62,1},{"dorian",60,3}}) do
    local mode,tonic,seed=table.unpack(row)
    local passed=0
    for cf=1,3 do for mv=1,3 do if cf~=mv then
        for kind=1,6 do
            local c={mode=mode,tonic=tonic,seed=seed,profile="salzer_schachter_1989",
                fit_combined=true,cantus_voice=cf,moving_voice=mv}
            if kind<=4 then c.ratio=kind else c.texture=kind-1 end
            local ref,why=replay("cantus",c)
            if ref then
                c.fit_combined,c.reference,c.seed=nil,ref,1
                assert(replay("combined",c))
                passed=passed+1
            else print("Unresolved",mode,tonic,seed,cf,mv,kind,why) end
        end
    end end end
    print(mode,tonic,seed,passed,"of 36")
    total=total+passed
end
print("Edition planned and evaluated",total,"of 180")
assert(total==180)
