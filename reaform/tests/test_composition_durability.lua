local Data = require("reaform.utils.data")
local Workflow = require("reaform.workflows.composition_workflow")
local Memory = require("reaform.tests.support.memory_host")
local File = require("reaform.core.document_file")
local Midi = require("reaform.core.midi_snapshot")
local Ids = require("reaform.core.ids")
local cases = {}
local function test(name, run) cases[#cases + 1] = { name = name, run = run } end
local function ok(result) assert(result.ok, result.errors[1] and result.errors[1].message); return result.data end
local function fresh()
    local host = Memory.create(); local w = ok(Workflow.create({ host = host })); ok(w.run()); return w, host
end
local function bind(w, host, name, node, role)
    local binding = Memory.binding(name, node, role); host.add_item(binding, w.snapshot().outputs[node])
    ok(w.apply({ { kind = "bind", binding = binding } })); return binding
end
local function changed(w)
    local material = w.snapshot().sources.motif; material.duration, material.events[3].duration = 6, 4; return material
end
local function temp(fn)
    local directory = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
    local path = directory .. "/" .. Ids.generate("durability_test") .. ".json"
    local saved_function = File.save
    local success, err = pcall(fn, path)
    File.save = saved_function; os.remove(path); os.remove(path .. ".backup")
    assert(success, err)
end
test("replacement gaps recover from a predictable verified backup", function()
    temp(function(path)
        local w = fresh(); ok(w.save(path)); local head = w.head_id()
        assert(os.rename(path, path .. ".backup")) -- Simulate interruption between Windows renames.
        assert(File.exists(path))
        local loaded = File.load(path); assert(loaded.ok and loaded.warnings[1].code == "document.recovered_backup")
        local recovered = Workflow.load(path, { host = Memory.create() })
        assert(recovered.ok and recovered.warnings[1] and recovered.data.head_id() == head)
        ok(recovered.data.save(path)); assert(not io.open(path .. ".backup", "rb"))
        assert(ok(Workflow.load(path, { host = Memory.create() })).head_id() == head)
    end)
end)
test("stale document sessions cannot overwrite newer persisted revisions", function()
    temp(function(path)
        local w, host = fresh()
        local binding = bind(w, host, "output", "orchestration")
        ok(w.save(path))
        local first = ok(Workflow.load(path, { host = host, autosave_path = path }))
        local second = ok(Workflow.load(path, { host = host, autosave_path = path }))
        local old = second.head_id()
        ok(first.apply({ { kind = "source_edit", node_id = "motif", material = changed(first) } }))
        local before, write_count = ok(host.read(binding)), host.write_count
        -- A metadata-only commit also checks the file, even without MIDI writes.
        local rejected = second.apply({ { kind = "environment", environment = { mode = "demo" } } })
        assert(not rejected.ok and rejected.errors[1].code == "document.external_change")
        assert(second.head_id() == old and host.write_count == write_count and Data.equal(before, ok(host.read(binding))))
        assert(ok(Workflow.load(path, { host = host })).head_id() == first.head_id())
        assert(not second.branch("stale_branch").ok and not second.save(path).ok)
    end)
end)
test("simultaneous source and downstream edits preserve authorship and new duration", function()
    local w, host = fresh()
    local source = bind(w, host, "source", "motif", "source")
    local output = bind(w, host, "output", "orchestration")
    local edited = w.snapshot().outputs.orchestration; edited.events[1].articulation = "accent"
    host.external_edit(source, changed(w)); host.external_edit(output, edited)
    ok(w.observe(0, 0))
    assert(w.snapshot().outputs.orchestration.duration == 24)
    assert(w.snapshot().outputs.orchestration.events[1].articulation == "accent")
    assert(ok(host.read(output)).length_beats == 24)
end)
test("selection-only observations do not create history revisions", function()
    local w, host = fresh()
    local source = bind(w, host, "source", "motif", "source")
    local original = w.current_revision().id
    local material = w.snapshot().sources.motif; for _, event in ipairs(material.events) do event.selected = true end
    host.external_edit(source, material)
    assert(ok(w.observe(0, 0)).changed == false and w.current_revision().id == original)
end)
test("read-only output links can be observed without authorizing writes", function()
    local w, host = fresh()
    local binding = Memory.binding("readonly", "orchestration", "output"); binding.writable = false
    host.add_item(binding, w.snapshot().outputs.orchestration)
    ok(w.apply({ { kind = "bind", binding = binding } }))
    local count = host.write_count
    ok(w.apply({ { kind = "source_edit", node_id = "motif", material = changed(w) } }))
    assert(host.write_count == count)
end)
test("action implementation changes are detected after the first run", function()
    local w, host = fresh()
    host.actions._REAFORM_EXAMPLE_AUGMENT.fingerprint = "example-v2"
    local result = ok(w.run())
    assert(result.diagnostics[1].error.code == "action.dependency_changed")
    assert(w.snapshot().outputs.orchestration.duration == 16)
end)
test("autosave persists a complete coherent revision and its preimages", function()
    temp(function(path)
        local w, host = fresh(); local output = bind(w, host, "output", "orchestration")
        ok(w.set_autosave(path))
        ok(w.apply({ { kind = "source_edit", node_id = "motif", material = changed(w) } }))
        local loaded = ok(Workflow.load(path, { host = host }))
        assert(loaded.current_revision().id == w.current_revision().id and not loaded.export().transaction)
        assert(loaded.current_revision().metadata.midi_writes[1].before.length_beats == 16)
        assert(ok(host.read(output)).length_beats == 24)
    end)
end)
test("unwritable journal blocks MIDI before any replacement", function()
    temp(function(path)
        local w, host = fresh(); bind(w, host, "output", "orchestration")
        ok(w.set_autosave(path))
        local original, count = w.current_revision().id, host.write_count
        File.save = function() return Data.fail("test.disk_full", "Simulated full disk") end
        local result = w.apply({ { kind = "source_edit", node_id = "motif", material = changed(w) } })
        assert(not result.ok and host.write_count == count and w.current_revision().id == original)
    end)
end)
test("failed final persistence compensates MIDI and keeps the old revision durable", function()
    temp(function(path)
        local w, host = fresh(); local output = bind(w, host, "output", "orchestration")
        ok(w.set_autosave(path))
        local original, save, calls = w.current_revision().id, File.save, 0
        File.save = function(...)
            calls = calls + 1
            if calls == 2 then return Data.fail("test.disk_full", "Simulated final persistence failure") end
            return save(...)
        end
        assert(not w.apply({ { kind = "source_edit", node_id = "motif", material = changed(w) } }).ok)
        assert(w.current_revision().id == original and ok(host.read(output)).length_beats == 16)
        local loaded = ok(Workflow.load(path, { host = host }))
        assert(loaded.current_revision().id == original and #loaded.attempts() == 1)
    end)
end)
test("interrupted write-ahead document loads blocked and restores before-images", function()
    temp(function(path)
        local w, host = fresh(); local output = bind(w, host, "output", "orchestration")
        local plan = ok(w.prepare({ { kind = "source_edit", node_id = "motif", material = changed(w) } }))
        local document = w.export(); document.transaction = { candidate = plan.candidate, writes = plan.writes }
        ok(File.save(path, document))
        ok(host.begin_undo("simulated interruption")); ok(host.write(output, plan.writes[1].after, plan.writes[1].before)); ok(host.end_undo(true))
        local recovered = ok(Workflow.load(path, { host = host }))
        assert(recovered.recovery() and not recovered.run().ok)
        ok(recovered.recover()); assert(ok(host.read(output)).length_beats == 16)
        assert(#recovered.attempts() == 1)
    end)
end)
test("recovery detects a subsequent user edit instead of overwriting it", function()
    local w, host = fresh(); local output = bind(w, host, "output", "orchestration")
    host.failures.write_at = host.write_count + 1; host.failures.restore = { output = true }
    assert(not w.apply({ { kind = "source_edit", node_id = "motif", material = changed(w) } }).ok)
    host.failures.restore, host.failures.write_at = nil, nil
    local edited = w.snapshot().outputs.orchestration; edited.events[1].pitch = 35
    host.external_edit(output, edited)
    assert(not w.recover().ok and ok(host.read(output)).material.events[1].pitch == 35)
    ok(w.recover(true)); assert(ok(host.read(output)).material.events[1].pitch == 60)
end)
test("host exceptions after a partial replacement are compensated", function()
    local w, host = fresh(); local output = bind(w, host, "output", "orchestration")
    local before = ok(host.read(output)); host.on_write = function() error("driver failed after replacement") end
    assert(not w.apply({ { kind = "source_edit", node_id = "motif", material = changed(w) } }).ok)
    assert(Data.equal(before, ok(host.read(output))))
end)
test("source change after preparation prevents all linked writes", function()
    local w, host = fresh(); local source = bind(w, host, "source", "motif", "source"); bind(w, host, "output", "orchestration")
    local plan = ok(w.prepare({}, { all = true })); local count = host.write_count
    host.external_edit(source, changed(w))
    assert(not w.commit(plan).ok and host.write_count == count)
end)
test("malformed recovery documents are rejected without host access", function()
    local w = fresh(); local document = w.export(); document.recovery = "invalid"
    assert(not Workflow.create({ document = document }).ok)
    document = w.export(); document.transaction = { writes = { { binding = {}, before = {}, after = {} } } }
    assert(not Workflow.create({ document = document }).ok)
end)
return { run = function()
    for _, case in ipairs(cases) do local success, err = pcall(case.run); assert(success, case.name .. ": " .. tostring(err)) end
    return { name = "test_composition_durability", count = #cases }
end }
