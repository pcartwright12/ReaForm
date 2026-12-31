-- Run as a REAPER action. SWS previews only, independent of the transport.
local root=assert(debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)/scripts/"))
package.path=root.."/?.lua;"..root.."/?/init.lua;"..package.path
local dir=root.."/output/listening"
reaper.RecursiveCreateDirectory(dir,0)
local log=assert(io.open(dir.."/review.txt","w"))
local player=require("reaper.node_audition").create(reaper,{volume=.15})
local index=require("reaform.rulesets.counterpoint.history_index")
local function write(...)
    log:write(table.concat({...}," "),"\n")
    log:flush()
end
local function state()
    return table.concat({reaper.CountTracks(0),reaper.CountMediaItems(0),reaper.GetProjectStateChangeCount(0),reaper.GetPlayState()},":")
end
local function play(id,m)
    assert(player.start(id,id,m,false,0).ok)
    local start,maxPos,saved=reaper.time_precise(),0,false
    while player.active do
        local current=player.active
        assert(reaper.time_precise()-start<current.seconds+12,"Preview timeout")
        local failure=player.tick()
        assert(not failure,failure and failure.errors[1].message)
        if current.handle and not saved then
            local input=assert(io.open(current.path,"rb"))
            local wav=input:read("*a")
            input:close()
            assert(wav:sub(1,4)=="RIFF" and #wav>44)
            local out=assert(io.open(dir.."/"..id..".wav","wb"))
            out:write(wav)
            out:close()
            saved=true
        end
        maxPos=math.max(maxPos,current.position)
        coroutine.yield()
    end
    assert(saved and maxPos>0)
    write(id,#m.events,string.format("%.3f",maxPos),state())
end
local function run()
    local start=reaper.time_precise()
    while reaper.time_precise()-start<3 do coroutine.yield() end
    local initial=state()
    write(os.date("%Y-%m-%d %H:%M:%S"),reaper.GetAppVersion(),initial,reaper.Master_GetTempo(),player.volume)
    write("Chapter 10 checks",require("reaform.tests.test_historical").run().count)
    require("scripts.listening_program")(play)
    assert(initial==state(),"Project state changed")
    write("PASS",state())
end
local job=coroutine.create(run)
reaper.atexit(function()
    player.stop()
    if io.type(log)=="file" then write("INTERRUPTED"); log:close() end
end)
local function tick()
    local ok,err=coroutine.resume(job)
    if not ok then write("FAIL",debug.traceback(job,tostring(err))) end
    if ok and coroutine.status(job)~="dead" then reaper.defer(tick); return end
    player.stop()
    log:close()
end
tick()
