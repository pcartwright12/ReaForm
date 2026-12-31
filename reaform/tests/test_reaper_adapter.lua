local Data = require("reaform.utils.data")
local Material = require("reaform.core.material")
local Midi = require("reaform.core.midi_snapshot")
local Binding = require("reaform.core.midi_binding")
local Native = require("reaper.midi_host")
local Fake = require("reaform.tests.support.reaper_api_fake")
local Result = require("reaform.utils.result")
local cases = {}
local function test(name, fn) cases[#cases + 1] = { name = name, run = fn } end
local function ok(result) assert(result.ok, result.errors[1] and result.errors[1].message); return result.data end
local function fresh()
    local api = Fake.create()
    local host = ok(Native.create(api))
    local binding = ok(host.binding_from_selected("motif", "output", { contents = true, duration = true, position = true, track = true }))
    return api, host, binding
end
test("failed creation cleans up only provisional items and tracks", function()
    local api,host=fresh()
    local p=api.current
    api.fixture.track.selected=true
    for _,target in ipairs({"selected","new"}) do
        local result=host.create_output("out",4,target,function() return Data.fail("rejected","Rejected") end)
        assert(not result.ok and result.errors[1].code=="rejected")
        assert(#p.items==1 and p.items[1]==api.fixture.item and #p.tracks==1 and api.undo_depth==0)
    end
    api.CreateNewMIDIItemInProj=function() return nil end
    assert(not host.create_output("out",4,"new",error).ok and #p.tracks==1 and api.undo_depth==0)
end)
test("ambiguous track selection or empty duration creates nothing",function()
    local api,host=fresh()
    api.fixture.track.selected=true
    api.new_track(api.current,"second").selected=true
    assert(not host.create_output("out",4,"selected",error).ok)
    assert(not host.create_output("out",0,"new",error).ok)
    assert(#api.current.items==1 and #api.current.tracks==2)
end)
test("write verification tolerates beat conversion roundoff without masking stale edits",function()
    local _,host,binding=fresh()
    local desired=ok(host.read(binding))
    local actual=Data.copy(desired)
    actual.length_beats=4.0000000000000009
    actual.midi_hex=actual.midi_hex.."000000000003000000b07b00"
    assert(Binding.owned_equal(binding,actual,desired))
    actual.midi_hex=desired.midi_hex
    assert(not Binding.equal(actual,desired))
    actual.length_beats=4+1/960
    assert(not Binding.owned_equal(binding,actual,desired))
end)
test("adapter construction is inert", function()
    local api = Fake.create()
    assert(Native.create(api).ok and #api.calls == 0)
    assert(not Native.create(nil).ok)
end)
test("explicit selected link records stable project item take identities", function()
    local api, host, binding = fresh()
    assert(binding.project_id == "main-project" and binding.item_id == "item-main" and binding.take_id == "take-main")
    local captured = ok(host.read(binding))
    assert(captured.length_beats == 4 and captured.ticks_per_beat == 960 and captured.take_properties.D_PLAYRATE == 1)
    assert(ok(Midi.from_hex(captured.midi_hex)) == api.fixture.take.midi)
end)
test("identity resolution never falls back to the active project", function()
    local api, host, binding = fresh()
    api.current = api.new_project("unrelated-project")
    assert(ok(host.read(binding)).item_id == "item-main")
    api.fixture.project.items = {}
    assert(not host.read(binding).ok)
end)
test("duplicate project identities require reconciliation", function()
    local api, host, binding = fresh()
    api.new_project("main-project")
    local result = host.read(binding)
    assert(not result.ok and result.errors[1].code == "reaper_host.ambiguous_project")
end)
test("source offsets normalize musical timing and survive MIDI rendering", function()
    local api, host, binding = fresh()
    api.fixture.take.origin = 120
    api.fixture.take.midi = string.pack("<i4Bs4", 120, 0, string.char(0x90, 60, 90))
    local captured = ok(host.read(binding))
    local material = ok(Midi.material(captured, "motif"))
    assert(material.events[1].start == 0)
    assert(ok(Midi.render(material, captured.ticks_per_beat, captured.origin_ppq)) == captured.midi_hex)
end)
test("native writes are journal-scoped and honor binding ownership", function()
    local api, host, binding = fresh()
    local before = ok(host.read(binding))
    local material = Material.demo(); material.duration = 6; material.events[3].duration = 4
    local desired = ok(Binding.desired(binding, before, material))
    assert(not host.write(binding, desired, before).ok)
    ok(host.begin_undo("test")); ok(host.write(binding, desired, before)); ok(host.end_undo(true))
    assert(ok(host.read(binding)).length_beats == 6 and api.undo_depth == 0)
    local readonly = Data.copy(binding); readonly.ownership.duration = false
    local current = ok(host.read(binding)); desired = Data.copy(current); desired.length_beats = 12
    ok(host.begin_undo("test")); assert(not host.write(readonly, desired, current).ok); ok(host.end_undo(false))
end)
test("pre-write external changes block replacement", function()
    local api, host, binding = fresh()
    local before = ok(host.read(binding)); local desired = Data.copy(before); desired.length_beats = 6
    api.fixture.item.length = 5
    ok(host.begin_undo("test")); assert(not host.write(binding, desired, before).ok); ok(host.end_undo(false))
    assert(api.fixture.item.length == 5)
end)
test("exact recovery restores raw events and geometry", function()
    local api, host, binding = fresh()
    local before = ok(host.read(binding))
    api.fixture.item.position, api.fixture.item.length, api.fixture.take.midi = 4, 9, ""
    ok(host.restore(binding, before))
    assert(Data.equal(ok(host.read(binding)), before) and api.undo_depth == 0)
end)
test("looped and shared pooled sources require independent write targets", function()
    local api, host, binding = fresh()
    api.fixture.item.loop = 1
    assert(not host.binding_from_selected("motif", "source").ok)
    local before = ok(host.read(binding)); ok(host.begin_undo("test"))
    assert(not host.write(binding, before, before).ok); ok(host.end_undo(false))
    api.fixture.item.loop = 0; api.fixture.item.chunk = "<ITEM\nPOOLEDEVTS {pool}\n>"
    local other = api.new_item(api.fixture.project, api.fixture.track, "other", "take-other", Material.demo())
    other.chunk = "<ITEM\nPOOLEDEVTS {pool}\n>"
    before = ok(host.read(binding)); ok(host.begin_undo("test"))
    assert(not host.write(binding, before, before).ok); ok(host.end_undo(false))
end)
test("selection-only MIDI changes do not create musical differences", function()
    local api, host, binding = fresh()
    local before = ok(host.read(binding)); local events = ok(Midi.decode(before.midi_hex))
    for _, event in ipairs(events) do event.flags = event.flags | 1 end
    api.fixture.take.midi = ok(Midi.from_hex(ok(Midi.encode(events, true))))
    api.fixture.item.chunk = "<ITEM\nSELECTION changed\n>"
    assert(Binding.equal(before, ok(host.read(binding))))
end)
test("native and named actions resolve to fingerprinted references", function()
    local _, host = fresh()
    assert(ok(host.resolve_action({ identifier = "_EXAMPLE", section = "midi" })).command_id == 12345)
    assert(ok(host.resolve_action({ identifier = 42, section = "main" })).fingerprint)
    assert(not host.resolve_action({ identifier = "_missing", section = "main" }).ok)
end)
test("no workspace means no action is dispatched", function()
    local api, host = fresh()
    local result = host.run_isolated({ identifier = 42, section = "main" }, Material.demo(), {})
    assert(not result.ok and api.command_calls == 0)
end)
test("workspace cannot dispatch against the user's current project", function()
    local api, host = fresh()
    local original = api.current
    host.set_workspace({ run = function(_, material, _, dispatch)
        dispatch({ isolated = true, project = original })
        return Result.ok({ completed = true, material = material })
    end })
    assert(not host.run_isolated({ identifier = 42, section = "main" }, Material.demo(), {}).ok)
    assert(api.command_calls == 0 and api.current == original)
end)
test("isolated MIDI dispatch validates editor target and restores project context", function()
    local api, host = fresh()
    local original = api.current
    local project = api.new_project("workspace"); local track = api.new_track(project, "work-track")
    local _, take = api.new_item(project, track, "work-item", "work-take", Material.demo())
    host.set_workspace({ run = function(_, material, _, dispatch)
        api.current = project
        ok(dispatch({ isolated = true, project = project, editor = { take = take }, take = take }))
        return Result.ok({ completed = true, material = material })
    end })
    assert(host.run_isolated({ identifier = 42, section = "midi" }, Material.demo(), {}).ok)
    assert(api.command_calls == 1 and api.current == original)
end)
test("workspace exceptions and incomplete captures cannot publish output", function()
    local api, host = fresh(); local original = api.current
    host.set_workspace({ run = function() api.current = api.new_project("temporary"); error("capture failed") end })
    assert(not host.run_isolated({ identifier = 42, section = "main" }, Material.demo(), {}).ok and api.current == original)
    host.set_workspace({ run = function(_, material) return Result.ok({ completed = true, material = material }) end })
    assert(not host.run_isolated({ identifier = 42, section = "main" }, Material.demo(), {}).ok and api.command_calls == 0)
end)
test("listening targets the linked project and stops only its own transport", function()
    local api, host, binding = fresh()
    local linked = api.fixture.project
    api.fixture.item.position = 5
    local other = api.new_project("other"); api.current = other
    ok(host.listen(binding))
    assert(linked.play_state == 1 and linked.cursor == 5 and api.current == other and not other.play_state)
    ok(host.stop_listening()); assert(linked.play_state == 0)
    other.play_state = 1; ok(host.stop_listening()); assert(other.play_state == 1)
end)
test("listening refuses active transport and inactive or missing linked takes", function()
    local api, host, binding = fresh()
    api.fixture.project.play_state = 5
    assert(not host.listen(binding).ok and api.fixture.project.play_state == 5)
    api.fixture.project.play_state = 0
    local original = api.GetActiveTake; api.GetActiveTake = function() return {} end
    assert(not host.listen(binding).ok)
    api.GetActiveTake = original; api.fixture.project.items = {}
    assert(not host.listen(binding).ok)
end)
test("closing a listening project never stops another project or a recording", function()
    local api, host, binding = fresh(); ok(host.listen(binding))
    api.fixture.project.play_state = 5
    ok(host.stop_listening()); assert(api.fixture.project.play_state == 5)
    api.fixture.project.play_state = 0; ok(host.listen(binding))
    api.projects = {}; local other = api.new_project("other"); api.current = other; other.play_state = 1
    ok(host.stop_listening()); assert(other.play_state == 1)
end)
test("another listening pass cannot leave the first project's transport running", function()
    local api, host, binding = fresh(); ok(host.listen(binding))
    local other = api.new_project("other"); local track = api.new_track(other, "track-other")
    local item = api.new_item(other, track, "item-other", "take-other", Material.demo())
    api.current = other; item.selected = true
    local second = ok(host.binding_from_selected("other", "source"))
    assert(not host.listen(second).ok and api.fixture.project.play_state == 1 and not other.play_state)
    ok(host.stop_listening()); ok(host.listen(second)); ok(host.stop_listening())
    assert(other.play_state == 0 and api.fixture.project.play_state == 0)
end)
return { run = function()
    for _, case in ipairs(cases) do local success, err = pcall(case.run); assert(success, case.name .. ": " .. tostring(err)) end
    return { name = "test_reaper_adapter (simulated API only)", count = #cases }
end }
