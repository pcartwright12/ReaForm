-- Explicitly configured, single-track scratch project. This module never
-- creates/closes projects or chooses the user's active composition as scratch.
local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Ids = require("reaform.core.ids")
local Midi = require("reaform.core.midi_snapshot")
local Binding = require("reaform.core.midi_binding")
local Native = require("reaper.midi_host")
local File = require("reaform.core.document_file")
local Persistence = require("reaform.core.persistence")
local Workspace = {}
local function fail(code, message, details) return Data.fail("workspace." .. code, message, details) end
local function skeleton(chunk)
    local result, depth = {}, 0
    for line in (chunk .. "\n"):gmatch("(.-)\r?\n") do
        if depth == 0 and line:match("^%s*<ITEM[%s>]*$") then depth = 1
        elseif depth > 0 then
            if line:match("^%s*<") then depth = depth + 1 elseif line:match("^%s*>%s*$") then depth = depth - 1 end
        else result[#result + 1] = line end
    end
    return table.concat(result, "\n")
end
function Workspace.create(api, binding, options)
    options = options or {}
    local validated = Binding.validate(binding)
    if not validated.ok then return validated end
    if not binding.writable or binding.role ~= "output" or not binding.ownership.contents or not binding.ownership.duration then
        return fail("ownership_required", "A scratch binding must explicitly own MIDI contents and duration.")
    end
    local native = Native.create(api)
    if not native.ok then return native end
    native = native.data
    local provider, active, cancelled, completed = {}, nil, {}, {}
    local source = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/")
    local directory = source:match("^(.*)/[^/]+$") or "reaper"
    local journal_path = options.journal_path or directory .. "/../composition_state_workspace_" .. Data.fingerprint(binding) .. ".json"
    if File.exists(journal_path) then
        local loaded = File.load(journal_path)
        if not loaded.ok then return loaded end
        if type(loaded.data) ~= "table" or loaded.data.schema_version ~= 1 or loaded.data.kind ~= "action_workspace" then
            return fail("invalid_journal", "Scratch workspace journal has an unsupported format.")
        end
        if loaded.data.phase ~= "idle" then active = loaded.data.job end
        cancelled = loaded.data.cancelled or {}
        completed = loaded.data.completed or {}
        if type(cancelled) ~= "table" or type(completed) ~= "table" or active and (type(active) ~= "table" or not Data.equal(active.binding, binding)
            or type(active.track_chunk) ~= "string" or not Binding.validate_snapshot(active.before, binding).ok) then
            return fail("invalid_journal", "Scratch recovery journal does not match this workspace.")
        end
        for ticket, record in pairs(completed) do
            if type(ticket) ~= "string" or type(record) ~= "table" or type(record.cleaned) ~= "boolean"
                or type(record.result) ~= "table" or not require("reaform.core.material").validate(record.result.material).ok then
                return fail("invalid_journal", "Invalid cached action result in the scratch journal.")
            end
        end
    end
    local function persist(phase, job)
        return File.save(journal_path, { schema_version = 1, kind = "action_workspace", phase = phase,
            job = Data.copy(job), cancelled = Data.copy(cancelled), completed = Data.copy(completed) })
    end
    local function owner(project)
        local _, text = api.GetProjExtState(project, "ReaForm", "workspace_owner")
        if not text or text == "" then return nil end
        local parsed = Persistence.decode_value(text)
        return parsed.ok and type(parsed.data) == "table" and parsed.data or { ticket = "unrecognized" }
    end
    local function scene(project)
        local start, ending = api.GetSet_LoopTimeRange2(project, false, false, 0, 0, false)
        local _, parameters = api.GetProjExtState(project, "ReaForm", "action_parameters")
        return { bpm = api.Master_GetTempo(), tempo_markers = api.CountTempoTimeSigMarkers(project),
            project_markers = select(1, api.CountProjectMarkers(project)), cursor = api.GetCursorPositionEx(project),
            loop_start = start, loop_end = ending, action_parameters = parameters }
    end
    local function restore(job)
        local project_result = native.project_context(binding.project_id)
        if not project_result.ok then return project_result end
        local project = project_result.data
        local claimed = owner(project)
        local current = native.read(binding)
        if claimed and claimed.ticket ~= job.ticket then return fail("other_owner", "Another action owns the scratch workspace.") end
        if not claimed and current.ok and not Binding.equal(current.data, job.before) then
            return fail("ownership_lost", "Scratch state changed after its ownership claim was removed.", { receipt = job })
        end
        job.after_capture = current.ok and current.data or nil
        local persisted = persist("recovering", job)
        if not persisted.ok then return persisted end
        api.SelectProjectInstance(project)
        local keep
        for index = api.CountTracks(project) - 1, 0, -1 do
            local track = api.GetTrack(project, index)
            if api.GetTrackGUID(track) == job.track_id then keep = track else api.DeleteTrack(track) end
        end
        if not keep then api.InsertTrackAtIndex(0, false); keep = api.GetTrack(project, 0) end
        if not api.SetTrackStateChunk(keep, job.track_chunk, false) then return fail("restore_failed", "Scratch track restoration failed.", { receipt = job }) end
        for index = api.CountTempoTimeSigMarkers(project) - 1, 0, -1 do api.DeleteTempoTimeSigMarker(project, index) end
        api.SetCurrentBPM(project, job.scene.bpm, false)
        while select(1, api.CountProjectMarkers(project)) > 0 do
            local _, is_region, _, _, _, marker_index = api.EnumProjectMarkers3(project, 0)
            if not api.DeleteProjectMarker(project, marker_index, is_region) then return fail("restore_failed", "Scratch marker restoration failed.", { receipt = job }) end
        end
        api.SetEditCurPos2(project, job.scene.cursor, false, false)
        api.GetSet_LoopTimeRange2(project, true, false, job.scene.loop_start, job.scene.loop_end, false)
        api.SetProjExtState(project, "ReaForm", "action_parameters", job.scene.action_parameters or "")
        local captured = native.read(binding)
        if not captured.ok or not Binding.equal(captured.data, job.before) then
            return fail("restore_failed", "Scratch MIDI preimage did not restore exactly.", { receipt = job })
        end
        api.SetProjExtState(project, "ReaForm", "workspace_owner", "")
        return persist("idle", job)
    end
    local function pending(job, resumed)
        return Result.ok({ pending = true, ticket = job.ticket, workspace_receipt = Data.copy(job), resumed = resumed == true })
    end
    local function finish(job, material, resumed)
        local context = native.context(binding)
        local output, outside = nil, {}
        if context.ok then
            local ctx = context.data
            api.SelectProjectInstance(ctx.project)
            local current_scene = scene(ctx.project)
            if api.CountTracks(ctx.project) ~= 1 or api.CountMediaItems(ctx.project) ~= 1 or api.CountTakes(ctx.item) ~= 1 then outside[#outside + 1] = "workspace_structure" end
            local track = api.GetMediaItem_Track(ctx.item)
            local success, chunk = api.GetTrackStateChunk(track, "", false)
            if not success or skeleton(chunk) ~= (job.scope_track_chunk or skeleton(job.track_chunk)) then outside[#outside + 1] = "track_state" end
            if current_scene.bpm ~= job.scene.bpm or current_scene.tempo_markers ~= 0 or current_scene.project_markers ~= 0 then outside[#outside + 1] = "project_timing_or_markers" end
            local captured = native.read(binding)
            if captured.ok then
                local converted = Midi.material(captured.data, material.id, material)
                if converted.ok then output = converted.data end
            end
        else outside[#outside + 1] = "workspace_item_missing" end
        local result_data
        if output then
            output.position = material.position
            result_data = { completed = true, resumed = resumed == true, material = output, outside_scope = outside,
                metadata = { workspace_binding = Data.copy(binding), before = job.before,
                    action = job.reference, environment = job.scene } }
            local after = native.read(binding)
            result_data.metadata.after = after.ok and after.data or nil
            completed[job.ticket] = { result = Data.copy(result_data), cleaned = false }
            local persisted = persist("captured", job)
            if not persisted.ok then return persisted end
        end
        local restored = restore(job)
        active = nil
        if not restored.ok then return restored end
        if not output then return fail("capture_failed", "Action did not leave a capturable MIDI realization.", { outside_scope = outside, receipt = job }) end
        completed[job.ticket].cleaned = true
        local persisted = persist("idle", job)
        if not persisted.ok then return persisted end
        return Result.ok(result_data)
    end
    local function run(reference, material, execution, dispatch)
        local receipt = execution.resume_receipt
        if active and not receipt then return fail("busy", "Finish or cancel the pending scratch action before starting another action.", { active_ticket = active.ticket }) end
        local job = receipt and receipt.workspace_receipt or active
        if job then
            if cancelled[job.ticket] then return fail("cancelled", "This pending workspace action was cancelled.") end
            if not Data.equal(job.binding, binding) then return fail("wrong_workspace", "Pending action belongs to another scratch workspace.") end
            local comparable = Data.copy(reference); comparable.expected_fingerprint = nil
            local previous = Data.copy(job.reference); previous.expected_fingerprint = nil
            if job.input_fingerprint ~= Data.fingerprint(material) or not Data.equal(comparable, previous) then
                if completed[job.ticket] and completed[job.ticket].cleaned then return fail("superseded", "The completed result belongs to different source material or action settings.") end
                local restored = restore(job); active = nil
                if not restored.ok then return restored end
                return fail("superseded", "Source or action settings changed while the action was awaiting completion.", { receipt = job })
            end
            if completed[job.ticket] then
                if not completed[job.ticket].cleaned then
                    local restored = restore(job)
                    if not restored.ok then return restored end
                    completed[job.ticket].cleaned = true; active = nil
                    local persisted = persist("idle", job); if not persisted.ok then return persisted end
                end
                local result = Data.copy(completed[job.ticket].result); result.resumed = true
                return Result.ok(result)
            end
            local project = native.project_context(binding.project_id)
            local claimed = project.ok and owner(project.data)
            if not claimed or claimed.ticket ~= job.ticket then return fail("ticket_not_active", "The pending scratch action is no longer active.") end
            if not execution.interactive then return pending(job, true) end
            return finish(job, material, true)
        end
        local context = native.context(binding)
        if not context.ok then return context end
        local ctx = context.data
        local original_project = api.EnumProjects(-1, "")
        if ctx.project == original_project then return fail("not_isolated", "Activate the composition project before using its separate scratch project.") end
        api.SelectProjectInstance(ctx.project)
        if api.CountTracks(ctx.project) ~= 1 or api.CountMediaItems(ctx.project) ~= 1 or api.CountTakes(ctx.item) ~= 1 then
            return fail("not_empty_workspace", "Use a dedicated scratch project containing one track and one MIDI take.")
        end
        if api.GetPlayStateEx and api.GetPlayStateEx(ctx.project) ~= 0 then return fail("playing", "Stop the scratch project before executing an action.") end
        local before_scene = scene(ctx.project)
        if before_scene.tempo_markers ~= 0 or before_scene.project_markers ~= 0 then return fail("workspace_timing", "The initial scratch project must have no tempo markers or project markers.") end
        if owner(ctx.project) then return fail("other_owner", "Another action already owns this scratch project.") end
        local success, chunk = api.GetTrackStateChunk(api.GetMediaItem_Track(ctx.item), "", false)
        if not success then return fail("capture_failed", "Could not capture the scratch track before execution.") end
        local before = native.read(binding)
        if not before.ok then return before end
        job = { ticket = Ids.generate("workspace_action"), binding = Data.copy(binding), track_id = before.data.track_id,
            track_chunk = chunk, before = before.data, scene = before_scene, reference = Data.copy(reference), input_fingerprint = Data.fingerprint(material) }
        active = job
        local persisted = persist("prepared", job)
        if not persisted.ok then active = nil; return persisted end
        local claim = Persistence.encode_value({ ticket = job.ticket, journal_path = journal_path })
        if not claim.ok or api.SetProjExtState(ctx.project, "ReaForm", "workspace_owner", claim.data) <= 0 then
            active = nil; return fail("ownership_failed", "Could not claim the scratch project for this action.")
        end
        local staged = Binding.desired(binding, before.data, material)
        if not staged.ok then local recovered = restore(job); active = nil; return recovered.ok and staged or recovered end
        -- Scratch content begins at its own item position. Composition placement
        -- is restored on the returned material rather than moving the scratch.
        staged.data.position_beats = before.data.position_beats
        staged.data.track_id = before.data.track_id
        local begun = native.begin_undo("Stage ReaForm action input")
        if not begun.ok then local recovered = restore(job); active = nil; return recovered.ok and begun or recovered end
        local written = native.write(binding, staged.data, before.data)
        native.end_undo(written.ok)
        if not written.ok then local recovered = restore(job); active = nil; return recovered.ok and written or recovered end
        ctx = native.context(binding).data
        api.SelectAllMediaItems(ctx.project, false)
        api.SetMediaItemSelected(ctx.item, true)
        if api.SetOnlyTrackSelected then api.SetOnlyTrackSelected(api.GetMediaItem_Track(ctx.item)) end
        if api.SetActiveTake then api.SetActiveTake(ctx.take) end
        local start = api.TimeMap2_QNToTime(ctx.project, before.data.position_beats)
        local ending = api.TimeMap2_QNToTime(ctx.project, before.data.position_beats + material.duration)
        api.SetEditCurPos2(ctx.project, start, false, false)
        api.GetSet_LoopTimeRange2(ctx.project, true, false, start, ending, false)
        local parameters = Persistence.encode_value(reference.parameters or {})
        if not parameters.ok then local recovered = restore(job); active = nil; return recovered.ok and parameters or recovered end
        api.SetProjExtState(ctx.project, "ReaForm", "action_parameters", parameters.data)
        -- Establish scope after our own staging/selection changes. Comparing
        -- against the original track would misclassify app-selected tracks as
        -- an action's out-of-scope modification.
        local scoped, staged_chunk = api.GetTrackStateChunk(api.GetMediaItem_Track(ctx.item), "", false)
        if not scoped then local recovered = restore(job); return recovered.ok and fail("capture_failed", "Could not capture staged action scope.") or recovered end
        job.scope_track_chunk = skeleton(staged_chunk)
        local staged_journal = persist("prepared", job)
        if not staged_journal.ok then local recovered = restore(job); return recovered.ok and staged_journal or recovered end
        local editor = reference.section == "midi" and api.MIDIEditor_GetActive() or nil
        local executed = dispatch({ isolated = true, project = ctx.project, item = ctx.item, take = ctx.take, editor = editor })
        if not executed.ok then local recovered = restore(job); active = nil; return recovered.ok and executed or recovered end
        if reference.completion == "external" or type(reference.identifier) == "string" and reference.completion ~= "synchronous" then
            return pending(job, false)
        end
        local result = finish(job, material, false)
        if result.ok then result.data.material.position = material.position end
        return result
    end
    function provider.run(reference, material, execution, dispatch)
        local success, result = pcall(run, reference, material, execution or {}, dispatch)
        if success then return result end
        local job, recovery = active, nil
        if job then
            local restored, recovered = pcall(restore, job)
            recovery = restored and recovered or fail("restore_failed", tostring(recovered), { receipt = job })
            if restored and recovered.ok then active = nil end
        end
        return fail("execution_failed", tostring(result), { receipt = job, recovery = recovery and recovery.errors })
    end
    function provider.cancel(receipt)
        local job = receipt and (receipt.workspace_receipt or receipt.binding and receipt) or active
        if not job then return Result.ok(true) end
        cancelled[job.ticket] = true
        local result = restore(job)
        if result.ok then active = nil; return Result.ok({ cancelled = true, receipt = Data.copy(job) }) end
        cancelled[job.ticket] = nil
        return result
    end
    function provider.journal_path() return journal_path end
    function provider.binding() return Data.copy(binding) end
    function provider.status() return { active = Data.copy(active), journal_path = journal_path } end
    return Result.ok(provider)
end
Workspace.skeleton = skeleton
return Workspace
