-- SWS preview is independent of the project transport, tracks and MIDI links.
local Audio = require("reaform.engine.audition_audio")
local Ids = require("reaform.core.ids")
local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Audition = {}

local function fail(message) return Data.fail("audition.playback", message) end
local function available(api)
    for _, name in ipairs({ "CF_CreatePreview", "CF_Preview_SetValue", "CF_Preview_GetValue",
        "CF_Preview_Play", "CF_Preview_Stop", "PCM_Source_CreateFromFile", "PCM_Source_Destroy" }) do
        if type(api[name]) ~= "function" then return false end
    end
    return true
end

function Audition.create(api, options)
    options = options or {}
    local player = { active = nil, volume = options.volume or .55 }
    local directory = options.directory or os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp"
    local pending = {}
    local function cleanup()
        if not next(pending) then return end
        local now = api.time_precise()
        for path, retry in pairs(pending) do
            if now >= retry.next_try then
                -- REAPER on Windows can report ENOENT for a still-locked WAV.
                if os.remove(path) or now >= retry.expires then pending[path] = nil
                else retry.next_try = now + .25 end
            end
        end
    end
    function player.stop()
        local current = player.active
        player.active = nil
        if current then
            if current.handle then pcall(api.CF_Preview_Stop, current.handle) end
            if current.file then current.file:close() end
            -- Windows can retain a source lock while SWS finishes stopping.
            pending[current.path] = { next_try = 0, expires = api.time_precise() + 60 }
        end
        cleanup()
        return Result.ok(true)
    end

    function player.close()
        player.stop()
        local function finish()
            cleanup()
            if next(pending) then api.defer(finish) end
        end
        if next(pending) then api.defer(finish) end
    end

    local function begin(current)
        local source = assert(api.PCM_Source_CreateFromFile(current.path), "REAPER could not open the preview audio.")
        local ok, err = pcall(function()
            local handle = assert(api.CF_CreatePreview(source), "SWS could not create the preview.")
            current.handle = handle
            assert(api.CF_Preview_SetValue(handle, "B_LOOP", current.loop and 1 or 0), "SWS could not set loop mode.")
            assert(api.CF_Preview_SetValue(handle, "D_VOLUME", player.volume), "SWS could not set preview volume.")
            assert(api.CF_Preview_Play(handle), "SWS could not start audio. Check REAPER's audio device.")
        end)
        api.PCM_Source_Destroy(source)
        if not ok then error(err, 0) end
    end

    function player.start(id, label, material, loop, revision)
        if not available(api) then return fail("Direct audition requires the SWS extension with CF_Preview support.") end
        local bpm = api.Master_GetTempo and api.Master_GetTempo() or 120
        if not bpm or bpm <= 0 then bpm = 120 end
        local plan, problem = Audio.plan(material, bpm)
        if not plan then return fail(problem) end
        player.stop()
        local path = directory .. "/" .. Ids.generate("ReaForm_preview") .. ".wav"
        local file, reason = io.open(path, "wb")
        if not file then return fail("Cannot create temporary preview audio: " .. tostring(reason)) end
        local current = { id = id, label = label, loop = loop, revision = revision, material = material,
            bpm = bpm, file = file, path = path, seconds = plan.seconds, position = 0, progress = 0 }
        player.active = current
        current.job = coroutine.create(function()
            Audio.write(plan, file, function(progress)
                current.progress = progress
                if api.time_precise() >= current.deadline then coroutine.yield() end
            end)
            local closed, err = file:close()
            current.file = nil
            assert(closed, err)
            begin(current)
        end)
        return Result.ok(true)
    end

    function player.tick()
        cleanup()
        local current = player.active
        if not current then return end
        if current.job then
            current.deadline = api.time_precise() + .007
            local ok, err = coroutine.resume(current.job)
            if not ok then player.stop(); return fail(tostring(err)) end
            if coroutine.status(current.job) == "dead" then current.job = nil end
        else
            local ok, playing, position = pcall(api.CF_Preview_GetValue, current.handle, "D_POSITION")
            if not ok then
                player.stop()
                return fail("Cannot read preview position: " .. tostring(playing))
            elseif not playing then
                current.handle = nil
                player.stop()
            else
                current.position = position
            end
        end
    end
    return player
end
return Audition
