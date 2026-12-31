-- A specification owns the domain, prefix predicates and serialization.
-- Only this module owns traversal, budgets and severity handling.
local Search = {}
local levels = {error=true, warning=true, preference=true, info=true, off=true}

local function policy(rule, ctx)
    local override = (ctx.rules or {})[rule.id] or {}
    local level = override.level or rule.level or "error"
    local weight = override.weight or rule.weight or 1
    assert(levels[level] and type(weight)=="number" and weight>=0 and weight<math.huge, "Invalid rule policy")
    return level, weight
end

local function check(rule, state, seq, i, level, weight)
    if level=="off" then return true,0 end
    local ok = rule.test(state,seq,i)
    if ok then return true, level=="preference" and weight or 0 end
    return level~="error", level=="warning" and -weight or 0, true
end

local function solve(spec,ctx)
    local state = spec.prepare(ctx)
    local seed = assert(math.tointeger(ctx.seed or 1), "Expected integer seed")
    local budget = math.tointeger(ctx.budget or 40000)
    assert(budget and budget>0 and budget<=100000,"Invalid search budget")
    local function random()
        seed = (1664525*seed + 1013904223) & 0xffffffff
        return seed / 4294967296
    end
    local active,seq = {},{}
    for _,rule in ipairs(spec.rules) do
        local level,weight = policy(rule,ctx)
        if level~="off" then active[#active+1]={rule,level,weight} end
    end
    local exhausted={}
    local function visit(i)
        if i>state.n then return true end
        local key=spec.prefix_key and spec.prefix_key(state,seq,i)
        if key and exhausted[key] then return false end
        local ranked={}
        for k,v in ipairs(spec.domain(state,seq,i)) do
            budget=budget-1
            if budget<0 then error("Search budget exhausted at position "..i) end
            seq[i]=v
            local score,valid = random()*2,true
            for _,entry in ipairs(active) do
                local ok,delta=check(entry[1],state,seq,i,entry[2],entry[3])
                if not ok then valid=false break end
                score=score+delta
            end
            if valid then ranked[#ranked+1]={value=v,score=score,index=k} end
        end
        table.sort(ranked,function(a,b)
            if a.score==b.score then return a.index<b.index end
            return a.score>b.score
        end)
        for _,item in ipairs(ranked) do
            seq[i]=item.value
            if visit(i+1) then return true end
        end
        seq[i]=nil
        if key then exhausted[key]=true end
    end
    assert(visit(1),"No solution for these inputs and constraints")
    return spec.render(state,seq,ctx)
end

function Search.compile(spec)
    assert(type(spec.domain_name)=="string" and spec.domain_name:match("%S"),"Explicit domain_name required")
    local constraints,ids={},{}
    for _,rule in ipairs(spec.rules) do
        assert(not ids[rule.id],"Duplicate rule "..rule.id)
        ids[rule.id]=true
        constraints[#constraints+1]={
            id=rule.id,description=rule.description,applicable_object_types={"Material"},
            evaluation_function=function(ctx)
                local level,weight=policy(rule,ctx)
                local candidate=assert(ctx.candidate or ctx.target,"Choose material to evaluate")
                local input={}
                for k,v in pairs(ctx) do input[k]=v end
                input.candidate=candidate.properties or candidate
                local state=spec.prepare(input)
                local seq=spec.read(state,input.candidate)
                local positions,locations,score={},{},0
                for i=1,state.n do
                    local _,delta,miss=check(rule,state,seq,i,level,weight)
                    score=score+delta
                    if miss then
                        positions[#positions+1]=i
                        if spec.locate then locations[#positions]=spec.locate(state,seq,i,rule.id) end
                    end
                end
                return {passed=level~="error" or #positions==0,
                    metadata={positions=positions,locations=spec.locate and locations or nil,
                        level=level,score=score,description=rule.description}}
            end
        }
    end
    return {id=spec.id,name=spec.name,domain=spec.domain_name,
        module_path=spec.path,object_types={"Material"},constraints=constraints,transformations={},
        generator_strategy=function(ctx)
            local material=solve(spec,ctx)
            return {id=material.id,type="Material",properties=material,relationships={}}
        end,
        evaluation_strategy=function(payload)
            local failed,details,score={},{},0
            local warnings,notices={},{}
            for _,c in ipairs(payload.constraints) do
                if not c.passed then failed[#failed+1]=c.constraint_id end
                score=score+c.metadata.score
                if #c.metadata.positions>0 then
                    details[#details+1]={id=c.constraint_id,detail=c.metadata}
                    local level=c.metadata.level
                    if level=="warning" or level=="info" then
                        local list=level=="warning" and warnings or notices
                        list[#list+1]={code=c.constraint_id,message=c.metadata.description,positions=c.metadata.positions}
                    end
                end
            end
            return {passed=#failed==0,failed_rule_ids=failed,score=score,warnings=warnings,
                advisory_notices=notices,metadata={diagnostics=details}}
        end}
end
return Search
