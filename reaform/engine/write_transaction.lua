-- Compare-and-write all linked outputs, retain exact preimages, and compensate
-- in reverse order if any write or final revision guard fails.
local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Binding = require("reaform.core.midi_binding")
local Transaction = {}
local function invoke(host, method, ...)
    if type(host[method]) ~= "function" then return Data.fail("write.host_missing", "Host is missing " .. method) end
    local ok, result = pcall(host[method], ...)
    if not ok then return Data.fail("write.host_error", tostring(result)) end
    if type(result) ~= "table" or type(result.ok) ~= "boolean" then return Data.fail("write.invalid_receipt", "Host must return a Result from " .. method) end
    return result
end
function Transaction.prepare(host, requests)
    local writes, seen = {}, {}
    for _, request in ipairs(requests) do
        local checked = Binding.validate(request.binding)
        if not checked.ok then return checked end
        local binding = checked.data
        local key = binding.project_id .. "/" .. binding.item_id .. "/" .. binding.take_id
        if seen[key] then return Data.fail("write.duplicate_target", "Two outputs cannot own the same MIDI take in one transaction.") end
        seen[key] = true
        local captured = invoke(host, "read", binding)
        if not captured.ok then return captured end
        local valid = Binding.validate_snapshot(captured.data, binding)
        if not valid.ok then return valid end
        if request.expected and not Binding.equal(request.expected, captured.data) then
            return Data.fail("write.external_change", "Linked MIDI changed since its last captured revision.", { binding_id = binding.id })
        end
        local desired = Binding.desired(binding, captured.data, request.material)
        if not desired.ok then return desired end
        writes[#writes + 1] = { binding = binding, before = captured.data, after = desired.data }
    end
    return Result.ok(writes)
end
function Transaction.commit(host, writes, guard, finalize, label)
    local applied, before_after, final_result = {}, {}, nil
    local function allowed()
        local ok, permitted = pcall(guard)
        return ok and permitted == true
    end
    if not allowed() then return Data.fail("write.stale_work", "Composition or source changed before writing.") end
    if #writes > 0 then
        local begun = invoke(host, "begin_undo", label or "ReaForm composition update")
        if not begun.ok then return begun end
    end
    local failure
    for _, write in ipairs(writes) do
        if not allowed() then failure = Data.fail("write.stale_work", "Composition changed during writeback."); break end
        local now = invoke(host, "read", write.binding)
        if not now.ok or not Binding.equal(now.data, write.before) then
            failure = now.ok and Data.fail("write.external_change", "A linked target changed during writeback.") or now
            break
        end
        -- Include a failing write: the driver may have changed part of the item.
        applied[#applied + 1] = write
        local result = invoke(host, "write", write.binding, Data.copy(write.after), Data.copy(write.before))
        if not result.ok then failure = result; break end
        local verified = invoke(host, "read", write.binding)
        local valid = verified.ok and Binding.validate_snapshot(verified.data, write.binding)
        if not verified.ok or not valid.ok or not Binding.owned_equal(write.binding, verified.data, write.after) then
            failure = Data.fail("write.verification_failed", "MIDI write did not produce the declared owned result."); break
        end
        before_after[#before_after + 1] = { binding_id = write.binding.id, before = Data.copy(write.before), after = Data.copy(verified.data) }
    end
    if not failure and not allowed() then failure = Data.fail("write.stale_work", "Composition or source changed before final commit.") end
    if not failure then
        -- Keep the undo group open through persistence/finalization so failed
        -- writes and their compensation belong to the same host undo action.
        local ok, result = pcall(finalize, before_after)
        if not ok then failure = Data.fail("write.finalize_failed", tostring(result))
        elseif type(result) ~= "table" or not result.ok then failure = type(result) == "table" and result or Data.fail("write.finalize_failed", "Finalizer returned no Result")
        else final_result = result end
    end
    if failure then
        local recovery = {}
        for index = #applied, 1, -1 do
            local write = applied[index]
            local restored = invoke(host, "restore", write.binding, Data.copy(write.before))
            local verified = restored.ok and invoke(host, "read", write.binding) or restored
            if not restored.ok or not verified.ok or not Data.equal(verified.data, write.before) then
                local entry = Data.copy(write)
                local observed = invoke(host, "read", write.binding)
                entry.observed = observed.ok and Data.copy(observed.data) or nil
                recovery[#recovery + 1] = entry
            end
        end
        if #writes > 0 then invoke(host, "end_undo", false) end
        if #recovery > 0 then
            return Data.fail("write.recovery_required", "Some linked items could not be restored. Recovery snapshots are retained.",
                { cause = failure.errors, recovery = recovery })
        end
        return failure
    end
    local warnings = {}
    if #writes > 0 then
        local ended = invoke(host, "end_undo", true)
        if not ended.ok then
            -- The musical state and durable revision are already committed.
            -- Report undo integration separately; do not roll back a committed
            -- revision as though it had never happened.
            warnings[1] = { code = "write.undo_integration_failed", message = "Composition committed, but the host undo group could not be finalized.",
                metadata = { errors = ended.errors } }
        end
    end
    return Result.ok({ revision = final_result.data, writes = before_after }, warnings)
end
Transaction.invoke = invoke
return Transaction
