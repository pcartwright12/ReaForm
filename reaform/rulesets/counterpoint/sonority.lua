-- Textbook sections 3 and 5–12. Pitches are ordered by voice rank.
local Line=require("reaform.rulesets.line")
local V=require("reaform.rulesets.counterpoint.voice")
local Harmony={}
local triads={
    [37]="minor", [47]="major",
    [38]="major6", [49]="minor6", [39]="diminished6",
}
function Harmony.classify(chord)
    local a,b,c=table.unpack(chord)
    if not a or not b or not c then
        local pair={}
        for v=1,3 do if chord[v] then pair[#pair+1]=chord[v] end end
        if #pair==2 and V.consonant(pair[2]-pair[1]) then return "pair" end
        return nil
    end
    local x,y=(b-a)%12,(c-a)%12
    if x>y then x,y=y,x end
    if x==0 or x==y then
        if y==0 then return "octaves" end
        if y==3 or y==4 then return "third" end
        if y==7 then return "fifth" end
        if y==8 or y==9 then return "sixth" end
        return nil
    end
    if y<10 then return triads[10*x+y] end
end
function Harmony.complete(chord)
    local form=Harmony.classify(chord)
    return form=="major" or form=="minor" or form=="major6" or form=="minor6" or form=="diminished6"
end
local function sixth(chord)
    local d=(chord[3]-chord[1])%12
    return (d==8 or d==9) and Harmony.complete(chord)
end
local function perfect(distance)
    return distance%12==7 or distance%12==0
end
function Harmony.motion(a,b,first_species)
    if not require("reaform.rulesets.voices").motion(a,b) then return false end
    for v=1,3 do if not a[v] or not b[v] then return true end end
    local delta={}
    for v=1,3 do delta[v]=b[v]-a[v] end
    if delta[1]*delta[2]>0 and delta[2]*delta[3]>0 and not (sixth(a) and sixth(b)) then return false end
    for v=1,2 do
        for w=v+1,3 do
            local before,after=a[w]-a[v],b[w]-b[v]
            if perfect(after) then
                local direction=delta[v]*delta[w]
                if first_species and direction<0 and before%12==after%12 then return false end
                if direction>0 then
                    if v==1 and w==3 then return false end
                    if delta[6-v-w]*delta[v]>=0 then return false end
                    if w==3 and not Line.step(delta[3]) then return false end
                end
            end
        end
    end
    return true
end
function Harmony.opening(chord,tonic)
    local first=true
    local seen={}
    for v=1,3 do
        if chord[v] then
            local pc=(chord[v]-tonic)%12
            if first and pc~=0 then return false end
            if pc~=0 and (seen[pc] or pc~=3 and pc~=4 and pc~=7) then return false end
            first=false
            seen[pc]=true
        end
    end
    return true
end
function Harmony.penultimate(chord,tonic)
    if not Harmony.complete(chord) then return false end
    local pcs={}
    for _,p in ipairs(chord) do pcs[(p-tonic)%12]=true end
    return pcs[2] and pcs[11]
end
return Harmony
