-- Shared helpers for note-based Transform providers. All edits operate on copies.
local D=require("reaform.utils.data")
local M=require("reaform.core.material")
local T={}
function T.int(k,label,v,a,b) return {k,label,v,"integer",a,b} end
function T.num(k,label,v,a,b) return {k,label,v,"number",a,b} end
function T.pick(k,label,choices) return {k,label,choices[1],choices} end
function T.text(k,label,v) return {k,label,v,"text"} end
function T.list(text,lo,hi)
    local values={}
    for word in text:gmatch("[^,%s]+") do
        local v=tonumber(word)
        assert(v and math.tointeger(v) and v>=lo and v<=hi,"Expected integers from "..lo.." to "..hi)
        values[#values+1]=v
    end
    assert(#values>0,"Enter at least one value")
    return values
end
function T.random(seed)
    return function()
        seed=(1664525*seed+1013904223)%4294967296
        return seed/4294967296
    end
end
function T.velocity(n,v)
    v=math.max(1,math.min(127,T.round(v)))
    if n.off then
        local h=n.on.message_hex
        n.on.message_hex=h:sub(1,4)..("%02x"):format(v)..h:sub(7)
    else n.on.velocity=v end
end
function T.route(n,ch)
    assert(ch>=1 and ch<=16,"Choose a MIDI channel between 1 and 16")
    if n.off then
        for _,e in ipairs({n.on,n.off}) do
            local h=e.message_hex
            e.message_hex=h:sub(1,1)..("%x"):format(ch-1)..h:sub(3)
        end
    else n.on.channel=ch-1 end
end
function T.groups(line)
    local groups={}
    for _,n in ipairs(line) do
        local g=groups[#groups]
        if not g or g.start~=n.start then
            g={start=n.start}
            groups[#groups+1]=g
        end
        g[#g+1]=n
    end
    return groups
end
function T.copyNote(clone,n,j)
    local copied={on=clone(n.on,j),off=clone(n.off,j),pitch=n.pitch,velocity=n.velocity,start=n.start,duration=n.duration}
    copied.on.locked=nil
    if copied.off then copied.off.locked=nil end
    return copied
end
function T.writer(m,tag)
    local seen,serial={},0
    for _,e in ipairs(m.events) do seen[e.id]=true end
    return function(e)
        assert(#m.events<M.MAX_EVENTS,"Generated material exceeds the event limit")
        repeat
            serial=serial+1
            e.id=tag.."/"..serial
        until not seen[e.id]
        seen[e.id]=true
        m.events[#m.events+1]=e
        return e
    end
end
function T.emit(write,t,d,p,v,ch)
    assert(p>=0 and p<=127,"Generated note is outside MIDI range")
    return write({kind="note",start=t,duration=d,pitch=p,velocity=v,channel=ch-1})
end
function T.message(write,t,status,a,b)
    write({kind="midi",start=t,message_hex=("%02x%02x"):format(status,a)..(b and ("%02x"):format(b) or "")})
end
function T.nearest(p,lo,hi,allow)
    assert(lo<=hi,"The minimum pitch must not exceed the maximum")
    local best
    for i=lo,hi do
        if allow(i) and (not best or math.abs(i-p)<math.abs(best-p)) then best=i end
    end
    return assert(best,"No pitch satisfies the selected constraints")
end
function T.spans(m,beats)
    if m.phrases and #m.phrases>0 then return m.phrases end
    local spans={}
    assert(m.duration/beats<=M.MAX_EVENTS,"Choose longer phrases")
    for i=0,math.ceil(m.duration/beats-1e-10)-1 do
        spans[#spans+1]={start=i*beats,duration=math.min(beats,m.duration-i*beats)}
    end
    return spans
end
T.terminal=require("reaform.core.midi_snapshot").terminal
-- Retime note boundaries and associated controllers with a monotone beat map.
function T.warp(m,line,paired,map)
    for _,n in ipairs(line) do
        local a,b=map(n.start),map(n.start+n.duration)
        assert(b>=a and a>=0,"Timing map would reverse or truncate a note")
        T.timing(n,a,b-a)
    end
    for _,e in ipairs(m.events) do if not paired[e] then e.start=map(e.start) end end
    for _,key in ipairs({"phrases","sections","groups","anchors","boundaries"}) do
        for i,v in ipairs(m[key] or {}) do
            if type(v)=="table" and type(v.start)=="number" then
                local a=map(v.start)
                if v.duration then v.duration=map(v.start+v.duration)-a end
                v.start=a
            elseif type(v)=="table" and type(v.beat)=="number" then
                v.beat=map(v.beat)
            elseif type(v)=="number" and (key=="anchors" or key=="boundaries") then
                m[key][i]=map(v)
            end
        end
    end
    m.duration=map(m.duration)
end
function T.install(P,add,helpers)
    for k,v in pairs(helpers) do T[k]=v end
    local function category(name)
        return function(key,label,fields,help,run,second)
            add(key,label,fields,run,second and {"Material",second})
            local d=P.index[key]
            d.category,d.help=name,help
        end
    end
    require("reaform.rulesets.transform_development")(T,category("Thematic development"))
    require("reaform.rulesets.transform_rhythm")(T,category("Rhythm and meter"))
    require("reaform.rulesets.transform_harmony")(T,category("Harmony and counterpoint"))
    require("reaform.rulesets.transform_performance")(T,category("Expression and performance"))
    require("reaform.rulesets.transform_orchestration")(T,category("Orchestration and distribution"))
    require("reaform.rulesets.transform_constraints")(T,category("Constraints"))
end
return T
