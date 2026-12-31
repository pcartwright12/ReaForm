-- Package-side adapter. Providers declare which measurements their sequences
-- support. The engine receives a normal compiled specification.
local Search=require("reaform.engine.rule_search")
local Data=require("reaform.utils.data")
local M={}
local specs={}
local comparisons={
    ["<="]=function(a,b) return a<=b end, [">="]=function(a,b) return a>=b end,
    ["="]=function(a,b) return a==b end, ["!="]=function(a,b) return a~=b end
}
local function integer(value,meta)
    return type(value)=="number" and math.tointeger(value) and value>=meta.min and value<=meta.max
end
local function extended(spec,ctx)
    local extra,limits={},{}
    for id,row in pairs(ctx.rules or {}) do
        if id:sub(1,5)=="user." then
            extra[#extra+1]=id
        elseif row.limit~=nil then limits[id]=row.limit end
    end
    if not next(limits) and #extra==0 then return end
    assert(#extra<=32,"Use at most 32 custom conditions")
    local copy={}
    for k,v in pairs(spec) do copy[k]=v end
    copy.rules={}
    for i,r in ipairs(spec.rules) do
        local limit=limits[r.id]
        if limit~=nil then
            assert(r.parameter and integer(limit,r.parameter),"Invalid threshold for "..r.id)
            local rule={}
            for k,v in pairs(r) do rule[k]=v end
            rule.test=function(s,q,j) return r.test(s,q,j,limit) end
            rule.description=r.parameter.title.." = "..limit
            copy.rules[i]=rule
            limits[r.id]=nil
        else copy.rules[i]=r end
    end
    assert(not next(limits),"Unknown rule threshold")
    table.sort(extra)
    for _,id in ipairs(extra) do
        local p=ctx.rules[id]
        local metric=assert(spec.measurements[p.metric],"Unsupported measurement")
        local op=assert(comparisons[p.operator],"Choose a comparison")
        assert(id:match("^user%.[%w_%-]+$") and #id<=53 and integer(p.value,metric),"Invalid custom condition")
        local function accept(x) return x==nil or op(x,p.value) end
        local function test(s,q,i)
            return metric.test(s,q,i,accept)
        end
        if p.second then
            local r=p.second
            local other=assert(spec.measurements[r.metric],"Invalid second measurement")
            local check=assert(comparisons[r.operator],"Invalid second operator")
            assert(integer(r.value,other) and (r.join=="AND" or r.join=="OR" or r.join=="UNLESS"),"Invalid condition group")
            local first=test
            test=function(s,q,i)
                local a=first(s,q,i)
                local b=other.test(s,q,i,function(x)return x==nil or check(x,r.value) end)
                if r.join=="AND" then return a and b end
                if r.join=="OR" then return a or b end
                return a and not b
            end
        end
        copy.rules[#copy.rules+1]={id=id,description=metric.title.." "..p.operator.." "..p.value,
            test=test}
    end
    return Search.compile(copy)
end
function M.compile(spec)
    spec.measurements={}
    for _,m in ipairs(spec.metrics or spec.shape and require("reaform.rulesets.pitch_conditions")(spec.shape) or {}) do
        spec.measurements[m.id]=m
    end
    local result=Search.compile(spec)
    specs[spec.id]=spec
    -- Keep provider-specific generation decorators (planning, range advice)
    -- around the customized search, with no module or recipe mutation.
    local original=result.generator_strategy
    result.generator_strategy=function(ctx)
        local custom=extended(spec,ctx)
        return (custom and custom.generator_strategy or original)(ctx)
    end
    return result
end
function M.bind(module,ctx)
    local spec=specs[module.id]
    if not spec then return module end
    return extended(spec,ctx or {}) or module
end
function M.evaluate(module,ctx)
    local ok,bound=pcall(M.bind,module,ctx)
    if not ok then return Data.fail("studio.invalid",tostring(bound)) end
    return require("reaform.engine.evaluator").evaluate(bound,ctx)
end
function M.catalog(module)
    local spec=assert(specs[module.id],"No Studio descriptors for this generator")
    local out={id=spec.id,domain=spec.domain_name,rules={},by_id={},shape=spec.shape}
    out.metrics={}
    for id,m in pairs(spec.measurements) do
        out.metrics[id]={id=id,shared=m.shared,title=m.title,min=m.min,max=m.max}
    end
    for _,rule in ipairs(spec.rules) do
        local param=rule.parameter
        local row={id=rule.id,description=rule.description,level=rule.level or "error",
            weight=rule.weight or 1,parameter=param and {title=param.title,min=param.min,max=param.max,
                default=param.default,automatic=param.automatic},shared=rule.shared}
        out.rules[#out.rules+1]=row
        out.by_id[rule.id]=row
    end
    return out
end
return M
