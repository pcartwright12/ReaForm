-- Musical coordinates for package findings. The engine treats these as data.
local function snapshot(s,q,i)
    if s.voices then return q[i] end
    if not s.ref then return {q[i]} end
    local ref=s.ref[s.grid[i].bar or i]
    if s.sign==1 then return {ref,q[i]} end
    return {q[i],ref}
end
local function motion(s,a,b,v,w)
    if not a[v] or not a[w] or not b[v] or not b[w] then return "entry" end
    local x,y=b[v]-a[v],b[w]-a[w]
    if x==0 and y==0 then return "stationary" end
    if x*y==0 then return "oblique" end
    if x*y<0 then return "contrary" end
    local letters=s.key.letters
    if (letters[a[w]%12]-letters[a[v]%12])%7==(letters[b[w]%12]-letters[b[v]%12])%7 then
        return "parallel"
    end
    return "similar"
end
return function(s,q,i,id)
    local slot=s.grid[i]
    local bar=slot.bar or i
    local now=snapshot(s,q,i)
    local where={bar=bar,offset=slot.start/s.beat-(bar-1),voices={},motions={}}
    local prev=i>1 and snapshot(s,q,i-1)
    for v,p in ipairs(now) do
        if p then where.voices[#where.voices+1]=v end
        if prev then for w=v+1,#now do
            where.motions[#where.motions+1]={lower=v,upper=w,kind=motion(s,prev,now,v,w)}
        end end
    end
    if id=="combined.reference" then where.voices={s.cf}
    elseif id=="ornament.figure" or id=="ornament.rhythm" then
        where.voices={s.moving or (s.sign==1 and 2 or 1)}
    end
    return where
end
