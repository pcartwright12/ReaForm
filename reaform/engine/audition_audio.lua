-- Offline polyphonic monitor. Render in small blocks so a long audition
-- can be cancelled between REAPER frames. Times are quarter-note beats.
local Properties = require("reaform.core.property_composition")
local Audio = {}
local rate, block = 32000, 1024

function Audio.plan(material, bpm)
    local notes = Properties.notes(material)
    if not notes then return nil, "Cannot audition unpaired MIDI notes." end
    local per_beat = rate * 60 / bpm
    local length = math.floor(material.duration * per_beat + .5)
    if length < 1 or length > 0x7fffffe0 then return nil, "Audition needs a positive duration that fits a WAV file." end
    local voices = {}
    for _, note in ipairs(notes) do
        local start = math.max(0, math.floor(note.start * per_beat + .5))
        local finish = math.min(length, math.floor((note.start + note.duration) * per_beat + .5))
        if finish > start and note.velocity > 0 and ((note.on.flags or 0) & 2) == 0 and not note.on.muted then
            local hz = 440 * 2 ^ ((note.pitch - 69) / 12)
            local step = 2 * math.pi * hz / rate
            voices[#voices + 1] = { first = start, last = finish, phase = 0, step = step,
                overtone = hz < rate / 4 and .18 or 0, gain0 = .34 * note.velocity / 127, gain = 1,
                decay = math.exp(-1.4 / rate) }
        end
    end
    if #voices == 0 then return nil, "This node has no audible notes in its duration." end
    return { length = length, voices = voices, seconds = length / rate }
end

function Audio.write(plan, file, checkpoint)
    local bytes = plan.length * 2
    assert(file:write(string.pack("<c4I4c8I4I2I2I4I4I2I2c4I4", "RIFF", 36 + bytes,
        "WAVEfmt ", 16, 1, 1, rate, rate * 2, 2, 16, "data", bytes)))
    local active, next_voice, mix, pcm = {}, 1, {}, {}
    local sin, min, max, abs, pack = math.sin, math.min, math.max, math.abs, string.pack
    for offset = 0, plan.length - 1, block do
        local limit = min(plan.length, offset + block)
        while plan.voices[next_voice] and plan.voices[next_voice].first < limit do
            active[#active + 1] = plan.voices[next_voice]
            next_voice = next_voice + 1
        end
        if #active == 0 then
            assert(file:write(string.rep("\0", 2 * (limit - offset))))
        else
            for i = 1, limit - offset do mix[i] = 0 end
            for k = #active, 1, -1 do
                local v = active[k]
                local phase, step, gain, decay = v.phase, v.step, v.gain, v.decay
                for frame = max(offset, v.first), min(limit, v.last) - 1 do
                    local env = min(1, (frame - v.first) / 128, (v.last - frame - 1) / 384)
                    local i = frame - offset + 1
                    mix[i] = mix[i] + (sin(phase) + v.overtone * sin(2 * phase)) * (.22 + .78 * gain) * v.gain0 * env
                    phase, gain = phase + step, gain * decay
                end
                v.phase, v.gain = phase, gain
                if v.last <= limit then active[k] = active[#active]; active[#active] = nil end
                if k % 16 == 0 then checkpoint(offset / plan.length) end
            end
            for i = 1, limit - offset do
                local sample = mix[i]
                pcm[i] = pack("<i2", math.floor(32767 * sample / (1 + abs(sample)) + .5))
            end
            assert(file:write(table.concat(pcm, "", 1, limit - offset)))
        end
        checkpoint(limit / plan.length)
    end
end
return Audio
