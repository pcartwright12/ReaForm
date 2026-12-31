-- Expectations are written here, never taken from the evaluator.
local R=require("main")
local scores=require("reaform.tests.support.whole_scores")
local function score(rows)
    local m={id="study",events={},duration=0}
    for i,r in ipairs(rows) do
        local v,t,d,p=table.unpack(r)
        m.events[i]={id="n"..i,kind="note",channel=v,start=t,duration=d,pitch=p,velocity=86}
        m.duration=math.max(m.duration,t+d)
    end
    return m
end
local function line(pitches,step,start)
    local rows={}
    for i,p in ipairs(pitches) do
        local t=i==#pitches and start and 7 or (start or 0)+(i-1)*(step or 1)
        rows[i]={0,t,i==#pitches and 1 or start and math.min(step,7-t) or step or 1,p}
    end
    return score(rows)
end
local cf=line{60,62,64,65,67,65,62,60}
local ref=line{60,62,64,62,64,65,64,57,62,60}
local function corpus()
    return {
        {"counterpoint",cf,line{72,71,72,69,71,69,71,72},0,4,72,"FS2-VERT"},
        {"species_2",cf,line({72,67,71,69,72,71,69,72,71,74,69,74,69,71,72},.5),0,3,67,"SS2-VERT"},
        {"species_3",cf,line({72,71,72,67,71,72,71,69,72,71,72,71,69,67,69,72,
            71,69,71,74,69,71,69,74,69,71,69,71,72},.25),0,3,67,"TS2-DIS"},
        {"species_4",line{60,62,64,69,67,65,62,60},line({72,71,72,76,74,72,71,72},1,.5),0,1.5,69,"FO2-SUS"},
        {"species_5",cf,score{{0,.5,.5,72},{0,1,.5,71},{0,1.5,.5,69},
            {0,2,.5,72},{0,2.5,.25,71},{0,2.75,.25,72},{0,3,.5,69},{0,3.5,.5,72},
            {0,4,.5,71},{0,4.5,.5,74},{0,5,.5,69},{0,5.5,1,72},{0,6.5,.5,71},{0,7,1,72}},
            0,6.5,69,"FO2-CAD"},
        {"prolonged",ref,score(scores.reduction),2,2,65,"prolonged.structure",{elaboration="plain"}},
        {"prolonged",ref,score(scores.foreground),2,.5,67,"prolonged.surface",
            {elaboration="neighbor,unfold,suspension,auto,chromatic,auto,auto,auto,auto"}},
        {"harmonize",ref,score(scores.chorale),3,9,62,"chorale.melody",{phrase_ends="4",cadences="half,authentic"}},
        {"combined",line{60,61,63,61,63,65,63,56,61,60},score(scores.paired),0,8.5,47,"combined.cadence",
            {pair="2+2",mode="phrygian",phrygian_cadence=true,cantus_voice=2,moving_voice=1}},
        {"historical",nil,score(scores.ground),0,4,50,"history.design",{cycle="ground"}}
    }
end
local positions={5,7,13,2,13,3,2,10,18,9}
local function run(report)
    for ch,row in ipairs(corpus()) do
        local key,reference,m,v,t,p,rule,c=table.unpack(row,1,8)
        c=c or {}
        c.profile,c.seed,c.reference,c.candidate="salzer_schachter_1989",1,reference,m
        for pass=1,2 do
            if pass==2 then
                local hit=false
                for _,e in ipairs(m.events) do
                    if e.channel==v and e.start==t then assert(e.pitch~=p); e.pitch=p; hit=true end
                end
                assert(hit,ch)
            end
            local result=R.evaluate(key,c)
            assert(result.ok,result.errors[1] and result.errors[1].message)
            local a=result.data.evaluation
            local failures,located={},false
            for _,d in ipairs(a.metadata.diagnostics) do
                if d.id==rule and d.detail.level=="error" then
                    for _,pos in ipairs(d.detail.positions) do if pos==positions[ch] then located=true end end
                end
                if d.detail.level=="error" then failures[#failures+1]=d.id.."@"..table.concat(d.detail.positions,",") end
            end
            assert(pass==1 and a.passed or pass==2 and not a.passed and located,key.." "..table.concat(failures," "))
            if report then print(ch,pass,table.concat(failures," ")) end
        end
    end
    return {name="Whole exercise verdicts and error locations",count=20}
end
return {run=run,corpus=corpus}
