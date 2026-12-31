local Data=require("reaform.utils.data")
local Line=require("reaform.rulesets.line")
local Advice=require("reaform.rulesets.counterpoint.range_advice")
local rules=Line.melodic()
local function ascent(c)
    if not c.phrygian_cadence then return 1 end
    require("reaform.rulesets.counterpoint.paired").phrygian(c)
    return 2
end
local function add(...) rules[#rules+1]=Line.rule(...) end
add("melody.large","Prefer at most an ascending minor sixth or descending fifth",function(_,q,i)
    return i==1 or q[i]-q[i-1]<=8 and q[i]-q[i-1]>=-7
end,"warning",2)
add("CF-TON-1","Frame the line with tonic and approach by degree two or leading tone",function(s,q,i)
    if i==1 or i==s.n then return q[i]==s.tonic or s.authored and (q[i]-s.tonic)%12==0 end
    if i~=s.n-1 then return true end
    local second=s.scale[1] and 1 or 2
    if not s.authored then return q[i]==s.tonic+(s.ascending and -s.ascent or second) end
    return (q[i]-s.tonic)%12==second or (q[i]-s.tonic)%12==12-s.ascent
end)
add("cadential.step","Resolve the penultimate degree by step",function(s,q,i)
    if i~=s.n then return true end
    return q[i-1]-q[i]==(s.scale[1] and 1 or 2) or q[i]-q[i-1]==s.ascent
end)
add("CF-CON-1","One interior high point and a majority of steps",function(s,q,i)
    if i<s.n then return true end
    local high,count,steps=-1,0,0
    for j,p in ipairs(q) do
        if p>high then high,count=p,0 end
        if p==high then count=count+1 end
        if j>1 and Line.step(p-q[j-1]) then steps=steps+1 end
    end
    return count==1 and high>math.max(q[1],q[i]) and steps>(i-1)/2
end)
add("CF-BAL-1","Avoid recurring three-note cells",function(s,q,i)
    for j=3,i-1 do
        if q[i]==q[j] and q[i-1]==q[j-1] and q[i-2]==q[j-2] then return false end
    end
    return true
end)
add("contour.leaps","Avoid three successive leaps or two in the same direction",function(s,q,i)
    if i<3 then return true end
    local a,b=q[i-1]-q[i-2],q[i]-q[i-1]
    if math.abs(a)<=2 or math.abs(b)<=2 then return true end
    return a*b<0 and (i==3 or Line.step(q[i-2]-q[i-3]))
end,"warning",1)
add("balance.recurrence","Avoid repeated pairs and excessive recurrence",function(s,q,i,limit)
    if i>=4 and q[i]==q[i-2] and q[i-1]==q[i-3] then return false end
    local count=0
    for k=1,i do if q[k]==q[i] then count=count+1 end end
    return count<=(limit or math.ceil(s.n/3))
end,"info",nil,{title="Maximum appearances per pitch",min=1,max=16,default=4,automatic=true})
add("balance.sequence","Avoid exact sequential fragments",function(_,q,i)
    if i<6 then return true end
    local shift=q[i]-q[i-3]
    return shift==0 or q[i-1]-q[i-4]~=shift or q[i-2]-q[i-5]~=shift
end,"info")
add("balance.outline","Avoid long monotone runs and unresolved dissonant outlines",function(_,q,i)
    if i<3 then return true end
    local j=i-1
    while j>1 and (q[i]-q[i-1])*(q[j]-q[j-1])>0 do j=j-1 end
    local span=math.abs(q[i]-q[j])%12
    return i-j<5 and (i-j<2 or span~=6 and span~=10 and span~=11)
end,"info")
add("contour.balance","Aim for two to four leaps with no more than two fifths or larger",function(s,q,i)
    if i~=s.n then return true end
    local leaps,large=0,0
    for k=2,i do
        local d=math.abs(q[k]-q[k-1])
        if d>2 then leaps=leaps+1 end
        if d>=7 then large=large+1 end
    end
    return leaps>=2 and leaps<=4 and large<=2
end,"info")
add("contour.leading","Avoid a leading-tone climax",function(s,q,i)
    return i~=s.n or (math.max(table.unpack(q))-s.tonic)%12~=11
end,"info")
add("arch","Prefer a central high point",function(s,q,i)
    local height=q[i]-s.tonic
    local target=6*math.sin(math.pi*(i-1)/(s.n-1))
    return math.abs(height-target)<=3
end,"preference",0.25)
-- Opt-in feasibility check only for a newly authored cantus. The species
-- generator receives an explicit reference and can never call back here.
local function fourth_input(c,s,ref)
    return {reference=ref,tonic=s.tonic,tonic_name=s.key.tonic,mode=s.mode,below=c.fit_fourth=="below",
        low=c.partner_low,high=c.partner_high,profile=c.profile,break_bar=c.break_bar,second_break=c.second_break,seed=1}
end
add("fourth.compatible","Require a solution for the selected fourth-species placement",function(s,q,i)
    if not s.fit or i~=s.n then return true end
    s.probes=s.probes+1
    assert(s.probes<=12,"Fourth-species planning limit reached. Try a different seed.")
    local fourth=require("reaform.rulesets.counterpoint.species_4")
    local success,result=pcall(Advice.generate,fourth,fourth_input(s.options,s,Line.render(s,q,{})))
    if not success and not tostring(result):find("No solution",1,true) then error(result) end
    return success
end)
local function partner(c,s,q)
    return {
        reference=Line.render(s,q,{}),tonic=s.tonic,tonic_name=s.key.tonic,mode=s.mode,
        low=c.partner_low,high=c.partner_high,
        cantus_voice=c.cantus_voice,moving_voice=c.moving_voice,ratio=c.ratio,texture=c.texture,
        profile=c.profile,break_bar=c.break_bar,second_break=c.second_break,cross_bar=c.cross_bar,second_cross=c.second_cross,pair=c.pair,imitate=c.imitate,answer=c.answer,answer_bars=c.answer_bars,interaction=c.interaction,
        pair_rhythm=c.pair_rhythm,phrygian_cadence=c.phrygian_cadence,
        neighbors=c.neighbors,pickup=c.pickup,figure=c.figure,figure_bar=c.figure_bar,figure_beat=c.figure_beat,rhythm=c.rhythm,
        decorate_cadence=c.decorate_cadence,seed=1}
end
add("combined.compatible","Require three-part counterpoint for the chosen placement and texture",function(s,q,i)
    if not s.plan or i~=s.n then return true end
    local c=s.plan
    local combined=require("reaform.rulesets.counterpoint.combined")
    if c.joint_pair then
        return combined.pair_feasibility(partner(c,s,q))~=nil
    end
    local ok,result=pcall(Advice.generate,combined,partner(c,s,q))
    if ok then return true end
    local reason=tostring(result)
    if not reason:find("No solution",1,true) and not reason:find("budget exhausted",1,true) then error(result) end
    -- A planner can suspend this prefix and later backtrack to another
    -- complete line. Evaluation always stays on the submitted material.
    if not s.authored then
        if c._next_ending then c._next_ending()
        else error("Three-part planning limit reached. Try a different seed or placement.") end
    end
    return false
end)
local cantus=require("reaform.rulesets.compile").compile({shape="line",
    domain_name="counterpoint",
    locate=require("reaform.rulesets.counterpoint.location"),
    id="counterpoint.cantus",name="Cantus firmus",path="reaform.rulesets.counterpoint.cantus",
    rules=rules,domain=Line.domain,render=Line.render,read=Line.read,
    prepare=function(c)
        local m=c.candidate or c.target
        local notes=m and Line.notes(m)
        local n=c.length or (notes and #notes) or 10
        assert(n>=8 and n<=16,"Cantus requires 8–16 notes")
        assert(not c.fit_fourth or not c.ascending,"A fourth-species study requires a descending cantus close")
        local s=Line.state(c,n,c.beat or (notes and notes[1].duration) or 1)
        assert(not c.fit_combined or not c.fit_fourth,"Choose one target texture")
        s.plan=c.fit_combined and c or nil
        s.options,s.ascent=c,ascent(c)
        s.probes,s.fit,s.ascending,s.authored=0,c.fit_fourth,c.ascending,notes~=nil
        return s
    end
})
-- Restart from a different prefix rather than exhausting a whole subtree of
-- melodies with the same incompatible opening. Never alter a given reference.
local generate=cantus.generator_strategy
local function required(c,id)
    return (((c.rules or {})[id] or {}).level or "error")=="error"
end
local function choose_close(c)
    if not required(c,"CF-TON-1") then return end
    local n=c.length or 10
    assert(n>=8 and n<=16,"Cantus requires 8–16 notes")
    assert(not c.fit_fourth or not c.fit_combined,"Choose one target texture")
    assert(not c.fit_fourth or not c.ascending,"A fourth-species study requires a descending cantus close")
    local s=Line.state(c,n,c.beat or 1)
    if c.fit_fourth then
        local low=c.partner_low or math.max(0,s.tonic-19)
        local high=c.partner_high or math.min(127,s.tonic+19)
        assert(math.tointeger(low) and math.tointeger(high) and low>=0 and high<=127 and low<=high,
            "Invalid pitch range")
        -- FO2-CAD and FS2-CAD require a literal leading tone and tonic.
        local function fits(p) return low<=p-1 and p<=high end
        if c.fit_fourth=="below" and (fits(s.tonic) or fits(s.tonic-12))
            or c.fit_fourth=="above" and fits(s.tonic+12) then return end
        return "No legal fourth-species cadence in the selected partner range."
    end
    local combined=require("reaform.rulesets.counterpoint.combined")
    local ref={}
    for i=1,n do ref[i]=s.tonic end
    local function possible(up)
        local step=up and -ascent(c) or (s.scale[1] and 1 or 2)
        ref[n-1]=s.tonic+step
        return combined.cadence_possible(partner(c,s,ref))
    end
    if possible(c.ascending) then return end
    local auto=(c.profile=="textbook_v1" or c.profile=="salzer_schachter_1989") and c.ascending==nil and not c.texture and (c.ratio or 2)==2
    if auto and possible(true) then c.ascending=true; return end
    local approach=auto and "either approach" or c.ascending and "the ascending approach" or "the descending approach"
    local name=c.pair or c.texture and (c.texture==4 and "syncopated" or "florid") or (c.ratio or 2)..":1"
    return "No legal "..name.." cadence with "..approach.." in the selected range and voice placement."
end
local function plan_textbook(input)
    -- Keep the original sixteen first choices ahead of any alternatives.
    -- Each search retains its own random state, prefix and candidate budget.
    local pending={}
    for i=1,16 do
        local trial={}
        for k,v in pairs(input) do trial[k]=v end
        trial.seed=(input.seed or 1)+i-1
        trial._next_ending=coroutine.yield
        pending[i]=coroutine.create(function() return generate(trial) end)
    end
    for round=1,12 do
        for _,thread in ipairs(pending) do
            if coroutine.status(thread)=="suspended" then
                local ok,value=coroutine.resume(thread)
                if ok and value then return value end
                if not ok and not tostring(value):find("No solution",1,true) then error(value,0) end
            end
        end
    end
    error("Three-part planning limit reached. Try another seed or placement.",0)
end
local function plan(input)
    local c=Data.copy(input)
    if c.fit_combined and (c.profile=="textbook_v1" or c.profile=="salzer_schachter_1989") and required(c,"combined.compatible") then
        return plan_textbook(c)
    end
    for attempt=0,15 do
        c.seed=(input.seed or 1)+attempt*(c.fit_combined and 1 or 7919)
        local ok,value=pcall(generate,c)
        if ok then return value end
        local retry=c.fit_combined and "Three-part planning limit" or "Fourth-species planning limit"
        if not tostring(value):find(retry,1,true) or attempt==15 then error(value,0) end
    end
end
local function verify_plan(trial)
    if choose_close(trial) then return false end
    local ref=Advice.verify(cantus,trial,plan)
    if not ref then return nil end
    local s=Line.state(trial,#ref.events,trial.beat or 1)
    local spec,options
    if trial.fit_fourth then
        spec=require("reaform.rulesets.counterpoint.species_4")
        options=fourth_input(trial,s,ref)
    else
        spec=require("reaform.rulesets.counterpoint.combined")
        options=partner(trial,s,Line.read(s,ref))
    end
    return Advice.verify(spec,options) or nil
end
function cantus.generator_strategy(c)
    if c.joint_pair then
        assert(c.fit_combined and c.pair and not c.fit_fourth,"Choose a Chapter 9 pair")
        local ref=cantus.plan_pair(c)
        assert(ref,"No compatible cantus within these paired settings")
        return {id=ref.id,type="Material",properties=ref,relationships={}}
    end
    if not c.fit_fourth and not c.fit_combined then return generate(c) end
    local input=Data.copy(c)
    local kind=c.fit_fourth and "fourth" or "combined"
    if required(c,kind..".compatible") then
        local reason=choose_close(input)
        if reason then
            local hint=Advice.search(c,kind,verify_plan)
            error(reason..hint,0)
        end
    end
    return plan(input)
end
-- A separate, explicit request. Never substitute a new melody into a
-- fixed-reference recipe or alter the ordering of existing seeded plans.
function cantus.plan_pair(c)
    assert(not c.reference and not c.candidate and not next(c.rules or {}),"Plan a new unmodified cantus")
    local n=c.length or 10
    assert(n>=8 and n<=16,"Choose 8-16 notes")
    local s=Line.state(c,n,c.beat or 1)
    local combined=require("reaform.rulesets.counterpoint.combined")
    s.ascent=ascent(c)
    local plan={pitches={}}
    local template={}
    for i=1,n do
        template[i]=s.tonic
        local choices={}
        for _,p in ipairs(Line.domain(s,{},i)) do
            if (i==1 or i==n) and p==s.tonic or i>1 and i<n-1
                or i==n-1 and (c.ascending~=false and p==s.tonic-s.ascent
                    or c.ascending~=true and p==s.tonic+(s.scale[1] and 1 or 2)) then
                choices[#choices+1]=p
            end
        end
        local target=s.tonic+5*math.sin(math.pi*(i-1)/(n-1))
        table.sort(choices,function(a,b) return math.abs(a-target)<math.abs(b-target) end)
        plan.pitches[i]=choices
    end
    function plan.accept(q,i)
        local steps=0
        for j=2,i do if Line.step(q[j]-q[j-1]) then steps=steps+1 end end
        if steps+n-i<=(n-1)/2 then return false end
        s.ascending=q[n-1]==s.tonic-s.ascent
        for _,r in ipairs(rules) do
            if (r.level or "error")=="error" and not r.test(s,q,i) then return false end
        end
        return true
    end
    local opts=partner(c,s,template)
    local pitches,m,stats=combined.plan_pair(opts,plan)
    if not pitches then return nil,nil,stats end
    local ref=Line.render(s,pitches,c)
    local evaluate=require("reaform.engine.evaluator").evaluate
    opts.reference,opts.candidate=ref,m
    assert(evaluate(combined,opts).data.evaluation.passed)
    local check=Data.copy(c)
    check.fit_combined,check.candidate=nil,ref
    assert(evaluate(cantus,check).data.evaluation.passed)
    return ref,m,stats
end
return cantus
