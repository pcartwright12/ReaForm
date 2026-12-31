local D=require("reaform.utils.data")
local R=require("reaform.utils.result")
local V=require("reaform.rulesets.material_views")
local Props=require("reaform.core.property_composition")
local P={list={},index={}}
local function register(key,family,label,ports,run,defaults)
    local def={key=key,family=family,label=label,ports=ports,run=run,defaults=defaults or {}}
    function def.create() return {kind="process",ruleset=key,settings=D.copy(def.defaults)} end
    P.index[key]=def
    table.insert(P.list,def)
end
P.register=register
function P.valid(op)
    local d=P.index[op.ruleset]
    if not d or type(op.settings)~="table" then return false end
    for k,v in pairs(d.defaults) do if type(op.settings[k])~=type(v) then return false end end
    for k in pairs(op.settings) do if d.defaults[k]==nil then return false end end
    return true
end
function P.execute(op,inputs)
    if op.mechanisms then
        local id=inputs[1] and inputs[1].material.id or "transform"
        return require("reaform.engine.transform_runner").run(op,inputs,id,{processes=P})
    end
    local d=P.index[op.ruleset]
    local by={}
    for _,edge in ipairs(inputs) do by[edge.port]=edge end
    for _,name in ipairs(d.ports) do
        if not by[name] then return D.fail("process.input","Connect "..name..".") end
    end
    local ok,result,report=pcall(d.run,by,op.settings)
    if not ok then return D.fail("process.error",tostring(result)) end
    if d.family=="Transform" and d.key~="lock" and by.Material then
        local locked={}
        for _,event in ipairs(by.Material.material.events) do
            if event.locked then locked[event.id]=event end
        end
        if next(locked) then
            local ordinal={}
            for i,event in ipairs(result.events) do
                local original=locked[event.id]
                if original then
                    if original.start+(original.duration or 0)>result.duration+1e-8 then
                        return D.fail("process.lock","Unlock notes before shortening the passage past them.")
                    end
                    result.events[i]=D.copy(original)
                    locked[event.id]=nil
                end
                ordinal[event.id]=i
            end
            if next(locked) then return D.fail("process.lock","Unlock notes before removing or replacing them.") end
            table.sort(result.events,function(a,b)
                if a.start==b.start then return ordinal[a.id]<ordinal[b.id] end
                return a.start<b.start
            end)
        end
    end
    return R.ok(result),report
end
local function analysis(method)
    return function(input,settings)
        local m=input.Material.material
        local v=V.read(m)
        local findings={}
        local function add(label,value) table.insert(findings,label.." / "..value) end
        if method=="pitch" then
            add("Range",table.concat(v.Range," - "))
            add("Pitch collection",table.concat(v.Collection," "))
            local steps=0
            for _,delta in ipairs(v.Intervals) do if math.abs(delta)<=settings.limit then steps=steps+1 end end
            add("Intervals within limit",steps.." of "..#v.Intervals)
        else
            add("Notes",#v.Pitch)
            add("Attacks per beat",string.format("%.2f",v.Density))
            add("Silent spans",#v.Rests)
            local peak=0
            for _,count in ipairs(v.Polyphony) do peak=math.max(count,peak) end
            add("Peak simultaneous notes",peak)
        end
        return D.copy(m),{findings=findings}
    end
end
register("inspect","Analyze","Inspect property",{"Material"},function(input)
    local m=input.Material.material
    local property=input.Material.output or "Pitch"
    local value=require("reaform.rulesets.card_ports").describe(m,property)
    return D.copy(m),{findings={property.." / "..value}}
end)
register("pitch_stats","Analyze","Pitch and intervals",{"Material"},analysis("pitch"),{limit=2})
register("texture","Analyze","Rhythm and texture",{"Material"},analysis("texture"))
function P.map(input,fn)
    local m=D.copy(input)
    for i,n in ipairs(assert(Props.notes(m),"Unpaired MIDI notes")) do
        local pitch,velocity,channel=fn(n,i)
        pitch,velocity=pitch or n.pitch,velocity or n.velocity
        assert(pitch>=0 and pitch<=127 and velocity>=1 and velocity<=127,"Pitch or velocity outside MIDI range")
        if n.off then
            local function write(ev,vel)
                local h=ev.message_hex
                ev.message_hex=h:sub(1,1)..(channel and ("%x"):format(channel) or h:sub(2,2))
                    ..("%02x"):format(pitch)..(vel and ("%02x"):format(vel) or h:sub(5,6))..h:sub(7)
            end
            write(n.on,velocity);write(n.off)
        else
            if n.pitch~=pitch then n.on.spelling,n.on.figure=nil,nil end
            n.on.pitch,n.on.velocity,n.on.channel=pitch,velocity,channel or n.on.channel
        end
    end
    return m
end
register("channel","Transform","Assign channel",{"Material"},function(inputs,s)
    assert(math.tointeger(s.channel) and s.channel>=1 and s.channel<=16,"Enter a MIDI channel from 1 to 16")
    return P.map(inputs.Material.material,function() return nil,nil,s.channel-1 end)
end,{channel=1})
local Controls=require("reaform.rulesets.card_controls")
register("control","Control","Numeric control",{},function(_,s)
    return {events={},duration=0,id="control",control=Controls.parse(s)}
end,{mode="Constant",values="1",seed=1})
register("velocity","Transform","Shape velocity",{"Material"},function(inputs,s)
    return P.map(inputs.Material.material,function(note,i)
        local pct=s.envelope and Controls.sample(s.envelope,i,note.start/math.max(inputs.Material.material.duration,1e-9)) or s.percent
        return nil,math.max(1,math.min(127,math.floor(note.velocity*pct/100+.5)))
    end)
end,{percent=80})
local function follow(property)
    return function(inputs)
        local wire=inputs[property]
        local rel=wire.relationship or {}
        local data=V.read(wire.material)
        local values=data[property]
        assert(#values>0,"The guide has no values for "..property)
        local m=inputs.Material.material
        local notes=assert(Props.notes(m))
        local previous
        return P.map(m,function(n,i)
            local contour=property=="Contour" or property=="Intervals"
            if contour and i==1 then previous=n.pitch; return end
            local index=i-(contour and 1 or 0)
            local j=require("reaform.rulesets.material_spec").align(rel.align,index,
                #notes-(contour and 1 or 0),#values,n.start,m,wire.material,data.Onsets)
            local target=values[j]
            local actual=property=="Velocity" and n.velocity or n.pitch
            if property=="Pitch class" then
                target=n.pitch+(target-n.pitch+6)%12-6
            elseif property=="Intervals" then target=previous+target
            elseif contour then
                target=previous+target*math.max(1,math.abs(n.pitch-notes[i-1].pitch))
            end
            if rel.behavior=="Require" then
                assert(actual==target,"Required "..property.." differs at note "..i)
            elseif rel.behavior=="Influence" then
                target=math.floor(actual+(target-actual)*rel.weight/100+.5)
            end
            previous=target
            if property=="Velocity" then return nil,target end
            return target
        end)
    end
end
for _,name in ipairs({"Pitch","Velocity","Contour","Intervals","Pitch class"}) do
    register("follow_"..name,"Transform","Follow "..name,{"Material",name},follow(name))
end
require("reaform.rulesets.transformations")(P)
register("destination","Output","MIDI destination",{"Material"},function(input)
    if input.Material.output=="MIDI" then return require("reaform.rulesets.card_ports").original(input.Material.material) end
    return D.copy(input.Material.material)
end)
return P
