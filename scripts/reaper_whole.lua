-- Run only in an isolated instance with a blank project.
local root=assert(debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)/scripts/"))
package.path=root.."/?.lua;"..root.."/?/init.lua;"..package.path
local log=assert(io.open(root.."/output/whole-review/acceptance.txt","w"))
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
    local op={kind="generate",ruleset="historical",options={seed=4,cycle="variations",profile="salzer_schachter_1989"}}
    assert(p.add_stage("generate","development","Variations",nil,{workspace="Motifs",operation=op,no_parent=true}).ok)
    local m=assert(p.audition_source(p.selected_node_id))
    assert(m.duration==53 and require("reaform.rulesets.library").run(op,nil,m).data.evaluation.passed)
    write("Workbench",m.duration,#m.events)
    app.player.stop(); app.open=false; app=nil
    for _,k in ipairs({"whole","whole_release","spans","readings","pivots","variations","phrygian"}) do
        write("checking",k)
        write(k,require("reaform.tests.test_"..k).run().count)
    end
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
