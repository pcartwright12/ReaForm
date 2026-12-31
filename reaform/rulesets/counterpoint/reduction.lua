-- Chapters 6-7. Infer candidate reductions from sounding pitches only.
-- Never use these hypotheses to excuse an elementary parallel.
local H=require("reaform.rulesets.counterpoint.sonority")
local V=require("reaform.rulesets.counterpoint.voice")
local Data=require("reaform.utils.data")
local function timeline(m)
    local times,at,n={},{},0
    for _,e in ipairs(m.events) do
        assert(e.kind=="note" and e.duration>0,"Use pitched voices")
        local t=e.start
        if not at[t] then at[t]={t=t}; times[#times+1]=t end
        local v=(e.channel or 0)+1
        assert(not at[t][v],"Use one line per channel")
        at[t][v]=e
        n=math.max(n,v)
    end
    assert(n==3,"Use three simultaneous parts")
    table.sort(times)
    local active,rows={},{}
    for i,t in ipairs(times) do
        local row={t=t,notes={}}
        for v=1,n do
            local e=active[v]
            if at[t][v] then
                assert(math.abs((e and e.start+e.duration or 0)-t)<1e-6,"Gap or overlap")
                active[v]=at[t][v]
            end
            e=active[v]
            assert(e and e.start+e.duration+1e-6>=(times[i+1] or m.duration),"Missing part")
            row[v],row.notes[v]=e.pitch,e
        end
        rows[i]=row
    end
    return rows
end
local function set(a)
    local x={}
    for _,p in ipairs(a) do x[p%12]=true end
    return x
end
local function infer(a,b,c,tonic,scale)
    local changes,voice=0
    local pcs=set(a)
    local exchange=true
    for v=1,3 do
        if a[v]~=b[v] or b[v]~=c[v] then changes,voice=changes+1,v end
        if not pcs[b[v]%12] then exchange=false end
    end
    if changes==0 then return "reiteration" end
    if not H.classify(a) or not H.classify(c) then return end
    if changes==1 then
        local x,y,z=a[voice],b[voice],c[voice]
        if x~=y and math.abs(x-y)<=2 and math.abs(y-z)<=2 and y~=z then
            if x==z then
                return scale[(y-tonic)%12] and "neighbor" or "chromatic neighbor",voice
            elseif (y-x)*(z-y)>0 then return "passing",voice end
        end
        if x==z and exchange then return "unfolding",voice end
    end
    for v=1,3 do
        if a[v]==b[v] and b.notes[v].start<b.t and not H.classify(b)
            and V.suspension(b[v],c[v],b[1]) and b[1]==c[1] then
            local stable=true
            for w=1,3 do if w~=v and b[w]~=c[w] then stable=false end end
            if stable then return "suspension",v end
        end
    end
    if changes==2 and exchange and H.complete(a) and H.complete(b) then
        for v=1,2 do for w=v+1,3 do
            if a[v]%12~=a[w]%12 and a[v]%12==b[w]%12 and a[w]%12==b[v]%12
                and c[v]==a[v] and c[w]==a[w] then return "voice exchange",v end
        end end
    end
end
local function parallels(rows)
    local result={}
    for i=2,#rows do
        local a,b=rows[i-1],rows[i]
        for v=1,2 do for w=v+1,3 do
            if V.parallel(a[v],a[w],b[v],b[w]) then
                result[#result+1]={from=a.t,to=b.t,lower=v,upper=w,interval=math.abs(a[v]-a[w])%12}
            end
        end end
    end
    return result
end
local function material(m,rows,level)
    local out={id=m.id.."_inferred_"..level,duration=m.duration,events={}}
    for i,row in ipairs(rows) do
        for v,e in ipairs(row.notes) do
            local note=Data.copy(e)
            note.start,note.duration=row.t,(rows[i+1] and rows[i+1].t or m.duration)-row.t
            note.id="v"..v.."n"..i
            note.figure,note.harmony,note.cadence=nil,nil,nil
            out.events[#out.events+1]=note
        end
    end
    return out
end
return function(m,options)
    local rows=timeline(m)
    local protected={}
    for _,time in ipairs((options or {}).retain_times or {}) do
        protected[time]=true
    end
    local present={}
    for _,row in ipairs(rows) do present[row.t]=true end
    for time in pairs(protected) do assert(present[time],"Retain only existing attacks") end
    local later=options and options.prefer_later
    local key=require("reaform.rulesets.line").state(options or {},#rows,1)
    local result={surface=parallels(rows),levels={},material=m}
    -- Compare explicitly selected pillars across intervening spans
    -- separately from the local, inferred levels.
    if next(protected) then
        local pillars={}
        for i,row in ipairs(rows) do
            if i==1 or protected[row.t] or i==#rows then pillars[#pillars+1]=row end
        end
        result.framework={material=material(m,pillars,0),parallels=parallels(pillars)}
    end
    while #rows>2 do
        local nextRows,removed={rows[1]},{}
        -- Choosing the later of overlapping readings gives another
        -- playable hypothesis. Never move a retained resolution.
        local selected={}
        if later then
            for i=#rows-1,2,-1 do
                local kind=infer(rows[i-1],rows[i],rows[i+1],key.tonic,key.scale)
                selected[i]=kind and not protected[rows[i].t] and not selected[i+1]
                    and not (kind=="suspension" and protected[rows[i+1].t])
            end
        end
        local skip=false
        for i=2,#rows-1 do
            local b=rows[i]
            local kind,v=infer(rows[i-1],b,rows[i+1],key.tonic,key.scale)
            if kind and not skip and not protected[b.t] and (not later or selected[i])
                and not (kind=="suspension" and protected[rows[i+1].t]) then
                removed[#removed+1]={time=b.t,role=kind,voice=v}
                if kind=="suspension" then
                    -- Move the resolution onto its own bass attack.
                    local c=rows[i+1]
                    local anchor={t=b.t,notes=c.notes,c[1],c[2],c[3]}
                    nextRows[#nextRows+1]=anchor
                    rows[i+1]=anchor
                end
                skip=true
            else
                if rows[i].t~=nextRows[#nextRows].t then nextRows[#nextRows+1]=b end
                skip=false
            end
        end
        if rows[#rows].t~=nextRows[#nextRows].t then nextRows[#nextRows+1]=rows[#rows] end
        if #nextRows>=#rows then break end
        -- Adjacent identical sonorities exposed by an inner reduction
        -- can form a single support on the following level.
        for j=#nextRows-1,2,-1 do
            local a,b=nextRows[j-1],nextRows[j]
            if not protected[b.t] and a[1]==b[1] and a[2]==b[2] and a[3]==b[3] then
                table.remove(nextRows,j)
            end
        end
        rows=nextRows
        local level=#result.levels+1
        result.material=material(m,rows,level)
        result.levels[level]={removed=removed,parallels=parallels(rows),material=result.material}
    end
    return result
end
