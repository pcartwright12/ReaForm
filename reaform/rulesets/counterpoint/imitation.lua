-- Chapter 9, pp. 353, 380–394. Entries share a timeline but keep
-- independent durations. After each entry the search supplies a counterline.
local Study=require("reaform.rulesets.counterpoint.study")
local Line=require("reaform.rulesets.line")
local Voices=require("reaform.rulesets.voices")
local V=require("reaform.rulesets.counterpoint.voice")
local function prepare(c)
    local s=Study.source(c)
    local count=c.subject_notes or math.min(4,#s.notes)
    local delay=c.entry_delay or count
    assert(math.tointeger(count) and count>=2 and count<=math.min(16,#s.notes),"Choose 2–16 available subject notes")
    assert(math.tointeger(delay) and delay>=1 and delay<=count,"Delay is measured in subject attacks")
    local shifts=Study.list(c.entries or "0,7,14")
    local kind=c.answer or "diatonic"
    assert(({diatonic=true,tonal=true,strict=true,inversion=true})[kind],"Unknown imitation")
    assert(#shifts>=2 and #shifts<=4 and shifts[1]==0,"Start with 0 and supply one to three answers")
    local factor=({normal=1,augmentation=2,diminution=.5})[c.timing or "normal"]
    assert(factor,"Unknown answer timing")
    local plan,points,seen={}, {},{}
    local function mark(t)
        t=math.floor(t*1e7+.5)/1e7
        if not seen[t] then points[#points+1]=t; seen[t]=true end
        return t
    end
    local step=s.notes[delay].start+s.notes[delay].duration
    local delays=c.delays and Study.list(c.delays)
    assert(not delays or #delays==#shifts-1,"Supply one delay per answer")
    local tail=c.continuation or 0
    assert(math.tointeger(tail) and tail>=0 and tail<=16,"Choose 0-16 free beats")
    local onset=0
    local finish=0
    for j,shift in ipairs(shifts) do
        if j>1 then
            local k=delays and delays[j-1] or delay
            assert(k>=1 and k<=count,"Delay outside subject")
            onset=onset+s.notes[k].start+s.notes[k].duration
        end
        assert(math.abs(shift)<=21,"Entry outside three octaves")
        local part={shift=shift,notes={}}
        local rate=j==1 and 1 or factor
        for k=1,count do
            local e=s.notes[k]
            local t=mark((delays and onset or step*(j-1))+rate*e.start)
            local p=j==1 and e.pitch or Study.answer(s,e.pitch,s.notes[1].pitch,shift,kind)
            assert(p>=0 and p<=127,"Entry outside MIDI range")
            part.notes[t]={pitch=p,length=e.duration*rate}
            part.last=mark((delays and onset or step*(j-1))+rate*(e.start+e.duration))
            part.first=part.first or t
        end
        finish=math.max(finish,part.last)
        plan[j]=part
    end
    table.sort(plan,function(a,b) return a.shift<b.shift end)
    for j=2,#plan do assert(plan[j-1].shift~=plan[j].shift,"Choose different entry registers") end
    for j=1,tail do mark(finish+j*s.beat) end
    finish=finish+tail*s.beat
    mark(finish+s.beat)
    table.sort(points)
    s.voices,s.n,s.grid,s.parts=#plan,#points,{},plan
    s.duration=finish+2*s.beat
    for i,t in ipairs(points) do
        local slot={start=t,bar=math.floor(t/s.beat)+1,lengths={},fixed={}}
        for v,part in ipairs(plan) do
            local e=part.notes[t]
            if e then slot.fixed[v],slot.lengths[v]=e.pitch,e.length
            elseif t<part.first then slot.fixed[v]=false
            elseif t>=part.last then slot.lengths[v]=(points[i+1] or s.duration)-t end
        end
        s.grid[i]=slot
    end
    return s
end
local function consonant(a,b,lower)
    return V.consonant(b-a) or lower and (b-a)%12==5
end
local function domain(s,q,i)
    local slot=s.grid[i]
    local out,row={},{}
    local function fill(v,base,last)
        if v>s.voices then out[#out+1]={table.unpack(row)}; return end
        local prev=i>1 and q[i-1][v]
        local function take(p)
            if p and last and (p<=last or not consonant(base,p)) then return end
            row[v]=p
            fill(v+1,base or p,p or last)
        end
        if slot.fixed[v]~=nil then take(slot.fixed[v])
        elseif not slot.lengths[v] then take(prev)
        else
            for p=math.max(0,prev-7),math.min(127,prev+7) do
                local pc=(p-s.tonic)%12
                if s.scale[pc] and (i<s.n-1 or v>1 or pc==(i==s.n and 0 or 7))
                    and (i<s.n or pc==0 or pc==3 or pc==4 or pc==7) then take(p) end
            end
        end
    end
    fill(1)
    return out
end
local rules=Voices.rules()
rules[#rules+1]=Line.rule("imitation.continuity","Favor a moving counterline",function(s,q,i)
    if i==1 then return true end
    for v,p in ipairs(q[i]) do
        if p and s.grid[i].lengths[v] and p==q[i-1][v] then return false end
    end
    return true
end,"preference",1.8)
rules[#rules+1]=Line.rule("imitation.entry","Keep the subject, answer and entry timing",function(s,q,i)
    for v,p in pairs(s.grid[i].fixed) do if q[i][v]~=p then return false end end
    return true
end)
rules[#rules+1]=Line.rule("imitation.support","Support entries with consonant independent lines",function(s,q,i)
    local chord=q[i]
    local first
    for v,p in ipairs(chord) do
        if p then
            first=first or v
            if s.grid[i].lengths[v] and s.grid[i].fixed[v]==nil and not s.scale[(p-s.tonic)%12] then return false end
            for w=v+1,s.voices do
                if chord[w] and not consonant(p,chord[w],v~=first) then return false end
            end
            if i>1 and q[i-1][v] and s.grid[i].lengths[v] and not s.grid[i].fixed[v]
                and math.abs(q[i-1][v]-p)>7 then return false end
        end
    end
    return true
end)
rules[#rules+1]=Line.rule("imitation.close","Approach tonic bass from the dominant",function(s,q,i)
    if i<s.n-1 then return true end
    if (q[i][1]-s.tonic)%12~=(i==s.n and 0 or 7) then return false end
    if i==s.n then
        for _,p in ipairs(q[i]) do
            local pc=(p-s.tonic)%12
            if pc~=0 and pc~=3 and pc~=4 and pc~=7 then return false end
        end
    end
    return true
end)
return require("reaform.rulesets.compile").compile({shape="voices",
    id="counterpoint.imitation",name="Imitative counterpoint",path="reaform.rulesets.counterpoint.imitation",
    domain_name="counterpoint",prepare=prepare,domain=domain,rules=rules,read=Voices.read,render=Voices.render,
    locate=require("reaform.rulesets.counterpoint.location"),
    prefix_key=function(s,q,i)
        local key={i}
        for _,p in ipairs(q[i-1] or {}) do key[#key+1]=p or -1 end
        return table.concat(key,",")
    end
})
