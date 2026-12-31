local Workflow = require("reaform.workflows.composition_workflow")
local Memory = require("reaform.tests.support.memory_host")
local Scheduler = require("reaform.engine.composition_scheduler")
local cases = {}
local function test(name, run) cases[#cases + 1] = { name = name, run = run } end
local function ok(result) assert(result.ok, result.errors and result.errors[1] and result.errors[1].message); return result.data end
local function fresh()
    local w = ok(Workflow.create({ host = Memory.create() })); ok(w.run())
    return w, Scheduler.create(w, { quiet_seconds = 0.1 })
end
local function edit(w, duration)
    local material = w.snapshot().sources.motif; material.duration = duration; material.events[3].duration = duration - 2
    return { kind = "source_edit", node_id = "motif", material = material }
end
test("rapid source edits coalesce before a separate commit tick", function()
    local w, scheduler = fresh(); local before = w.current_revision().id
    ok(scheduler.submit({ edit(w, 5) }, {}, 0))
    ok(scheduler.submit({ edit(w, 6) }, {}, 0.05))
    assert(not ok(scheduler.tick(0.1)).prepared and w.current_revision().id == before)
    assert(ok(scheduler.tick(0.2)).prepared and w.current_revision().id == before)
    ok(scheduler.tick(0.21)); assert(w.snapshot().outputs.orchestration.duration == 24 and scheduler.status().queued == 0)
end)
test("new edits supersede a prepared plan without publishing its outputs", function()
    local w, scheduler = fresh(); local before = w.current_revision().id
    ok(scheduler.submit({ edit(w, 5) }, {}, 0)); ok(scheduler.tick(0.2))
    ok(scheduler.submit({ edit(w, 7) }, {}, 0.21)); ok(scheduler.tick(0.22))
    assert(w.current_revision().id == before)
    ok(scheduler.tick(0.4)); ok(scheduler.tick(0.41))
    assert(w.snapshot().sources.motif.duration == 7 and #w.history() == 3)
end)
test("pause resume and cancellation do not discard committed history", function()
    local w, scheduler = fresh(); local before = w.current_revision().id
    ok(scheduler.submit({ edit(w, 6) }, {}, 0)); scheduler.pause(); ok(scheduler.tick(1))
    assert(w.current_revision().id == before)
    scheduler.resume(); ok(scheduler.tick(1.1)); scheduler.cancel(); ok(scheduler.tick(2))
    assert(w.current_revision().id == before and scheduler.status().queued == 0)
end)
test("failed work waits for explicit retry or a new request", function()
    local w, scheduler = fresh()
    ok(scheduler.submit({ { kind = "unknown" } }, {}, 0))
    assert(not scheduler.tick(1).ok and scheduler.status().blocked)
    assert(ok(scheduler.tick(2)).changed == false)
    scheduler.cancel(); ok(scheduler.submit({ edit(w, 6) }, {}, 2)); ok(scheduler.tick(3)); ok(scheduler.tick(4))
    assert(w.snapshot().sources.motif.duration == 6)
end)
test("monitoring is opt-in and never runs during a paused scheduler", function()
    local observed = 0
    local fake = { observe = function() observed = observed + 1; return { ok = true, data = { changed = false } } end }
    local scheduler = Scheduler.create(fake)
    ok(scheduler.tick(0)); assert(observed == 0)
    scheduler.set_monitor(true); ok(scheduler.tick(1)); assert(observed == 1)
    scheduler.pause(); ok(scheduler.tick(2)); assert(observed == 1)
end)
test("invalid submissions leave an existing queue intact", function()
    local w, scheduler = fresh()
    ok(scheduler.submit({ edit(w, 6) }, {}, 0))
    assert(not scheduler.submit({ edit(w, 8), 7 }, {}, 1).ok)
    assert(not scheduler.submit({ bad = true }, {}, 1).ok)
    assert(not scheduler.submit({}, {}, math.huge).ok)
    assert(scheduler.status().queued == 1)
    ok(scheduler.tick(2)); ok(scheduler.tick(3)); assert(w.snapshot().sources.motif.duration == 6)
end)
test("signature callback exceptions return a recoverable scheduler error", function()
    local scheduler = Scheduler.create({}, { signature = function() error("host gone") end })
    scheduler.set_monitor(true)
    local result = scheduler.tick(1)
    assert(not result.ok and result.errors[1].code == "scheduler.signature_failed" and scheduler.status().blocked)
end)
return { run = function()
    for _, case in ipairs(cases) do local success, err = pcall(case.run); assert(success, case.name .. ": " .. tostring(err)) end
    return { name = "test_composition_scheduler", count = #cases }
end }
