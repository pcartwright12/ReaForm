local Options=require("reaform.core.transform_options")
local Graph=require("reaform.core.composition_graph")
local Ids=require("reaform.core.ids")
local D=require("reaform.utils.data")

local function save(app,id,options,from)
    local graph=app.workflow.snapshot().graph
    local node=Graph.node(graph,id)
    if not node then return D.fail("transform.missing","Select a transformation first.") end
    local existing
    for i,e in ipairs(graph.edges) do
        if e.to==id and e.morph then existing=i;break end
    end
    local current=existing and graph.edges[existing].from
    node.operation.mechanisms=options
    if current==from then
        return app.presenter.dispatch({{kind="configure",node_id=id,operation=node.operation}},{require_ready=id})
    end
    if existing then table.remove(graph.edges,existing) end
    if from then
        graph.edges[#graph.edges+1]={id=Ids.generate("edge"),from=from,to=id,mode="auto",morph=true}
    end
    return app.presenter.dispatch({{kind="graph",graph=graph}},{require_ready=id})
end

return function(app,vm,node,provider,prefix,field,check,muted,button)
    local op=node.operation
    if not Options.supports(op,provider) then return end
    local api,ctx,ui=app.api,app.ctx,app.graph_ui
    local opened=ui.mechanism_node==node.id
    local label=opened and "Hide transform controls" or op.mechanisms and "Transform controls (active)" or "Transform controls"
    button(app,label,function() ui.mechanism_node=not opened and node.id or nil end,-1)
    if not opened then return end
    local key=prefix.."mechanisms/"
    local o=Options.normalize(op.mechanisms)
    local function edit(name,title,kind)
        o[name]=field(app,key..name,title,o[name],kind or "number")
    end
    local function choose(name,title,current,entries)
        local id=key..name
        local value=app.drafts[id] or current
        local label=value
        for _,item in ipairs(entries) do
            if type(item)=="table" and item.key==value then label=item.label end
        end
        muted(app,title)
        api.ImGui_SetNextItemWidth(ctx,-1)
        if api.ImGui_BeginCombo(ctx,"##"..id,label) then
            for _,item in ipairs(entries) do
                local v=type(item)=="table" and item.key or item
                local text=type(item)=="table" and item.label.."##"..v or item
                if api.ImGui_Selectable(ctx,text,v==value) then value=v;app.drafts[id]=v end
            end
            api.ImGui_EndCombo(ctx)
        end
        return value
    end
    local function section(id,label,active)
        return check(app,key..id,label,active)
    end
    local function reset(names)
        for name in names:gmatch("%S+") do o[name]=Options.defaults[name] end
    end
    muted(app,"Apply the technique settings first. These controls affect its result.")
    edit("strength","Strength (%)")
    edit("probability","Probability per note (%)")
    edit("seed","Probability seed","integer")
    edit("iterations","Iterations (1–32)","integer")
    if section("selection","Select notes",o.low>0 or o.high<127 or o.minimum>0 or o.maximum<127 or o.first>0 or o.last>0 or o.voice~="" or o.channel>0) then
        edit("low","Lowest MIDI pitch","integer")
        edit("high","Highest MIDI pitch","integer")
        edit("minimum","Minimum velocity","integer")
        edit("maximum","Maximum velocity","integer")
        edit("first","From beat (zero-based)")
        edit("last","Before beat (0 for no limit)")
        edit("channel","MIDI channel (0 for all)","integer")
        edit("voice","Voice ID (blank for all)","text")
    else reset("low high minimum maximum first last channel voice") end
    if section("conditions","Apply conditionally",o.condition~="Always" or o.threshold>0) then
        o.condition=choose("condition","Musical condition",o.condition,Options.conditions)
        edit("threshold","Minimum notes in passage","integer")
        if o.condition:find("beats") then
            edit("pulse","Pulse length in quarter notes")
            edit("meter","Pulses per bar","integer")
            muted(app,"Strong means the first pulse of each bar. Weak means the other pulses.")
        end
    else reset("condition threshold pulse meter") end
    local preserving=false
    for _,name in ipairs(Options.preserve) do if o["keep_"..name] then preserving=true end end
    if section("preserve","Preserve properties",preserving) then
        local titles={"Pitch","Onsets","Note lengths","Velocity","MIDI channel","Note count","Other MIDI messages"}
        for i,name in ipairs(Options.preserve) do
            local k="keep_"..name
            o[k]=check(app,key..k,titles[i],o[k]) or nil
        end
    else for _,name in ipairs(Options.preserve) do o["keep_"..name]=nil end end
    local current="None"
    for _,e in ipairs(vm.graph.edges) do if e.to==node.id and e.morph then current=e.from end end
    local choices={"None"}
    local downstream=Graph.affected(vm.graph,{node.id},false)
    for _,v in ipairs(vm.graph.nodes) do
        if not downstream[v.id] and Graph.workspace(v)==Graph.workspace(node) and Options.supports(v.operation,provider) then
            choices[#choices+1]={key=v.id,label=v.label}
        end
    end
    local target=choose("branch","Morph toward another transform",current,choices)
    if target~="None" then
        edit("morph","Initial target mix (%)")
        edit("morph_end","Final target mix (%)")
    else reset("morph morph_end") end
    local ramp=section("ramp","Vary over time",o.strength_end~=nil or o.probability_end~=nil or o.parameter~=nil)
    if ramp then
        o.strength_end=o.strength_end or o.strength
        o.probability_end=o.probability_end or o.probability
        edit("strength_end","Final strength (%)")
        edit("probability_end","Final probability (%)")
        local params=Options.parameters(op,provider)
        if #params>0 then
            table.insert(params,1,"None")
            local param=choose("parameter","Technique parameter",o.parameter or "None",params)
            if param=="None" then reset("parameter target")
            else
                local value=(op.settings or op.options or op)[param]
                if param~=o.parameter then o.target=value or 0 end
                o.parameter=param
                local kind="number"
                for _,p in ipairs(params) do if type(p)=="table" and p.key==param and p.integer then kind="integer" end end
                o.target=field(app,key.."target/"..param,"End value",o.target,kind)
                muted(app,"Ramps from the current value to the end value in up to 16 steps.")
            end
        end
    else reset("strength_end probability_end parameter target") end
    if ramp or target~="None" then
        edit("start","Ramp start beat")
        edit("finish","Ramp end beat (0 for clip end)")
        o.curve=choose("curve","Curve",o.curve,Options.curves)
    else reset("start finish curve") end
    button(app,"Apply transform controls",function()
        app.enqueue(function() return save(app,node.id,o,target~="None" and target or nil) end)
    end,-1)
    if op.mechanisms then
        button(app,"Remove transform controls",function()
            app.enqueue(function() return save(app,node.id,nil,nil) end)
        end,-1)
    end
    api.ImGui_Separator(ctx)
end
