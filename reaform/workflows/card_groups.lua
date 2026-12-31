local D=require("reaform.utils.data")
local G=require("reaform.core.composition_graph")
local Id=require("reaform.core.ids").generate
local Groups={}
function Groups.boundary(graph,group)
    local inputs,outputs={},{}
    local internal={}
    for _,e in ipairs(graph.edges) do
        if group.members[e.from] and group.members[e.to] then internal[e.from]=true
        elseif group.members[e.from] then outputs[e.from]=true
        elseif group.members[e.to] then inputs[#inputs+1]=e end
    end
    for id in pairs(group.members) do if not internal[id] then outputs[id]=true end end
    return inputs,outputs
end
function Groups.add(graph,label,members,space)
    assert(label:match("%S") and not label:find("[#%c]"),"Choose a group name")
    local group={id=Id("group"),label=label,members={},space=space}
    local n=0
    for _,node in ipairs(graph.nodes) do
        if members[node.id] and G.workspace(node)==space then group.members[node.id]=true;n=n+1 end
    end
    assert(n>=2,"Select at least two cards")
    graph.groups=graph.groups or {}
    for _,old in ipairs(graph.groups) do
        local inside,other=0,0
        for id in pairs(old.members) do
            if group.members[id] then inside=inside+1 else other=other+1 end
        end
        assert(inside==0 or (inside==n and other>0) or (inside<n and other==0),"Nested groups must be disjoint or wholly contained")
    end
    group.size=n
    table.insert(graph.groups,group)
    return group
end
function Groups.project(scene,graph,space,open)
    local map,proxy={},{}
    local active
    for _,group in ipairs(graph.groups or {}) do if group.id==open and group.space==space then active=group end end
    local sorted={}
    for _,group in ipairs(graph.groups or {}) do
        if group.space==space and (not active or group.size<active.size) then sorted[#sorted+1]=group end
    end
    table.sort(sorted,function(a,b) return a.size>b.size end)
    for _,group in ipairs(sorted) do
        local _,outputs=Groups.boundary(graph,group)
        local anchor
        for _,c in ipairs(scene.nodes) do
            if group.members[c.id] and not map[c.id] and (not active or active.members[c.id]) then
                anchor=c.id
                if outputs[c.id] then break end
            end
        end
        if anchor then
            proxy[anchor]=group
            for id in pairs(group.members) do map[id]=anchor end
        end
    end
    local nodes,edges,by={},{},{}
    for _,c in ipairs(scene.nodes) do
        if (not active or active.members[c.id]) and (not map[c.id] or map[c.id]==c.id) then
            local f=proxy[c.id]
            if f then
                c.kind,c.label,c.bundle,c.color,c.ports="bundle",f.label,f.id,"group",nil
                c.status,c.preview,c.expandable,c.summary="idle",nil,true,f.size.." cards"
            end
            nodes[#nodes+1]=c;by[c.id]=c
        end
    end
    for _,e in ipairs(scene.edges) do
        local from,to=map[e.from] or e.from,map[e.to] or e.to
        if from~=to and by[from] and by[to] then
            local wire=D.copy(e)
            wire.from,wire.to=from,to
            if proxy[to] then wire.port=nil end
            edges[#edges+1]=wire
        end
    end
    scene.nodes,scene.edges,scene.by_id=nodes,edges,by
    if active then scene.scope_id=active.id end
    return scene
end
function Groups.save(graph,f,sources)
    local saved={nodes={},edges={},sources={},label=f.label}
    for _,node in ipairs(graph.nodes) do if f.members[node.id] then
        assert(not node.canvas_role and node.operation.kind~="action" and node.operation.kind~="reference"
            and node.operation.kind~="definition","Use ordinary cards for a reusable group")
        local copy=D.copy(node)
        copy.card_settings=nil
        table.insert(saved.nodes,copy)
        if sources[node.id] then saved.sources[node.id]=D.copy(sources[node.id]) end
    end end
    for _,e in ipairs(graph.edges) do if f.members[e.to] then table.insert(saved.edges,D.copy(e)) end end
    graph.templates=graph.templates or {}
    table.insert(graph.templates,saved)
end
function Groups.insert(graph,saved,space)
    local keys,members,sources={},{},{}
    for _,v in ipairs(saved.nodes) do
        assert(v.operation.kind~="action" and not v.canvas_role and v.operation.kind~="reference" and v.operation.kind~="definition",
            "This template contains a project-specific card")
        keys[v.id]=Id("stage")
    end
    for _,v in ipairs(saved.nodes) do
        local node=D.copy(v)
        node.id,node.workspace,node.graph_scope=keys[v.id],space,keys[v.graph_scope]
        members[node.id]=true
        if saved.sources[v.id] then
            sources[node.id]=D.copy(saved.sources[v.id])
            sources[node.id].id=node.id
        end
        table.insert(graph.nodes,node)
    end
    for _,v in ipairs(saved.edges) do
        local edge=D.copy(v)
        assert(not (keys[v.from] and v.mode=="pinned"),"An internal historical pin cannot be transferred to a new node")
        edge.id,edge.from,edge.to=Id("edge"),keys[v.from] or v.from,keys[v.to]
        table.insert(graph.edges,edge)
    end
    Groups.add(graph,saved.label,members,space)
    return sources
end
local function portable(t)
    local ids={}
    for _,node in ipairs(t.nodes) do ids[node.id]=true end
    for _,e in ipairs(t.edges) do
        assert(ids[e.from] and ids[e.to] and e.mode~="pinned","Include all input cards and release historical pins for a portable group")
    end
    local test={nodes={},edges={}}
    local sources=Groups.insert(test,t,"Composition")
    local result=G.validate(test)
    assert(result.ok,"Invalid group graph")
    for _,node in ipairs(test.nodes) do
        if node.operation.kind=="source" then assert(require("reaform.core.material").validate(sources[node.id]).ok,"Invalid source") end
    end
end
function Groups.encode(template)
    portable(template)
    return assert(require("reaform.core.persistence").encode_value({format="reaform.group.1",template=template}).data)
end
function Groups.decode(data)
    assert(type(data)=="string" and #data<=16777216,"Group files must be at most 16 MiB")
    local file=assert(require("reaform.core.persistence").decode_value(data).data,"Invalid group JSON")
    assert(file.format=="reaform.group.1","Expected a ReaForm group")
    portable(file.template)
    return file.template
end
return Groups
