local D=require("reaform.utils.data")
local Groups=require("reaform.workflows.card_groups")
local Graph=require("reaform.core.composition_graph")
return function(app,vm)
    local api,ctx,u=app.api,app.ctx,app.graph_ui
    local function apply(fn)
        app.enqueue(function()
            local state=app.workflow.snapshot()
            local ok,sources=pcall(fn,state.graph,state.sources)
            if not ok then return D.fail("group.change",tostring(sources)) end
            u.fit=true
            return app.presenter.dispatch({{kind="graph",graph=state.graph,sources=sources}})
        end)
    end
    local _,shown=api.ImGui_Checkbox(ctx,"Manage groups",u.groups_open==true)
    u.groups_open=shown
    if not shown then return end
    u.members=u.members or {}
    for _,v in ipairs(vm.graph.nodes) do if Graph.workspace(v)==u.workspace then
        local _,checked=api.ImGui_Checkbox(ctx,v.label.."##member/"..v.id,u.members[v.id]==true)
        u.members[v.id]=checked or nil
    end end
    api.ImGui_SetNextItemWidth(ctx,-1)
    local _,label=api.ImGui_InputText(ctx,"##group_name",u.group_name or "New group")
    u.group_name=label
    if api.ImGui_Button(ctx,"Group checked cards",-1) then
        apply(function(g) Groups.add(g,label,u.members,u.workspace);u.members={} end)
    end
    for _,f in ipairs(vm.graph.groups or {}) do if f.space==u.workspace then
        api.ImGui_TextWrapped(ctx,f.label)
        local inputs,outputs=Groups.boundary(vm.graph,f)
        for _,e in ipairs(inputs) do
            local target=Graph.node(vm.graph,e.to)
            api.ImGui_TextWrapped(ctx,"In / "..target.label.." "..(e.port or e.parameter or "Material"))
            if e.mode=="pinned" then
                api.ImGui_TextWrapped(ctx,"Pinned to "..Graph.node(vm.graph,e.from).label)
            elseif api.ImGui_BeginCombo(ctx,"##route/"..f.id..e.id,Graph.node(vm.graph,e.from).label) then
                for _,candidate in ipairs(vm.graph.nodes) do
                    if not f.members[candidate.id] and candidate.id~=e.from and Graph.workspace(candidate)==u.workspace
                        and api.ImGui_Selectable(ctx,candidate.label.."##route/"..candidate.id,false) then
                        apply(function(g)
                            for _,edge in ipairs(g.edges) do if edge.id==e.id then edge.from=candidate.id end end
                        end)
                    end
                end
                api.ImGui_EndCombo(ctx)
            end
        end
        for _,node in ipairs(vm.graph.nodes) do if outputs[node.id] then
            if api.ImGui_Button(ctx,"Out / "..node.label.."##out/"..f.id..node.id,-1) then
                u.connect_from,u.output=node.id,nil
                app.presenter.select_node(node.id)
            end
        end end
        if api.ImGui_Button(ctx,"Save as template##"..f.id,-1) then apply(function(g,s) Groups.save(g,f,s) end) end
        if api.ImGui_Button(ctx,"Ungroup##"..f.id,-1) then apply(function(g)
            for i,x in ipairs(g.groups) do if x.id==f.id then table.remove(g.groups,i);break end end
            u.bundle=nil
        end) end
    end end
    api.ImGui_TextWrapped(ctx,"Portable group file (.json)")
    api.ImGui_SetNextItemWidth(ctx,-1)
    local _,path=api.ImGui_InputText(ctx,"##group_path",u.group_path or "")
    u.group_path=path
    if api.ImGui_Button(ctx,"Import template",-1) then
        apply(function(g)
            local file=assert(io.open(path,"rb"))
            local data=file:read(16777217);file:close()
            local t=Groups.decode(data)
            g.templates=g.templates or {}
            table.insert(g.templates,t)
        end)
    end
    for i,t in ipairs(vm.graph.templates or {}) do
        if api.ImGui_Button(ctx,"Export "..t.label.." #"..i,-1) then
            app.enqueue(function()
                local ok,err=pcall(function()
                    assert(path:lower():match("%.json$"),"Choose a new .json path")
                    local exists=io.open(path,"rb")
                    if exists then exists:close();error("Choose an unused path") end
                    local data=Groups.encode(t)
                    assert(#data<=16777216,"Group exceeds 16 MiB")
                    local file=assert(io.open(path,"wb"))
                    local written=file:write(data)
                    assert(file:close() and written,"Could not write template")
                end)
                if not ok then return D.fail("group.export",tostring(err)) end
                return require("reaform.utils.result").ok(path)
            end)
        end
        if api.ImGui_Button(ctx,"Insert "..t.label.." #"..i,-1) then apply(function(g) return Groups.insert(g,t,u.workspace) end) end
    end
end
