local Material=require("reaform.core.material")
local Props=require("reaform.core.property_composition")
local D=require("reaform.utils.data")
local Options=require("reaform.core.transform_options")
local Mix=require("reaform.engine.transform_mix")
local Runner={}

-- Only pure musical operations are eligible for repeated evaluation.
local function once(op,inputs,id,provider,skipped)
    if op.kind=="relation" then return Material.variation(inputs[1].material,id,op,skipped) end
    if op.kind=="compose" then return Props.compose(inputs,id) end
    if op.kind=="parallel" then return Material.parallel(inputs,id) end
    if op.kind=="generate" then return provider.run(op,inputs[1] and inputs[1].material,nil,inputs) end
    if op.kind=="process" then return provider.processes.execute(op,inputs) end
    local sequence,repeats={},op.repeats or 1
    local count=0
    for _,input in ipairs(inputs) do count=count+#input.material.events end
    if type(repeats)~="number" or repeats<1 or repeats%1~=0 or repeats>10000 then
        return D.fail("composition.invalid_repeats","Arrangement repetitions must be an integer from 1 to 10000.")
    elseif count*repeats>Material.MAX_EVENTS or #inputs*repeats>100000 then
        return D.fail("material.event_limit","Arrangement expansion exceeds the current processing limit.")
    end
    for occurrence=1,repeats do
        for _,input in ipairs(inputs) do
            sequence[#sequence+1]={material=input.material,edge_id=input.edge_id.."/"..occurrence,gap_before=input.gap_before}
        end
    end
    local result=Material.sequence(sequence,id)
    if result.ok then result.data.duration=result.data.duration+(op.trailing_silence or 0) end
    return result
end

-- Evaluate the parameter itself (including integer and diatonic settings).
-- Sample short lines at their actual attacks and bound work for dense clips.
local function automate(recipe,working,id,provider,o,pass,wet,source,skipped)
    local settings=recipe.settings or recipe.options or recipe
    local key=o.parameter
    if key=="percent" and settings.envelope then
        return D.fail("transform.control","Disconnect the velocity control before automating its percentage.")
    end
    local integer
    for _,p in ipairs(Options.parameters(recipe,provider)) do
        if p.key==key then integer=p.integer end
    end
    local start=settings[key] or ((key=="repeats" or key=="duration_scale") and 1 or 0)
    local duration=source.duration
    local finish=o.finish>0 and o.finish or duration
    if finish<=o.start or o.target==start then return Material.validate(wet) end
    local times,points,seen={},{},{}
    for _,e in ipairs(source.events) do
        times[e.id]=e.start
        if e.start>o.start and e.start<finish and not seen[e.start] then
            points[#points+1]=e.start
            seen[e.start]=true
        end
    end
    if #points==0 or #points>15 then
        points={}
        for i=1,15 do points[i]=o.start+(finish-o.start)*i/16 end
    else table.sort(points) end
    points[#points+1]=finish
    local variant=D.copy(recipe)
    local previous=start
    for _,t in ipairs(points) do
        local value=start+(o.target-start)*Mix.curve(o,t,duration)
        if integer then value=math.floor(value+0.5) end
        if value~=previous then
            local controls=variant.settings or variant.options or variant
            controls[key]=value
            local r=once(variant,working,id,provider,skipped)
            if not r.ok then return r end
            wet=Mix.apply(wet,r.data,o,pass,"automation",{at=t,times=times})
            previous=value
        end
    end
    return Material.validate(wet)
end

-- Both network providers accept single-line motifs. Use the highest note of
-- each attack when feeding the previous polyphonic realization back in.
local function motif(m)
    local result={events={},id=m.id,duration=m.duration}
    for _,n in ipairs(assert(Props.notes(m))) do
        local last=result.events[#result.events]
        if not last or last.start~=n.start then
            result.events[#result.events+1]={id=n.on.id,kind="note",start=n.start,duration=n.duration,pitch=n.pitch}
        elseif n.pitch>last.pitch then last.pitch=n.pitch end
    end
    return result
end
local function evaluate(op,inputs,id,provider,morph)
    local good,why=Options.validate(op,provider)
    if not good then return D.fail("transform.settings",why) end
    local o=Options.normalize(op.mechanisms)
    o.unlocking=op.ruleset=="lock" and op.settings.action=="Unlock"
    local recipe=D.copy(op)
    recipe.mechanisms=nil
    local primary=1
    for i,input in ipairs(inputs) do
        if input.port=="Material" or op.kind=="compose" and input.port=="Rhythm" then primary=i;break end
    end
    local current=inputs[primary] and inputs[primary].material
    local working={}
    for i,input in ipairs(inputs) do working[i]=input end
    local assessment
    for pass=1,o.iterations do
        if pass>1 then
            local prior=inputs[primary]
            local nextInput={material=current,edge_id=prior and prior.edge_id or "feedback"}
            if prior then
                for k,v in pairs(prior) do if k~="material" then nextInput[k]=v end end
            end
            if op.kind=="generate" then nextInput.material=motif(current) end
            working[primary]=nextInput
        end
        if current and not Mix.active(current,o) then break end
        local skipped=op.kind=="relation" and Mix.excluded(current,o,pass)
        local result,report=once(recipe,working,id,provider,skipped)
        if not result.ok then return result end
        assessment=report
        local wet=result.data
        if o.parameter then
            local automated=automate(recipe,working,id,provider,o,pass,wet,current or wet,skipped)
            if not automated.ok then return automated end
            wet=automated.data
        end
        if morph then wet=Mix.apply(wet,morph,o,pass,"morph") end
        current=Mix.apply(current or {events={},duration=wet.duration,id=id},wet,o,pass,"effect")
    end
    return Material.validate(current),assessment
end

function Runner.run(op,inputs,id,provider,morph)
    if not op.mechanisms and not morph then return once(op,inputs,id,provider) end
    local ok,result,report=pcall(evaluate,op,inputs,id,provider,morph)
    if not ok then return D.fail("transform.execution",tostring(result)) end
    return result,report
end
return Runner
