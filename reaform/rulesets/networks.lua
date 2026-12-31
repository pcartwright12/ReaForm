local D=require("reaform.utils.data")
local H=require("reaform.rulesets.harmonic_network")
local M=require("reaform.rulesets.structural_duet")
local solve=require("reaform.engine.network_solver")
local R={harmony_net=H,duet_net=M}
function R.options(key)
    return {network=R[key].example(),seed=1,layer="surface",gap=0}
end
function R.render(key,o)
    local net=o.network
    local out={id=key,events={},duration=0}
    local function note(p,t,d,ch)
        local events=out.events
        events[#events+1]={kind="note",id="note"..(#events+1),pitch=p,start=t,duration=d,channel=ch,velocity=84}
        out.duration=math.max(out.duration,t+d)
    end
    if key=="harmony_net" then
        local assignments,cost=solve(net,H)
        assert(assignments,cost)
        out.assignment,out.cost=assignments,cost
        for _,c in ipairs(net.cards) do
            local x=assignments[c.id]
            if x.voicing then
                for i,p in ipairs(x.voicing) do note(p,c.at,4,i-1) end
            end
        end
    else
        local result,lines=M.realize(o)
        assert(M.verify(result,lines,o.gap),"Reduction failed")
        local t=0
        for k,pair in ipairs(result) do
            local span=lines[1].spans[k]
            for i,l in ipairs(pair) do
                if o.layer=="structure" then note(lines[i].pitches[k],t,span,i-1)
                elseif o.layer=="surface" or o.layer==tostring(i) then
                    for _,x in ipairs(l.notes) do note(x.pitch,t+x.start*span,x.duration*span,i-1) end
                end
            end
            t=t+span
        end
    end
    table.sort(out.events,function(a,b)
        if a.start==b.start then return a.channel<b.channel end
        return a.start<b.start
    end)
    assert(#out.events>0,"No events in network")
    if o.plan then
        local plan=o.plan
        local duration=out.duration
        local original=out.events
        out.events={}
        local t=0
        assert(#plan.sections>0 and #plan.sections<=32,"Choose 1 to 32 sections")
        for _,section in ipairs(plan.sections) do
            local lo,hi=section.first,section.last or duration
            assert(lo>=0 and hi<=duration and hi>lo and section.repeats>=1 and section.repeats<=16,"Invalid section or repeats")
            for _=1,section.repeats do
                for _,e in ipairs(original) do
                    local start,finish=math.max(e.start,lo),math.min(e.start+e.duration,hi)
                    if finish>start then
                        assert(#out.events<20000,"Plan exceeds 20000 events")
                        local copy=D.copy(e)
                        copy.start,copy.duration=t+start-lo,finish-start
                        copy.id="part"..(#out.events+1)
                        out.events[#out.events+1]=copy
                    end
                end
                t=t+hi-lo
            end
        end
        out.duration=t
        for _,e in ipairs(out.events) do
            local v=plan.parts[e.channel+1]
            local u=e.start/t
            e.velocity=math.floor(v.start+(v.finish-v.start)*u+.5)
            e.channel=v.channel-1
            assert(e.velocity>=1 and e.velocity<=127 and e.channel>=0 and e.channel<=15,"Check velocity or MIDI channel")
        end
        assert(#out.events>0,"Empty form")
    end
    return out
end
function R.plan()
    local plan={sections={{first=0,repeats=1}},parts={}}
    for i=1,4 do plan.parts[i]={start=80,finish=96,channel=i} end
    return plan
end
function R.resolve(opts,inputs)
    local options=D.copy(opts)
    local targets,byId={},{}
    for _,c in ipairs(options.network.cards) do
        if c.kind=="motif" then
            targets[#targets+1]=c
            byId[c.id]=c
        end
    end
    local used={}
    for i,input in ipairs(inputs or {}) do
        local id=(opts.mapping or {})[input.edge_id]
        local target=id and byId[id] or targets[i]
        assert(target and not used[target.id],"Choose distinct destination motifs for each graph input")
        used[target.id]=true
        local line=require("reaform.rulesets.contour").extract(input.material)
        target.values=target.values.notes and {notes=line.pitches} or line
    end
    return options
end
function R.run(key,opts,inputs)
    local ok,material=pcall(function() return R.render(key,R.resolve(opts,inputs)) end)
    if not ok then return D.fail("network.conflict",tostring(material)) end
    return require("reaform.core.material").validate(material)
end
function R.explore(key,options,first,last)
    local base=D.copy(options)
    assert(first>=1 and last>=first,"Check the position selection")
    if key=="duet_net" then
        local original=M.realize(base)
        base.frozen={}
        for i,pair in ipairs(original) do
            if i<first or i>last then base.frozen[tostring(i)]=pair end
        end
    else
        local assigned=assert(solve(base.network,H))
        local order={}
        for _,c in ipairs(base.network.cards) do if c.kind=="harmony" then order[#order+1]=c end end
        table.sort(order,function(a,b) if a.at==b.at then return a.id<b.id end return a.at<b.at end)
        for i,c in ipairs(order) do if i<first or i>last then
            c.values=assigned[c.id];c.locks={root=true,quality=true,voicing=true}
        end end
    end
    local results,seen={},{}
    for i=0,7 do
        local o=D.copy(base)
        if key=="duet_net" then o.seed=o.seed+i
        else o.network.variant=(o.network.variant or 0)+i end
        local m=R.run(key,o)
        if m.ok then
            local hash=D.canonical(m.data.events)
            if not seen[hash] then
                results[#results+1]={options=o,material=m.data}
                seen[hash]=true
            end
        end
        if #results>=4 then break end
    end
    return results
end
return R
