-- Versioned read model. Existing recipe and material records need no conversion.
local D=require("reaform.utils.data")
local Material=require("reaform.core.material")
local S={version=1}
function S.material(m)
    local checked=Material.validate(m)
    assert(checked.ok,checked.errors[1] and checked.errors[1].message)
    return {version=S.version,id=m.id,beats=m.duration,events=checked.data.events,
        source=m.source_material_id,position=m.position,raw=D.copy(m.midi_source)}
end
S.names,S.by_name={},{}
local function family(category,origin,fields)
    for name in fields:gmatch("[^|]+") do
        assert(not S.by_name[name],name)
        S.by_name[name]={name=name,family=category,origin=origin}
        table.insert(S.names,name)
    end
end
family("Streams","intrinsic","Material|MIDI")
family("Pitch","intrinsic","Pitch")
family("Pitch","derived","Pitch class|Intervals|Contour|Range|Collection|Register")
family("Pitch","assigned","Spelling|Scale degrees")
family("Time","intrinsic","Rhythm|Onsets|Durations|Duration")
family("Time","derived","Rests|Density|Attack spacing|Metric position")
family("Expression","intrinsic","Velocity|Controllers|Pitch bend|Aftertouch")
family("Expression","derived","Articulation|Dynamics")
family("Texture","intrinsic","Channels")
family("Texture","derived","Vertical sets|Polyphony|Vertical intervals|Voice spacing|Voice count|Voice motion")
family("Texture","assigned","Voices")
family("Structure","assigned","Phrases|Sections|Anchors|Groups|Boundaries|Ties|Tuplets")
family("Context","assigned","Context|Key|Harmony|Meter|Tempo|Instrument|Provenance")
family("Analysis","interpreted","Interpretations")
local definitions={
    Material="Complete current musical realization including event identities and annotations.",
    MIDI="Original captured payload where available. Otherwise the current realization as MIDI.",
    Pitch="Absolute note number of each attack in stable onset order.",
    ["Pitch class"]="Absolute note number modulo twelve with C at zero.",
    Intervals="Signed pitch difference to the next attack. Simultaneous attacks retain source order.",
    Contour="Sign of each successive pitch difference. Zero means repetition.",
    Range="Lowest and highest sounding note numbers, inclusive.",
    Collection="Distinct absolute pitches, sorted from low to high.",
    Register="MIDI octave index, with middle C in octave four.",
    Spelling="Authored written note name. Empty string means unavailable.",
    ["Scale degrees"]="Explicit tonal degree attached to the note. No key inference.",
    Rhythm="Start and sounding length of each note including overlapping notes.",
    Onsets="Attack offsets relative to the start of material.",
    Durations="Time from each attack to its release.",
    Duration="Declared length of material including trailing silence.",
    Rests="Silent spans inside the material across all voices.",
    Density="Attack count divided by declared duration. Zero for zero duration.",
    ["Attack spacing"]="Time to the next ordered attack. Chord members can have zero spacing.",
    ["Metric position"]="One-based bar and beat under an assigned fixed meter with beat zero as the first downbeat.",
    Velocity="Attack velocity. An omitted structured velocity defaults to 90.",
    Controllers="Original control change, program, pressure and bend messages in event order.",
    ["Pitch bend"]="Channel pitch wheel value centered at zero. No bend range is assumed.",
    Aftertouch="Channel or key pressure with timestamp, channel and optional pitch.",
    Articulation="Sounding length divided by next attack spacing, using remaining length for the last note. False when undefined.",
    Dynamics="Velocity divided by 127. This measures attack strength alone.",
    Channels="Channel per note. Missing structured channel defaults to zero.",
    ["Vertical sets"]="Sounding pitches including doublings at every distinct attack.",
    Polyphony="Count of sounding notes at each attack after same-time releases.",
    ["Vertical intervals"]="All pairwise ascending distances within each vertical snapshot.",
    ["Voice spacing"]="Adjacent gaps after sorting the sounding pitches at each attack.",
    ["Voice count"]="Distinct explicitly identified voices. Unassigned notes are excluded.",
    ["Voice motion"]="Successive intervals within each explicitly identified voice.",
    Voices="Note membership by authored voice identity, independent of channel.",
    Phrases="Authored phrase records in document order.",
    Sections="Authored section records in document order.",
    Anchors="Named structural points supplied by the author or provider.",
    Groups="Explicit musical groupings, independent of visual workbench containers.",
    Boundaries="Declared structural divisions.",
    Ties="Explicit continuation markings, independent of sounding duration.",
    Tuplets="Explicit rhythmic grouping ratios. Timing alone never implies a tuplet.",
    Context="Compatibility view of assigned key, tempo, meter, instrument and harmony.",
    Key="Assigned key signature or tonal context.",
    Harmony="Assigned harmonic annotations, including supplied chord functions.",
    Meter="Assigned meter. Metric calculations accept a positive numerator and denominator.",
    Tempo="Assigned tempo metadata.",
    Instrument="Assigned instrument description.",
    Provenance="Available source identity and derivation annotations.",
    Interpretations="Named analytical readings kept separate from assigned facts."
}
for name,d in pairs(S.by_name) do d.definition=assert(definitions[name],name) end
local function shape(fields,kind,axis,unit,min,max)
    for name in fields:gmatch("[^|]+") do
        local d=assert(S.by_name[name],name)
        d.kind,d.axis,d.unit,d.min,d.max=kind,axis,unit,min,max
    end
