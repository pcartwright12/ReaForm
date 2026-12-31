local Material=require("reaform.core.material")
local Spelling=require("reaform.rulesets.spelling")
local Line={}
local modes={major={0,2,4,5,7,9,11},minor={0,2,3,5,7,8,10},dorian={0,2,3,5,7,9,10},
    phrygian={0,1,3,5,7,8,10},mixolydian={0,2,4,5,7,9,10},lydian={0,2,4,6,7,9,11}}
function Line.rule(id,description,test,level,weight,parameter)
    return {id=id,description=description,test=test,level=level,weight=weight,parameter=parameter}
end
function Line.notes(material)
    assert(Material.validate(material).ok,"Invalid material")
    local notes={}
    for _,e in ipairs(material.events) do
        if e.kind=="note" then notes[#notes+1]=e end
    end
    table.sort(notes,function(a,b) return a.start<b.start end)
    assert(#notes>0 and #notes<=256,"Expected 1–256 notes")
    return notes
end
function Line.state(c,n,beat)
    assert(math.tointeger(n) and n>0 and n<=256 and beat>0 and beat<math.huge,"Invalid note grid")
    local tonic=c.tonic or 60
    local low,high=c.low or math.max(0,tonic-5),c.high or math.min(127,tonic+12)
    assert(math.tointeger(tonic) and tonic>=0 and tonic<=127 and math.tointeger(low) and math.tointeger(high)
        and low>=0 and high<=127 and low<=high,"Invalid pitch range")
    local scale,values={},{}
    for _,pc in ipairs(assert(modes[c.mode or "major"],"Unknown mode")) do scale[pc]=true end
    local policies=c.rules or {}
    local restrict_mode=((policies.mode or {}).level or "error")=="error"
    local restrict_range=((policies.range or {}).level or "error")=="error"
    for p=restrict_range and low or 0,restrict_range and high or 127 do
        if not restrict_mode or scale[(p-tonic)%12] then values[#values+1]=p end
    end
    local grid={}
    for i=1,n do grid[i]={start=(i-1)*beat,duration=beat} end
    local inflections={}
    if not scale[11] and restrict_mode then
        for pc=9,11,2 do
            local choices={table.unpack(values)}
            for p=restrict_range and low or 0,restrict_range and high or 127 do
                if not scale[pc] and (p-tonic)%12==pc then choices[#choices+1]=p end
            end
            inflections[pc]=choices
        end
    end
    return {n=n,beat=beat,grid=grid,tonic=tonic,scale=scale,values=values,low=low,high=high,
        mode=c.mode or "major",inflections=inflections,misspelled={},
        key=Spelling.key(tonic,c.mode or "major",c.tonic_name,modes[c.mode or "major"])}
end
function Line.read(s,m)
    local notes=Line.notes(m)
    assert(#notes==s.n,"Wrong number of notes")
    local seq={}
    for i,e in ipairs(notes) do
        local slot=s.grid[i]
        assert(math.abs(e.start-slot.start)<1e-6 and math.abs(e.duration-slot.duration)<1e-6,"Wrong rhythm at note "..i)
        seq[i]=e.pitch
        if not Spelling.matches(s.key,e) then s.misspelled[i]=true end
    end
    local last=s.grid[s.n]
    assert(math.abs(m.duration-last.start-last.duration)<1e-6,"Wrong total duration")
    return seq
end
function Line.render(s,seq,c)
    local events={}
    for i,p in ipairs(seq) do
        local slot=s.grid[i]
        events[i]={id="n"..i,kind="note",pitch=p,spelling=Spelling.name(s.key,p),
            start=slot.start,duration=slot.duration,velocity=90,channel=0}
    end
    local last=s.grid[s.n]
    return {id=c.id or "generated",events=events,duration=last.start+last.duration,key_signature=s.key.signature}
end
function Line.domain(s,q,i)
    if i==s.n-1 then return s.inflections[11] or s.values end
    if i==s.n-2 then return s.inflections[9] or s.values end
    return s.values
end
function Line.step(d) return math.abs(d)==1 or math.abs(d)==2 end
function Line.allowed(d)
    d=math.abs(d)
    return d>0 and (d<=9 or d==12) and d~=6
end
local function in_mode(s,q,i)
    local pc=(q[i]-s.tonic)%12
    if s.scale[11] then return s.scale[pc] end
    -- Only permit the raised sixth as part of a local ascending 6–7–1.
    if i==s.n-2 and pc==9 then return true end
    if i==s.n-1 then
        local prev=(q[i-1]-s.tonic)%12
        if prev==9 and not s.scale[9] then return pc==11 and q[i]-q[i-1]==2 end
        if pc==11 then return q[i]-q[i-1]~=3 end
    end
    if i==s.n and (q[i-1]-s.tonic)%12==11 then return q[i]==q[i-1]+1 end
    return s.scale[pc]
end
local function rule(...)
    local r=Line.rule(...)
    r.shared="line."..r.id
    return r
end
function Line.melodic()
    return {
        Spelling.rule(),
        rule("range","Stay in the selected register",function(s,q,i) return q[i]>=s.low and q[i]<=s.high end),
        rule("mode","Use the selected scale with local cadence inflection",in_mode),
        rule("CF-MEL-1","Use seconds through sixths or an octave and avoid tritones",function(s,q,i)
            if i==1 then return true end
            local d=math.abs(q[i]-q[i-1])
            return Line.allowed(d) or d==0 and s.ties and s.ties[i]
        end),
        rule("recovery","Reverse direction after a fourth or larger leap",function(s,q,i,limit)
            if i<3 then return true end
            local prev=q[i-1]-q[i-2]
            local d=q[i]-q[i-1]
            return math.abs(prev)<(limit or 5) or prev*d<0
        end,nil,nil,{title="Reverse after leaps of at least (semitones)",min=1,max=13,default=5}),
        rule("step","Prefer stepwise motion",function(s,q,i,limit)
            if i==1 then return true end
            local d=math.abs(q[i]-q[i-1])
            return d>0 and d<=(limit or 2)
        end,"preference",1,{title="Preferred maximum step (semitones)",min=1,max=12,default=2}),
    }
end
return Line
