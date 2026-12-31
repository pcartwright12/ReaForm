local Library=require("reaform.rulesets.library")
local Compile=require("reaform.rulesets.compile")
local Data=require("reaform.utils.data")
local function run()
    local n=0
    for _,item in ipairs(Library) do
        local spec=require(item.module)
        local a=Compile.catalog(spec)
        assert(a.shape and #a.rules==#spec.constraints)
        for i,r in ipairs(a.rules) do
            assert(r.id==spec.constraints[i].id and r.description and r.weight>=0)
        end
        a.rules[1].level="changed"
        assert(Compile.catalog(spec).rules[1].level~="changed")
        n=n+1
    end
    local R=require("main")
    local c={seed=3,rules={["user.ceiling"]={level="error",metric="pitch",operator="<=",value=64},
        step={level="preference",limit=3,weight=4}}}
    local ref=R.generate("cantus",c).data.generated.properties
    for _,e in ipairs(ref.events) do assert(e.pitch<=64) end
    c.candidate=ref
    assert(R.evaluate("cantus",c).data.evaluation.passed)
    c.rules["user.ceiling"].value=59
    assert(not R.evaluate("cantus",c).data.evaluation.passed)
    c.rules.step.limit=-1
    assert(not R.evaluate("cantus",c).ok)
    local row=R.generate("twelve_tone",{seed=1,budget=100000,rules={["user.flat"]={metric="motion",operator=">=",value=0}}})
    assert(row.ok)
    for i,e in ipairs(row.data.generated.properties.events) do assert(e.pitch==59+i) end
    n=n+5
    local S=require("reaform.rulesets.studio")
    local list={}
    local a=S.save(list,"cantus","Small steps",{step={limit=1,weight=2.5}})
    local op={kind="generate",ruleset="cantus",options={seed=4,mode="minor",rules={}}}
    local applied=S.apply(op,a)
    a.rules.step.limit=2
    local b=S.save(list,a.key,a.name,a.rules)
    assert(b.revision==2 and list[2].rules.step.limit==1 and applied.options.rules.step.limit==1)
    assert(not next(op.options.rules) and applied.options.seed==4 and applied.options.mode=="minor")
    assert(Data.equal(S.decode(S.encode(a)),a))
    assert(not pcall(S.decode,'{"format":"reaform.rules","version":8}'))
    assert(not pcall(S.make,"cantus","Bad",{step={limit=-1}}))
    assert(not pcall(S.make,"cantus","Bad",{step={level="off",script="no"}}))
    assert(not pcall(S.make,"cantus","Bad",{["user.bad"]={metric="gap",operator="=",value=2}}))
    assert(not pcall(S.apply,op,S.make("twelve_tone","Serial",{})))
    local tmp=require("reaform.core.ids").generate("studio")..".json"
    S.export(tmp,b)
    local loaded=S.read(tmp)
    local collision=pcall(S.export,tmp,a)
    assert(os.remove(tmp))
    assert(not collision and Data.equal(b,loaded))
    n=n+9
    local donor=S.make("species_2","Borrow",{step={weight=8,limit=5},["SS2-VERT"]={level="info"},
        ["user.floor"]={metric="pitch",operator=">=",value=50}})
    local mix,skip=S.combine("cantus",a.rules,donor,nil,50)
    assert(mix.step.weight==5.25 and mix.step.limit==4 and skip[1]=="SS2-VERT" and mix["user.floor"])
    local selective=S.combine("cantus",a.rules,donor,{step=true})
    assert(selective.step.weight==8 and not selective["user.floor"])
    assert(Data.equal(S.combine("cantus",a.rules,donor,nil,0),a.rules))
    local back=S.make("cantus","Defaults",{})
    assert(not next((S.combine("cantus",a.rules,back,nil,100))))
    assert(S.combine("cantus",a.rules,back,nil,50).step.weight==1.75)
    assert(not pcall(S.combine,"cantus",a.rules,donor,nil,102))
    n=n+6
    local candidate=S.apply(op,b)
    local snapshot=Data.copy(candidate)
    local preview=S.compare(candidate,nil,{})
    for _,take in ipairs(preview) do
        local sum=0
        for _,part in ipairs(take.parts) do sum=sum+part.score end
        assert(math.abs(sum-take.score)<.000001)
    end
    assert(Data.equal(snapshot,candidate) and preview[2].passed)
    n=n+3
    local graph=require("reaform.tests.test_parity_release").graph
    local options={seed=3,rules={["user.ceiling"]={metric="pitch",operator="<=",value=64,level="error"},
        step={limit=3,weight=2}}}
    local base=graph("cantus",{seed=3})
    local edited=graph("cantus",options)
    for _,e in ipairs(edited.events) do assert(e.pitch<=64) end
    assert(Data.equal(base,graph("cantus",{seed=3})))
    local pair={kind="generate",ruleset="counterpoint",options={seed=3,rules={["user.floor"]={
        metric="pitch",operator=">=",value=0,level="error"}}}}
    assert(not pcall(S.compare,pair,nil,{}))
    assert(S.compare(pair,base,{})[2].passed)
    graph(pair.ruleset,pair.options,base)
    n=n+5
    local satb={kind="generate",ruleset="chorale",options={seed=4,rules={
        ["user.spacing"]={metric="gap",operator="<=",value=36,level="error"}}}}
    local harmony=assert(Library.run(satb).data)
    assert(Library.run(satb,nil,harmony).data.evaluation.passed)
    satb.options.rules["user.spacing"].value=0
    assert(not Library.run(satb,nil,harmony).data.evaluation.passed)
    local yes,no=S.compatible("cantus",S.make("chorale","Spacing",satb.options.rules))
    assert(#yes==0 and no[1]=="user.spacing")
    n=n+3
    return {name="Ruleset Studio",count=n}
end
return {run=run}
