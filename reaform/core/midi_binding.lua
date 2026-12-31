local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Midi = require("reaform.core.midi_snapshot")
local Binding = {}
local function fail(code, message) return Data.fail("binding." .. code, message) end
local function name(value) return type(value) == "string" and value ~= "" end
function Binding.validate(binding)
    local safe = Data.check(binding)
    if not safe.ok then return safe end
    if type(binding) ~= "table" or not name(binding.id) or not name(binding.node_id) or not name(binding.project_id)
        or not name(binding.item_id) or not name(binding.take_id) or (binding.role ~= "source" and binding.role ~= "output")
        or type(binding.writable) ~= "boolean" or type(binding.ownership) ~= "table" then
        return fail("invalid", "A MIDI binding requires stable project/item/take identities, role, and explicit write ownership.")
    end
    for key, value in pairs(binding.ownership) do
        if key ~= "contents" and key ~= "duration" and key ~= "position" and key ~= "track" or type(value) ~= "boolean" then
            return fail("invalid_ownership", "Unknown binding ownership field.")
        end
    end
    if binding.role == "source" and binding.writable then return fail("source_write", "Source bindings are observed; output bindings authorize writes.") end
    return Result.ok(Data.copy(binding))
end
function Binding.validate_snapshot(snapshot, binding)
    local safe = Data.check(snapshot)
    if not safe.ok then return safe end
    if type(snapshot) ~= "table" or snapshot.project_id ~= binding.project_id or snapshot.item_id ~= binding.item_id
        or snapshot.take_id ~= binding.take_id or not name(snapshot.track_id)
        or type(snapshot.position_beats) ~= "number" or type(snapshot.length_beats) ~= "number" or snapshot.length_beats < 0
        or type(snapshot.ticks_per_beat) ~= "number" or snapshot.ticks_per_beat <= 0 then
        return fail("identity_changed", "Linked MIDI item/take or capture timing does not match its binding.")
    end
    local midi = Midi.decode(snapshot.midi_hex)
    if not midi.ok then return midi end
    return Result.ok(Data.copy(snapshot))
end
function Binding.semantic(snapshot)
    local copy = Data.copy(snapshot)
    local midi = Midi.semantic(copy.midi_hex)
    if midi.ok then copy.midi_hex = nil; copy.midi_events = midi.data end
    if copy.material then
        for _, event in ipairs(copy.material.events or {}) do
            event.selected = nil
            if event.flags then event.flags = event.flags & ~1 end
        end
    end
    copy.capture_time = nil
    -- Full item chunks are exact recovery artifacts, not musical-change
    -- signatures (selection and unrelated display state live inside them).
    copy.item_chunk = nil
    return copy
end
function Binding.equal(a, b) return Data.equal(Binding.semantic(a), Binding.semantic(b)) end
function Binding.desired(binding, before, material)
    if not binding.writable or binding.role ~= "output" then return fail("not_writable", "This MIDI binding does not authorize output replacement.") end
    local after = Data.copy(before)
    if binding.ownership.contents then
        if material.exact_midi then
            local raw=material.midi_source
            if not raw or raw.format~="reaper" or raw.ticks_per_beat~=before.ticks_per_beat or raw.origin_ppq~=(before.origin_ppq or 0) then
                return fail("midi_geometry","Exact REAPER MIDI requires matching PPQ and origin. Use Material for conversion.")
            end
            after.exact_midi=true
        end
        local midi = Midi.render(material, before.ticks_per_beat, before.origin_ppq)
        if material.exact_midi and midi.data~=material.midi_source.hex then return fail("changed","Original MIDI was modified.") end
        if not midi.ok then return midi end
        after.midi_hex = midi.data
        if material.take_properties then
            after.take_properties = after.take_properties or {}
            for key, value in pairs(material.take_properties) do after.take_properties[key] = Data.copy(value) end
        end
    end
    if binding.ownership.duration then after.length_beats = material.duration end
    if binding.ownership.position and material.position ~= nil then after.position_beats = material.position end
    if binding.ownership.track and material.track_id then after.track_id = material.track_id end
    -- Simulated/extended hosts can retain a normalized material alongside the
    -- raw stream. Native REAPER snapshots do not need this optional field.
    if before.material then after.material = Data.copy(material) end
    return Result.ok(after)
end
-- REAPER may append one unflagged All Notes Off at the source end.
-- Compare only the verified write, never normalize captures or stale checks.
local function same_length(a,b)
    -- Converting item endpoints through seconds can introduce sub-tick roundoff.
    return a.length_beats == b.length_beats or math.abs(a.length_beats-b.length_beats) < 1e-9
end
local function same_contents(a,b)
    local x,y=Midi.semantic(a.midi_hex),Midi.semantic(b.midi_hex)
    if not x.ok or not y.ok then return false end
    if Data.equal(x.data,y.data) then return true end
    local function extra(actual,expected,events,other)
        if #events~=#other+1 or not actual.item_chunk or not same_length(actual,expected) then return false end
        local tail=Midi.decode(actual.midi_hex).data[#events]
        local ending=math.floor(actual.length_beats*actual.ticks_per_beat+(actual.origin_ppq or 0)+.5)
        if tail.flags~=0 or tail.message_hex~="b07b00" or tail.ppq~=ending then return false end
        table.remove(events)
        return Data.equal(events,other)
    end
    return extra(a,b,x.data,y.data)
end
function Binding.owned_equal(binding, a, b)
    if a.project_id ~= b.project_id or a.item_id ~= b.item_id or a.take_id ~= b.take_id then return false end
    if binding.ownership.contents and (a.exact_midi or b.exact_midi) and a.midi_hex~=b.midi_hex then return false end
    if binding.ownership.contents and not same_contents(a,b) then return false end
    if binding.ownership.contents and not Data.equal(a.take_properties, b.take_properties) then return false end
    if binding.ownership.duration and not same_length(a,b) then return false end
    if binding.ownership.position and a.position_beats ~= b.position_beats then return false end
    if binding.ownership.track and a.track_id ~= b.track_id then return false end
    return true
end
return Binding
