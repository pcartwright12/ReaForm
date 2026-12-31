local C=require("reaform.rulesets.contour")
local N=require("reaform.core.network")
local H=require("reaform.rulesets.harmonic_network")
local L=require("reaform.rulesets.library")
local M={cards={motif={pitches="notes",spans="spans"},structure={line="source",anchor="anchor"}},
    types={notes=H.types.notes,source=function(v)return v=="cantus" or v=="counterpoint" end,
        anchor=function(v)return v=="first" or v=="peak" or v=="last" or v=="trough" end,
        spans=function(v)
            if type(v)~="table" then return false end
            for _,n in ipairs(v) do if type(n)~="number" or n<=0 then return false end end
            return true
        end},
    links={elaborate={from={"pitches","notes"},to={"line","source"},mode="derivation"}}}
function M.example()
    local n=N.new()
    for i,name in ipairs({"cantus","counterpoint"}) do
        N.add(n,name,"structure",{line=name,anchor="first"})
        for j=1,2 do
            local id="M"..(2*i+j-2)
            local direction=i==1 and -1 or 1
            N.add(n,id,"motif",{pitches={60,60+direction*j,60+direction*(j+2),60+direction*j},spans={1,1,1,1}})
            N.connect(n,"map"..id,"elaborate",id,name)
        end
    end
    return n
end
local function source(key,options,ref)
    local op={ruleset=key,options=options}
    local r=L.run(op,ref)
    assert(r.ok,r.errors[1] and r.errors[1].message)
    assert(L.run(op,ref,r.data).data.evaluation.passed,"Invalid structural line")
    return r.data
end
function M.structure(o)
    local opts={seed=o.cfSeed or 3,profile=o.profile or "textbook_v1",rules=o.cfRules}
    local a=source("cantus",opts)
    local b=source("counterpoint",{seed=o.cpSeed or 1,profile=opts.profile,rules=o.cpRules},a)
    return {C.extract(a),C.extract(b)}
end
local function compatible(a,b,gap)
    for _,x in ipairs(a.notes) do for _,y in ipairs(b.notes) do
        if x.start<y.start+y.duration-1e-9 and y.start<x.start+x.duration-1e-9 and y.pitch-x.pitch<gap then return false end
    end end
    return true
end
function M.realize(o)
    assert(type(o.gap or 0)=="number" and (o.gap or 0)>=0,"Choose a nonnegative minimum gap")
    local net=o.network
    local cards=N.validate(net,M)
    local lines=M.structure(o)
    local pools,anchors={{},{}},{}
    for _,e in ipairs(net.links) do if e.enabled then
        local v=cards[e.to].values
        local i=v.line=="cantus" and 1 or 2
        local m=cards[e.from].values
        assert(#m.pitches==#m.spans,"Pitch and rhythm counts must agree")
        table.insert(pools[i],m)
        anchors[i]=v.anchor
    end end
    local result={}
    for k=1,#lines[1].pitches do
        local locked=o.frozen and o.frozen[tostring(k)]
        if locked then result[k]=locked else
        local function map(i,offset)
            local pool=pools[i]
            assert(#pool>0,"Connect a motif to each structure")
            local m=pool[1+(k-1+(o.seed or 1)-1+offset)%#pool]
            return C.map(m,lines[i].pitches[k],anchors[i],1)
        end
        for a=0,#pools[1]-1 do
            for b=0,#pools[2]-1 do
                local x,y=map(1,a),map(2,b)
                if compatible(x,y,o.gap or 0) then result[k]={x,y};break end
            end
            if result[k] then break end
        end
        end
        assert(result[k],"No compatible motifs at position "..k..". Review spacing and anchors.")
    end
    return result,lines
end
function M.verify(result,lines,gap)
    if #result~=#lines[1].pitches then return false end
    for k,pair in ipairs(result) do
        for i=1,2 do
            local line=pair[i]
            local expected=0
            for _,e in ipairs(line.notes) do
                if math.abs(e.start-expected)>1e-8 or e.duration<=0 then return false end
                expected=expected+e.duration
            end
            if math.abs(expected-1)>1e-8 then return false end
            if line.notes[line.anchor].pitch~=lines[i].pitches[k] then return false end
        end
        if not compatible(pair[1],pair[2],gap or 0) then return false end
    end
    return true
end
return M
