local R=require("main")
local graph=require("reaform.tests.test_parity_release").graph
local Data=require("reaform.utils.data")
local index=require("reaform.rulesets.counterpoint.history_index")
local function voices(m)
    local parts={}
    for _,e in ipairs(m.events) do
        local v=e.channel+1
        parts[v]=parts[v] or {}
        table.insert(parts[v],e)
    end
    return table.unpack(parts)
end
local function at(m,t,v)
    for _,e in ipairs(m.events) do
        if e.channel==v-1 and e.start<=t and t<e.start+e.duration then return e end
    end
    error("Missing sounding voice "..v.." at "..t)
end
local function run()
    assert(#index==20)
    local fingerprints={}
    for i=1,#index do
        local c={example=i,seed=1,profile="salzer_schachter_1989"}
        local m=graph("historical",c)
        local a,b,d,e=voices(m)
        local signature={}
        for _,note in ipairs(m.events) do
            signature[#signature+1]={note.channel,note.pitch,note.start,note.duration}
        end
        local hash=Data.fingerprint(signature)
        assert(not fingerprints[hash],"Duplicate study")
        fingerprints[hash]=true
        if i==1 then
            assert(a[1].pitch<b[1].pitch and a[5].pitch>b[5].pitch)
        elseif i==2 then
            for j=1,8 do
                assert(d[j].start-a[j].start==1.5 and e[j].start-b[j].start==1.5)
                assert(math.abs(d[j].pitch-a[j].pitch-8.5)==.5 and math.abs(e[j].pitch-b[j].pitch-8.5)==.5)
            end
        elseif i==3 or i==6 or i==7 then
            for j=1,3 do
                local delta=b[5+j].pitch-b[j].pitch
                if i==7 then assert(delta==3 or delta==4) else assert(delta==(i==6 and 12 or 0)) end
            end
        elseif i==4 then assert(b[1].pitch-b[10].pitch==5)
        elseif i==5 then assert(b[1].start==1.5 and d[1].start==3)
        elseif i==8 then
            for j=5,12 do assert(a[j].pitch==a[j-4].pitch) end
            for _,t in ipairs({3,6}) do assert(at(m,t,2).start<t) end
        elseif i==9 or i==10 then
            assert(not b and #a==25)
            assert((a[1].pitch==a[4].pitch)==(i==10))
        elseif i==11 then
            for j=1,5,2 do assert((a[j+1].pitch-a[j].pitch)%12==5 and b[j+1].pitch==b[j].pitch+1) end
        elseif i==12 or i==18 then
            assert(a[#a-1].pitch-a[#a].pitch==7)
            if i==18 then for j=1,#a-1 do assert(a[j].pitch==a[1].pitch) end end
        elseif i==13 then assert(a[5].pitch-a[1].pitch==7)
        elseif i==14 or i==15 or i==16 or i==19 then
            local hits=0
            for _,note in ipairs(m.events) do
                if note.figure=="resolution" and note.channel==(i==16 and 0 or 1) then
                    local held=at(m,note.start-.01,note.channel+1)
                    assert(held.start<note.start-.5 and held.pitch>note.pitch and held.pitch-note.pitch<=2)
                    hits=hits+1
                end
            end
            assert(hits==4)
        elseif i==17 then
            for j=1,6 do
                local part=j<=3 and 3 or 2
                local t=(j-1)*1.5
                assert((at(m,t,part).pitch-at(m,t,1).pitch)%12==7)
                assert(at(m,t+.75,part).pitch>at(m,t,part).pitch)
            end
        elseif i==20 then
            for j=1,6 do assert(((j==3 or j==4) and b[j] or d[j]).pitch-a[j].pitch==15) end
            assert(a[7].pitch%12==1)
        end
        local changed=Data.copy(m)
        changed.events[1].pitch=changed.events[1].pitch+6
        local bad=R.evaluate("historical",{example=i,candidate=changed})
        assert(bad.ok and not bad.data.evaluation.passed,"Mutation "..i)
        local alternate={example=i,mode="minor",tonic=62,seed=8}
        alternate.candidate=assert(R.generate("historical",alternate).data).generated.properties
        assert(R.evaluate("historical",alternate).data.evaluation.passed)
    end
    return {name="Chapter 10 historical techniques",count=#index}
end
return {run=run}
