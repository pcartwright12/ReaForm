local D=require("reaform.utils.data")
local C={}
function C.targets(op)
    if op.kind=="generate" then return {"seed"} end
    if op.kind=="relation" then return {"transpose","duration_scale","repeats"} end
    if op.kind=="process" then
        if op.ruleset=="velocity" then return {"percent"} end
        if op.ruleset=="channel" then return {"channel"} end
        if op.ruleset=="pitch_stats" then return {"limit"} end
    end
    return {}
end
function C.valid(source,target,key)
    if source.kind~="process" or source.ruleset~="control" then return false end
    for _,k in ipairs(C.targets(target)) do if k==key then return true end end
    return false
end
function C.parse(settings)
    local values={}
    for s in settings.values:gmatch("[^,%s]+") do
        local n=tonumber(s)
        assert(n and math.abs(n)<=1000000 and #values<256,"Use up to 256 finite numeric values")
        values[#values+1]=n
    end
    assert(#values>0,"Specify a control value")
    assert(({Constant=true,Pattern=true,Curve=true,Random=true})[settings.mode],"Choose a control mode")
    return {mode=settings.mode,values=values,seed=assert(math.tointeger(settings.seed))}
end
function C.sample(control,i,fraction)
    local v=control.values
    if control.mode=="Pattern" then return v[1+(i-1)%#v] end
    if control.mode=="Curve" then
        local x=math.max(0,math.min(1,fraction))*(#v-1)
        local j=math.floor(x)
        return v[1+j]+((v[2+j] or v[1+j])-v[1+j])*(x-j)
    end
    if control.mode=="Random" then
        local x=(control.seed+i*2654435761)&0x7fffffff
        return v[1+((x~(x>>16))*48271%2147483647)%#v]
    end
    return v[1]
end
function C.resolve(op,controls)
    op=D.copy(op)
    for key,m in pairs(controls) do
        local c=assert(m.control,"Missing control output")
        local v=C.sample(c,1,0)
        if key=="percent" then op.settings.envelope=c
        else
            assert(c.mode=="Constant","Use Constant for "..key)
            if key~="duration_scale" then assert(math.tointeger(v),"An integer is required") end
            if key=="duration_scale" then assert(v>0 and v<=100,"Use a time ratio above zero through 100") end
            if key=="repeats" then assert(v>=1 and v<=1000,"Use 1 to 1000 repeats") end
            local settings=op.options or op.settings or op
            settings[key]=v
        end
    end
    return op
end
return C
