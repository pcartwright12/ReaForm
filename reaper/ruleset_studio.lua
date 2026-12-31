-- Inspector draft only. The workbench owns the explicit configure command.
local S=require("reaform.rulesets.studio")
local Data=require("reaform.utils.data")
local M={}
local function keys(t)
    local list={}
    for k in pairs(t) do list[#list+1]=k end
    table.sort(list)
    return list
end
local function name(p)
    return p.name.." / v"..p.revision.." / "..p.key
end
local function summary(r)
    if not r or not next(r) then return "default" end
    local label=r.level or "default"
    if r.weight then label=label.." x "..string.format("%.3g",r.weight) end
    if r.limit then label=label.." / "..r.limit end
    if r.metric then label=label.." / "..r.metric.." "..r.operator.." "..r.value end
    if r.second then label=label.." "..r.second.join.." "..summary(r.second) end
    return label
end
local function load(app)
    local api=app.api
    if not app.studio_path and api.GetResourcePath then
        app.studio_path=api.GetResourcePath().."/ReaForm/Ruleset Studio"
    end
    if app.studio_path and api.EnumerateFiles then
        app.presets,app.invalid_presets=S.load(app.studio_path,api.EnumerateFiles)
    else app.presets=app.presets or {} end
end
local function store(app,key,title,rules)
    if app.studio_path then
        app.api.RecursiveCreateDirectory(app.studio_path,0)
        load(app)
    end
    return S.save(app.presets,key,title,rules,app.studio_path)
end
function M.draw(app,op,node,prefix,reference,open,embedded)
    local api,ctx=app.api,app.ctx
    local key=op.ruleset
    local id=prefix.."studio/"
    local d=app.drafts[id]
    local original=node.operation.options.rules or {}
    -- A shortcut into the same draft as the full Studio, scoped to this provider.
    local picked
    if not embedded then
        api.ImGui_SetNextItemWidth(ctx,-1)
        if api.ImGui_BeginCombo(ctx,"##policy/"..node.id,"Preset / load into draft") then
            if not app.presets then load(app) end
            if api.ImGui_Selectable(ctx,"Built-in defaults",false) then picked={} end
            if api.ImGui_Selectable(ctx,"Restore saved card rules",false) then picked=original end
            for _,preset in ipairs(app.presets) do
                if preset.key==key and api.ImGui_Selectable(ctx,name(preset),false) then picked=preset.rules end
            end
            api.ImGui_EndCombo(ctx)
        end
    end
    if not d and not open and not picked then return true end
    if not d then
        d={rules=Data.copy(original),catalog=S.catalog(key),tab="Rules",first=Data.copy(original),
            title="",path="",percent=50,selected={},filter="",metric="",newName="",value=0,operator="<="}
        app.drafts[id]=d
    end
    if picked then
        d.rules,d.preview,d.message=Data.copy(picked),nil,"Preset loaded into draft"
    end
    local function text(x) api.ImGui_TextWrapped(ctx,tostring(x)) end
    local function action(fn)
        d.message=nil
        local ok,err=pcall(fn)
        if not ok then d.message=tostring(err) end
    end
    local function button(label,fn)
        if api.ImGui_Button(ctx,label,-1) then action(fn) end
    end
    local function input(k,title,value,kind)
        text(title)
        api.ImGui_SetNextItemWidth(ctx,-1)
        local widget=kind=="integer" and api.ImGui_InputInt or kind=="number" and api.ImGui_InputDouble or api.ImGui_InputText
        local _,x=widget(ctx,"##"..id..k,value)
        return x
    end
    local function check(k,title,value)
        local _,x=api.ImGui_Checkbox(ctx,title.."##"..id..k,value==true)
        return x
    end
    local function combo(k,choices,current,label,title)
        local function display(v) return label and label(v) or tostring(v) end
        api.ImGui_SetNextItemWidth(ctx,-1)
        if api.ImGui_BeginCombo(ctx,"##"..id..k,title or display(current)) then
            for j,v in ipairs(choices) do
                if api.ImGui_Selectable(ctx,display(v).."##"..id..k..j,current==v) then current=v end
            end
            api.ImGui_EndCombo(ctx)
        end
        return current
    end
    local function pick(p)
        d.preset,d.selected,d.title=p,{},p.name
        d.path=""
        for _,k in ipairs(S.compatible(key,p)) do d.selected[k]=true end
    end
    local function reset()
        d.rules=Data.copy(original)
        d.first=Data.copy(original)
        d.preview=nil
        d.message="Restored card settings"
    end
    local function difference(nextRules)
        local all={}
        for k in pairs(d.rules) do all[k]=true end
        for k in pairs(nextRules) do all[k]=true end
        local count=0
        for _,k in ipairs(keys(all)) do
            if not Data.equal(d.rules[k],nextRules[k]) then
                text(k.."   "..summary(d.rules[k]).."  →  "..summary(nextRules[k]))
                count=count+1
            end
        end
        if count==0 then text("No changes") end
    end
    local function edit(k,rule)
        local p=d.rules[k] or {}
        local custom=not rule
        api.ImGui_Separator(ctx)
        text(k)
        if rule then text(rule.description.."  ·  "..rule.level.." / "..rule.weight) end
        local levels=custom and S.levels or {"default",table.unpack(S.levels)}
        local level=combo(k,levels,p.level or (custom and "error" or "default"))
        if not custom or p.level or level~="error" then p.level=level~="default" and level or nil end
        local effective=p.level or (rule and rule.level) or 'error'
        if effective=="warning" or effective=="preference" then
            local default=rule and rule.weight or 1
            local x=input(k.."/weight","Weight",p.weight or default,"number")
            if x~=(p.weight or default) then p.weight=x end
        end
        if rule and rule.parameter then
            local meta=rule.parameter
            if check(k.."/limit","Custom threshold",p.limit~=nil) then
                p.limit=input(k.."/value",meta.title.." ("..meta.min.." to "..meta.max..")",p.limit or meta.default,"integer")
            else p.limit=nil end
        elseif custom then
            local metric=d.catalog.metrics[p.metric]
            if not metric then
                text("Unsupported measurement")
                button("Remove##"..id..k,function() d.rules[k]=nil end)
                return
            end
            if p.second then text(p.second.join.." "..summary(p.second)) end
            text(metric.title)
            p.operator=combo(k.."/op",S.operators,p.operator)
            p.value=input(k.."/value","Value ("..metric.min.." to "..metric.max..")",p.value,"integer")
        end
        d.rules[k]=next(p) and p or nil
        if d.rules[k] then button((custom and "Remove" or "Reset").."##"..id..k,function() d.rules[k]=nil end) end
    end
    local function rules()
        d.filter=input("filter","Find a rule",d.filter)
        d.edited=check("edited","Only edited rules",d.edited)
        local function matches(k,desc)
            return (not d.edited or d.rules[k]) and (k.." "..desc):lower():find(d.filter:lower(),1,true)
        end
        for _,k in ipairs(keys(d.rules)) do
            if k:sub(1,5)=="user." and matches(k,"") then edit(k) end
        end
        for _,r in ipairs(d.catalog.rules) do if matches(r.id,r.description) then edit(r.id,r) end end
    end
    local function create()
        d.newName=input("new","Condition ID (letters, numbers, - or _)",d.newName)
        local metrics=keys(d.catalog.metrics)
        if #metrics==0 then text("This generator provides no measurements."); return end
        if d.metric=="" then d.metric=metrics[1] end
        d.metric=combo("metric",metrics,d.metric,function(k) return d.catalog.metrics[k].title end)
        local metric=d.catalog.metrics[d.metric]
        d.operator=combo("operator",S.operators,d.operator)
        d.value=input("value","Value ("..metric.min.." to "..metric.max..")",d.value,"integer")
        d.group=check("group","Second condition",d.group)
        if d.group then
            local r=d.second or {join="AND",metric=d.metric,operator="<=",value=d.value}
            r.join=combo("join",{"AND","OR","UNLESS"},r.join)
            r.metric=combo("secondMetric",metrics,r.metric,function(k) return d.catalog.metrics[k].title end)
            r.operator=combo("secondOp",S.operators,r.operator)
            r.value=input("secondValue","Second value",r.value,"integer")
            d.second=r
        end
        d.level=combo("newlevel",S.levels,d.level or "preference")
        if d.level=="warning" or d.level=="preference" then d.weight=input("newweight","Weight",d.weight or 1,"number") end
        text("Test every sounding value at each position. Changes use consecutive positions.")
        button("Add condition",function()
            local k="user."..d.newName
            assert(not d.rules[k],"That ID already exists")
            local p={metric=d.metric,operator=d.operator,value=d.value,level=d.level,weight=d.weight}
            if d.group then p.second=Data.copy(d.second) end
            local proposed=Data.copy(d.rules)
            proposed[k]=p
            S.validate(key,proposed)
            d.rules[k]=p
            d.filter,d.edited,d.tab,d.newName="",true,"Rules",""
        end)
    end
    local function presets()
        if not app.presets then action(function() load(app) end) end
        d.title=input("title","Preset name",d.title)
        button("Save new revision",function()
            local p=store(app,key,d.title,d.rules)
            pick(p)
            d.message="Saved "..name(p)
        end)
        text("Stores rule edits only. The card keeps its seed, reference and other settings.")
        button("Refresh presets",function() load(app); d.preset=nil end)
        if app.invalid_presets and #app.invalid_presets>0 then text("Unreadable files skipped: "..#app.invalid_presets) end
        local p=combo("list",app.presets or {},d.preset,name,d.preset and name(d.preset) or "Choose a preset or revision")
        if p and p~=d.preset then pick(p) end
        if p then
            if p.key==key then
                button("Load into draft",function() d.rules=Data.copy(p.rules); d.message="Loaded "..name(p) end)
            end
            button("Merge or blend…",function() d.tab="Blend" end)
            if check("diff","Show changes",d.diff) then
                d.diff=true
                if p.key==key then difference(p.rules) else text("Use Blend for common rules.") end
            else d.diff=false end
        end
        api.ImGui_Separator(ctx)
        if app.studio_path then text("Library: "..app.studio_path) end
        d.path=input("file","JSON file path",d.path)
        if api.GetUserFileNameForRead then
            button("Browse for JSON",function()
                local ok,path=api.GetUserFileNameForRead(d.path,"Choose a Ruleset Studio preset",".json")
                if ok then d.path=path end
            end)
        end
        button("Import as new revision",function()
            local imported=S.read(d.path)
            local new=store(app,imported.key,imported.name,imported.rules)
            pick(new)
            d.message="Imported "..name(new)
        end)
        if p then button("Export selected revision",function() S.export(d.path,p); d.message="Exported "..name(p) end) end
    end
    local function blend()
        local p=d.preset
        if not p then text("Choose a donor in Presets first."); return end
        text(name(p))
        local yes,no=S.compatible(key,p)
        if #no>0 then text("Skipped incompatible rules: "..table.concat(no,", ")) end
        d.interpolate=check("interpolate","Blend numeric settings",d.interpolate)
        if d.interpolate then
            d.percent=input("percent","Donor share (0 to 100%)",d.percent,"integer")
            text("Hard rules switch at 50%. Soft weights fade to or from zero.")
        end
        for _,k in ipairs(yes) do
            d.selected[k]=check("include/"..k,k.." / "..summary(p.rules[k]),d.selected[k])
        end
        if d.interpolate and key==p.key then
            for _,k in ipairs(keys(d.rules)) do if not p.rules[k] then
                d.selected[k]=check("include/"..k,k.." / donor default",d.selected[k])
            end end
        end
        local ok,proposal=pcall(S.combine,key,d.rules,p,d.selected,d.interpolate and d.percent or nil)
        if not ok then text(proposal); return end
        difference(proposal)
        button("Use mix in draft",function() d.rules=proposal; d.message="Draft updated" end)
    end
    local function compare()
        text("A starts with the card rules. B uses your draft. Both use the current seed and source.")
        button("Capture draft as A",function() d.first=Data.copy(d.rules); d.preview=nil; d.message="A captured" end)
        button("Restore card rules for A",function() d.first=Data.copy(original); d.preview=nil end)
        local config=Data.copy(op)
        config.options.rules=Data.copy(d.rules)
        local ref=reference()
        local function fingerprint() return Data.fingerprint({config,d.first,ref or false}) end
        button("Generate A and B previews",function()
            d.preview=nil
            app.enqueue(function()
                action(function()
                    d.preview=S.compare(config,ref,d.first)
                    d.token=fingerprint()
                end)
                app.presenter.message=d.message or 'Studio previews ready.'
            end)
        end)
        if not d.preview then return end
        if fingerprint()~=d.token then text("Settings changed. Generate the previews again."); return end
        text("Both scored using B rules. Numbers show score contributions and misses.")
        for i,take in ipairs(d.preview) do
            local label=i==1 and "A" or "B"
            text(label.."   "..(take.passed and "Pass" or "Fail").."   "..string.format("%.3g",take.score))
            button("Play "..label,function()
                if app.host.stop_listening then
                    local stopped=app.host.stop_listening()
                    assert(stopped.ok,stopped.errors[1] and stopped.errors[1].message)
                end
                local result=app.player.start(node.id,"Studio "..label,take.material,false,
                    app.presenter.inspected_revision_id or app.workflow.head_id())
                if not result.ok then error(result.errors[1].message) end
            end)
        end
        button("Stop preview",app.player.stop)
        for j,a in ipairs(d.preview[1].parts) do
            local b=d.preview[2].parts[j]
            text(string.format("%s / %s   A %.3g (%d)   B %.3g (%d)",a.id,a.level,a.score,a.count,b.score,b.count))
        end
    end
    if open then
        text("Draft · "..key.." · "..#keys(d.rules).." overrides")
        text(op.kind=="evaluate" and "Evaluate with settings applies this draft." or "Save a preset to reuse edits. Generate with settings applies them to this card.")
        d.tab=combo("tab",embedded and {"Rules","New condition","Presets","Blend"} or {"Rules","New condition","Presets","Blend","Compare"},d.tab)
        button("Restore card rules",reset)
        button("Use built-in defaults",function() d.rules={}; d.message="Default rules in draft" end)
        if d.tab=="Rules" then rules()
        elseif d.tab=="New condition" then create()
        elseif d.tab=="Presets" then presets()
        elseif d.tab=="Blend" then blend()
        else compare() end
        if d.message then text(d.message) end
    end
    op.options.rules=Data.copy(d.rules)
    if not Data.equal(original,d.rules) then text("Unapplied Studio changes") end
    local ok,err=pcall(S.validate,key,d.rules)
    if not ok then text(err) end
    return ok
end
return M
