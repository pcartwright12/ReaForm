-- Only run in an isolated instance with the dedicated empty project.
local root=debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)/scripts/")
package.path=root.."/?.lua;"..package.path
local a=reaper
local function ok(r) assert(r.ok,r.errors[1] and r.errors[1].message);return r.data end
local function run()
    local project,path=a.EnumProjects(-1,"")
    assert(path:gsub("\\","/"):lower()==(root.."/output/output-card-fixture.rpp"):lower(),path)
    assert(a.CountTracks(project)==0 and a.CountMediaItems(project)==0 and a.GetPlayStateEx(project)==0)
    local host=ok(require("reaper.midi_host").create(a))
    local writes=require("reaform.engine.write_transaction")
    local material=require("reaform.core.material").demo()
    local result=require("reaform.utils.result")
    a.SetEditCurPos2(project,3.123,false,false)
    a.InsertTrackAtIndex(0,false)
    a.SetOnlyTrackSelected(a.GetTrack(project,0))
    for i,target in ipairs({"selected","new"}) do
        local binding
        ok(host.create_output("out",material.duration,target,function(b)
            binding=b
            local plan=ok(writes.prepare(host,{{binding=b,material=material}}))
            return writes.commit(host,plan,function() return true end,function() return result.ok({}) end)
        end))
        local snapshot=ok(host.read(binding))
        assert(snapshot.track_id==a.GetTrackGUID(a.GetTrack(project,i-1)))
        assert(math.abs(snapshot.position_seconds-3.123)<1e-7 and not snapshot.loop_source)
        local take=ok(host.context(binding)).take
        local _,notes=a.MIDI_CountEvts(take)
        assert(notes==3 and a.CountMediaItems(project)==i)
    end
    assert(a.CountTracks(project)==2)
end
local start=a.time_precise()
local function tick()
    if a.time_precise()-start<3 then a.defer(tick);return end
    local success,reason=xpcall(run,debug.traceback)
    local f=assert(io.open(root.."/output/output-card-check.txt","w"))
    f:write(success and "PASS - selected and new tracks, edit cursor, three notes each" or reason)
    f:close()
end
tick()
