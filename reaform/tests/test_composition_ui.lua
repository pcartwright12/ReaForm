local Gui = require("reaper.composition_main")
local Presenter = require("reaform.workflows.composition_presenter")
local Workflow = require("reaform.workflows.composition_workflow")
local Composition = require("reaform.core.composition")
local Material = require("reaform.core.material")
local Memory = require("reaform.hosts.memory_host")
local Data = require("reaform.utils.data")
local File = require("reaform.core.document_file")
local Ids = require("reaform.core.ids")
local Fake = require("reaform.tests.support.composition_ui_fake")
local cases = {}
local function test(name, fn) cases[#cases + 1] = { name = name, run = fn } end
local function ok(result) assert(result.ok, result.errors[1] and result.errors[1].message); return result.data end
local function app(options)
    options = options or {}; options.load, options.autosave = false, false
    return ok(Gui.create_app(options))
end
local function frame(instance, options)
    options = options or {}
    if options.phase then ok(instance.presenter.select_phase(options.phase)); options.phase = nil end
    if options.surface or options.tab then
        instance.canvas_ui = instance.canvas_ui or { filter = "all", zoom = 28 }
        instance.canvas_ui.surface = options.surface or (options.tab == "History / Compare" and "History / Compare" or "Inspector")
    end
    local api, state, graph = Fake.create(options)
    instance.api, instance.ctx, instance.mermaid = api, {}, graph
    Gui.render_frame(instance); state.assert_balanced()
    return state
end
test("construction is offline and opens the graph workbench", function()
    local instance = app()
    local state = frame(instance)
    local vm = instance.presenter.view_model()
    assert(#vm.guide.stages == 4 and #vm.guide.edges == 0 and vm.guide.stages[3].label == "Arrange")
    assert(state.buttons["Augment##add/augment"] and state.buttons["Inspector"])
    assert(instance.mode == "demo" and not instance.monitoring)
    assert(not Gui.create_app({ mode = "invalid", load = false, autosave = false }).ok)
end)
test("phase selection changes the selected stage", function()
    local instance = app(); frame(instance, { phase = "development" })
    assert(instance.presenter.view_model().selected_node_id == "development")
end)
test("every tab closes its renderer scopes", function()
    local instance = app()
    for _, tab in ipairs({ "Stage", "Add / Gather", "Intent / Review", "History / Compare", "Connections", "MIDI Links", "Workspace / Recovery" }) do frame(instance, { tab = tab }) end
    frame(instance, { visible = false }); frame(instance, { hidden_tabs = true })
    frame(instance, { hidden_child = "##composition_guide" }); frame(instance, { hidden_child = "##Stage" })
    frame(instance, { open = false }); assert(not instance.open)
end)
test("linked-mode rendering never reads or dispatches the injected host", function()
    local calls = 0
    local native = setmetatable({}, { __index = function() return function() calls = calls + 1; error("native access during render") end end })
    local instance = app({ mode = "reaper", api = native })
    assert(instance.workflow.snapshot().environment.mode == "reaper")
    for _, tab in ipairs({ "Stage", "Add / Gather", "Intent / Review", "History / Compare", "Connections", "MIDI Links", "Workspace / Recovery" }) do frame(instance, { tab = tab }) end
    assert(calls == 0)
end)
test("renderer queues execution until outside all ImGui scopes", function()
    local instance = app()
    local initial = instance.workflow.head_id()
    frame(instance, { click = "Run All" })
    assert(instance.workflow.head_id() == initial and #instance.pending == 1)
    instance.process_pending()
    assert(instance.workflow.snapshot().outputs.orchestration.duration == 16)
    assert(instance.presenter.message == "Composition run recorded.")
end)
test("source duration flows through the four phases from a queued control", function()
    local instance = app(); ok(instance.presenter.run())
    frame(instance, { tab = "Stage", click = "Demonstrate 4 ↔ 6 Beat Source Change" }); instance.process_pending()
    assert(instance.workflow.snapshot().outputs.orchestration.duration == 24)
end)
test("historical inspection blocks edits and restore records a new revision", function()
    local instance = app(); ok(instance.presenter.run())
    local old = instance.workflow.head_id()
    local changed = Material.demo(); changed.duration = 6
    ok(instance.presenter.dispatch({ { kind = "source_edit", node_id = "motif", material = changed } }))
    local head = instance.workflow.head_id()
    ok(instance.presenter.inspect_revision(old))
    local vm = instance.presenter.view_model()
    assert(vm.historical and #vm.changes > 0 and vm.detail.material.duration == 4)
    assert(not instance.presenter.run().ok)
    local state = frame(instance, { click = "Run All" }); assert(not state.buttons["Run All"] and #instance.pending == 0)
    ok(instance.presenter.restore(old))
    assert(instance.workflow.head_id() ~= head and instance.workflow.head_id() ~= old)
    assert(instance.workflow.snapshot().outputs.orchestration.duration == 16 and not instance.presenter.view_model().historical)
end)
test("branches preserve distinct realizations and meaningful notifications", function()
    local instance = app(); ok(instance.presenter.run()); local old = instance.workflow.head_id()
    ok(instance.presenter.branch("variation", old))
    assert(instance.presenter.message:find("Branch created", 1, true))
    local changed = Material.demo(); changed.duration = 6
    ok(instance.presenter.dispatch({ { kind = "source_edit", node_id = "motif", material = changed } }))
    ok(instance.presenter.checkout("variation")); assert(instance.workflow.snapshot().outputs.orchestration.duration == 16)
    ok(instance.presenter.checkout("main")); assert(instance.workflow.snapshot().outputs.orchestration.duration == 24)
end)
test("graph editing rejects cycles and protects depended-on sources", function()
    local instance = app(); ok(instance.presenter.run())
    assert(not instance.presenter.connect("orchestration", "development").ok)
    assert(not instance.presenter.remove_stage("motif").ok)
    ok(instance.presenter.add_stage("relation", "development", "Variant", "motif"))
    local vm = instance.presenter.view_model(); local id = vm.detail.node.id
    assert(vm.selected_phase == "development" and vm.detail.material.duration == 4)
    ok(instance.presenter.remove_stage(id)); assert(#instance.workflow.snapshot().graph.nodes == 4)
end)
test("action recipes accept arbitrary JSON and preserve a missing-action status", function()
    local instance = app(); ok(instance.presenter.select_phase("development"))
    frame(instance, { tab = "Stage", click = "Apply Action Recipe", inputs = {
        ["REAPER action ID / named command##development/action"] = "_MY_CUSTOM_ACTION",
        ["Action parameters (JSON)##development/parameters"] = '{"variation":{"density":0.5}}',
    } })
    instance.process_pending()
    local state = instance.workflow.snapshot()
    assert(state.graph.nodes[2].operation.action.parameters.variation.density == 0.5)
    assert(state.statuses.development.state ~= "ready" and instance.presenter.error)
end)
test("malformed document structures return errors without losing the current session", function()
    local source = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/")
    local path = (source:match("^(.*)/[^/]+$") or ".") .. "/" .. Ids.generate("ui_document_test") .. ".json"
    local success, err = pcall(function()
        local instance = app(); local head = instance.workflow.head_id()
        for _, document in ipairs({ { history = 5 }, { history = { branches = 2 } }, { history = { current_branch = "main", branches = { main = "r1" }, revisions = { r1 = { state = { environment = 42 } } } } } }) do
            ok(File.save(path, document)); assert(not instance.load(path).ok); assert(instance.workflow.head_id() == head)
        end
    end)
    os.remove(path); assert(success, err)
end)
test("document reopens offline with durable history and monitoring disabled", function()
    local source = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/")
    local path = (source:match("^(.*)/[^/]+$") or ".") .. "/" .. Ids.generate("ui_document_test") .. ".json"
    local success, err = pcall(function()
        local instance = app(); ok(instance.presenter.run()); ok(instance.workflow.save(path))
        local reopened = ok(Gui.create_app({ path = path, autosave = false }))
        assert(reopened.mode == "demo" and not reopened.monitoring and reopened.workflow.head_id() == instance.workflow.head_id())
    end)
    os.remove(path); assert(success, err)
end)
test("view models are independent of immutable composition state", function()
    local workflow = ok(Workflow.create({ host = Memory.create() })); local presenter = Presenter.create(workflow)
    local vm = presenter.view_model(); vm.detail.node.label = "changed"; vm.graph.nodes[1].label = "changed"
    assert(presenter.view_model().detail.node.label == "Motif" and workflow.snapshot().graph.nodes[1].label == "Motif")
    local invalid = ok(Composition.demo()); invalid.environment = { mode = "unknown" }
    assert(not Composition.validate(invalid).ok)
    assert(not workflow.apply({ kind = "source_edit" }).ok)
    assert(not Workflow.create({ document = { schema_version = 1, history = workflow.export().history, attempts = { bad = true } } }).ok)
    assert(Data.equal(workflow.snapshot(), workflow.current_revision().state))
    local many = Material.demo()
    for index = 4, 80 do many.events[index] = Data.copy(many.events[1]); many.events[index].id = "note" .. index end
    ok(workflow.apply({ { kind = "source_edit", node_id = "motif", material = many } }))
    local preview = presenter.view_model()
    assert(preview.detail.event_count == 80 and #preview.detail.material.events == 32)
    assert(#workflow.snapshot().sources.motif.events == 80 and #workflow.current_revision().state.outputs.motif.events == 80)
end)
test("orchestration can start with independent material and retain selection in the map", function()
    local instance = app()
    frame(instance, { phase = "orchestration" })
    frame(instance, { tab = "Add / Gather", click = "Create Empty Material", inputs = { ["New stage name##stage_name"] = "Breathy texture" } })
    instance.process_pending()
    local vm = instance.presenter.view_model()
    assert(vm.selected_phase == "orchestration" and vm.detail.node.operation.kind == "source")
    assert(vm.detail.material.duration == 4 and vm.detail.event_count == 0)
    local id = vm.selected_node_id
    ok(instance.presenter.select_node("motif")); ok(instance.presenter.select_node(id))
    assert(instance.presenter.view_model().selected_phase == "orchestration")
end)

test("musical context and review edits preserve sound without executing actions or writes", function()
    local instance = app(); ok(instance.presenter.run())
    local host = instance.host
    local binding = Memory.binding("output", "orchestration", "output")
    host.add_item(binding, instance.workflow.snapshot().outputs.orchestration)
    ok(instance.presenter.dispatch({ { kind = "bind", binding = binding } }))
    local output = instance.workflow.snapshot().outputs.orchestration
    local log_count, writes = #host.log, host.write_count
    ok(instance.presenter.annotate("orchestration", "development", "Return", { level = "section", role = "Return", intent = "A quiet recollection" }))
    assert(instance.presenter.view_model().selected_node_id == "orchestration" and instance.presenter.view_model().selected_phase == "development")
    ok(instance.presenter.review("orchestration", "keep", "Keep the transparent register"))
    local vm = instance.presenter.view_model()
    ok(instance.presenter.select_node("orchestration")); vm = instance.presenter.view_model()
    assert(vm.selected_phase == "development" and vm.detail.node.musical.level == "section" and vm.detail.review_current)
    assert(Data.equal(instance.workflow.snapshot().outputs.orchestration, output))
    assert(#host.log == log_count and host.write_count == writes)
end)

test("review decisions survive updates but flag changed realizations for another review", function()
    local instance = app(); ok(instance.presenter.run()); ok(instance.presenter.select_node("orchestration"))
    ok(instance.presenter.review("orchestration", "keep", "Original pass"))
    local reviewed = instance.workflow.head_id()
    local material = instance.workflow.snapshot().sources.motif; material.duration, material.events[3].duration = 6, 4
    ok(instance.presenter.dispatch({ { kind = "source_edit", node_id = "motif", material = material } }))
    local vm = instance.presenter.view_model()
    assert(vm.detail.node.musical.review_state == "keep" and not vm.detail.review_current)
    ok(instance.presenter.inspect_revision(reviewed)); assert(instance.presenter.view_model().detail.review_current)
    assert(not instance.presenter.review("orchestration", "revisit", "Forbidden historical edit").ok)
    ok(instance.presenter.inspect_revision(nil)); ok(instance.presenter.review("orchestration", "revisit", "Shorten the return"))
    assert(instance.presenter.view_model().detail.review_current)
end)

test("composition intent and context persist alongside backward compatible documents", function()
    local instance = app(); ok(instance.presenter.run())
    ok(instance.presenter.dispatch({ { kind = "brief", text = "Start sparse; one central climax; dissolve." } }))
    ok(instance.presenter.annotate("form", "arrangement", "Main span", { level = "section", role = "Climax" }))
    ok(instance.presenter.review("form", "revisit", "Needs a longer approach"))
    local reopened = ok(Workflow.create({ document = instance.workflow.export(), host = Memory.create() }))
    assert(reopened.snapshot().brief:find("central climax", 1, true))
    assert(reopened.snapshot().graph.nodes[3].musical.review_notes == "Needs a longer approach")
    local legacy = ok(Composition.demo()); legacy.brief = nil
    for _, node in ipairs(legacy.graph.nodes) do node.musical = nil end
    assert(Composition.validate(legacy).ok)
    local head = instance.workflow.head_id()
    assert(not instance.presenter.annotate("motif", "bad", nil, { level = "phrase" }).ok)
    assert(not instance.presenter.dispatch({ { kind = "brief", text = 42 } }).ok)
    assert(instance.workflow.head_id() == head)
end)

test("independent copies do not rerun existing actions or follow their former source", function()
    local instance = app(); ok(instance.presenter.run()); local before = #instance.host.log
    ok(instance.presenter.add_stage("source", "materials", "Independent phrase", nil, {
        material = instance.workflow.snapshot().outputs.development, musical = { level = "phrase" } }))
    local id = instance.presenter.view_model().selected_node_id
    assert(#instance.host.log == before and instance.workflow.snapshot().outputs[id].duration == 8)
    local material = instance.workflow.snapshot().sources.motif; material.duration, material.events[3].duration = 6, 4
    ok(instance.presenter.dispatch({ { kind = "source_edit", node_id = "motif", material = material } }))
    assert(instance.workflow.snapshot().outputs[id].duration == 8 and instance.workflow.snapshot().outputs.development.duration == 12)
end)

test("source authoring validates JSON before committing and propagates valid edits", function()
    local instance = app(); ok(instance.presenter.run())
    frame(instance, { tab = "Stage", click = "Edit Source Data" })
    local head = instance.workflow.head_id()
    frame(instance, { click = "Save Source Material", inputs = { ["Source material (JSON)##motif"] = "invalid json" } })
    instance.process_pending(); assert(instance.workflow.head_id() == head and instance.presenter.error)
    local material = instance.workflow.snapshot().sources.motif; material.duration, material.events[3].duration = 6, 4
    local json = require("reaform.core.persistence").encode_value(material).data
    frame(instance, { click = "Save Source Material", inputs = { ["Source material (JSON)##motif"] = json } })
    instance.process_pending(); assert(instance.workflow.snapshot().outputs.orchestration.duration == 24)
end)
test("sketching notes works without source JSON and extends musical length", function()
    local instance = app(); ok(instance.presenter.run())
    local head = instance.workflow.head_id()
    frame(instance, { tab = "Stage", click = "Add Note To Sketch", inputs = { ["New note: MIDI pitch##motif/note_pitch"] = "128" } })
    instance.process_pending(); assert(instance.workflow.head_id() == head and instance.presenter.error)
    frame(instance, { click = "Add Note To Sketch", inputs = {
        ["New note: MIDI pitch##motif/note_pitch"] = "72", ["New note: start beat##motif/note_start"] = "5",
        ["New note: length in beats##motif/note_length"] = "2", ["New note: channel (1-16)##motif/note_channel"] = "2",
    } })
    instance.process_pending()
    local source = instance.workflow.snapshot().sources.motif
    assert(source.duration == 7 and #source.events == 4 and source.events[4].pitch == 72 and source.events[4].channel == 1)
    assert(instance.workflow.snapshot().outputs.orchestration.duration == 28)
end)

test("musical settings and sequence placements are queued and preserve update policies", function()
    local instance = app(); ok(instance.presenter.run()); ok(instance.presenter.select_node("form"))
    local revision = instance.workflow.head_id()
    ok(instance.presenter.dispatch({ { kind = "edge", edge_id = "development_form", mode = "pinned", revision_id = revision } }))
    frame(instance, { tab = "Connections", click = "Apply Input Placement##development_form",
        checks = { ["Include input##development_form"] = false }, inputs = { ["Silence before input (beats)##edge/development_form/gap"] = "2" } })
    instance.process_pending()
    local edge = instance.workflow.snapshot().graph.edges[2]
    assert(edge.mode == "pinned" and edge.revision_id == revision and edge.enabled == false and edge.gap_before == 2)
    frame(instance, { click = "Apply Musical Settings", inputs = { ["Silence after arrangement (beats)##form/silence"] = "3" } })
    instance.process_pending()
    assert(instance.workflow.snapshot().outputs.form.duration == 3 and #instance.workflow.snapshot().outputs.form.events == 0)
    assert(instance.presenter.view_model().flow.edges[2].label:find("omitted", 1, true))
end)

test("linked listening is deferred and rejects unobserved edits", function()
    local host, listening = Memory.create(), 0
    host.set_workspace = function() end
    host.listen = function() listening = listening + 1; return require("reaform.utils.result").ok(true) end
    local instance = app({ mode = "reaper", host = host }); ok(instance.presenter.run())
    local binding = Memory.binding("listen", "motif", "source"); host.add_item(binding, instance.workflow.snapshot().sources.motif)
    ok(instance.presenter.dispatch({ { kind = "bind", binding = binding } }))
    frame(instance, { tab = "Stage", click = "Listen in Project Context" }); assert(listening == 0)
    instance.process_pending(); assert(listening == 1)
    local edited = instance.workflow.snapshot().sources.motif; edited.duration = 7
    host.external_edit(binding, edited)
    assert(not instance.listen(binding.id).ok and listening == 1)
end)
test("gather captures selected MIDI as a new source without running unrelated stages", function()
    local native_api = require("reaform.tests.support.reaper_api_fake").create()
    local instance = app({ mode = "reaper", api = native_api })
    frame(instance, { phase = "orchestration" })
    frame(instance, { tab = "Add / Gather", click = "Capture Selected MIDI As Material" })
    assert(native_api.command_calls == 0 and #instance.workflow.snapshot().bindings == 0)
    instance.process_pending()
    local vm, snapshot = instance.presenter.view_model(), instance.workflow.snapshot()
    assert(vm.detail.node.operation.kind == "source" and vm.selected_phase == "orchestration" and vm.detail.material.duration == 4)
    assert(#snapshot.bindings == 1 and snapshot.bindings[1].node_id == vm.selected_node_id and snapshot.bindings[1].role == "source")
    assert(native_api.command_calls == 0 and not snapshot.outputs.development)
    local rendered = frame(instance, { click = "Edit Source Data" })
    assert(not rendered.buttons["Edit Source Data"] and not instance.presenter.add_note(vm.selected_node_id, { pitch = 60, start = 0, duration = 1 }).ok)
end)

test("stop listening remains available in history and in an empty workspace", function()
    local host, stops = Memory.create(), 0
    host.set_workspace = function() end
    host.stop_listening = function() stops = stops + 1; return require("reaform.utils.result").ok(true) end
    local instance = app({ mode = "reaper", host = host })
    local initial = instance.workflow.head_id(); ok(instance.presenter.run()); ok(instance.presenter.inspect_revision(initial))
    local rendered = frame(instance, { click = "Stop Listening##global" }); assert(rendered.buttons["Stop Listening##global"])
    instance.process_pending(); assert(stops == 1)
    ok(instance.presenter.inspect_revision(nil)); ok(instance.presenter.remove_stage("orchestration")); ok(instance.presenter.select_phase("orchestration"))
    assert(not instance.presenter.view_model().detail)
    frame(instance, { click = "Stop Listening##global" }); instance.process_pending(); assert(stops == 2)
end)

return { run = function()
    for _, case in ipairs(cases) do local success, err = pcall(case.run); assert(success, case.name .. ": " .. tostring(err)) end
    return { name = "test_composition_ui (simulated renderer only)", count = #cases }
end }
