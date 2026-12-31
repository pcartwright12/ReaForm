-- Graph composition workbench. This file is inert when required.
-- Native calls occur only when the user runs the entry script in REAPER.
local source = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/")
local directory = source:match("^(.*)/[^/]+$") or "reaper"
local root = directory == "reaper" and "." or directory:gsub("/reaper$", "")
package.path = root .. "/?.lua;" .. root .. "/?/init.lua;" .. package.path
local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Workflow = require("reaform.workflows.composition_workflow")
local Composition = require("reaform.core.composition")
local Presenter = require("reaform.workflows.composition_presenter")
local Scheduler = require("reaform.engine.composition_scheduler")
local Memory = require("reaform.hosts.memory_host")
local Native = require("reaper.midi_host")
local Workspace = require("reaper.midi_workspace")
local Graph = require("reaper.pipeline_graph")
local Api = require("reaper.imgui_api")
local Theme = require("reaper.theme_adapter")
local Style = require("reaper.imgui_style")
local Persistence = require("reaform.core.persistence")
local File = require("reaform.core.document_file")
local Output = require("reaper.gui_presenter")
local Workspaces = require("reaform.core.composition_workspace")
local Binding = require("reaform.core.midi_binding")
local CanvasUi = require("reaper.composition_canvas")
local WorkbenchUi = require("reaper.composition_workbench")
local Build = require("reaper.build_version")
local Audition = require("reaper.node_audition")
local Gui = {}

