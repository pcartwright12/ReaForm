-- Trusted capabilities. Only provider keys and plain recipe data go into a document.
local Library = require("reaform.rulesets.library")
local Data = require("reaform.utils.data")
local Cards = { list = {}, by_key = {} }
local roles = { harmonize = "Soprano", prolonged = "Structural melody", imitation = "Subject" }
local ensembles = { combined=true, chorale=true, harmonize=true, prolonged=true,
    historical=true, imitation=true, harmony_net=true, duet_net=true }
local function register(spec)
    local key = spec.key
    assert(not Cards.by_key[key], "Duplicate generation capability")
    local d = { key=key, name=spec.name, inputs={}, network=not spec.module,
        output={name=ensembles[key] and "Ensemble" or "Melody", type="material"},
        evaluate=spec.module ~= nil, studio=spec.module ~= nil, min=Library.input_count(key), max=Library.input_count(key) }
    if spec.reference then
        d.inputs[1]={name=roles[key] or "Cantus firmus",type="line",required=true}
    elseif d.network then
        d.inputs[1]={name="Motif",type="line",multiple=true,required=false}
        d.max=32
    end
    function d.create()
        local opts = d.network and require("reaform.rulesets.networks").options(key)
            or {seed=spec.seed or 1,profile=spec.study and "salzer_schachter_1989"
                or (spec.reference or key=="cantus") and "textbook_v1" or nil}
        return {kind="generate",ruleset=key,options=Data.copy(opts)}
    end
    Cards.list[#Cards.list+1], Cards.by_key[key] = d,d
end
for _, group in ipairs({Library, Library.networks}) do
    for _,spec in ipairs(group) do register(spec) end
end
function Cards.check_line(material,role)
    if not material then return Data.fail("card.source","Choose a ready source for "..role.name..".") end
    local finish,count=0,0
    for _,event in ipairs(material.events or {}) do
        if event.kind=="midi" then
            local ok=pcall(require("reaform.rulesets.contour").extract,material)
            if ok then return {ok=true} end
            break
        elseif event.kind=="note" then
            if event.start<finish-1e-7 then return Data.fail("card.line",role.name.." needs one line. Remove overlapping notes.") end
            count,finish=count+1,event.start+event.duration
        end
    end
    if count==0 then return Data.fail("card.empty","Choose a sounding line for "..role.name..".") end
    return {ok=true}
end
return Cards
