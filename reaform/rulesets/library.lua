-- Only known modules may be loaded from document recipes.
local Library={
    {key="twelve_tone",name="Twelve-tone row",module="reaform.rulesets.serialism.twelve_tone",chromatic=true},
    {key="cantus",name="Cantus firmus",module="reaform.rulesets.counterpoint.cantus",seed=3},
    {key="counterpoint",name="First species",module="reaform.rulesets.counterpoint.species_1",reference=true},
    {key="species_2",name="Second species",module="reaform.rulesets.counterpoint.species_2",reference=true},
    {key="species_3",name="Third species",module="reaform.rulesets.counterpoint.species_3",reference=true},
    {key="species_4",name="Fourth species",module="reaform.rulesets.counterpoint.species_4",reference=true},
    {key="species_5",name="Fifth species",module="reaform.rulesets.counterpoint.species_5",reference=true},
    {key="species_31",name="Three against one",module="reaform.rulesets.counterpoint.species_31",reference=true},
    {key="combined",name="Combined species",module="reaform.rulesets.counterpoint.combined",reference=true},
    {key="chorale",name="SATB chorale",module="reaform.rulesets.chorale"},
    {key="harmonize",name="Harmonize soprano",module="reaform.rulesets.counterpoint.harmonize",reference=true,study=true},
    {key="prolonged",name="Prolonged counterpoint",module="reaform.rulesets.counterpoint.prolonged",reference=true,study=true},
    {key="historical",name="Historical voice leading",module="reaform.rulesets.counterpoint.historical",study=true},
    {key="imitation",name="Imitative counterpoint",module="reaform.rulesets.counterpoint.imitation",reference=true,study=true},
}
Library.networks={{key="harmony_net",name="Harmony network"},{key="duet_net",name="Structural duet"}}
function Library.check_input(key,material)
    local d=Library.describe(key)
    if not d or not d.inputs[1] then return require("reaform.utils.data").fail("card.inputs","This recipe takes no input.") end
    return require("reaform.rulesets.card_catalog").check_line(material,d.inputs[1])
end
function Library.describe(key)
    return require("reaform.rulesets.card_catalog").by_key[key]
end
function Library.get(key)
    for _,item in ipairs(Library.networks) do if item.key==key then return item end end
    for _,item in ipairs(Library) do if item.key==key then return item end end
end
function Library.input_count(key)
    local spec=Library.get(key)
    if spec then return spec.reference and 1 or 0 end
end
function Library.accepts_inputs(key,count)
    return (key=="harmony_net" or key=="duet_net") and count<=32
