local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Ids = require("reaform.core.ids")
local Composition = require("reaform.core.composition")
local Graph = require("reaform.core.composition_graph")
local Material = require("reaform.core.material")
local Midi = require("reaform.core.midi_snapshot")
local Binding = require("reaform.core.midi_binding")
local Revisions = require("reaform.core.revision_store")
local Engine = require("reaform.engine.relational_engine")
local Writes = require("reaform.engine.write_transaction")
local File = require("reaform.core.document_file")
local Validation = require("reaform.utils.validation")
local Workflow = {}
local function fail(code, message, details) return Data.fail("composition." .. code, message, details) end
local function binding_by_id(state, id)
    for index, binding in ipairs(state.bindings) do if binding.id == id then return binding, index end end
end

function Workflow.create(options)
    options = options or {}
    local store_result
    if options.document then
        local safe = Data.check(options.document)
        if not safe.ok then return safe end
        if type(options.document) ~= "table" or options.document.schema_version ~= 1 then return fail("unsupported_document", "Unsupported composition document version.") end
        store_result = Revisions.import(options.document.history)
    else
        local initial = options.state and Composition.validate(options.state) or Composition.demo()
        if not initial.ok then return initial end
        store_result = Revisions.create(initial.data, { kind = "initial" })
    end
    if not store_result.ok then return store_result end
    local store, host = store_result.data, options.host
    for _, revision in pairs(store.export().revisions) do
        local checked = Composition.validate(revision.state)
        if not checked.ok then return checked end
        for _, edge in ipairs(revision.state.graph.edges) do
            if edge.mode == "pinned" and not store.get(edge.revision_id).ok then return fail("missing_pin", "A pinned revision is missing.") end
        end
    end
    local runtime = { plans = {}, attempts = Data.copy(options.document and options.document.attempts or {}),
        recovery = Data.copy(options.document and options.document.recovery), pending = {}, baselines = {}, busy = false,
        autosave_path = options.autosave_path, transaction = Data.copy(options.document and options.document.transaction) }
    if runtime.autosave_path then
        local existing = File.exists(runtime.autosave_path) and File.load(runtime.autosave_path) or nil
        if existing and not existing.ok then return existing end
        runtime.disk_checksum = options.document and Data.fingerprint(options.document) or existing and Data.fingerprint(existing.data) or false
    end
    local function persist(document)
        local result = File.save(runtime.autosave_path, document, { expected_checksum = runtime.disk_checksum })
        if result.ok then runtime.disk_checksum = Data.fingerprint(document) end
        return result
    end
    if not Validation.is_array(runtime.attempts) then return fail("invalid_document", "Attempt journal must be an array.") end
    local function valid_recovery(entries)
        if not Validation.is_array(entries) then return false end
        for _, write in ipairs(entries) do
            if type(write) ~= "table" or not Binding.validate(write.binding).ok
                or not Binding.validate_snapshot(write.before, write.binding).ok
                or not Binding.validate_snapshot(write.after, write.binding).ok then return false end
        end
        return true
    end
    if runtime.recovery and not valid_recovery(runtime.recovery) then return fail("invalid_document", "Invalid MIDI recovery journal.") end
    if runtime.transaction then
        if type(runtime.transaction) ~= "table" or not valid_recovery(runtime.transaction.writes) then return fail("invalid_document", "Invalid interrupted write journal.") end
        runtime.attempts[#runtime.attempts + 1] = { id = Ids.generate("recovered_attempt"), created_at = Ids.timestamp(),
            candidate = Data.copy(runtime.transaction.candidate), errors = { { code = "composition.interrupted_commit", message = "A previous process stopped during composition commit." } } }
        if #runtime.transaction.writes > 0 then runtime.recovery = Data.copy(runtime.transaction.writes) end
        runtime.transaction = nil
    end
    local workflow = {}
    local function head() return store.head() end
    local function capture(binding)
        if not host then return fail("host_unavailable", "A MIDI capture host is required.") end
        local captured = Writes.invoke(host, "read", binding)
        if not captured.ok then return captured end
        return Binding.validate_snapshot(captured.data, binding)
    end
    local function material_from(snapshot, id, previous)
        if host and type(host.material_from_snapshot) == "function" then
            local ok, result = pcall(host.material_from_snapshot, snapshot, id, previous)
            if not ok then return fail("capture_failed", tostring(result)) end
            if type(result) ~= "table" or not result.ok then return result or fail("capture_failed", "Host did not return captured material.") end
            return Material.validate(result.data)
        end
        return Midi.material(snapshot, id, previous)
    end
    local function journal(plan, error_result)
        runtime.attempts[#runtime.attempts + 1] = { id = Ids.generate("attempt"), created_at = Ids.timestamp(),
            base = plan.base, candidate = Data.copy(plan.candidate), errors = Data.copy(error_result.errors) }
        local error_record = error_result.errors[1]
        if error_record and error_record.code == "write.recovery_required" then runtime.recovery = Data.copy(error_record.metadata.recovery) end
    end
    function workflow.snapshot() return head().state end
    function workflow.current_revision() return head() end
    function workflow.head_id() return store.token().head_id end
    function workflow.current_branch() return store.token().branch end
    function workflow.revision_headers() return store.headers() end
    function workflow.history() return store.history() end
    function workflow.branches() return store.branches() end
    function workflow.compare(a, b) return store.compare(a, b) end
    function workflow.get_revision(id) return store.get(id) end
    function workflow.attempts() return Data.copy(runtime.attempts) end
    function workflow.attempt_count() return #runtime.attempts end
    function workflow.recovery() return Data.copy(runtime.recovery) end
    function workflow.pending_actions()
        local pending = {}
        for id, status in pairs(workflow.snapshot().statuses) do
            local receipt = status.error and status.error.metadata and status.error.metadata.receipt
            if receipt then pending[#pending + 1] = { node_id = id, receipt = Data.copy(receipt) } end
        end
        table.sort(pending, function(a, b) return a.node_id < b.node_id end)
        return pending
    end
    function workflow.export()
        return { schema_version = 1, history = store.export(), attempts = Data.copy(runtime.attempts), recovery = Data.copy(runtime.recovery),
            transaction = Data.copy(runtime.transaction) }
    end
    function workflow.save(path)
        if path == runtime.autosave_path then return persist(workflow.export()) end
        return File.save(path, workflow.export())
    end
    function workflow.autosave_path() return runtime.autosave_path end
    function workflow.set_autosave(path)
        if runtime.busy then return fail("busy", "Cannot change persistence during a commit.") end
        if path ~= nil and (type(path) ~= "string" or path == "") then return fail("invalid_path", "Choose an autosave path.") end
        if path then local saved = workflow.save(path); if not saved.ok then return saved end end
        runtime.autosave_path = path
        runtime.disk_checksum = path and Data.fingerprint(workflow.export()) or nil
        return Result.ok({ path = path })
    end
    function workflow.branch(name, from_id)
        if runtime.busy or runtime.recovery then return fail("busy", "Branch changes wait for active writes or recovery.") end
        local branches = store.branches()
        from_id = from_id or head().id
        if type(name) ~= "string" or not name:match("%S") or branches[name] or not store.get(from_id).ok then
            return fail("invalid_branch", "Choose a new branch name and an existing revision.")
        end
        if runtime.autosave_path then
            local document = workflow.export(); document.history.branches[name] = from_id
            local saved = persist(document)
            if not saved.ok then return saved end
        end
        return store.branch(name, from_id)
    end
    function workflow.set_host(next_host)
        if runtime.busy or runtime.recovery or next(runtime.plans) then return fail("busy", "Host changes wait for prepared work or recovery.") end
        if #workflow.pending_actions() > 0 then return fail("pending_action", "Finish or cancel pending actions before switching execution hosts.") end
        if #workflow.snapshot().bindings > 0 then return fail("bound_host", "Unlink MIDI before switching execution hosts.") end
        host, runtime.baselines, runtime.pending = next_host, {}, {}
        return Result.ok(true)
    end

    function workflow.prepare(changes, execution)
        if runtime.busy then return fail("busy", "Composition writes are currently being committed.") end
        if runtime.recovery then return fail("recovery_required", "Resolve the retained write recovery before preparing more writes.") end
        local safe = Data.check(changes or {})
        if not safe.ok then return safe end
        if not Validation.is_array(changes or {}) then return fail("invalid_changes", "Composition changes must be an array.") end
        if type(execution or {}) ~= "table" then return fail("invalid_execution", "Execution settings must be an object.") end
        execution = execution or {}
        local base, candidate = store.token(), workflow.snapshot()
        local roots, root_set, authored_outputs, observed = {}, {}, {}, {}
        local topology_changed = false
        local function root(id) if not root_set[id] then roots[#roots + 1] = id; root_set[id] = true end end
        for _, change in ipairs(changes or {}) do
            if type(change) ~= "table" then return fail("invalid_change", "Composition changes must be objects.") end
            local node = change.node_id and Graph.node(candidate.graph, change.node_id)
            if change.kind == "source_edit" or change.kind == "manual_edit" then
                if not node then return fail("missing_node", "Edit target is missing.") end
                local checked = Material.validate(change.material)
                if not checked.ok then return checked end
                checked.data.id = node.id
                if change.kind == "source_edit" then
                    if node.operation.kind ~= "source" then return fail("not_source", "Source edit must target a source node.") end
                    candidate.sources[node.id] = checked.data
                else
                    if node.operation.kind == "source" then return fail("source_edit_required", "Edit source material through its source revision.") end
                    local original = candidate.generated[node.id]
                    if not original then return fail("missing_output", "Run this node before recording manual edits.") end
                    local overlay = Material.overlay(original, checked.data)
                    if not overlay.ok then return overlay end
                    candidate.manual[node.id] = { base = Data.copy(original), edited = checked.data, overlay = overlay.data }
                    authored_outputs[node.id] = checked.data
                end
                root(node.id)
            elseif change.kind == "annotate" then
                if not node then return fail("missing_node", "Musical context target is missing.") end
                if change.phase ~= nil then node.phase = change.phase end
                if change.label ~= nil then node.label = change.label end
                if change.musical ~= nil then node.musical = Data.copy(change.musical) end
                -- Workspace, purpose, and review changes do not rerun actions or write MIDI.
            elseif change.kind == "sketchbook" then
                candidate.sketchbook = Data.copy(change.sketchbook)
            elseif change.kind == "brief" then
                candidate.brief = change.text
                if type(candidate.brief) ~= "string" then return fail("invalid_brief", "Composition intent must be text.") end
            elseif change.kind == "configure" then
                if not node then return fail("missing_node", "Configuration target is missing.") end
                local old_action = node.operation and node.operation.action
                node.operation = Data.copy(change.operation)
                local new_action = type(node.operation) == "table" and node.operation.action
                if type(old_action) == "table" and type(new_action) == "table"
                    and (old_action.identifier ~= new_action.identifier or old_action.section ~= new_action.section)
                    and old_action.expected_fingerprint == new_action.expected_fingerprint then
                    new_action.expected_fingerprint = nil
                end
                root(node.id)
            elseif change.kind == "incoming" then
                if not node then return fail("missing_node", "Conflict target is missing.") end
                candidate.manual[node.id] = nil
                root(node.id)
            elseif change.kind == "environment" then
                if #workflow.pending_actions() > 0 then return fail("pending_action", "Finish or cancel pending actions before changing the execution environment.") end
                if type(change.environment) ~= "table" then return fail("invalid_environment", "Execution environment must be an object.") end
                candidate.environment = Data.copy(change.environment)
            elseif change.kind == "edge" then
                local found
                for _, edge in ipairs(candidate.graph.edges) do
                    if edge.id == change.edge_id then
                        if change.mode ~= nil then edge.mode, edge.revision_id = change.mode, change.revision_id end
                        for _, field in ipairs({ "order", "enabled", "gap_before" }) do
                            if change[field] ~= nil then edge[field] = change[field] end
                        end
                        root(edge.to); found = true; break
                    end
                end
                if not found then return fail("missing_edge", "Connection is missing.") end
                if change.mode == "pinned" and not store.get(change.revision_id).ok then return fail("missing_pin", "Pinned revision does not exist.") end
            elseif change.kind == "graph" then
                if #workflow.pending_actions() > 0 then return fail("pending_action", "Finish or cancel pending actions before editing connections.") end
                local valid = Graph.validate(change.graph)
                if not valid.ok then return valid end
                for _, binding in ipairs(candidate.bindings) do
                    if not valid.data.nodes[binding.node_id] then return fail("bound_node", "Unlink MIDI before removing its node.") end
                end
                local previous = candidate.graph
                candidate.graph = Data.copy(change.graph)
                for id, next_node in pairs(valid.data.nodes) do
                    local old = Graph.node(previous, id)
                    if not old or not Data.equal(old.operation, next_node.operation)
                        or not Data.equal(Graph.inputs(previous, id,true), Graph.inputs(candidate.graph, id,true)) then root(id) end
                end
                for id, material in pairs(change.sources or {}) do candidate.sources[id] = Data.copy(material) end
                for id in pairs(change.sources or {}) do if valid.data.nodes[id] then root(id) end end
                for _, collection in ipairs({ candidate.sources, candidate.outputs, candidate.generated, candidate.statuses, candidate.manual, candidate.provenance }) do
                    for id in pairs(collection) do if not valid.data.nodes[id] then collection[id] = nil end end
                end
                topology_changed = true
            elseif change.kind == "bind" then
                local checked = Binding.validate(change.binding)
                if not checked.ok then return checked end
                if binding_by_id(candidate, checked.data.id) then return fail("duplicate_binding", "Binding id already exists.") end
                local captured = capture(checked.data)
                if not captured.ok then return captured end
                candidate.bindings[#candidate.bindings + 1] = checked.data
                candidate.binding_snapshots[checked.data.id] = captured.data
                if checked.data.role == "source" then
                    local material = material_from(captured.data, checked.data.node_id, candidate.sources[checked.data.node_id])
                    if not material.ok then return material end
                    candidate.sources[checked.data.node_id] = material.data
                end
                root(checked.data.node_id)
            elseif change.kind == "unbind" then
                local binding, index = binding_by_id(candidate, change.binding_id)
                if not binding then return fail("missing_binding", "Binding does not exist.") end
                table.remove(candidate.bindings, index); candidate.binding_snapshots[binding.id] = nil
            elseif change.kind == "capture" then
                local binding = binding_by_id(candidate, change.binding_id)
                if not binding then return fail("missing_binding", "Capture binding is missing.") end
                local checked = Binding.validate_snapshot(change.snapshot, binding)
                if not checked.ok then return checked end
                local previous = binding.role == "source" and candidate.sources[binding.node_id] or candidate.outputs[binding.node_id]
                local material = material_from(checked.data, binding.node_id, previous)
                if not material.ok then return material end
                candidate.binding_snapshots[binding.id], observed[binding.id] = checked.data, true
                if binding.role == "source" then candidate.sources[binding.node_id] = material.data
                else
                    local original = candidate.generated[binding.node_id]
                    if not original then return fail("missing_output", "Capture requires an existing generated realization.") end
                    local overlay = Material.overlay(original, material.data)
                    if not overlay.ok then return overlay end
                    candidate.manual[binding.node_id] = { base = Data.copy(original), edited = material.data, overlay = overlay.data }
                    authored_outputs[binding.node_id] = material.data
                end
                root(binding.node_id)
            else return fail("unknown_change", "Unsupported composition change: " .. tostring(change.kind)) end
        end
        if execution.node_id then
            if not Graph.node(candidate.graph, execution.node_id) then return fail("missing_node", "Run target is missing.") end
            root(execution.node_id)
        end
        if execution.all then for _, node in ipairs(candidate.graph.nodes) do root(node.id) end end
        -- References follow renames by identity, without recomputing any music.
        for _, item in ipairs(candidate.graph.nodes) do
            if item.operation.kind == "reference" then
                local edge = Graph.inputs(candidate.graph, item.id)[1]
                local definition = edge and Graph.node(candidate.graph, edge.from)
                if definition then item.label = definition.label end
            end
        end
        local validated = Composition.validate(candidate)
        if not validated.ok then return validated end
        local evaluated = Engine.evaluate(candidate, roots, { all = execution.all or (topology_changed and not execution.require_ready), host = host,
            authored_outputs = authored_outputs, interactive_node_id = execution.interactive_node_id, revision = store.get })
        if not evaluated.ok then return evaluated end
        candidate = evaluated.data.state
        if execution.require_ready then
            local status=candidate.statuses[execution.require_ready]
            if not status or status.state~="ready" then
                return fail("card_change",status and status.error and status.error.message
                    or "The proposed card needs a ready input. The previous recipe was retained.")
            end
        end
        local requests, source_guards = {}, {}
        for _, binding in ipairs(candidate.bindings) do
            if binding.role == "source" and next(evaluated.data.affected) then
                local captured = capture(binding)
                if not captured.ok then return captured end
                local expected = candidate.binding_snapshots[binding.id]
                if expected and not Binding.equal(expected, captured.data) then return fail("unobserved_source", "Capture the latest source edit before running downstream work.") end
                source_guards[#source_guards + 1] = { binding = binding, snapshot = captured.data }
            elseif binding.writable and evaluated.data.affected[binding.node_id] and candidate.statuses[binding.node_id].state == "ready"
                and (not observed[binding.id] or not evaluated.data.authored_only[binding.node_id]) then
                requests[#requests + 1] = { binding = binding, material = candidate.outputs[binding.node_id], expected = candidate.binding_snapshots[binding.id] }
            end
        end
        local writes = Writes.prepare(host or {}, requests)
        if not writes.ok then
            journal({ base = base, candidate = candidate }, writes)
            return writes
        end
        for _, write in ipairs(writes.data) do candidate.binding_snapshots[write.binding.id] = Data.copy(write.after) end
        local metadata = { kind = execution.kind or (#(changes or {}) > 0 and "authored" or "recompute"),
            changed_nodes = roots, recomputed_nodes = evaluated.data.recomputed, diagnostics = evaluated.data.diagnostics,
            message = execution.message, changes = Data.copy(changes or {}) }
        local draft = store.prepare(candidate, metadata, base)
        if not draft.ok then return draft end
        local plan = { id = draft.data.id, draft = draft.data, base = base, candidate = candidate, metadata = metadata,
            writes = writes.data, source_guards = source_guards, diagnostics = evaluated.data.diagnostics }
        runtime.plans[plan.id] = Data.copy(plan)
        return Result.ok(Data.copy(plan))
    end

    function workflow.commit(plan)
        local stored = type(plan) == "table" and runtime.plans[plan.id]
        if runtime.busy or runtime.recovery or not stored or not Data.equal(plan, stored) or not store.can_commit(stored.draft) then
            return fail("stale_work", "Prepared composition work is stale, modified, or blocked by recovery.")
        end
        runtime.busy = true
        runtime.transaction = { id = stored.id, base = Data.copy(stored.base), candidate = Data.copy(stored.candidate),
            writes = Data.copy(stored.writes), metadata = Data.copy(stored.metadata), phase = "prepared" }
        if runtime.autosave_path then
            local persisted = workflow.save(runtime.autosave_path)
            if not persisted.ok then
                runtime.transaction, runtime.busy = nil, false
                runtime.plans[plan.id] = nil; store.abort(stored.draft)
                journal(stored, persisted)
                return persisted
            end
        end
        local function guard()
            if not store.can_commit(stored.draft) then return false end
            for _, source in ipairs(stored.source_guards) do
                local now = capture(source.binding)
                if not now.ok or not Binding.equal(now.data, source.snapshot) then return false end
            end
            return true
        end
        local committed = Writes.commit(host or {}, stored.writes, guard, function(receipts)
            local next_state, metadata = Data.copy(stored.candidate), Data.copy(stored.metadata)
            for _, receipt in ipairs(receipts) do next_state.binding_snapshots[receipt.binding_id] = Data.copy(receipt.after) end
            metadata.midi_writes = Data.copy(receipts)
            local draft = store.prepare(next_state, metadata, stored.base)
            if not draft.ok then return draft end
            if runtime.autosave_path then
                local document = workflow.export()
                document.transaction = nil
                document.history.revisions[draft.data.id] = Data.copy(draft.data.revision)
                document.history.order[#document.history.order + 1] = draft.data.id
                document.history.branches[document.history.current_branch] = draft.data.id
                local persisted = persist(document)
                if not persisted.ok then store.abort(draft.data); return persisted end
            end
            return store.commit(draft.data)
        end, stored.metadata.message or "ReaForm responsive composition")
        runtime.busy = false
        runtime.transaction = nil
        runtime.plans[plan.id] = nil
        store.abort(stored.draft)
        if not committed.ok then
            journal(stored, committed)
            if runtime.autosave_path then workflow.save(runtime.autosave_path) end
            return committed
        end
        runtime.plans = {}
        runtime.baselines = Data.copy(committed.data.revision.state.binding_snapshots)
        return Result.ok({ revision = committed.data.revision, writes = committed.data.writes, diagnostics = Data.copy(stored.diagnostics) }, committed.warnings)
    end
    function workflow.discard(plan)
        local stored = type(plan) == "table" and runtime.plans[plan.id]
        if stored then store.abort(stored.draft); runtime.plans[plan.id] = nil end
        return Result.ok(true)
    end
    function workflow.apply(changes, execution)
        local prepared = workflow.prepare(changes, execution)
        if not prepared.ok then return prepared end
        return workflow.commit(prepared.data)
    end
    function workflow.run(id, interactive)
        return workflow.apply({}, id and { node_id = id, interactive_node_id = interactive and id or nil } or { all = true })
    end
    function workflow.cancel_action(id)
        if runtime.busy or runtime.recovery then return fail("busy", "Action cancellation waits for writes or recovery.") end
        local candidate, base = workflow.snapshot(), store.token()
        local status = candidate.statuses[id]
        local receipt = status and status.error and status.error.metadata and status.error.metadata.receipt
        if not receipt then return fail("missing_action_receipt", "This node has no resumable action receipt.") end
        local cancelled = Writes.invoke(host or {}, "cancel_action", receipt)
        if not cancelled.ok then return cancelled end
        for target in pairs(Graph.affected(candidate.graph, { id }, false)) do candidate.statuses[target] = { state = "stale" } end
        local draft = store.prepare(candidate, { kind = "cancel_action", node_id = id, receipt = Data.copy(cancelled.data) }, base)
        if not draft.ok then return draft end
        if runtime.autosave_path then
            local document = workflow.export()
            document.history.revisions[draft.data.id] = Data.copy(draft.data.revision)
            document.history.order[#document.history.order + 1] = draft.data.id
            document.history.branches[document.history.current_branch] = draft.data.id
            local persisted = persist(document)
            if not persisted.ok then store.abort(draft.data); return persisted end
        end
        return store.commit(draft.data)
    end
    function workflow.observe(now, quiet_seconds)
        if runtime.busy or runtime.recovery then return fail("busy", "Observation waits for the current write or recovery.") end
        now, quiet_seconds = now or 0, quiet_seconds or 0.2
        if type(now) ~= "number" or now ~= now or math.abs(now) == math.huge or type(quiet_seconds) ~= "number"
            or quiet_seconds ~= quiet_seconds or quiet_seconds == math.huge or quiet_seconds < 0 then return fail("invalid_clock", "Observation requires a monotonic clock and nonnegative quiet interval.") end
        local state, changes, seen = workflow.snapshot(), {}, {}
        for _, binding in ipairs(state.bindings) do
            seen[binding.id] = true
            local captured = capture(binding)
            if not captured.ok then return captured end
            local baseline = runtime.baselines[binding.id] or state.binding_snapshots[binding.id]
            if baseline and Binding.equal(baseline, captured.data) then runtime.pending[binding.id] = nil; runtime.baselines[binding.id] = captured.data
            else
                local pending = runtime.pending[binding.id]
                if not pending or not Binding.equal(pending.snapshot, captured.data) or now < pending.since then
                    pending = { snapshot = captured.data, since = now }; runtime.pending[binding.id] = pending
                end
                if now - pending.since >= quiet_seconds then
                    changes[#changes + 1] = { kind = "capture", binding_id = binding.id, snapshot = captured.data }
                end
            end
        end
        for id in pairs(runtime.pending) do if not seen[id] then runtime.pending[id] = nil end end
        if #changes == 0 then return Result.ok({ changed = false, pending = Data.copy(runtime.pending) }) end
        local applied = workflow.apply(changes, { kind = "external_edit", message = "Captured linked MIDI edit" })
        if applied.ok then for _, change in ipairs(changes) do runtime.pending[change.binding_id] = nil end end
        return applied
    end
    function workflow.restore(revision_id)
        if runtime.busy or runtime.recovery then return fail("busy", "Restore waits for writes or recovery.") end
        if #workflow.pending_actions() > 0 then return fail("pending_action", "Finish or cancel pending actions before restoring or switching branches.") end
        local target = store.get(revision_id)
        if not target.ok then return target end
        local candidate, base, writes = target.data.state, store.token(), {}
        for _, binding in ipairs(candidate.bindings) do
            if binding.writable and binding.role == "output" and candidate.binding_snapshots[binding.id] then
                local before = capture(binding)
                if not before.ok then return before end
                local desired = Data.copy(before.data)
                local saved = candidate.binding_snapshots[binding.id]
                if binding.ownership.contents then desired.midi_hex, desired.take_properties = saved.midi_hex, Data.copy(saved.take_properties) end
                if binding.ownership.duration then desired.length_beats = saved.length_beats end
                if binding.ownership.position then desired.position_beats = saved.position_beats end
                if binding.ownership.track then desired.track_id = saved.track_id end
                if before.data.material and saved.material then desired.material = Data.copy(saved.material) end
                writes[#writes + 1] = { binding = binding, before = before.data, after = desired }
            elseif binding.role == "source" then
                -- Restoring authored source MIDI is an explicit restore action,
                -- independent from automatic output-write ownership.
                local before = capture(binding)
                if not before.ok then return before end
                local saved = candidate.binding_snapshots[binding.id]
                if saved then
                    local writable = Data.copy(binding); writable.role, writable.writable = "output", true
                    writable.ownership = { contents = true, duration = true, position = true, track = true }
                    writes[#writes + 1] = { binding = writable, before = before.data, after = Data.copy(saved) }
                end
            end
        end
        local draft = store.prepare(candidate, { kind = "restore", restored_revision_id = revision_id }, base)
        if not draft.ok then return draft end
        local plan = { id = draft.data.id, draft = draft.data, base = base, candidate = candidate,
            metadata = { kind = "restore", restored_revision_id = revision_id, message = "Restore composition revision" },
            writes = writes, source_guards = {}, diagnostics = {} }
        runtime.plans[plan.id] = Data.copy(plan)
        return workflow.commit(plan)
    end
    function workflow.checkout(name)
        if runtime.busy or runtime.recovery then return fail("busy", "Branch changes wait for writes or recovery.") end
        local previous = store.token().branch
        local checked = store.checkout(name)
        if not checked.ok then return checked end
        local restored = workflow.restore(checked.data.id)
        if not restored.ok then store.checkout(previous) end
        return restored
    end
    function workflow.recover(force)
        if runtime.busy then return fail("busy", "A write is in progress.") end
        if not runtime.recovery then return Result.ok({ recovered = 0 }) end
        local remaining, count = {}, 0
        for _, write in ipairs(runtime.recovery) do
            local current = capture(write.binding)
            if current.ok and Binding.equal(current.data, write.before) then count = count + 1
            elseif current.ok and (force or Binding.equal(current.data, write.observed or write.after)) then
                if force and not Binding.equal(current.data, write.observed or write.after) then
                    runtime.attempts[#runtime.attempts + 1] = { id = Ids.generate("forced_recovery"), kind = "forced_recovery",
                        created_at = Ids.timestamp(), snapshots = { { binding_id = write.binding.id, before = Data.copy(current.data) } } }
                    if runtime.autosave_path then
                        local persisted = workflow.save(runtime.autosave_path)
                        if not persisted.ok then return persisted end
                    end
                end
                local restored = Writes.invoke(host or {}, "restore", write.binding, Data.copy(write.before))
                local actual = restored.ok and capture(write.binding) or restored
                if actual.ok and Data.equal(actual.data, write.before) then count = count + 1
                else remaining[#remaining + 1] = write end
            else
                local entry = Data.copy(write); entry.conflict = current.ok and Data.copy(current.data) or { missing = true }
                remaining[#remaining + 1] = entry
            end
        end
        runtime.recovery = #remaining > 0 and remaining or nil
        if runtime.autosave_path then
            local persisted = workflow.save(runtime.autosave_path)
            if not persisted.ok then return persisted end
        end
        if runtime.recovery then return fail("recovery_required", "Some MIDI recovery snapshots still need attention.", { recovery = remaining }) end
        return Result.ok({ recovered = count })
    end
    return Result.ok(workflow)
end
function Workflow.load(path, options)
    local loaded = File.load(path)
    if not loaded.ok then return loaded end
    options = options or {}; options.document = loaded.data
    local created = Workflow.create(options)
    if created.ok then created.warnings = Result.merge_warnings(loaded.warnings, created.warnings) end
    return created
end
return Workflow
