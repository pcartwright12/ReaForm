-- Independent finite C-major enumerator and modal witness checker.
-- The relaxed graph tests necessary conditions only. An empty frontier
-- proves impossibility. A surviving path needs further examination.
local O={}
local pcs={[0]=true,[2]=true,[4]=true,[5]=true,[7]=true,[9]=true,[11]=true}
local allowed={ [0]=true,[3]=true,[4]=true,[7]=true,[8]=true,[9]=true }
local forms={["3,7"]=true,["4,7"]=true,["3,8"]=true,["4,9"]=true,["3,9"]=true}
local function form(x)
    local intervals={}
    for v=1,3 do if x[v] then intervals[#intervals+1]=x[v] end end
    if #intervals==2 then return allowed[(intervals[2]-intervals[1])%12] and "pair" end
    local a,b=(x[2]-x[1])%12,(x[3]-x[1])%12
    if a==b or a*b==0 then
        local gap=math.max(a,b)
        if allowed[gap] then return gap==0 and "bare" or "partial" end
    elseif forms[math.min(a,b)..","..math.max(a,b)] then
        return (b==8 or b==9) and "six" or "full"
    end
end
local function full(x) local f=form(x); return f=="six" or f=="full" end
local function frame(x)
    local p={}
    for v=1,3 do if x[v] then
        if not next(p) and x[v]%12~=0 then return false end
        local pc=x[v]%12
        if pc~=0 and (p[pc] or pc~=3 and pc~=4 and pc~=7) then return false end
        p[pc]=true
    end end
    return true
end
local function motion(a,b,first,parallel_only)
    local d,all={},true
    for v=1,3 do
        if a[v] and b[v] then d[v]=b[v]-a[v] else all=false end
    end
    for _,pair in ipairs({{1,3},{1,2},{2,3}}) do
        local v,w=pair[1],pair[2]
        if d[v] and d[w] then
            local gap=(b[w]-b[v])%12
            local similar=d[v]*d[w]>0
            if gap==0 or gap==7 then
                if (a[w]-a[v])%12==gap and (similar or first and d[v]*d[w]<0) then return false end
                if all and similar and not parallel_only then
                    if w-v==2 or d[6-v-w]*d[v]>=0 or w==3 and math.abs(d[w])>2 then return false end
                end
            end
        end
    end
    if all and not parallel_only and d[1]*d[2]>0 and d[1]*d[3]>0 then
        return form(a)=="six" and form(b)=="six"
    end
    return true
end
local function suspension(p,q,r)
    local u,v=math.abs(p-r)%12,math.abs(q-r)%12
    if allowed[u] then return true end
    if p<r then return u<=2 and (v==3 or v==4) end
    return u>=10 and (v==8 or v==9) or u==5 and (v==3 or v==4) or p-r>12 and u<=2 and v==0
end
local function transition(a,b,c,idx,accent)
    if c.kind==2 then
        if not form(b) and math.abs(b[c.mv]-a[c.mv])>2 then return false end
        if not form(a) then
            local out=b[c.mv]-a[c.mv]
            if math.abs(out)>2 or out*(a[c.mv]-accent[c.mv])<=0 then return false end
        end
    end
    for v=1,3 do
        if a[v] and b[v] then
            local diff=math.abs(a[v]-b[v])
            if v~=c.cf and (diff==6 or diff>9 and diff~=12) then return false end
            if v==c.mv then
                if idx.hold and diff~=0 or not idx.hold and diff==0 then return false end
            elseif not idx.strong and diff~=0 then return false end
            if idx.last and a[v]%12==11 and b[v]~=a[v]+1 then return false end
        end
        if v>1 and (a[v] and b[v-1] and a[v]<b[v-1] or a[v-1] and b[v] and a[v-1]>b[v]) then return false end
    end
    if idx.resolve and not form(a) then
        local p,q=a[c.mv],b[c.mv]
        if q>=p or p-q>2 or not form(b) then return false end
        for v=1,3 do if v~=c.mv and not suspension(p,q,a[v]) then return false end end
    end
    return motion(a,b,c.kind==1)
end
local function slots(c)
    local grid={}
    local function add(j,strong,hold,rest,resolve,prep)
        grid[#grid+1]={bar=j,strong=strong,hold=hold,rest=rest,resolve=resolve,prep=prep}
    end
    local n=#c.ref
    for j=1,n-1 do
        if c.kind==5 or c.kind==6 and (j==1 or j==n-1) then
            add(j,true,j>1,j==1)
            add(j,false,false,false,j>1,j<n-1)
        elseif c.kind==6 and j==n-2 then
            add(j,true); add(j,false,false,false,false,true)
        else
            local div=c.kind==6 and ((j-2)%3==1 and 4 or 3) or c.kind
            for k=1,div do add(j,k==1) end
        end
    end
    add(n,true); grid[#grid].last=true; grid[#grid-1].cad=true
    return grid
end
local function legal(c,i,slot,x)
    local prev,leading,second=nil,0,false
    for v=1,3 do
        local p=x[v]
        if p then
            local in_mode=(c.pcs or pcs)[p%12] or slot.bar==#c.ref-1 and p%12==11
            if v==c.cf and p~=c.ref[slot.bar] or not in_mode then return false end
            if prev and (p<prev or p==prev and i>1 and not slot.last) then return false end
            prev=p
            if p%12==11 then leading=leading+1 end
            if p%12==2 then second=true end
        end
    end
    if leading>1 and not c.allow_double then return false end
    if (i==1 or slot.last) and not frame(x) then return false end
    if slot.cad and (not full(x) or leading==0 or not second) then return false end
    local f=form(x)
    if not c.legacy and (c.kind==2 or c.kind==4) and i>1 and not slot.last and slot.strong and not full(x) then return false end
    if f=="bare" and i>1 and not slot.last then return false end
    if not f then
        if slot.strong and not slot.hold or slot.prep then return false end
        local d=math.abs(x[c.cf]-x[6-c.cf-c.mv])%12
        if not allowed[d] and not (c.mv==1 and d==5) then return false end
    end
    return true
end
function O.enumerate(c,exact)
    if exact then assert(c.kind==1 and #c.ref==3,"Exact scope is three whole-note bars") end
    local frontier={{path=""}}
    for i,slot in ipairs(slots(c)) do
        local nexts={}
        for a=c.low or 41,c.high or 79 do if pcs[a%12] then
            for b=c.low or 41,c.high or 79 do if pcs[b%12] then
                local x={[c.cf]=c.ref[slot.bar],[6-c.cf-c.mv]=a,[c.mv]=b}
                if slot.rest then x[c.mv]=false end
                if legal(c,i,slot,x) then
                    local seen={}
                    for _,prev in ipairs(frontier) do
                        local accented=slot.strong and prev.accent
                        local recovered=true
                        if exact and c.recovery and i==3 then
                            for v=1,3 do
                                local jump=prev.x[v]-prev.first[v]
                                if v~=c.cf and math.abs(jump)>=5 and jump*(x[v]-prev.x[v])>=0 then recovered=false end
                            end
                        end
                        if recovered and (exact or not seen[prev.accent]) and (i==1 or transition(prev.x,x,c,slot,prev.accent)) and
                            (not accented or motion(prev.accent,x,false,slot.hold)) then
                            local path=exact and prev.path.."/"..table.concat(x,",") or ""
                            nexts[#nexts+1]={x=x,path=path,accent=slot.strong and x or prev.accent,first=prev.first or x}
                            if not exact and slot.strong then break end
                            if not exact then seen[prev.accent]=true end
                        end
                    end
                end
                if slot.rest then break end
            end end
        end end
        frontier=nexts
        if #frontier==0 then return {},slot.bar,i end
    end
    local set={}
    for _,item in ipairs(frontier) do set[item.path]=true end
    return set
end
function O.verify(c,m)
    -- Normalize for interval comparisons, without modifying either source.
    local shift=60-(c.tonic or 60)
    local model={ref={}}
    for k,v in pairs(c) do if k~="ref" then model[k]=v end end
    for j,p in ipairs(c.ref) do model.ref[j]=p+shift end
    if c.mode=="minor" or c.mode=="dorian" then
        model.pcs={[0]=true,[2]=true,[3]=true,[5]=true,[7]=true,[10]=true,
            [c.mode=="minor" and 8 or 9]=true}
    end
    c=model
    local last,accent
    for i,slot in ipairs(slots(c)) do
        local x={}
        local t=slot.bar-1
        if not slot.strong then
            local attacks={}
            for _,e in ipairs(m.events) do if e.channel==c.mv-1 and e.start>t and e.start<t+1 then attacks[#attacks+1]=e.start end end
            table.sort(attacks)
            t=assert(attacks[i-accent.i])
        end
        for _,e in ipairs(m.events) do
            if e.start<=t+1e-7 and e.start+e.duration>t+1e-7 then
                assert(not x[e.channel+1]); x[e.channel+1]=e.pitch+shift
            end
        end
        if slot.rest then assert(not x[c.mv]); x[c.mv]=false end
        assert(legal(c,i,slot,x),"vertical at "..i)
        if last then assert(transition(last,x,c,slot,accent.x),"transition at "..i) end
        if slot.strong then
            if accent then assert(motion(accent.x,x,c.kind==1,slot.hold),"accent at "..i) end
            accent={x=x,i=i}
        end
        last=x
    end
end
return O
