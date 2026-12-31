local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Material = require("reaform.core.material")
local Validation = require("reaform.utils.validation")
local Action = {}
local function fail(code, message, metadata) return Data.fail("action." .. code, message, metadata) end
function Action.validate(reference)
    local safe = Data.check(reference)
    if not safe.ok then return safe end
    if type(reference) ~= "table" or reference.section ~= "main" and reference.section ~= "midi"
        or reference.execution ~= "automatic" and reference.execution ~= "interactive"
        or reference.scope ~= "linked_midi" then return fail("invalid_reference", "Action needs its section, execution mode, and linked-MIDI capture scope.") end
    if type(reference.identifier) ~= "string" and (type(reference.identifier) ~= "number" or reference.identifier <= 0 or reference.identifier % 1 ~= 0)
        or reference.identifier == "" then return fail("invalid_identifier", "Action identifier must be a command number or named command.") end
    local selection = reference.selection or { mode = "all" }
    if type(selection) ~= "table" then return fail("invalid_selection", "Action selection must be an object.") end
    if selection.mode ~= "all" and selection.mode ~= "event_ids" then return fail("invalid_selection", "Use all input or explicit event identities.") end
    if selection.mode == "event_ids" then
        if not Validation.is_string_array(selection.ids) then return fail("invalid_selection", "Event targeting requires an array of event identities.") end
        local ids = {}; for _, id in ipairs(selection.ids) do if ids[id] then return fail("invalid_selection", "Action targets must be unique.") end; ids[id] = true end
    end
    if reference.parameters ~= nil and (type(reference.parameters) ~= "table" or next(reference.parameters) and Validation.is_array(reference.parameters)) then
        return fail("invalid_parameters", "Action parameters must be a named data object.")
    end
    if reference.completion ~= nil and reference.completion ~= "synchronous" and reference.completion ~= "external" then
        return fail("invalid_completion", "Completion must be synchronous or external.")
    end
    local result = Data.copy(reference); result.selection = Data.copy(selection)
    return Result.ok(result)
end
function Action.execute(reference, input, host, options)
    local checked = Action.validate(reference)
    if not checked.ok then return checked end
    reference, options = checked.data, options or {}
    local function rejected(code, message, metadata)
        metadata = metadata or {}; metadata.receipt = Data.copy(options.resume_receipt)
        return fail(code, message, metadata)
    end
    if reference.execution == "interactive" and not options.interactive then
        return fail("interaction_required", "This action waits for an explicit interactive run.", { reference = reference, receipt = Data.copy(options.resume_receipt) })
    end
    if not host or type(host.resolve_action) ~= "function" or type(host.run_isolated) ~= "function" then
        return fail("host_unavailable", "An isolated action execution host is required.")
    end
    local before = Material.validate(input)
    if not before.ok then return before end
    local ok, resolved = pcall(host.resolve_action, reference)
    if not ok or type(resolved) ~= "table" or not resolved.ok or type(resolved.data) ~= "table" then return rejected("missing_action", "Referenced action could not be resolved.") end
    if reference.expected_fingerprint and reference.expected_fingerprint ~= resolved.data.fingerprint then
        return rejected("dependency_changed", "Referenced action implementation has changed.", { expected = reference.expected_fingerprint, actual = resolved.data.fingerprint })
    end
    local selected = {}
    if reference.selection.mode == "event_ids" then
        local known = {}; for _, event in ipairs(input.events) do known[event.id] = true end
        for _, id in ipairs(reference.selection.ids) do
            if not known[id] then return rejected("missing_target", "An action's selected event no longer exists.", { event_id = id }) end
            selected[id] = true
        end
    end
    local working = Data.copy(input)
    for _, event in ipairs(working.events) do event.selected = reference.selection.mode == "all" or selected[event.id] == true end
    local executed_ok, executed = pcall(host.run_isolated, reference, working, Data.copy(options))
    if not executed_ok then return fail("execution_failed", "Action execution raised an error.", { reason = tostring(executed) }) end
    if type(executed) ~= "table" then return fail("invalid_result", "Action host returned no Result.") end
    if not executed.ok then return executed end
    local receipt = executed.data
    local safe = Data.check(receipt)
    if not safe.ok or type(receipt) ~= "table" then return fail("invalid_result", "Action result must contain persistent data.") end
    if receipt.pending then return fail("interaction_pending", "Action execution is awaiting completion; no output has been captured.",
        { ticket = receipt.ticket, receipt = Data.copy(receipt), resolved = Data.copy(resolved.data) }) end
    if type(receipt.material) ~= "table" then return fail("invalid_result", "Action result must contain persistent material and a capture receipt.") end
    if receipt.outside_scope and #receipt.outside_scope > 0 then return fail("scope_changed", "Action modified state outside its declared capture scope.", receipt) end
    local output = Material.reconcile(input, receipt.material, receipt.identity_map)
    if not output.ok then return output end
    output.data.id = input.id
    return Result.ok({ material = output.data, receipt = { reference = reference, resolved = Data.copy(resolved.data),
        input_fingerprint = Data.fingerprint(input), output_fingerprint = Data.fingerprint(output.data),
        diagnostics = output.warnings, host = Data.copy(receipt.metadata or {}) } }, output.warnings)
end
return Action
