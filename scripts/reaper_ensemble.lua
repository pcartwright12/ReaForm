-- Audition pre-rendered instrumental comparisons without touching the project.
local root=assert(debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)/scripts/"))
local mix=...=="balanced" and "balanced" or "ensemble"
local dir=root.."/output/listening/"..mix.."/"
local edition=...=="edition"
if edition then dir=root.."/output/edition-listening/" end
local modal=...=="phrygian"
if modal then dir=root.."/output/phrygian-listening/" end
local whole=...=="whole"
if whole then dir=root.."/output/whole-review/" end
local log=assert(io.open(dir.."playback.txt","w"))
local handle
local function state()
    return table.concat({reaper.CountTracks(0),reaper.CountMediaItems(0),
        reaper.GetProjectStateChangeCount(0),reaper.GetPlayState()},":")
end
local function write(...)
    log:write(table.concat({...}," "),"\n")
    log:flush()
end
local function play(name)
    local source=assert(reaper.PCM_Source_CreateFromFile(dir..name..".wav"))
    local length=reaper.GetMediaSourceLength(source)
    handle=reaper.CF_CreatePreview(source)
    reaper.PCM_Source_Destroy(source)
    assert(handle and reaper.CF_Preview_SetValue(handle,"D_VOLUME",.15))
    assert(reaper.CF_Preview_SetValue(handle,"B_LOOP",0))
    assert(reaper.CF_Preview_Play(handle))
    local start,maximum=reaper.time_precise(),0
    while true do
        coroutine.yield()
        local playing,pos=reaper.CF_Preview_GetValue(handle,"D_POSITION")
        if not playing then handle=nil; break end
        maximum=math.max(maximum,pos)
        assert(reaper.time_precise()-start<length+10,"Preview timeout: "..name.." at "..maximum)
    end
    write(name,length,maximum,state())
    assert(math.abs(maximum-length)<.15,"Incomplete playback: "..name)
end
local job=coroutine.create(function()
    local start=reaper.time_precise()
    while reaper.time_precise()-start<3 do coroutine.yield() end
    local initial=state()
    write(os.date("%Y-%m-%d %H:%M:%S"),reaper.GetAppVersion(),initial,"gain 0.15")
    local count=0
    for row in io.lines(dir.."levels.tsv") do
        local name=row:match("^(%S+)%s+1%s+")
        if name then play(name); count=count+1 end
    end
    assert(count==(whole and 6 or modal and 45 or edition and 12 or 31) and initial==state())
    write("PASS",count,state())
end)
reaper.atexit(function()
    if handle then reaper.CF_Preview_Stop(handle) end
    if io.type(log)=="file" then write("INTERRUPTED"); log:close() end
end)
local function tick()
    local ok,err=coroutine.resume(job)
    if not ok then write("FAIL",debug.traceback(job,tostring(err))) end
    if ok and coroutine.status(job)~="dead" then reaper.defer(tick); return end
    log:close()
end
tick()
