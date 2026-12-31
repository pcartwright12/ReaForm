local Line=require("reaform.rulesets.line")
local V=require("reaform.rulesets.counterpoint.voice")
local Voices={}
local Spelling=require("reaform.rulesets.spelling")
function Voices.render(s,q,c)
    local events={}
    for i,chord in ipairs(q) do
        local slot=s.grid[i]
        for v=1,s.voices do
            local p=chord[v]
            if slot.lengths[v] then
                events[#events+1]={kind="note",start=slot.start,duration=slot.lengths[v],
                    id="v"..v.."n"..i,channel=v-1,pitch=p,spelling=Spelling.name(s.key,p),velocity=86}
            end
        end
    end
    return {id=c.id or "generated",events=events,duration=s.duration,key_signature=s.key.signature}
end
function Voices.read(s,m)
    local notes=Line.notes(m)
    local by_voice={}
    for _,note in ipairs(notes) do
        local v=(note.channel or 0)+1
        assert(v<=s.voices,"Unexpected voice channel")
        by_voice[v]=by_voice[v] or {}
        table.insert(by_voice[v],note)
    end
    local next_note,q={},{}
    for i,slot in ipairs(s.grid) do
        q[i]={}
        for v=1,s.voices do
            if slot.lengths[v] then
                next_note[v]=(next_note[v] or 0)+1
                local e=by_voice[v] and by_voice[v][next_note[v]]
                assert(e and math.abs(e.start-slot.start)<1e-6 and math.abs(e.duration-slot.lengths[v])<1e-6,
                    "Incorrect rhythm in voice "..v.." at position "..i)
                q[i][v]=e.pitch
                if not Spelling.matches(s.key,e) then s.misspelled[i]=true end
            elseif i>1 then q[i][v]=q[i-1][v]
            else q[i][v]=false end
        end
    end
    for v,notes_for_voice in pairs(by_voice) do assert(next_note[v]==#notes_for_voice,"Extra voice events") end
    assert(math.abs(m.duration-s.duration)<1e-6,"Unexpected duration")
    return q
end
function Voices.motion(a,b)
    for v=1,#a-1 do
        for w=v+1,#a do
            if a[v] and a[w] and b[v] and b[w] and V.parallel(a[v],a[w],b[v],b[w]) then return false end
        end
    end
    return true
end
function Voices.rules()
    return {
        Spelling.rule(),
        Line.rule("VOICE-CROSS-1","Keep voices ordered from low to high",function(s,q,i)
            local last=-1
            for _,p in ipairs(q[i]) do
                if p then
                    if last>p or last==p and not (s.boundary_unison and (i==1 or i==s.n)) then return false end
                    last=p
                end
            end
            return true
        end),
        Line.rule("FS3-MOTION","Avoid parallel perfects in every pair",function(s,q,i)
            return i==1 or Voices.motion(q[i-1],q[i])
        end),
        Line.rule("VOICE-OVERLAP-1","Avoid overlapping adjacent registers",function(s,q,i)
            if i==1 then return true end
            for v=2,#q[i-1] do
                if (q[i-1][v-1] and q[i][v] and q[i-1][v-1]>q[i][v])
                    or (q[i-1][v] and q[i][v-1] and q[i-1][v]<q[i][v-1]) then return false end
            end
            return true
        end,"warning"),
        Line.rule("smooth","Prefer small voice movements",function(s,q,i)
            if i==1 then return true end
            for v,p in ipairs(q[i]) do if q[i-1][v] and math.abs(p-q[i-1][v])>4 then return false end end
            return true
        end,"preference",1.5),
    }
end
return Voices
