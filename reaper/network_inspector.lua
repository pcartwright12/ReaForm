local I={}
function I.link(api,ctx,e,p)
    local d=p.links[e.kind]
    api.ImGui_TextWrapped(ctx,e.id.." / "..e.kind.." / "..d.mode)
    api.ImGui_TextWrapped(ctx,e.from.."."..d.from[1].." -> "..e.to.."."..d.to[1])
    local _,enabled=api.ImGui_Checkbox(ctx,"Enabled##"..e.id,e.enabled)
    e.enabled=enabled
    if d.mode=="preference" then
        local _,w=api.ImGui_SliderInt(ctx,"Weight##"..e.id,e.weight,0,100)
        e.weight=w
    end
end
local R=require("reaform.rulesets.networks")
local N=require("reaform.core.network")
local D=require("reaform.utils.data")
local function sorted(t)
    local a={}
    for k in pairs(t) do a[#a+1]=k end
    table.sort(a)
    return a
end
function I.draw(app,node,prefix,incoming)
    local api,ctx=app.api,app.ctx
    local key=node.operation.ruleset
    local id=prefix.."network"
    local d=app.drafts[id] or {o=D.copy(node.operation.options),text={},name=""}
    app.drafts[id]=d
    local o,p=d.o,R[key]
    local net=o.network
    local function text(s) api.ImGui_TextWrapped(ctx,tostring(s)) end
    local function button(s,f)
        if api.ImGui_Button(ctx,s,-1) then
            d.message=nil
            local ok,err=pcall(f)
            if not ok then d.message=tostring(err) end
        end
    end
    local function pick(label,x,list)
        if api.ImGui_BeginCombo(ctx,label,tostring(x or "Choose")) then
            for _,v in ipairs(list) do
                if api.ImGui_Selectable(ctx,tostring(v),v==x) then x=v end
            end
            api.ImGui_EndCombo(ctx)
        end
        return x
    end
    local function number(label,n)
        local _,v=api.ImGui_InputInt(ctx,label,n)
        return v
    end
    local function values(c,k)
        local field=c.id.."/"..k
        local _,s=api.ImGui_InputText(ctx,k.."##"..field,d.text[field] or table.concat(c.values[k]," "))
        d.text[field]=s
        local list={}
        for value in s:gmatch("[^,%s]+") do list[#list+1]=tonumber(value) or value end
        c.values[k]=list
    end
    text("Relationship Studio")
    text("Draft edits apply together. Connect properties independently of playback order.")
    local ids={}
    for _,c in ipairs(net.cards) do ids[#ids+1]=c.id end
    local function inputs()
        local data={}
        for i,e in ipairs(incoming) do
            local m
            if e.mode=="pinned" then
                local r=app.workflow.get_revision(e.revision_id)
                if r.ok then m=r.data.state.outputs[e.from] end
            else m=app.presenter.audition_source(e.from) end
            data[i]={edge_id=e.id,material=assert(m,"Input is not ready")}
        end
        return data
    end
    if #incoming>0 then
        local motifs={}
        for _,c in ipairs(net.cards) do if c.kind=="motif" then motifs[#motifs+1]=c.id end end
        o.mapping=o.mapping or {}
        text("Graph inputs replace the assigned motif during generation.")
        for i,e in ipairs(incoming) do
            local _,label=app.presenter.audition_source(e.from)
            text(label or e.from)
            o.mapping[e.id]=pick("Target "..i,o.mapping[e.id] or motifs[i],motifs)
        end
    end
    d.card=pick("Card",d.card or ids[1],ids)
    for _,c in ipairs(net.cards) do if c.id==d.card then
        text(c.kind)
        if c.kind=="harmony" then
            c.at=number("Start beat",c.at)
            text("Root class 0 = C. Clear a lock to let the solver choose.")
            c.values.root=number("Root",c.values.root)
            c.values.quality=pick("Quality",c.values.quality,{"major","minor","dominant7"})
            values(c,"voicing")
            for _,k in ipairs({"root","quality","voicing"}) do
                local _,v=api.ImGui_Checkbox(ctx,"Lock "..k,c.locks[k]==true)
                c.locks[k]=v
            end
            local m=app.presenter.audition_source(node.id)
            local x=m and m.assignment and m.assignment[c.id]
            if x then
                text("Current result / "..x.root.." "..x.quality.." / "..table.concat(x.voicing," "))
                button("Keep realized voicing",function()
                    c.values.voicing=D.copy(x.voicing);c.locks.voicing=true;d.text={}
                end)
            end
        elseif c.kind=="structure" then
            c.values.anchor=pick("Anchor",c.values.anchor,{"first","last","peak","trough"})
        else
            text("MIDI pitches separated by spaces")
            if c.values.notes then values(c,"notes") else values(c,"pitches");values(c,"spans") end
            local source=require("reaform.rulesets.motif_sources")
            button("Generate twelve-tone source",function()
                local row=source.row(o.seed)
                c.values=c.values.notes and {notes=row.pitches} or row
                d.text={}
            end)
            if c.values.spans then
                d.steps=number("Pulse grid",d.steps or 7)
                button("Distribute attacks evenly",function()
                    c.values.spans=source.pulses(#c.values.pitches,d.steps)
                    d.text={}
                end)
            end
            local sources={}
            for _,v in ipairs(app.workflow.snapshot().graph.nodes) do
                if v.id~=node.id then sources[#sources+1]=v.id end
            end
            d.source=pick("Source ID",d.source,sources)
            button("Copy graph line into motif",function()
                local m=assert(app.presenter.audition_source(d.source),"Select a ready source")
                local line=require("reaform.rulesets.contour").extract(m)
                c.values=c.values.notes and {notes=line.pitches} or line
                d.text={}
            end)
        end
        button("Duplicate card",function()
            local copy=D.copy(c)
            copy.id=require("reaform.core.ids").generate("card")
            if c.kind=="harmony" then copy.at=c.at+4 end
            table.insert(net.cards,copy);d.card=copy.id
        end)
        break
    end end
    api.ImGui_Separator(ctx)
    local names={}
    for _,e in ipairs(net.links) do names[#names+1]=e.id end
    d.link=pick("Link",d.link or names[1],names)
    for _,e in ipairs(net.links) do if e.id==d.link then
        e.kind=pick("Behavior",e.kind,sorted(p.links))
        e.from=pick("From",e.from,ids)
        e.to=pick("To",e.to,ids)
        I.link(api,ctx,e,p)
        button("Duplicate link",function()
            local copy=D.copy(e)
            copy.id=require("reaform.core.ids").generate("link")
            table.insert(net.links,copy);d.link=copy.id
        end)
        break
    end end
    local _,show=api.ImGui_Checkbox(ctx,"Relationship presets",d.presets==true)
    d.presets=show
    if show then
        local _,name=api.ImGui_InputText(ctx,"Preset name",d.name)
        d.name=name
        text("Saved with this card on Apply. Copies include all cards and links.")
        button("Store network revision",function()
            assert(name:match("%S") and not name:find("[#%c]") and #name<=64,"Choose a short name without #")
            N.validate(net,p)
            o.templates=o.templates or {}
            local revisions=o.templates[name] or {}
            revisions[#revisions+1]=D.copy(net)
            o.templates[name]=revisions
            d.message="Stored "..name.." v"..#revisions.." in draft"
        end)
        local items,lookup={},{}
        local function collect(label,templates)
            for _,title in ipairs(sorted(templates or {})) do
                for i,t in ipairs(templates[title]) do
                    local caption=title.." v"..i.." / "..label
                    items[#items+1]=caption;lookup[caption]=t
                end
            end
        end
        collect("draft",o.templates)
        for _,other in ipairs(app.workflow.snapshot().graph.nodes) do
            if other.id~=node.id and other.operation.ruleset==key then
                collect(other.label.." "..other.id,other.operation.options.templates)
            end
        end
        d.revision=pick("Revision",d.revision,items)
        button("Load cards and links into draft",function()
            local template=assert(lookup[d.revision],"Choose a revision")
            N.validate(template,p)
            o.network=D.copy(template)
            o.frozen,o.mapping=nil,nil
            d.text,d.card,d.link={},nil,nil
        end)
    end
    if key=="duet_net" then
        o.cfSeed=number("Cantus seed",o.cfSeed or 3)
        o.cpSeed=number("Partner seed",o.cpSeed or 1)
        o.seed=number("Motif rotation",o.seed)
        o.gap=number("Minimum gap",o.gap)
        text("Choose surface, structure or solo part 1 or 2")
        o.layer=pick("Layer",o.layer,{"surface","structure","1","2"})
        o.profile=pick("Profile",o.profile or "textbook_v1",{"textbook_v1","salzer_schachter_1989"})
        d.voice=pick("Edit rules",d.voice or "none",{"none","cantus","counterpoint"})
        if d.voice~="none" then
            local field=d.voice=="cantus" and "cfRules" or "cpRules"
            local sub={ruleset=d.voice,options={rules=o[field] or {}}}
            require("reaper.ruleset_studio").draw(app,sub,{id=node.id,operation={options={rules=node.operation.options[field]}}},
                prefix..field,function() return nil end,true,true)
            o[field]=sub.options.rules
        end
    end
    local _,enabled=api.ImGui_Checkbox(ctx,"Form and orchestration",o.plan~=nil)
    if enabled then
        o.plan=o.plan or R.plan()
        local plan=o.plan
        text("Sections use beats from zero. End 0 plays through the end.")
        for i,s in ipairs(plan.sections) do
            s.first=number("Start##section"..i,s.first)
            local last=number("End##section"..i,s.last or 0)
            s.last=last~=0 and last or nil
            s.repeats=number("Repeats##section"..i,s.repeats)
        end
        if #plan.sections<32 then button("Append section",function() table.insert(plan.sections,{first=0,repeats=1}) end) end
        if #plan.sections>1 then button("Remove last section",function() table.remove(plan.sections) end) end
        d.part=pick("Part",d.part or 1,key=="duet_net" and {1,2} or {1,2,3,4})
        local v=plan.parts[d.part]
        v.channel=number("MIDI channel",v.channel)
        v.start=number("Initial velocity",v.start)
        v.finish=number("End velocity",v.finish)
    else o.plan=nil end
    text("Explore positions / numbered from 1 in time order")
    d.first=number("First",d.first or 1)
    d.last=number("Last",d.last or 128)
    button("Find distinct takes",function()
        d.takes=R.explore(key,R.resolve(o,inputs()),d.first,d.last)
        d.base=D.copy(o)
        d.message=#d.takes.." distinct results. Choosing locks the outside positions."
    end)
    if d.takes and D.equal(d.base,o) then
        for i,take in ipairs(d.takes) do
            text("Take "..i.." / "..#take.material.events.." events"..(take.material.cost and " / cost "..take.material.cost or ""))
            button("Play take "..i,function()
                local r=app.player.start(node.id,"Alternative "..i,take.material,false,app.workflow.head_id())
                if not r.ok then error(r.errors[1].message) end
            end)
            button("Use take "..i.." in draft",function()
                d.o=D.copy(take.options);d.text={};d.takes=nil
            end)
        end
    end
    if o.frozen then button("Release passage locks",function() o.frozen=nil end) end
    button("Solve and apply network",function()
        local result=R.run(key,o,inputs())
        if not result.ok then error(result.errors[1].message) end
        local op=D.copy(node.operation)
        op.options=D.copy(o)
        app.enqueue(function() return app.presenter.dispatch({{kind="configure",node_id=node.id,operation=op}}) end)
    end)
    button("Discard network draft",function()
        app.drafts[id]=nil
        for _,field in ipairs({"cfRules","cpRules"}) do app.drafts[prefix..field.."studio/"]=nil end
    end)
    if d.message then text(d.message) end
end
return I
