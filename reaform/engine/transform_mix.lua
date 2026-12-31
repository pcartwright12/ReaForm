-- Match note pairs before blending so an attack and release always travel together.
local D=require("reaform.utils.data")
local Props=require("reaform.core.property_composition")
local Material=require("reaform.core.material")
local terminal=require("reaform.core.midi_snapshot").terminal
local Mix={}
local function round(v) return math.floor(v+0.5) end
local function lerp(a,b,w) return a+(b-a)*w end
local function channel(n)
    return n.off and tonumber(n.on.message_hex:sub(2,2),16) or n.on.channel or 0
end
local function view(m)
    local line=assert(Props.notes(m),"Pair MIDI attacks and releases before applying transformation controls")
    local paired,byId,counts,other={},{},{},{}
    for i,n in ipairs(line) do
        paired[n.on]=true
        if n.off then paired[n.off]=true end
        byId[n.on.id]=i
        counts[n.start]=(counts[n.start] or 0)+1
    end
    for _,e in ipairs(m.events) do
        if not paired[e] then other[#other+1]=e end
    end
    return {line=line,byId=byId,counts=counts,other=other}
end
local function matches(o,v,i)
    local n=v.line[i]
    if n.on.locked and not o.unlocking or n.pitch<o.low or n.pitch>o.high or n.velocity<o.minimum or n.velocity>o.maximum
        or o.channel~=0 and channel(n)+1~=o.channel or o.voice~="" and tostring(n.on.voice_id or n.on.voice or "")~=o.voice
        or n.start<o.first or o.last~=0 and n.start>=o.last then return false end
    local condition=o.condition
    if condition=="Always" then return true end
    if condition=="Chord" then return v.counts[n.start]>1 end
    if condition=="Single attack" then return v.counts[n.start]==1 end
    if condition=="Selected in MIDI" then return n.on.selected==true or ((n.on.flags or 0)&1)==1 end
    local beat=n.start/o.pulse
    local onBeat=math.abs(beat-round(beat))<1e-6
    if condition=="Off beats" then return not onBeat end
    if condition=="Strong beats" then return onBeat and round(beat)%o.meter==0 end
    if condition=="Weak beats" then return onBeat and round(beat)%o.meter~=0 end
    if i==1 then return false end
    local delta=n.pitch-v.line[i-1].pitch
    return condition=="Rising" and delta>0 or condition=="Falling" and delta<0 or condition=="Repeated pitch" and delta==0
end
local function filtered(o)
    return o.low>0 or o.high<127 or o.minimum>0 or o.maximum<127 or o.channel~=0 or o.voice~=""
        or o.first>0 or o.last>0 or o.condition~="Always" or o.threshold>0
end
function Mix.active(m,o)
    if math.max(o.strength,o.strength_end or 0)==0 or math.max(o.probability,o.probability_end or 0)==0 then return false end
    if not m or not filtered(o) then return true end
    local v=view(m)
    if #v.line<o.threshold then return false end
    for i in ipairs(v.line) do if matches(o,v,i) then return true end end
    return false
end
local function curve(o,t,duration)
    local finish=o.finish>0 and o.finish or duration
    if finish<=o.start then return 0 end
    local x=math.min(1,math.max(0,(t-o.start)/(finish-o.start)))
    if o.curve=="Smooth" then return x*x*(3-2*x) end
    if o.curve=="Steps" then return x<0.5 and 0 or 1 end
    return x
end
Mix.curve=curve
local function chance(seed,index,pass)
    -- Stateless draws keep recomputation independent of other cards.
    local v=(seed+index*2654435761+pass*1013904223)&0xffffffff
    v=((v~(v>>16))*0x45d9f3b)&0xffffffff
    v=((v~(v>>16))*0x45d9f3b)&0xffffffff
    return ((v~(v>>16))&0xffffffff)/4294967296*100
end
function Mix.excluded(m,o,pass)
    local v=view(m)
    local skipped={}
    for i,n in ipairs(v.line) do
        local x=curve(o,n.start,m.duration)
        if o.keep_pitch or not matches(o,v,i) or lerp(o.strength,o.strength_end or o.strength,x)==0
            or chance(o.seed,i,pass)>=lerp(o.probability,o.probability_end or o.probability,x) then
            skipped[n.on.id]=true
            if n.off then skipped[n.off.id]=true end
        end
    end
    return skipped
end
local function interpolate(a,b,w,o)
    local choose=w>=0.5 and b or a
    if not a or not b then choose=a or b end
    local on,off=D.copy(choose.on),D.copy(choose.off)
    local function value(key,keep)
        return a and b and (keep and a[key] or lerp(a[key],b[key],w)) or choose[key]
    end
    local pitch=round(value("pitch",o.keep_pitch))
    local velocity=round(value("velocity",o.keep_velocity))
    if not o.keep_velocity and (not a or not b) then
        velocity=math.max(1,round(velocity*(a and 1-w or w)))
    end
    local ch=channel(o.keep_channel and a or choose)
    local start=value("start",o.keep_onsets)
    local length=value("duration",o.keep_lengths)
    if a and b then
        on.id=a.on.id
        if off and a.off then off.id=a.off.id end
    end
    if pitch~=choose.pitch then on.spelling,on.figure=nil,nil end
    on.start=start
    if off then
        local function rewrite(e,vel)
            local h=e.message_hex
            e.message_hex=h:sub(1,1)..("%x%02x"):format(ch,pitch)..(vel and ("%02x"):format(vel) or h:sub(5,6))..h:sub(7)
        end
        rewrite(on,velocity)
        rewrite(off)
        off.start=start+length
    else
        on.pitch,on.duration=pitch,length
        if ch~=channel(choose) then on.channel=ch end
        if velocity~=choose.velocity then on.velocity=velocity end
    end
    return on,off,start+length
end
local function pairNotes(a,b,morph)
    local pairsByA,claimed={},{}
    if not morph then
        for j,n in ipairs(b.line) do
            local i=a.byId[n.on.id] or a.byId[n.on.source_event_id]
            if i and not pairsByA[i] then pairsByA[i],claimed[j]=j,true end
        end
    end
    -- Independent branches and fully regenerated passages share no event IDs.
    if not next(pairsByA) then
        for i=1,math.min(#a.line,#b.line) do pairsByA[i],claimed[i]=i,true end
    end
    return pairsByA,claimed
end
local function auxiliaryKey(e)
    local h=e.message_hex or ""
    if #h<2 then return nil end
    local kind=h:sub(1,1):lower()
    if kind=="b" then return h:sub(1,4):lower() end
    if kind=="e" then return h:sub(1,2):lower() end
end
local function blendMessage(e,f,w)
    local x=D.copy(w>=0.5 and f or e)
    x.start=lerp(e.start,f.start,w)
    local key=auxiliaryKey(e)
    if key and key==auxiliaryKey(f) and #e.message_hex==6 and #f.message_hex==6 then
        local function number(event)
            local h=event.message_hex
            if #key==4 then return tonumber(h:sub(5),16) end
            return tonumber(h:sub(3,4),16)+128*tonumber(h:sub(5),16)
        end
        local v=round(lerp(number(e),number(f),w))
        x.message_hex=key..(#key==4 and ("%02x"):format(v) or ("%02x%02x"):format(v%128,v//128))
    end
    return x
end
function Mix.apply(source,target,o,pass,mode,sample)
    local morph=mode=="morph"
    local automation=mode=="automation"
    local effect=not morph and not automation
    local from,to=0,100
    if morph then from,to=o.morph,o.morph_end
    elseif effect then from,to=o.strength,o.strength_end or o.strength end
    local duration=source.duration>0 and source.duration or target.duration
    local function weight(t)
        if sample then return t>=sample.at and 1 or 0 end
        return lerp(from,to,curve(o,t,duration))/100
    end
    if from==0 and to==0 then return D.copy(source) end
    if from==100 and to==100 and not effect then return D.copy(target) end
    local keep=effect and o or {}
    local partial=effect and (filtered(o) or o.probability<100 or (o.probability_end or 100)<100)
    local locked=false
    if effect and not o.unlocking then
        for _,e in ipairs(source.events) do if e.locked then locked=true;break end end
    end
    if from==100 and to==100 and not partial and not locked and not (keep.keep_pitch or keep.keep_lengths or keep.keep_onsets
        or keep.keep_velocity or keep.keep_channel or keep.keep_count or keep.keep_messages) then return D.copy(target) end
    local a,b=view(source),view(target)
    if effect and math.max(#a.line,#b.line)<o.threshold then return D.copy(source) end
    local links,claimed=pairNotes(a,b,morph)
    local function amount(v,i,t)
        if effect then
            if v and not matches(o,v,i) then return 0 end
            local prob=lerp(o.probability,o.probability_end or o.probability,curve(o,t,duration))
            if chance(o.seed,i,pass)>=prob then return 0 end
        end
        return weight(t)
    end
    local events,used,order={}, {}, {}
    local function append(e,rank)
        assert(#events<Material.MAX_EVENTS,"Combined result exceeds the MIDI event limit")
        if used[e.id] then e.id=e.id.."/mix/"..(#events+1) end
        while used[e.id] do e.id=e.id.."+" end
        used[e.id]=true
        order[e]={rank or 2,#events+1}
        events[#events+1]=e
    end
    local longest,changed=0,false
    local function emit(n,q,w)
        if w>0 then changed=true end
        if not n and (w==0 or keep.keep_count) then return end
        if not q and w==1 and not keep.keep_count then return end
        if not q and keep.keep_count then w=0 end
        local on,off,finish=interpolate(n,q,w,keep)
        append(on,3)
        if off then append(off,off.start>on.start and 1 or 4) end
        longest=math.max(longest,finish)
    end
    local weights={}
    for i,n in ipairs(a.line) do
        local ref=sample and (sample.times[n.on.id] or sample.times[n.on.source_event_id])
        local w=amount(a,i,ref or n.start)
        weights[n.start]=math.max(weights[n.start] or 0,w)
        emit(n,b.line[links[i]],w)
    end
    for j,n in ipairs(b.line) do
        if not claimed[j] then
            local w=amount(b,j,n.start)
            weights[n.start]=math.max(weights[n.start] or 0,w)
            emit(nil,n,w)
        end
    end
    local function messageWeight(t,i)
        if keep.keep_messages then return 0 end
        if weights[t] then return weights[t] end
        if partial and filtered(o) then
            if #a.line==0 or t<a.line[1].start then return 0 end
            local lo,hi=1,#a.line
            while lo<hi do
                local k=(lo+hi+1)//2
                if a.line[k].start<=t then lo=k else hi=k-1 end
            end
            if not matches(o,a,lo) then return 0 end
        end
        return amount(nil,i,t)
    end
    local byId,byKey,taken={}, {}, {}
    for j,e in ipairs(b.other) do
        byId[e.id]=j
        local k=auxiliaryKey(e)
        if k then
            local list=byKey[k] or {}
            byKey[k]=list
            list[#list+1]=j
        end
    end
    local index={}
    local terminals={}
    local function outputMessage(e,m,tail)
        if tail or terminal(e,m) then terminals[#terminals+1]=e
        else append(e);longest=math.max(longest,e.start) end
    end
    for i,e in ipairs(a.other) do
        local k=auxiliaryKey(e)
        local j=byId[e.id]
        if k and byKey[k] then
            index[k]=(index[k] or 0)+1
            j=j or byKey[k][index[k]]
        end
        local w=messageWeight(e.start,i)
        if j and not taken[j] then
            taken[j]=true
            outputMessage(blendMessage(e,b.other[j],w),source,terminal(e,source) and terminal(b.other[j],target))
            if w>0 then changed=true end
        elseif w<0.5 then outputMessage(D.copy(e),source)
        else changed=true end
    end
    for j,e in ipairs(b.other) do
        if not taken[j] then
            local mix=messageWeight(e.start,j)
            local key=auxiliaryKey(e)
            -- Never gate the reset of a generated pedal or pitch bend.
            local reset=not keep.keep_messages and key and
                (key:match("^b%x40$") and e.message_hex:sub(5)=="00" or #key==2 and e.message_hex:sub(3)=="0040")
            if mix>=0.5 or reset then
                outputMessage(D.copy(e),target)
                changed=true
            end
        end
    end
    if not changed then return D.copy(source) end
    local w=weight(duration)
    local out=D.copy(w>=0.5 and target or source)
    out.events=events
    out.duration=math.max(longest,(partial or keep.keep_onsets and keep.keep_lengths) and source.duration or lerp(source.duration,target.duration,w))
    for _,e in ipairs(terminals) do e.start=out.duration;append(e,5) end
    table.sort(events,function(x,y)
        if x.start~=y.start then return x.start<y.start end
        if order[x][1]~=order[y][1] then return order[x][1]<order[y][1] end
        return order[x][2]<order[y][2]
    end)
    out.exact_midi=nil
    out.midi_source=D.copy(source.midi_source)
    return out
end
return Mix
