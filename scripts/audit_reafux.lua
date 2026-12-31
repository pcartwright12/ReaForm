-- Run from ReaForm. Read only the sibling catalog, with no host or OS APIs.
local root = (arg[1] or "../ReaFux") .. "/"
local rows, ids, policies = {}, {}, {}
local function refs(list)
    local out = {}
    for _,path in ipairs(list or {}) do
        local file = io.open(root .. path, "r")
        if file then file:close() end
        out[#out+1] = (file and "" or "MISSING ") .. path
    end
    return table.concat(out, ", ")
end
for _,name in ipairs({"cantus","first_species","second_species","third_species","fourth_species","fifth_species","combined_species","chorale"}) do
    local catalog = assert(loadfile(root.."rulesets/textbook/"..name..".lua","t",{ipairs=ipairs, pairs=pairs,table=table}))()
    for _,r in ipairs(catalog.canonicalRules) do
        ids[r.id] = true
        rows[#rows+1] = table.concat({name,r.id,r.status,r.risk,r.source,r.summary,refs(r.implementation_refs),refs(r.test_refs)},"\t")
    end
    for preset,values in pairs(catalog.presetRules) do
        for id,level in pairs(values) do
            policies[preset.."\t"..id.."\t"..level] = true
        end
    end
end
local function keys(t)
    local a = {}
    for k in pairs(t) do a[#a+1]=k end
    table.sort(a)
    return a
end
local function save(name,header,values)
    local f = assert(io.open("docs/reafux-"..name..".tsv","wb"))
    f:write(header,"\n",table.concat(values,"\n"),"\n")
    f:close()
end
save("inventory","catalog\tid\tsource_status\trisk\tsource\tobligation\timplementation\ttests",rows)
save("policy","preset\tswitch\tseverity",keys(policies))
print(#rows,"rows",#keys(ids),"unique IDs",#keys(policies),"policy entries")
