local D=require("reaform.utils.data")
local V=require("reaform.rulesets.material_views")
local P={}
local names={}
for _,v in ipairs(V.names) do names[v]=true end
P.compose={Pitch="Pitch",Rhythm="Rhythm",Dynamics="Velocity"}
function P.valid(source,target,edge)
    local name=edge.output or "Material"
    if not names[name] then return false end
    if edge.relationship then
        local r=edge.relationship
        if type(r)~="table" or target.kind~="process" or target.ruleset~="follow_"..(edge.port or "") then return false end
        if not ({Supply=true,Influence=true,Require=true})[r.behavior] or not ({Cycle=true,Stretch=true,Time=true,Beat=true,Phrase=true,Exact=true})[r.align]
            or type(r.weight)~="number" or r.weight<0 or r.weight>100 then return false end
    end
    if name=="Material" then return true end
    if name=="MIDI" and target.kind=="process" and target.ruleset=="destination" then return edge.port=="Material" end
    if target.kind=="process" and target.ruleset=="inspect" and edge.port=="Material" then return true end
    if target.kind=="process" and edge.port==name and target.ruleset=="follow_"..name then return true end
    return target.kind=="compose" and name==P.compose[edge.port]
end
function P.project(material,name,report)
    if not name or name=="Material" then return material end
    if name=="MIDI" then return V.midi(material) end
    return V.read(material,report)[name]
end
function P.describe(material,name,report)
    local ok,value=pcall(P.project,material,name,report)
    if not ok then return tostring(value) end
    local function show(v)
        if type(v)~="table" then return tostring(v) end
        local json=require("reaform.core.persistence").encode_value(v)
        return json.ok and json.data:sub(1,120) or "Unavailable"
    end
    if name=="MIDI" then return value.format.." / "..(#(value.hex or "")//2).." bytes" end
    if name=="Material" then return #material.events.." events / "..material.duration.." beats" end
    if type(value)~="table" or #value==0 then return show(value) end
    local parts={}
    for i=1,math.min(10,#value) do parts[i]=show(value[i]) end
    return table.concat(parts,"  ")..(#value>10 and " ..." or "")
end
function P.original(m)
    local raw=V.midi(m)
    local midi=require("reaform.core.midi_snapshot")
    local result
    if raw.format=="smf" then
        local file=assert(midi.from_hex(raw.hex).data,"Invalid MIDI file")
        result=require("reaform.utils.midi_file").decode(file)
    elseif raw.format=="reaper" then
        local read=midi.material({midi_hex=raw.hex,ticks_per_beat=raw.ticks_per_beat,
            length_beats=raw.length_beats,origin_ppq=raw.origin_ppq},m.id)
        result=assert(read.data,"Invalid MIDI stream")
        for i,event in ipairs(result.events) do event.id="wire_"..i end
    else error("MIDI unavailable") end
    result.id=m.id
    result.exact_midi=true
    return result
end
return P
