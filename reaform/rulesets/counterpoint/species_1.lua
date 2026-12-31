local Line=require("reaform.rulesets.line")
local V=require("reaform.rulesets.counterpoint.voice")
local rules=V.rules()
local function add(...) rules[#rules+1]=Line.rule(...) end
add("FS2-LEAP","Avoid simultaneous leaps in the same direction or of a major third or more",function(s,q,i)
    if i==1 then return true end
    local a,b=s.ref[i]-s.ref[i-1],q[i]-q[i-1]
    return math.abs(a)<=2 or math.abs(b)<=2 or a*b<0 and math.max(math.abs(a),math.abs(b))<4
end)
add("VOICE-OVERLAP-1","Avoid entering the previous register of the other voice",function(s,q,i)
    return i==1 or (q[i]-s.ref[i-1])*s.sign>=0 and (q[i-1]-s.ref[i])*s.sign>=0
end)
add("FS2-RHY","Hold at most two pairs of whole notes, without reattacking",function(s,q,i)
    if i==1 or q[i]~=q[i-1] then return true end
    if not s.ties[i] or i>=3 and q[i-2]==q[i] then return false end
    local count=0
    for j=2,i do if q[j]==q[j-1] then count=count+1 end end
    return count<=2
end)
add("ties","Prefer a fresh pitch at each bar",function(s,q,i)
    return i==1 or q[i]~=q[i-1]
end,"preference",5)
add("imperfect.chain","Limit successive parallel thirds or sixths",function(s,q,i)
    local cap=s.n>=12 and 4 or 3
    if i<=cap then return true end
    local function family(j)
        local d=math.abs(V.interval(s,q,j))%12
        if d==3 or d==4 then return 3 end
        if d==8 or d==9 then return 6 end
    end
    local group=family(i)
    if not group then return true end
    for j=i,i-cap+1,-1 do
        if family(j-1)~=group or (q[j]-q[j-1])*(s.ref[j]-s.ref[j-1])<=0 then return true end
    end
    return false
end)
add("imperfect.balance","Favor more imperfect than perfect medial intervals",function(s,q,i)
    if i~=s.n then return true end
    local count=0
    for j=2,i-1 do
        local d=math.abs(V.interval(s,q,j))%12
        if d==3 or d==4 or d==8 or d==9 then count=count+1 end
    end
    return count*2>i-2
end,"warning")
add("motion.balance","Prefer contrary motion over similar motion",function(s,q,i)
    if i~=s.n then return true end
    local balance=0
    for j=2,i do
        local product=(q[j]-q[j-1])*(s.ref[j]-s.ref[j-1])
        if product~=0 then balance=balance+(product<0 and 1 or -1) end
    end
    return balance>0
end,"warning")
add("melody.steps","Steps should outnumber leaps in the moving line",function(s,q,i)
    if i~=s.n then return true end
    local balance=0
    for j=2,i do
        if q[j]~=q[j-1] then balance=balance+(Line.step(q[j]-q[j-1]) and 1 or -1) end
    end
    return balance>0
end)
add("spacing","Stay within a tenth",function(s,q,i) return math.abs(V.interval(s,q,i))<=16 end,"warning")
add("imperfect","Favor thirds and sixths inside the phrase",function(s,q,i)
    local d=math.abs(V.interval(s,q,i))%12
    return i==1 or i==s.n or d~=0 and d~=7
end,"preference",0.8)
add("FS2-MEL","Avoid a shared high point",function(s,q,i)
    if i~=s.n then return true end
    local high,other=math.max(table.unpack(q)),math.max(table.unpack(s.ref))
    for j,p in ipairs(q) do if p==high and s.ref[j]==other then return false end end
    return true
end,"warning")
rules[#rules+1]=Line.rule("FS2-VERT","Consonance at every onset",function(s,q,i)
    return V.consonant(V.interval(s,q,i))
end)
-- A tie is one sustained event spanning two slots. Never infer a tie from
-- successive attacks of equal pitch, even when their MIDI boundaries touch.
local function prepare(c)
    local s=V.prepare(c)
    s.first=true
    s.allow_ties=c.allow_ties~=false
    s.ties={}
    if c.allow_ties~=false and not c.candidate then
        for i=2,s.n do s.ties[i]=true end
    end
    return s
end
local function read(s,m)
    local q={}
    for _,e in ipairs(Line.notes(m)) do
        local length=math.floor(e.duration/s.beat+0.5)
        assert(length>=1 and length<=2 and math.abs(e.duration-length*s.beat)<1e-6
            and math.abs(e.start-#q*s.beat)<1e-6,"First species requires whole notes or a two-bar hold")
        q[#q+1]=e.pitch
        if not require("reaform.rulesets.spelling").matches(s.key,e) then s.misspelled[#q]=true end
        if length==2 then
            q[#q+1]=e.pitch
            s.ties[#q]=s.allow_ties
        end
    end
    assert(#q==s.n and math.abs(m.duration-s.n*s.beat)<1e-6,"Wrong number of whole-note slots")
    return q
end
local function render(s,q,c)
    local m=Line.render(s,q,c)
    for i=#q,2,-1 do
        if s.ties[i] and q[i]==q[i-1] then
            m.events[i-1].duration=m.events[i-1].duration+m.events[i].duration
            table.remove(m.events,i)
        end
    end
    return m
end
local spec=require("reaform.rulesets.compile").compile({shape="line",
    domain_name="counterpoint",
    locate=require("reaform.rulesets.counterpoint.location"),
    id="counterpoint.species_1",name="First species",path="reaform.rulesets.counterpoint.species_1",
    prepare=prepare,rules=rules,domain=Line.domain,read=read,render=render
})
return require("reaform.rulesets.counterpoint.range_advice").attach(spec)