end
shape("Material|Context|Provenance|Interpretations","record","material","metadata")
shape("MIDI","payload","material","hex bytes")
shape("Pitch|Velocity","integer","attack","MIDI",0,127)
shape("Pitch class","integer","attack","class",0,11)
shape("Channels","integer","attack","channel",0,15)
shape("Register","integer","attack","octave",-1,9)
shape("Intervals","integer","transition","semitones",-127,127)
shape("Contour","integer","transition","direction",-1,1)
shape("Range","integer","pair or empty","MIDI",0,127)
shape("Collection","integer","distinct pitches","MIDI",0,127)
shape("Spelling","text","attack","written name")
shape("Scale degrees","annotation","attack","degree")
shape("Rhythm","record","attack","beats")
shape("Onsets","number","attack","beats")
shape("Durations","number","attack","beats",0)
shape("Duration","number","material","beats",0)
shape("Rests","record","silent span","beats")
shape("Density","number","material","attacks per beat",0)
shape("Attack spacing","number","transition","beats",0)
shape("Metric position","record","attack","bar and beat")
shape("Controllers","record","message","MIDI bytes")
shape("Pitch bend","record","message","signed wheel",-8192,8191)
shape("Aftertouch","record","message","pressure",0,127)
shape("Articulation","number or false","attack","ratio",0)
shape("Dynamics","number","attack","fraction",0,1)
shape("Vertical sets","record","onset","MIDI",0,127)
shape("Polyphony","integer","onset","notes",0)
shape("Vertical intervals|Voice spacing","array","onset","semitones",0,127)
shape("Voice count","integer","material","voices",0)
shape("Voices","record","voice","attack indices")
shape("Voice motion","record","voice","semitones",-127,127)
shape("Phrases|Sections|Groups|Boundaries|Anchors","annotation","structure","beat spans or points")
shape("Ties|Tuplets","annotation","attack","notation")
shape("Key|Harmony|Meter|Instrument","annotation","material","assigned metadata")
shape("Tempo","annotation","material","BPM")
function S.accepts(name,x)
    local d=assert(S.by_name[name])
    if type(x)~="number" or x~=x or math.abs(x)==math.huge then return false end
    return (d.kind~="integer" or math.tointeger(x)~=nil) and (not d.min or x>=d.min) and (not d.max or x<=d.max)
end
local function depends(fields,...)
    for name in fields:gmatch("[^|]+") do S.by_name[name].depends={...} end
end
depends("Pitch class|Intervals|Register|Range|Collection","Pitch")
depends("Contour","Intervals")
depends("Rhythm","Onsets","Durations")
depends("Attack spacing","Onsets")
depends("Metric position","Onsets","Meter")
depends("Articulation","Attack spacing","Durations","Duration")
depends("Rests","Rhythm","Duration")
depends("Density","Onsets","Duration")
depends("Dynamics","Velocity")
depends("Vertical sets","Pitch","Rhythm")
depends("Vertical intervals|Voice spacing|Polyphony","Vertical sets")
depends("Voice motion","Voices","Pitch")
depends("Voice count","Voices")
depends("Context","Key","Harmony","Tempo","Meter","Instrument")
for name,d in pairs(S.by_name) do
    d.depends=d.depends or {}
    d.editable=d.origin=="assigned" or d.origin=="intrinsic" and name~="MIDI" and name~="Material"
end
function S.affected(name)
    local dirty={}
    local function visit(key)
        if dirty[key] then return end
        dirty[key]=true
        for id,d in pairs(S.by_name) do
            for _,input in ipairs(d.depends) do if input==key then visit(id) end end
        end
    end
    assert(S.by_name[name],"Unknown property")
    visit(name)
    return dirty
