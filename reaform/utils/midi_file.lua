-- Standard MIDI files in beat time. No project transport or selection changes.
local M=require("reaform.core.material")
local D=require("reaform.utils.data")
local R=require("reaform.utils.result")
local S={}
local function hex(msg)
    return (msg:gsub(".",function(b) return ("%02X"):format(b:byte()) end))
end
local function bytes(value)
    return (value:gsub("..",function(h) return string.char(tonumber(h,16)) end))
end
local function variable(n)
    assert(n>=0 and n<=0xfffffff,"Delta exceeds MIDI file range")
    local s=string.char(n&127)
    while n>=128 do n=n>>7;s=string.char((n&127)|128)..s end
    return s
end
function S.decode(data)
    local tag,size,format,count,ppq=string.unpack(">c4I4I2I2I2",data)
    assert(tag=="MThd" and size>=6 and count>0 and format<=1 and ppq>0 and ppq<32768,"Expected format 0 or 1 PPQ MIDI")
    local at,m=size+9,{events={},duration=0,id="import"}
    for track=1,count do
        local name,len,nextPos=string.unpack(">c4I4",data,at)
        assert(name=="MTrk" and nextPos+len<=#data+1,"Invalid track length")
        at=nextPos
        local stop,tick,running=at+len,0,nil
        local function byte()
            assert(at<stop,"Truncated MIDI track")
            at=at+1
            return data:byte(at-1)
        end
        local function delta()
            local value=0
            for i=1,4 do local b=byte();value=value*128+(b&127);if b<128 then return value end end
            error("Invalid variable length")
        end
        while at<stop do
            tick=tick+delta()
            m.duration=math.max(m.duration,tick/ppq)
            local b=byte()
            if b<128 then b=assert(running,"Missing running status");at=at-1 end
            if b==255 or b==240 or b==247 then
                running=nil
                if b==255 then byte() end
                local skip=delta();at=at+skip;assert(at<=stop,"Invalid meta event")
            else
                assert(b<240,"Unsupported system event")
                running=b
                local msg=string.char(b)
                for i=1,((b>>4==12 or b>>4==13) and 1 or 2) do
                    local value=byte();assert(value<128,"Invalid MIDI data");msg=msg..string.char(value)
                end
                local i=#m.events+1
                assert(i<=M.MAX_EVENTS,"Too many MIDI events")
                m.events[i]={id="m"..i,kind="midi",start=tick/ppq,message_hex=hex(msg),ordinal=i}
            end
        end
    end
    table.sort(m.events,function(a,b) if a.start==b.start then return a.ordinal<b.ordinal end return a.start<b.start end)
    for _,v in ipairs(m.events) do v.ordinal=nil end
    local notes=require("reaform.core.property_composition").notes(m)
    if not notes then
        m.midi_source={format="smf",hex=hex(data)}
        return m
    end
    -- Structured notes make the imported line usable by melody providers.
    local off={}
    for _,n in ipairs(notes) do
        off[n.off]=true
        local e=n.on
        e.kind,e.channel,e.pitch,e.duration,e.velocity="note",tonumber(e.message_hex:sub(2,2),16),n.pitch,n.duration,n.velocity
        e.message_hex=nil
    end
    local kept={}
    for _,v in ipairs(m.events) do if not off[v] then kept[#kept+1]=v end end
    m.events=kept
    m.midi_source={format="smf",hex=hex(data)}
    return m
end
function S.original(m)
    local raw=m.midi_source
    if not raw or raw.format~="smf" then return end
    assert(type(raw.hex)=="string" and #raw.hex%2==0 and not raw.hex:find("[^%x]"),"Invalid MIDI bytes")
    local data=bytes(raw.hex)
    local decoded=S.decode(data)
    if decoded.duration==m.duration and D.equal(decoded.events,m.events) then return data end
end
function S.encode(m)
    local original=S.original(m)
    if original then return original end
    assert(not m.exact_midi,"Exact MIDI export requires an unchanged Standard MIDI File source")
    local list={}
    local function event(t,msg)
        list[#list+1]={tick=math.floor(t*960+.5),msg=msg,index=#list+1}
    end
    for _,e in ipairs(m.events) do
        if e.kind=="note" then
            event(e.start,string.char(144+(e.channel or 0),e.pitch,e.velocity or 90))
            event(e.start+e.duration,string.char(128+(e.channel or 0),e.pitch,0))
        elseif e.kind=="midi" and #e.message_hex>0 then
            local msg=bytes(e.message_hex)
            local b=msg:byte()
            assert(b>=128 and b<240 and #msg==((b>>4==12 or b>>4==13) and 2 or 3),"Expected channel messages only")
            event(e.start,msg)
        end
    end
    table.sort(list,function(a,b) if a.tick==b.tick then return a.index<b.index end return a.tick<b.tick end)
    local body,prev={},0
    for _,e in ipairs(list) do body[#body+1]=variable(e.tick-prev)..e.msg;prev=e.tick end
    body[#body+1]=variable(math.max(0,math.floor(m.duration*960+.5)-prev))..string.char(255,47,0)
    local track=table.concat(body)
    return string.pack(">c4I4I2I2I2c4I4","MThd",6,0,1,960,"MTrk",#track)..track
end
function S.read(path)
    local f,err=io.open(path,"rb")
    if not f then return D.fail("midi.read",err) end
    local data=f:read(16777217);f:close()
    if not data or #data>16777216 then return D.fail("midi.size","Choose a MIDI file up to 16 MiB") end
    local ok,m=pcall(S.decode,data)
    if not ok then return D.fail("midi.format",tostring(m)) end
    return M.validate(m)
end
function S.write(path,m)
    if path:lower():match("%.reapermidi$") and m then
        local payload=require("reaform.rulesets.material_views").midi(m)
        if payload.format~="reaper" then return D.fail("midi.format","Use .mid for a Standard MIDI File") end
        local decoded=require("reaform.core.midi_snapshot").from_hex(payload.hex)
        if not decoded.ok then return decoded end
        local existing=io.open(path,"rb")
        if existing then existing:close();return D.fail("midi.exists","Choose a new path") end
        local file,why=io.open(path,"wb")
        if not file then return D.fail("midi.write",why) end
        local written=file:write(decoded.data)
        local closed=file:close()
        if not written or not closed then return D.fail("midi.write","Could not write raw events") end
        return R.ok(path)
    end
    if not path:lower():match("%.midi?$") or not m then return D.fail("midi.path","Choose a ready output and a new .mid path") end
    local f=io.open(path,"rb")
    if f then f:close();return D.fail("midi.exists","Choose a new file name") end
    local ok,data=pcall(S.encode,m)
    if not ok then return D.fail("midi.encode",tostring(data)) end
    local out,err=io.open(path,"wb")
    if not out then return D.fail("midi.write",err) end
    local done,msg=out:write(data)
    local closed=out:close()
    if not done or not closed then return D.fail("midi.write",msg or "Could not close file") end
    return R.ok(path)
end
return S
