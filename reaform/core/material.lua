local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Validation = require("reaform.utils.validation")
local Ids = require("reaform.core.ids")
local Material = {}
Material.MAX_EVENTS = 100000
local function fail(code, message, details) return Data.fail("material." .. code, message, details) end
function Material.validate(value)
    local safe = Data.check(value)
    if not safe.ok then return safe end
    if type(value) ~= "table" or type(value.id) ~= "string" or value.id == ""
        or type(value.duration) ~= "number" or value.duration < 0 or not Validation.is_array(value.events) then
        return fail("invalid", "Material requires an identity, nonnegative duration in beats, and events.")
    end
    if #value.events > Material.MAX_EVENTS then return fail("event_limit", "Material exceeds the current 100000-event processing limit.") end
    local seen = {}
    for _, event in ipairs(value.events) do
        if type(event) ~= "table" or type(event.id) ~= "string" or event.id == "" or seen[event.id]
            or type(event.kind) ~= "string" or type(event.start) ~= "number"
            or event.duration ~= nil and (type(event.duration) ~= "number" or event.duration < 0) then
            return fail("invalid_event", "Events require distinct identities, a kind, and musical timing.")
        end
        seen[event.id] = true
        if event.flags ~= nil and (type(event.flags) ~= "number" or event.flags % 1 ~= 0 or event.flags < 0 or event.flags > 255) then
            return fail("invalid_flags", "MIDI flags must be a byte value.")
        end
        if event.kind == "midi" and (type(event.message_hex) ~= "string" or #event.message_hex % 2 ~= 0 or event.message_hex:find("[^%x]")) then
            return fail("invalid_message", "Opaque MIDI events require valid hex messages.")
        end
        if event.kind == "note" then
            for _, field in ipairs({ "pitch", "velocity", "channel" }) do
                local number = event[field]
                if (field == "pitch" or number ~= nil) and (type(number) ~= "number" or number % 1 ~= 0 or number < 0 or number > (field == "channel" and 15 or 127)) then
                    return fail("invalid_note", "Invalid note " .. field .. ".")
                end
            end
            if event.duration == nil then return fail("invalid_note", "Notes require a duration.") end
        end
    end
    return Result.ok(Data.copy(value))
end
function Material.demo()
    return { id = "motif", duration = 4, events = {
        { id = "note_a", kind = "note", start = 0, duration = 1, pitch = 60, velocity = 90, channel = 0 },
        { id = "note_b", kind = "note", start = 1, duration = 1, pitch = 64, velocity = 90, channel = 0 },
        { id = "note_c", kind = "note", start = 2, duration = 2, pitch = 67, velocity = 90, channel = 0 },
    } }
end
function Material.realize(input, node_id, scale, repeats)
    scale, repeats = scale or 1, repeats or 1
    if type(scale) ~= "number" or scale <= 0 or type(repeats) ~= "number" or repeats < 1 or repeats % 1 ~= 0 or repeats > 10000 then
        return fail("invalid_relation", "Duration scale must be positive and repeats must be an integer from 1 to 10000.")
    end
    if #input.events * repeats > Material.MAX_EVENTS then return fail("event_limit", "Relationship expansion exceeds the current event limit.") end
    local output = Data.copy(input)
    output.id, output.duration, output.events, output.source_material_id = node_id, input.duration * scale * repeats, {}, input.id
    for occurrence = 1, repeats do
        for _, original in ipairs(input.events) do
            local event = Data.copy(original)
            event.id = node_id .. "/" .. occurrence .. "/" .. original.id
            event.source_event_id = original.id
            event.start = original.start * scale + (occurrence - 1) * input.duration * scale
            if event.duration then event.duration = event.duration * scale end
            output.events[#output.events + 1] = event
        end
    end
    return Material.validate(output)
end
local function shared_signature(inputs)
    local key=inputs[1] and inputs[1].material.key_signature
    for _,entry in ipairs(inputs) do if entry.material.key_signature~=key then return nil end end
    return key
end
function Material.sequence(inputs, node_id)
    local count = 0
    for _, entry in ipairs(inputs) do count = count + #entry.material.events end
    if count > Material.MAX_EVENTS then return fail("event_limit", "Arrangement expansion exceeds the current event limit.") end
    local output = { id = node_id, duration = 0, position = inputs[1] and inputs[1].material.position, events = {} }
    output.key_signature = shared_signature(inputs)
    output.take_properties = inputs[1] and Data.copy(inputs[1].material.take_properties)
    for _, entry in ipairs(inputs) do
        local gap = entry.gap_before or 0
        if type(gap) ~= "number" or gap < 0 then return fail("invalid_gap", "Silence must be nonnegative beats.") end
        output.duration = output.duration + gap
        if not Data.equal(output.take_properties, entry.material.take_properties) then
            return fail("incompatible_take_properties", "Normalize differing take performance properties through an action before merging these materials.")
        end
        for _, original in ipairs(entry.material.events) do
            local event = Data.copy(original)
            event.id = node_id .. "/" .. entry.edge_id .. "/" .. original.id
            event.source_event_id = original.id
            event.start = event.start + output.duration
            output.events[#output.events + 1] = event
        end
        output.duration = output.duration + entry.material.duration
    end
    return Material.validate(output)
end
function Material.parallel(inputs, node_id)
    local count = 0; for _, input in ipairs(inputs) do count = count + #input.material.events end
    if count > Material.MAX_EVENTS then return fail("event_limit", "Combined voices exceed the event limit.") end
    local ordinal = {}
    local reference
    for _, input in ipairs(inputs) do if #input.material.events > 0 then reference = input.material; break end end
    local output = { id = node_id, duration = 0, events = {}, position = inputs[1] and inputs[1].material.position,
        take_properties = reference and Data.copy(reference.take_properties) }
    output.key_signature = shared_signature(inputs)
    for _, input in ipairs(inputs) do
        if #input.material.events > 0 and not Data.equal(output.take_properties, input.material.take_properties) then
            return fail("incompatible_take_properties", "Normalize differing take properties before combining voices.")
        end
        output.duration = math.max(output.duration, input.material.duration)
        for _, original in ipairs(input.material.events) do
            local event = Data.copy(original)
            event.id, event.source_event_id, event.voice_id = node_id .. "/" .. input.edge_id .. "/" .. original.id, original.id, input.material.id
            output.events[#output.events + 1] = event
            ordinal[event.id] = #output.events
        end
    end
    table.sort(output.events, function(a, b) if a.start ~= b.start then return a.start < b.start end; return ordinal[a.id] < ordinal[b.id] end)
    return Material.validate(output)
end
-- Common clip operations are independent of a tonal ruleset. Opaque MIDI is
-- retained; time reversal pairs note-on/off events before changing their time.
function Material.variation(input, node_id, operation, skipPitch)
    if operation.bypass then return Material.realize(input, node_id, 1, 1) end
    local transformed, pairs_by_on, pending = Data.copy(input), {}, {}
    if operation.retrograde or operation.inversion_axis or (operation.transpose or 0)~=0 then
        for _,event in ipairs(transformed.events) do event.figure=nil end
    end
    local chronological, ordinal = {}, {}
    for index, event in ipairs(transformed.events) do chronological[#chronological + 1] = event; ordinal[event.id] = index end
    table.sort(chronological, function(a, b) if a.start ~= b.start then return a.start < b.start end; return ordinal[a.id] < ordinal[b.id] end)
    local first, last
    for _, event in ipairs(chronological) do
        if event.kind == "note" then
            first, last = math.min(first or event.start, event.start), math.max(last or 0, event.start + event.duration)
        elseif event.kind == "midi" and #event.message_hex >= 6 then
            local status, pitch, velocity = tonumber(event.message_hex:sub(1, 2), 16), tonumber(event.message_hex:sub(3, 4), 16), tonumber(event.message_hex:sub(5, 6), 16)
            local kind = status & 0xF0
            local key = (status & 15) .. "/" .. pitch
            if kind == 0x90 and velocity > 0 then
                pending[key] = pending[key] or {}; pending[key][#pending[key] + 1] = event
                first = math.min(first or event.start, event.start)
            elseif kind == 0x80 or kind == 0x90 and velocity == 0 then
                local on = pending[key] and table.remove(pending[key], 1)
                if on then pairs_by_on[on.id] = { on = on, off = event }; last = math.max(last or 0, event.start)
                elseif operation.retrograde then return fail("unpaired_note", "Retrograde requires paired MIDI note events.") end
            end
        end
    end
    if operation.retrograde then
        for _, notes in pairs(pending) do if #notes > 0 then return fail("unpaired_note", "Retrograde requires paired MIDI note events.") end end
    end
    local trim = operation.trim_start and first or 0; trim = trim or 0
    local ending = operation.trim_end and last or transformed.duration; ending = ending or transformed.duration
    transformed.duration = math.max(0, ending - trim)
    for _, event in ipairs(transformed.events) do event.start = event.start - trim end
    if operation.retrograde then
        local paired = {}
        for _, pair in pairs(pairs_by_on) do
            local start, finish = pair.on.start, pair.off.start
            pair.on.start, pair.off.start = transformed.duration - finish, transformed.duration - start
            paired[pair.on.id], paired[pair.off.id] = true, true
        end
        for _, event in ipairs(transformed.events) do
            if not paired[event.id] then
                if event.kind == "midi" and event.message_hex == "" then event.start = transformed.duration
                else event.start = transformed.duration - event.start - (event.duration or 0) end
            end
        end
    end
    local function pitch(value)
        if operation.inversion_axis ~= nil then value = 2 * operation.inversion_axis - value end
        value = value + (operation.transpose or 0)
        if value < 0 or value > 127 or value % 1 ~= 0 then return nil end
        return value
    end
    for _, event in ipairs(transformed.events) do
        if skipPitch and skipPitch[event.id] then
            -- Excluded notes can be outside the range of the selected transposition.
        elseif event.kind == "note" then
            local value = pitch(event.pitch); if not value then return fail("pitch_range", "This clip transformation exceeds the MIDI pitch range.") end
            if event.pitch~=value then event.spelling=nil; transformed.key_signature=nil end
            event.pitch = value
        elseif event.kind == "midi" and #event.message_hex >= 6 then
            local status = tonumber(event.message_hex:sub(1, 2), 16) & 0xF0
            if status == 0x80 or status == 0x90 or status == 0xA0 then
                local value = pitch(tonumber(event.message_hex:sub(3, 4), 16)); if not value then return fail("pitch_range", "This clip transformation exceeds the MIDI pitch range.") end
                event.message_hex = event.message_hex:sub(1, 2) .. string.format("%02X", value) .. event.message_hex:sub(5)
            end
        end
    end
    if operation.retrograde then
        local function priority(event)
            if event.kind == "midi" and #event.message_hex >= 6 then
                local status = tonumber(event.message_hex:sub(1, 2), 16) & 0xF0
                if status == 0x80 or status == 0x90 and tonumber(event.message_hex:sub(5, 6), 16) == 0 then return 0 end
                if status == 0x90 then return 2 end
            end
            return 1
        end
        table.sort(transformed.events, function(a, b)
            if a.start ~= b.start then return a.start < b.start end
            if priority(a) ~= priority(b) then return priority(a) < priority(b) end
            return ordinal[a.id] < ordinal[b.id]
        end)
    end
    local realized = Material.realize(transformed, node_id, operation.duration_scale, operation.repeats)
    if not realized.ok then return realized end
    local leading, ending_silence = operation.leading_silence or 0, operation.ending_silence or 0
    for _, event in ipairs(realized.data.events) do event.start = event.start + leading end
    realized.data.duration = realized.data.duration + leading + ending_silence
    local locked={}
    for _,event in ipairs(input.events) do if event.locked then locked[event.id]=event end end
    if next(locked) then
        for i,event in ipairs(realized.data.events) do
            local original=locked[event.source_event_id]
            if original then
                if operation.retrograde or operation.trim_start or operation.trim_end or leading~=0
                    or (operation.duration_scale or 1)~=1 or (operation.repeats or 1)~=1 then
                    return fail("locked","Unlock notes before changing the whole clip's timing.")
                end
                local copy=Data.copy(original)
                copy.id,copy.source_event_id=event.id,event.source_event_id
                realized.data.events[i]=copy
            end
        end
    end
    return Material.validate(realized.data)
end
local function event_map(material)
    local result = {}; for _, event in ipairs(material.events) do result[event.id] = event end; return result
end
-- Authored modifications are data patches, not a fixed list of editing tools.
-- Three-way application retains changes to unrelated fields and reports overlap.
function Material.overlay(base, edited)
    local checked = Material.validate(edited)
    if not checked.ok then return checked end
    local before, after = event_map(base), event_map(edited)
    local overlay = { events = {}, fields = {} }
    for id, old in pairs(before) do
        local updated = after[id]
        if not updated then overlay.events[id] = { kind = "remove", before = Data.copy(old) }
        elseif not Data.equal(old, updated) then
            overlay.events[id] = { kind = "change", before = Data.copy(old), after = Data.copy(updated) }
        end
    end
    for id, event in pairs(after) do if not before[id] then overlay.events[id] = { kind = "add", after = Data.copy(event) } end end
    for _, change in ipairs(Data.diff((function()
        local copy = Data.copy(base); copy.id, copy.events = nil, nil; return copy
    end)(), (function()
        local copy = Data.copy(edited); copy.id, copy.events = nil, nil; return copy
    end)())) do
        -- Store root fields as whole values so arbitrary nested structures are
        -- compared atomically; event fields receive more granular treatment.
        local key = change.path:match("^/([^/]+)")
        if key then
            key = key:gsub("~1", "/"):gsub("~0", "~")
            overlay.fields[key] = { before = Data.copy(base[key]), after = Data.copy(edited[key]) }
        end
    end
    return Result.ok(overlay)
end
function Material.apply_overlay(material, overlay)
    if not overlay then return Material.validate(material) end
    local output, conflicts, by_id = Data.copy(material), {}, event_map(material)
    local function conflict(id, field, before, authored, incoming)
        conflicts[#conflicts + 1] = { code = "manual_edit_conflict", event_id = id, field = field,
            before = Data.copy(before), authored = Data.copy(authored), incoming = Data.copy(incoming) }
    end
    local function merge(incoming, before, authored, id, field)
        if Data.equal(incoming, before) or Data.equal(incoming, authored) then return Data.copy(authored) end
        if type(incoming) == "table" and type(before) == "table" and type(authored) == "table"
            and not Validation.is_array(incoming) and not Validation.is_array(before) and not Validation.is_array(authored) then
            local result, keys = Data.copy(incoming), {}
            for key in pairs(before) do keys[key] = true end; for key in pairs(authored) do keys[key] = true end
            for key in pairs(keys) do
                if not Data.equal(before[key], authored[key]) then result[key] = merge(incoming[key], before[key], authored[key], id, field .. "/" .. tostring(key)) end
            end
            return result
        end
        conflict(id, field, before, authored, incoming)
        return Data.copy(incoming)
    end
    for key, patch in pairs(overlay.fields or {}) do
        output[key] = merge(output[key], patch.before, patch.after, nil, key)
    end
    for id, patch in pairs(overlay.events or {}) do
        local current = by_id[id]
        if patch.kind == "add" then
            if current and not Data.equal(current, patch.after) then conflict(id, "event", nil, patch.after, current)
            else by_id[id] = Data.copy(patch.after) end
        elseif patch.kind == "remove" then
            if current and not Data.equal(current, patch.before) then conflict(id, "event", patch.before, nil, current)
            else by_id[id] = nil end
        elseif not current then conflict(id, "identity", patch.before, patch.after, nil)
        else
            local changed = Data.copy(current)
            local keys = {}; for key in pairs(patch.before) do keys[key] = true end; for key in pairs(patch.after) do keys[key] = true end
            for key in pairs(keys) do
                local a, b = patch.before[key], patch.after[key]
                if not Data.equal(a, b) then
                    changed[key] = merge(current[key], a, b, id, key)
                end
            end
            by_id[id] = changed
        end
    end
    if #conflicts > 0 then return fail("conflict", "Authored edits conflict with updated source material.", { conflicts = conflicts }) end
    output.events = {}
    for _, event in pairs(by_id) do output.events[#output.events + 1] = event end
    table.sort(output.events, function(a, b) if a.start ~= b.start then return a.start < b.start end; return a.id < b.id end)
    return Material.validate(output)
end
function Material.reconcile(previous, incoming, explicit_ids)
    local checked = Material.validate(incoming)
    if not checked.ok then return checked end
    if not previous then return checked end
    local before = Material.validate(previous)
    if not before.ok then return before end
    if explicit_ids ~= nil and not Validation.is_array(explicit_ids) then return fail("invalid_identity_map", "Explicit event mappings must be arrays.") end
    local output, old, used, assigned, diagnostics = checked.data, event_map(previous), {}, {}, {}
    local function assign(index, id)
        output.events[index].id, assigned[index], used[id] = id, true, true
        if output.events[index].source_event_id == nil then output.events[index].source_event_id = old[id].source_event_id end
    end
    for index, event in ipairs(output.events) do
        local id = explicit_ids and explicit_ids[index] or event.id
        if explicit_ids and id and (not old[id] or used[id]) then return fail("invalid_identity_map", "Explicit event mapping is missing or duplicated.") end
        if old[id] and not used[id] then assign(index, id) end
    end
    local function signature(event, timing)
        local fields = Data.copy(event)
        fields.id, fields.selected, fields.source_event_id = nil, nil, nil
        if fields.flags then fields.flags = fields.flags & ~1 end
        if not timing then fields.start, fields.duration = nil, nil end
        return Data.canonical(fields)
    end
    -- Reserve all exact matches before considering unique content matches.
    -- An inserted repeated note must not steal a later exact note's identity.
    for _, timing in ipairs({ true, false }) do
        local old_groups, new_groups = {}, {}
        for id, event in pairs(old) do if not used[id] then
            local key = signature(event, timing); old_groups[key] = old_groups[key] or {}; old_groups[key][#old_groups[key] + 1] = id
        end end
        for index, event in ipairs(output.events) do if not assigned[index] then
            local key = signature(event, timing); new_groups[key] = new_groups[key] or {}; new_groups[key][#new_groups[key] + 1] = index
        end end
        for key, indices in pairs(new_groups) do
            if #indices == 1 and old_groups[key] and #old_groups[key] == 1 then assign(indices[1], old_groups[key][1]) end
        end
    end
    for index, event in ipairs(output.events) do if not assigned[index] then
        local matches = {}
        for id, candidate in pairs(old) do if not used[id] and signature(event, false) == signature(candidate, false) then matches[#matches + 1] = id end end
        repeat event.id = Ids.generate("event") until not old[event.id] and not used[event.id]
        used[event.id] = true
        if #matches > 0 then
            table.sort(matches)
            diagnostics[#diagnostics + 1] = { code = "ambiguous_event_identity", output_index = index, candidates = matches }
        end
    end end
    return Result.ok(output, diagnostics)
end
return Material
