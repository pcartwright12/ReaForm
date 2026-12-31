-- Adapter only: ReaForm owns stage configuration, execution, and persistence.
local Result = require("reaform.utils.result")
local Graph = {}
local source = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/")
local directory = source:match("^(.*)/[^/]+$") or "reaper"
Graph.default_stackedit_root = directory .. "/../../stackedit_reaimgui"

function Graph.load(options)
    options = options or {}
    local root = options.stackedit_root or os.getenv("REAFORM_STACKEDIT_ROOT") or Graph.default_stackedit_root
    local old_path = package.path
    package.path = root .. "/lua/?.lua;" .. root .. "/lua/?/init.lua;" .. old_path
    local ok, module = pcall(require, "mermaid_reaimgui")
    if not ok then
        package.path = old_path
        return Result.fail({ { code = "pipeline.missing_stackedit", severity = "error",
            message = "Could not load stackedit_reaimgui at " .. root .. ". Set REAFORM_STACKEDIT_ROOT or pass stackedit_root.",
            metadata = { reason = tostring(module) } } })
    end
    for _, name in ipairs({ "BeginFlowchart", "FlowchartNode", "FlowchartEdge", "EndFlowchart",
        "Direction_LeftToRight", "GetDiagramResult" }) do
        if type(module[name]) ~= "function" then
            package.path = old_path
            return Result.fail({ { code = "pipeline.incompatible_stackedit", severity = "error",
                message = "stackedit_reaimgui is missing the positional flowchart API: " .. name } })
        end
    end
    return Result.ok(module)
end

function Graph.draw(ctx, snapshot, mermaid, width, height)
    local selected
    if mermaid.BeginFlowchart(ctx, snapshot.title .. "###" .. snapshot.id,
        mermaid.Direction_LeftToRight(), width or 0, height or 200) then
        for _, stage in ipairs(snapshot.stages) do
            local title = stage.label or stage.kind:sub(1, 1):upper() .. stage.kind:sub(2)
            local label = (snapshot.selected_stage_id == stage.id and "> " or "")
                .. title .. "\n" .. stage.status
            if mermaid.FlowchartNode(ctx, stage.id, label) then selected = stage.id end
        end
        for _, edge in ipairs(snapshot.edges) do
            mermaid.FlowchartEdge(ctx, edge.id, edge.from, edge.to, edge.label or edge.mode or "material")
        end
        mermaid.EndFlowchart(ctx)
    end
    return selected, mermaid.GetDiagramResult(ctx) or { diagnostics = {} }
end

return Graph
