local Gui = require("reaper.composition_main")
local Audio = require("reaform.engine.audition_audio")
local Fake = require("reaform.tests.support.composition_ui_fake")
local Player = require("reaper.node_audition")
local Material = require("reaform.core.material")
local directory = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
local cases = {}
local function test(name, fn) cases[#cases + 1] = { name = name, run = fn } end

local function host()
    local api = { stopped = 0, clock = 0, advance = 0 }
    function api.time_precise() api.clock = api.clock + api.advance; return api.clock end
    function api.Master_GetTempo() return 120 end
    function api.PCM_Source_CreateFromFile(path)
        local file = assert(io.open(path, "rb"))
        api.bytes = file:read("a")
        file:close()
        return { path = path }
    end
    function api.PCM_Source_Destroy(source) source.closed = true end
    function api.CF_CreatePreview(source) api.handle = { source = source }; return api.handle end
    function api.CF_Preview_SetValue(handle, key, value) handle[key] = value; return true end
    function api.CF_Preview_Play(handle) handle.playing = true; return true end
    function api.CF_Preview_Stop(handle) handle.playing = false; api.stopped = api.stopped + 1 end
    function api.CF_Preview_GetValue(handle) return handle.playing, .125 end
    return api
end
local function removed(path)
    local file = io.open(path, "rb")
    if file then file:close(); error("Temporary preview still exists") end
end
local function render(app, options)
    local api, state, graph = Fake.create(options)
    app.api, app.ctx, app.mermaid = api, {}, graph
    Gui.render_frame(app)
    state.assert_balanced()
end

test("full length WAV preserves initial rests, mute flags, and sounding samples", function()
    local api = host()
    local player = Player.create(api, { directory = directory })
    local material = Material.demo()
    material.duration = 10
    material.events[1].flags = 2
    assert(player.start("test", "Test", material, false, "a").ok)
    player.tick()
    local path = player.active.path
    assert(api.handle.playing and api.handle.B_LOOP == 0 and api.handle.source.closed)
    assert(api.bytes:sub(1,4) == "RIFF" and #api.bytes == 44 + 32000 * 2 * 5)
    assert(api.bytes:sub(45, 32044) == string.rep("\0",32000))
    assert(api.bytes:sub(32045,64044):find("[^%z]"))
    api.handle.playing = false
    player.tick()
    assert(not player.active)
    removed(path)
end)

test("paired raw MIDI, muted takes, silence and missing SWS", function()
    local m = { duration = 4, events = {
        { kind = "midi", start = .5, message_hex = "924164" },
        { kind = "midi", start = 1, message_hex = "824100" }
    } }
    local plan = assert(Audio.plan(m, 60))
    assert(plan.voices[1].first == 16000 and plan.voices[1].last == 32000)
    m.events[1].flags = 2
    assert(not Audio.plan(m, 60))
    m.events = {}
    assert(not Audio.plan(m, 120))
    assert(not Player.create({}).start("t", "T", Material.demo()).ok)
end)

test("cancel pending render and recover from a preview API failure", function()
    local api = host()
    local player = Player.create(api, { directory = directory })
    api.advance = 1
    assert(player.start("t","T",Material.demo(),true,"a").ok)
    local path = player.active.path
    player.tick()
    assert(player.active.job and not api.handle)
    player.stop()
    removed(path)
    api.advance = 0
    api.CF_Preview_Play = function() return false end
    assert(player.start("t","T",Material.demo(),true,"a").ok)
    path = player.active.path
    assert(not player.tick().ok and not player.active and api.handle.source.closed)
    removed(path)
end)

test("card and inspector auditions follow changed loop output without project bindings", function()
    local api = host()
    local app = assert(Gui.create_app({ api = api, load = false, autosave = false, example = "graph",
        audition = { directory = directory } }).data)
    local head = app.workflow.head_id()
    render(app)
    local r = app.graph_ui.last_geometry.augment
    render(app, { hover = true, mouse_click = 0, mouse_x = r.x + r.w - 26, mouse_y = r.y + 12 })
    render(app)
    assert(api.handle.B_LOOP == 1 and app.player.active.id == "augment")
    assert(app.workflow.head_id() == head and #app.workflow.snapshot().bindings == 0)
    local first = app.player.active.path
    local source = app.workflow.snapshot().sources.motif
    source.events[1].pitch = 77
    assert(app.presenter.dispatch({ { kind = "source_edit", node_id = "motif", material = source } }).ok)
    render(app)
    removed(first)
    assert(api.stopped == 1 and app.player.active.material.events[1].pitch == 77)
    local loop = app.player.active.path
    app.presenter.select_node("phrase")
    render(app, { click = "Play##audition" })
    render(app)
    removed(loop)
    assert(api.stopped == 2 and api.handle.B_LOOP == 0 and app.player.active.id == "phrase")
    local last = app.player.active.path
    render(app, { click = "Stop Preview##global" })
    assert(not app.player.active and api.stopped == 3)
    removed(last)
    app.player.close()
end)
return { run = function()
    for _, case in ipairs(cases) do
        local success, err = pcall(case.run)
        assert(success, case.name .. ": " .. tostring(err))
    end
    return { name = "test_node_audition", count = #cases }
end }
