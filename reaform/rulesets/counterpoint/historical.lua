-- Original voice-leading studies, ordered by the analytical examples of
-- Chapter 10. The builder works in scale steps unless a semitone is explicit.
local Index=require("reaform.rulesets.counterpoint.history_index")
local Line=require("reaform.rulesets.line")
local Voices=require("reaform.rulesets.voices")
local Study=require("reaform.rulesets.counterpoint.study")
local function prepare(c)
    local k=c.example or 1
    assert(Index[k],"Select a Chapter 10 example from 1 to 20")
    local s=Study.scale(Line.state(c,1,c.beat or 1))
    assert(s.tonic>=24 and s.tonic<=96,"Choose a tonic between MIDI 24 and 96")
    s.grid,s.duration,s.example={},0,k
    local p,t=s.pitch,s.tonic
    if k==8 or k==20 then
        for _,d in ipairs({1,3,8}) do
            if not s.scale[d] then s.key.letters[(t+d)%12]=s.key.letters[(t+d+1)%12] end
        end
    end
    -- Each slice declares attacks independently from the sounding intervals.
    -- Choices can refer to earlier attacks for canons, grounds and reprises.
    local function put(length,label,voices,choices,held,rest)
        local i=#s.grid+1
        local slot={start=s.duration,bar=math.floor(s.duration/s.beat+.00001)+1,
            label=label,choices=choices,lengths={},hold=held or {},rest=rest or {}}
        assert(not s.voices or s.voices==voices)
        s.voices=voices
        for v=1,voices do
            if slot.hold[v] then
                local j=i-1
                while j>0 and not s.grid[j].lengths[v] do j=j-1 end
                assert(j>0,"Unprepared hold")
                s.grid[j].lengths[v]=s.grid[j].lengths[v]+length*s.beat
            elseif not slot.rest[v] then slot.lengths[v]=length*s.beat end
        end
        s.grid[i]=slot
        s.duration=s.duration+length*s.beat
        return i
    end
    local function fixed(d,label,a,h)
        return put(d,label,#a,function() return {a} end,h)
    end
    local function transpose(a,n) return s.degree[a] and p[s.degree[a]+n] or -1 end
    local function chord(root,d,label,quality)
        local bass=t+root
        local third=quality or (s.scale[(root+4)%12] and 4 or 3)
        return put(d,label,3,function()
            return {{bass,bass+7,bass+12+third},{bass,bass+12,bass+12+third},
                {bass,bass+third,bass+12},{bass,bass+third,bass+7}}
        end)
    end
    local function close()
        -- Preserve the upper register at the cadence. The raised leading
        -- tone resolves in its own voice instead of dropping an octave.
        put(1,"dominant",3,function()
            return {{t-5,t-1,t+2},{t-5,t+2,t+11},{t-5,t-1,t+7}}
        end)
        put(1.75,"tonic",3,function(q,i)
            local third=s.scale[4] and 4 or 3
            if q[i-1][3]==t+11 then return {{t-12,t+third,t+12},{t-12,t+7,t+12}} end
            return {{t-12,t,t+third},{t-12,t,t+7}}
        end)
    end
    if c.cycle then
        s.example=0
        require("reaform.rulesets.counterpoint.historical_cycles")(c.cycle,s,put,fixed)
    elseif k==1 then
        for j=1,7 do
            local d=-6+math.min(j-1,7-j,2)
            local bass=j<=4 and 1 or 2
            local function row(n,u)
                local a={[bass]=p[d],[3]=u}
                a[3-bass]=p[d+n]
                return a
            end
            put(.5,"sixth",3,function() return {row(2,p[d+5]),row(2,p[d+(j%2==0 and 7 or 5)])} end)
            put(.5,"displacement",3,function(q,i)
                local a=q[i-1]
                return {row(2,transpose(a[3],1)),row(2,transpose(a[3],-1))}
            end,{true,true})
        end
        fixed(1.5,"close",{p[-3],p[-7],p[0]})
    elseif k==2 or k==5 then
        local voices=k==2 and 4 or 3
        for j=1,10 do
            local rest={}
            if j<=2 then rest[voices]=true; rest[voices-1]=true end
            if k==5 and j>2 and j<=4 then rest[3]=true end
            put(j==10 and 1.5 or .75,"entry",voices,function(q,i)
                local rows={}
                for d=-7,-4 do
                    local a={p[d]}
                    if k==2 then
                        a[2]=p[d+2]
                        a[3]=i>2 and transpose(q[i-2][1],5) or false
                        a[4]=i>2 and transpose(q[i-2][2],5) or false
                    else
                        a[2]=i>2 and transpose(q[i-2][1],4) or false
                        a[3]=i>4 and transpose(q[i-4][1],7) or false
                        if i>=9 then a[3]=p[d+9] end
                    end
                    if i==1 or math.abs(a[1]-q[i-1][1])>=1 and math.abs(a[1]-q[i-1][1])<=4 then
                        rows[#rows+1]=a
                    end
                end
                return rows
            end,nil,rest)
        end
        fixed(1.5,"cadence",k==2 and {p[-7],p[-3],p[0],p[2]} or {p[-7],p[-3],p[0]})
    elseif k==3 or k==6 or k==7 then
        local spans=k==7 and 3 or 2
        for section=1,spans do
            local lift=k==6 and section==2 and 7 or k==7 and 2*(section-1) or 0
            for j=1,5 do
                -- The opening contour returns at a different register.
                local d=math.min(j-1,5-j)+lift
                if k==7 and section==3 and j==4 then d=4 end
                put(j==5 and 1.25 or .75,j==5 and "articulation" or "phrase",2,function(q)
                    if j==5 then
                        if k==6 and section==1 then return {{p[-3],p[4]}} end
                        if k==7 and section==3 then return {{p[-3],p[4]}} end
                        return {{p[-7],p[d]}}
                    end
                    local rows={}
                    for _,delta in ipairs(j==3 and {0,1} or {0}) do
                        local u=section>1 and j<=3 and transpose(q[j][2],lift) or p[d+delta]
                        local b=s.degree[u]-(k==6 and lift or 0)
                        rows[#rows+1]={p[b-5],u}
                        rows[#rows+1]={p[b-9],u}
                    end
                    return rows
                end)
            end
        end
        if k==7 then
            for j=3,1,-1 do fixed(.5,"descent",{p[j-9],p[j]}) end
            fixed(1.25,"close",{p[-7],p[0]})
        end
    elseif k==4 or k==13 then
        local n=k==4 and 4 or 5
        for j=1,n do
            local u=k==4 and 8-j or j+1
            local b=k==4 and u-9 or j-8
            fixed(.5,"framework",{p[b],p[u]})
            put(.5,"neighbor",2,function() return {{p[b],p[u-1]},{p[b],p[u+1]}} end,{true})
            fixed(.5,"return",{p[b],p[u]},{true})
        end
        fixed(1.5,"close",{p[-7],p[7]})
    elseif k==8 then
        for j=1,12 do
            local step=(j-1)%4
            local root=t-9-step
            put(.75,step==0 and "ground" or "chromatic bass",2,function(q,i)
                local b=i>4 and q[i-4][1] or root
                if step==0 and i>1 then return {{b,q[i-1][2]}} end
                if step==3 and i<12 then return {{b,b+12},{b,b+19}} end
                return {{b,b+15},{b,b+16},{b,b+12},{b,b+9}}
            end,step==0 and j>1 and {[2]=true})
        end
        fixed(1.5,"close",{p[-7],p[0]})
    elseif k==9 or k==10 then
        for j=1,8 do
            local d=math.min(j-1,8-j)
            local b=k==9 and d-7 or -7
            fixed(k==9 and .33 or .5,"implicit bass",{p[b]})
            put(k==9 and .34 or .25,"inner strand",1,function() return {{p[b+2]},{p[b+4]}} end)
            fixed(k==9 and .33 or .25,"upper strand",{p[d+2]})
        end
        fixed(1,"close",{p[0]})
    elseif k==11 then
        for _,target in ipairs({-3,-7,-5}) do
            local root=t+target
            local third=s.scale[(target+4)%12] and 4 or 3
            fixed(.75,"applied dominant",{root-5,root-1,root+2})
            put(1.25,"local arrival",3,function()
                return {{root-12,root,root+third},{root-12,root,root+7}}
            end)
        end
        close()
    elseif k==12 or k==18 then
        if k==12 then chord(-12,1,"opening"); chord(-10,1,"passing") end
        for j=1,k==18 and 3 or 2 do
            chord(-5,1,"dominant pedal",4)
            local n=j%2==0 and 1 or -1
            put(1,"chromatic neighbor",3,function()
                return {{t-5,t+n,t+11},{t-5,t+2,t+11+n}}
            end,{true})
        end
        close()
    elseif k==14 or k==15 or k==16 or k==19 then
        -- A step in the lower part reinterprets the preceding held pitch.
        local n=k==14 and 4 or k==15 and 5 or 9
        local function shape(b,held)
            local a=held or p[b+n]
            if k==19 then return {p[b],held or p[b+5],p[b+9]} end
            return {p[b],a}
        end
        if k==16 or k==19 then
            put(.75,"approach",k==19 and 3 or 2,function() return {shape(-5),shape(-4)} end)
        end
        fixed(1,"preparation",shape(-3))
        for j=1,4 do
            local b=-3-j
            local v=k==19 and 3 or 2
            local delayed=k==16
            if delayed then
                put(.5,"displaced bass",2,function(q,i) return {{q[i-1][1],p[b+9]}} end,{true})
            else
                put(.5,"suspension",v,function(q,i) return {shape(b,q[i-1][2])} end,{[2]=true})
            end
            fixed(.75,"resolution",shape(b),delayed and {[2]=true} or k==19 and {[1]=true,[3]=true} or {true})
            if (k==14 or k==15 and j~=2) and j<4 then
                put(k==15 and .5 or .25,"inflection",2,function() return {{p[b],p[b+n]+1},{p[b],p[b+n]-1}} end,{true})
                fixed(.25,"return",shape(b),{true})
            end
        end
        fixed(1.5,"arrival",k==19 and {p[-7],p[-3],p[2]} or {p[-7],p[0]})
    elseif k==17 then
        for j=1,6 do
            local d=-7+math.min(j-1,6-j)
            local v=j<=3 and 3 or 2
            local function shape(n,m)
                return j<=3 and {p[d],p[d+m],p[d+n+7]} or {p[d],p[d+n],p[d+m+7]}
            end
            put(.75,"fifth",3,function() return {shape(4,2),shape(4,0)} end)
            put(.75,"sixth",3,function(q,i)
                local a={table.unpack(q[i-1])}
                a[v]=transpose(a[v],1)
                return {a}
            end,{true,v==3,v==2})
        end
        fixed(1.5,"close",{p[-7],p[-3],p[2]})
    else
        for j=1,6 do
            local b=t-7-(j-1)
            if j==3 or j==4 then
                -- The upper strand moves inside the texture for two attacks.
                put(.75,"inner transfer",3,function() return {{b,b+15,b+19},{b,b+15,b+20}} end)
            else
                put(.75,"chromatic tenths",3,function() return {{b,b+7,b+15},{b,b+12,b+15}} end)
            end
        end
        fixed(1,"lowered supertonic",{t-11,t-4,t+5})
        close()
    end
    s.n=#s.grid
    return s
end
local function domain(s,q,i) return s.grid[i].choices(q,i) end
local rules={
    Line.rule("history.design","Respect the selected span, register and entry relationships",function(s,q,i)
        for _,row in ipairs(domain(s,q,i)) do
            local ok=true
            for v=1,s.voices do if row[v]~=q[i][v] then ok=false; break end end
            if ok then return true end
        end
        return false
    end),
    Line.rule("history.spacing","Separate sounding parts",function(s,q,i)
        for v=2,s.voices do
            local a,b=q[i][v-1],q[i][v]
            if a and b and (a==b or s.example~=1 and a>b) then return false end
        end
        return true
    end),
    Line.rule("history.entries","Avoid adjacent semitones in imitative entries",function(s,q,i)
        if s.example~=2 and s.example~=5 then return true end
        for v=2,s.voices do
            local a,b=q[i][v-1],q[i][v]
            if a and b and b-a<3 then return false end
        end
        return true
    end),
    Line.rule("history.motion","Prefer independent motion",function(s,q,i)
        return i==1 or Voices.motion(q[i-1],q[i])
    end,"preference",2),
    Line.rule("history.line","Prefer connected melodic lines",function(s,q,i)
        if i==1 then return true end
        for v,p in ipairs(q[i]) do
            local a=q[i-1][v]
            if a and p and math.abs(a-p)>5 then return false end
        end
        return true
    end,"preference",1.5),
    Line.rule("history.spelling","Use the selected key spelling",function(s,q,i) return not s.misspelled[i] end)
}
return require("reaform.rulesets.compile").compile({shape="voices",
    id="counterpoint.historical",name="Historical voice leading",path="reaform.rulesets.counterpoint.historical",
    domain_name="counterpoint",rules=rules,prepare=prepare,domain=domain,read=Voices.read,
    locate=require("reaform.rulesets.counterpoint.location"),
    render=function(s,q,c)
        local m=Voices.render(s,q,c)
        for _,e in ipairs(m.events) do
            local i=tonumber(e.id:match("n(%d+)$"))
            e.figure=s.grid[i].label
            e.velocity=e.channel==s.voices-1 and 88 or 73
        end
        return m
    end
})
