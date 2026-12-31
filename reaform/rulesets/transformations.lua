-- Edit paired native MIDI and authored notes through the same note view.
local Data = require("reaform.utils.data")
local Material = require("reaform.core.material")
local Tools = require("reaform.rulesets.transform_tools")
local notes = require("reaform.core.property_composition").notes

local function channelOf(n)
    return n.off and tonumber(n.on.message_hex:sub(2,2),16) or n.on.channel or 0
end

local function timing(n, start, duration)
    n.on.start = start
    if n.off then n.off.start = start + duration else n.on.duration = duration end
end

-- Move authored spans and points with the clip so phrase alignment still works.
local function shiftStructure(m,offset)
    for _,key in ipairs({"phrases","sections","groups","anchors","boundaries"}) do
        if m[key] then
            local kept={}
            for _,entry in ipairs(m[key]) do
                local keep=true
                if type(entry)=="table" and type(entry.start)=="number" then
                    local start=entry.start+offset
                    if type(entry.duration)=="number" and entry.duration>0 then
                        local finish=math.min(m.duration,start+entry.duration)
                        entry.start=math.max(0,start)
                        entry.duration=finish-entry.start
                        keep=entry.duration>0
                    else
                        entry.start=start
                        keep=start>=0 and start<=m.duration
                    end
                end
                if keep then kept[#kept+1]=entry end
            end
            m[key]=kept
        end
    end
end

local function pitch(n, value)
    assert(value >= 0 and value <= 127, "Transformed pitch is outside MIDI range")
    if value == n.pitch then return end
    n.on.spelling, n.on.figure = nil, nil
    if n.off then
        for _,event in ipairs({n.on,n.off}) do
            local hex = event.message_hex
            event.message_hex = hex:sub(1,2)..("%02x"):format(value)..hex:sub(5)
        end
    else n.on.pitch = value end
end

local function edit(input, settings, transform,inputs)
    local m = Data.copy(input)
    local line = assert(notes(m), "Pair all MIDI notes before transforming")
    local removed, paired = {}, {}
    for _,n in ipairs(line) do
        paired[n.on] = true
        if n.off then paired[n.off] = true end
    end
    local function remove(n)
        removed[n.on] = true
        if n.off then removed[n.off] = true end
    end
    local terminal={}
    for _,e in ipairs(m.events) do
        if Tools.terminal(e,m) then
            terminal[e]=true
        end
    end
    transform(m, line, settings, remove, paired,inputs)
    local events, order = {}, {}
    for i,e in ipairs(m.events) do
        if not removed[e] then
            -- REAPER's terminal All Notes Off must not cut off extended notes.
            if terminal[e] then e.start=m.duration end
            events[#events+1], order[e] = e, terminal[e] and #m.events+i or i
        end
    end
    table.sort(events,function(a,b)
        if a.start == b.start then return order[a] < order[b] end
        return a.start < b.start
    end)
    m.events = events
    -- The separate MIDI port still offers the original payload.
    m.exact_midi = nil
    local checked = Material.validate(m)
    if not checked.ok then error(checked.errors[1].message) end
    return m
end

local modes = {
    Major={0,2,4,5,7,9,11}, ["Natural minor"]={0,2,3,5,7,8,10},
    ["Harmonic minor"]={0,2,3,5,7,8,11}, Dorian={0,2,3,5,7,9,10},
    Phrygian={0,1,3,5,7,8,10}, Lydian={0,2,4,6,7,9,11},
    Mixolydian={0,2,4,5,7,9,10}, Locrian={0,1,3,5,6,8,10}
}
local tonics = {"C","C#","D","Eb","E","F","F#","G","Ab","A","Bb","B"}
local scale = {
    {"tonic","Tonic","C",tonics},
    {"mode","Scale","Major",{"Major","Natural minor","Harmonic minor","Dorian","Phrygian","Lydian","Mixolydian","Locrian"}}
}
local classes={}
for i,name in ipairs(tonics) do classes[name]=i-1 end
local function locateDegree(p,root,offsets)
    local i = 1
    -- Treat chromatic notes as raised degrees, preserving the alteration.
    while i < 7 and offsets[i+1] <= (p-root)%12 do i = i+1 end
    return i,(p-root)%12-offsets[i]
end
local function degree(p, steps, s)
    local offsets=modes[s.mode]
    local i=locateDegree(p,classes[s.tonic],offsets)
    local j = i-1+steps
    return p-offsets[i]+offsets[j%7+1]+12*(j//7)
end

local function eventCloner(m,kind)
    local used={}
    for _,e in ipairs(m.events) do used[e.id]=true end
    return function(e,j)
        if not e then return end
        assert(#m.events<Material.MAX_EVENTS,"Too many generated events")
        local copy=Data.copy(e)
        copy.id=e.id.."/"..kind.."/"..j
        while used[copy.id] do copy.id=copy.id.."+" end
        used[copy.id]=true
        m.events[#m.events+1]=copy
        return copy
    end
end

local function lanes(line,scope)
    if scope=="All notes" then return {line} end
    local result,byVoice={},{}
    for _,n in ipairs(line) do
        local voice=n.on.voice_id or n.on.voice
        local key=voice and "v"..voice or "c"..channelOf(n)
        if not byVoice[key] then
            byVoice[key]={}
            result[#result+1]=byVoice[key]
        end
        table.insert(byVoice[key],n)
    end
    return result
end

local function ordering(count,s)
    local order={}
    if s.method=="Custom" then
        local used={}
        for token in s.order:gmatch("[^,%s]+") do
            local i=tonumber(token)
            assert(i and math.tointeger(i) and i>=1 and i<=count and not used[i],
                "Enter each index from 1 to "..count.." exactly once")
            order[#order+1],used[i]=i,true
        end
        assert(#order==count,"Expected "..count.." indices in the permutation")
    elseif s.method=="Shuffle" then
        local state=s.seed
        for i=1,count do order[i]=i end
        for i=count,2,-1 do
            state=(1664525*state+1013904223)%4294967296
            local j=1+math.floor(state*i/4294967296)
            order[i],order[j]=order[j],order[i]
        end
    else
        for i=1,count do order[i]=1+(i-1+s.shift)%count end
    end
    return order
end

local function reorder(m,line,s,target)
    if #line==0 then return end
    if target=="Pitches" then
        local order=ordering(#line,s)
        for i,n in ipairs(line) do pitch(n,line[order[i]].pitch) end
        return
    end
    -- An attack slot includes its following rest. Leading silence stays fixed.
    local slots={}
    for _,n in ipairs(line) do
        local slot=slots[#slots]
        if not slot or slot.start~=n.start then
            if slot then slot.span=n.start-slot.start end
            slot={start=n.start}
            slots[#slots+1]=slot
        end
        slot[#slot+1]=n
    end
    local last=slots[#slots]
    last.span=m.duration-last.start
    assert(last.span>0,"The final attack must start before the end of the material")
    local t=slots[1].start
    local reordered={}
    for i,j in ipairs(ordering(#slots,s)) do
        local donor=slots[j]
        local attack=target=="Rhythm" and slots[i] or donor
        for k,n in ipairs(attack) do
            local d=donor[1+(k-1)%#donor].duration
            timing(n,t,d)
            if target=="Whole attacks" then
                reordered[#reordered+1]=n.on
                if n.off then reordered[#reordered+1]=n.off end
            end
            m.duration=math.max(m.duration,t+d)
        end
        t=t+donor.span
    end
    if target=="Whole attacks" then
        -- At a shared boundary, release the preceding note before retriggering it.
        -- Only change the relative order of notes. Leave controller slots intact.
        local isNote={}
        for _,e in ipairs(reordered) do isNote[e]=true end
        local index=1
        for i,e in ipairs(m.events) do
            if isNote[e] then
                m.events[i]=reordered[index]
                index=index+1
            end
        end
    end
end

local function rounded(x)
    return x<0 and math.ceil(x-0.5) or math.floor(x+0.5)
end

local function resizeIntervals(_,line,s)
    for _,part in ipairs(lanes(line,s.scope)) do
        local step=s.anchor=="First" and 1 or -1
        local start=step==1 and 1 or #part
        local current=part[start] and part[start].pitch
        for i=start+step,step==1 and #part or 1,step do
            local delta=part[i].pitch-part[i-step].pitch
            current=current+rounded(delta*s.factor)
            pitch(part[i],current)
        end
    end
end

local function interpolate(m,line,s)
    local clone=eventCloner(m,"interpolate")
    for _,part in ipairs(lanes(line,s.scope)) do
        for i=1,#part-1 do
            local n,nextNote=part[i],part[i+1]
            assert(nextNote.start>n.start,"Choose By voice or extract a single line before interpolation")
            local span=math.min(nextNote.start-n.start,n.duration)
            local delta=nextNote.pitch-n.pitch
            local count=math.min(s.count,math.abs(delta)-1)
            if span>0 and count>0 then
                local d=span/(count+1)
                for j=1,count do
                    local inserted={on=clone(n.on,j),off=clone(n.off,j),pitch=n.pitch}
                    local a=n.start+j*d
                    local b=j==count and n.start+span or n.start+(j+1)*d
                    timing(inserted,a,b-a)
                    pitch(inserted,n.pitch+rounded(delta*j/(count+1)))
                end
                timing(n,n.start,d)
            end
        end
    end
end

return function(P)
    -- Fields describe the inspector, persisted defaults and execution bounds.
    local function add(key,label,fields,fn,ports)
        local defaults = {}
        for _,f in ipairs(fields) do defaults[f[1]] = f[3] end
        P.register(key,"Transform",label,ports or {"Material"},function(inputs,s)
            for _,f in ipairs(fields) do
                local v = s[f[1]]
                if type(f[4]) == "table" then
                    local found = false
                    for _,choice in ipairs(f[4]) do if v == choice then found = true end end
                    assert(found,"Choose a valid "..f[2])
                elseif type(f[3]) == "number" then
                    assert(v >= f[5] and v <= f[6] and (f[4] ~= "integer" or math.tointeger(v)),
                        f[2].." must be between "..f[5].." and "..f[6])
                end
            end
            return edit(inputs.Material.material,s,fn,inputs)
        end,defaults)
        P.index[key].fields = fields
    end

    add("diatonic","Diatonic transposition",{
        scale[1],scale[2],{"steps","Scale steps (+1 moves up one degree)",1,"integer",-74,74}
    },function(_,line,s)
        for _,n in ipairs(line) do pitch(n,degree(n.pitch,s.steps,s)) end
    end)

    add("fragment","Fragmentation",{
        {"start","Start beat (from zero)",0,"number",0,1000000},
        {"length","Length in beats",2,"number",0.0001,1000000}
    },function(m,line,s,remove,paired)
        local stop = math.min(m.duration,s.start+s.length)
        assert(stop>s.start,"Start the fragment before the material ends")
        for _,n in ipairs(line) do
            local a,b = math.max(n.start,s.start),math.min(n.start+n.duration,stop)
            if b<=a then remove(n) else timing(n,a-s.start,b-a) end
        end
        for _,e in ipairs(m.events) do
            if not paired[e] then
                if e.start<s.start or e.start>=stop then remove({on=e})
                else e.start=e.start-s.start end
            end
        end
        m.duration=stop-s.start
        shiftStructure(m,-s.start)
    end)

    add("displace","Rhythmic displacement",{
        {"offset","Beat offset (negative moves earlier)",0.5,"number",-1000000,1000000}
    },function(m,line,s,remove,paired)
        assert(m.duration+s.offset>0,"Offset would remove the entire material")
        for _,n in ipairs(line) do
            local a,b=n.start+s.offset,n.start+n.duration+s.offset
            if b<=0 then remove(n) else timing(n,math.max(0,a),b-math.max(0,a)) end
        end
        for _,e in ipairs(m.events) do
            if not paired[e] then
                e.start=e.start+s.offset
                if e.start<0 then remove({on=e}) end
            end
        end
        m.duration=m.duration+s.offset
        shiftStructure(m,s.offset)
    end)

    add("quantize","Quantization",{
        {"grid","Grid in beats",0.25,"number",0.0001,1024},
        {"strength","Strength (%)",100,"number",0,100},
        {"target","Quantize","Onsets",{"Onsets","Onsets and releases"}}
    },function(m,line,s)
        local function snap(t)
            return t+(math.floor(t/s.grid+0.5)*s.grid-t)*s.strength/100
        end
        for _,n in ipairs(line) do
            local a,d=snap(n.start),n.duration
            if s.target=="Onsets and releases" then
                d=snap(n.start+n.duration)-a
                if d<=0 then d=s.grid end
            end
            timing(n,a,d)
            m.duration=math.max(m.duration,a+d)
        end
    end)

    add("ornament","Ornamentation",{
        {"pattern","Pattern","Upper neighbor",{"Upper neighbor","Lower neighbor","Turn"}},
        {"interval","Neighbor distance (semitones)",2,"integer",1,12},
        {"minimum","Minimum note length in beats",1,"number",0,1024},
        {"every","Decorate every Nth note, starting with the first",1,"integer",1,100000}
    },function(m,line,s)
        local steps = s.pattern=="Turn" and {1,0,-1,0} or {0,s.pattern=="Upper neighbor" and 1 or -1,0}
        local clone=eventCloner(m,"ornament")
        for i,n in ipairs(line) do
            if (i-1)%s.every==0 and n.duration>=s.minimum and n.duration>0 then
                local d=n.duration/#steps
                local parts={n}
                for j=2,#steps do
                    parts[j]={on=clone(n.on,j),off=clone(n.off,j),pitch=n.pitch}
                end
                for j,part in ipairs(parts) do
                    local a=n.start+(j-1)*d
                    local b=j==#steps and n.start+n.duration or n.start+j*d
                    timing(part,a,b-a)
                    pitch(part,n.pitch+steps[j]*s.interval)
                end
            end
        end
    end)

    add("variation","Melodic variation",{
        scale[1],scale[2],{"seed","Seed",1,"integer",0,2147483647},
        {"chance","Chance per note (%)",50,"number",0,100},
        {"range","Maximum scale steps",2,"integer",1,14},
        {"anchors","Keep unchanged","First and last",{"First and last","None"}}
    },function(_,line,s)
        local state=s.seed
        local function random()
            state=(1664525*state+1013904223)%4294967296
            return state/4294967296
        end
        for i,n in ipairs(line) do
            if (s.anchors=="None" or i>1 and i<#line) and random()*100<s.chance then
                local amount=1+math.floor(random()*s.range)
                pitch(n,degree(n.pitch,random()<0.5 and -amount or amount,s))
            end
        end
    end)

    add("articulation","Articulation shaping",{
        {"basis","Base length","Note duration",{"Note duration","Next attack in voice"}},
        {"gate","Sounding length (%)",75,"number",1,400}
    },function(m,line,s)
        local nextAttack={}
        for i=#line,1,-1 do
            local n=line[i]
            local voice=n.on.voice_id or n.on.voice
            local key=voice and "v"..voice or "c"..channelOf(n)
            local nextNote=nextAttack[key]
            if not nextNote or nextNote.start~=n.start then
                nextNote={start=n.start,following=nextNote and nextNote.start}
                nextAttack[key]=nextNote
            end
            local d=n.duration
            if s.basis=="Next attack in voice" and nextNote.following then d=nextNote.following-n.start end
            d=d*s.gate/100
            timing(n,n.start,d)
            m.duration=math.max(m.duration,n.start+d)
        end
    end)

    add("voice_edit","Independent voice manipulation",{
        {"by","Select by","MIDI channel",{"MIDI channel","Voice ID","Pitch range"}},
        {"channel","MIDI channel",1,"integer",1,16},
        {"voice","Voice ID","1","text"},
        {"low","Lowest MIDI pitch",60,"integer",0,127},
        {"high","Highest MIDI pitch",127,"integer",0,127},
        {"action","Action","Extract",{"Extract","Mute","Transpose","Assign voice ID"}},
        {"semitones","Transpose by (semitones)",12,"integer",-127,127},
        {"name","New voice ID","Melody","text"}
    },function(_,line,s,remove)
        local found=false
        for _,n in ipairs(line) do
            local voice=n.on.voice_id or n.on.voice
            local match=s.by=="MIDI channel" and channelOf(n)+1==s.channel
                or s.by=="Pitch range" and n.pitch>=s.low and n.pitch<=s.high
                or s.by=="Voice ID" and voice~=nil and tostring(voice)==s.voice
            if match then found=true end
            if s.action=="Extract" and not match or s.action=="Mute" and match then remove(n)
            elseif match and s.action=="Transpose" then pitch(n,n.pitch+s.semitones)
            elseif match and s.action=="Assign voice ID" then
                assert(s.name:find("%S"),"Enter a voice ID")
                n.on.voice_id=s.name
            end
        end
        assert(found,"No notes match the selected voice or channel")
    end)

    local shift={"shift","Rotate by (+1 brings the second entry first)",1,"integer",-100000,100000}
    local scope={"scope","Process","All notes",{"All notes","By voice"}}
    add("pitch_rotation","Pitch rotation",{shift,scope},function(m,line,s)
        for _,part in ipairs(lanes(line,s.scope)) do reorder(m,part,s,"Pitches") end
    end)
    add("rhythm_rotation","Rhythmic rotation",{shift},function(m,line,s)
        reorder(m,line,s,"Rhythm")
    end)
    add("permutation","Permutation",{
        {"target","Reorder","Whole attacks",{"Whole attacks","Pitches","Rhythm"}},
        {"method","Method","Shuffle",{"Shuffle","Custom"}},
        {"seed","Shuffle seed",1,"integer",0,2147483647},
        {"order","Indices from 1, separated by spaces","3 1 2","text"}
    },function(m,line,s) reorder(m,line,s,s.target) end)
    local anchor={"anchor","Fixed note","First",{"First","Last"}}
    add("interval_expansion","Interval expansion",{
        {"factor","Interval multiplier",2,"number",1,127},anchor,scope
    },resizeIntervals)
    add("interval_compression","Interval compression",{
        {"factor","Interval multiplier",0.5,"number",0,1},anchor,scope
    },resizeIntervals)
    add("modal_remap","Modal remapping",{
        {"tonic","Source tonic","C",tonics},{"mode","Source scale","Major",scale[2][4]},
        {"toTonic","Destination tonic","C",tonics},{"toMode","Destination scale","Natural minor",scale[2][4]},
        {"chromatic","Chromatic notes","Keep alteration",{"Keep alteration","Keep pitch","Lower to scale degree"}}
    },function(m,line,s)
        local root=classes[s.tonic]
        local shiftRoot=(classes[s.toTonic]-root+6)%12-6
        local from,to=modes[s.mode],modes[s.toMode]
        for _,n in ipairs(line) do
            local i,alteration=locateDegree(n.pitch,root,from)
            if alteration==0 or s.chromatic~="Keep pitch" then
                local correction=s.chromatic=="Lower to scale degree" and alteration or 0
                pitch(n,n.pitch+shiftRoot+to[i]-from[i]-correction)
            end
        end
        m.assigned=m.assigned or {}
        m.assigned.Key=s.toTonic.." "..s.toMode
        m.key_signature=nil
    end)
    add("pitch_class_substitution","Pitch-class substitution",{
        {"from","Replace","E",tonics},{"to","With","Eb",tonics},
        {"direction","Direction","Nearest",{"Nearest","Up","Down"}}
    },function(_,line,s)
        local diff=(classes[s.to]-classes[s.from])%12
        if diff>0 and (s.direction=="Down" or s.direction=="Nearest" and diff>6) then diff=diff-12 end
        for _,n in ipairs(line) do
            if n.pitch%12==classes[s.from] then pitch(n,n.pitch+diff) end
        end
    end)
    add("interpolate","Melodic interpolation",{
        {"count","Passing notes per leap (maximum)",1,"integer",1,126},scope
    },interpolate)
    Tools.install(P,add,{
        pitch=pitch,timing=timing,channel=channelOf,clone=eventCloner,lanes=lanes,
        notes=notes,scale=scale,degree=degree,classes=classes,modes=modes,
        locate=locateDegree,round=rounded,ordering=ordering
    })
end
