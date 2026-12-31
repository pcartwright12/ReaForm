-- Native adapter. Requiring/constructing it performs no REAPER calls.
-- All application control is explicit through the injected API/host methods.
-- API reference: https://www.reaper.fm/sdk/reascript/reascripthelp.html
local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Ids = require("reaform.core.ids")
local Binding = require("reaform.core.midi_binding")
local Midi = require("reaform.core.midi_snapshot")
local Host = {}
local take_fields = { "D_STARTOFFS", "D_PLAYRATE", "D_PITCH", "D_VOL", "D_PAN", "B_PPITCH", "I_CHANMODE", "I_PITCHMODE" }
local function fail(code, message, metadata) return Data.fail("reaper_host." .. code, message, metadata) end

function Host.create(api, options)
    options = options or {}
    if type(api) ~= "table" then return fail("missing_api", "Provide the REAPER API table explicitly.") end
    local host, undo, undo_label, undo_projects = {}, false, nil, {}
    local listening
    local function project_identity(project)
        local count, value = api.GetProjExtState(project, "ReaForm", "project_identity")
        return count and count > 0 and value ~= "" and value or nil
    end
    local function project_for(id)
        local match, index = nil, 0
        while true do
            local project = api.EnumProjects(index, "")
            if not project then break end
            if project_identity(project) == id then
                if match then return nil, fail("ambiguous_project", "Multiple open projects share this binding identity.") end
                match = project
            end
            index = index + 1
        end
        if not match then return nil, fail("missing_project", "The bound REAPER project is not open.") end
        return match
    end
    local function locate(binding)
        local project, problem = project_for(binding.project_id)
        if not project then return nil, problem end
        for index = 0, api.CountMediaItems(project) - 1 do
            local item = api.GetMediaItem(project, index)
            local _, item_id = api.GetSetMediaItemInfo_String(item, "GUID", "", false)
            if item_id == binding.item_id then
                for take_index = 0, api.CountTakes(item) - 1 do
                    local take = api.GetMediaItemTake(item, take_index)
                    local _, take_id = api.GetSetMediaItemTakeInfo_String(take, "GUID", "", false)
                    if take_id == binding.take_id then
                        if not api.TakeIsMIDI(take) then return nil, fail("not_midi", "The bound take is no longer MIDI.") end
                        return { project = project, item = item, take = take }
                    end
                end
                return nil, fail("missing_take", "The bound MIDI take no longer exists.")
            end
        end
        return nil, fail("missing_item", "The bound MIDI item no longer exists.")
    end
    local function capture(binding)
        local located, problem = locate(binding)
        if not located then return problem end
        local project, item, take = located.project, located.item, located.take
        local success, bytes = api.MIDI_GetAllEvts(take)
        if not success then return fail("capture_failed", "MIDI event capture failed.") end
        local position = api.GetMediaItemInfo_Value(item, "D_POSITION")
        local length = api.GetMediaItemInfo_Value(item, "D_LENGTH")
        local start_qn, end_qn = api.TimeMap2_timeToQN(project, position), api.TimeMap2_timeToQN(project, position + length)
        local origin = api.MIDI_GetPPQPosFromProjQN(take, start_qn)
        local resolution = api.MIDI_GetPPQPosFromProjQN(take, start_qn + 1) - origin
        local properties = {}
        for _, name in ipairs(take_fields) do properties[name] = api.GetMediaItemTakeInfo_Value(take, name) end
        local snapshot = { project_id = binding.project_id, item_id = binding.item_id, take_id = binding.take_id,
            track_id = api.GetTrackGUID(api.GetMediaItem_Track(item)), position_beats = start_qn,
            length_beats = end_qn - start_qn, position_seconds = position, length_seconds = length,
            ticks_per_beat = resolution, origin_ppq = origin, midi_hex = Midi.to_hex(bytes),
            take_properties = properties, loop_source = api.GetMediaItemInfo_Value(item, "B_LOOPSRC") ~= 0 }
        if api.GetItemStateChunk then
            local chunk_ok, chunk = api.GetItemStateChunk(item, "", false)
            if chunk_ok then snapshot.item_chunk = chunk end
        end
        return Binding.validate_snapshot(snapshot, binding)
    end
    local function track_for(project, id)
        for index = 0, api.CountTracks(project) - 1 do
            local track = api.GetTrack(project, index)
            if api.GetTrackGUID(track) == id then return track end
        end
    end
    local creating_project
    local function begin_project(project)
        -- Creation already opened this project's undo block before the bind transaction.
        if project == creating_project then return end
        if not undo_projects[project] then api.Undo_BeginBlock2(project); undo_projects[project] = true end
    end
    local function shared_pool(located, snapshot)
        local pool = snapshot.item_chunk and snapshot.item_chunk:match("POOLEDEVTS%s+({[^}]+})")
        if not pool or not api.GetItemStateChunk then return false end
        for index = 0, api.CountMediaItems(located.project) - 1 do
            local item = api.GetMediaItem(located.project, index)
            if item ~= located.item then
                local ok, chunk = api.GetItemStateChunk(item, "", false)
                if ok and chunk:find("POOLEDEVTS%s+" .. pool:gsub("([^%w])", "%%%1")) then return true end
            end
        end
        return false
    end
    local function apply_snapshot(binding, desired, restoring)
        local located, problem = locate(binding)
        if not located then return problem end
        local validated = Binding.validate_snapshot(desired, binding)
        if not validated.ok then return validated end
        local current = capture(binding)
        if not current.ok then return current end
        if not restoring and (current.data.loop_source or shared_pool(located, current.data)) then
            return fail("shared_source", "Make looped/pooled MIDI independent before enabling write ownership.")
        end
        local target_track = track_for(located.project, desired.track_id)
        if not target_track then return fail("missing_track", "The recorded destination track does not exist.") end
        begin_project(located.project)
        if restoring and desired.item_chunk and api.SetItemStateChunk then
            if not api.SetItemStateChunk(located.item, desired.item_chunk, false) then return fail("restore_failed", "Item state restoration failed.") end
            located, problem = locate(binding)
            if not located then return problem end
        end
        if api.GetMediaItem_Track(located.item) ~= target_track and not api.MoveMediaItemToTrack(located.item, target_track) then return fail("move_failed", "Could not assign the recorded track.") end
        if desired.take_properties then
            for _, field in ipairs(take_fields) do
                if desired.take_properties[field] ~= nil and not api.SetMediaItemTakeInfo_Value(located.take, field, desired.take_properties[field]) then
                    return fail("take_property_failed", "Could not restore MIDI take properties.", { field = field })
                end
            end
        end
        local position = api.TimeMap2_QNToTime(located.project, desired.position_beats)
        local ending = api.TimeMap2_QNToTime(located.project, desired.position_beats + desired.length_beats)
        if not api.SetMediaItemInfo_Value(located.item, "D_POSITION", position)
            or not api.SetMediaItemInfo_Value(located.item, "D_LENGTH", ending - position) then return fail("geometry_failed", "Could not restore MIDI item position/duration.") end
        local raw = Midi.from_hex(desired.midi_hex)
        if not raw.ok then return raw end
        if not api.MIDI_SetAllEvts(located.take, raw.data) then return fail("write_failed", "MIDI replacement failed.") end
        -- Do not MIDI_Sort here: raw event order, flags, and auxiliary messages
        -- are part of the captured state and must survive exact restoration.
        if api.UpdateItemInProject then api.UpdateItemInProject(located.item) end
        return Result.ok(true)
    end
    function host.read(binding)
        local ok, result = pcall(capture, binding)
        return ok and result or fail("api_error", tostring(result))
    end
    function host.context(binding)
        local located, problem = locate(binding)
        return located and Result.ok(located) or problem
    end
    function host.listen(binding)
        local checked = Binding.validate(binding)
        if not checked.ok then return checked end
        local located, problem = locate(binding)
        if not located then return problem end
        if listening then
            local previous = project_for(listening.project_id)
            if previous == listening.project and api.GetPlayStateEx(previous) ~= 0 then
                return fail("listening_active", "Stop the current listening pass before starting another.")
            end
            listening = nil
        end
        if api.GetActiveTake(located.item) ~= located.take then
            return fail("inactive_take", "Make the linked take active before listening to this realization.")
        end
        if api.GetPlayStateEx(located.project) ~= 0 then
            return fail("transport_active", "Stop the linked project's transport before starting a listening pass.")
        end
        local position = api.GetMediaItemInfo_Value(located.item, "D_POSITION")
        api.SetEditCurPos2(located.project, position, false, false)
        api.OnPlayButtonEx(located.project)
        listening = { project = located.project, project_id = binding.project_id }
        return Result.ok({ project_id = binding.project_id, item_id = binding.item_id })
    end
    function host.stop_listening()
        if not listening then return Result.ok(false) end
        local project = project_for(listening.project_id)
        local started = listening; listening = nil
        -- Never stop an unrelated active tab, a replacement project, or a recording.
        if project == started.project and api.GetPlayStateEx(project) & 4 == 0 then api.OnStopButtonEx(project) end
        return Result.ok(true)
    end
    function host.project_context(project_id)
        local project, problem = project_for(project_id)
        return project and Result.ok(project) or problem
    end
    function host.change_signature(bindings)
        local counts, projects = {}, {}
        for _, binding in ipairs(bindings) do
            if not projects[binding.project_id] then
                local project = project_for(binding.project_id)
                projects[binding.project_id] = true
                counts[binding.project_id] = project and api.GetProjectStateChangeCount(project) or "missing"
            end
        end
        return Data.canonical(counts)
    end
    function host.set_workspace(provider) options.workspace = provider end
    function host.cancel_action(receipt)
        if not options.workspace or type(options.workspace.cancel) ~= "function" then return fail("workspace_required", "No pending workspace provider is configured.") end
        local original = api.EnumProjects(-1, "")
        local success, result = pcall(options.workspace.cancel, receipt)
        if original then api.SelectProjectInstance(original) end
        return success and result or fail("workspace_failed", tostring(result))
    end
    function host.begin_undo(label)
        if undo then return fail("nested_undo", "A composition write is already active.") end
        undo, undo_label, undo_projects = true, label, {}
        return Result.ok(true)
    end
    function host.end_undo(committed)
        for project in pairs(undo_projects) do api.Undo_EndBlock2(project, undo_label or "ReaForm recovery", -1) end
        undo, undo_projects = false, {}
        if api.UpdateArrange then api.UpdateArrange() end
        return Result.ok({ committed = committed })
    end
    function host.write(binding, desired, before)
        if not undo then return fail("undo_required", "MIDI writes require an application transaction.") end
        if not binding.writable then return fail("not_writable", "MIDI replacement is not authorized by this binding.") end
        local now = host.read(binding)
        if not now.ok then return now end
        if not Binding.equal(now.data, before) then return fail("external_change", "MIDI changed immediately before replacement.") end
        if not Binding.owned_equal(binding, desired, desired) then return fail("invalid_snapshot", "Invalid target snapshot.") end
        -- The application constructs desired snapshots by changing owned fields
        -- only. Enforce the same boundary for direct adapter callers.
        if not binding.ownership.contents and (not Data.equal(Midi.semantic(desired.midi_hex).data, Midi.semantic(before.midi_hex).data)
            or not Data.equal(desired.take_properties, before.take_properties)) then return fail("outside_ownership", "This binding does not own MIDI contents.") end
        if not binding.ownership.duration and desired.length_beats ~= before.length_beats
            or not binding.ownership.position and desired.position_beats ~= before.position_beats
            or not binding.ownership.track and desired.track_id ~= before.track_id then return fail("outside_ownership", "Requested item edits exceed binding ownership.") end
        return apply_snapshot(binding, desired, false)
    end
    function host.restore(binding, before)
        local own_undo = not undo
        if own_undo then host.begin_undo("Recover linked MIDI") end
        local ok, result = pcall(apply_snapshot, binding, before, true)
        if own_undo then host.end_undo(false) end
        return ok and result or fail("api_error", tostring(result))
    end
    local function binding_for(project, item, node_id, role, ownership)
        local take = api.GetActiveTake(item)
        if not take or not api.TakeIsMIDI(take) then return fail("not_midi", "The selected active take must be MIDI.") end
        if api.GetMediaItemInfo_Value(item, "B_LOOPSRC") ~= 0 then return fail("looped_source", "Unloop the selected MIDI item before linking it.") end
        local project_id = project_identity(project)
        if not project_id then
            project_id = api.genGuid and api.genGuid() or Ids.generate("reaper_project")
            if api.SetProjExtState(project, "ReaForm", "project_identity", project_id) <= 0 then return fail("identity_failed", "Could not persist the project binding identity.") end
        end
        local _, item_id = api.GetSetMediaItemInfo_String(item, "GUID", "", false)
        local _, take_id = api.GetSetMediaItemTakeInfo_String(take, "GUID", "", false)
        return Binding.validate({ id = Ids.generate("binding"), node_id = node_id, role = role,
            project_id = project_id, item_id = item_id, take_id = take_id, writable = role == "output",
            ownership = ownership or { contents = true, duration = true, position = false, track = false } })
    end
    function host.binding_from_selected(node_id, role, ownership)
        local project = api.EnumProjects(-1, "")
        if not project or api.CountSelectedMediaItems(project) ~= 1 then return fail("selection", "Select exactly one MIDI item to link.") end
        return binding_for(project, api.GetSelectedMediaItem(project, 0), node_id, role, ownership)
    end
    function host.create_output(node_id, duration, target, bind)
        if creating_project or undo then return fail("busy", "A MIDI write is already active.") end
        if type(duration) ~= "number" or not (duration > 0 and duration < math.huge) then
            return fail("duration", "Connect material with a positive duration first.")
        end
        local project = api.EnumProjects(-1, "")
        if not project then return fail("missing_project", "Open a REAPER project first.") end
        local track, item
        if target == "selected" then
            if api.CountSelectedTracks(project) == 1 then track = api.GetSelectedTrack(project, 0) end
            if not track then return fail("track_selection", "Select exactly one non-master track in REAPER.") end
        elseif target ~= "new" then return fail("track_target", "Choose a selected or new track.") end
        local start = api.TimeMap2_timeToQN(project, api.GetCursorPositionEx(project))
        api.Undo_BeginBlock2(project)
        creating_project = project
        local success, result = pcall(function()
            if target == "new" then
                local index = api.CountTracks(project)
                api.InsertTrackAtIndex(index, false)
                track = api.GetTrack(project, index)
                if not track then return fail("create_track", "Could not append a track.") end
            end
            item = api.CreateNewMIDIItemInProj(track, start, start + duration, true)
            if not item or not api.SetMediaItemInfo_Value(item, "B_LOOPSRC", 0) then
                return fail("create_item", "Could not create an independent MIDI item.")
            end
            local binding = binding_for(project, item, node_id, "output")
            if not binding.ok then return binding end
            return bind(binding.data)
        end)
        creating_project = nil
        if not success then result = fail("api_error", tostring(result)) end
        -- Recovery snapshots still need their original item and take identities.
        if not result.ok and result.errors[1].code ~= "write.recovery_required" then
            local cleaned, removed = pcall(function()
                if target == "new" and track then api.DeleteTrack(track); return true end
                return not item or api.DeleteTrackMediaItem(track, item)
            end)
            if not cleaned or not removed then result = fail("cleanup", "Link failed. Check REAPER for an unlinked MIDI item.") end
        end
        api.Undo_EndBlock2(project, "ReaForm: create and link MIDI output", -1)
        api.UpdateArrange()
        return result
    end
    function host.resolve_action(reference)
        local command = type(reference.identifier) == "number" and reference.identifier or api.NamedCommandLookup(reference.identifier)
        if not command or command <= 0 then return fail("missing_action", "Referenced REAPER action is unavailable.") end
        local section = reference.section == "midi" and 32060 or 0
        local label = api.kbd_getTextFromCmd and api.kbd_getTextFromCmd(command, section) or tostring(reference.identifier)
        local basis = { identifier = reference.identifier, section = reference.section, label = label,
            application_version = api.GetAppVersion and api.GetAppVersion() or "unknown" }
        if reference.script_path then
            local file = io.open(reference.script_path, "rb")
            if not file then return fail("missing_script", "The action's recorded script path is unavailable.") end
            basis.script_checksum = Data.fingerprint(file:read("*a")); file:close()
        end
        return Result.ok({ command_id = command, label = label, fingerprint = Data.fingerprint(basis), basis = basis })
    end
    function host.run_isolated(reference, material, execution)
        execution = execution or {}
        local workspace = options.workspace
        if not workspace or type(workspace.run) ~= "function" then
            return fail("workspace_required", "Live actions require an isolated workspace provider; the linked project is never used as an action scratchpad.")
        end
        if type(workspace.binding) == "function" then
            local target = workspace.binding()
            for _, protected in ipairs(execution.protected_project_ids or {}) do
                if target.project_id == protected then return fail("protected_project", "A composition's linked project cannot be used as its action workspace.") end
            end
        end
        local original_project = api.EnumProjects(-1, "")
        local resolved = host.resolve_action(reference)
        if not resolved.ok then return resolved end
        local dispatched, dispatch_error = 0, nil
        local function dispatch(context)
            for _, protected in ipairs(execution.protected_project_ids or {}) do
                local project = project_for(protected)
                if context and context.project == project then
                    dispatch_error = fail("protected_project", "Action workspace belongs to protected linked material.")
                    return dispatch_error
                end
            end
            if type(context) ~= "table" or context.isolated ~= true or not context.project
                or context.project == original_project or api.EnumProjects(-1, "") ~= context.project then
                dispatch_error = fail("workspace_not_isolated", "Action target must be an explicitly isolated, active project workspace.")
                return dispatch_error
            end
            if reference.section == "midi" then
                if not context.editor or not context.take or api.MIDIEditor_GetTake(context.editor) ~= context.take then
                    dispatch_error = fail("workspace_editor", "The workspace MIDI editor must target the staged take.")
                    return dispatch_error
                end
                api.MIDIEditor_OnCommand(context.editor, resolved.data.command_id)
            else api.Main_OnCommandEx(resolved.data.command_id, 0, context.project) end
            dispatched = dispatched + 1
            return Result.ok(true)
        end
        local success, result = pcall(workspace.run, reference, Data.copy(material), Data.copy(execution or {}), dispatch)
        if original_project then api.SelectProjectInstance(original_project) end
        if not success then return fail("workspace_failed", tostring(result)) end
        if type(result) ~= "table" or not result.ok then return type(result) == "table" and result or fail("workspace_failed", "Workspace did not return a Result.") end
        if dispatch_error then return dispatch_error end
        if not result.data.resumed and dispatched == 0 then return fail("workspace_not_executed", "Workspace returned a result without dispatching its referenced action.") end
        if result.data.pending then return result end
        if result.data.completed ~= true then return fail("incomplete_capture", "Workspace must explicitly confirm action completion before output capture.") end
        return result
    end
    return Result.ok(host)
end
return Host
