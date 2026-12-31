local Canvas = require("reaform.core.composition_canvas")
local Composition = require("reaform.core.composition")
local Workflow = require("reaform.workflows.composition_workflow")
local Presenter = require("reaform.workflows.composition_presenter")
local Memory = require("reaform.hosts.memory_host")
local Material = require("reaform.core.material")
local Midi = require("reaform.core.midi_snapshot")
local Graph = require("reaform.core.composition_graph")
local Gui = require("reaper.composition_main")
local Fake = require("reaform.tests.support.composition_ui_fake")
local Data = require("reaform.utils.data")
local Settings = require("reaform.core.transformation_settings")
local cases = {}
local function test(name, fn) cases[#cases + 1] = { name = name, run = fn } end
local function ok(result) assert(result.ok, result.errors[1] and result.errors[1].message); return result.data end
local function fresh()
    local host = Memory.create(); local workflow = ok(Workflow.create({ host = host })); local presenter = Presenter.create(workflow)
    return workflow, presenter, host
end
local function page(presenter, category, name)
    ok(presenter.canvas({ kind = "add_page", category = category or "phrases", label = name or "Theme A" }))
    local vm = presenter.view_model(); return vm.sketchbook.pages[#vm.sketchbook.pages]
end
local function place(presenter, source, row)
    ok(presenter.canvas({ kind = "place", source_id = source, row_id = row })); return presenter.selected_node_id
end
local function frame(instance, options)
    local api, state, diagram = Fake.create(options)
    instance.api, instance.ctx, instance.mermaid = api, {}, diagram
    Gui.render_frame(instance); state.assert_balanced(); return state
end

test("legacy documents project as a palette and canvas without a mutation", function()
    local workflow, presenter = fresh(); local head = workflow.head_id()
    local vm = presenter.view_model()
    assert(vm.sketchbook.palettes[1].node_ids[1] == "motif" and vm.sketchbook.pages[1].row_ids[1] == "form")
    assert(workflow.head_id() == head and not workflow.snapshot().sketchbook)
    assert(Canvas.validate(vm.sketchbook, vm.graph).ok)
end)
test("repeated placements have independent transformations and follow their shared source", function()
    local workflow, presenter = fresh(); local sketch = page(presenter)
    local a = place(presenter, "motif", sketch.row_ids[1]); local b = place(presenter, "motif", sketch.row_ids[1])
    ok(presenter.canvas({ kind = "transform", row_id = sketch.row_ids[1], clip_id = b, operation = { kind = "relation", transpose = 7, duration_scale = 2 } }))
    local state = workflow.snapshot()
    assert(state.outputs[a].events[1].pitch == 60 and state.outputs[b].events[1].pitch == 67)
    assert(state.outputs[sketch.output_id].duration == 12)
    local source = state.sources.motif; source.duration, source.events[3].duration = 6, 4
    ok(presenter.dispatch({ { kind = "source_edit", node_id = "motif", material = source } }))
    assert(workflow.snapshot().outputs[sketch.output_id].duration == 18)
    assert(#Graph.inputs(workflow.snapshot().graph, sketch.row_ids[1]) == 2)
end)
test("rows play simultaneously and sections form a repeatable piece flow", function()
    local workflow, presenter = fresh(); local sketch = page(presenter, "sections", "Section A")
    place(presenter, "motif", sketch.row_ids[1])
    ok(presenter.canvas({ kind = "add_row", page_id = sketch.id, label = "Bass" }))
    local bass = presenter.selected_node_id
    local clip = place(presenter, "motif", bass)
    ok(presenter.canvas({ kind = "transform", row_id = bass, clip_id = clip, operation = { kind = "relation", transpose = -12, duration_scale = 2 } }))
    local section = workflow.snapshot().outputs[sketch.output_id]
    assert(section.duration == 8 and #section.events == 6 and section.events[1].start == 0 and section.events[2].start == 0)
    local performed = Data.copy(section); performed.take_properties = { pitch = 0, playrate = 1 }
    local with_empty_voice = ok(Material.parallel({
        { edge_id = "empty", material = { id = "empty", duration = 0, events = {} } },
        { edge_id = "performed", material = performed },
    }, "with_empty_voice"))
    assert(with_empty_voice.duration == 8 and Data.equal(with_empty_voice.take_properties, performed.take_properties))
    ok(presenter.canvas({ kind = "create_flow" })); local flow = presenter.selected_node_id
    place(presenter, sketch.output_id, flow); place(presenter, sketch.output_id, flow)
    assert(workflow.snapshot().outputs[flow].duration == 16 and #workflow.snapshot().outputs[flow].events == 12)
end)
test("adding a voice to a legacy canvas preserves downstream connections", function()
    local workflow, presenter = fresh(); ok(presenter.run())
    local sketch = presenter.view_model().sketchbook.pages[1]
    ok(presenter.canvas({ kind = "add_row", page_id = sketch.id, label = "Countermelody" }))
    local book = workflow.snapshot().sketchbook
    assert(book.pages[1].output_id ~= "form" and book.pages[1].row_ids[1] == "form")
    assert(Graph.node(workflow.snapshot().graph, book.pages[1].output_id).operation.kind == "parallel")
    assert(workflow.snapshot().graph.edges[3].from == book.pages[1].output_id)
    assert(workflow.snapshot().outputs.orchestration.duration == 16)
end)
test("moving, duplicating and removing clips preserves identity and row order", function()
    local workflow, presenter = fresh(); local sketch = page(presenter)
    local row = sketch.row_ids[1]
    local a, b = place(presenter, "motif", row), place(presenter, "motif", row)
    ok(presenter.canvas({ kind = "transform", row_id = row, clip_id = a, operation = { kind = "relation", transpose = 3 } }))
    ok(presenter.canvas({ kind = "move", row_id = row, clip_id = a, index = 3 }))
    assert(Graph.inputs(workflow.snapshot().graph, row)[2].from == a)
    ok(presenter.canvas({ kind = "duplicate", row_id = row, source_id = a, index = 1 })); local copy = presenter.selected_node_id
    assert(copy ~= a and workflow.snapshot().outputs[copy].events[1].pitch == 63)
    ok(presenter.canvas({ kind = "add_row", page_id = sketch.id, label = "Other voice" })); local target = presenter.selected_node_id
    ok(presenter.canvas({ kind = "move", row_id = target, from_row_id = row, clip_id = b, index = 1 }))
    assert(Graph.inputs(workflow.snapshot().graph, target)[1].from == b and #Graph.inputs(workflow.snapshot().graph, row) == 2)
    ok(presenter.canvas({ kind = "remove", row_id = target, clip_id = b }))
    assert(not Graph.node(workflow.snapshot().graph, b) and workflow.snapshot().outputs[target].duration == 0)
end)
test("canvas references reject cycles, malformed layout and stale drag payloads", function()
    local workflow, presenter = fresh(); local sketch = page(presenter); local head = workflow.head_id()
    assert(not presenter.canvas({ kind = "place", row_id = sketch.row_ids[1], source_id = sketch.output_id }).ok)
    assert(not presenter.canvas({ kind = "place", row_id = "missing", source_id = "motif" }).ok)
    assert(not presenter.canvas({ kind = "move", row_id = sketch.row_ids[1], clip_id = "missing" }).ok)
    local state = workflow.snapshot(); state.sketchbook.pages[2].row_ids = { "missing" }
    assert(not Composition.validate(state).ok and workflow.head_id() == head)
end)
test("legacy direct inputs become local clip variations without editing their source recipe", function()
    local workflow, presenter = fresh(); ok(presenter.run())
    local recipe = workflow.snapshot().graph.nodes[2].operation
    ok(presenter.canvas({ kind = "transform", row_id = "form", clip_id = "development", operation = { kind = "relation", transpose = 12 } }))
    local id = presenter.selected_node_id
    assert(id ~= "development" and Data.equal(workflow.snapshot().graph.nodes[2].operation, recipe))
    assert(workflow.snapshot().outputs[id].events[1].pitch == 72 and workflow.snapshot().outputs.development.events[1].pitch == 60)
end)
test("palettes, canvas layout, recipes and flow survive reload, branches and restore", function()
    local workflow, presenter = fresh(); local sketch = page(presenter, "sections")
    local clip = place(presenter, "motif", sketch.row_ids[1]); local earlier = workflow.head_id()
    ok(presenter.canvas({ kind = "add_palette", label = "Alternatives" })); local palette = workflow.snapshot().sketchbook.palettes[2]
    ok(presenter.canvas({ kind = "file_material", palette_id = palette.id, node_id = clip }))
    local reloaded = ok(Workflow.create({ document = workflow.export(), host = Memory.create() }))
    assert(Data.equal(reloaded.snapshot().sketchbook, workflow.snapshot().sketchbook))
    ok(presenter.branch("alternative", earlier)); ok(presenter.restore(earlier))
    assert(#workflow.snapshot().sketchbook.palettes == 1)
    ok(presenter.inspect_revision(earlier)); assert(not presenter.canvas({ kind = "add_palette", label = "Forbidden" }).ok)
end)
test("musical and detailed diagrams preserve the hierarchy and shared selection", function()
    local workflow, presenter = fresh(); local sketch = page(presenter, "sections")
    local clip = place(presenter, "motif", sketch.row_ids[1]); local vm = presenter.view_model()
    assert(vm.canvas_location.page_id == sketch.id and vm.canvas_location.clip_id == clip)
    local visible, detailed = {}, {}
    for _, item in ipairs(vm.musical_flow.stages) do visible[item.id] = true end
    for _, item in ipairs(vm.recipe_flow.stages) do detailed[item.id] = true end
    assert(not visible[clip] and detailed[clip] and visible[sketch.output_id] and visible[sketch.row_ids[1]])
    assert(vm.musical_flow.selected_stage_id == "motif")
    local found = false; for _, edge in ipairs(vm.musical_flow.edges) do if edge.from == "motif" and edge.to == sketch.row_ids[1] then found = true end end
    assert(found)
end)
test("retrograde, rests and inversion transform notes without altering the source", function()
    local source = Material.demo(); source.duration = 6
    for _, event in ipairs(source.events) do event.start = event.start + 1 end
    local before = Data.copy(source)
    local output = ok(Material.variation(source, "clip", { trim_start = true, trim_end = true, retrograde = true,
        inversion_axis = 60, transpose = 12, duration_scale = 2, leading_silence = 1, ending_silence = 3 }))
    assert(Data.equal(source, before) and output.duration == 12)
    assert(output.events[1].pitch == 65 and output.events[1].start == 1 and output.events[3].start == 7)
end)
test("raw MIDI variations keep channel, note pairing, flags and opaque messages", function()
    local source = { id = "raw", duration = 4, events = {
        { id = "on", kind = "midi", start = 1, message_hex = "923C64", flags = 2 },
        { id = "cc", kind = "midi", start = 1.5, message_hex = "B20140" },
        { id = "off", kind = "midi", start = 3, message_hex = "823C20", flags = 2 },
        { id = "meta", kind = "midi", start = 0, message_hex = "FF016869" },
    } }
    local output = ok(Material.variation(source, "clip", { retrograde = true, transpose = 5 }))
    assert(output.events[1].message_hex == "924164" and output.events[1].start == 1 and output.events[1].flags == 2)
    assert(output.events[3].message_hex == "824120" and output.events[3].start == 3)
    assert(output.events[2].message_hex == "B20140" and output.events[4].message_hex == "FF016869")
    assert(Midi.render(output, 960).ok)
    table.remove(source.events, 3); assert(not Material.variation(source, "broken", { retrograde = true }).ok)
end)
test("palette/canvas actions queue outside drawing and drag creates a live placement", function()
    local instance = ok(Gui.create_app({ load = false, autosave = false }))
    local sketch = page(instance.presenter)
    instance.canvas_ui = { surface = "Palette & Canvas", filter = "all", zoom = 28, page_id = sketch.id, request_page = sketch.id }
    local initial = instance.workflow.head_id()
    frame(instance, { drops = { ["+ Clip##" .. sketch.row_ids[1]] = { kind = "REAFORM_MATERIAL", value = "motif" } } })
    assert(instance.workflow.head_id() == initial and #instance.pending == 1)
    instance.process_pending(); assert(instance.workflow.snapshot().outputs[sketch.row_ids[1]].duration == 4)
    assert(instance.presenter.view_model().canvas_location.row_id == sketch.row_ids[1])
    instance.canvas_ui.request_page = sketch.id
    frame(instance, { active_tab = sketch.label .. "##canvas/" .. sketch.id, click = "Use Canvas As Material" }); instance.process_pending()
    local filed = false
    for _, id in ipairs(instance.workflow.snapshot().sketchbook.palettes[1].node_ids) do if id == sketch.output_id then filed = true end end
    assert(filed and instance.canvas_ui.material_id == sketch.output_id)
end)
test("all new surfaces render with balanced scopes and without host calls", function()
    local instance = ok(Gui.create_app({ load = false, autosave = false }))
    page(instance.presenter, "sections"); ok(instance.presenter.canvas({ kind = "create_flow" }))
    for _, surface in ipairs({ "Palette & Canvas", "Arrange Piece", "Composition Map", "Orchestrate", "Inspector", "History / Compare", "Project / Setup" }) do
        instance.canvas_ui = { surface = surface, filter = "all", zoom = 28 }
        frame(instance)
    end
    instance.canvas_ui.surface = "Palette & Canvas"; frame(instance, { width = 700 })
    frame(instance, { hidden_child = "##musical_canvas" }); frame(instance, { hidden_tabs = true })
end)
test("the musical example is a complete private palette, two voices, sections and A-B-A flow", function()
    local example = require("examples.palette_canvas").create()
    assert(Composition.validate(example).ok and #example.bindings == 0)
    local book = example.sketchbook
    assert(#book.palettes[1].node_ids == 3 and #book.pages == 3 and #book.pages[1].row_ids == 2)
    assert(example.outputs[book.flow_id].duration == 24)
    local instance = ok(Gui.create_app({ load = false, autosave = false, example = "palette" }))
    frame(instance)
    assert(instance.presenter.view_model().sketchbook.flow_id and #instance.pending == 0)
end)
test("raw retrograde puts a prior note off before a repeated pitch at the same tick", function()
    local material = { id = "repeated", duration = 2, events = {
        { id = "on1", kind = "midi", start = 0, message_hex = "903C64" },
        { id = "off1", kind = "midi", start = 1, message_hex = "803C00" },
        { id = "on2", kind = "midi", start = 1, message_hex = "903C64" },
        { id = "off2", kind = "midi", start = 2, message_hex = "803C00" },
    } }
    local result = ok(Material.variation(material, "reverse", { retrograde = true }))
    assert(result.events[2].start == 1 and result.events[2].message_hex == "803C00")
    assert(result.events[3].start == 1 and result.events[3].message_hex == "903C64")
    -- Musical IDs have no ordering meaning: merging voices must retain the
    -- source's same-tick MIDI order, including note-off before repeated note-on.
    result.events[2].id, result.events[3].id = "z_off", "a_on"
    local combined = ok(Material.parallel({ { edge_id = "voice", material = result } }, "canvas"))
    assert(combined.events[2].message_hex == "803C00" and combined.events[3].message_hex == "903C64")
end)
test("legacy clip variations and copies preserve pinned input material", function()
    local workflow, presenter = fresh(); ok(presenter.run())
    local pinned = workflow.head_id()
    ok(presenter.dispatch({ { kind = "edge", edge_id = "development_form", mode = "pinned", revision_id = pinned } }))
    ok(presenter.canvas({ kind = "duplicate", row_id = "form", source_id = "development" }))
    local copy = presenter.selected_node_id
    local copied_reference = Graph.inputs(workflow.snapshot().graph, copy)[1]
    assert(copied_reference.mode == "pinned" and copied_reference.revision_id == pinned)
    ok(presenter.canvas({ kind = "transform", row_id = "form", clip_id = "development", operation = { kind = "relation", transpose = 12 } }))
    local varied = presenter.selected_node_id
    local reference = Graph.inputs(workflow.snapshot().graph, varied)[1]
    assert(reference.from == "development" and reference.mode == "pinned" and reference.revision_id == pinned)
    for _, edge in ipairs(Graph.inputs(workflow.snapshot().graph, "form")) do assert(edge.mode == "auto" and not edge.revision_id) end
    assert(workflow.snapshot().outputs[varied].events[1].pitch == 72)
    local source = workflow.snapshot().sources.motif; source.events[1].pitch = 64
    ok(presenter.dispatch({ { kind = "source_edit", node_id = "motif", material = source } }))
    assert(workflow.snapshot().outputs[varied].events[1].pitch == 72 and workflow.snapshot().outputs[copy].events[1].pitch == 60)
end)

test("legacy canvas grouping leaves historical downstream pins on their original node", function()
    local workflow, presenter = fresh(); ok(presenter.run())
    local pinned = workflow.head_id(); local sketch = presenter.view_model().sketchbook.pages[1]
    local edge = Graph.inputs(workflow.snapshot().graph, "orchestration")[1]
    ok(presenter.dispatch({ { kind = "edge", edge_id = edge.id, mode = "pinned", revision_id = pinned } }))
    ok(presenter.canvas({ kind = "add_row", page_id = sketch.id, label = "Bass" }))
    local reference = Graph.inputs(workflow.snapshot().graph, "orchestration")[1]
    assert(reference.from == "form" and reference.revision_id == pinned)
    assert(workflow.snapshot().statuses.orchestration.state == "ready")
end)

test("row hints and drag payloads identify shared legacy material in the intended row", function()
    local instance = ok(Gui.create_app({ load = false, autosave = false }))
    local sketch = page(instance.presenter); local destination = sketch.row_ids[1]
    local state = instance.workflow.snapshot(); local legacy = Canvas.default(state)
    local other = { id = "legacy_other", label = "Other", operation = { kind = "sequence" }, phase = "development" }
    state.graph.nodes[#state.graph.nodes + 1] = other
    state.graph.edges[#state.graph.edges + 1] = { id = "legacy_shared", from = "development", to = other.id, mode = "auto", order = 1 }
    legacy.pages[#legacy.pages + 1] = { id = "legacy_other_page", label = "Other", category = "phrases", output_id = other.id, row_ids = { other.id } }
    ok(instance.presenter.dispatch({ { kind = "graph", graph = state.graph }, { kind = "sketchbook", sketchbook = legacy } }))
    local location = Canvas.location(legacy, state.graph, "development", other.id)
    assert(location.row_id == other.id and location.page_id == "legacy_other_page")
    instance.canvas_ui = { surface = "Palette & Canvas", filter = "all", zoom = 28, page_id = sketch.id, request_page = sketch.id }
    local payload = ok(require("reaform.core.persistence").encode_value({ clip_id = "development", row_id = other.id }))
    frame(instance, { drops = { ["+ Clip##" .. destination] = { kind = "REAFORM_CLIP", value = payload } } })
    instance.process_pending()
    assert(#Graph.inputs(instance.workflow.snapshot().graph, other.id) == 0)
    assert(Graph.inputs(instance.workflow.snapshot().graph, destination)[1].from == "development")
    assert(Graph.inputs(instance.workflow.snapshot().graph, "form")[1].from == "development")
end)
local function settings_app()
    local instance = ok(Gui.create_app({ load = false, autosave = false }))
    local sketch = page(instance.presenter)
    local a, b = place(instance.presenter, "motif", sketch.row_ids[1]), place(instance.presenter, "motif", sketch.row_ids[1])
    ok(instance.presenter.select_node(a))
    instance.canvas_ui = { surface = "Palette & Canvas", filter = "all", zoom = 28, page_id = sketch.id, request_page = sketch.id, row_id = sketch.row_ids[1] }
    return instance, sketch, a, b
end
local function output_link(instance, node_id, name)
    local binding = Memory.binding(name, node_id, "output")
    instance.host.add_item(binding, instance.workflow.snapshot().outputs[node_id])
    ok(instance.presenter.dispatch({ { kind = "bind", binding = binding } }))
    return binding
end

test("changing settings rebuilds linked MIDI from source without compounding or idle writes", function()
    local instance, sketch, a, b = settings_app()
    local row_binding = output_link(instance, sketch.row_ids[1], "settings_row")
    local clip_binding = output_link(instance, a, "settings_clip")
    local before, writes = instance.workflow.head_id(), instance.host.write_count
    frame(instance, { numbers = { ["Transpose (semitones)##" .. a .. "/transpose"] = 3,
        ["Duration ratio##" .. a .. "/ratio"] = 2 } })
    assert(instance.workflow.head_id() == before and instance.host.write_count == writes and #instance.pending == 1)
    instance.process_pending()
    local state = instance.workflow.snapshot()
    assert(state.outputs[a].events[1].pitch == 63 and state.outputs[a].duration == 8)
    assert(state.outputs[b].events[1].pitch == 60 and state.sources.motif.events[1].pitch == 60)
    assert(instance.host.write_count == writes + 2)
    assert(ok(instance.host.read(row_binding)).length_beats == 12 and ok(instance.host.read(clip_binding)).length_beats == 8)
    assert(ok(instance.host.read(row_binding)).midi_hex == ok(Midi.render(state.outputs[sketch.row_ids[1]], 960)))
    frame(instance, { numbers = { ["Transpose (semitones)##" .. a .. "/transpose"] = 5 } }); instance.process_pending()
    assert(instance.workflow.snapshot().outputs[a].events[1].pitch == 65)
    local current, count = instance.workflow.head_id(), instance.host.write_count
    frame(instance); instance.process_pending(); frame(instance); instance.process_pending()
    assert(instance.workflow.head_id() == current and instance.host.write_count == count)
    local source = instance.workflow.snapshot().sources.motif; source.events[1].pitch = 61
    ok(instance.presenter.dispatch({ { kind = "source_edit", node_id = "motif", material = source } }))
    assert(instance.workflow.snapshot().outputs[a].events[1].pitch == 66 and instance.workflow.snapshot().outputs[b].events[1].pitch == 61)
end)

test("bypass keeps saved settings, survives reload and restores the transformed result", function()
    local instance, sketch, a = settings_app()
    frame(instance, { numbers = { ["Transpose (semitones)##" .. a .. "/transpose"] = 4,
        ["Duration ratio##" .. a .. "/ratio"] = 1.5 } }); instance.process_pending()
    frame(instance, { checks = { ["Bypass transformations##" .. a .. "/bypass"] = true } }); instance.process_pending()
    local state = instance.workflow.snapshot()
    assert(state.outputs[a].events[1].pitch == 60 and state.outputs[a].duration == 4)
    assert(Graph.node(state.graph, a).operation.transpose == 4 and Graph.node(state.graph, a).operation.duration_scale == 1.5)
    local reloaded = ok(Workflow.create({ document = instance.workflow.export(), host = Memory.create() }))
    assert(Graph.node(reloaded.snapshot().graph, a).operation.bypass and reloaded.snapshot().outputs[a].duration == 4)
    local map = Canvas.diagram(state, a, false); local bypass_label = false
    for _, edge in ipairs(map.edges) do if edge.label:find("bypassed", 1, true) then bypass_label = true end end
    assert(bypass_label)
    frame(instance, { checks = { ["Bypass transformations##" .. a .. "/bypass"] = false } }); instance.process_pending()
    assert(instance.workflow.snapshot().outputs[a].events[1].pitch == 64 and instance.workflow.snapshot().outputs[a].duration == 6)
    frame(instance, { click = "Reset Transformations" }); instance.process_pending()
    assert(instance.workflow.snapshot().outputs[a].events[1].pitch == 60 and instance.workflow.snapshot().outputs[sketch.row_ids[1]].duration == 8)
end)

test("manual settings can be staged, reverted, applied, or switched to automatic", function()
    local instance, _, a = settings_app(); local initial = instance.workflow.head_id()
    frame(instance, { checks = { ["Update MIDI automatically"] = false }, numbers = { ["Transpose (semitones)##" .. a .. "/transpose"] = 9 } })
    assert(#instance.pending == 0 and instance.workflow.head_id() == initial)
    frame(instance, { click = "Revert Pending Changes" }); frame(instance, { click = "Apply Clip Changes" })
    assert(#instance.pending == 0 and instance.workflow.head_id() == initial)
    frame(instance, { numbers = { ["Transpose (semitones)##" .. a .. "/transpose"] = 7 } })
    frame(instance, { click = "Apply Clip Changes" }); instance.process_pending()
    assert(instance.workflow.snapshot().outputs[a].events[1].pitch == 67)
    frame(instance, { numbers = { ["Transpose (semitones)##" .. a .. "/transpose"] = 2 } })
    assert(#instance.pending == 0)
    frame(instance, { checks = { ["Update MIDI automatically"] = true } }); instance.process_pending()
    assert(instance.workflow.snapshot().outputs[a].events[1].pitch == 62)
end)

test("history inspection and restoration do not reapply obsolete UI setting drafts", function()
    local instance, _, a = settings_app(); local earlier = instance.workflow.head_id()
    frame(instance, { numbers = { ["Transpose (semitones)##" .. a .. "/transpose"] = 7 } }); instance.process_pending()
    local later = instance.workflow.head_id()
    ok(instance.presenter.inspect_revision(earlier))
    frame(instance, { numbers = { ["Transpose (semitones)##" .. a .. "/transpose"] = 12 } })
    assert(#instance.pending == 0 and instance.workflow.head_id() == later)
    ok(instance.presenter.inspect_revision(nil)); ok(instance.presenter.restore(earlier))
    local restored = instance.workflow.head_id()
    frame(instance); instance.process_pending()
    assert(instance.workflow.head_id() == restored and instance.workflow.snapshot().outputs[a].events[1].pitch == 60)
end)

test("invalid realizations retain linked MIDI while bypass can restore a ready output", function()
    local instance, _, a = settings_app(); local binding = output_link(instance, a, "invalid_settings")
    local previous = ok(instance.host.read(binding)); local writes = instance.host.write_count
    frame(instance, { numbers = { ["Transpose (semitones)##" .. a .. "/transpose"] = 100 } }); instance.process_pending()
    assert(instance.workflow.snapshot().statuses[a].state == "conflict" and instance.host.write_count == writes)
    assert(Data.equal(ok(instance.host.read(binding)), previous) and instance.workflow.snapshot().outputs[a].events[1].pitch == 60)
    frame(instance, { checks = { ["Bypass transformations##" .. a .. "/bypass"] = true } }); instance.process_pending()
    assert(instance.workflow.snapshot().statuses[a].state == "ready" and Graph.node(instance.workflow.snapshot().graph, a).operation.transpose == 100)
end)

test("failed MIDI writes roll back settings without repeated idle retries", function()
    local instance, _, a = settings_app(); local binding = output_link(instance, a, "failed_settings")
    local initial, previous = instance.workflow.head_id(), ok(instance.host.read(binding))
    instance.host.failures.write_at = instance.host.write_count + 1
    frame(instance, { numbers = { ["Transpose (semitones)##" .. a .. "/transpose"] = 2 } }); instance.process_pending()
    assert(instance.workflow.head_id() == initial and Data.equal(ok(instance.host.read(binding)), previous))
    local writes = instance.host.write_count
    frame(instance); instance.process_pending()
    assert(instance.host.write_count == writes and #instance.pending == 0)
    instance.host.failures.write_at = nil
    frame(instance, { click = "Apply Clip Changes" }); instance.process_pending()
    assert(instance.workflow.snapshot().outputs[a].events[1].pitch == 62)
end)

test("reset retains realization constraints and bypass is restricted to variation recipes", function()
    local operation = { kind = "relation", transpose = 5, inversion_axis = 60, bypass = true, repeats = 2,
        instrument = "Cello", pitch_min = 36, pitch_max = 84, fixed_duration = 4 }
    local reset = Settings.reset(operation)
    assert(reset.instrument == "Cello" and reset.pitch_min == 36 and reset.fixed_duration == 4)
    assert(not reset.transpose and not reset.bypass and not reset.inversion_axis and not reset.repeats)
    assert(Settings.normalize(reset).duration_scale == 1 and operation.transpose == 5)
    local state = Composition.demo().data
    state.graph.nodes[1].operation.bypass = true; assert(not Composition.validate(state).ok)
    state.graph.nodes[1].operation.bypass = nil
    state.graph.nodes[3].operation.bypass = "yes"; assert(not Composition.validate(state).ok)
end)

test("the clip inspector opens explicit row MIDI links without binding or writing", function()
    local instance, sketch = settings_app(); local before = instance.workflow.head_id()
    frame(instance, { click = "Link Row MIDI Output" })
    assert(instance.canvas_ui.surface == "Inspector" and instance.canvas_ui.inspector_tab == "MIDI Links")
    assert(instance.presenter.selected_node_id == sketch.row_ids[1] and instance.workflow.head_id() == before)
    assert(#instance.workflow.snapshot().bindings == 0 and #instance.pending == 0)
end)
return { run = function()
    for _, case in ipairs(cases) do local success, err = pcall(case.run); assert(success, case.name .. ": " .. tostring(err)) end
    return { name = "test_composition_canvas", count = #cases }
end }
