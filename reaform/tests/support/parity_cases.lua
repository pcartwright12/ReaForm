-- Original local fragments. Each case isolates one predicate, so the
-- surrounding scaffold is intentionally not assessed as a whole exercise.
local C={}
function C.material(pitches)
    local m={id="exercise",duration=#pitches,events={}}
    for i,p in ipairs(pitches) do
        m.events[i]={kind="note",id="n"..i,pitch=p,velocity=85,start=i-1,duration=1,channel=0}
    end
    return m
end
local function note(m,t,d,p,v)
    m.events[#m.events+1]={kind="note",id="e"..#m.events+1,start=t,duration=d,pitch=p,velocity=85,channel=v-1}
end
local textures={[3]=1,[5]=2,[7]=4,[10]=5,[12]=6}
local function context(ch)
    local k=textures[ch] or ({[2]=1,[4]=2,[6]=4,[8]=3,[9]=5,[11]=6})[ch]
    local cf={60,62,64,65,67,65,62,60}
    local c={reference=C.material(cf),candidate={id="test",duration=8,events={}}}
    local m=c.candidate
    if ch==1 then c.candidate=C.material(cf); return c end
    local v=1
    if textures[ch] then
        if k<5 then c.ratio=k else c.texture=k-1 end
        for j,p in ipairs(cf) do note(m,j-1,1,p,2); note(m,j-1,1,48,1) end
        v=3
    end
    local function add(t,d,p) note(m,t,d,p or 72,v) end
    if k<=4 then
        for i=0,7*k-1 do add(i/k,1/k) end
    elseif k==5 then
        for i=0,6 do add(i+.5,i==6 and .5 or 1) end
    else
        add(.5,.5)
        for bar=1,4 do add(bar,.5); add(bar+.5,.5) end
        add(5,.5); add(5.5,1); add(6.5,.5)
    end
    add(7,1)
    return c
end
local function at(m,t,v)
    for _,e in ipairs(m.events) do
        if math.abs(e.start-t)<1e-6 and e.channel==v-1 then return e end
    end
    error("No event at "..t.." voice "..v)
end
local function chord(c,t,p)
    for v,x in ipairs(p) do
        at(c.candidate,t,v).pitch=x
        if v==2 then at(c.reference,t,1).pitch=x end
    end
end
function C.make(id,ch,family,rule,bad)
    if ch==0 then
        ch=({["DEF-VOICE-ORDER"]=3,["DEF-VERTICAL-CLASS"]=3,["DEF-EVENT-CF"]=4,["DEF-HORIZONTAL-CLASS"]=1})[id] or 2
        family=({[1]="cantus",[2]="counterpoint",[3]="combined",[4]="species_2"})[ch]
    end
    local c=context(ch)
    local m=c.candidate
    local function p(t,x) at(m,t,textures[ch] and 3 or 1).pitch=x end
    local function result(i) return family,c,i end
    if rule=="grid" then
        if bad then
            if id=="DEF-VOICE-ORDER" then m.events[1].channel=3
            elseif id=="FI2-OPEN" then m.events[1].start=0
            else m.events[1].duration=m.events[1].duration*.75 end
        end
        return result(1)
    elseif id=="CF-BAL-1" then
        if bad then c.candidate=C.material({60,62,64,60,62,64,62,60}) end
        return result(6)
    elseif id=="CF-CON-1" then p(3,bad and 67 or 65); return result(8)
    elseif id=="CF-TON-1" then p(0,bad and 62 or 60); return result(1)
    elseif rule=="pitch.spelling" then m.events[1].spelling=bad and "B#3" or "C4"; return result(1)
    elseif rule=="CF-MEL-1" then
        m.events[2].pitch=m.events[1].pitch+(bad and 6 or 2); return result(2)
    elseif rule=="FS2-CAD" or rule=="FO2-CAD" then
        m.events[#m.events-1].pitch=bad and 69 or 71; return result(#m.events-1)
    elseif rule=="FS2-LEAP" then c.reference.events[2].pitch=64; p(1,bad and 76 or 74); return result(2)
    elseif rule=="FS2-MEL" then p(bad and 4 or 3,76); return result(8)
    elseif rule=="FS2-MOTION" or rule=="motion" or rule=="diagnostics" then
        p(0,69); p(1,bad and 74 or 67); return result(2)
    elseif rule=="FS2-OPEN" then p(0,bad and 64 or 67); return result(1)
    elseif rule=="FS2-REG" then p(1,bad and (id=="FS2-REG" and 84 or 62) or 71); return result(2)
    elseif rule=="FS2-RHY" then p(1,bad and 72 or 71); return result(2)
    elseif rule=="FS2-VERT" then p(0,bad and 65 or 64); return result(1)
    elseif rule=="VOICE-CROSS-1" then p(1,bad and 60 or 65); return result(2)
    elseif rule=="VOICE-OVERLAP-1" then p(0,bad and 60 or 64); return result(2)
    elseif rule=="SS2-VERT" or rule=="TS2-DIS" or rule=="T31-DIS" or rule=="FI2-DIS" then
        if ch==11 then
            c.reference.events[2].pitch=60
            p(1,72); p(1.5,bad and 65 or 71); return result(3)
        end
        m.events[2].pitch=bad and 65 or 71; return result(2)
    elseif rule=="structural.motion" then
        if ch==9 then p(.5,74); p(1.5,bad and 76 or 72); return result(2) end
        if ch==11 then p(1,74); p(2,bad and 76 or 72); return result(4) end
        p(1,bad and 74 or 71); return result(ch==4 and 3 or 5)
    elseif rule=="FO2-SUS" then
        p(.5,72); p(1.5,bad and 74 or 71); return result(2)
    elseif rule=="FO2-MEL" then
        for i=1,8 do m.events[i].pitch=60+(i%2)*(bad and 5 or 2) end
        return result(8)
    elseif rule=="recovery" then p(.5,60); p(1,67); p(1.5,bad and 69 or 65); return result(3)
    elseif rule=="ornament.rhythm" then
        if not bad then
            at(m,2.5,1).duration=.25
            note(m,2.75,.25,71,1)
        end
        return result(bad and 6 or 7)
    elseif rule=="combined.cadence" then
        local t=ch==3 and 6 or 6.5
        at(m,6,1).pitch=55
        p(t,bad and 74 or 71)
        return result(ch==3 and 7 or 14)
    elseif rule=="combined.melody" then
        local a=ch>=10 and .5 or 0
        local b=ch==10 and 1.5 or ch==12 and 1 or 1/c.ratio
        p(a,72); p(b,bad and 78 or 74)
        return result(ch==10 and 4 or ch==12 and 3 or 2)
    elseif rule=="FS3-DBL" then chord(c,0,{47,60,bad and 71 or 72}); return result(1)
    elseif rule=="FS3-INC" then chord(c,1,{48,60,bad and 72 or 76}); return result(2)
    elseif rule=="FS3-OPEN" then at(m,0,1).pitch=bad and 50 or 48; return result(1)
    elseif rule=="combined.motion" then
        if id=="FS3-PAR" then
            chord(c,0,{48,52,57}); chord(c,1,{50,53,bad and 60 or 59})
        elseif ch>=10 then
            at(m,0,1).pitch=48; at(m,1,1).pitch=bad and 50 or 47
        else
            chord(c,0,{48,60,67}); chord(c,1,{bad and 50 or 47,62,71})
            for j=1,c.ratio-1 do p(j/c.ratio,67) end
        end
        return result(ch==3 and 2 or ch>=10 and 3 or 1+c.ratio)
    elseif rule=="combined.sonority" then
        if ch>=10 then
            at(m,1,1).pitch=50
            if ch==10 then
                at(m,0,1).pitch=48
                p(.5,72); p(1.5,bad and 74 or 71)
                return result(4)
            end
            p(1,bad and 67 or 69)
            return result(3)
        end
        if id=="FS3-TRI" then chord(c,0,bad and {47,50,53} or {50,53,59})
        else chord(c,0,{48,52,bad and 53 or 55}) end
        return result(1)
    end
    error(id)
end
return C
