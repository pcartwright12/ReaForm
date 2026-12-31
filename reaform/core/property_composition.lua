-- Interpret material at the receiving port. Keep the rhythm take's timing,
-- event identities, channels, controllers and note-off encoding intact.
local Data = require("reaform.utils.data")
local Material = require("reaform.core.material")
local Properties = {}

function Properties.notes(material)
    local events, pending, notes = {}, {}, {}
    for i, event in ipairs(material.events) do events[i] = { event = event, index = i } end
    table.sort(events, function(a, b)
        if a.event.start == b.event.start then return a.index < b.index end
        return a.event.start < b.event.start
    end)
    for _, item in ipairs(events) do
        local event = item.event
        if event.kind == "note" then
            notes[#notes + 1] = { on = event, start = event.start, duration = event.duration,
                pitch = event.pitch, velocity = event.velocity or 90 }
        elseif event.kind == "midi" and #event.message_hex >= 6 then
            local hex = event.message_hex
            local status, pitch, velocity = tonumber(hex:sub(1,2),16), tonumber(hex:sub(3,4),16), tonumber(hex:sub(5,6),16)
            local kind, key = status & 240, (status & 15) * 256 + pitch
            if kind == 144 and velocity > 0 then
                local note = { on = event, start = event.start, pitch = pitch, velocity = velocity }
                notes[#notes + 1] = note
                local queue = pending[key] or { first = 1 }
                queue[#queue + 1], pending[key] = note, queue
            elseif kind == 128 or kind == 144 then
                local queue = pending[key]
                local note = queue and queue[queue.first]
                if not note then return nil end
                note.off, note.duration = event, event.start - note.start
                queue.first = queue.first + 1
            end
        end
    end
    for _, note in ipairs(notes) do if not note.duration then return nil end end
    return notes
end

function Properties.compose(inputs, id)
    local sources = {}
    for _, input in ipairs(inputs) do sources[input.port] = input.material end
    if not sources.Pitch or not sources.Rhythm then
        return Data.fail("compose.inputs", "Connect both Pitch and Rhythm.")
    end
    local output = Data.copy(sources.Rhythm)
    output.id = id
    local pitches, rhythm = Properties.notes(sources.Pitch), Properties.notes(output)
    local dynamics = sources.Dynamics and Properties.notes(sources.Dynamics)
    if not pitches or not rhythm or (sources.Dynamics and not dynamics) then
        return Data.fail("compose.pair", "Compose needs paired MIDI note events.")
    end
    if #pitches == 0 or #rhythm == 0 or dynamics and #dynamics == 0 then
        return Data.fail("compose.empty", "Each connected property needs at least one note.")
    end
    for i, note in ipairs(rhythm) do
        local entry = pitches[(i - 1) % #pitches + 1]
        local pitch = entry.pitch
        local velocity = dynamics and dynamics[(i - 1) % #dynamics + 1].velocity or note.velocity
        if note.off then
            local on, off = note.on.message_hex, note.off.message_hex
            note.on.message_hex = on:sub(1,2) .. string.format("%02x%02x", pitch, velocity) .. on:sub(7)
            note.off.message_hex = off:sub(1,2) .. string.format("%02x", pitch) .. off:sub(5)
        else
            note.on.pitch, note.on.velocity = pitch, velocity
            note.on.spelling=entry.on.spelling
            note.on.figure=nil
        end
    end
    output.key_signature=sources.Pitch.key_signature
    return Material.validate(output)
end
return Properties
