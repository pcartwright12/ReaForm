-- Standalone API fake. No process, window, DLL, REAPER session, or input tools.
local Data = require("reaform.utils.data")
local Midi = require("reaform.core.midi_snapshot")
local Material = require("reaform.core.material")
local Fake = {}
function Fake.create()
    local api = { projects = {}, calls = {}, command_calls = 0, undo_depth = 0 }
    local function log(name) api.calls[#api.calls + 1] = name end
    function api.new_project(id)
        local project = { identity = id, tracks = {}, items = {}, count = 0, selected = {} }
        api.projects[#api.projects + 1] = project
        if not api.current then api.current = project end
        return project
    end
    function api.new_track(project, guid)
        local track = { project = project, guid = guid, chunk = "<TRACK\nNAME \"Scratch\"\n>\n" }
        project.tracks[#project.tracks + 1] = track
        return track
    end
    function api.new_item(project, track, item_guid, take_guid, material)
        local item = { project = project, track = track, guid = item_guid, position = 0, length = material.duration / 2, loop = 0, selected = false }
        local take = { item = item, guid = take_guid, midi = assert(Midi.from_hex(assert(Midi.render(material, 960).data)).data),
            origin = 0, properties = { D_PLAYRATE = 1, D_VOL = 1 }, is_midi = true }
        item.takes, item.chunk = { take }, "<ITEM\nGUID " .. item_guid .. "\n>\n"
        project.items[#project.items + 1] = item
        return item, take
    end
    function api.EnumProjects(index) log("EnumProjects"); return index == -1 and api.current or api.projects[index + 1] end
    function api.GetProjExtState(project, section, key)
        log("GetProjExtState")
        local value = key == "project_identity" and project.identity or project.ext and project.ext[section .. "/" .. key]
        return value and 1 or 0, value or ""
    end
    function api.SetProjExtState(project, section, key, value)
        log("SetProjExtState")
        if key == "project_identity" then project.identity = value
        else project.ext = project.ext or {}; project.ext[section .. "/" .. key] = value ~= "" and value or nil end
        return 1
    end
    function api.genGuid() return "{fake-project}" end
    function api.CountMediaItems(project) return #project.items end
    function api.GetMediaItem(project, index) return project.items[index + 1] end
    function api.CountSelectedMediaItems(project)
        local count = 0; for _, item in ipairs(project.items) do if item.selected then count = count + 1 end end; return count
    end
    function api.GetSelectedMediaItem(project, index)
        local selected = {}; for _, item in ipairs(project.items) do if item.selected then selected[#selected + 1] = item end end; return selected[index + 1]
    end
    function api.GetActiveTake(item) return item.takes[1] end
    function api.GetSetMediaItemInfo_String(item) return true, item.guid end
    function api.GetSetMediaItemTakeInfo_String(take) return true, take.guid end
    function api.CountTakes(item) return #item.takes end
    function api.GetMediaItemTake(item, index) return item.takes[index + 1] end
    function api.TakeIsMIDI(take) return take.is_midi end
    function api.MIDI_GetAllEvts(take) log("MIDI_GetAllEvts"); return true, take.midi end
    function api.MIDI_SetAllEvts(take, value) log("MIDI_SetAllEvts"); take.midi = value; return true end
    function api.GetMediaItemInfo_Value(item, field)
        return ({ D_POSITION = item.position, D_LENGTH = item.length, B_LOOPSRC = item.loop })[field] or 0
    end
    function api.SetMediaItemInfo_Value(item, field, value)
        log("SetMediaItemInfo_Value")
        if field == "D_POSITION" then item.position = value elseif field == "D_LENGTH" then item.length = value
        elseif field == "B_LOOPSRC" then item.loop = value end
        item.project.count = item.project.count + 1
        return true
    end
    function api.GetMediaItemTakeInfo_Value(take, field) return take.properties[field] or 0 end
    function api.SetMediaItemTakeInfo_Value(take, field, value) log("SetMediaItemTakeInfo_Value"); take.properties[field] = value; return true end
    function api.GetMediaItem_Track(item) return item.track end
    function api.GetTrackGUID(track) return track.guid end
    function api.CountTracks(project) return #project.tracks end
    function api.GetTrack(project, index) return project.tracks[index + 1] end
    function api.MoveMediaItemToTrack(item, track) log("MoveMediaItemToTrack"); item.track = track; return true end
    function api.TimeMap2_timeToQN(_, value) return value * 2 end
    function api.TimeMap2_QNToTime(_, value) return value / 2 end
    function api.MIDI_GetPPQPosFromProjQN(take, value) return (value - take.item.position * 2) * 960 * (take.properties.D_PLAYRATE or 1) + take.origin end
    function api.GetItemStateChunk(item) return true, item.chunk end
    function api.SetItemStateChunk(item, chunk) log("SetItemStateChunk"); item.chunk = chunk; return true end
    function api.Undo_BeginBlock2() log("Undo_BeginBlock2"); api.undo_depth = api.undo_depth + 1 end
    function api.Undo_EndBlock2() log("Undo_EndBlock2"); api.undo_depth = api.undo_depth - 1 end
    function api.UpdateArrange() log("UpdateArrange") end
    function api.UpdateItemInProject() log("UpdateItemInProject") end
    function api.NamedCommandLookup(name) return name == "_EXAMPLE" and 12345 or 0 end
    function api.kbd_getTextFromCmd(command) return "Action " .. command end
    function api.GetAppVersion() return "fake-7" end
    function api.SelectProjectInstance(project) log("SelectProjectInstance"); api.current = project end
    function api.Main_OnCommandEx(command, _, project) log("Main_OnCommandEx"); api.command_calls = api.command_calls + 1; api.last_command = { command, project } end
    function api.MIDIEditor_GetTake(editor) return editor.take end
    function api.MIDIEditor_OnCommand(editor, command) log("MIDIEditor_OnCommand"); api.command_calls = api.command_calls + 1; api.last_command = { command, editor.take } end
    function api.GetProjectStateChangeCount(project) return project.count end
    function api.MIDIEditor_GetActive() return api.editor end
    function api.SelectAllMediaItems(project, selected) for _, item in ipairs(project.items) do item.selected = selected end end
    function api.SetMediaItemSelected(item, selected) item.selected = selected end
    function api.SetOnlyTrackSelected(track) track.selected = true end
    function api.SetActiveTake() end
    local main_dispatch, midi_dispatch = api.Main_OnCommandEx, api.MIDIEditor_OnCommand
    function api.Main_OnCommandEx(command, flag, project)
        main_dispatch(command, flag, project)
        if api.on_command then api.on_command(command, project, project.items[1] and project.items[1].takes[1]) end
    end
    function api.MIDIEditor_OnCommand(editor, command)
        midi_dispatch(editor, command)
        if api.on_command then api.on_command(command, editor.take.item.project, editor.take) end
    end
    function api.GetPlayStateEx(project) return project.play_state or 0 end
    function api.OnPlayButtonEx(project) log("OnPlayButtonEx"); project.play_state = 1 end
    function api.OnStopButtonEx(project) log("OnStopButtonEx"); project.play_state = 0 end
    function api.Master_GetTempo() return api.current.bpm or 120 end
    function api.SetCurrentBPM(project, value) project.bpm = value end
    function api.CountTempoTimeSigMarkers(project) return #(project.tempo_markers or {}) end
    function api.DeleteTempoTimeSigMarker(project, index) table.remove(project.tempo_markers, index + 1); return true end
    function api.CountProjectMarkers(project) return #(project.markers or {}), #(project.markers or {}), 0 end
    function api.EnumProjectMarkers3(project, index)
        local marker = project.markers[index + 1]; return marker ~= nil, false, marker and marker.position or 0, 0, "marker", index
    end
    function api.DeleteProjectMarker(project, index) table.remove(project.markers, index + 1); return true end
    function api.GetCursorPositionEx(project) return project.cursor or 0 end
    function api.SetEditCurPos2(project, value) project.cursor = value end
    function api.GetSet_LoopTimeRange2(project, set, _, a, b)
        if set then project.loop_start, project.loop_end = a, b end
        return project.loop_start or 0, project.loop_end or 0
    end
    local chunks = {}
    function api.GetTrackStateChunk(track)
        local snapshot = { guid = track.guid, extra = track.extra, selected = track.selected, items = {} }
        for _, item in ipairs(track.project.items) do if item.track == track then
            local entry = { guid = item.guid, position = item.position, length = item.length, loop = item.loop, selected = item.selected, chunk = item.chunk, takes = {} }
            for _, take in ipairs(item.takes) do entry.takes[#entry.takes + 1] = { guid = take.guid, midi_hex = Midi.to_hex(take.midi),
                properties = Data.copy(take.properties), origin = take.origin, is_midi = take.is_midi } end
            snapshot.items[#snapshot.items + 1] = entry
        end end
        chunks[#chunks + 1] = snapshot
        return true, "<TRACK\nTRACKID " .. track.guid .. "\nSEL " .. (track.selected and "1" or "0") .. "\nEXTRA " .. (track.extra or "") .. "\n<ITEM\nFAKESTATE " .. #chunks .. "\n>\n>"
    end
    function api.SetTrackStateChunk(track, chunk)
        log("SetTrackStateChunk")
        local saved = chunks[tonumber(chunk:match("FAKESTATE (%d+)"))]
        if not saved then return false end
        track.guid, track.extra, track.selected = saved.guid, saved.extra, saved.selected
        for index = #track.project.items, 1, -1 do if track.project.items[index].track == track then table.remove(track.project.items, index) end end
        for _, entry in ipairs(saved.items) do
            local item = { guid = entry.guid, project = track.project, track = track, position = entry.position, length = entry.length,
                loop = entry.loop, selected = entry.selected, chunk = entry.chunk, takes = {} }
            for _, old in ipairs(entry.takes) do
                local take = { item = item, guid = old.guid, midi = assert(Midi.from_hex(old.midi_hex).data),
                    properties = Data.copy(old.properties), origin = old.origin, is_midi = old.is_midi }
                item.takes[#item.takes + 1] = take
                if api.editor and api.editor.take.guid == take.guid then api.editor.take = take end
            end
            track.project.items[#track.project.items + 1] = item
        end
        return true
    end
    function api.DeleteTrack(track)
        log("DeleteTrack")
        for index = #track.project.items, 1, -1 do if track.project.items[index].track == track then table.remove(track.project.items, index) end end
        for index, candidate in ipairs(track.project.tracks) do if candidate == track then table.remove(track.project.tracks, index); break end end
    end
    function api.InsertTrackAtIndex(index) api.new_track(api.current, "new-track-" .. index) end
    function api.CountSelectedTracks(project)
        local n = 0
        for _, track in ipairs(project.tracks) do if track.selected then n = n + 1 end end
        return n
    end
    function api.GetSelectedTrack(project, index)
        for _, track in ipairs(project.tracks) do
            if track.selected then
                if index == 0 then return track end
                index = index - 1
            end
        end
    end
    local serial = 0
    function api.CreateNewMIDIItemInProj(track, start, ending, qn)
        assert(qn and ending > start)
        serial = serial + 1
        local item = api.new_item(track.project, track, "item-"..serial, "take-"..serial, {id="blank",duration=ending-start,events={}})
        item.position, item.loop = api.TimeMap2_QNToTime(track.project, start), 1
        return item
    end
    function api.DeleteTrackMediaItem(track, item)
        for i, candidate in ipairs(track.project.items) do
            if candidate == item and item.track == track then table.remove(track.project.items,i); return true end
        end
        return false
    end
    local project = api.new_project("main-project")
    local track = api.new_track(project, "track-main")
    local item, take = api.new_item(project, track, "item-main", "take-main", Material.demo())
    item.selected = true
    api.fixture = { project = project, track = track, item = item, take = take }
    return api
end
return Fake