end
-- Optional explicit grouping. Spans are half open. A parent must contain its children.
function S.hierarchy(m)
    local roots,index,ordered={},{},{}
    for _,kind in ipairs({"sections","phrases","groups"}) do
        local records=m[kind]
        for _,v in ipairs(type(records)=="table" and records or {}) do
            if type(v)=="table" and v.id and v.start and v.duration then
                assert(type(v.id)=="string" and not index[v.id] and type(v.start)=="number"
                    and type(v.duration)=="number" and v.duration>=0,"Invalid structural span")
                local x={id=v.id,kind=kind,start=v.start,finish=v.start+v.duration,parent=v.parent,children={}}
                index[x.id]=x;ordered[#ordered+1]=x
            end
        end
    end
    for _,x in ipairs(ordered) do
        local list=roots
        if x.parent then
            local p=assert(index[x.parent],"Unknown parent span")
            assert(x.start>=p.start and x.finish<=p.finish,"Child outside parent span")
            local seen={}
            while p do
                assert(not seen[p.id] and p~=x,"Circular span hierarchy")
                seen[p.id]=true;p=index[p.parent]
            end
            list=index[x.parent].children
        end
        list[#list+1]=x
    end
    return roots
end
function S.layer(m,notes,out)
    local byVoice={}
    local meter=out.Context.meter
    local top,bottom
    if type(meter)=="table" then top,bottom=meter.numerator,meter.denominator end
    if type(meter)=="string" then
        local a,b=meter:match("^(%d+)/(%d+)$")
        top,bottom=tonumber(a),tonumber(b)
    end
    for _,k in ipairs({"Groups","Boundaries"}) do out[k]=D.copy(m[k:lower()] or {}) end
    for i,n in ipairs(notes) do
        local ev=n.on
        local key=ev.voice_id or ev.voice
        if type(key)=="string" or type(key)=="number" then
            local v=byVoice[key]
            if not v then
                v={id=key,attacks={}}
                byVoice[key]=v
                table.insert(out.Voices,v)
                table.insert(out["Voice motion"],{id=key,intervals={}})
                v.rank=#out.Voices
            end
            if #v.attacks>0 then
                local a=out["Voice motion"][v.rank].intervals
                a[#a+1]=n.pitch-notes[v.attacks[#v.attacks]].pitch
            end
            table.insert(v.attacks,i)
        end
        out["Scale degrees"][i]=D.copy(ev.scale_degree or false)
        out.Ties[i]=D.copy(ev.tie or false)
        out.Tuplets[i]=D.copy(ev.tuplet or false)
        if type(top)=="number" and type(bottom)=="number" and top>0 and bottom>0 then
            local t=n.start*bottom/4
            out["Metric position"][i]={bar=math.floor(t/top)+1,beat=t%top+1}
        end
    end
    out["Voice count"]=#out.Voices
    local remaining=1000000
    for i,set in ipairs(out["Vertical sets"]) do
        local pitches=D.copy(set.pitches)
        table.sort(pitches)
        local intervals,gaps={},{}
        if #pitches*(#pitches-1)/2<=remaining then
            for j=1,#pitches do
                for k=j+1,#pitches do intervals[#intervals+1]=pitches[k]-pitches[j] end
            end
            remaining=remaining-#intervals
        else intervals.unavailable="Interval expansion limit" end
        for j=2,#pitches do gaps[j-1]=pitches[j]-pitches[j-1] end
        out["Vertical intervals"][i],out["Voice spacing"][i]=intervals,gaps
    end
end
-- Select one guide value without changing either sequence. Indices are one-based.
S.alignments={"Cycle","Stretch","Time","Exact","Beat","Phrase"}
function S.align(mode,index,count,n,beat,subject,guide,onsets)
    assert(n>0 and index>=1 and index<=count,"Invalid alignment dimensions")
    if not mode or mode=="Cycle" then return 1+(index-1)%n end
    if mode=="Exact" then assert(n==count,"Exact alignment needs equal counts");return index end
    if mode=="Stretch" then return 1+math.floor((index-1)*n/count) end
    local t=beat
    if mode=="Time" then t=beat/math.max(subject.duration,1e-9)*guide.duration
    elseif mode=="Phrase" then
        local matched
        for k,span in ipairs(subject.phrases or {}) do
            if type(span)=="table" and span.start and span.duration and beat>=span.start and beat<span.start+span.duration then
                assert(not matched,"Overlapping subject phrases")
                matched=k
                local dest=assert((guide.phrases or {})[k],"Missing guide phrase")
                assert(dest.duration>0,"Empty guide phrase")
                t=dest.start+(beat-span.start)/span.duration*dest.duration
            end
        end
        assert(matched,"Assign phrase spans to both inputs")
    else assert(mode=="Beat","Unknown alignment") end
    local lo,hi=1,n
    while lo<hi do
        local mid=(lo+hi+1)//2
        if onsets[mid]<=t then lo=mid else hi=mid-1 end
    end
    return lo
end
function S.context(m,out,report)
    local assigned=m.assigned or {}
    local function lookup(name,field)
        local value=assigned[name]
        if value==nil then value=m[field] end
        return D.copy(value)
    end
    for name,key in pairs({Key="key_signature",Harmony="harmony",Meter="meter",Tempo="tempo",Instrument="instrument"}) do
        local value=lookup(name,key)
        out[name]=value==nil and {} or value
    end
    out.Context={key=lookup("Key","key_signature"),harmony=lookup("Harmony","harmony"),
        meter=lookup("Meter","meter"),tempo=lookup("Tempo","tempo"),instrument=lookup("Instrument","instrument")}
    out.Provenance={source=m.source_material_id,annotations=D.copy(m.provenance)}
    out.Interpretations=D.copy(m.interpretations or {})
    if report then out.Interpretations.current=D.copy(report) end
end
function S.catalog()
    local rows={}
    for _,name in ipairs(S.names) do rows[#rows+1]=D.copy(S.by_name[name]) end
    return rows
end
return S
