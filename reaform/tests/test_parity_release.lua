local R=require("main")
local Library=require("reaform.rulesets.library")
local Engine=require("reaform.engine.relational_engine")
local Data=require("reaform.utils.data")
local Persistence=require("reaform.core.persistence")
local cases=require("reaform.tests.support.parity_cases")
local function reload(x)
    return assert(Persistence.decode_value(assert(Persistence.encode_value(x).data)).data)
end
local function holdout()
    local n=0
    for _,row in ipairs(require("reaform.tests.support.held_out")) do
        local ch,key,rule,pos,notes=table.unpack(row)
        local _,c=cases.make("hold",ch,key,"grid",false)
        for _,change in ipairs(notes) do
            local changed=false
            for _,e in ipairs(c.candidate.events) do
                if e.start==change[1] and e.channel==change[2]-1 then e.pitch=change[3]; changed=true end
            end
            assert(changed)
        end
        c.seed,c.profile=1,"textbook_v1"
        local op={kind="generate",ruleset=key,options={seed=1,profile=c.profile,texture=c.texture,ratio=c.ratio}}
        local api=R.evaluate(key,c)
        local saved=reload({op=op,reference=c.reference,candidate=c.candidate})
        local reviewed=Library.run(saved.op,saved.reference,saved.candidate)
        assert(api.ok and reviewed.ok,"review "..ch)
        local a,b=api.data.evaluation,reviewed.data.evaluation
        assert(a.passed==b.passed and a.score==b.score and Data.equal(a.metadata.diagnostics,b.metadata.diagnostics),"findings "..ch)
        local found=false
        for _,f in ipairs(api.data.evaluation.metadata.diagnostics) do
            if f.id==rule then for j,i in ipairs(f.detail.positions) do
                if i==pos and f.detail.level=="error" and f.detail.locations[j].bar==math.floor(notes[#notes][1])+1 then found=true end
            end end
        end
        assert(found,"held-out chapter "..ch.." "..rule)
        n=n+1
    end
    return n
end
local function graph(key,c,reference)
    local op={kind="generate",ruleset=key,options=c}
    local g={nodes={{id="line",label="Study",phase="development",operation=op}},edges={}}
    local state={graph=g,sources={},outputs={},statuses={},manual={},generated={},provenance={}}
    local roots={"line"}
    if reference then
        state.sources.cf=reference
        g.nodes[2]={id="cf",label="Reference",phase="materials",operation={kind="source"}}
        g.edges[1]={id="e",from="cf",to="line",mode="auto"}
        roots={"cf"}
    end
    local result=Engine.evaluate(state,roots)
    assert(result.ok,result.errors[1] and result.errors[1].message)
    local output=assert(result.data.state.outputs.line,key)
    local saved=reload(result.data.state)
    local replay=Engine.evaluate(saved,roots)
    assert(replay.ok and Data.equal(output,replay.data.state.outputs.line))
    local direct=Data.copy(c)
    direct.reference=reference
    local m=assert(R.generate(key,direct).data.generated.properties)
    m.id="line"
    assert(Data.equal(output,m) and Library.run(op,reference,output).data.evaluation.passed)
    return output
end
local function run(checkpoint)
    local count=holdout()
    for cf=1,3 do for mv=1,3 do if cf~=mv then
        for kind=1,6 do
            local c={seed=1,profile="textbook_v1",cantus_voice=cf,moving_voice=mv}
            if kind<=4 then c.ratio=kind else c.texture=kind-1 end
            local plan=Data.copy(c)
            plan.fit_combined,plan.partner_low,plan.partner_high=true,31,89
            local ref=graph("cantus",plan)
            c.low,c.high=31,89
            graph("combined",c,ref)
            count=count+1
            if checkpoint then checkpoint(cf,mv,kind) end
        end
    end end end
    for _,below in ipairs({true,false}) do
        local ref=graph("cantus",{seed=1,profile="textbook_v1",fit_fourth=below and "below" or "above"})
        graph("species_4",{seed=1,profile="textbook_v1",below=below},ref)
        count=count+1
    end
    return {name="Held-out and graph replay",count=count}
end
return {run=run,holdout=holdout,graph=graph}
