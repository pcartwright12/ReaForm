-- Deterministic in-memory host for offline composition tests and the demo.
-- It never imports REAPER, sends input, or invokes a native application.
local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Midi = require("reaform.core.midi_snapshot")
local Binding = require("reaform.core.midi_binding")
local Host = {}
local function key(binding) return binding.project_id .. "/" .. binding.item_id .. "/" .. binding.take_id end
function Host.create()
    local host = { items = {}, actions = {}, log = {}, write_count = 0, undo_depth = 0, failures = {}, outside_scope = {} }
    function host.add_item(binding, material)
        local snapshot = { project_id = binding.project_id, item_id = binding.item_id, take_id = binding.take_id,
            track_id = "track_1", position_beats = material.position or 0, length_beats = material.duration,
            ticks_per_beat = 960, midi_hex = assert(Midi.render(material, 960).data), material = Data.copy(material) }
        host.items[key(binding)] = snapshot
        return Data.copy(snapshot)
    end
    function host.read(binding)
        if not host.items[key(binding)] then return Data.fail("host.missing_item", "Linked MIDI item is missing.") end
        return Result.ok(Data.copy(host.items[key(binding)]))
    end
    function host.write(binding, after, before)
        local current = host.read(binding)
        if not current.ok then return current end
        if not Binding.equal(current.data, before) then return Data.fail("host.compare_failed", "Target changed before write.") end
        host.write_count = host.write_count + 1
        host.items[key(binding)] = Data.copy(after)
        host.log[#host.log + 1] = { kind = "write", binding_id = binding.id }
        if host.on_write then host.on_write(binding) end
        if host.failures.write_at == host.write_count then return Data.fail("host.write_failed", "Simulated partial MIDI write.") end
        if host.failures.bad_result then host.items[key(binding)].length_beats = -1 end
        return Result.ok(true)
    end
    function host.restore(binding, before)
        if host.failures.restore and host.failures.restore[binding.id] then return Data.fail("host.restore_failed", "Simulated recovery failure.") end
        if not host.items[key(binding)] then return Data.fail("host.missing_item", "Cannot restore a missing target.") end
        host.items[key(binding)] = Data.copy(before)
        host.log[#host.log + 1] = { kind = "restore", binding_id = binding.id }
        return Result.ok(true)
    end
    function host.begin_undo(label)
        host.undo_depth = host.undo_depth + 1
        host.log[#host.log + 1] = { kind = "begin", label = label }
        return Result.ok(true)
    end
    function host.end_undo(committed)
        host.undo_depth = math.max(0, host.undo_depth - 1)
        host.log[#host.log + 1] = { kind = "end", committed = committed }
        return Result.ok(true)
    end
    function host.register(identifier, run, fingerprint)
        host.actions[tostring(identifier)] = { run = run, fingerprint = fingerprint or "test-v1" }
    end
    function host.resolve_action(reference)
        local action = host.actions[tostring(reference.identifier)]
        if not action then return Data.fail("host.missing_action", "Action is unavailable.") end
        return Result.ok({ identifier = reference.identifier, section = reference.section, fingerprint = action.fingerprint })
    end
    function host.run_isolated(reference, material, options)
        local action = host.actions[tostring(reference.identifier)]
        if not action then return Data.fail("host.missing_action", "Action is unavailable.") end
        host.log[#host.log + 1] = { kind = "action", identifier = reference.identifier }
        local result = action.run(Data.copy(material), Data.copy(reference), Data.copy(options))
        if result.ok ~= nil then return result end
        return Result.ok({ material = result, outside_scope = Data.copy(host.outside_scope), metadata = { execution = "simulated" } })
    end
    function host.material_from_snapshot(snapshot, id)
        local material = Data.copy(snapshot.material)
        if not material then return Midi.material(snapshot, id) end
        material.id = id
        return Result.ok(material)
    end
    function host.external_edit(binding, material)
        local snapshot = assert(host.read(binding).data)
        snapshot.material = Data.copy(material)
        snapshot.midi_hex = assert(Midi.render(material, snapshot.ticks_per_beat).data)
        snapshot.length_beats = material.duration
        if material.position then snapshot.position_beats = material.position end
        host.items[key(binding)] = snapshot
    end
    function host.remove(binding) host.items[key(binding)] = nil end
    host.register("_REAFORM_EXAMPLE_AUGMENT", function(material)
        material.duration = material.duration * 2
        for _, event in ipairs(material.events) do event.start = event.start * 2; if event.duration then event.duration = event.duration * 2 end end
        return material
    end, "example-augment-v1")
    return host
end
function Host.binding(id, node_id, role)
    return { id = id, node_id = node_id, role = role or "output", project_id = "offline-project",
        item_id = "item_" .. id, take_id = "take_" .. id, writable = role ~= "source",
        ownership = { contents = true, duration = true, position = true, track = true } }
end
return Host
