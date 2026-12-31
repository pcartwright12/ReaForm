local Line=require("reaform.rulesets.line")
local V={}
function V.prepare(c)
    local m=c.reference or require("reaform.rulesets.counterpoint.cantus").generator_strategy({seed=3}).properties
    local notes=Line.notes(m)
    assert(#notes>=3 and #notes<=32,"Use a 3–32 note reference")
    local tonic=c.tonic or 60
    local s=Line.state({tonic=tonic,mode=c.mode,tonic_name=c.tonic_name,rules=c.rules,low=c.low or math.max(0,tonic-19),
        high=c.high or math.min(127,tonic+19)},#notes,notes[1].duration)
    s.edition=c.profile=="salzer_schachter_1989"
    s.ref=Line.read(s,m)
    s.reference_spelling=s.misspelled
    s.misspelled={}
    s.sign=c.below and -1 or 1
    s.base=s.n
    return s
end
function V.at(s,i) return math.floor(s.grid[i].start/s.beat+0.000001)+1 end
function V.interval(s,q,i) return (q[i]-s.ref[V.at(s,i)])*s.sign end
function V.consonant(d)
    local pc=math.abs(d)%12
    return pc==0 or pc==3 or pc==4 or pc==7 or pc==8 or pc==9
end
function V.parallel(a,b,x,y)
    local d=math.abs(a-b)%12
    return (d==0 or d==7) and d==math.abs(x-y)%12 and (x-a)*(y-b)>0
end
-- Distances are measured from the support to the held voice. When the
-- lower voice resolves down, the unsigned distance increases.
function V.suspension(held,resolved,support)
    if held<=resolved or not Line.step(held-resolved) then return nil end
    local a,b=math.abs(held-support)%12,math.abs(resolved-support)%12
    if held>support then
        if (a==10 or a==11) and (b==8 or b==9) then return "7-6" end
        if a==5 and (b==3 or b==4) then return "4-3" end
        if held-support>12 and (a==1 or a==2) and b==0 then return "9-8" end
    elseif (a==1 or a==2) and (b==3 or b==4) then
        return support-held>12 and "9-10" or "2-3"
    end
end
function V.rules()
    local rules=Line.melodic()
    local function add(...)
        local r=Line.rule(...)
        r.shared="voice."..r.id
        rules[#rules+1]=r
    end
    add("VOICE-CROSS-1","Stay on the chosen side of the reference",function(s,q,i)
        return V.interval(s,q,i)>=0
    end)
    add("FS2-REG","Avoid interior unisons and spacing beyond a twelfth",function(s,q,i)
        local d=math.abs(V.interval(s,q,i))
        return d<=19 and (d>0 or i==1 or i==s.n)
    end)
    add("spacing.tenth","Reserve spacing beyond a tenth for brief exceptions",function(s,q,i,limit)
        return math.abs(V.interval(s,q,i))<=(limit or 16)
    end,"info",nil,{title="Spacing threshold (semitones)",min=1,max=36,default=16})
    add("FS2-PERF","Avoid parallel fifths and octaves",function(s,q,i)
        return i==1 or not V.parallel(s.ref[V.at(s,i-1)],q[i-1],s.ref[V.at(s,i)],q[i])
    end)
    add("FS2-MOTION","Avoid direct perfect intervals by similar motion",function(s,q,i)
        local d=math.abs(V.interval(s,q,i))%12
        return i==1 or (d~=0 and d~=7) or (q[i]-q[i-1])*(s.ref[V.at(s,i)]-s.ref[V.at(s,i-1)])<=0
    end)
    add("contrary","Favor contrary motion",function(s,q,i)
        return i==1 or (q[i]-q[i-1])*(s.ref[V.at(s,i)]-s.ref[V.at(s,i-1)])<=0
    end,"preference",0.6)
    add("FS2-OPEN","Open above at a fifth or octave, below at a unison or octave",function(s,q,i)
        local d=V.interval(s,q,i)
        if i==1 and s.edition and s.first and d==0 then return true end
        if i==1 and s.pickup then
            return d==0 or d==12 or s.sign==1 and (d==7 or d%12==3 or d%12==4)
        end
        return i~=1 or d==12 or s.sign==1 and d==7 or s.sign==-1 and d==0
    end)
    add("FS2-CAD","Use degree two and the leading tone, resolving to tonic",function(s,q,i)
        local d=V.interval(s,q,i)
        if i<s.n-1 then return true end
        local final=s.ref[s.base]
        if (final-s.tonic)%12~=0 then return false end
        local ref_step=s.ref[s.base-1]-final
        local second=s.scale[1] and 1 or 2
        local required=ref_step==second and -1 or ref_step==-1 and second
        if not required then return false end
        if i==s.n-1 then
            return q[i]==final+required or q[i]==final+12*s.sign+required
        end
        return (d==0 or d==12) and q[i-1]-q[i]==required
    end)
    return rules
end
return V
