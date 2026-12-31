return function(T,add)
local I,N,C=T.int,T.num,T.pick
local seed=I("seed","Seed",42,0,2147483647)
local channel=I("channel","MIDI channel",1,1,16)
local beat=N("beat","Pulse length in beats",1,0.001,1024)
local width=N("beats","Phrase length in beats",4,0.001,1024)
add("timing_humanize","Timing humanization",{N("amount","Maximum shift in beats",0.025,0,16),seed,C("group","Move",{"Chords","Notes"})},
    "Apply repeatable onset jitter without changing note lengths.",function(m,line,s)
    local random=T.random(s.seed)
    local last,delta
    for _,n in ipairs(line) do
        if last~=n.start or s.group=="Notes" then delta=(random()*2-1)*s.amount end
        last=n.start
        local a=math.max(0,n.start+delta)
        T.timing(n,a,n.duration)
        m.duration=math.max(m.duration,a+n.duration)
    end
end)
add("velocity_humanize","Velocity humanization",{I("amount","Maximum velocity change",8,0,126),seed},
    "Vary each velocity independently with a repeatable seed.",function(_,line,s)
    local random=T.random(s.seed)
    for _,n in ipairs(line) do T.velocity(n,n.velocity+math.floor(random()*(2*s.amount+1))-s.amount) end
end)
add("swing","Swing",{beat,N("percent","First half (%)",66.6666667,1,99)},
    "Move the midpoint of each pulse. 50% gives straight subdivisions.",function(m,line,s,_,paired)
    T.warp(m,line,paired,function(t)
        local x=t%s.beat/s.beat
        return t+s.beat*2*math.min(x,1-x)*(s.percent/100-0.5)
    end)
end)
add("rubato","Rubato",{width,N("amount","Midphrase delay (% of phrase)",8,-30,30)},
    "Bend time smoothly inside each phrase, keeping phrase endpoints fixed.",function(m,line,s,_,paired)
    local length=m.duration
    T.warp(m,line,paired,function(t)
        if t<=0 or t>=length then return t end
        local a=math.floor(t/s.beats)*s.beats
        local span=math.min(length-a,s.beats)
        return t+span*s.amount/100*math.sin(math.pi*(t-a)/span)^2
    end)
end)
add("agogic","Agogic accents",{beat,N("amount","Accent extension (%)",15,0,300)},
    "Lengthen notes on the pulse without moving subsequent attacks.",function(m,line,s)
    for _,n in ipairs(line) do
        if math.abs(n.start/s.beat-T.round(n.start/s.beat))<1e-6 then
            local d=n.duration*(1+s.amount/100)
            T.timing(n,n.start,d)
            m.duration=math.max(m.duration,n.start+d)
        end
    end
end)
add("phrase_dynamics","Phrase-sensitive dynamics",{width,I("start","Start (%)",80,1,400),I("peak","Peak (%)",120,1,400),I("finish","End (%)",65,1,400)},
    "Shape a velocity arch over each assigned phrase or a fallback beat window.",function(m,line,s)
    local spans=T.spans(m,s.beats)
    local i=1
    for _,n in ipairs(line) do
        while spans[i] and n.start>=spans[i].start+spans[i].duration do i=i+1 end
        local p=spans[i]
        if p and n.start>=p.start then
            local x=(n.start-p.start)/p.duration
            local level=x<0.5 and s.start+2*x*(s.peak-s.start) or s.peak+2*(x-0.5)*(s.finish-s.peak)
            T.velocity(n,n.velocity*level/100)
        end
    end
end)
local function samples(m,step,fn)
    local count=math.ceil(m.duration/step)
    assert(count<100000,"Choose a larger sample spacing")
    for i=0,count do fn(math.min(m.duration,i*step),i==count) end
end
add("cc_shape","MIDI CC shaping",{channel,I("cc","Controller",11,0,119),T.text("values","Curve values (0–127)","64 110 70"),N("step","Sample spacing in beats",0.125,0.001,32)},
    "Replace this channel's controller with a linear curve through the entered values.",function(m,_,s,remove)
    local values=T.list(s.values,0,127)
    local write=T.writer(m,"cc")
    local prefix=("%02x%02x"):format(175+s.channel,s.cc)
    for _,e in ipairs(m.events) do
        if e.kind=="midi" and e.message_hex:sub(1,4):lower()==prefix then remove({on=e}) end
    end
    samples(m,s.step,function(t)
        local x=t/math.max(m.duration,1e-10)*(#values-1)
        local i=math.floor(x)+1
        local v=values[i]+(x-i+1)*((values[i+1] or values[i])-values[i])
        T.message(write,t,175+s.channel,s.cc,T.round(v))
    end)
end)
add("sustain","Sustain pedal generation",{channel,beat,I("gate","Pedal down (%)",90,1,100)},
    "Replace CC64 with repeated down/up cycles, releasing at the end.",function(m,_,s,remove)
    local write=T.writer(m,"sustain")
    local status=175+s.channel
    for _,e in ipairs(m.events) do
        if e.kind=="midi" and e.message_hex:sub(1,4):lower()==("%02x40"):format(status) then remove({on=e}) end
    end
    samples(m,s.beat,function(t,last)
        if not last then
            T.message(write,t,status,64,127)
            T.message(write,math.min(t+s.beat*s.gate/100,m.duration),status,64,0)
        end
    end)
end)
add("keyswitch","Keyswitch generation",{channel,I("pitch","Keyswitch MIDI pitch",24,0,127),N("lead","Lead time in beats",0.0625,0,16),
    N("length","Switch duration in beats",0.03125,0.001,16),I("every","Every Nth attack",1,1,100000)},
    "Add short trigger notes for a sampler. Set the pitch to match your instrument.",function(m,line,s)
    local write=T.writer(m,"switch")
    local switches={}
    for i,g in ipairs(T.groups(line)) do
        if (i-1)%s.every==0 then
            local a=math.max(0,g.start-s.lead)
            local previous=switches[#switches]
            if not previous or previous.start<a then
                if previous then previous.duration=math.min(previous.duration,a-previous.start) end
                local e=T.emit(write,a,s.length,s.pitch,100,s.channel)
                switches[#switches+1]=e
                m.duration=math.max(m.duration,a+s.length)
            end
        end
    end
    -- Switches at the first attack must be sent before the played note.
    local original=#m.events-#switches
    for i=1,original do switches[#switches+1]=m.events[i] end
    m.events=switches
end)
add("bend","Pitch bend and vibrato shaping",{channel,I("from","Start bend (-8192 to 8191)",0,-8192,8191),I("to","End bend",0,-8192,8191),
    I("depth","Vibrato depth",512,0,8191),N("rate","Cycles per beat",3,0,32),N("step","Sample spacing in beats",0.03125,0.001,4)},
    "Replace channel bend with a ramp and sine vibrato. Reset to center at the end.",function(m,_,s,remove)
    local write=T.writer(m,"bend")
    local status=223+s.channel
    for _,e in ipairs(m.events) do
        if e.kind=="midi" and tonumber(e.message_hex:sub(1,2),16)==status then remove({on=e}) end
    end
    samples(m,s.step,function(t,last)
        local v=last and 8192 or 8192+T.round(s.from+(s.to-s.from)*t/m.duration+s.depth*math.sin(2*math.pi*t*s.rate))
        v=math.max(0,math.min(16383,v))
        T.message(write,t,status,v%128,v//128)
    end)
end)
end
