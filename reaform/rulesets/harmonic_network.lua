local N=require("reaform.core.network")
local H={cards={harmony={root="class",quality="quality",voicing="notes"},motif={notes="notes"}},types={},links={}}
local chords={major={0,4,7,12},minor={0,3,7,12},dominant7={0,4,7,10}}
H.types.class=function(x) return type(x)=="number" and x%1==0 and x>=0 and x<12 end
H.types.quality=function(x) return chords[x]~=nil end
H.types.notes=function(t)
    if type(t)~="table" or #t==0 or #t>64 then return false end
    for _,v in ipairs(t) do if type(v)~="number" or v%1~=0 or v<0 or v>127 then return false end end
    return true
end
local root,voice={"root","class"},{"voicing","notes"}
H.links.dominant={from=root,to=root,mode="derivation",test=function(a,b)
    return b.root==(a.root+7)%12 and b.quality=="dominant7" and 0 or false
end}
H.links.leading={from=voice,to=voice,mode="preference",test=function(a,b)
    local sum=0
    for i,p in ipairs(a.voicing) do sum=sum+math.abs(p-b.voicing[i]) end
    return sum
end}
H.links.implies={from={"notes","notes"},to=root,mode="preference",test=function(a,b)
    local pcs={}
    for _,v in ipairs(chords[b.quality]) do pcs[(b.root+v)%12]=true end
    local misses=0
    for _,p in ipairs(a.notes) do if not pcs[p%12] then misses=misses+1 end end
    return misses
end}
function H.domain(c,net,by)
    if c.kind=="motif" then return {c.values} end
    local out={}
    local forced
    for _,e in ipairs(net.links) do
        if e.enabled and e.kind=="dominant" and e.to==c.id and by[e.from].locks.root then
            forced=(by[e.from].values.root+7)%12
        end
    end
    for j=0,11 do
        local r=(c.values.root+j)%12
        if (not forced or r==forced) and (not c.locks.root or c.values.root==r) then
            for _,quality in ipairs({"major","minor","dominant7"}) do
                if not c.locks.quality or c.values.quality==quality then
                    local intervals=chords[quality]
                    for _,shift in ipairs({0,-12,12}) do
                        local notes={}
                        for i,d in ipairs(intervals) do notes[i]=48+r+d+shift end
                        for inversion=1,4 do
                            if notes[4]>84 then break end
                            out[#out+1]={root=r,quality=quality,voicing={table.unpack(notes)}}
                            local p=table.remove(notes,1)+12
                            while p<=notes[3] do p=p+12 end
                            notes[4]=p
                        end
                    end
                end
            end
        end
    end
    if net.variant and #out>1 then
        local shift=net.variant%#out
        local rotated={}
        for i=1,#out do rotated[i]=out[1+(i+shift-1)%#out] end
        return rotated
    end
    return out
end
function H.example()
    local net=N.new()
    local function chord(id,r,q,start,lock)
        local c=N.add(net,id,"harmony",{root=r,quality=q,voicing={48+r,52+r,55+r,60+r}},start)
        c.locks={root=lock,quality=true}
        return c
    end
    chord("previous",2,"dominant7",0,false).values.voicing={50,54,57,60}
    chord("xyz",7,"major",4,true)
    chord("following",0,"major",8,true)
    N.add(net,"idea","motif",{notes={67,71,74}},4)
    N.connect(net,"function","dominant","xyz","previous")
    N.connect(net,"movement","leading","xyz","following")
    N.connect(net,"evidence","implies","idea","xyz",20)
    return net
end
return H
