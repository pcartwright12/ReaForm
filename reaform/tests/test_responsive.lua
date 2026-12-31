local Data = require("reaform.utils.data")
local Revisions = require("reaform.core.revision_store")
local Graph = require("reaform.core.composition_graph")
local Composition = require("reaform.core.composition")
local Material = require("reaform.core.material")
local Midi = require("reaform.core.midi_snapshot")
local Binding = require("reaform.core.midi_binding")
local Action = require("reaform.core.action_reference")
local Workflow = require("reaform.workflows.composition_workflow")
local Memory = require("reaform.tests.support.memory_host")
local Ids = require("reaform.core.ids")
local cases = {}
local function test(name, run) cases[#cases + 1] = { name = name, run = run } end
local function ok(result)
    assert(type(result) == "table" and result.ok, type(result) == "table" and result.errors[1] and result.errors[1].message or tostring(result))
    return result.data
end
local function fresh()
    local host = Memory.create()
    local workflow = ok(Workflow.create({ host = host }))
    ok(workflow.run())
    assert(#workflow.current_revision().metadata.diagnostics == 0)
    return workflow, host
end
local function longer(workflow)
    local material = workflow.snapshot().sources.motif
    material.duration, material.events[3].duration = 6, 4
    return material
end
local function bound(workflow, host, id, node, role)
    local binding = Memory.binding(id, node, role)
    host.add_item(binding, workflow.snapshot().outputs[node])
    ok(workflow.apply({ { kind = "bind", binding = binding } }))
    return binding
end
local function temp(fn)
    local source = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/")
    local path = (source:match("^(.*)/[^/]+$") or ".") .. "/" .. Ids.generate("responsive_test") .. ".json"
    local success, err = pcall(fn, path)
    os.remove(path)
    assert(success, err)
end

test("plain data rejects cycles, NaN and executable values", function()
    local cycle = {}; cycle.self = cycle
    assert(not Data.check(cycle).ok and not Data.check(0/0).ok and not Data.check(function() end).ok)
    assert(Data.equal({ a = 1 }, { a = 1 }) and Data.fingerprint({ a = 1, b = 2 }) == Data.fingerprint({ b = 2, a = 1 }))
end)
test("immutable revisions compare restore and branch without losing work", function()
    local store = ok(Revisions.create({ value = 1 }))
    local first = store.head().id
    local second = ok(store.record({ value = 2 }, { kind = "authored" })).id
    local leaked = store.head(); leaked.state.value = 99
    assert(store.head().state.value == 2)
    ok(store.branch("alternative", first)); ok(store.checkout("alternative"))
    local third = ok(store.record({ value = 3 })).id
    assert(store.export().branches.main == second)
    assert(ok(store.compare(first, third))[1].after == 3)
    local restored = ok(store.restore(first))
    assert(restored.state.value == 1 and restored.id ~= first and store.get(third).ok)
end)
test("prepared work has optimistic and ABA guards", function()
    local store = ok(Revisions.create({ value = 1 }))
    local draft = ok(store.prepare({ value = 2 }))
    ok(store.branch("other")); ok(store.checkout("other")); ok(store.checkout("main"))
    assert(not store.commit(draft).ok)
    draft = ok(store.prepare({ value = 3 })); draft.revision.state.value = 99
    assert(not store.commit(draft).ok)
end)
test("import validates revision topology and content", function()
    local store = ok(Revisions.create({ value = 1 }))
    local document = store.export(); document.revisions[document.order[1]].state.value = 2
    assert(not Revisions.import(document).ok)
    document = store.export(); document.branches.main = "absent"
    assert(not Revisions.import(document).ok)
end)
test("graph branches are ordered and cycles are rejected", function()
    local state = ok(Composition.demo())
    local graph = state.graph
    graph.nodes[#graph.nodes + 1] = { id = "alternate", phase = "development", label = "Alternative", operation = { kind = "relation" } }
    graph.edges[#graph.edges + 1] = { id = "alternate_input", from = "motif", to = "alternate", mode = "manual" }
    assert(ok(Graph.validate(graph)).nodes.alternate)
    assert(not Graph.affected(graph, { "motif" }, true).alternate)
    assert(Graph.affected(graph, { "motif" }, false).alternate)
    graph.edges[#graph.edges + 1] = { id = "cycle", from = "orchestration", to = "development", mode = "auto" }
    assert(not Graph.validate(graph).ok)
end)
test("motif length flows through actions form and orchestration", function()
    local w = fresh()
    assert(w.snapshot().outputs.development.duration == 8 and w.snapshot().outputs.orchestration.duration == 16)
    ok(w.apply({ { kind = "source_edit", node_id = "motif", material = longer(w) } }))
    local state = w.snapshot()
    assert(state.outputs.motif.duration == 6 and state.outputs.development.duration == 12)
    assert(state.outputs.form.duration == 24 and state.outputs.orchestration.duration == 24)
    assert(state.outputs.orchestration.instrument == "Clarinet")
end)
test("authored articulation survives unrelated relational length changes", function()
    local w = fresh()
    local edited = w.snapshot().outputs.orchestration
    local target = edited.events[1].id
    edited.events[1].articulation = "staccato"
    ok(w.apply({ { kind = "manual_edit", node_id = "orchestration", material = edited } }))
    ok(w.apply({ { kind = "source_edit", node_id = "motif", material = longer(w) } }))
    local found
    for _, event in ipairs(w.snapshot().outputs.orchestration.events) do if event.id == target then found = event end end
    assert(found and found.articulation == "staccato" and w.snapshot().outputs.orchestration.duration == 24)
end)
test("conflicting authored pitch is retained with the last valid result", function()
    local w = fresh()
    local edited = w.snapshot().outputs.orchestration
    edited.events[1].pitch = 65
    ok(w.apply({ { kind = "manual_edit", node_id = "orchestration", material = edited } }))
    local source = w.snapshot().sources.motif; source.events[1].pitch = 62
    local result = ok(w.apply({ { kind = "source_edit", node_id = "motif", material = source } }))
    assert(#result.diagnostics == 1 and w.snapshot().statuses.orchestration.state == "conflict")
    assert(w.snapshot().outputs.orchestration.events[1].pitch == 65)
    ok(w.apply({ { kind = "incoming", node_id = "orchestration" } }))
    assert(w.snapshot().outputs.orchestration.events[1].pitch == 62)
end)
test("deleted manual target becomes an explicit identity conflict", function()
    local w = fresh()
    local edited = w.snapshot().outputs.orchestration; edited.events[1].articulation = "tenuto"
    ok(w.apply({ { kind = "manual_edit", node_id = "orchestration", material = edited } }))
    local source = w.snapshot().sources.motif; table.remove(source.events, 1)
    ok(w.apply({ { kind = "source_edit", node_id = "motif", material = source } }))
    assert(w.snapshot().statuses.orchestration.state == "conflict")
end)
test("manual connections wait while pinned connections retain earlier material", function()
    local w = fresh()
    local pin = w.current_revision().id
    ok(w.apply({ { kind = "edge", edge_id = "development_form", mode = "manual" } }))
    ok(w.apply({ { kind = "source_edit", node_id = "motif", material = longer(w) } }))
    assert(w.snapshot().statuses.form.state == "stale" and w.snapshot().outputs.form.duration == 16)
    ok(w.run("form")); assert(w.snapshot().outputs.form.duration == 24)
    ok(w.apply({ { kind = "edge", edge_id = "development_form", mode = "pinned", revision_id = pin } }))
    assert(w.snapshot().outputs.form.duration == 16)
end)
test("interactive actions wait for explicit execution", function()
    local w = fresh()
    local operation = Graph.node(w.snapshot().graph, "development").operation
    operation.action.execution = "interactive"
    ok(w.apply({ { kind = "configure", node_id = "development", operation = operation } }))
    assert(w.snapshot().statuses.development.state == "waiting" and w.snapshot().statuses.form.state == "conflict")
    ok(w.run("development", true))
    assert(w.snapshot().statuses.orchestration.state == "ready")
end)
test("action selection and dependency changes are diagnosed", function()
    local w, host = fresh()
    local operation = Graph.node(w.snapshot().graph, "development").operation
    operation.action.selection = { mode = "event_ids", ids = { "gone" } }
    ok(w.apply({ { kind = "configure", node_id = "development", operation = operation } }))
    assert(w.snapshot().statuses.development.error.code == "action.missing_target")
    operation.action.selection = { mode = "all" }; operation.action.expected_fingerprint = "old-script"
    ok(w.apply({ { kind = "configure", node_id = "development", operation = operation } }))
    assert(w.snapshot().statuses.development.error.code == "action.dependency_changed")
    host.outside_scope = { "another-track" }; operation.action.expected_fingerprint = nil
    ok(w.apply({ { kind = "configure", node_id = "development", operation = operation } }))
    assert(w.snapshot().statuses.development.error.code == "action.scope_changed")
end)
test("arbitrary action edits are captured without an application edit vocabulary", function()
    local w, host = fresh()
    host.register("_CUSTOM_EDIT", function(material)
        material.events[1].custom_extension = { color = "red", expression = { 1, 3, 5 } }
        material.events[#material.events + 1] = { id = "custom-event", kind = "midi", start = 1.5, message_hex = "b00140", flags = 0 }
        return material
    end)
    local operation = Graph.node(w.snapshot().graph, "development").operation
    operation.action.identifier = "_CUSTOM_EDIT"
    ok(w.apply({ { kind = "configure", node_id = "development", operation = operation } }))
    assert(w.snapshot().outputs.development.events[1].custom_extension.color == "red")
    assert(#w.snapshot().outputs.development.events == 4)
end)
test("MIDI snapshots preserve arbitrary bytes, flags and negative offsets", function()
    local stream = string.pack("<i4Bs4", -2, 0xA3, "\0\255\128") .. string.pack("<i4Bs4", 962, 2, "")
    local hex = Midi.to_hex(stream)
    assert(ok(Midi.encode(ok(Midi.decode(hex)), true)) == hex)
    assert(not Midi.decode("000").ok and not Midi.decode("ff").ok)
    local changed = ok(Midi.decode(hex)); changed[1].flags = changed[1].flags & ~1
    assert(Data.equal(ok(Midi.semantic(hex)), ok(Midi.semantic(ok(Midi.encode(changed, true))))))
end)
test("ambiguous identical events do not receive invented old identities", function()
    local old = { id = "m", duration = 1, events = {
        { id = "a", kind = "midi", start = 0, message_hex = "b00140" },
        { id = "b", kind = "midi", start = 0, message_hex = "b00140" },
    } }
    local incoming = Data.copy(old); incoming.events[1].id = "new_a"; incoming.events[2].id = "new_b"
    local reconciled = Material.reconcile(old, incoming)
    assert(reconciled.ok and #reconciled.warnings == 2)
    assert(reconciled.data.events[1].id ~= "a" and reconciled.data.events[1].id ~= "b")
end)
test("linked output writes retain preimages in the same change set", function()
    local w, host = fresh()
    local binding = bound(w, host, "orch", "orchestration")
    local before = ok(host.read(binding))
    local result = ok(w.apply({ { kind = "source_edit", node_id = "motif", material = longer(w) } }))
    assert(ok(host.read(binding)).length_beats == 24 and #result.writes == 1)
    assert(Data.equal(result.writes[1].before, before))
    assert(#w.current_revision().metadata.midi_writes == 1 and host.undo_depth == 0)
end)
test("partial second write restores both targets and preserves the head", function()
    local w, host = fresh()
    local a = bound(w, host, "dev", "development")
    local b = bound(w, host, "orch", "orchestration")
    local old_head, before_a, before_b = w.current_revision().id, ok(host.read(a)), ok(host.read(b))
    host.failures.write_at = host.write_count + 2
    local result = w.apply({ { kind = "source_edit", node_id = "motif", material = longer(w) } })
    assert(not result.ok and w.current_revision().id == old_head)
    assert(Data.equal(ok(host.read(a)), before_a) and Data.equal(ok(host.read(b)), before_b))
    assert(#w.attempts() > 0 and host.undo_depth == 0)
end)
test("failed rollback retains durable recovery and blocks further writes", function()
    local w, host = fresh()
    local binding = bound(w, host, "orch", "orchestration")
    host.failures.write_at = host.write_count + 1; host.failures.restore = { orch = true }
    local result = w.apply({ { kind = "source_edit", node_id = "motif", material = longer(w) } })
    assert(not result.ok and result.errors[1].code == "write.recovery_required" and w.recovery())
    assert(not w.run().ok)
    local restored = ok(Workflow.create({ host = host, document = w.export() }))
    host.failures.restore = nil; host.failures.write_at = nil
    ok(restored.recover()); assert(not restored.recovery())
    assert(ok(host.read(binding)).length_beats == 16)
end)
test("prepared results cannot overwrite a newer composition revision", function()
    local w, host = fresh()
    local binding = bound(w, host, "orch", "orchestration")
    local prepared = ok(w.prepare({ { kind = "source_edit", node_id = "motif", material = longer(w) } }))
    ok(w.run())
    local count = host.write_count
    assert(not w.commit(prepared).ok and host.write_count == count)
    assert(ok(host.read(binding)).length_beats == 16)
end)
test("direct source MIDI edits debounce and propagate without feedback", function()
    local w, host = fresh()
    local source = bound(w, host, "source", "motif", "source")
    local output = bound(w, host, "orch", "orchestration")
    host.external_edit(source, longer(w))
    assert(ok(w.observe(0, 0.2)).changed == false)
    assert(ok(w.observe(0.1, 0.2)).changed == false)
    ok(w.observe(0.3, 0.2))
    assert(w.snapshot().outputs.orchestration.duration == 24 and ok(host.read(output)).length_beats == 24)
    local head = w.current_revision().id
    assert(ok(w.observe(0.6, 0.2)).changed == false and w.current_revision().id == head)
end)
test("direct output edits are captured before later source propagation", function()
    local w, host = fresh()
    local binding = bound(w, host, "orch", "orchestration")
    local edited = w.snapshot().outputs.orchestration; edited.events[1].articulation = "staccato"
    host.external_edit(binding, edited)
    ok(w.observe(0, 0)); assert(w.snapshot().manual.orchestration)
    ok(w.apply({ { kind = "source_edit", node_id = "motif", material = longer(w) } }))
    assert(w.snapshot().outputs.orchestration.events[1].articulation == "staccato")
end)
test("unobserved external edits and missing items are never silently overwritten", function()
    local w, host = fresh()
    local binding = bound(w, host, "orch", "orchestration")
    local external = w.snapshot().outputs.orchestration; external.events[1].pitch = 50
    host.external_edit(binding, external)
    local count = host.write_count
    assert(not w.apply({ { kind = "source_edit", node_id = "motif", material = longer(w) } }).ok and host.write_count == count)
    host.remove(binding)
    assert(not w.run().ok)
end)
test("restore records a new revision and recovers exact linked MIDI snapshots", function()
    local w, host = fresh()
    local binding = bound(w, host, "orch", "orchestration")
    local old_revision, old_midi = w.current_revision().id, ok(host.read(binding))
    ok(w.apply({ { kind = "source_edit", node_id = "motif", material = longer(w) } }))
    local future = w.current_revision().id
    local restored = ok(w.restore(old_revision))
    assert(restored.revision.id ~= old_revision and w.get_revision(future).ok)
    assert(Data.equal(ok(host.read(binding)), old_midi))
end)
test("branches preserve alternate compositions and synchronize bound results", function()
    local w, host = fresh()
    local binding = bound(w, host, "orch", "orchestration")
    ok(w.branch("alternative"))
    ok(w.checkout("alternative"))
    ok(w.apply({ { kind = "source_edit", node_id = "motif", material = longer(w) } }))
    ok(w.checkout("main"))
    assert(w.snapshot().outputs.orchestration.duration == 16 and ok(host.read(binding)).length_beats == 16)
    ok(w.checkout("alternative")); assert(w.snapshot().outputs.orchestration.duration == 24)
end)
test("document replacement roundtrips all revisions and journals", function()
    temp(function(path)
        local w, host = fresh()
        ok(w.save(path)); ok(w.branch("alternative"))
        ok(w.apply({ { kind = "source_edit", node_id = "motif", material = longer(w) } })); ok(w.save(path))
        local loaded = ok(Workflow.load(path, { host = host }))
        assert(Data.equal(loaded.export(), w.export()))
        local before = loaded.current_revision().id
        local file = assert(io.open(path, "wb")); file:write("bad json"); file:close()
        assert(not Workflow.load(path).ok and loaded.current_revision().id == before)
    end)
end)
test("fixed boundaries raise conflicts while preserving prior output", function()
    local w = fresh()
    local operation = Graph.node(w.snapshot().graph, "form").operation; operation.fixed_duration = 16
    ok(w.apply({ { kind = "configure", node_id = "form", operation = operation } }))
    ok(w.apply({ { kind = "source_edit", node_id = "motif", material = longer(w) } }))
    assert(w.snapshot().outputs.form.duration == 16 and w.snapshot().statuses.form.state == "conflict")
end)
test("invalid changes are rejected without advancing history", function()
    local w = fresh(); local before = w.current_revision().id
    assert(not w.apply({ 5 }).ok)
    assert(not w.apply({ { kind = "source_edit", node_id = "missing", material = Material.demo() } }).ok)
    assert(not w.apply({ { kind = "configure", node_id = "development", operation = { kind = "unknown" } } }).ok)
    assert(w.current_revision().id == before)
end)
test("nested authored metadata merges without discarding unrelated incoming values", function()
    local base = Material.demo(); base.events[1].notation = { articulation = "legato", dynamic = "p" }
    local edited = Data.copy(base); edited.events[1].notation.articulation = "staccato"
    local incoming = Data.copy(base); incoming.events[1].notation.dynamic = "f"
    local merged = ok(Material.apply_overlay(incoming, ok(Material.overlay(base, edited))))
    assert(merged.events[1].notation.articulation == "staccato" and merged.events[1].notation.dynamic == "f")
    incoming.events[1].notation.articulation = "tenuto"
    assert(not Material.apply_overlay(incoming, ok(Material.overlay(base, edited))).ok)
end)
test("global exact event matches take precedence over newly inserted duplicates", function()
    local before = Material.demo(); before.events = { before.events[1] }
    local incoming = Data.copy(before)
    incoming.events[1].id = "temporary1"; incoming.events[1].start = 1
    incoming.events[2] = Data.copy(before.events[1]); incoming.events[2].id = "temporary2"
    local reconciled = ok(Material.reconcile(before, incoming))
    assert(reconciled.events[2].id == before.events[1].id and reconciled.events[1].id ~= before.events[1].id)
end)
test("relationship expansion is bounded before allocating repeated material", function()
    local material = Material.demo()
    for index = 4, 11 do material.events[index] = Data.copy(material.events[1]); material.events[index].id = "note_" .. index end
    local result = Material.realize(material, "large", 1, 10000)
    assert(not result.ok and result.errors[1].code == "material.event_limit")
end)
test("independent Lua module instances do not reuse same-second identities", function()
    local path = assert(package.searchpath("reaform.core.ids", package.path))
    local first, second = dofile(path), dofile(path)
    assert(first.generate("workspace_action") ~= second.generate("workspace_action"))
end)
test("ordered arrangements insert silence, reorder, omit and repeat inputs", function()
    local w = fresh()
    local state = w.snapshot()
    local short = Material.demo(); short.id, short.duration = "short", 2
    short.events = { { id = "accent", kind = "note", pitch = 72, start = 0, duration = 1 } }
    state.graph.nodes[#state.graph.nodes + 1] = { id = "short", phase = "orchestration", label = "Accent", operation = { kind = "source" } }
    state.graph.edges[#state.graph.edges + 1] = { id = "short_form", from = "short", to = "form", mode = "auto", order = 1, gap_before = 2 }
    state.graph.edges[2].order = 2
    ok(w.apply({ { kind = "graph", graph = state.graph, sources = { short = short } } }))
    local output = w.snapshot().outputs.form
    assert(output.duration == 24 and output.events[1].pitch == 72 and output.events[1].start == 2)
    assert(output.events[2].start == 4 and output.events[5].start == 14)
    ok(w.apply({ { kind = "edge", edge_id = "short_form", enabled = false } }))
    output = w.snapshot().outputs.form
    assert(output.duration == 16 and #output.events == 6 and output.events[1].start == 0)
    ok(w.apply({ { kind = "edge", edge_id = "development_form", enabled = false },
        { kind = "configure", node_id = "form", operation = { kind = "sequence", repeats = 2, trailing_silence = 3 } } }))
    assert(w.snapshot().outputs.form.duration == 3 and #w.snapshot().outputs.form.events == 0)
end)

test("omitted unresolved inputs do not block a valid arrangement", function()
    local w = fresh()
    local operation = w.snapshot().graph.nodes[2].operation
    operation.action.identifier = "_UNAVAILABLE"
    ok(w.apply({ { kind = "edge", edge_id = "development_form", enabled = false },
        { kind = "configure", node_id = "development", operation = operation } }))
    local state = w.snapshot()
    assert(state.statuses.development.state == "conflict" and state.statuses.form.state == "ready")
    assert(state.outputs.form.duration == 0 and #state.outputs.form.events == 0)
end)

test("invalid silence, input inclusion and instrumental ranges reject before commit", function()
    local w = fresh(); local head = w.head_id()
    for _, change in ipairs({
        { kind = "edge", edge_id = "development_form", gap_before = -1 },
        { kind = "edge", edge_id = "development_form", enabled = "no" },
        { kind = "edge", edge_id = "material_development", enabled = false },
        { kind = "configure", node_id = "form", operation = { kind = "sequence", trailing_silence = -2 } },
        { kind = "configure", node_id = "orchestration", operation = { kind = "relation", pitch_min = 90, pitch_max = 50 } },
        { kind = "configure", node_id = "orchestration", operation = { kind = "relation", pitch_min = 60.5 } },
    }) do assert(not w.apply({ change }).ok and w.head_id() == head) end
end)

test("workspace direction does not constrain the musical dependency order", function()
    local state = ok(Composition.demo())
    state.graph.nodes[1].phase = "orchestration"
    state.graph.nodes[2].phase = "arrangement"
    state.graph.nodes[3].phase = "development"
    state.graph.nodes[4].phase = "materials"
    local w = ok(Workflow.create({ state = state, host = Memory.create() })); ok(w.run())
    assert(w.snapshot().outputs.orchestration.duration == 16)
end)

return { run = function()
    for _, case in ipairs(cases) do
        local success, err = pcall(case.run)
        assert(success, case.name .. ": " .. tostring(err))
    end
    return { name = "test_responsive", count = #cases }
end }
