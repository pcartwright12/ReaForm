-- Shared by the two-part and three-part prefix validators. A four-note
-- exception is provisional on beat three and must complete on beat four.
local Line=require("reaform.rulesets.line")
local V=require("reaform.rulesets.counterpoint.voice")
local F={}
function F.varied(s,q,i) return not s.grid[i].repetitive end
local function pitch(s,q,i)
    if s.moving then return q[i][s.moving] end
    return q[i]
end
local function quarter(s,i)
    local slot=s.grid[i]
    local duration=slot.duration or slot.lengths[s.moving]
    return duration and math.abs(duration/s.beat-0.25)<1e-7
end
function F.eighth(s,q,i)
    local function short(j)
        local slot=s.grid[j]
        return slot and (slot.duration or slot.lengths[s.moving])==s.beat/8
    end
    if i==1 or not (short(i-1) or short(i)) then return true end
    local d=pitch(s,q,i)-pitch(s,q,i-1)
    return Line.step(d) or not short(i-1) and (math.abs(d)==3 or math.abs(d)==4)
end
function F.position(s,i)
    if not quarter(s,i) then return end
    if s.offset then
        local pos=math.floor(s.grid[i].start/s.beat*4+.5)-4*(s.figure_bar-1)-1
        if pos>=1 and pos<=4 then return pos end
        return
    end
    local bar=s.grid[i].bar
    local first=i
    while first>1 and s.grid[first-1].bar==bar do first=first-1 end
    for j=first,first+3 do
        if not s.grid[j] or s.grid[j].bar~=bar or not quarter(s,j) then return end
    end
    return i-first+1
end
local function pattern(s,q,start,consonant)
    local a,b,c=pitch(s,q,start),pitch(s,q,start+1),pitch(s,q,start+2)
    if not a or not b or not c or not consonant(start) or not Line.step(b-a) then return end
    local leap=math.abs(c-b)
    if leap~=3 and leap~=4 then return end
    if not consonant(start+1) and (b<a and c<b or s.edition and b>a and c>b) and consonant(start+2) then return "cambiata" end
    if (b-a)*(c-a)<0 and Line.step(c-a) then return "double_neighbor" end
end
function F.exception(s,q,i,consonant)
    local position=F.position(s,i)
    if position~=3 and position~=4 then return end
    local start=i-position+1
    local figure=pattern(s,q,start,consonant)
    if not figure then return end
    if position==3 then return figure end
    local c,d=pitch(s,q,i-1),pitch(s,q,i)
    if figure=="double_neighbor" then
        if d==pitch(s,q,start) and consonant(i) then return figure end
    elseif Line.step(d-c) and (d-c)*(c-pitch(s,q,i-2))<0 then
        return figure
    end
    -- The span needed an exception, so its last note cannot be arbitrary.
    if not consonant(start+1) or not consonant(start+2) then return false end
end
function F.configure(s,c,kind)
    if not c.figure or c.figure=="" or c.figure=="auto" then return end
    assert(kind==3 or kind==5,"Four-note figures require third or fifth species")
    s.ascending_figure=s.edition and c.figure=="ascending_cambiata"
    assert(s.ascending_figure or c.figure=="cambiata" or c.figure=="double_neighbor","Unknown figure")
    local bar=c.figure_bar or 2
    assert(math.tointeger(bar) and bar>=1 and bar<=(kind==5 and s.base-3 or s.base-1)
        and (kind~=5 or bar>1),"Choose a full body bar for the figure")
    s.figure,s.figure_bar=s.ascending_figure and "cambiata" or c.figure,bar
    if s.edition and c.figure_beat==3 then
        assert(kind==3 and s.figure=="cambiata" and bar<s.base-1,"Start on quarter three in an interior third-species bar")
        s.offset=true
    end
end
function F.required(s,q,i,consonant)
    if not s.figure or not s.offset and s.grid[i].bar~=s.figure_bar then return true end
    local position=F.position(s,i)
    if s.offset and not position then return true end
    if not position then return false end
    if position==1 then return consonant(i) end
    if position==2 then
        local d=pitch(s,q,i)-pitch(s,q,i-1)
        if s.ascending_figure and d<=0 then return false end
        return Line.step(d) and (s.figure~="cambiata" or (d<0 or s.edition) and not consonant(i))
    end
    return F.exception(s,q,i,consonant)==s.figure
end
function F.decorate(s,q,i,consonant)
    local slot=s.grid[i]
    if not slot.decoration then return true end
    local p=pitch(s,q,i)
    if slot.decoration==1 then
        return consonant(i) and p<pitch(s,q,i-1) and Line.step(p-pitch(s,q,i-1))
    elseif slot.decoration==2 then
        return p==pitch(s,q,i-2)
    end
    return p==pitch(s,q,i-2) and consonant(i)
end
function F.label(s,q,m,consonant)
    local events={}
    for _,e in ipairs(m.events) do
        if not s.moving or e.channel==s.moving-1 then events[e.start]=e end
    end
    for i,slot in ipairs(s.grid) do
        local e=events[slot.start]
        if slot.suspended and not consonant(i) then
            local held=events[s.grid[i-1].start]
            if held then held.figure="suspension" end
        end
        if e and slot.held and not V.consonant(q[i]-s.ref[slot.bar+1]) then
            e.figure="suspension"
        elseif e and slot.decoration then e.figure="decorated_resolution"
        elseif e and F.position(s,i)==4 then
            local name=F.exception(s,q,i,consonant)
            if name then
                for j=i-3,i do events[s.grid[j].start].figure=name end
            end
        end
        if e and not e.figure and not consonant(i) and i>1 and i<s.n then
            e.figure=pitch(s,q,i-1)==pitch(s,q,i+1) and "neighbor" or "passing"
        end
    end
    return m
end
return F
