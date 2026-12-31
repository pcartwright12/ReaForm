local function get_script_directory()
    local source = debug.getinfo(1, "S").source
    if type(source) ~= "string" or source:sub(1, 1) ~= "@" then
        return "."
    end

    local script_path = source:sub(2)
    local normalized = script_path:gsub("\\", "/")
    local directory = normalized:match("^(.*)/[^/]+$")
    return directory or "."
end

local function get_repository_root(script_directory)
    local root = script_directory:gsub("/reaform/tests$", "")
    return root ~= "" and root or "."
end

local function prepend_package_path(base_directory)
    package.path = table.concat({
        base_directory .. "/?.lua",
        base_directory .. "/?/init.lua",
        "./?.lua",
        "./?/init.lua",
        package.path,
    }, ";")
end

prepend_package_path(get_repository_root(get_script_directory()))

local suites = {
    (require("reaform.tests.test_isolation")),
    (require("reaform.tests.test_studio")),
    (require("reaform.tests.test_network")),
    (require("reaform.tests.test_cards")),
    (require("reaform.tests.test_six_cards")),
    (require("reaform.tests.test_transformations")),
    (require("reaform.tests.test_transform_families")),
    (require("reaform.tests.test_transform_mechanisms")),
    (require("reaform.tests.test_material_spec")),
    (require("reaform.tests.test_parity")),
    (require("reaform.tests.test_parity_release")),
    (require("reaform.tests.test_planning_limits")),
    (require("reaform.tests.test_range_advice")),
    (require("reaform.tests.test_species_advice")),
    (require("reaform.tests.test_salzer_schachter")),
    (require("reaform.tests.test_advanced_studies")),
    (require("reaform.tests.test_historical")),
    (require("reaform.tests.test_whole")),
    (require("reaform.tests.test_whole_release")),
    (require("reaform.tests.test_spans")),
    (require("reaform.tests.test_readings")),
    (require("reaform.tests.test_pivots")),
    (require("reaform.tests.test_variations")),
    (require("reaform.tests.test_phrygian")),
    (require("reaform.tests.test_pair_options")),
    (require("reaform.tests.test_pair_search")),
    (require("reaform.tests.test_cycles")),
    (require("reaform.tests.test_regions")),
    (require("reaform.tests.test_inferred")),
    (require("reaform.tests.test_interaction")),
    (require("reaform.tests.test_edition_decisions")),
    (require("reaform.tests.test_textbook")),
    (require("reaform.tests.test_musicianship")),
    (require("reaform.tests.test_musical")),
    (require("reaform.tests.test_contracts")),
    (require("reaform.tests.test_behavior")),
    (require("reaform.tests.test_foundation")),
    (require("reaform.tests.test_gui")),
    (require("reaform.tests.test_pipeline")),
    (require("reaform.tests.test_responsive")),
    (require("reaform.tests.test_reaper_adapter")),
    (require("reaform.tests.test_composition_durability")),
    (require("reaform.tests.test_composition_scheduler")),
    (require("reaform.tests.test_action_workspace")),
    (require("reaform.tests.test_composition_ui")),
    (require("reaform.tests.test_composition_canvas")),
    (require("reaform.tests.test_graph_workbench")),
    (require("reaform.tests.test_node_audition")),
}

if arg and arg[1] == "--stackedit" then
    suites[#suites + 1] = require("reaform.tests.test_pipeline_stackedit")
end

local total_tests = 0
local failed = false

for _, suite in ipairs(suites) do
    local ok, result_or_error = pcall(suite.run)
    if not ok then
        failed = true
        io.write("[FAIL] suite crashed: " .. tostring(result_or_error) .. "\n")
    else
        total_tests = total_tests + (result_or_error.count or 0)
        io.write("[PASS] " .. tostring(result_or_error.name) .. " (" .. tostring(result_or_error.count) .. " tests)\n")
    end
end

if failed then
    io.write("\nTest run failed.\n")
    os.exit(1)
end

io.write("\nAll suites passed. Total tests: " .. tostring(total_tests) .. "\n")
os.exit(0)
