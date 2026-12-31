-- A preset contains policy data only. A recipe gets its own detached copy.
local Compile=require("reaform.rulesets.compile")
local Library=require("reaform.rulesets.library")
local Data=require("reaform.utils.data")
local P=require("reaform.core.persistence")
local S={levels={"error","warning","preference","info","off"},operators={"<=",">=","=","!="}}
local function only(t,fields)
    assert(type(t)=="table","Expected a settings object")
    for k in pairs(t) do assert(fields[k],"Unexpected preset field "..tostring(k)) end
end
local function provider(key)
    local item=assert(Library.get(key),"Unknown generator")
    return require(item.module)
end
function S.catalog(key) return Compile.catalog(provider(key)) end
function S.validate(key,rules)
    local module=provider(key)
    local catalog=Compile.catalog(module)
    assert(type(rules)=="table" and Data.check(rules).ok,"Invalid rules")
    for id,p in pairs(rules) do
        assert(type(id)=="string","Expected rule names")
        local custom=id:sub(1,5)=="user."
        assert(custom or catalog.by_id[id],"Unknown rule "..id)
        only(p,custom and {metric=true,operator=true,value=true,level=true,weight=true,second=true}
            or {limit=true,level=true,weight=true})
        if p.second then only(p.second,{metric=true,operator=true,value=true,join=true}) end
        assert(not custom or p.metric and p.operator and p.value~=nil,"Incomplete custom rule")
        assert(p.level==nil or ({error=true,warning=true,preference=true,info=true,off=true})[p.level],"Unknown rule level")
        assert(p.weight==nil or type(p.weight)=="number" and p.weight>=0 and p.weight<math.huge,"Invalid weight")
    end
    Compile.bind(module,{rules=rules})
    return true
end
local function validate(p)
    only(p,{format=true,version=true,name=true,revision=true,key=true,rules=true})
    assert(p.format=="reaform.rules" and p.version==1,"Unsupported preset format")
    assert(type(p.name)=="string" and #p.name<=80 and p.name:match("%S") and not p.name:find("[%c#]"),
        "Use a name of 1 to 80 bytes without # or control characters")
    assert(type(p.revision)=="number" and math.tointeger(p.revision) and p.revision>=1 and p.revision<100000000,"Invalid revision")
    S.validate(p.key,p.rules)
    return p
end
function S.make(key,name,rules,revision)
    return validate({format="reaform.rules",version=1,key=key,name=name:match("^%s*(.-)%s*$"),
        revision=revision or 1,rules=Data.copy(rules)})
end
function S.apply(op,p)
    validate(p)
    assert(op.ruleset==p.key,"Select a preset for this generator or merge common rules")
    local result=Data.copy(op)
    result.options.rules=Data.copy(p.rules)
    return result
end
function S.encode(p)
    local encoded=P.encode_value(validate(p))
    assert(encoded.ok,"Cannot encode preset")
    return encoded.data
