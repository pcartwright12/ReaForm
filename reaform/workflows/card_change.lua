local Graph=require("reaform.core.composition_graph")
local Data=require("reaform.utils.data")
local C=require("reaform.rulesets.card_catalog")
local Change={}

-- Build the complete next graph without touching the active graph or host.
function Change.preview(original,id,key,source)
    local graph=Data.copy(original)
    local node=Graph.node(graph,id)
    local target=C.by_key[key]
    if not (node and target and node.operation.kind=="generate") then return nil,"Unknown card." end
    local old=node.operation
    local prior=C.by_key[old.ruleset]
    local memory=node.card_settings or {}
    if type(memory)~="table" then return nil,"Invalid saved card settings." end
    local incoming=Graph.inputs(graph,id)
    local saved=memory[key]
    if saved and (type(saved)~="table" or type(saved.edges)~="table" or type(saved.operation)~="table"
        or saved.operation.kind~="generate" or saved.operation.ruleset~=key) then
        return nil,"Invalid saved recipe."
    end
    local restore=saved and saved.edges or {}
    for _,edge in ipairs(restore) do
        if type(edge)~="table" or edge.to~=id then return nil,"Invalid saved input." end
    end
    local keep=#incoming<=target.max and #incoming>=target.min
    -- A motif mapping is positional. Restore the complete saved group together.
    if target.network and #restore>0 then keep=false end
    local edges=keep and incoming or restore
    if source and target.min==1 then
        keep=false
        edges={{id=require("reaform.core.ids").generate("edge"),from=source,to=id,mode="auto"}}
    end
    if #edges<target.min then return nil,"Choose a "..target.inputs[1].name.." source before switching." end
    memory[old.ruleset]={operation=Data.copy(old),edges=Data.copy(incoming)}
    node.card_settings=memory
    node.operation=saved and Data.copy(saved.operation) or target.create()
    for _,field in ipairs({"instrument","track_id","pitch_min","pitch_max","fixed_duration"}) do
        node.operation[field]=old[field]
    end
    if node.label==prior.name then node.label=target.name end
    if not keep then
        for i=#graph.edges,1,-1 do
            if graph.edges[i].to==id and not graph.edges[i].parameter then table.remove(graph.edges,i) end
        end
        for _,e in ipairs(edges) do graph.edges[#graph.edges+1]=Data.copy(e) end
    end
    local valid=Graph.validate(graph)
    if not valid.ok then return nil,valid.errors[1].message end
    local names={}
    for _,edge in ipairs(edges) do
        names[#names+1]=Graph.node(graph,edge.from).label.." ("..edge.mode..")"
    end
    local note=keep and "Keeping compatible inputs." or ("Saving %d input(s) with %s."):format(#incoming,prior.name)
    return graph,note.." New inputs / "..(#names>0 and table.concat(names,", ") or "none")..". Outgoing links stay attached."
end
return Change
