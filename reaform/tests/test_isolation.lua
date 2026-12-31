-- Loaded first, before the application and any of its packages.
local function check()
    local Search=require("reaform.engine.rule_search")
    local Generate=require("reaform.engine.generator").generate
    local Evaluate=require("reaform.engine.evaluator").evaluate
    local Graph=require("reaform.core.composition_graph")
    local Engine=require("reaform.engine.relational_engine")
    local P=require("reaform.core.persistence")
    local Data=require("reaform.utils.data")
    local function valid(_,q,i) return q[i]==i end
    local spec={id="test.counter",name="Count",path="test.counter",rules={{id="ordinal",description="Count",test=valid}},
        prepare=function() return {n=3} end,domain=function() return {1,2,3} end,
        read=function(_,m) return m.values end,
        render=function(_,q) return {id="x",events={},duration=3,values=q} end}
    assert(not pcall(Search.compile,spec))
    spec.domain_name="test"
    local specs={count=Search.compile(spec),row=require("reaform.rulesets.serialism.twelve_tone")}
    local provider={input_count=function(k) if specs[k] then return 0 end end,
        valid_options=function(c) return type(c.seed)=="number" end,
        run=function(op)
            local r=Generate(specs[op.ruleset],op.options)
            assert(r.ok)
            return require("reaform.core.material").validate(r.data.generated.properties)
        end}
    for k,s in pairs(specs) do
        local op={kind="generate",ruleset=k,options={seed=17}}
        local graph={nodes={{id="x",phase="development",label="Test",operation=op}},edges={}}
        local state={graph=graph,statuses={},outputs={},generated={},manual={},provenance={}}
        assert(not Graph.validate(graph).ok)
        local m=provider.run(op).data
        assert(Evaluate(s,{candidate=m}).data.evaluation.passed)
        local r=Engine.evaluate(P.decode_value(P.encode_value(state).data).data,{"x"},{generators=provider})
        assert(r.ok and Data.equal(r.data.state.outputs.x.events,m.events))
        local saved=P.decode_value(P.encode_value(r.data.state).data).data
        local expected=Data.copy(m)
        expected.id="x"
        assert(Data.equal(saved.outputs.x,expected) and Evaluate(s,{candidate=saved.outputs.x}).data.evaluation.passed)
        assert(Data.equal(m,provider.run(op).data))
        local limited=Generate(s,{budget=1})
        assert(not limited.ok and limited.errors[1].details.reason:find("budget"))
    end
end
local function block(name)
    assert(not name:find("counterpoint",1,true) and name~="reaform.rulesets.library","Forbidden import "..name)
end
for name in pairs(package.loaded) do block(name) end
table.insert(package.searchers,1,block)
local ok,err=pcall(check)
table.remove(package.searchers,1)
assert(ok,err)
return {run=function() return {name="Engine isolation",count=13} end}
