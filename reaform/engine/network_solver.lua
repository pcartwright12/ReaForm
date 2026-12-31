-- A finite weighted constraint problem. Factors run once both ends are bound.
-- Nonnegative costs allow pruning. No writes to the user's assignments.
local N=require("reaform.core.network")
local D=require("reaform.utils.data")
return function(net,provider,budget)
    local by=N.validate(net,provider)
    local vars,assigned,edges,blocked={},{},{},{}
    for _,c in ipairs(net.cards) do
        local v={id=c.id,options={}}
        for _,x in ipairs(provider.domain(c,net,by)) do
            local allowed=true
            for key,locked in pairs(c.locks) do
                if locked and not D.equal(x[key],c.values[key]) then allowed=false end
            end
            if allowed then v.options[#v.options+1]=x end
        end
        if #v.options==0 then return nil,"No candidates for "..c.id..". Check its locked properties." end
        vars[#vars+1]=v
        edges[c.id]={}
    end
    -- Prefer endpoints that can reject assignments before softer objectives.
    local hard={}
    for _,e in ipairs(net.links) do
        if e.enabled and provider.links[e.kind].mode~="preference" then hard[e.from],hard[e.to]=true,true end
    end
    table.sort(vars,function(a,b)
        if #a.options>1 and #b.options>1 and hard[a.id]~=hard[b.id] then return hard[a.id]==true end
        if #a.options==#b.options then return a.id<b.id end
        return #a.options<#b.options
    end)
    for _,e in ipairs(net.links) do if e.enabled then
        for _,id in ipairs({e.from,e.to}) do table.insert(edges[id],e) end
    end end
    local best,cost,steps=nil,math.huge,0
    local function visit(i,total)
        if total>=cost then return end
        local v=vars[i]
        if not v then best,cost=D.copy(assigned),total;return end
        for _,x in ipairs(v.options) do
            steps=steps+1
            if steps>(budget or 250000) then return end
            assigned[v.id]=x
            local nextCost=total
            for _,e in ipairs(edges[v.id]) do
                local a,b=assigned[e.from],assigned[e.to]
                if a and b then
                    local rule=provider.links[e.kind]
                    local delta=rule.test(a,b,e)
                    if delta==false then
                        blocked[e.id.." ("..e.from..", "..e.to..")"]=true
                        nextCost=math.huge;break
                    end
                    assert(type(delta)=="number" and delta>=0)
                    nextCost=nextCost+delta*(rule.mode=="preference" and e.weight or 1)
                end
            end
            visit(i+1,nextCost)
            assigned[v.id]=nil
            if cost==0 then return end
        end
    end
    visit(1,0)
    if steps>(budget or 250000) then return nil,"Search budget reached. Narrow the domains or fix a property." end
    if not best then
        local ids={}
        for id in pairs(blocked) do ids[#ids+1]=id end
        table.sort(ids)
        return nil,"No assignment. Rejected by "..table.concat(ids,", ")..". Review endpoint locks or disable a conflicting link."
    end
    return best,cost,steps
end
