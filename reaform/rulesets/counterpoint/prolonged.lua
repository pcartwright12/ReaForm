-- Chapters 6–7. Each source tone owns one structural sonority. Intervening
-- notes are tested against that level as well as against their neighbors.
local Study=require("reaform.rulesets.counterpoint.study")
local Line=require("reaform.rulesets.line")
local Voices=require("reaform.rulesets.voices")
local Harmony=require("reaform.rulesets.counterpoint.sonority")
local V=require("reaform.rulesets.counterpoint.voice")
local styles={nested=true,plain=true,neighbor=true,chromatic=true,unfold=true,alternation=true,
    dominant=true,passing=true,suspension=true}
local function prepare(c)
    local s=Study.source(c)
    for _,e in ipairs(s.notes) do assert(s.degree[e.pitch],"Use structural tones in the selected mode") end
    local n=#s.notes
    assert(n>=3 and n<=64,"Select 3–64 structural tones")
    s.voices,s.grid,s.anchors,s.rows=3,{},{},{}
    local plan={}
    for name in (c.elaboration or "auto"):gmatch("[^,%s]+") do
        assert(styles[name] or name=="auto","Unknown prolongation "..name)
        plan[#plan+1]=name
    end
    assert(#plan>0,"Choose an elaboration")
    for bar,e in ipairs(s.notes) do
        local style=plan[(bar-1)%#plan+1]
        if style=="auto" then
            local nextTone=s.notes[bar+1]
            local d=nextTone and math.abs(nextTone.pitch-e.pitch)
            style=(d==3 or d==4) and "passing" or bar%3==2 and "unfold" or "neighbor"
        end
        if bar==n then style="plain" end
        assert(style~="suspension" or bar>1,"Prepare the suspension in an earlier bar")
        local function slot(offset,role)
            local anchor=role=="anchor"
            s.grid[#s.grid+1]={bar=bar,start=e.start+e.duration*offset,style=style,
                role=role,anchor=anchor,attack=offset==0 and {[3]=true} or nil}
            if anchor then s.anchors[bar]=#s.grid end
        end
        if style=="suspension" then slot(0,"hold"); slot(.5,"anchor")
        else
            slot(0,"anchor")
            if style=="nested" then
                slot(.25,"outer"); slot(.5,"inner"); slot(.625,"outer_return"); slot(.75,"return")
            elseif style~="plain" then
                slot(.5,"decorate")
                if style~="passing" then slot(.75,"return") end
            end
        end
    end
    s.n=#s.grid
    return s
end
local function frame(s,bar)
    if s.rows[bar] then return s.rows[bar] end
    local top=s.notes[bar].pitch
    local rows={}
    for b=math.max(0,top-24),top-5 do
        if s.degree[b] and (bar<#s.notes or (b-s.tonic)%12==0) then
            for m=math.max(b+1,top-12),top-1 do
                local a={b,m,top}
                if s.degree[m] and (Harmony.complete(a) or b%12==s.tonic%12 and top%12==b%12
                    and (m-b)%12>=3 and (m-b)%12<=7 and Harmony.opening(a,s.tonic)) then rows[#rows+1]=a end
            end
        end
    end
    s.rows[bar]=rows
    return rows
end
local function decorate(s,bar,a,style)
    local b,m,t=table.unpack(a)
    local list={}
    if not s.degree[t] then return list end
    local function put(x,y,z)
        if x and y and z and x>=0 and x<y and y<z and z<=127 then list[#list+1]={x,y,z} end
    end
    if style=="neighbor" then
        for _,d in ipairs({-1,1}) do put(b,m,s.pitch[s.degree[t]+d]) end
    elseif style=="chromatic" then
        for _,d in ipairs({-1,1}) do
            if not s.degree[t+d] then put(b,m,t+d) end
            if not s.degree[m+d] then put(b,m+d,t) end
        end
    elseif style=="passing" then
        local dest=s.notes[bar+1].pitch
        if math.abs(s.degree[dest]-s.degree[t])==2 then put(b,m,s.pitch[(s.degree[dest]+s.degree[t])/2]) end
    elseif style=="unfold" then
        for _,p in ipairs({b+12,b+24,m+12}) do
            if math.abs(p-t)>=3 and math.abs(p-t)<=9 then put(b,m,p) end
        end
    elseif style=="alternation" then
        if (t-b)%12==7 then put(b,m,s.pitch[s.degree[t]+1]) end
        if (t-b)%12==8 or (t-b)%12==9 then put(b,m,s.pitch[s.degree[t]-1]) end
    elseif style=="dominant" then
        if (b-s.tonic)%12==0 then
            for _,bass in ipairs({b-5,b+7}) do
                for _,third in ipairs({bass+4,bass+16}) do
                    for _,fifth in ipairs({bass+7,bass+19}) do
                        local mid,top=math.min(third,fifth),math.max(third,fifth)
                        if (third==mid and m==mid+1 or third==top and t==top+1)
                            and math.abs(mid-m)<=5 and math.abs(top-t)<=5 then put(bass,mid,top) end
                    end
                end
            end
        end
    end
    return list
end
local function choices(s,q,i)
    local slot=s.grid[i]
    local bar=slot.bar
    if slot.anchor then return frame(s,bar) end
    if slot.role=="hold" then
        local list={}
        for _,a in ipairs(frame(s,bar)) do
            local held=q[i-1][2]
            if V.suspension(held,a[2],a[1]) and held<a[3] then list[#list+1]={a[1],held,a[3]} end
        end
        return list
    end
    local a=q[s.anchors[bar]]
    if slot.role=="return" then return {a} end
    if slot.style=="nested" then
        if slot.role=="outer" then return decorate(s,bar,a,"neighbor") end
        local outer=q[s.anchors[bar]+1]
        if slot.role=="outer_return" then return {outer} end
        local pitch=s.pitch[2*s.degree[outer[3]]-s.degree[a[3]]]
        if pitch and pitch>outer[2] then return {{a[1],a[2],pitch}} end
        return {}
    end
    return decorate(s,bar,a,slot.style)
end
local function same(a,b) return a[1]==b[1] and a[2]==b[2] and a[3]==b[3] end
local rules=Voices.rules()
-- Chromatic neighbors are judged by their return to the diatonic structure.
for _,r in ipairs(rules) do
    if r.id=="pitch.spelling" then
        local check=r.test
        r.test=function(s,q,i)
            if s.grid[i].style=="chromatic" and not s.grid[i].anchor then return not s.misspelled[i] end
            return check(s,q,i)
        end
    end
end
rules[#rules+1]=Line.rule("prolonged.structure","Preserve the structural melody, triads and independent motion",function(s,q,i)
    local slot=s.grid[i]
    if not slot.anchor then return true end
    local bar=slot.bar
    local found=false
    for _,a in ipairs(frame(s,bar)) do if same(a,q[i]) then found=true; break end end
    if not found then return false end
    if bar==1 then return true end
    local prev=q[s.anchors[bar-1]]
    if math.abs(prev[1]-q[i][1])>9 or math.abs(prev[2]-q[i][2])>7 then return false end
    return Voices.motion(prev,q[i])
end)
rules[#rules+1]=Line.rule("prolonged.surface","Prepare, elaborate and resolve each structural span",function(s,q,i)
    local slot=s.grid[i]
    if slot.anchor then
        if slot.style~="suspension" then return true end
        local a,b=q[i-1],q[i]
        return a[1]==b[1] and a[3]==b[3] and V.suspension(a[2],b[2],b[1])~=nil
    end
    if slot.role=="hold" and q[i].attacks and q[i].attacks[2] then return false end
    for _,a in ipairs(choices(s,q,i)) do if same(a,q[i]) then return true end end
    return false
end)
local spec=require("reaform.rulesets.compile").compile({shape="voices",
    id="counterpoint.prolonged",name="Prolonged counterpoint",path="reaform.rulesets.counterpoint.prolonged",
    domain_name="counterpoint",rules=rules,prepare=prepare,domain=choices,read=Study.read,render=Study.render,
    locate=require("reaform.rulesets.counterpoint.location"),
    prefix_key=function(s,q,i)
        local prev=s.anchors[s.grid[i].bar-1]
        return i.."/"..table.concat(q[i-1] or {},",").."/"..table.concat(prev and q[prev] or {},",")
            .."/"..table.concat(q[i-2] or {},",")
    end
})
function spec.reduce(c,m)
    local s=prepare(c)
    local q=Study.read(s,m)
    local grid,seq={},{}
    for j,i in ipairs(s.anchors) do
        local e=s.notes[j]
        grid[j]={start=e.start,lengths={e.duration,e.duration,e.duration}}
        seq[j]=q[i]
    end
    s.grid=grid
    return Voices.render(s,seq,{id=m.id.."_reduction"})
end
spec.infer=require("reaform.rulesets.counterpoint.reduction")
return spec
