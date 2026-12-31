-- Secondary observations on complete scores. No production rule calls.
local corpus=require("reaform.tests.test_whole").corpus()
local function pitch(m,v,t)
    for _,e in ipairs(m.events) do
        if e.channel==v and e.start<=t and t<e.start+e.duration then return e.pitch end
    end
    error("Silent voice at "..t)
end
local consonant={[0]=true,[3]=true,[4]=true,[7]=true,[8]=true,[9]=true}
local function check(j,r)
    local ref,m=r[2],r[3]
    if j<=5 then
        local a=m.events
        for i,e in ipairs(a) do
            local t=e.start
            local cf=pitch(ref,0,t)
            local d=e.pitch-cf
            if d<0 or d>19 then return false end
            if not consonant[d%12] then
                if t%1==0 or j==4 or i==1 or not a[i+1] then return false end
                local into,out=e.pitch-a[i-1].pitch,a[i+1].pitch-e.pitch
                if math.abs(into)>2 or math.abs(out)>2 or into*out==0 then return false end
                if into*out<0 and (j==2 or into~=-out) then return false end
            end
            if t+e.duration>math.floor(t)+1 then
                local support=pitch(ref,0,math.floor(t)+1)
                local held=(e.pitch-support)%12
                if not consonant[held] then
                    local release=a[i+1].pitch
                    if release>=e.pitch or e.pitch-release>2 then return false end
                    local target=(release-support)%12
                    if not ((held==10 or held==11) and (target==8 or target==9)
                        or held==5 and (target==3 or target==4)) then return false end
                end
            end
        end
        return a[#a-1].pitch==71 and a[#a].pitch==72
    elseif j==6 or j==8 then
        for _,e in ipairs(ref.events) do
            if pitch(m,j==6 and 2 or 3,e.start)~=e.pitch then return false end
        end
        return true
    elseif j==7 then
        for t=0,9 do
            for v=0,2 do
                if pitch(m,v,t==2 and 2.5 or t)~=pitch(corpus[6][3],v,t) then return false end
            end
        end
        return pitch(m,2,.5)==62 and pitch(m,2,.75)==60 and pitch(m,1,2)==59 and pitch(m,1,2.5)==57
    elseif j==9 then
        for t=0,9,.5 do
            if not consonant[(pitch(m,2,t)-pitch(m,0,t))%12] then return false end
        end
        return pitch(m,0,8.5)%12==10
    else
        for t=4,15 do if pitch(m,0,t)~=pitch(m,0,t%4) then return false end end
        for t=12,15.5,.5 do if pitch(m,1,t)~=pitch(m,1,t-12) then return false end end
        return true
    end
end
for j,r in ipairs(corpus) do
    assert(check(j,r),"reference "..j)
    local altered=require("reaform.tests.test_whole").corpus()[j]
    for _,e in ipairs(altered[3].events) do
        if e.channel==r[4] and e.start==r[5] then e.pitch=r[6] end
    end
    assert(not check(j,altered),"mutation "..j)
    print(j,r[1],"accepted base, rejected change")
end
local count=0
local takes={}
for row in io.lines("output/phrygian-listening/events.tsv") do
    local name,_,v,t,d,p=row:match("^(%S+)%s+(%S+)%s+(%d)%s+(%S+)%s+(%S+)%s+(%d+)")
    takes[name]=takes[name] or {events={}}
    table.insert(takes[name].events,{channel=tonumber(v),start=tonumber(t),duration=tonumber(d),pitch=tonumber(p)})
end
for name,m in pairs(takes) do
    local seen={}
    for v=0,2 do
        local p,q=pitch(m,v,8.99),pitch(m,v,9)
        local pc=p%12
        assert(not seen[pc] and (pc==1 and q==p-1 or pc==10 and q==p+2
            or pc==5 and (q==p-2 or v==1 and q==p+2)),name)
        seen[pc]=true
    end
    assert(pitch(m,0,9)%12==0)
    count=count+1
end
assert(count==45)
print(count,"Phrygian resolutions")
