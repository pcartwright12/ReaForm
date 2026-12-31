-- Measurements supplied by the built-in line and multi-voice generators.
-- They examine only the current and previous slice, including tied notes.
return function(shape)
    local function each(measure)
        return function(_,q,i,accept)
            local a,b=q[i-1],q[i]
            if shape=="line" then return accept(measure(a,b)) end
            for v,p in ipairs(b) do
                if p and not accept(measure(a and a[v],p)) then return false end
            end
            return true
        end
    end
    local function metric(id,title,lo,hi,test)
        return {id=id,shared="pitch."..id,title=title,min=lo,max=hi,test=test}
    end
    local list={
        metric("pitch","Pitch (MIDI)",0,127,each(function(_,p) return p end)),
        metric("class","Pitch class (C = 0)",0,11,each(function(_,p) return p%12 end)),
        metric("leap","Melodic distance in semitones",0,127,each(function(a,b) if a then return math.abs(b-a) end end)),
        metric("motion","Signed melodic change",-127,127,each(function(a,b) if a then return b-a end end))
    }
    if shape=="voices" then
        list[#list+1]=metric("gap","Adjacent spacing in semitones",0,127,function(_,q,i,accept)
            local last
            for _,p in ipairs(q[i]) do
                if p then
                    if last and not accept(math.abs(p-last)) then return false end
                    last=p
                end
            end
            return true
        end)
    end
    return list
end
