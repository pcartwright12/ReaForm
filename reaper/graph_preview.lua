-- Review the new workbench in an isolated offline document. No project links,
-- native musical actions, automatic saves, or session-document replacement.
local source = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/")
local root = source:match("^(.*)/reaper/[^/]+$") or "."
package.path = root .. "/?.lua;" .. root .. "/?/init.lua;" .. package.path
require("reaper.composition_main").run({ example = "graph", load = false, autosave = false,
    path = root .. "/output/graph_preview.json", width = 1480, height = 900, force_size = true,
    window_position = { 80, 60 } })
