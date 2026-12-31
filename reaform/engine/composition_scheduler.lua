-- Cooperative, revision-aware scheduling. No threads, sleeps, or host calls
-- occur during construction. Preparation and commit occupy separate ticks.
local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Validation = require("reaform.utils.validation")
local Scheduler = {}
function Scheduler.create(workflow, options)
    options = options or {}
    local queue, order, generation, pending, changed_at = {}, {}, 0, nil, 0
    local execution, monitor, paused, last_poll, blocked = {}, false, false, -math.huge, false
    local last_signature, errors = nil, nil
    local scheduler = {}
    function scheduler.submit(changes, settings, now)
        local safe = Data.check({ changes = changes, settings = settings or {} })
        if not safe.ok then return safe end
        if not Validation.is_array(changes) or type(settings or {}) ~= "table" then return Data.fail("scheduler.invalid_changes", "Queue changes as an array and settings as an object.") end
        if now ~= nil and (type(now) ~= "number" or now ~= now or math.abs(now) == math.huge) then return Data.fail("scheduler.invalid_clock", "A finite monotonic clock is required.") end
        for _, change in ipairs(changes) do
            if type(change) ~= "table" or type(change.kind) ~= "string" then return Data.fail("scheduler.invalid_changes", "Queued changes need a kind.") end
        end
        for index, change in ipairs(changes) do
            local key = change.kind .. "/" .. (change.node_id or change.binding_id or change.edge_id or tostring(index))
            if not queue[key] then order[#order + 1] = key end
            queue[key] = Data.copy(change)
        end
        for key, value in pairs(settings or {}) do execution[key] = Data.copy(value) end
        generation, changed_at, blocked, errors = generation + 1, now or 0, false, nil
        return Result.ok({ generation = generation, count = #order })
    end
    function scheduler.set_monitor(value) monitor = value == true; last_poll, last_signature, blocked = -math.huge, nil, false end
    function scheduler.pause() paused = true end
    function scheduler.resume() paused, blocked, errors, last_signature = false, false, nil, nil end
    function scheduler.cancel()
        if pending then workflow.discard(pending.plan) end
        queue, order, execution, pending, errors = {}, {}, {}, nil, nil
        generation, blocked = generation + 1, false
    end
    function scheduler.status()
        return { queued = #order, preparing = pending ~= nil, generation = generation, monitoring = monitor,
            paused = paused, blocked = blocked, errors = Data.copy(errors) }
    end
    function scheduler.tick(now)
        if type(now) ~= "number" or now ~= now or now == math.huge or now == -math.huge then
            return Data.fail("scheduler.invalid_clock", "A finite monotonic clock is required.")
        end
        if paused then return Result.ok({ changed = false, paused = true }) end
        if pending then
            if pending.generation ~= generation then workflow.discard(pending.plan); pending = nil
            else
                local plan = pending.plan; pending = nil
                local committed = workflow.commit(plan)
                if committed.ok then queue, order, execution, blocked, errors = {}, {}, {}, false, nil
                else blocked, errors = true, Data.copy(committed.errors) end
                return committed
            end
        end
        if not blocked and (#order > 0 or next(execution)) and now - changed_at >= (options.quiet_seconds or 0.15) then
            local changes = {}; for _, key in ipairs(order) do changes[#changes + 1] = Data.copy(queue[key]) end
            local prepared = workflow.prepare(changes, execution)
            if not prepared.ok then blocked, errors = true, Data.copy(prepared.errors); return prepared end
            pending = { plan = prepared.data, generation = generation }
            return Result.ok({ changed = false, prepared = true })
        end
        if monitor and #order == 0 and not pending and now - last_poll >= (options.poll_seconds or 0.2) then
            last_poll = now
            local success, signature = pcall(options.signature or function() return tostring(now) end)
            if not success then
                local failure = Data.fail("scheduler.signature_failed", tostring(signature))
                blocked, errors = true, Data.copy(failure.errors)
                return failure
            end
            if blocked and signature == last_signature then return Result.ok({ changed = false, blocked = true }) end
            if signature ~= last_signature or not blocked then
                last_signature = signature
                local observed = workflow.observe(now, options.observer_quiet_seconds or 0.2)
                if not observed.ok then blocked, errors = true, Data.copy(observed.errors) end
                return observed
            end
        end
        return Result.ok({ changed = false, pending = #order > 0 })
    end
    return scheduler
end
return Scheduler
