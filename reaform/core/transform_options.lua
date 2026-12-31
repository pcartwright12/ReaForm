-- Optional, persisted controls shared by graph transformations.
local D=require("reaform.utils.data")
local Options={}
function Options.supports(op,provider)
    if op.kind=="process" then
        local d=provider.processes and provider.processes.index[op.ruleset]
        return d and d.family=="Transform"
    end
    return op.kind=="relation" or op.kind=="sequence" or op.kind=="parallel" or op.kind=="compose"
        or op.kind=="generate" and (op.ruleset=="harmony_net" or op.ruleset=="duet_net")
end
Options.conditions={"Always","Strong beats","Weak beats","Off beats","Rising","Falling","Repeated pitch","Chord","Single attack","Selected in MIDI"}
Options.curves={"Linear","Smooth","Steps"}
Options.preserve={"pitch","onsets","lengths","velocity","channel","count","messages"}
Options.defaults={
    low=0,high=127,minimum=0,maximum=127,channel=0,voice="",first=0,last=0,
    condition="Always",pulse=1,meter=4,threshold=0,
    strength=100,probability=100,seed=1,iterations=1,
    start=0,finish=0,curve="Linear",morph=0,morph_end=100
}
local bounds={
    low={0,127,true},high={0,127,true},minimum={0,127,true},maximum={0,127,true},
    channel={0,16,true},first={0},last={0},pulse={0.00001},meter={1,128,true},
    threshold={0,100000,true},strength={0,100},strength_end={0,100},probability={0,100},
    probability_end={0,100},seed={0,2147483647,true},iterations={1,32,true},
    start={0},finish={0},morph={0,100},morph_end={0,100}
}
function Options.normalize(settings)
    local o=D.copy(Options.defaults)
    for k,v in pairs(settings or {}) do o[k]=v end
    return o
end
function Options.parameters(op,provider)
    local result={}
    local function add(key,label,integer)
        result[#result+1]={key=key,label=label or key,integer=integer}
    end
    if op.kind=="relation" then
        add("transpose","Transpose",true)
        add("duration_scale","Time ratio")
        add("repeats","Repeats",true)
        if op.inversion_axis then add("inversion_axis","Inversion axis",true) end
        add("leading_silence","Rest before")
        add("ending_silence","Rest after")
    elseif op.kind=="sequence" then
        add("repeats","Repeats",true)
        add("trailing_silence","Rest after")
    elseif op.kind=="process" then
        local def=provider.processes.index[op.ruleset]
        if def.fields then
            for _,field in ipairs(def.fields) do
                if type(field[3])=="number" then add(field[1],field[2],field[4]=="integer") end
            end
        elseif op.ruleset=="velocity" then add("percent","Velocity (%)")
        elseif op.ruleset=="channel" then add("channel","Channel",true) end
    elseif op.ruleset=="duet_net" then add("gap","Voice gap",true) end
    return result
end
local function contains(list,v)
    for _,x in ipairs(list) do if x==v then return true end end
end
function Options.validate(op,provider)
    if op.mechanisms==nil then return true end
    if not Options.supports(op,provider) or type(op.mechanisms)~="table" then return false,"Unsupported transformation controls" end
    local o=Options.normalize(op.mechanisms)
    for key,b in pairs(bounds) do
        local v=o[key]
        if v~=nil and (type(v)~="number" or v<b[1] or b[2] and v>b[2] or b[3] and v%1~=0) then
            return false,"Check transformation setting "..key
        end
    end
    if o.low>o.high or o.minimum>o.maximum or o.last~=0 and o.last<=o.first or o.finish~=0 and o.finish<=o.start then
        return false,"Check the pitch, velocity, selection and ramp ranges"
    end
    if not contains(Options.conditions,o.condition) or not contains(Options.curves,o.curve) or type(o.voice)~="string" then
        return false,"Choose a valid transformation condition, curve and voice"
    end
    for _,key in ipairs(Options.preserve) do
        if o["keep_"..key]~=nil and type(o["keep_"..key])~="boolean" then return false,"Invalid preservation setting" end
    end
    if o.parameter then
        for _,p in ipairs(Options.parameters(op,provider)) do
            if p.key==o.parameter and type(o.target)=="number" and (not p.integer or o.target%1==0) then return true end
        end
        return false,"Choose an available parameter and a valid end value"
    end
    return true
end
return Options
