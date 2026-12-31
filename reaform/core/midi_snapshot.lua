-- Lossless REAPER MIDI_GetAllEvts streams, kept as hex in persisted documents.
local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Material = require("reaform.core.material")
local Ids = require("reaform.core.ids")
local Midi = {}
function Midi.terminal(e,m)
    return e.kind=="midi" and math.abs(e.start-m.duration)<1e-9 and (e.message_hex=="" or e.message_hex:lower():match("^b%x7b00$"))
end
function Midi.to_hex(bytes) return (bytes:gsub(".", function(char) return string.format("%02x", char:byte()) end)) end
function Midi.from_hex(hex)
    if type(hex) ~= "string" or #hex % 2 ~= 0 or hex:find("[^%x]") then return Data.fail("midi.invalid_hex", "MIDI data must be an even-length hex string.") end
    return Result.ok((hex:gsub("..", function(pair) return string.char(tonumber(pair, 16)) end)))
end
function Midi.decode(hex)
    local decoded = Midi.from_hex(hex)
    if not decoded.ok then return decoded end
    local ok, events = pcall(function()
        local result, position, ppq = {}, 1, 0
        while position <= #decoded.data do
            local offset, flags, message, next_position = string.unpack("<i4Bs4", decoded.data, position)
            ppq, position = ppq + offset, next_position
            result[#result + 1] = { offset = offset, ppq = ppq, flags = flags, message_hex = Midi.to_hex(message) }
        end
        return result
    end)
    if not ok then return Data.fail("midi.invalid_stream", "Malformed MIDI event stream.", { reason = tostring(events) }) end
    return Result.ok(events)
end
function Midi.encode(events, preserve_offsets)
    local ok, encoded = pcall(function()
        local parts, previous = {}, 0
        for _, event in ipairs(events) do
            local message = Midi.from_hex(event.message_hex)
            assert(message.ok, "Invalid event message")
            local offset = preserve_offsets and event.offset or event.ppq - previous
            assert(type(offset) == "number" and offset % 1 == 0, "MIDI offsets must be integers")
            parts[#parts + 1] = string.pack("<i4Bs4", offset, event.flags, message.data)
            previous = event.ppq
        end
        return Midi.to_hex(table.concat(parts))
    end)
    if not ok then return Data.fail("midi.invalid_stream", tostring(encoded)) end
    return Result.ok(encoded)
end
function Midi.material(snapshot, id, previous)
    local decoded = Midi.decode(snapshot.midi_hex)
    if not decoded.ok then return decoded end
    if type(snapshot.ticks_per_beat) ~= "number" or snapshot.ticks_per_beat <= 0 or type(snapshot.length_beats) ~= "number" then
        return Data.fail("midi.invalid_timing", "MIDI snapshot needs beat duration and positive PPQ resolution.")
    end
    local material = { id = id, duration = snapshot.length_beats, position = snapshot.position_beats, events = {} }
    if snapshot.take_properties then
        material.take_properties = {}
        for key, value in pairs(snapshot.take_properties) do
            -- Source offset/playrate are already reflected by normalized event
            -- times. Performance properties remain explicit and relational.
            if key ~= "D_STARTOFFS" and key ~= "D_PLAYRATE" then material.take_properties[key] = value end
        end
    end
    for index, entry in ipairs(decoded.data) do
        material.events[index] = { id = Ids.generate("event"), kind = "midi", start = (entry.ppq - (snapshot.origin_ppq or 0)) / snapshot.ticks_per_beat,
            flags = entry.flags & ~1, selected = entry.flags & 1 ~= 0, message_hex = entry.message_hex }
    end
    material.midi_source={format="reaper",hex=snapshot.midi_hex,ticks_per_beat=snapshot.ticks_per_beat,
        origin_ppq=snapshot.origin_ppq or 0,length_beats=snapshot.length_beats}
    return Material.reconcile(previous, material)
end
function Midi.render(material, ticks_per_beat, origin_ppq)
    local checked = Material.validate(material)
    if not checked.ok then return checked end
    if type(ticks_per_beat) ~= "number" or ticks_per_beat <= 0 then return Data.fail("midi.invalid_timing", "Positive PPQ resolution required.") end
    local entries = {}
    local function add(start, flags, bytes)
        entries[#entries + 1] = { ppq = math.floor(start * ticks_per_beat + (origin_ppq or 0) + 0.5), flags = flags,
            message_hex = bytes, ordinal = #entries + 1 }
    end
    for _, event in ipairs(material.events) do
        local flags = (event.flags or 0) & ~1 | (event.selected and 1 or 0)
        if event.kind == "midi" then add(event.start, flags, event.message_hex)
        elseif event.kind == "note" then
            local pitch, velocity, channel = event.pitch, event.velocity or 90, event.channel or 0
            if type(pitch) ~= "number" or pitch % 1 ~= 0 or pitch < 0 or pitch > 127 or type(velocity) ~= "number" or velocity % 1 ~= 0 or velocity < 0 or velocity > 127
                or type(channel) ~= "number" or channel % 1 ~= 0 or channel < 0 or channel > 15 or type(event.duration) ~= "number" then
                return Data.fail("midi.invalid_note", "Invalid note fields.")
            end
            add(event.start, flags, Midi.to_hex(string.char(0x90 | channel, pitch, velocity)))
            add(event.start + event.duration, flags, Midi.to_hex(string.char(0x80 | channel, pitch, 0)))
        else return Data.fail("midi.unsupported_event", "Provide opaque MIDI messages for additional event kinds.") end
    end
    local raw=material.midi_source
    if raw and raw.format=="reaper" and raw.ticks_per_beat==ticks_per_beat and raw.origin_ppq==(origin_ppq or 0) then
        -- Preserve even negative deltas, empty events and original ordering on an unchanged stream.
        local exact=Midi.encode(entries)
        if exact.ok and exact.data==raw.hex then return exact end
    end
    table.sort(entries, function(a, b) if a.ppq ~= b.ppq then return a.ppq < b.ppq end; return a.ordinal < b.ordinal end)
    return Midi.encode(entries)
end
function Midi.semantic(hex)
    local decoded = Midi.decode(hex)
    if not decoded.ok then return decoded end
    for _, event in ipairs(decoded.data) do event.flags = event.flags & ~1 end
    return Result.ok(decoded.data)
end
return Midi