end
function S.decode(text)
    assert(type(text)=="string" and #text<=262144,"Preset exceeds 256 KiB")
    local data=P.decode_value(text)
    assert(data.ok,"Invalid JSON")
    return validate(data.data)
end
function S.read(path)
    local f=assert(io.open(path,"rb"))
    local bytes=f:read(262145)
    f:close()
    return S.decode(bytes)
end
function S.export(path,p)
    assert(path:lower():match("%.json$"),"Choose a new .json file")
    local bytes=S.encode(p)
    local existing=io.open(path,"rb")
    if existing then existing:close(); error("File already exists. Choose a new path.") end
    local tmp=path.."."..require("reaform.core.ids").generate("rules")..".tmp"
    local f=assert(io.open(tmp,"wb"))
    local wrote=f:write(bytes)
    local closed=f:close()
    local ok,copy=pcall(S.read,tmp)
    if not (wrote and closed and ok and Data.equal(copy,p)) then
        os.remove(tmp)
        error("Could not verify preset file")
    end
    local moved,why=os.rename(tmp,path)
    if not moved then os.remove(tmp); error(why) end
    return path
end
function S.next_revision(list,key,name)
    local revision=0
    for _,p in ipairs(list) do
        if p.key==key and p.name==name then revision=math.max(revision,p.revision) end
    end
    return revision+1
end
function S.save(list,key,name,rules,dir)
    local p=S.make(key,name,rules)
    p.revision=S.next_revision(list,key,p.name)
    if dir then
        local id=Data.fingerprint({key,p.name})
        S.export(dir.."/preset-"..id.."-"..p.revision..".json",p)
    end
    table.insert(list,1,p)
    return Data.copy(p)
end
function S.load(dir,enumerate)
    local presets,invalid={},{}
    enumerate(dir,-1)
    local i=0
    while true do
        local name=enumerate(dir,i)
        if not name then break end
        if name:match("^preset%-[%w%-]+%.json$") then
            local ok,p=pcall(S.read,dir.."/"..name)
            if ok then presets[#presets+1]=p else invalid[#invalid+1]=name end
        end
        i=i+1
    end
    table.sort(presets,function(a,b)
        if a.key~=b.key then return a.key<b.key end
        if a.name~=b.name then return a.name<b.name end
        return a.revision>b.revision
    end)
    return presets,invalid
end
-- Only copy policies declared interchangeable by both providers. Custom
-- conditions carry data and are reconstructed by the receiving provider.
function S.compatible(key,p)
    validate(p)
    local a,b=S.catalog(key),S.catalog(p.key)
    local yes,no={},{}
    for id,row in pairs(p.rules) do
        local x,y=a.by_id[id],b.by_id[id]
        local ok=key==p.key or x and y and x.shared and x.shared==y.shared
            or row.metric and a.metrics[row.metric] and b.metrics[row.metric]
                and a.metrics[row.metric].shared and a.metrics[row.metric].shared==b.metrics[row.metric].shared
        if ok then ok=pcall(S.validate,key,{[id]=row}) end
        local into=ok and yes or no
        into[#into+1]=id
    end
    table.sort(yes); table.sort(no)
    return yes,no
end
local function mix(row,a,b,t)
    local left,right=a or {},b or {}
    local result=Data.copy(t<.5 and left or right)
    if not row then
        if not a or not b or not Data.equal(a.second,b.second) or a.metric~=b.metric or a.operator~=b.operator then
            return t<.5 and a or t>=.5 and b or nil
        end
        result.value=math.floor(a.value+(b.value-a.value)*t+.5)
    elseif row.parameter then
        local x=left.limit or not row.parameter.automatic and row.parameter.default
        local y=right.limit or not row.parameter.automatic and row.parameter.default
        if x and y and (left.limit or right.limit) then result.limit=math.floor(x+(y-x)*t+.5) end
    end
    local base=row and row.weight or 1
    local function amount(r)
        local level=r.level or (row and row.level) or "error"
        if level=="preference" or level=="warning" then return r.weight or base end
        if level=="off" or level=="info" then return 0 end
    end
    local x,y=amount(left),amount(right)
    if x and y and (x>0 or y>0) then
        local level=result.level or row and row.level or "error"
        if level=="off" or level=="info" then
            local active=x>0 and left or right
            result.level=active.level or row.level
        end
        result.weight=x+(y-x)*t
    end
    if next(result) then return result end
end
function S.combine(key,current,p,selection,percent)
    S.validate(key,current)
    local ids,skipped=S.compatible(key,p)
    local result=Data.copy(current)
    local catalog=S.catalog(key)
    local allowed={}
    for _,id in ipairs(ids) do allowed[id]=true end
    -- Blending two presets of the same generator includes the implicit
    -- defaults on the right. Merging only touches explicit edits.
    if percent~=nil then
        assert(type(percent)=="number" and percent>=0 and percent<=100,"Use 0 to 100 percent")
        if key==p.key then for id in pairs(current) do allowed[id]=true end end
    end
    for id in pairs(allowed) do
        if not selection or selection[id] then
            local target=p.rules[id]
            if not percent or percent==100 then result[id]=Data.copy(target)
            elseif percent>0 then result[id]=Data.copy(mix(catalog.by_id[id],current[id],target,percent/100)) end
        end
    end
    S.validate(key,result)
    return result,skipped
end
local function outcome(result)
    if not result.ok then
        local e=result.errors[1]
        error(tostring((e.details or {}).reason or e.message),0)
    end
    return result.data
end
-- Use one scale for both takes. The displayed contributions come from
-- the same evaluation functions as the library, including positive scores.
function S.compare(op,ref,first)
    local key=op.ruleset
    assert(ref or not Library.get(key).reference,"Connect a source before previewing")
    S.validate(key,first)
    S.validate(key,op.options.rules)
    local a=Data.copy(op)
    a.options.rules=Data.copy(first)
    local takes={}
    for i,recipe in ipairs({a,op}) do
        local m=outcome(Library.run(recipe,ref))
        local self=outcome(Library.run(recipe,ref,m)).evaluation
        assert(self.passed,"Generated take failed its own evaluation")
        local context=Data.copy(op.options)
        context.reference,context.candidate=ref,m
        local spec=Compile.bind(provider(key),context)
        local parts={}
        for _,constraint in ipairs(spec.constraints) do
            local row=constraint.evaluation_function(context)
            local d=row.metadata
            parts[#parts+1]={id=constraint.id,score=d.score,count=#d.positions,level=d.level,passed=row.passed}
        end
        local verdict=outcome(Library.run(op,ref,m)).evaluation
        takes[i]={material=m,parts=parts,score=verdict.score,passed=verdict.passed}
    end
    return takes
end
return S
