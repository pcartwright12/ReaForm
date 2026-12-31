local Workflow = require("reaform.workflows.pipeline_workflow")
local Model = require("reaform.core.pipeline")
local ReaForm = require("main")
local Graph = require("reaper.pipeline_graph")
local Gui = require("reaper.pipeline_main")
local Persistence = require("reaform.core.persistence")
local Ids = require("reaform.core.ids")
local tests = {}
local function test(name, fn) tests[#tests + 1] = { name = name, run = fn } end
local function fresh()
    local result = Workflow.create({ reset_state = true })
    assert(result.ok)
    return result.data
end
local function snapshot(w) return w.get_snapshot().data end
local function successful(w) assert(w.run_all().ok); return snapshot(w) end
local function temporary(fn)
    local source = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/")
    local path = (source:match("^(.*)/[^/]+$") or ".") .. "/" .. Ids.generate("pipeline_test") .. ".json"
    local ok, err = pcall(fn, path)
    os.remove(path)
    assert(ok, err)
end

test("explicit generated material reaches transform and evaluation", function()
    local w = fresh()
    assert(not w.can_run("transform") and not w.can_run("evaluate"))
    local state = successful(w)
    local source = w.inspect("generate").data.material
    local transformed = w.inspect("transform").data.material
    local analysis = w.inspect("evaluate").data.analysis
    assert(source.properties.row[1] == 0 and transformed.properties.row[1] == 11)
    assert(source.id ~= transformed.id and transformed.parent_ids[1] == source.id)
    assert(analysis.target_id == transformed.id and analysis.result.evaluation.passed)
    assert(analysis.result.context.target_object_ids[1] == transformed.id)
    assert(state.stages[2].history[1].input_object_id == source.id)
    assert(transformed.metadata.pipeline.pipeline_id == state.id)
    assert(#ReaForm.registries.relationships.get_relationships({ from_id = transformed.id, to_id = source.id }).data == 1)
end)

test("reruns preserve object identities and inspectable output history", function()
    local w = fresh()
    successful(w)
    local old = w.inspect("transform").data.material
    successful(w)
    local current = w.inspect("transform").data.material
    assert(old.id ~= current.id and #ReaForm.registries.objects.list_objects().data == 4)
    assert(w.inspect("transform", 1).data.material.id == old.id)
    assert(w.inspect("evaluate", 1).data.analysis.target_id == old.id)
    assert(#snapshot(w).stages[1].history == 2)
    assert(not w.inspect("transform", 99).ok)
end)

test("transform edits invalidate only affected outputs", function()
    local w = fresh()
    local old = successful(w)
    assert(w.configure("transform", { transform_id = "serial.inversion" }).ok)
    local changed = snapshot(w)
    assert(changed.stages[1].status == "success")
    assert(changed.stages[2].status == "stale" and changed.stages[3].status == "stale")
    assert(changed.stages[2].output_object_id == old.stages[2].output_object_id)
    assert(not w.run_stage("evaluate").ok)
    assert(w.run_stage("transform").ok and w.run_stage("evaluate").ok)
    assert(w.inspect("transform").data.material.properties.row[1] == 0)
end)

test("parameter edits invalidate downstream and equivalent settings preserve cache", function()
    local w = fresh()
    successful(w)
    assert(w.configure("generate", { parameters = {} }).ok)
    assert(snapshot(w).stages[3].status == "success")
    assert(w.configure("generate", { parameters = { seed = 42 } }).ok)
    for _, stage in ipairs(snapshot(w).stages) do assert(stage.status == "stale") end
    assert(not w.can_run("transform") and not w.run_stage("transform").ok)
    assert(w.run_stage("generate").ok and w.can_run("transform"))
end)

test("evaluation-only edits retain upstream execution", function()
    local w = fresh()
    successful(w)
    assert(w.configure("evaluate", { parameters = { mode = "strict" } }).ok)
    local state = snapshot(w)
    assert(state.stages[1].status == "success" and state.stages[2].status == "success")
    assert(state.stages[3].status == "stale" and w.can_run("evaluate"))
end)

test("ruleset type mismatch fails before domain hook and blocks downstream", function()
    local w = fresh()
    assert(w.configure("transform", { ruleset_id = "neo_riemannian.basic_triads" }).ok)
    assert(snapshot(w).stages[2].transform_id == nil)
    local transforms = w.list_transforms("transform").data
    assert(#transforms > 0)
    assert(w.configure("transform", { transform_id = transforms[1].id }).ok)
    local result = w.run_all()
    assert(not result.ok and result.errors[1].code == "pipeline.incompatible_input")
    assert(snapshot(w).stages[1].status == "success" and snapshot(w).stages[2].status == "error")
    assert(#snapshot(w).stages[3].history == 0)
end)

test("evaluation consumes the edge input even if parameters specify another target", function()
    local w = fresh()
    assert(w.configure("evaluate", { parameters = { target = { id = "wrong", properties = { row = {} } } } }).ok)
    successful(w)
    assert(w.inspect("evaluate").data.analysis.result.evaluation.passed)
end)

test("hook failures retain prior outputs and prevent downstream reuse", function()
    local w = fresh()
    local old = successful(w)
    local ruleset = ReaForm.resolve_ruleset("serialism.basic_row").data
    ruleset.generator_strategy = function() error("deliberate generation failure") end
    assert(ReaForm.registries.rulesets.save_ruleset(ruleset).ok)
    assert(not w.run_all().ok)
    local state = snapshot(w)
    assert(state.stages[1].status == "error" and state.stages[2].status == "stale")
    assert(state.stages[1].output_object_id == old.stages[1].output_object_id)
    assert(state.stages[1].history[2].status == "error")
    assert(not w.run_stage("transform").ok)
end)

test("invalid settings and snapshots are rejected without changing the pipeline", function()
    local w = fresh()
    local cycle = {}; cycle.self = cycle
    for _, patch in ipairs({ { parameters = cycle }, { parameters = { fn = function() end } },
        { parameters = { 1, 2 } }, { ruleset_id = "missing" }, { kind = "other" }, { transform_id = "serial.inversion" } }) do
        assert(not w.configure("generate", patch).ok)
    end
    assert(not w.configure("transform", { transform_id = "missing" }).ok)
    assert(snapshot(w).stages[1].ruleset_id == "serialism.basic_row")
    local invalid = snapshot(w); invalid.edges[2].to = "generate"
    assert(not Workflow.create({ snapshot = invalid }).ok)
    invalid = snapshot(w); invalid.schema_version = 999
    assert(not Model.validate(invalid).ok)
    assert(not w.select_stage("missing").ok)
end)

test("save/load restores settings, provenance, history, and stale results", function()
    temporary(function(path)
        local w = fresh()
        assert(w.configure("generate", { parameters = { seed = 27, enabled = false } }).ok)
        successful(w)
        local old = snapshot(w)
        assert(w.select_stage("evaluate").ok)
        local saved = w.save(path)
        assert(saved.ok, saved.errors[1] and saved.errors[1].message)
        local loaded = fresh()
        assert(loaded.load(path).ok)
        local restored = snapshot(loaded)
        assert(restored.id == old.id and restored.selected_stage_id == "evaluate")
        assert(restored.stages[1].parameters.seed == 27 and restored.stages[1].parameters.enabled == false)
        for _, stage in ipairs(restored.stages) do assert(stage.status == "stale") end
        assert(loaded.inspect("transform", 1).data.material.id == old.stages[2].output_object_id)
        assert(not loaded.run_stage("evaluate").ok)
        successful(loaded)
        assert(#ReaForm.registries.objects.list_objects().data == 4)
    end)
end)

test("invalid file loads leave the current pipeline and objects intact", function()
    temporary(function(path)
        local w = fresh(); local before = successful(w)
        assert(ReaForm.persistence.save_project(path, {}).ok)
        assert(not w.load(path).ok)
        assert(snapshot(w).id == before.id and w.inspect("generate").data.material ~= nil)
        local file = assert(io.open(path, "w")); file:write("invalid json"); file:close()
        assert(not w.load(path).ok and not w.load(10).ok and not w.save(10).ok)
    end)
end)

test("diagram adapter submits stable stages and edges without executing them", function()
    local w = fresh(); local state = snapshot(w)
    local nodes, edges, finishes = {}, {}, 0
    local m = {
        Direction_LeftToRight = function() return 2 end,
        BeginFlowchart = function(_, title) assert(title:find(state.id, 1, true)); return true end,
        FlowchartNode = function(_, id, label) nodes[id] = label; return id == "transform" end,
        FlowchartEdge = function(_, id, from, to) edges[id] = { from, to } end,
        EndFlowchart = function() finishes = finishes + 1 end,
        GetDiagramResult = function() return { diagnostics = {} } end,
    }
    local selected = Graph.draw({}, state, m)
    assert(selected == "transform" and nodes.generate and nodes.transform and nodes.evaluate)
    assert(edges.generate_to_transform[2] == "transform" and edges.transform_to_evaluate[2] == "evaluate")
    assert(finishes == 1 and #snapshot(w).stages[1].history == 0)
    m.BeginFlowchart = function() return false end
    Graph.draw({}, state, m)
    assert(finishes == 1, "false Begin must not be ended")
end)

test("parameter JSON helpers roundtrip and reject executable text", function()
    local encoded = Persistence.encode_value({ seed = 4, enabled = false })
    assert(encoded.ok and Persistence.decode_value(encoded.data).data.enabled == false)
    assert(not Persistence.decode_value("return os.execute('anything')").ok)
    assert(not Persistence.decode_value(123).ok)
    assert(not Persistence.encode_value(function() end).ok)
end)

test("pipeline GUI frame dispatch and collapsed window scopes", function()
    local created = Gui.create_app({ reset_state = true })
    assert(created.ok)
    local app, stack, colors, vars = created.data, {}, 0, 0
    local click, visible = "Run Pipeline", true
    local api = setmetatable({}, { __index = function(_, name)
        if name:match("^ImGui_Col_") or name:match("^ImGui_StyleVar_") then return function() return name end end
        error("Unexpected GUI API: " .. name)
    end })
    function api.GetThemeColor() return -1 end
    function api.ImGui_PushStyleColor() colors = colors + 1 end
    function api.ImGui_PopStyleColor(_, n) colors = colors - n end
    function api.ImGui_PushStyleVar() vars = vars + 1 end
    function api.ImGui_PopStyleVar(_, n) vars = vars - n end
    function api.ImGui_Cond_FirstUseEver() return 4 end
    function api.ImGui_SetNextWindowSize() end
    function api.ImGui_Begin() if visible then stack[#stack + 1] = "window" end; return visible, true end
    function api.ImGui_End() assert(table.remove(stack) == "window") end
    function api.ImGui_BeginChild(_, id, _, _, flags)
        assert(type(flags) == "number"); stack[#stack + 1] = id; return true
    end
    function api.ImGui_EndChild() assert(table.remove(stack) ~= "window") end
    function api.ImGui_Button(_, label) if label == click then click = nil; return true end; return false end
    function api.ImGui_InputText(_, _, value) return false, value end
    function api.ImGui_BeginCombo() return false end
    function api.ImGui_BeginDisabled() end
    function api.ImGui_EndDisabled() end
    function api.ImGui_Separator() end
    function api.ImGui_SameLine() end
    function api.ImGui_Text() end
    api.ImGui_TextWrapped = api.ImGui_Text
    app.api, app.ctx = api, {}
    app.mermaid = {
        BeginFlowchart = function() return true end, Direction_LeftToRight = function() return 2 end,
        FlowchartNode = function(_, id) return id == "transform" end,
        FlowchartEdge = function() end, EndFlowchart = function() end,
        GetDiagramResult = function() return { diagnostics = {} } end,
    }
    Gui.render_frame(app)
    assert(snapshot(app.workflow).selected_stage_id == "transform")
    assert(snapshot(app.workflow).stages[3].status == "success")
    visible = false; Gui.render_frame(app)
    assert(#stack == 0 and colors == 0 and vars == 0)
end)

return { run = function()
    for _, case in ipairs(tests) do
        local ok, err = pcall(case.run)
        assert(ok, case.name .. ": " .. tostring(err))
    end
    return { name = "test_pipeline", count = #tests }
end }
