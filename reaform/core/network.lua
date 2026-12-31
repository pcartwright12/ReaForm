-- Persistent records only. Descriptors and executable functions live in providers.
local D=require("reaform.utils.data")
local N={}
function N.new() return {version=1,cards={},links={}} end
function N.add(net,id,kind,values,at)
    local c={id=id,kind=kind,values=D.copy(values),at=at or 0,locks={}}
    net.cards[#net.cards+1]=c
    return c
end
function N.index(net,provider)
    assert(D.check(net).ok and net.version==1 and #net.cards<=128,"Invalid network version or size")
    local by={}
    for _,c in ipairs(net.cards) do
        assert(c.id:match("^[%w_%-]+$") and not by[c.id],"Invalid or duplicate card ID")
        local ports=assert(provider.cards[c.kind],"Unknown card "..c.kind)
        assert(type(c.at)=="number" and c.at>=0,"Invalid placement")
        for k in pairs(c.values) do assert(ports[k],"Unknown port "..k) end
        for k,t in pairs(ports) do
            assert(provider.types[t](c.values[k]),"Invalid "..c.id.."."..k.." ("..t..")")
        end
        by[c.id]=c
    end
    return by
end
function N.connect(net,id,kind,from,to,weight)
    local e={id=id,kind=kind,from=from,to=to,weight=weight or 1,enabled=true}
    net.links[#net.links+1]=e
    return e
end
function N.validate(net,p)
    local by=N.index(net,p)
    local seen={}
    for _,c in ipairs(net.cards) do
        for k,v in pairs(c.locks) do
            assert(p.cards[c.kind][k] and type(v)=="boolean","Invalid property lock")
        end
    end
    for _,e in ipairs(net.links) do
        local d=assert(p.links[e.kind],"Unknown relationship")
        assert(e.id:match("^[%w_%-]+$") and not seen[e.id],"Duplicate or invalid relationship ID")
        seen[e.id]=true
        assert(e.from~=e.to and type(e.enabled)=="boolean" and type(e.weight)=="number" and e.weight>=0 and e.weight<=100,"Invalid relationship "..e.id)
        for _,side in ipairs({"from","to"}) do
            local c=assert(by[e[side]],"Missing endpoint on "..e.id)
            local port=d[side]
            assert(p.cards[c.kind][port[1]]==port[2],"Incompatible port on "..e.id.." / "..side)
        end
    end
    return by
end
return N
