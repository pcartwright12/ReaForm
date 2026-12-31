-- Run only against an empty, dedicated test project.
local root=debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)/scripts/")
package.path=root.."/?.lua;"..package.path
local f=assert(io.open(root.."/output/material-check.txt","w"))
local function log(...) f:write(table.concat({...}," "),"\n");f:flush() end
local function ok(r) assert(r.ok,r.errors[1] and r.errors[1].message);return r.data end
local start=reaper.time_precise()
local function run()
    local a=reaper
    local project,path=a.EnumProjects(-1,"")
    assert(path:gsub("\\","/"):lower()==(root.."/output/material-fixture.rpp"):lower(),path)
    assert(a.CountTracks(project)==0 and a.CountMediaItems(project)==0 and a.GetPlayStateEx(project)==0)
    local Midi=require("reaform.core.midi_snapshot")
    local L=require("reaform.rulesets.library")
    local T=require("reaform.engine.write_transaction")
    local host=ok(require("reaper.midi_host").create(a))
    a.InsertTrackAtIndex(0,false)
    local function create(role)
        local item=a.CreateNewMIDIItemInProj(a.GetTrack(project,0),0,4,true)
        a.SetMediaItemInfo_Value(item,"B_LOOPSRC",0)
        a.SetMediaItemSelected(item,true)
        local binding=ok(host.binding_from_selected(role,role,{contents=true,duration=true}))
        a.SetMediaItemSelected(item,false)
        return binding,a.GetActiveTake(item)
    end
    local source,take=create("source")
    local target=create("output")
    local before=ok(host.read(target))
    local blank=ok(host.read(source))
    local data=ok(Midi.encode({
        {ppq=0,flags=1,message_hex="903c5a"},
        {ppq=10,flags=0,message_hex="ff0103616263"},
        {ppq=10,flags=0,message_hex="b00b50"},
        {ppq=90,flags=0,message_hex="f07d0102f7"},
        {ppq=120,flags=2,message_hex="e04440"},
        {ppq=160,flags=0,message_hex="a03c25"},
        {ppq=400,flags=0,message_hex="803c22"},
        {ppq=math.floor(blank.length_beats*blank.ticks_per_beat+.5),flags=0,message_hex="b07b00"}}))
    assert(a.MIDI_SetAllEvts(take,ok(Midi.from_hex(data))))
    local captured=ok(host.read(source))
    local material=ok(Midi.material(captured,"source"))
    local process=L.processes
    local analysis=ok(process.execute(process.index.texture.create(),{{port="Material",material=material}}))
    local output=ok(process.execute(process.index.destination.create(),{{port="Material",material=analysis,output="MIDI"}}))
    local writes=ok(T.prepare(host,{{binding=target,material=output,expected=before}}))
    ok(T.commit(host,writes,function() return a.EnumProjects(-1,"")==project end,
        function() return require("reaform.utils.result").ok(true) end,"ReaForm exact stream check"))
    local actual=ok(host.read(target))
    assert(actual.midi_hex==captured.midi_hex,"MIDI bytes changed")
    log("Identical REAPER stream bytes",#actual.midi_hex//2,"events",#ok(Midi.decode(actual.midi_hex)))
    ok(host.restore(target,before))
    assert(ok(host.read(target)).midi_hex==before.midi_hex)
    log("PASS - target restored")
end
local function tick()
    if reaper.time_precise()-start<3 then reaper.defer(tick);return end
    local success,reason=xpcall(run,debug.traceback)
    if not success then log("FAIL",reason) end
    f:close()
end
tick()