end
function Library.valid_options(opts,key)
    if type(opts)~="table" or not math.tointeger(opts.seed) then return false end
    if key=="harmony_net" or key=="duet_net" then
        local ok=pcall(require("reaform.core.network").validate,opts.network,require("reaform.rulesets.networks")[key])
        return ok and (opts.plan==nil or type(opts.plan)=="table" and type(opts.plan.parts)=="table"
            and type(opts.plan.sections)=="table" and #opts.plan.parts==4 and #opts.plan.sections>=1)
    end
    if opts.cycle~=nil and type(opts.cycle)~="string" then return false end
    if opts.regions~=nil and type(opts.regions)~="string" then return false end
    if opts.pair_rhythm~=nil and type(opts.pair_rhythm)~="string" then return false end
    if opts.phrygian_cadence~=nil and type(opts.phrygian_cadence)~="boolean" then return false end
    if opts.joint_pair~=nil and type(opts.joint_pair)~="boolean" then return false end
    if opts.delays~=nil and type(opts.delays)~="string" then return false end
    if opts.continuation~=nil and (type(opts.continuation)~="number" or not math.tointeger(opts.continuation)) then return false end
    if opts.interaction~=nil and type(opts.interaction)~="boolean" then return false end
    if opts.profile~=nil and opts.profile~="textbook_v1" and opts.profile~="salzer_schachter_1989" then return false end
    for _,key in ipairs({"length","tonic","low","high","partner_low","partner_high","texture","ratio","cantus_voice","moving_voice","figure_bar","figure_beat","break_bar","second_break","cross_bar","second_cross","entry_delay","subject_notes","answer_bars","example"}) do
        if opts[key]~=nil and (type(opts[key])~="number" or not math.tointeger(opts[key])) then return false end
    end
    for _,field in ipairs({"entries","answer","timing","elaboration","phrase_ends","pivots","applied","sustain","cadences","figuration"}) do
        if opts[field]~=nil and type(opts[field])~="string" then return false end
    end
    if opts.example and (opts.example<1 or opts.example>20) then return false end
    if opts.figure_beat~=nil and opts.figure_beat~=1 and opts.figure_beat~=3 then return false end
    if opts.pair~=nil and not ({["2+2"]=true,["2+3"]=true,["2+4"]=true,["3+4"]=true,["5+5"]=true})[opts.pair] then return false end
    if opts.imitate~=nil and type(opts.imitate)~="boolean" then return false end
    if opts.mode~=nil and type(opts.mode)~="string" then return false end
    if opts.tonic_name~=nil and type(opts.tonic_name)~="string" then return false end
    if opts.figure~=nil and type(opts.figure)~="string" then return false end
    if opts.rhythm~=nil and type(opts.rhythm)~="string" then return false end
    if opts.decorate_cadence~=nil and type(opts.decorate_cadence)~="boolean" then return false end
    if opts.fit_combined~=nil and type(opts.fit_combined)~="boolean" then return false end
    if opts.below~=nil and type(opts.below)~="boolean" then return false end
    if opts.fit_fourth~=nil and opts.fit_fourth~="above" and opts.fit_fourth~="below" then return false end
    if opts.ascending~=nil and type(opts.ascending)~="boolean" then return false end
    if opts.pickup~=nil and type(opts.pickup)~="boolean" then return false end
    if opts.neighbors~=nil and type(opts.neighbors)~="boolean" then return false end
    if opts.allow_ties~=nil and type(opts.allow_ties)~="boolean" then return false end
    if opts.rules~=nil and type(opts.rules)~="table" then return false end
    for id,policy in pairs(opts.rules or {}) do
        if type(id)~="string" or type(policy)~="table" then return false end
        if policy.limit~=nil and type(policy.limit)~="number" then return false end
        if id:sub(1,5)=="user." and (type(policy.metric)~="string" or type(policy.operator)~="string"
            or type(policy.value)~="number") then return false end
        if policy.level~=nil and type(policy.level)~="string" then return false end
        if policy.weight~=nil and type(policy.weight)~="number" then return false end
    end
    return true
end
function Library.run(op,reference,candidate,inputs)
    local spec=Library.get(op.ruleset)
    if spec and spec.reference and op.await_input and not reference then
        local role=require("reaform.rulesets.card_catalog").by_key[spec.key].inputs[1]
        return require("reaform.utils.data").fail("card.input","Connect a "..role.name.." line to generate.")
    end
    if spec and not spec.module then return require("reaform.rulesets.networks").run(spec.key,op.options,inputs) end
    local input=require("reaform.utils.data").copy(op.options or {})
    input.reference,input.candidate=reference,candidate
    local rules=require(spec.module)
    if candidate then return require("reaform.rulesets.compile").evaluate(rules,input) end
    local result=require("reaform.engine.generator").generate(rules,input)
    if result.ok then return require("reaform.core.material").validate(result.data.generated.properties) end
    local err=result.errors[1]
    if err.details and err.details.reason then err.message=tostring(err.details.reason):gsub("^.-:%d+: ","") end
    if err.message~="No solution for these inputs and constraints" then return result end
    if spec.key=="species_4" then
        err.message=err.message..". Check the 2–1 close, try the opposite placement or use Plan for fourth species on a new cantus."
    elseif spec.key=="combined" then
        err.message=err.message..". Change voice ranks or texture, or use Plan for three voices on a new cantus."
    elseif spec.reference then
        err.message=err.message..". Try the other side of the reference, change the melody, or adjust a rule."
    end
    return result
end
function Library.evaluate_card(op,inputs)
    local D=require("reaform.utils.data")
    local d=Library.describe(op.ruleset)
    local candidate,reference
    for _,input in ipairs(inputs) do
        if input.port=="Candidate" then candidate=input.material else reference=input.material end
    end
    if not candidate then return D.fail("evaluate.input","Connect the material to evaluate.") end
    if d.min>0 and not reference then return D.fail("evaluate.reference","Connect "..d.inputs[1].name..".") end
    local ok,result=pcall(Library.run,op,reference,candidate)
    if not ok then return D.fail("evaluate.invalid",tostring(result)) end
    if not result.ok then return result end
    local report=result.data.evaluation
    local summary={passed=report.passed,score=report.score,findings={}}
    for _,entry in ipairs(report.metadata.diagnostics or {}) do
        summary.findings[#summary.findings+1]=entry.id.." / "..entry.detail.description
    end
    return require("reaform.utils.result").ok(D.copy(candidate)),summary
end
Library.controls=require("reaform.rulesets.card_controls")
Library.processes=require("reaform.rulesets.processes")
Library.ports=require("reaform.rulesets.card_ports")
return Library
