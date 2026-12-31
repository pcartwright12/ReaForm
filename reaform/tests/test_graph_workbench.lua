local Gui = require("reaper.composition_main")
local Ui = require("reaper.composition_workbench")
local View = require("reaform.workflows.graph_workbench")
local Graph = require("reaform.core.composition_graph")
local Data = require("reaform.utils.data")
local Fake = require("reaform.tests.support.composition_ui_fake")
local test_directory = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
local cases = {}
local function test(name, fn) cases[#cases + 1] = { name = name, run = fn } end
local function ok(result) assert(result.ok, result.errors[1] and result.errors[1].message); return result.data end
local function app(version)
    return ok(Gui.create_app({ example = "graph", load = false, autosave = false, version = version }))
end
local function frame(instance, options)
    local api, state, graph = Fake.create(options)
    instance.api, instance.ctx, instance.mermaid = api, {}, graph
    Gui.render_frame(instance); state.assert_balanced(); return state
end
test("range advice leaves the failed recipe and inspector limits intact",function()
    local instance=app()
    local p=instance.presenter
    local op={kind="generate",ruleset="cantus",options={profile="textbook_v1",fit_combined=true,
        tonic=60,seed=1,cantus_voice=3,moving_voice=1,ratio=2,partner_low=41,partner_high=79}}
    local before=Data.copy(op)
    ok(p.add_stage("generate","development","Range test",nil,{workspace="Composition",operation=op,no_parent=true}))
    local detail=p.view_model().detail
    assert(detail.status.state=="conflict")
    local ui=frame(instance,{})
    assert(table.concat(ui.text," "):find("Combined lowest pitch from MIDI 41 to 36",1,true),table.concat(ui.text," "))
    assert(Data.equal(p.view_model().detail.node.operation,before))
    assert(not p.audition_source(detail.node.id))
end)
test("Chapter 10 inspector changes only on explicit generation",function()
    local instance=app()
    frame(instance,{click="Historical voice leading##generate/historical"})
    instance.process_pending()
    local detail=instance.presenter.view_model().detail
    assert(detail.status.state=="ready" and detail.node.operation.ruleset=="historical")
    local prefix="graph/"..detail.node.id.."/"
    frame(instance,{select={["Chapter 10##"..prefix]="10-19  Fauré##"..prefix.."19"}})
    assert(not instance.presenter.view_model().detail.node.operation.options.example)
    frame(instance,{click="Generate with settings"})
    instance.process_pending()
    local result=instance.presenter.view_model().detail
    assert(result.status.state=="ready" and result.node.operation.options.example==19)
end)
test("advanced cards and independent reduction",function()
    local instance=app()
    local function click(label)
        frame(instance,{click=label})
        instance.process_pending()
        return instance.presenter.view_model().detail
    end
    local source=click("Cantus firmus##generate/cantus")
    for _,item in ipairs({"Imitative counterpoint##generate/imitation","Harmonize soprano##generate/harmonize",
        "Prolonged counterpoint##generate/prolonged"}) do
        ok(instance.presenter.select_node(source.node.id))
        local study=click(item)
        assert(study.status.state=="ready" and study.node.operation.options.profile=="salzer_schachter_1989")
        click("Evaluate current take")
        assert(instance.graph_ui.review.result.data.evaluation.passed)
    end
    local copy=click("Keep structural reduction")
    assert(copy.node.operation.kind=="source")
    assert(#instance.presenter.audition_source(copy.node.id).events==30)
end)
test("generation, evaluation, reroll and preserved take", function()
    local instance=app()
    local function click(label)
        frame(instance,{click=label})
        instance.process_pending()
        return instance.presenter.view_model().detail
    end
    local cf=click("Cantus firmus##generate/cantus")
    assert(cf.node.operation.kind=="generate" and cf.status.state=="ready")
    local cp=click("First species##generate/counterpoint")
    assert(cp.status.state=="ready" and cp.incoming[1].from==cf.node.id)
    click("Evaluate current take")
    assert(instance.graph_ui.review.result.data.evaluation.passed)
    local take=click("Keep independent take")
    assert(take.node.operation.kind=="source")
    ok(instance.presenter.select_node(cp.node.id))
    local next_take=click("Regenerate with next seed")
    assert(next_take.node.operation.options.seed==2)
    assert(Data.equal(instance.workflow.snapshot().outputs[take.node.id].events,instance.workflow.snapshot().sources[take.node.id].events))
    local persistence=require("reaform.core.persistence")
    local serialized=ok(persistence.encode_value(instance.workflow.export()))
    local restored=ok(require("reaform.workflows.composition_workflow").create({document=ok(persistence.decode_value(serialized))}))
    assert(Data.equal(restored.snapshot().outputs,instance.workflow.snapshot().outputs))
    local updated=Data.copy(cf.node.operation)
    updated.options.seed=1
    ok(instance.presenter.dispatch({{kind="configure",node_id=cf.node.id,operation=updated}}))
    local current=instance.workflow.snapshot()
    assert(current.statuses[cp.node.id].state=="ready")
    local expected=ok(require("reaform.rulesets.library").run(next_take.node.operation,current.outputs[cf.node.id]))
    assert(Data.equal(current.outputs[cp.node.id].events,expected.events))
    assert(Data.equal(current.outputs[take.node.id],restored.snapshot().outputs[take.node.id]))
    local recipe=Graph.node(current.graph,cp.node.id).operation
    recipe.options.rules={bad=true}
    assert(not Graph.validate(current.graph).ok)
    recipe.options.rules=nil
    recipe.ruleset="arbitrary.module"
    assert(not Graph.validate(current.graph).ok)
end)
test("window displays the build version with a stable ImGui ID", function()
    assert(frame(app("2026.12.27.2")).window_title == "ReaForm Composition v2026.12.27.2###ReaForm Composition")
    assert(frame(app()).window_title:find("version unavailable", 1, true))
end)
test("build revisions track changed runtime sources across launches", function()
    local Build = require("reaper.build_version")
    local files = { ["root/reaper"] = { "a.lua", "b.lua" }, ["root/reaform/core"] = { "c.lua" },
        ["root/reaform/tests"] = { "test.lua" } }
    local content, saved = {}, {}
    local host = {
        EnumerateFiles = function(dir, i) return (files[dir] or {})[i + 1] end,
        EnumerateSubdirectories = function(dir, i)
            if dir == "root/reaform" then return ({ "core", "tests" })[i + 1] end
        end,
        GetExtState = function(_, key) return saved[key] or "" end,
        SetExtState = function(_, key, value, persist) assert(persist); saved[key] = value end,
    }
    local function launch(day)
        return Build.resolve(host, "root", day or "2026.12.27", function(path) return content[path] or "" end)
    end
    assert(launch() == "2026.12.27.2")
    files["root/reaper"] = { "b.lua", "a.lua", "notes.md" }
    content["root/reaform/tests/test.lua"] = "test edit"
    assert(launch() == "2026.12.27.2")
    content["root/reaform/core/c.lua"] = "edit"
    assert(launch() == "2026.12.27.3")
    assert(launch("2026.12.28") == "2026.12.27.3")
    files["root/examples"] = { "new.lua" }
    assert(launch("2026.12.28") == "2026.12.28.1")
    files["root/examples"] = nil
    assert(launch("2026.12.28") == "2026.12.28.2")
end)
test("example realizes without native actions and preserves nested musical structure", function()
    local instance = app(); local state = instance.workflow.snapshot()
    assert(state.outputs.motif.duration == 8 and state.outputs.phrase.duration == 16 and state.outputs.piece.duration == 48)
    assert(#state.bindings == 0 and state.graph.nodes[2].operation.kind == "relation")
    frame(instance)
    assert(instance.canvas_ui.surface == "Graph" and instance.graph_ui.path[2] == "phrase")
end)
test("opening a group shows its internals without rewriting canonical material", function()
    local instance = app(); local vm = instance.presenter.view_model()
    local saved = Data.copy(vm.graph)
    local overview, section, phrase = View.project(vm), View.project(vm, "section_a"), View.project(vm, "phrase")
    assert(overview.by_id.section_a and not overview.by_id.augment)
    assert(section.by_id.phrase and not section.by_id.melody)
    assert(phrase.by_id.melody and phrase.by_id.counterphrase and phrase.by_id.motif)
    assert(#phrase.edges == 6 and Data.equal(saved, vm.graph))
    assert(phrase.by_id.melody.y == phrase.by_id.augment.y and phrase.by_id.counterphrase.y == phrase.by_id.invert.y)
end)
test("parallel connections append inputs and reject cycles without dropping existing parts", function()
    local instance = app()
    ok(instance.presenter.connect("motif", "phrase"))
    assert(#Graph.inputs(instance.workflow.snapshot().graph, "phrase") == 3)
    local before = instance.workflow.head_id()
    assert(not instance.presenter.connect("phrase", "augment").ok)
    assert(instance.workflow.head_id() == before and #Graph.inputs(instance.workflow.snapshot().graph, "phrase") == 3)
end)
test("library creates a real persistent transform after the rendering scopes close", function()
    local instance = app(); ok(instance.presenter.select_node("motif"))
    local old = instance.workflow.head_id()
    frame(instance, { click = "Augment##add/augment" })
    assert(instance.workflow.head_id() == old and #instance.pending == 1)
    instance.process_pending()
    local vm = instance.presenter.view_model(); local node = vm.detail.node
    assert(node.operation.duration_scale == 2 and node.graph_scope == "phrase" and vm.detail.material.duration == 16)
    assert(View.project(vm, "phrase").by_id[node.id])
    ok(instance.presenter.dispatch({ { kind = "configure", node_id = node.id, operation = { kind = "relation", duration_scale = 3 } } }))
    assert(instance.presenter.view_model().detail.material.duration == 24)
end)
test("automatic settings publish once; idle frames do not create revisions", function()
    local instance = app(); ok(instance.presenter.select_node("augment")); frame(instance)
    local before = instance.workflow.head_id()
    frame(instance, { numbers = { ["##graph/augment/time"] = 3 } })
    assert(instance.workflow.head_id() == before and #instance.pending == 1)
    instance.process_pending()
    assert(instance.workflow.snapshot().outputs.augment.duration == 24)
    before = instance.workflow.head_id(); frame(instance); frame(instance)
    assert(instance.workflow.head_id() == before and #instance.pending == 0)
end)
test("manual drafts stage and apply, while revert abandons the draft", function()
    local instance = app(); ok(instance.presenter.select_node("augment")); frame(instance)
    instance.graph_ui.automatic = false
    local before = instance.workflow.head_id()
    frame(instance, { numbers = { ["##graph/augment/time"] = 3 } })
    assert(#instance.pending == 0 and instance.workflow.head_id() == before)
    frame(instance, { click = "Revert" }); frame(instance)
    assert(#instance.pending == 0)
    frame(instance, { numbers = { ["##graph/augment/time"] = 4 }, click = "Apply Changes" })
    instance.process_pending(); assert(instance.workflow.snapshot().outputs.augment.duration == 32)
end)
test("historical graph views block library and settings writes", function()
    local instance = app(); local old = instance.workflow.head_id()
    ok(instance.presenter.run()); ok(instance.presenter.inspect_revision(old)); ok(instance.presenter.select_node("augment"))
    local state = frame(instance, { click = "Augment##add/augment" })
    assert(not state.buttons["Augment##add/augment"] and #instance.pending == 0)
    assert(not state.buttons["Run All"])
end)
test("graph gestures select, drag and zoom without recording musical revisions", function()
    local instance = app(); frame(instance)
    local r = instance.graph_ui.last_geometry.augment
    local x, y = r.x + 30, r.y + 15
    local old = instance.workflow.head_id()
    frame(instance, { hover = true, mouse_click = 0, mouse_down = 0, mouse_x = x, mouse_y = y })
    assert(instance.presenter.selected_node_id == "augment")
    frame(instance, { hover = true, mouse_down = 0, mouse_x = x + 40, mouse_y = y + 25 })
    local view = instance.graph_ui.views.phrase
    assert(view.positions.augment)
    local zoom = view.zoom
    frame(instance, { hover = true, wheel = 1, mouse_x = 500, mouse_y = 250 })
    assert(view.zoom > zoom and instance.workflow.head_id() == old and #instance.pending == 0)
end)
test("breadcrumbs return to the piece and nested group controls open the requested graph", function()
    local instance = app(); frame(instance)
    local before = instance.workflow.head_id()
    frame(instance, { click = "Evening Sketch##graph_home" }); assert(#instance.graph_ui.path == 0)
    ok(instance.presenter.select_node("section_a"))
    frame(instance, { click = "Open Graph##inspector" }); assert(instance.graph_ui.path[1] == "section_a")
    assert(instance.workflow.head_id() == before)
end)
test("scoped loose material and settings survive document reload", function()
    local instance = app(); frame(instance, { click = "Empty Material##add/source" }); instance.process_pending()
    local id = instance.presenter.selected_node_id
    local path = test_directory .. "/.graph_workbench_reload_" .. os.time() .. "_" .. math.random(100000, 999999) .. ".json"
    ok(instance.workflow.save(path))
    local loaded = ok(Gui.create_app({ path = path, autosave = false }))
    local vm = loaded.presenter.view_model()
    assert(Graph.node(vm.graph, id).graph_scope == "phrase" and View.project(vm, "phrase").by_id[id])
    os.remove(path)
end)
test("scope nesting rejects cycles and missing owners", function()
    local instance = app(); local graph = instance.workflow.snapshot().graph
    Graph.node(graph, "phrase").graph_scope = "section_a"
    Graph.node(graph, "section_a").graph_scope = "phrase"
    assert(not Graph.validate(graph).ok)
    Graph.node(graph, "section_a").graph_scope = nil
    Graph.node(graph, "phrase").graph_scope = "missing"
    assert(not Graph.validate(graph).ok)
end)
test("search, hidden panels and collapsed windows leave native scopes balanced", function()
    local instance = app()
    local state = frame(instance, { inputs = { ["##node_library_search"] = "retro" } })
    assert(state.buttons["Retrograde##add/retrograde"] and not state.buttons["Augment##add/augment"])
    frame(instance, { click = "Panels" }); assert(not instance.graph_ui.library)
    frame(instance, { click = "Inspector" }); assert(not instance.graph_ui.inspector)
    frame(instance, { visible = false }); frame(instance, { hidden_child = "##node_graph" })
end)
test("port connections queue a graph edit and retain both existing phrase parts", function()
    local instance = app(); frame(instance)
    local r = instance.graph_ui.last_geometry.motif
    frame(instance, { hover = true, mouse_click = 0, mouse_x = r.x + r.w, mouse_y = r.y + r.h / 2 })
    assert(instance.graph_ui.connect_from == "motif" and #instance.pending == 0)
    r = instance.graph_ui.last_geometry.phrase
    local input_y = next(r.inputs) and r.inputs[next(r.inputs)] or r.y + r.h / 2
    frame(instance, { hover = true, mouse_click = 0, mouse_x = r.x, mouse_y = input_y })
    assert(#instance.pending == 1 and #Graph.inputs(instance.workflow.snapshot().graph, "phrase") == 2)
    instance.process_pending()
    assert(#Graph.inputs(instance.workflow.snapshot().graph, "phrase") == 3)
end)
test("bypass and reset rebuild from source while preserving independent branches", function()
    local instance = app(); frame(instance)
    local before = instance.workflow.snapshot().outputs.invert
    frame(instance, { checks = { ["Bypass##graph/augment/bypass"] = true } }); instance.process_pending()
    local state = instance.workflow.snapshot()
    assert(state.outputs.augment.duration == 8 and state.graph.nodes[2].operation.duration_scale == 2)
    assert(Data.equal(state.outputs.invert, before))
    frame(instance, { click = "Reset Transformations" }); instance.process_pending()
    state = instance.workflow.snapshot()
    assert(state.graph.nodes[2].operation.duration_scale == nil and not state.graph.nodes[2].operation.bypass)
    assert(state.outputs.augment.duration == 8 and Data.equal(state.outputs.invert, before))
end)
local function lookup(instance, kind, label)
    for _, node in ipairs(instance.workflow.snapshot().graph.nodes) do
        if node.operation.kind == kind and node.label == label then return node.id end
    end
    error("Missing " .. label)
end
local function click(instance, label, inputs)
    local state = frame(instance, { click = label, inputs = inputs })
    assert(state.buttons[label], "Unavailable: " .. label)
    instance.process_pending()
end
test("definition and reference navigation preserves workspace boundaries and nested paths", function()
    local instance = ok(Gui.create_app({ example = "graph", start_workspace = "Motifs", load = false, autosave = false }))
    local definition = lookup(instance, "definition", "Motif A")
    local ref = lookup(instance, "reference", "Motif A")
    frame(instance)
    local ui = instance.graph_ui
    assert(ui.last_geometry[definition] and not ui.last_geometry[ref])
    local edge = Graph.inputs(instance.workflow.snapshot().graph, ref)[1]
    click(instance, "Show reference / Phrases##usage/" .. ref .. "/" .. edge.id)
    frame(instance)
    assert(ui.workspace == "Phrases" and ui.last_geometry[ref] and not ui.last_geometry[definition])
    assert(instance.presenter.selected_node_id == ref)
    click(instance, "Open definition##" .. ref)
    assert(ui.workspace == "Motifs" and instance.presenter.selected_node_id == definition)
    click(instance, "Composition##workspace/Composition")
    assert(ui.path[2] == "phrase")
end)
test("linked edits propagate through Compose, pinned and independent references stay stable", function()
    local instance = app()
    local p = instance.presenter
    local source = lookup(instance, "source", "Melody take")
    local definition = lookup(instance, "definition", "Motif A")
    local ref = lookup(instance, "reference", "Motif A")
    local phrase = lookup(instance, "definition", "Phrase A")
    local function change(pitch)
        local material = instance.workflow.snapshot().sources[source]
        material.events[1].pitch = pitch
        ok(p.dispatch({ { kind = "source_edit", node_id = source, material = material } }))
        return instance.workflow.snapshot().outputs[phrase]
    end
    local result = change(75)
    assert(result.duration == 8 and result.events[1].pitch == 75 and result.events[2].start == 2)
    ok(p.annotate(definition, nil, "New name"))
    assert(lookup(instance, "reference", "New name") == ref)
    click(instance, "Phrases##workspace/Phrases")
    frame(instance, { select = { Mode = "Pinned" } }); instance.process_pending()
    assert(change(71).events[1].pitch == 75)
    frame(instance, { select = { Mode = "Linked" } }); instance.process_pending()
    assert(instance.workflow.snapshot().outputs[phrase].events[1].pitch == 71)
    click(instance, "Make independent copy")
    assert(change(63).events[1].pitch == 71)
    assert(lookup(instance, "source", "New name copy") == ref)
end)
test("custom tabs, published references, typed ports and definitions survive reload", function()
    local instance = app()
    click(instance, "+##workspace")
    click(instance, "Create workspace", { ["##workspace_name"] = "Sketches" })
    assert(instance.graph_ui.workspace == "Sketches")
    local a = lookup(instance, "definition", "Motif A")
    local b = lookup(instance, "definition", "Motif B")
    click(instance, "◇ Motif A##reference/" .. a)
    local pitch = instance.presenter.selected_node_id
    click(instance, "Compose##add/compose")
    local compose = instance.presenter.selected_node_id
    click(instance, "◇ Motif B##reference/" .. b)
    local rhythm = instance.presenter.selected_node_id
    frame(instance)
    local r = instance.graph_ui.last_geometry[rhythm]
    frame(instance, { hover = true, mouse_click = 0, mouse_x = r.x + r.w, mouse_y = r.y + r.h / 2 })
    r = instance.graph_ui.last_geometry[compose]
    frame(instance, { hover = true, mouse_click = 0, mouse_x = r.x, mouse_y = r.inputs.Rhythm })
    instance.process_pending()
    assert(instance.workflow.snapshot().outputs[compose].duration == 8)
    click(instance, "+ Add Dynamics")
    ok(instance.presenter.connect(pitch, compose, "Dynamics"))
    click(instance, "Define Material")
    click(instance, "Publish to library", { ["##definition_name"] = "Variation" })
    local id = lookup(instance, "definition", "Variation")
    local path = test_directory .. "/.workspace_reload_" .. os.time() .. "_" .. math.random(100000, 999999) .. ".json"
    ok(instance.workflow.save(path))
    local loaded = ok(Gui.create_app({ path = path, autosave = false }))
    os.remove(path)
    click(loaded, "Sketches##workspace/Sketches")
    assert(loaded.graph_ui.last_geometry[id] and loaded.workflow.snapshot().outputs[id].duration == 8)
end)
test("adding examples to an existing graph preserves its original nodes and output", function()
    local instance = ok(Gui.create_app({ load = false, autosave = false }))
    local before = instance.workflow.snapshot()
    click(instance, "Motifs##workspace/Motifs")
    click(instance, "Add Motifs + Phrases example")
    local after = instance.workflow.snapshot()
    assert(#after.graph.nodes == #before.graph.nodes + 8)
    for _, original in ipairs(before.graph.nodes) do
        assert(Data.equal(original, Graph.node(after.graph, original.id)))
        assert(Data.equal(before.outputs[original.id], after.outputs[original.id]))
    end
    click(instance, "Phrases##workspace/Phrases")
    local id = lookup(instance, "compose", "Compose")
    ok(instance.presenter.select_node(id))
    local ref = lookup(instance, "reference", "Motif A")
    frame(instance, { select = { ["##compose/Rhythm"] = "Motif A##" .. ref } })
    instance.process_pending()
    assert(instance.workflow.snapshot().outputs[id].duration == 4)
    click(instance, "+ Add Dynamics")
    ok(instance.presenter.connect(ref, id, "Dynamics"))
    click(instance, "Remove Dynamics")
    assert(#Graph.inputs(instance.workflow.snapshot().graph, id) == 2)
end)
test("cross-workspace cycles and dangling references cannot be committed", function()
    local instance = app()
    local p = instance.presenter
    local phrase, motif = lookup(instance, "definition", "Phrase A"), lookup(instance, "definition", "Motif A")
    ok(p.add_stage("reference", "development", "Phrase A", phrase, { workspace = "Motifs" }))
    local head = instance.workflow.head_id()
    assert(not p.connect(p.selected_node_id, motif).ok)
    assert(not p.remove_stage(motif).ok)
    assert(not p.add_workspace("motifs").ok and instance.workflow.head_id() == head)
end)
test("Compose cycles pitch on paired MIDI events while preserving controllers and rests", function()
    local Props = require("reaform.core.property_composition")
    local rhythm = { id = "raw", duration = 8, events = {} }
    for i, hex in ipairs({ "923c60", "b20755", "823c40", "923d50", "923d00" }) do
        rhythm.events[i] = { kind = "midi", start = i, id = tostring(i), message_hex = hex }
    end
    local pitch = { id = "p", duration = 1, events = { { id = "n", kind = "note", start = 0, duration = 1, pitch = 70 } } }
    local inputs = { { port = "Rhythm", material = rhythm }, { port = "Pitch", material = pitch } }
    local out = ok(Props.compose(inputs, "test"))
    assert(out.events[1].message_hex == "924660" and out.events[2].message_hex == "b20755")
    assert(out.events[3].message_hex == "824640" and out.events[5].message_hex == "924600")
    assert(out.events[1].start == 1 and out.duration == 8 and rhythm.events[1].message_hex == "923c60")
    table.remove(rhythm.events)
    assert(not Props.compose(inputs, "test").ok)
end)
test("ScoreWright reuses one view, caches identical previews and releases on toggle", function()
    local Score = require("reaper.scorewright_preview")
    assert(not Score.available({}))
    local instance = app()
    instance.scores = {}
    local created, released, draws, uploaded, rolls = 0, 0, 0, 0, 0
    local function draw(options)
        local api, state, graph = Fake.create(options)
        api.ScoreWright_GetAPIVersion = function() return 1 end
        assert(Score.available(api))
        api.ScoreWright_CreateView = function() created = created + 1; return 42 end
        api.ScoreWright_DestroyView = function(id) assert(id == 42); released = released + 1; return 1 end
        api.ScoreWright_SetNotation = function(id, clef) assert(id == 42 and clef == "treble"); return 1 end
        api.ScoreWright_SetNotes = function(_, json)
            local notes = ok(require("reaform.core.persistence").decode_value(json))
            assert(#notes == 6)
            if notes[2][2] == 2 then assert(notes[1][3] == 2) end
            return 1
        end
        api.ScoreWright_Render = function(_, w, h) assert(w * h <= 65536); return 1 end
        api.ScoreWright_CopyRows = function() return 1 end
        api.new_array = function()
            return { table = function() return { 0xffffffff, 0xff } end,
                copy = function(mask) assert(mask[1] == 0xffffff00 and mask[2] == 0xffffffff) end }
        end
        api.ImGui_CreateImageFromSize = function() return {} end
        api.ImGui_Image_SetPixels_Array = function() uploaded = uploaded + 1 end
        api.ImGui_ValidatePtr = function() return true end
        api.ImGui_DrawList_AddImage = function() draws = draws + 1 end
        api.ImGui_DrawList_AddRectFilled = function(_, _, _, _, _, color, rounding)
            if not rounding and color == instance.theme.graph.panel then rolls = rolls + 1 end
        end
        instance.api, instance.ctx, instance.mermaid = api, {}, graph
        Gui.render_frame(instance); state.assert_balanced()
    end
    draw({ click = "Phrases##workspace/Phrases" })
    draw()
    assert(uploaded == 3 and created == 1)
    draws = 0; draw()
    assert(draws == 4 and uploaded == 3)
    local id = lookup(instance, "source", "Melody take")
    local material = instance.workflow.snapshot().sources[id]
    material.events[1].pitch = 72
    ok(instance.presenter.dispatch({ { kind = "source_edit", node_id = id, material = material } }))
    draw()
    assert(uploaded == 5 and created == 1)
    local before, head = instance.graph_ui.last_geometry, instance.workflow.head_id()
    draws = 0
    draw({ click = "Piano Roll" })
    assert(released == 1 and rolls == 4 and draws == 0)
    for id, rect in pairs(before) do
        local current = instance.graph_ui.last_geometry[id]
        assert(rect.x == current.x and rect.y == current.y and rect.w == current.w and rect.h == current.h)
    end
    draw({ click = "Notation" })
    draws = 0; draw()
    assert(draws == 4 and created == 2 and instance.workflow.head_id() == head)
    Score.release(instance.scores, instance.api)
    assert(released == 2)
end)
test("piano roll remains available without ScoreWright", function()
    local instance = app()
    local state = frame(instance, { click = "Notation" })
    assert(not state.buttons.Notation and state.buttons["Piano Roll"])
    click(instance, "Piano Roll")
    assert(instance.graph_ui.piano_roll)
end)
test("notation failures stay local and do not retry every frame", function()
    local Score = require("reaper.scorewright_preview")
    local cache, calls = {}, 0
    local api = { ScoreWright_CreateView = function() calls = calls + 1; return 0 end,
        ScoreWright_GetLastError = function() return "View limit" end }
    for _ = 1, 3 do
        Score.begin_frame(cache)
        local image, err = Score.image(cache, api, { key = "sample", duration = 1, { start = 0, duration = 1, pitch = 60 } })
        assert(not image and err == "View limit")
    end
    assert(calls == 1)
end)
test("Studio drafts, revisions and previews are isolated until generation",function()
    local instance=app()
    frame(instance,{click="Cantus firmus##generate/cantus"})
    instance.process_pending()
    local p=instance.presenter
    local node=p.view_model().detail.node
    local before=Data.copy(node.operation)
    local prefix="graph/"..node.id.."/"
    local id=prefix.."studio/"
    local function tab(label,i,opts)
        opts=opts or {}
        opts.select={["##"..id.."tab"]=label.."##"..id.."tab"..i}
        frame(instance,opts)
    end
    frame(instance,{checks={["Configure rules##"..prefix.."rules"]=true}})
    local draft=assert(instance.drafts[id])
    tab("New condition",2,{inputs={["##"..id.."new"]="Color"},click="Add condition"})
    assert(draft.rules["user.Color"],draft.message)
    tab("Presets",3,{inputs={["##"..id.."title"]="Experiment"},click="Save new revision"})
    assert(draft.preset.revision==1)
    frame(instance,{click="Use built-in defaults"})
    assert(not next(draft.rules))
    tab("Blend",4,{click="Use mix in draft"})
    assert(draft.rules["user.Color"])
    tab("Compare",5,{click="Generate A and B previews"})
    instance.process_pending()
    assert(draft.preview and draft.preview[2].passed,draft.message)
    assert(Data.equal(p.view_model().detail.node.operation,before))
    frame(instance,{click="Generate with settings"})
    instance.process_pending()
    assert(p.view_model().detail.node.operation.options.rules["user.Color"])
end)
return { run = function()
    for _, case in ipairs(cases) do local success, err = pcall(case.run); assert(success, case.name .. ": " .. tostring(err)) end
    return { name = "test_graph_workbench (simulated renderer)", count = #cases }
end }
