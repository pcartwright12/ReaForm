-- Optional, offline comparison with a local ReaFux checkout.
package.path=package.path..";../ReaFux/?.lua;../ReaFux/?/init.lua"
local R=require("main")
local Line=require("reaform.rulesets.line")
local Scale=require("src.core.scale").new(0,"major")
local C=require("src.core.constants")
local Note=require("src.core.note")
local CV=require("src.cantus.cantus_validator")
local Gen=require("src.cantus.cantus_generator")
local Rules=require("src.species.species_rules")
local First=require("src.species.first_species")
local function to_material(notes)
    local pitches={}
    for i,n in ipairs(notes) do pitches[i]=n.pitch end
    return Line.render(Line.state({},#notes,1),pitches,{})
end
local function to_notes(m)
    local pitches,ties={},{}
    for _,n in ipairs(m.events) do
        for slot=1,n.duration do
            pitches[#pitches+1]=n.pitch
            ties[#pitches]=slot>1
        end
    end
    local notes=Note.fromPitchArray(pitches,3840)
    for i,n in ipairs(notes) do n.tied=ties[i] end
    return notes
end
local function check_legacy(findings)
    for _,f in ipairs(findings) do
        if f.severity==C.SEVERITY.ERROR then return (f.canonicalRuleId or f.ruleId or "error").." "..(f.message or "") end
    end
    return "pass"
end
local function check_new(name,c)
    local e=R.evaluate(name,c)
    if not e.ok then return e.errors[1].message end
    return table.concat(e.data.evaluation.failed_rule_ids,","):gsub("^$","pass")
end
print("seed","legacy CF in ReaForm","legacy CP in ReaForm","new CF in ReaFux","new CP in ReaFux")
for seed=1,tonumber(arg[1]) or 8 do
    math.randomseed(seed)
    local cf=Gen.generate(Scale,{length=10,startPitch=60})
    local cp=cf and First.generateTwoPart(cf,{cpAbove=true,scale=Scale})
    if arg[2]=="capture" and cp then
        for _,note in ipairs(cp) do assert(not note.tied,"Capture needs explicit tie conversion") end
        local function pitches(notes)
            local a={}
            for _,n in ipairs(notes) do a[#a+1]=n.pitch end
            return table.concat(a,",")
        end
        print("fixture",seed,pitches(cf),pitches(cp),check_legacy(Rules.validateFirstSpecies(cf,cp,true,{scale=Scale})))
    end
    local ref=R.generate("cantus",{seed=seed}).data.generated.properties
    local out=R.generate("counterpoint",{seed=seed,reference=ref})
    print(seed,cf and check_new("cantus",{candidate=to_material(cf)}) or "unavailable",
        cp and check_new("counterpoint",{candidate=to_material(cp),reference=to_material(cf)}) or "unavailable",
        check_legacy(CV.validate(to_notes(ref),Scale,{maxLeap=8})),
        out.ok and check_legacy(Rules.validateFirstSpecies(to_notes(ref),to_notes(out.data.generated.properties),true,{scale=Scale})) or "unavailable")
end
