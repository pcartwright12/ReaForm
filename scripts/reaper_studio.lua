-- Run only in an isolated instance with a blank project.
local root=assert(debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)/scripts/"))
package.path=root.."/?.lua;"..root.."/?/init.lua;"..package.path
local log=assert(io.open(root.."/output/studio-native.txt","w"))
local function write(...) log:write(table.concat({...}," "),"\n"); log:flush() end
local function state()
    return table.concat({reaper.CountTracks(0),reaper.CountMediaItems(0),
        reaper.GetProjectStateChangeCount(0),reaper.GetPlayState()},":")
end
local app
local job=coroutine.create(function()
    local t=reaper.time_precise()
    while reaper.time_precise()-t<3 do coroutine.yield() end
    local initial=state()
    write(reaper.GetAppVersion(),initial)
    assert(reaper.CountTracks(0)==0 and reaper.GetPlayState()==0)
    app=assert(require("reaper.composition_main").run({load=false,autosave=false,example="graph",audition={volume=0}}))
    local p=app.presenter
    local S=require("reaform.rulesets.studio")
    local Data=require("reaform.utils.data")
    local op={kind="generate",ruleset="cantus",options={seed=3,rules={
        ["user.ceiling"]={metric="pitch",operator="<=",value=64,level="error"},
        step={limit=3,weight=2}}}}
    local added=p.add_stage("generate","development","Studio",nil,{workspace="Motifs",operation=op,no_parent=true})
    assert(added.ok,added.errors[1] and added.errors[1].message)
    local m=assert(p.audition_source(p.selected_node_id))
    local takes=S.compare(op,nil,{})
    assert(takes[2].passed and Data.equal(m.events,takes[2].material.events))
    write("A/B",takes[1].score,takes[2].score,#takes[2].parts)
    local path=root.."/output/studio-fixtures"
    reaper.RecursiveCreateDirectory(path,0)
    app.studio_path=path
    local list=S.load(path,reaper.EnumerateFiles)
    local saved=S.save(list,op.ruleset,"Native check",op.options.rules,path)
    local again=S.load(path,reaper.EnumerateFiles)
    assert(Data.equal(again[1],saved))
    write("Reloaded revision",saved.revision)
    local api,ctx=app.api,app.ctx
    local node={id=p.selected_node_id,operation=op}
    local studio=require("reaper.ruleset_studio")
    if api.ImGui_Begin(ctx,"Studio check",true) then
        local ok,err=pcall(function()
            for _,tab in ipairs({"Rules","New condition","Presets","Blend","Compare"}) do
                api.ImGui_PushID(ctx,tab)
                local d=app.drafts["native/studio/"]
                if d then d.tab=tab; d.preset=saved; d.preview=nil end
                local result,valid=pcall(studio.draw,app,Data.copy(op),node,"native/",function() end,true)
                api.ImGui_PopID(ctx)
                assert(result and valid,tostring(valid))
                write("Rendered",tab)
            end
        end)
        api.ImGui_End(ctx)
        assert(ok,err)
    else error("Studio window not visible") end
    assert(app.player.volume==0)
    for i,take in ipairs(takes) do
        local result=app.player.start(node.id,"Studio "..i,take.material,false,app.workflow.head_id())
        assert(result.ok,result.errors[1] and result.errors[1].message)
        local timeout=reaper.time_precise()+8
        while app.player.active and app.player.active.job do
            assert(reaper.time_precise()<timeout,"Rendering timed out")
            local failure=app.player.tick()
            assert(not failure,failure and failure.errors[1].message)
        end
        assert(app.player.active and app.player.active.handle)
        write("SWS started at zero gain",i,app.player.active.seconds)
        app.player.stop()
    end
    app.open=false; app=nil
    require("reaform.tests.test_parity_release").graph(op.ruleset,op.options)
    assert(state()==initial)
    write("PASS",state())
end)
local function tick()
    local ok,err=coroutine.resume(job)
    if ok and coroutine.status(job)~="dead" then reaper.defer(tick); return end
    if not ok then write("FAIL",debug.traceback(job,tostring(err))) end
    if app then app.player.stop(); app.open=false end
    log:close()

end
tick()
