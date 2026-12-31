-- Offline acceptance walkthrough. Uses memory hosts only; never loads REAPER.
local source = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/")
local directory = source:match("^(.*)/[^/]+$") or "examples"
local root = directory == "examples" and "." or directory:gsub("/examples$", "")
package.path = root .. "/?.lua;" .. root .. "/?/init.lua;" .. package.path
local Workflow = require("reaform.workflows.composition_workflow")
local Memory = require("reaform.hosts.memory_host")
local Data = require("reaform.utils.data")
local function checked(result)
    assert(result.ok, result.errors[1] and result.errors[1].message)
    return result.data
end
local host = Memory.create()
local workflow = checked(Workflow.create({ host = host }))
checked(workflow.run())
local source_link = Memory.binding("source", "motif", "source")
local output_link = Memory.binding("output", "orchestration", "output")
host.add_item(source_link, workflow.snapshot().outputs.motif)
host.add_item(output_link, workflow.snapshot().outputs.orchestration)
checked(workflow.apply({ { kind = "bind", binding = source_link }, { kind = "bind", binding = output_link } }))
local original = workflow.head_id()
checked(workflow.branch("original", original))
print("Initial motif: 4 beats; orchestration: " .. workflow.snapshot().outputs.orchestration.duration .. " beats")

-- Simulate independent edits in two linked MIDI items, then observe once.
local authored = workflow.snapshot().outputs.orchestration
authored.events[1].articulation = "staccato"
host.external_edit(output_link, authored)
local longer = workflow.snapshot().sources.motif
longer.duration, longer.events[3].duration = 6, 4
host.external_edit(source_link, longer)
checked(workflow.observe(0, 0))
local changed = workflow.head_id()
assert(workflow.snapshot().outputs.orchestration.duration == 24)
assert(workflow.snapshot().outputs.orchestration.events[1].articulation == "staccato")
print("Captured independent edits: motif 6 beats; orchestration 24 beats; staccato retained")

-- Inject a partial write to demonstrate compensation without advancing history.
local before = checked(host.read(output_link))
host.failures.write_at = host.write_count + 1
local next_material = workflow.snapshot().sources.motif
next_material.duration, next_material.events[3].duration = 8, 6
local failed = workflow.apply({ { kind = "source_edit", node_id = "motif", material = next_material } })
assert(not failed.ok and workflow.head_id() == changed and Data.equal(before, checked(host.read(output_link))))
host.failures.write_at = nil
print("Injected partial write: rolled back; current revision and authored output preserved")

checked(workflow.restore(original))
assert(workflow.snapshot().outputs.orchestration.duration == 16 and workflow.get_revision(changed).ok)
checked(workflow.branch("developed", changed))
checked(workflow.checkout("developed"))
assert(workflow.snapshot().outputs.orchestration.duration == 24)
local path = arg[1] or root .. "/composition_state_demo.json"
checked(workflow.save(path))
local reopened = checked(Workflow.load(path, { host = host }))
assert(Data.equal(reopened.export(), workflow.export()))
print("Restore, branch, and reload verified; revisions: " .. #reopened.revision_headers())
print("Saved reviewable offline document: " .. path)
