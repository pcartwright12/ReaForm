-- Opt-in integration against the real dependency with a simulated ReaImGui
-- host. This never opens or controls REAPER and makes no visual acceptance claim.
local Graph = require("reaper.pipeline_graph")
local Workflow = require("reaform.workflows.pipeline_workflow")
local suite = {}

function suite.run()
    local previous_host, previous_path = rawget(_G, "reaper"), package.path
    local ok, err = pcall(function()
        local x, y, mouse_x, mouse_y, mouse_click = 0, 0, -100, -100, false
        local last, disabled, pushes, clips = nil, false, 0, 0
        local noop = function() end
        local host = {
            ImGui_GetCursorScreenPos = function() return x, y end,
            ImGui_SetCursorScreenPos = function(_, nx, ny) x, y = nx, ny end,
            ImGui_GetContentRegionAvail = function() return 1100, 900 end,
            ImGui_GetMousePos = function() return mouse_x, mouse_y end,
            ImGui_GetWindowDrawList = function() return {} end,
            ImGui_GetFont = function() return nil end,
            ImGui_GetFontSize = function() return 16 end,
            ImGui_CalcTextSize = function(_, text) return #text * 8, 18 end,
            ImGui_PushID = function() pushes = pushes + 1 end,
            ImGui_PopID = function() pushes = pushes - 1 end,
            ImGui_PushClipRect = function() clips = clips + 1 end,
            ImGui_PopClipRect = function() clips = clips - 1 end,
            ImGui_PushFont = noop, ImGui_PopFont = noop,
            ImGui_BeginDisabled = function(_, value) disabled = value end,
            ImGui_EndDisabled = function() disabled = false end,
            ImGui_InvisibleButton = function(_, id, w, h)
                last = { id = id, hovered = not disabled and mouse_x >= x and mouse_y >= y
                    and mouse_x < x + w and mouse_y < y + h }
                return last.hovered and mouse_click
            end,
            ImGui_IsItemHovered = function() return last and last.hovered or false end,
            ImGui_IsItemClicked = function(_, button) return last and last.hovered and mouse_click and (button or 0) == 0 or false end,
            ImGui_IsItemActive = function() return false end,
            ImGui_Dummy = noop,
        }
        setmetatable(host, { __index = function(_, name)
            if name:match("^ImGui_DrawList_") then return noop end
            if name:match("^ImGui_Col_") or name:match("^ImGui_StyleVar_") or name:find("Flags_") then
                return function() return 1 end
            end
        end })
        _G.reaper = host
        local loaded = Graph.load({ stackedit_root = arg and arg[2] })
        assert(loaded.ok, loaded.errors[1] and loaded.errors[1].message)
        local w = assert(Workflow.create({ reset_state = true }).data)
        assert(w.run_all().ok)
        local state, ctx = w.get_snapshot().data, {}
        local function draw()
            x, y = 0, 0
            local selected, result = Graph.draw(ctx, state, loaded.data, 1100, 230)
            assert(#result.diagnostics == 0, table.concat(result.diagnostics, "; "))
            assert(pushes == 0 and clips == 0, "dependency leaked native scopes")
            return selected, result
        end
        draw()
        local _, rendered = draw()
        assert(rendered.render_mode == "native", "expected committed native flowchart geometry")
        assert(#rendered.snapshot.nodes == 3 and #rendered.snapshot.edges == 2)
        local node = rendered.snapshot.by_id.transform
        mouse_x, mouse_y, mouse_click = node.x, node.y, true
        assert(draw() == "transform", "real flowchart hit targets must select the stage")
        local source = loaded.data.GetDiagramSource(ctx)
        assert(source:find("generate", 1, true) and source:find("evaluate", 1, true))
        local composition = assert(require("reaform.workflows.composition_workflow").create({ host = require("reaform.hosts.memory_host").create() }).data)
        assert(composition.run().ok)
        local presenter = require("reaform.workflows.composition_presenter").create(composition)
        assert(presenter.add_stage("relation", "development", "Alternative", "motif").ok)
        local vm = presenter.view_model()
        mouse_click, mouse_x, mouse_y = false, -100, -100
        for _, snapshot in ipairs({ vm.guide, vm.flow }) do
            local result
            for _ = 1, 2 do
                x, y = 0, 0
                _, result = Graph.draw(ctx, snapshot, loaded.data, 1100, 230)
            end
            assert(#result.diagnostics == 0 and result.render_mode == "native")
            assert(#result.snapshot.nodes == #snapshot.stages and #result.snapshot.edges == #snapshot.edges)
            assert(pushes == 0 and clips == 0)
        end
        local connections = loaded.data.GetDiagramSource(ctx)
        assert(connections:find("Alternative", 1, true) and connections:find("auto", 1, true))
        local example = require("examples.palette_canvas").create()
        local canvas = require("reaform.core.composition_canvas")
        for _, detailed in ipairs({ false, true }) do
            local snapshot = canvas.diagram(example, example.sketchbook.flow_id, detailed)
            local result
            for _ = 1, 2 do
                x, y = 0, 0
                _, result = Graph.draw(ctx, snapshot, loaded.data, 1100, 500)
            end
            assert(#result.diagnostics == 0 and result.render_mode == "native")
            assert(#result.snapshot.nodes == #snapshot.stages and #result.snapshot.edges == #snapshot.edges)
            assert(pushes == 0 and clips == 0)
        end
    end)
    _G.reaper, package.path = previous_host, previous_path
    assert(ok, err)
    return { name = "test_pipeline_stackedit (real library; simulated host)", count = 2 }
end

return suite