function Gui.create_app(options)
    options = options or {}
    local app = { api = options.api, mode = options.mode or "demo", path = options.path or root .. "/composition_state_session.json",
        window_title = "ReaForm Composition " .. (options.version and "v" .. options.version or "(version unavailable)") .. "###ReaForm Composition",
        theme = Theme.new_state(), drafts = {}, pending = {}, open = true, monitoring = false,
        branch_name = "variation", new_stage_name = "New stage", new_stage_kind = "action",
        width = options.width or 1480, height = options.height or 900, example = options.example,
        window_position = options.window_position,
        force_size = options.force_size,
        ownership = { contents = true, duration = true, position = false, track = false } }
    app.player = Audition.create(app.api or {}, options.audition)
    function app.audition(id, loop)
        local material, label, revision = app.presenter.audition_source(id)
        if not material then return app.presenter.notify(Data.fail("audition.unready", "Run this node before auditioning it.")) end
        if app.host.stop_listening then
            local stopped = app.host.stop_listening()
            if not stopped.ok then return app.presenter.notify(stopped) end
        end
        local result = app.player.start(id, label, material, loop, revision)
        if not result.ok then app.presenter.notify(result) end
        return result
    end
    function app.update_audition()
        local active = app.player.active
        if not active then app.player.tick(); return end
        if active.revision ~= (app.presenter.inspected_revision_id or app.workflow.head_id()) then
            local material, label, revision = app.presenter.audition_source(active.id)
            if not material then app.player.stop(); return end
            if not Data.equal(active.material, material) then
                app.player.stop()
                if not active.loop then return end
                local restarted = app.player.start(active.id, label, material, true, revision)
                if not restarted.ok then app.presenter.notify(restarted); return end
            else
                active.revision, active.label = revision, label
            end
        end
        local failure = app.player.tick()
        if failure then app.presenter.notify(failure) end
    end
    local function make_host(mode)
        if mode ~= "demo" and mode ~= "reaper" then return Data.fail("composition.invalid_mode", "Choose demo or reaper execution mode.") end
        if options.host then return Result.ok(options.host) end
        return mode == "reaper" and Native.create(app.api) or Result.ok(Memory.create())
    end
    local function install(workflow)
        app.player.stop()
        app.graph_ui = nil
        app.workflow = workflow
        app.presenter = Presenter.create(workflow, { before_execute = function() return app.sync_environment() end })
        app.scheduler = Scheduler.create(workflow, { signature = function()
            return app.host.change_signature and app.host.change_signature(workflow.snapshot().bindings) or tostring(app.now or 0)
        end })
        app.monitoring, app.environment_key, app.drafts = false, nil, {}
    end
    function app.sync_environment()
        if app.mode ~= "reaper" then return Result.ok(true) end
        local environment = app.workflow.snapshot().environment or {}
        local binding = environment.workspace_binding
        local key = binding and Data.fingerprint(binding) .. "/" .. app.path or "none"
        if key ~= app.environment_key then
            app.workspace = nil
            app.host.set_workspace(nil)
            if binding then
                local workspace = Workspace.create(app.api, binding, { journal_path = app.path .. ".workspace.json" })
                if not workspace.ok then return workspace end
                app.host.set_workspace(workspace.data)
                app.workspace = workspace.data
            end
            app.environment_key = key
        end
        return Result.ok(true)
    end
    function app.enqueue(fn)
        app.pending[#app.pending + 1] = fn
        app.presenter.message = "Queued; processing after this frame."
    end
    function app.process_pending()
        local pending = app.pending; app.pending = {}
        for _, action in ipairs(pending) do
            local message = app.presenter.message
            local success, result = pcall(action)
            if not success then app.presenter.notify(Data.fail("composition.ui_action_failed", tostring(result)))
            elseif type(result) == "table" and type(result.ok) == "boolean" then
                if app.presenter.message == message then app.presenter.notify(result) end
                if result.ok then app.drafts = {} end
            end
        end
    end
    function app.switch_mode(mode)
        app.player.stop()
        if app.host.stop_listening then local stopped = app.host.stop_listening(); if not stopped.ok then return stopped end end
        local old_host, old_mode = app.host, app.mode
        local created = make_host(mode)
        if not created.ok then return created end
        local switched = app.workflow.set_host(created.data)
        if not switched.ok then return switched end
        app.host, app.mode, app.environment_key = created.data, mode, nil
        app.scheduler.set_monitor(false); app.monitoring = false
        local environment = app.workflow.snapshot().environment or {}; environment.mode = mode
        local result = app.presenter.dispatch({ { kind = "environment", environment = environment } })
        if not result.ok then
            app.workflow.set_host(old_host)
            app.host, app.mode, app.environment_key = old_host, old_mode, nil
        end
        return result
    end
    function app.load(path)
        if app.workflow and #app.workflow.pending_actions() > 0 then return Data.fail("composition.pending_action", "Finish or cancel pending actions before opening another document.") end
        local loaded = File.load(path)
        if not loaded.ok then return loaded end
        local document = loaded.data
        local history = type(document.history) == "table" and document.history or {}
        local current = type(history.branches) == "table" and history.branches[history.current_branch]
        local revision = current and type(history.revisions) == "table" and history.revisions[current]
        local state = type(revision) == "table" and type(revision.state) == "table" and revision.state
        if state and state.environment ~= nil and type(state.environment) ~= "table" then
            return Data.fail("composition.invalid_environment", "Execution environment must be an object.")
        end
        local mode = state and state.environment and state.environment.mode or "demo"
        local created = make_host(mode)
        if not created.ok then return created end
        local workflow = Workflow.create({ host = created.data, document = document, autosave_path = options.autosave ~= false and path or nil })
        if not workflow.ok then return workflow end
        if app.scheduler then app.scheduler.cancel() end
        if app.host and app.host.stop_listening then local stopped = app.host.stop_listening(); if not stopped.ok then return stopped end end
        app.host, app.mode, app.path = created.data, mode, path
        install(workflow.data)
        return app.presenter.notify(Result.ok(true, loaded.warnings), "Composition document opened.")
    end
    function app.listen(binding_id)
        local vm = app.presenter.view_model()
        if vm.historical or vm.recovery then return Data.fail("composition.listen_blocked", "Return to the current revision and resolve recovery before listening.") end
        if #app.workflow.pending_actions() > 0 then return Data.fail("composition.listen_blocked", "Finish or cancel pending scratch actions before listening.") end
        local current = app.workflow.snapshot()
        local binding
        for _, item in ipairs(current.bindings) do if item.id == binding_id then binding = item end end
        if not binding or not app.host.listen then return Data.fail("composition.listen_unavailable", "Link this material to a REAPER MIDI item to hear it in project context.") end
        if not current.statuses[binding.node_id] or current.statuses[binding.node_id].state ~= "ready" then
            return Data.fail("composition.listen_stale", "Resolve or run this material before listening to its current realization.")
        end
        local captured = app.host.read(binding)
        if not captured.ok then return captured end
        if not current.binding_snapshots[binding.id] or not Binding.equal(captured.data, current.binding_snapshots[binding.id]) then
            return Data.fail("composition.listen_changed", "Capture linked edits before listening to and reviewing the current realization.")
        end
        app.player.stop()
        return app.presenter.notify(app.host.listen(binding), "Listening from the linked item in project context. Use Stop Listening when finished.")
    end
    local existing = options.load ~= false and File.exists(app.path)
    if existing then
        local loaded = app.load(app.path)
        if not loaded.ok then return loaded end
    else
        local created = make_host(app.mode)
        if not created.ok then return created end
        app.host = created.data
        local initial = options.state and Composition.validate(options.state)
            or options.example == "graph" and Composition.validate(require("examples.graph_workbench").create())
            or options.example == "palette" and Composition.validate(require("examples.palette_canvas").create()) or Composition.demo()
        if not initial.ok then return initial end
        initial.data.environment = initial.data.environment or {}; initial.data.environment.mode = app.mode
        local workflow = Workflow.create({ host = app.host, state = initial.data,
            autosave_path = options.autosave ~= false and app.path or nil })
        if not workflow.ok then return workflow end
        install(workflow.data)
        if options.example == "graph" and not options.state then
            app.presenter.select_node("augment")
            app.presenter.message = "Ready. Select an idea, add a transformation, or open a musical group."
            if options.start_workspace then
                local vm = app.presenter.view_model()
                WorkbenchUi.ensure(app, vm)
                WorkbenchUi.navigate(app, vm, options.start_workspace)
            end
        end
    end
    return Result.ok(app)
end

local function input(app, key, label, initial)
    local text = app.drafts[key]
    if text == nil then text = tostring(initial or "") end
    local _, updated = app.api.ImGui_InputText(app.ctx, label .. "##" .. key, text)
    app.drafts[key] = updated
    return updated
end
local function choose(app, label, current, choices)
    local api, ctx, selected = app.api, app.ctx, current
    local found = false; for _, choice in ipairs(choices) do if choice.id == current then found = true; break end end
    if not found then current = choices[1] and choices[1].id; selected = current end
    local preview = tostring(current or "Choose")
    for _, choice in ipairs(choices) do if choice.id == current then preview = choice.label or choice.id end end
    if api.ImGui_BeginCombo(ctx, label, preview) then
        for _, choice in ipairs(choices) do
            if api.ImGui_Selectable(ctx, (choice.label or choice.id) .. "##" .. label .. "/" .. choice.id, current == choice.id) then selected = choice.id end
        end
        api.ImGui_EndCombo(ctx)
    end
    return selected
end
local function lines(app, title, value)
    for _, line in ipairs(Output.format_result(title, value)) do
        if #line > 700 then line = line:sub(1, 700) .. " …" end
        app.api.ImGui_TextWrapped(app.ctx, line)
    end
end
local function choices(values)
    local result = {}; for _, value in ipairs(values) do result[#result + 1] = { id = value } end; return result
end
local function workspace_choices()
    local result = {}; for _, id in ipairs(Workspaces.order) do result[#result + 1] = { id = id, label = Workspaces.definitions[id].label } end
    return result
end
local function musical_context(app, vm)
    local node, api, ctx = vm.detail.node, app.api, app.ctx
    local musical = node.musical or {}
    local label = input(app, node.id .. "/label", "Name", node.label)
    local phase = choose(app, "Workspace", app.drafts[node.id .. "/workspace"] or node.phase, workspace_choices())
    app.drafts[node.id .. "/workspace"] = phase
    local level = choose(app, "Musical scale", app.drafts[node.id .. "/level"] or musical.level or "unspecified", choices(Workspaces.levels))
    app.drafts[node.id .. "/level"] = level
    local role = input(app, node.id .. "/role", "Formal role (e.g. transition, climax, return)", musical.role)
    local intent = input(app, node.id .. "/intent", "Musical intent", musical.intent)
    if api.ImGui_Button(ctx, "Save Musical Context") then
        local updated = Data.copy(musical); updated.level, updated.role, updated.intent = level, role, intent
        local id = node.id; app.enqueue(function() return app.presenter.annotate(id, phase, label, updated) end)
    end
    api.ImGui_TextWrapped(ctx, "Workspace describes what you are doing. Musical scale and formal role describe the music; any scale can be used in any workspace.")
    api.ImGui_Separator(ctx)
end
local function apply_numbers(operation, fields)
    for field, text in pairs(fields) do
        if text == "" then operation[field] = nil
        else
            local value = tonumber(text)
            if not value or value ~= value or value == math.huge or value == -math.huge then
                return Data.fail("composition.invalid_setting", "Enter a number for " .. field .. ".")
            end
            operation[field] = value
        end
    end
    return Result.ok(operation)
end
local function relationship_controls(app, node)
    local api, ctx, op = app.api, app.ctx, node.operation
    local repeats = input(app, node.id .. "/repeats", "Repetitions", op.repeats or 1)
    local fields = { repeats = repeats }
    local instrument, track
    if op.kind == "sequence" then
        fields.trailing_silence = input(app, node.id .. "/silence", "Silence after arrangement (beats)", op.trailing_silence or 0)
        api.ImGui_TextWrapped(ctx, "Use Connections to order or omit inputs and insert silence before each input.")
    else
        fields.duration_scale = input(app, node.id .. "/scale", "Duration scale", op.duration_scale or 1)
        instrument = input(app, node.id .. "/instrument", "Instrument / voice", op.instrument)
        track = input(app, node.id .. "/track", "Target track GUID (optional)", op.track_id)
        fields.pitch_min = input(app, node.id .. "/minimum", "Lowest MIDI pitch (optional)", op.pitch_min)
        fields.pitch_max = input(app, node.id .. "/maximum", "Highest MIDI pitch (optional)", op.pitch_max)
        api.ImGui_TextWrapped(ctx, "Instrument labels describe the realization. A target track requires an output link that owns track assignment; instruments and FX are configured in REAPER.")
    end
    fields.fixed_duration = input(app, node.id .. "/fixed", "Required duration in beats (optional)", op.fixed_duration)
    if api.ImGui_Button(ctx, "Apply Musical Settings") then
        local operation, id = Data.copy(op), node.id
        app.enqueue(function()
            local parsed = apply_numbers(operation, fields); if not parsed.ok then return parsed end
            if op.kind == "relation" then operation.instrument = instrument ~= "" and instrument or nil; operation.track_id = track ~= "" and track or nil end
            return app.presenter.dispatch({ { kind = "configure", node_id = id, operation = operation } })
        end)
    end
end
local function sketch_controls(app, detail)
    local api, ctx, node = app.api, app.ctx, detail.node
    local length = input(app, node.id .. "/length", "Sketch length (beats)", detail.material and detail.material.duration or 4)
    if api.ImGui_Button(ctx, "Update Sketch Length") then
        local id = node.id
        app.enqueue(function()
            local parsed = apply_numbers({}, { duration = length }); if not parsed.ok then return parsed end
            local material = app.workflow.snapshot().sources[id]; material.duration = parsed.data.duration
            return app.presenter.dispatch({ { kind = "source_edit", node_id = id, material = material } })
        end)
    end
    local fields = {
        pitch = input(app, node.id .. "/note_pitch", "New note: MIDI pitch", 60),
        start = input(app, node.id .. "/note_start", "New note: start beat", 0),
        duration = input(app, node.id .. "/note_length", "New note: length in beats", 1),
        velocity = input(app, node.id .. "/note_velocity", "New note: velocity", 90),
        channel = input(app, node.id .. "/note_channel", "New note: channel (1-16)", 1),
    }
    if api.ImGui_Button(ctx, "Add Note To Sketch") then
        local id = node.id
        app.enqueue(function()
            local parsed = apply_numbers({}, fields); if not parsed.ok then return parsed end
            if not parsed.data.channel or not parsed.data.velocity then return Data.fail("composition.invalid_note", "Enter a channel and velocity for the note.") end
            parsed.data.channel = parsed.data.channel - 1
            return app.presenter.add_note(id, parsed.data)
        end)
    end
end
local function stage_tab(app, vm)
    local api, ctx, detail = app.api, app.ctx, vm.detail
    if not detail then api.ImGui_TextWrapped(ctx, "This workspace is ready for ideas. Open Add / Gather to create material or connect an existing idea."); return end
    local node = detail.node
    api.ImGui_Text(ctx, node.label .. " — " .. detail.status.state)
    api.ImGui_BeginDisabled(ctx, vm.historical or vm.recovery ~= nil)
    musical_context(app, vm)
    local pending = detail.status.error and detail.status.error.metadata and detail.status.error.metadata.receipt
    if api.ImGui_Button(ctx, pending and "Finish Action" or "Run Stage") then
        local id = node.id; app.enqueue(function() return app.presenter.run(id) end)
    end
    if pending then
        api.ImGui_SameLine(ctx)
        if api.ImGui_Button(ctx, "Cancel Pending Action") then local id = node.id; app.enqueue(function() return app.workflow.cancel_action(id) end) end
    end
    if node.operation.kind == "action" then
        local reference = Data.copy(node.operation.action)
        local identifier = input(app, node.id .. "/action", "REAPER action ID / named command", reference.identifier)
        local section = choose(app, "Action section", app.drafts[node.id .. "/section"] or reference.section,
            { { id = "main", label = "Main actions" }, { id = "midi", label = "MIDI editor actions" } })
        app.drafts[node.id .. "/section"] = section
        local execution = choose(app, "Action execution", app.drafts[node.id .. "/execution"] or reference.execution,
            { { id = "automatic", label = "Automatic when input changes" }, { id = "interactive", label = "Wait for an explicit run" } })
        app.drafts[node.id .. "/execution"] = execution
        local completion = choose(app, "Action completion", app.drafts[node.id .. "/completion"] or reference.completion or
            (type(reference.identifier) == "number" and "synchronous" or "external"),
            { { id = "synchronous", label = "Action completes before returning" }, { id = "external", label = "Capture only when Finish Action is clicked" } })
        app.drafts[node.id .. "/completion"] = completion
        local parameters = input(app, node.id .. "/parameters", "Action parameters (JSON)", Persistence.encode_value(reference.parameters or {}).data)
        if api.ImGui_Button(ctx, "Apply Action Recipe") then
            local id, operation = node.id, Data.copy(node.operation)
            app.enqueue(function()
                local parsed = Persistence.decode_value(parameters)
                if not parsed.ok then return parsed end
                operation.action.identifier = identifier:match("^%d+$") and tonumber(identifier) or identifier
                operation.action.section, operation.action.execution, operation.action.completion = section, execution, completion
                operation.action.parameters = parsed.data
                return app.presenter.dispatch({ { kind = "configure", node_id = id, operation = operation } })
            end)
        end
        api.ImGui_SameLine(ctx)
        if api.ImGui_Button(ctx, "Accept Current Action Version") then
            local operation, id = Data.copy(node.operation), node.id; operation.action.expected_fingerprint = nil
            app.enqueue(function() return app.presenter.dispatch({ { kind = "configure", node_id = id, operation = operation } }) end)
        end
    elseif node.operation.kind == "reference" or node.operation.kind == "definition" or node.operation.kind == "compose" then
        api.ImGui_TextWrapped(ctx, "Edit this node in the graph Selection inspector.")
    elseif node.operation.kind ~= "source" then
        relationship_controls(app, node)
        local recipe = input(app, node.id .. "/recipe", "Relationship settings (JSON)", Persistence.encode_value(node.operation).data)
        if api.ImGui_Button(ctx, "Apply Relationship") then
            local id = node.id
            app.enqueue(function()
                local parsed = Persistence.decode_value(recipe)
                if not parsed.ok then return parsed end
                return app.presenter.dispatch({ { kind = "configure", node_id = id, operation = parsed.data } })
            end)
        end
    elseif app.mode == "demo" and node.id == "motif" then
        if api.ImGui_Button(ctx, "Demonstrate 4 ↔ 6 Beat Source Change") then
            app.enqueue(function()
                local material = app.workflow.snapshot().sources.motif
                material.duration = material.duration == 4 and 6 or 4
                material.events[3].duration = material.duration - 2
                return app.presenter.dispatch({ { kind = "source_edit", node_id = "motif", material = material } })
            end)
        end
    else api.ImGui_TextWrapped(ctx, "Edit this source in its linked MIDI item, then capture or enable monitoring.") end
    if node.operation.kind == "source" then
        local linked_source = false
        for _, binding in ipairs(detail.bindings) do if binding.role == "source" then linked_source = true end end
        api.ImGui_BeginDisabled(ctx, linked_source)
        sketch_controls(app, detail)
        if api.ImGui_Button(ctx, "Edit Source Data") then
            app.drafts[node.id .. "/source_json"] = Persistence.encode_value(app.workflow.snapshot().sources[node.id]).data
        end
        local key = node.id .. "/source_json"
        if app.drafts[key] then
            api.ImGui_TextWrapped(ctx, "Create or edit beat-based material, including notes, rhythms, and texture metadata. Saved edits propagate to connected outputs.")
            local _, updated = api.ImGui_InputTextMultiline(ctx, "Source material (JSON)##" .. node.id, app.drafts[key], -1, 160)
            app.drafts[key] = updated
            if api.ImGui_Button(ctx, "Save Source Material") then
                local id, text = node.id, updated
                app.enqueue(function()
                    local parsed = Persistence.decode_value(text); if not parsed.ok then return parsed end
                    return app.presenter.dispatch({ { kind = "source_edit", node_id = id, material = parsed.data } })
                end)
            end
        end
        api.ImGui_EndDisabled(ctx)
        if linked_source then api.ImGui_TextWrapped(ctx, "Edit this source in its linked MIDI item and capture the edits. Unlink it to author its source data here.") end
    end
    if detail.authored then
        api.ImGui_TextWrapped(ctx, "This realization includes authored edits. Conflicting changes preserve the previous result.")
        if api.ImGui_Button(ctx, "Use Incoming Result") then
            local id = node.id; app.enqueue(function() return app.presenter.dispatch({ { kind = "incoming", node_id = id } }) end)
        end
    end
    api.ImGui_EndDisabled(ctx)
    api.ImGui_Separator(ctx)
    if detail.status.error then lines(app, "Stage needs attention", detail.status.error) end
    if detail.material then
        api.ImGui_Text(ctx, string.format("Duration: %.3f beats   Events: %d", detail.material.duration, detail.event_count))
        if detail.event_count > #detail.material.events then api.ImGui_TextWrapped(ctx, "Showing a bounded event preview. Complete material is retained in the document.") end
        lines(app, "Material", detail.material)
    end
    if detail.provenance then lines(app, "Derivation", detail.provenance) end
end

local function history_tab(app, vm)
    local api, ctx = app.api, app.ctx
    local choices = { { id = "current", label = "Current revision" } }
    for _, revision in ipairs(vm.revisions) do choices[#choices + 1] = { id = revision.id,
        label = tostring(revision.sequence) .. " · " .. tostring(revision.kind) .. " · " .. tostring(revision.created_at) } end
    local selected = choose(app, "Inspect revision", vm.inspected_revision_id or "current", choices)
    if selected ~= (vm.inspected_revision_id or "current") then app.presenter.inspect_revision(selected ~= "current" and selected or nil) end
    api.ImGui_TextWrapped(ctx, "Restore records a new change set and synchronizes the linked MIDI fields owned by that revision. Earlier versions remain in history.")
    if vm.inspected_revision_id and api.ImGui_Button(ctx, "Restore Inspected Revision") then
        local id = vm.inspected_revision_id; app.enqueue(function() return app.presenter.restore(id) end)
    end
    local name = input(app, "branch_name", "New branch", app.branch_name)
    if api.ImGui_Button(ctx, "Create Branch From Inspected State") then
        local from = vm.inspected_revision_id
        app.enqueue(function() return app.presenter.branch(name, from) end)
    end
    local branches = {}; for branch in pairs(vm.branches) do branches[#branches + 1] = { id = branch } end
    table.sort(branches, function(a, b) return a.id < b.id end)
    local branch = choose(app, "Switch branch", vm.current_branch, branches)
    if branch ~= vm.current_branch then app.enqueue(function() return app.presenter.checkout(branch) end) end
    api.ImGui_Text(ctx, "Changes from inspected state to current: " .. vm.change_count)
    for index = 1, math.min(40, #vm.changes) do lines(app, vm.changes[index].path, vm.changes[index]) end
end

local function connections_tab(app, vm)
    local api, ctx = app.api, app.ctx
    if api.ImGui_BeginChild(ctx, "##composition_connections", 0, 260, 0, 0) then
        local selected, result = Graph.draw(ctx, vm.flow, app.mermaid, 0, 240)
        if selected then app.presenter.select_node(selected); vm = app.presenter.view_model() end
        for _, diagnostic in ipairs(result.diagnostics or {}) do api.ImGui_TextWrapped(ctx, tostring(diagnostic)) end
        api.ImGui_EndChild(ctx)
    end
    api.ImGui_TextWrapped(ctx, "This map shows derivation and ordered inputs. Select any node to share its selection with the workspace and inspector. A sequence joins material in time; it does not declare a universal motif / phrase / section hierarchy.")
    api.ImGui_BeginDisabled(ctx, vm.historical or vm.recovery ~= nil)
    if vm.detail then
        for _, edge in ipairs(vm.detail.incoming) do
            local mode = choose(app, "Link from " .. edge.from .. "##" .. edge.id, edge.mode,
                { { id = "auto", label = "Follow automatically" }, { id = "manual", label = "Update on request" }, { id = "pinned", label = "Pin current source revision" } })
            if mode ~= edge.mode then
                local change = { kind = "edge", edge_id = edge.id, mode = mode, revision_id = mode == "pinned" and vm.current_revision_id or nil }
                app.enqueue(function() return app.presenter.dispatch({ change }) end)
            end
            if vm.detail.node.operation.kind == "sequence" then
                local key = "edge/" .. edge.id
                local initial = app.drafts[key .. "/enabled"]
                if initial == nil then initial = edge.enabled ~= false end
                local _, enabled = api.ImGui_Checkbox(ctx, "Include input##" .. edge.id, initial)
                app.drafts[key .. "/enabled"] = enabled
                local order = input(app, key .. "/order", "Input order", edge.order or 0)
                local gap = input(app, key .. "/gap", "Silence before input (beats)", edge.gap_before or 0)
                if api.ImGui_Button(ctx, "Apply Input Placement##" .. edge.id) then
                    local id = edge.id
                    app.enqueue(function()
                        local parsed = apply_numbers({}, { order = order, gap_before = gap }); if not parsed.ok then return parsed end
                        return app.presenter.dispatch({ { kind = "edge", edge_id = id, order = parsed.data.order or 0,
                            gap_before = parsed.data.gap_before or 0, enabled = enabled } })
                    end)
                end
            end
        end
        local inputs = {}
        for _, node in ipairs(vm.graph.nodes) do if node.id ~= vm.detail.node.id then inputs[#inputs + 1] = { id = node.id, label = node.label } end end
        local from = choose(app, "Connect input stage", app.drafts.input_stage, inputs); app.drafts.input_stage = from
        if from and api.ImGui_Button(ctx, "Connect Input") then local to = vm.detail.node.id; app.enqueue(function() return app.presenter.connect(from, to) end) end
    end
    api.ImGui_TextWrapped(ctx, "Create sources, variations, and arrangements in Add / Gather. Inputs can come from any workspace.")
    if vm.detail and api.ImGui_Button(ctx, "Remove Selected Stage") then
        local id = vm.detail.node.id; app.enqueue(function() return app.presenter.remove_stage(id) end)
    end
    api.ImGui_EndDisabled(ctx)
end

local function gather_tab(app, vm)
    local api, ctx = app.api, app.ctx
    api.ImGui_TextWrapped(ctx, "Invent an empty sketch, copy an existing realization for independent exploration, or capture a selected MIDI item. Every workspace can start with new material.")
    api.ImGui_BeginDisabled(ctx, vm.historical or vm.recovery ~= nil)
    local name = input(app, "stage_name", "New stage name", app.new_stage_name)
    local level = choose(app, "New material scale", app.drafts.new_level or "unspecified", choices(Workspaces.levels)); app.drafts.new_level = level
    local intent = input(app, "new_intent", "Purpose of new material", "")
    local function settings() return { musical = { level = level, intent = intent } } end
    if api.ImGui_Button(ctx, "Create Empty Material") then
        local phase = vm.selected_phase
        app.enqueue(function() return app.presenter.add_stage("source", phase, name, nil, settings()) end)
    end
    local candidates = {}
    for _, node in ipairs(vm.graph.nodes) do candidates[#candidates + 1] = { id = node.id, label = node.label .. " / " .. Workspaces.definitions[node.phase].label } end
    local parent = choose(app, "Existing material from any workspace", app.drafts.new_parent or vm.selected_node_id or (candidates[1] and candidates[1].id), candidates)
    app.drafts.new_parent = parent
    api.ImGui_BeginDisabled(ctx, not parent)
    if api.ImGui_Button(ctx, "Copy As Independent Material") then
        local phase = vm.selected_phase
        app.enqueue(function()
            local current = app.workflow.snapshot(); local material = current.outputs[parent]
            if not material then return Data.fail("composition.missing_output", "Run the selected material before copying it.") end
            local config = settings(); config.material = material
            return app.presenter.add_stage("source", phase, name, nil, config)
        end)
    end
    api.ImGui_EndDisabled(ctx)
    api.ImGui_BeginDisabled(ctx, app.mode ~= "reaper")
    if api.ImGui_Button(ctx, "Capture Selected MIDI As Material") then
        local phase = vm.selected_phase
        app.enqueue(function()
            local captured = app.host.binding_from_selected("new_material", "source")
            if not captured.ok then return captured end
            local config = settings(); config.binding = captured.data
            return app.presenter.add_stage("source", phase, name, nil, config)
        end)
    end
    api.ImGui_EndDisabled(ctx)
    local default_kind = ({ materials = "source", development = "relation", arrangement = "sequence", orchestration = "relation" })[vm.selected_phase]
    local kind = choose(app, "New stage operation", app.drafts.new_kind or default_kind, {
        { id = "source", label = "New material" }, { id = "action", label = "REAPER action" },
        { id = "relation", label = "Variation / instrumental realization" }, { id = "sequence", label = "Ordered arrangement" } })
    app.drafts.new_kind = kind
    api.ImGui_BeginDisabled(ctx, kind ~= "source" and not parent)
    if api.ImGui_Button(ctx, "Add Stage In This Workspace") then
        local phase = vm.selected_phase
        app.enqueue(function() return app.presenter.add_stage(kind, phase, name, parent, settings()) end)
    end
    api.ImGui_EndDisabled(ctx)
    api.ImGui_EndDisabled(ctx)
end

local function review_controls(app, vm)
    local api, ctx, detail = app.api, app.ctx, vm.detail
    if not detail then
        api.ImGui_BeginDisabled(ctx, app.mode ~= "reaper")
        if api.ImGui_Button(ctx, "Stop Listening") then app.enqueue(function() return app.host.stop_listening() end) end
        api.ImGui_EndDisabled(ctx)
        return
    end
    local node, musical = detail.node, detail.node.musical or {}
    api.ImGui_Separator(ctx)
    api.ImGui_Text(ctx, "Listen / Review: " .. node.label)
    local status = musical.review_state or "unreviewed"
    if musical.reviewed_fingerprint and not detail.review_current then status = status .. " — material changed or unresolved; review again" end
    api.ImGui_TextWrapped(ctx, "Decision: " .. status)
    local links = {}; for _, binding in ipairs(detail.bindings) do links[#links + 1] = { id = binding.id, label = binding.role .. " / " .. binding.item_id } end
    local binding = choose(app, "Listening link", app.drafts[node.id .. "/listen"] or (links[1] and links[1].id), links)
    app.drafts[node.id .. "/listen"] = binding
    api.ImGui_BeginDisabled(ctx, vm.historical or vm.recovery ~= nil or app.mode ~= "reaper" or not binding or detail.status.state ~= "ready")
    if api.ImGui_Button(ctx, "Listen in Project Context") then app.enqueue(function() return app.listen(binding) end) end
    api.ImGui_EndDisabled(ctx)
    api.ImGui_SameLine(ctx)
    api.ImGui_BeginDisabled(ctx, app.mode ~= "reaper")
    if api.ImGui_Button(ctx, "Stop Listening") then app.enqueue(function() return app.host.stop_listening() end) end
    api.ImGui_EndDisabled(ctx)
    if app.mode ~= "reaper" or #links == 0 then api.ImGui_TextWrapped(ctx, "For sound, link a MIDI item in Linked REAPER mode. Listening plays its project from the item start, including the surrounding instruments and parts.") end
    api.ImGui_BeginDisabled(ctx, vm.historical or vm.recovery ~= nil)
    local decision = choose(app, "Review decision", app.drafts[node.id .. "/decision"] or musical.review_state or "unreviewed", choices(Workspaces.review_states))
    app.drafts[node.id .. "/decision"] = decision
    local notes = input(app, node.id .. "/review", "Listening / revision notes", musical.review_notes)
    if api.ImGui_Button(ctx, "Save Review") then local id = node.id; app.enqueue(function() return app.presenter.review(id, decision, notes) end) end
    api.ImGui_EndDisabled(ctx)
end

local function intention_tab(app, vm)
    local api, ctx = app.api, app.ctx
    api.ImGui_TextWrapped(ctx, "Plan the piece before gathering notes, or refine its purpose as you discover it. This intent is shared across all four workspaces.")
    api.ImGui_BeginDisabled(ctx, vm.historical or vm.recovery ~= nil)
    local brief = input(app, "brief", "Composition intent / dramatic plan", vm.brief)
    if api.ImGui_Button(ctx, "Save Composition Intent") then app.enqueue(function() return app.presenter.dispatch({ { kind = "brief", text = brief } }) end) end
    api.ImGui_EndDisabled(ctx)
    for _, prompt in ipairs(Workspaces.prompts) do api.ImGui_TextWrapped(ctx, prompt) end
    api.ImGui_TextWrapped(ctx, "Use History / Compare to inspect earlier realizations and create branches before trying alternatives. Review decisions refer to a specific realization; changed material needs a fresh review.")
end

local function bindings_tab(app, vm)
    local api, ctx = app.api, app.ctx
    if app.mode ~= "reaper" then api.ImGui_TextWrapped(ctx, "Switch to Linked REAPER mode to bind selected MIDI items. The offline example never contacts REAPER."); return end
    api.ImGui_TextWrapped(ctx, "Explicit output links authorize automatic replacement of the owned item fields. Contents are captured before each overwrite.")
    for _, field in ipairs({ "contents", "duration", "position", "track" }) do
        local _, value = api.ImGui_Checkbox(ctx, "Own " .. field, app.ownership[field]); app.ownership[field] = value
    end
    api.ImGui_BeginDisabled(ctx, vm.historical or not vm.detail)
    if api.ImGui_Button(ctx, "Link Selected MIDI Item") then
        local node = vm.detail.node
        local ownership = Data.copy(app.ownership)
        app.enqueue(function()
            local binding = app.host.binding_from_selected(node.id, node.operation.kind == "source" and "source" or "output", ownership)
            if not binding.ok then return binding end
            return app.presenter.dispatch({ { kind = "bind", binding = binding.data } })
        end)
    end
    api.ImGui_EndDisabled(ctx)
    for _, binding in ipairs(vm.detail and vm.detail.bindings or {}) do
        lines(app, binding.role .. " link", binding)
        api.ImGui_BeginDisabled(ctx, vm.historical)
        if api.ImGui_Button(ctx, "Unlink##" .. binding.id) then
            local id = binding.id; app.enqueue(function() return app.presenter.dispatch({ { kind = "unbind", binding_id = id } }) end)
        end
        api.ImGui_EndDisabled(ctx)
    end
end

local function workspace_tab(app, vm)
    local api, ctx = app.api, app.ctx
    api.ImGui_TextWrapped(ctx, "Live actions run in an explicitly chosen scratch project with one track and one MIDI take. The scratch project must be separate from every linked composition project.")
    api.ImGui_TextWrapped(ctx, "Select its MIDI item and assign it here, then activate the composition project before running actions. Keep the scratch take open in a MIDI editor for MIDI-section actions.")
    api.ImGui_BeginDisabled(ctx, vm.historical or app.mode ~= "reaper")
    if api.ImGui_Button(ctx, "Use Selected MIDI Item As Scratch Workspace") then
        app.enqueue(function()
            local binding = app.host.binding_from_selected("workspace", "output", { contents = true, duration = true, position = true, track = true })
            if not binding.ok then return binding end
            local environment = app.workflow.snapshot().environment or {}; environment.workspace_binding, environment.mode = binding.data, app.mode
            return app.presenter.dispatch({ { kind = "environment", environment = environment } })
        end)
    end
    api.ImGui_EndDisabled(ctx)
    if vm.environment.workspace_binding then lines(app, "Configured scratch workspace", vm.environment.workspace_binding) end
    if app.mode == "reaper" then
        if api.ImGui_Button(ctx, "Inspect Scratch Journal") then app.enqueue(function() return app.sync_environment() end) end
        local workspace = app.workspace and app.workspace.status()
        if workspace and workspace.active then
            lines(app, "Unfinished scratch action", workspace)
            if api.ImGui_Button(ctx, "Cancel And Recover Scratch Action") then app.enqueue(function() return app.host.cancel_action() end) end
        end
    end
    if vm.recovery then
        api.ImGui_TextWrapped(ctx, "A previous write needs recovery. Further updates are blocked. Recovery checks for later edits before replacing anything.")
        if api.ImGui_Button(ctx, "Recover Captured MIDI State") then app.enqueue(function() return app.workflow.recover() end) end
        if api.ImGui_Button(ctx, "Force Recovery Of Captured State") then app.enqueue(function() return app.workflow.recover(true) end) end
        lines(app, "Recovery records", vm.recovery)
    end
    lines(app, "Processing", app.scheduler.status())
    api.ImGui_Text(ctx, "Recorded failed attempts: " .. app.workflow.attempt_count())
end

local function project_tab(app, vm)
    local api, ctx = app.api, app.ctx
    local mode = choose(app, "Editing host", app.mode, { { id = "demo", label = "Offline example" }, { id = "reaper", label = "Linked REAPER" } })
    if mode ~= app.mode then app.enqueue(function() return app.switch_mode(mode) end) end
    api.ImGui_BeginDisabled(ctx, vm.historical or vm.recovery ~= nil)
    if api.ImGui_Button(ctx, "Capture Linked Edits Once") then app.enqueue(function()
        local checked = app.sync_environment(); if not checked.ok then return checked end
        return app.workflow.observe(app.now or 0, 0)
    end) end
    api.ImGui_SameLine(ctx)
    local changed, monitoring = api.ImGui_Checkbox(ctx, "Monitor linked MIDI", app.monitoring)
    if changed then app.monitoring = monitoring; app.scheduler.set_monitor(monitoring) end
    api.ImGui_EndDisabled(ctx)
    local path = input(app, "document_path", "Composition document", app.path)
    if api.ImGui_Button(ctx, "Save / Set Autosave File") then app.enqueue(function()
        local saved = app.workflow.set_autosave(path)
        if saved.ok then app.path, app.environment_key = path, nil end
        return saved
    end) end
    api.ImGui_SameLine(ctx)
    if api.ImGui_Button(ctx, "Open Document") then app.enqueue(function() return app.load(path) end) end
    api.ImGui_Separator(ctx)
    workspace_tab(app, vm)
end
local function inspector_tab(app, vm)
    local api, ctx = app.api, app.ctx
    local items = {}; for _, node in ipairs(vm.catalog) do items[#items + 1] = { id = node.id, label = node.label } end
    local selected = choose(app, "Musical object", vm.selected_node_id, items)
    if selected and selected ~= vm.selected_node_id then app.presenter.select_node(selected); vm = app.presenter.view_model() end
    review_controls(app, vm)
    if api.ImGui_BeginTabBar(ctx, "##composition_views") then
        for _, tab in ipairs({ { "Stage", stage_tab }, { "Add / Gather", gather_tab }, { "Intent / Review", intention_tab },
            { "Connections", connections_tab }, { "MIDI Links", bindings_tab }, { "Workspace / Recovery", workspace_tab } }) do
            local flags = app.canvas_ui.inspector_tab == tab[1] and api.ImGui_TabItemFlags_SetSelected() or 0
            if api.ImGui_BeginTabItem(ctx, tab[1], nil, flags) then
                if app.canvas_ui.inspector_tab == tab[1] then app.canvas_ui.inspector_tab = nil end
                if api.ImGui_BeginChild(ctx, "##" .. tab[1], 0, 0, 0, 0) then tab[2](app, vm); api.ImGui_EndChild(ctx) end
                api.ImGui_EndTabItem(ctx)
            end
        end
        api.ImGui_EndTabBar(ctx)
    end
end
local function orchestration_tab(app, vm)
    local api, ctx = app.api, app.ctx
    api.ImGui_TextWrapped(ctx, "Assign the musical rows to instruments and linked MIDI items. Rows retain independent outputs while their canvas combines them as voices.")
    local rows = {}
    for _, page in ipairs(vm.sketchbook.pages) do for _, id in ipairs(page.row_ids) do
        local node = require("reaform.core.composition_graph").node(vm.graph, id)
        rows[#rows + 1] = { id = id, label = page.label .. " / " .. node.label }
    end end
    local id = choose(app, "Musical row", vm.selected_node_id, rows)
    if id and id ~= vm.selected_node_id then app.presenter.select_node(id); vm = app.presenter.view_model() end
    if not id then api.ImGui_TextWrapped(ctx, "Add musical rows on a canvas first."); return end
    local operation = Data.copy(vm.detail.node.operation)
    api.ImGui_BeginDisabled(ctx, vm.historical or vm.recovery ~= nil)
    local instrument = input(app, id .. "/voice_instrument", "Instrument / voice", operation.instrument)
    local low = input(app, id .. "/voice_low", "Lowest MIDI pitch", operation.pitch_min or 0)
    local high = input(app, id .. "/voice_high", "Highest MIDI pitch", operation.pitch_max or 127)
    if api.ImGui_Button(ctx, "Apply Voice Settings") then app.enqueue(function()
        local parsed = apply_numbers(operation, { pitch_min = low, pitch_max = high }); if not parsed.ok then return parsed end
        operation.instrument = instrument ~= "" and instrument or nil
        return app.presenter.dispatch({ { kind = "configure", node_id = id, operation = operation } })
    end) end
    api.ImGui_EndDisabled(ctx)
    api.ImGui_TextWrapped(ctx, "Link a MIDI item on the intended instrument track below. Instrument names describe the voice; the sound is configured on that REAPER track.")
    bindings_tab(app, vm)
end
function Gui.render_frame(app)
    local api, ctx = app.api, app.ctx
    app.update_audition()
    local font = Theme.push_font(app.theme,api,ctx)
    local tokens = WorkbenchUi.tokens(app)
    local colors, vars = Style.apply_theme_tokens(ctx, api, tokens), Style.apply_context_defaults(ctx, api)
    vars = vars + WorkbenchUi.apply_style(app)
    if app.window_position then api.ImGui_SetNextWindowPos(ctx, app.window_position[1], app.window_position[2], api.ImGui_Cond_Once()) end
    api.ImGui_SetNextWindowSize(ctx, app.width, app.height, app.force_size and api.ImGui_Cond_Once() or api.ImGui_Cond_FirstUseEver())
    local visible, open = api.ImGui_Begin(ctx, app.window_title, true)
    app.open = open
    if visible then
        local vm = app.presenter.view_model()
        local ui = CanvasUi.ensure(app, vm)
        if ui.surface == "Graph" then
            WorkbenchUi.draw(app, vm, { Advanced = stage_tab, ["MIDI Links"] = bindings_tab,
                Connections = connections_tab, ["Listen / Review"] = review_controls })
        else
        if api.ImGui_Button(ctx, "< Composition Graph") then ui.surface = "Graph" end
        api.ImGui_SameLine(ctx)
        for index, surface in ipairs({ "Palette & Canvas", "Arrange Piece", "Orchestrate", "Composition Map", "Inspector", "History / Compare", "Project / Setup" }) do
            if index > 1 then api.ImGui_SameLine(ctx) end
            if api.ImGui_Button(ctx, (surface == ui.surface and "> " or "") .. surface .. "##surface/" .. surface) then ui.surface = surface end
        end
        api.ImGui_Separator(ctx)
        api.ImGui_Text(ctx, (app.mode == "demo" and "Offline" or "Linked REAPER") .. "  /  " .. vm.current_branch)
        api.ImGui_SameLine(ctx)
        api.ImGui_BeginDisabled(ctx, vm.historical or vm.recovery ~= nil)
        if api.ImGui_Button(ctx, "Run All") then app.enqueue(function() return app.presenter.run() end) end
        api.ImGui_EndDisabled(ctx)
        api.ImGui_SameLine(ctx)
        api.ImGui_BeginDisabled(ctx, app.mode ~= "reaper" and not app.player.active)
        if api.ImGui_Button(ctx, "Stop Listening##global") then
            app.player.stop()
            if app.host.stop_listening then app.enqueue(function() return app.host.stop_listening() end) end
        end
        api.ImGui_EndDisabled(ctx)
        api.ImGui_TextWrapped(ctx, vm.message)
        if vm.historical then api.ImGui_TextWrapped(ctx, "Inspecting history. Stage editing is disabled until you return to the current revision.") end
        if ui.surface == "Palette & Canvas" then CanvasUi.draw_canvas(app, vm)
        elseif ui.surface == "Arrange Piece" then CanvasUi.draw_arrangement(app, vm)
        elseif ui.surface == "Orchestrate" then orchestration_tab(app, vm)
        elseif ui.surface == "Composition Map" then CanvasUi.draw_map(app, vm)
        elseif ui.surface == "Inspector" then inspector_tab(app, vm)
        elseif ui.surface == "History / Compare" then history_tab(app, vm)
        else project_tab(app, vm) end
        end
        api.ImGui_End(ctx)
    end
    api.ImGui_PopStyleVar(ctx, vars); api.ImGui_PopStyleColor(ctx, colors)
    if font then api.ImGui_PopFont(ctx) end
end

function Gui.run(options)
    local host = rawget(_G, "reaper")
    assert(host, "Run reaper/composition_main.lua inside REAPER.")
    local loaded, api = pcall(Api.load, host, "0.10")
    if not loaded then host.MB("ReaForm Composition requires ReaImGui 0.10: " .. tostring(api), "ReaForm", 0); return end
    local dependency = Graph.load(options)
    if not dependency.ok then host.MB(dependency.errors[1].message, "ReaForm", 0); return end
    local settings = {}; for key, value in pairs(options or {}) do settings[key] = value end; settings.api = api
    if settings.example == nil then settings.example = "graph" end
    settings.start_workspace = settings.start_workspace or "Motifs"
    local verified, version = pcall(Build.resolve, host, root, os.date("%Y.%m.%d"))
    settings.version = verified and version or nil
    local created = Gui.create_app(settings)
    if not created.ok then host.MB(created.errors[1].message, "ReaForm", 0); return end
    local app = created.data
    host.atexit(app.player.stop)
    local Score = require("reaper.scorewright_preview")
    if Score.available(api) then
        app.scores = {}
        host.atexit(function() Score.release(app.scores, api) end)
    end
    app.ctx, app.mermaid = api.ImGui_CreateContext("ReaForm Composition"), dependency.data
    local function loop()
        app.now = api.time_precise()
        app.process_pending()
        if app.monitoring then
            local checked = app.sync_environment()
            if checked.ok then
                local observed = app.scheduler.tick(app.now)
                if not observed.ok or observed.data and observed.data.revision then app.presenter.notify(observed, "Linked edits captured.") end
            else app.presenter.notify(checked); app.monitoring = false; app.scheduler.set_monitor(false) end
        end
        if app.open~=false then Gui.render_frame(app) end
        if app.open then api.defer(loop) else
            app.player.close()
            app.process_pending(); app.scheduler.cancel()
            if app.host.stop_listening then app.host.stop_listening() end
            if settings.autosave ~= false then app.workflow.save(app.workflow.autosave_path() or app.path) end
            app.ctx = nil
        end
    end
    api.defer(loop)
    return app
end
if ... == nil then Gui.run() end
return Gui
