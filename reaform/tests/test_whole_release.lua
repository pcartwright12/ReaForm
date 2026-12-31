-- Separate challenge edits frozen after development, before release checks.
local R=require("main")
local save=require("reaform.core.persistence")
local library=require("reaform.rulesets.library")
local cases={
    {0,2,69,"FS2-VERT",3}, -- fourth above E
    {0,4,72,"SS2-VERT",9}, -- accented fourth
    {0,2,65,"TS2-DIS",9}, -- accented second
    {0,5.5,71,"FO2-SUS",6}, -- tritone over F
    {0,3,66,"mode",7},
    {2,9,62,"prolonged.structure",10},
    {2,1.5,65,"prolonged.surface",5},
    {3,2,65,"chorale.melody",3},
    {1,2,65,"combined.reference",5},
    {0,8,50,"history.design",17}
}
local function run()
    for j,row in ipairs(require("reaform.tests.test_whole").corpus()) do
        local key,ref,m=row[1],row[2],row[3]
        local v,t,p,id,pos=table.unpack(cases[j])
        local opts=row[8] or {}
        opts.profile,opts.seed="salzer_schachter_1989",1
        local hit=false
        for _,e in ipairs(m.events) do
            if e.channel==v and e.start==t then assert(e.pitch~=p); e.pitch=p; hit=true end
        end
        assert(hit,j)
        local data={op={kind="generate",ruleset=key,options=opts},ref=ref,m=m}
        local saved=assert(save.decode_value(assert(save.encode_value(data).data)).data)
        local b=library.run(saved.op,saved.ref,saved.m).data.evaluation
        opts.reference,opts.candidate=ref,m
        local a=R.evaluate(key,opts).data.evaluation
        assert(not a.passed and not b.passed and require("reaform.utils.data").equal(a.metadata.diagnostics,b.metadata.diagnostics),key)
        local found=false
        for _,r in ipairs(a.metadata.diagnostics) do
            if r.id==id and r.detail.level=="error" then
                for _,i in ipairs(r.detail.positions) do if i==pos then found=true end end
            end
        end
        assert(found,key.." "..id.." "..pos.." "..table.concat(a.failed_rule_ids,","))
    end
    return {name="Whole exercise challenge edits and saved review",count=#cases}
end
return {run=run}
