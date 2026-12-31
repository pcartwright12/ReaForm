-- Original exercises only. Solo the moving voice before the full texture.
local R=require("main")
local Audio=require("reaform.engine.audition_audio")
local Data=require("reaform.utils.data")
for _,texture in ipairs({4,5}) do
    local c={seed=1,profile="textbook_v1",texture=texture,cantus_voice=texture==4 and 3 or 2,
        moving_voice=texture==4 and 2 or 3,decorate_cadence=texture==5}
    c.fit_combined=true
    local ref=assert(R.generate("cantus",c).data.generated.properties)
    c.fit_combined,c.reference=nil,ref
    local m=assert(R.generate("combined",c).data.generated.properties)
    c.candidate=m
    assert(R.evaluate("combined",c).data.evaluation.passed)
    local exercise={id="review",events={},duration=2*m.duration+1}
    for _,e in ipairs(m.events) do
        if e.channel==c.moving_voice-1 then
            exercise.events[#exercise.events+1]=e
            print(texture,e.start,e.duration,e.spelling,e.figure or "")
        end
    end
    for _,e in ipairs(m.events) do
        local note=Data.copy(e)
        note.start=note.start+m.duration+1
        note.id="full-"..note.id
        exercise.events[#exercise.events+1]=note
    end
    local plan=assert(Audio.plan(exercise,96))
    for i,v in ipairs(plan.voices) do
        local channel=exercise.events[i].channel
        v.overtone=({.08,.48,.22})[channel+1]
        if channel==c.moving_voice-1 then v.gain0=v.gain0*1.25 end
    end
    local file=assert(io.open("output/parity-"..texture..".wav","wb"))
    Audio.write(plan,file,function() end)
    file:close()
    -- Measure the solo's fundamental from rising zero crossings. The second
    -- harmonic is below half amplitude, so it adds no crossings.
    local input=assert(io.open("output/parity-"..texture..".wav","rb"))
    local wav=input:read("*a")
    input:close()
    assert(#wav==44+plan.length*2)
    local peak,solo,mix,checked,largest=0,0,0,0,0
    for index=0,plan.length-1 do
        local x=string.unpack("<i2",wav,45+index*2)
        peak=math.max(peak,math.abs(x))
        if index<200000 then solo=solo+x*x
        elseif index>=220000 then mix=mix+x*x
        else assert(x==0,"Expected separation between passes") end
    end
    for _,e in ipairs(exercise.events) do
        if e.start>=m.duration then break end
        local first,last,n,prev=nil,nil,0,0
        for i=math.floor(e.start*20000)+128,math.floor((e.start+e.duration)*20000)-385 do
            local x=string.unpack("<i2",wav,45+i*2)
            if x>0 and prev<=0 and i>math.floor(e.start*20000)+128 then
                first=first or i; last=i; n=n+1
            end
            prev=x
        end
        assert(n>2)
        local hz=(n-1)*32000/(last-first)
        local cents=math.abs(1200*math.log(hz/440,2)-100*(e.pitch-69))
        largest=math.max(largest,cents)
        checked=checked+1
    end
    assert(solo>0 and mix>0 and peak<32767 and largest<5)
    print("verified solo notes",checked,"max cents",largest,"peak",peak)
end
