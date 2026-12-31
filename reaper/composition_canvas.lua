-- Palette and musical row editor. Rendering never captures or writes MIDI;
-- every authored change is queued through the composition presenter.
local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Graph = require("reaform.core.composition_graph")
local Canvas = require("reaform.core.composition_canvas")
local Diagram = require("reaper.pipeline_graph")
local Persistence = require("reaform.core.persistence")
local Settings = require("reaform.core.transformation_settings")
local Ui = {}
local category_labels = { phrases = "Phrases", harmony = "Harmony", rhythm = "Rhythm", sections = "Sections" }
local function find(values, id) for _, value in ipairs(values or {}) do if value.id == id then return value end end end
local function text(app, value) app.api.ImGui_TextWrapped(app.ctx, value) end
local function input(app, key, label, value)
    local current = app.drafts[key]; if current == nil then current = tostring(value or "") end
    local changed, updated = app.api.ImGui_InputText(app.ctx, label .. "##" .. key, current)
    app.drafts[key] = updated; return updated, changed and updated ~= current
end
local function number(app, key, label, value, integer)
    local current = app.drafts[key]; if current == nil then current = value or 0 end
    local fn = integer and app.api.ImGui_InputInt or app.api.ImGui_InputDouble
    app.api.ImGui_SetNextItemWidth(app.ctx, 90)
    local changed, updated = fn(app.ctx, label .. "##" .. key, current)
    app.drafts[key] = updated; return updated, changed and updated ~= current
end
local function check(app, key, label, value)
    local current = app.drafts[key]; if current == nil then current = value == true end
    local changed, updated = app.api.ImGui_Checkbox(app.ctx, label .. "##" .. key, current)
    app.drafts[key] = updated; return updated, changed and updated ~= current
end
local function choose(app, label, selected, items)
    if not find(items, selected) then selected = items[1] and items[1].id end
    local api, ctx, current = app.api, app.ctx, find(items, selected)
    if api.ImGui_BeginCombo(ctx, label, current and (current.label or current.id) or "Choose") then
        for _, item in ipairs(items) do if api.ImGui_Selectable(ctx, (item.label or item.id) .. "##" .. label .. "/" .. item.id, item.id == selected) then selected = item.id end end
        api.ImGui_EndCombo(ctx)
    end
    return selected
end
local function child(app, id, width, height, draw, horizontal)
    local flags = horizontal and app.api.ImGui_WindowFlags_HorizontalScrollbar() or 0
    if app.api.ImGui_BeginChild(app.ctx, id, width, height, 0, flags) then draw(); app.api.ImGui_EndChild(app.ctx) end
end
local function command(app, change)
    change = Data.copy(change)
    app.enqueue(function()
        local result = app.presenter.canvas(change)
        if result.ok then
            local selection = result.data.canvas_selection
            if selection.page_id then app.canvas_ui.page_id, app.canvas_ui.request_page = selection.page_id, selection.page_id end
            if selection.palette_id then app.canvas_ui.palette_id, app.canvas_ui.request_palette = selection.palette_id, selection.palette_id end
            app.canvas_ui.form = nil
        end
        return result
    end)
end
local function select_node(app, id, vm, row_hint)
    app.presenter.select_node(id)
    local location = Canvas.location(vm.sketchbook, vm.graph, id, row_hint) or Canvas.location(vm.sketchbook, vm.graph, id)
    if location then
        if location.page_id then app.canvas_ui.page_id, app.canvas_ui.request_page = location.page_id, location.page_id end
        if location.page_id and app.canvas_ui.filter ~= "all" then app.canvas_ui.filter = find(vm.sketchbook.pages, location.page_id).category end
        app.canvas_ui.row_id = location.row_id
    end
end
function Ui.ensure(app, vm)
    app.canvas_ui = app.canvas_ui or { surface = "Graph", filter = "all", zoom = 28 }
    local ui = app.canvas_ui
    if not find(vm.sketchbook.palettes, ui.palette_id) then ui.palette_id = vm.sketchbook.palettes[1].id end
    if not find(vm.sketchbook.pages, ui.page_id) then ui.page_id = vm.sketchbook.pages[1] and vm.sketchbook.pages[1].id end
    return ui
end
local function tab_flags(app, key, id)
    if app.canvas_ui[key] == id then app.canvas_ui[key] = nil; return app.api.ImGui_TabItemFlags_SetSelected() end
    return 0
end
local function drag_source(app, payload_type, id)
    if app.api.ImGui_BeginDragDropSource(app.ctx) then
        app.api.ImGui_SetDragDropPayload(app.ctx, payload_type, id)
        text(app, "Use this material")
        app.api.ImGui_EndDragDropSource(app.ctx)
    end
end
local function drop_target(app, vm, row_id, index)
    local api, ctx = app.api, app.ctx
    if api.ImGui_BeginDragDropTarget(ctx) then
        local accepted, material = api.ImGui_AcceptDragDropPayload(ctx, "REAFORM_MATERIAL")
        if accepted then command(app, { kind = "place", source_id = material, row_id = row_id, index = index }) end
        local moved, clip = api.ImGui_AcceptDragDropPayload(ctx, "REAFORM_CLIP")
        if moved then
            local decoded = Persistence.decode_value(clip)
            if decoded.ok and type(decoded.data) == "table" then
                command(app, { kind = "move", clip_id = decoded.data.clip_id, from_row_id = decoded.data.row_id, row_id = row_id, index = index })
            end
        end
        api.ImGui_EndDragDropTarget(ctx)
    end
end
local function draw_form(app, vm)
    local ui, api, ctx = app.canvas_ui, app.api, app.ctx
    local form = ui.form; if not form then return end
    api.ImGui_Separator(ctx)
    if form.kind == "material" then
        local name = input(app, "new_material_name", "Material name", "New motif")
        if api.ImGui_Button(ctx, "Create Sketch") then command(app, { kind = "add_source", label = name, palette_id = ui.palette_id }) end
        api.ImGui_SameLine(ctx)
        api.ImGui_BeginDisabled(ctx, app.mode ~= "reaper")
        if api.ImGui_Button(ctx, "Capture Selected MIDI") then
            local palette_id = ui.palette_id
            app.enqueue(function()
                local binding = app.host.binding_from_selected("pending_material", "source")
                if not binding.ok then return binding end
                local result = app.presenter.canvas({ kind = "add_source", label = name, palette_id = palette_id, binding = binding.data })
                if result.ok then ui.form = nil; ui.material_id = app.presenter.selected_node_id end
                return result
            end)
        end
        api.ImGui_EndDisabled(ctx)
        if vm.detail and api.ImGui_Button(ctx, "Copy Selected As New Material") then
            local id, palette_id = vm.selected_node_id, ui.palette_id
            app.enqueue(function()
                local material = app.workflow.snapshot().outputs[id]
                if not material then return Data.fail("canvas.no_material", "Realize this material before making an independent copy.") end
                local result = app.presenter.canvas({ kind = "add_source", label = name, palette_id = palette_id, material = material })
                if result.ok then ui.form = nil end
                return result
            end)
        end
    else
        local label = input(app, "canvas_form_name/" .. form.kind, "Name", form.initial or (form.kind == "row" and "Bass" or form.kind == "palette" and "New palette" or "New sketch"))
        if form.kind == "page" then
            local items = {}; for _, id in ipairs(Canvas.categories) do items[#items + 1] = { id = id, label = category_labels[id] } end
            ui.new_category = choose(app, "Musical canvas", ui.new_category or (ui.filter ~= "all" and ui.filter or "phrases"), items)
        end
        if api.ImGui_Button(ctx, form.kind:find("rename", 1, true) and "Save Name" or "Create") then
            if form.kind == "page" then command(app, { kind = "add_page", label = label, category = ui.new_category })
            elseif form.kind == "row" then command(app, { kind = "add_row", label = label, page_id = form.page_id })
            elseif form.kind == "palette" then command(app, { kind = "add_palette", label = label })
            elseif form.kind == "rename_palette" then command(app, { kind = "rename_palette", label = label, palette_id = form.palette_id })
            elseif form.kind == "rename_page" then command(app, { kind = "rename_page", label = label, page_id = form.page_id }) end
        end
    end
    api.ImGui_SameLine(ctx)
    if api.ImGui_Button(ctx, "Cancel") then ui.form = nil end
    api.ImGui_Separator(ctx)
end
local function draw_palette(app, vm)
    local api, ctx, ui = app.api, app.ctx, app.canvas_ui
    api.ImGui_Text(ctx, "MATERIAL PALETTE")
    api.ImGui_SameLine(ctx)
    if api.ImGui_Button(ctx, "+ Material") then ui.form = { kind = "material" } end
    api.ImGui_SameLine(ctx)
    if api.ImGui_Button(ctx, "+ Palette Tab") then ui.form = { kind = "palette" } end
    api.ImGui_SameLine(ctx)
    if api.ImGui_Button(ctx, "Rename Palette") then local palette = find(vm.sketchbook.palettes, ui.palette_id); ui.form = { kind = "rename_palette", palette_id = palette.id, initial = palette.label } end
    if api.ImGui_BeginTabBar(ctx, "##palette_tabs") then
        for _, palette in ipairs(vm.sketchbook.palettes) do
            if api.ImGui_BeginTabItem(ctx, palette.label .. "##palette/" .. palette.id, nil, tab_flags(app, "request_palette", palette.id)) then
                ui.palette_id = palette.id
                child(app, "##material_palette", 0, 74, function()
                    local ids, seen, filed = Data.copy(palette.node_ids), {}, {}
                    for _, tab in ipairs(vm.sketchbook.palettes) do for _, id in ipairs(tab.node_ids) do filed[id] = true end end
                    if palette.id == vm.sketchbook.palettes[1].id then
                        for _, item in ipairs(vm.catalog) do if item.kind == "source" and not filed[item.id] then ids[#ids + 1] = item.id end end
                    end
                    local count = 0
                    for _, id in ipairs(ids) do
                        local item = find(vm.catalog, id)
                        if item and not seen[id] then
                            seen[id] = true
                            if count > 0 then api.ImGui_SameLine(ctx) end; count = count + 1
                            local label = (vm.selected_node_id == id and "> " or "") .. item.label .. "\n" .. string.format("%g beats  /  %d events", item.duration, item.event_count)
                            if api.ImGui_Button(ctx, label .. "##material/" .. id, 154, 48) then ui.material_id = id; select_node(app, id, vm) end
                            drag_source(app, "REAFORM_MATERIAL", id)
                        end
                    end
                    if count == 0 then text(app, "Capture a MIDI idea or create a sketch, then drag it onto a row.") end
                end, true)
                api.ImGui_EndTabItem(ctx)
            end
        end
        api.ImGui_EndTabBar(ctx)
    end
end
local function draw_row(app, vm, row_id)
    local api, ctx, ui = app.api, app.ctx, app.canvas_ui
    local row = Graph.node(vm.graph, row_id)
    local summary = find(vm.catalog, row_id)
    if api.ImGui_Button(ctx, (vm.selected_node_id == row_id and "> " or "") .. row.label .. "\n" .. string.format("%g beats", summary.duration) .. "##row/" .. row_id, 136, 54) then
        ui.row_id = row_id; select_node(app, row_id, vm, row_id)
    end
    local inputs = Graph.inputs(vm.graph, row_id)
    for index, edge in ipairs(inputs) do
        local clip, item = Graph.node(vm.graph, edge.from), find(vm.catalog, edge.from)
        api.ImGui_SameLine(ctx)
        local width = math.max(86, math.min(380, math.max(item.duration, 1) * ui.zoom))
        local label = (vm.selected_node_id == item.id and "> " or "") .. clip.label .. "\n" .. string.format("%g beats", item.duration)
        if clip.operation.bypass then label = label .. " / bypassed"
        else
            if (clip.operation.transpose or 0) ~= 0 then label = label .. " / " .. string.format("%+d st", clip.operation.transpose) end
            if clip.operation.retrograde then label = label .. " / R" end
        end
        if edge.enabled == false then label = label .. " / muted" end
        if edge.mode == "pinned" then label = label .. " / pinned" end
        if api.ImGui_Button(ctx, label .. "##clip/" .. edge.id, width, 54) then ui.row_id = row_id; select_node(app, item.id, vm, row_id) end
        drag_source(app, "REAFORM_CLIP", Persistence.encode_value({ row_id = row_id, clip_id = item.id }).data)
        drop_target(app, vm, row_id, index)
    end
    api.ImGui_SameLine(ctx)
    api.ImGui_BeginDisabled(ctx, not ui.material_id)
    if api.ImGui_Button(ctx, "+ Clip##" .. row_id, 74, 54) then command(app, { kind = "place", source_id = ui.material_id, row_id = row_id }) end
    api.ImGui_EndDisabled(ctx)
    drop_target(app, vm, row_id, #inputs + 1)
end
local setting_keys = { "clip_name", "transpose", "ratio", "clip_repeats", "retrograde", "invert", "axis", "trim_start", "trim_end", "leading", "ending", "bypass" }
local function clear_setting_drafts(app, id)
    for _, key in ipairs(setting_keys) do app.drafts[id .. "/" .. key] = nil end
end
local function draw_transformation_settings(app, vm, node, location)
    local api, ctx, ui = app.api, app.ctx, app.canvas_ui
    local base = node.canvas_role == "clip" and Data.copy(node.operation) or { kind = "relation" }
    local key = Data.fingerprint({ id = node.id, row_id = location.row_id, operation = base, label = node.label, historical = vm.historical })
    if ui.transform_base ~= key then clear_setting_drafts(app, node.id); ui.transform_base = key end
    local source = node.canvas_role == "clip" and Graph.inputs(vm.graph, node.id)[1]
    local source_node = Graph.node(vm.graph, source and source.from or node.id)
    api.ImGui_Text(ctx, "TRANSFORMATION SETTINGS")
    text(app, "Source: " .. source_node.label .. (source and (" / " .. source.mode) or ""))
    text(app, Settings.summary(base))
    local auto_changed, automatic = api.ImGui_Checkbox(ctx, "Update MIDI automatically", ui.auto_transform ~= false)
    ui.auto_transform = automatic
    local edited = false
    local function read(fn, ...)
        local value, changed = fn(...); edited = edited or changed; return value
    end
    local operation = Data.copy(base)
    local label = read(input, app, node.id .. "/clip_name", "Clip name", node.label)
    operation.bypass = read(check, app, node.id .. "/bypass", "Bypass transformations", operation.bypass)
    operation.transpose = read(number, app, node.id .. "/transpose", "Transpose (semitones)", operation.transpose, true)
    operation.duration_scale = read(number, app, node.id .. "/ratio", "Duration ratio", operation.duration_scale or 1)
    operation.repeats = read(number, app, node.id .. "/clip_repeats", "Repeat", operation.repeats or 1, true)
    operation.retrograde = read(check, app, node.id .. "/retrograde", "Retrograde", operation.retrograde)
    local invert = read(check, app, node.id .. "/invert", "Melodic inversion", operation.inversion_axis ~= nil)
    local axis = read(number, app, node.id .. "/axis", "Inversion axis (MIDI pitch)", operation.inversion_axis or 60, true)
    operation.inversion_axis = invert and axis or nil
    operation.trim_start = read(check, app, node.id .. "/trim_start", "Remove leading rests", operation.trim_start)
    operation.trim_end = read(check, app, node.id .. "/trim_end", "Remove ending rests", operation.trim_end)
    operation.leading_silence = read(number, app, node.id .. "/leading", "Rest before (beats)", operation.leading_silence)
    operation.ending_silence = read(number, app, node.id .. "/ending", "Rest after (beats)", operation.ending_silence)
    local dirty = label ~= node.label or not Data.equal(Settings.normalize(operation), Settings.normalize(base))
    local apply = automatic and (edited or auto_changed) and dirty
    if not automatic or dirty then
        api.ImGui_BeginDisabled(ctx, not dirty)
        if api.ImGui_Button(ctx, "Apply Clip Changes") then apply = true end
        api.ImGui_SameLine(ctx)
        if api.ImGui_Button(ctx, "Revert Pending Changes") then clear_setting_drafts(app, node.id); apply = false end
        api.ImGui_EndDisabled(ctx)
    end
    local reset = api.ImGui_Button(ctx, "Reset Transformations")
    if reset then
        clear_setting_drafts(app, node.id); apply = false
        local original = Settings.reset(base)
        if not Data.equal(Settings.normalize(original), Settings.normalize(base)) then
            command(app, { kind = "transform", clip_id = node.id, row_id = location.row_id, operation = original })
        end
    elseif apply then
        command(app, { kind = "transform", clip_id = node.id, row_id = location.row_id, operation = operation, label = label })
    end
    text(app, "Saved settings rebuild from the source. Automatic connections update the row and any linked MIDI outputs.")
    if api.ImGui_Button(ctx, "Link Row MIDI Output") then
        select_node(app, location.row_id, vm, location.row_id)
        ui.surface, ui.inspector_tab = "Inspector", "MIDI Links"
    end
end
local function draw_clip_inspector(app, vm)
    local api, ctx, ui = app.api, app.ctx, app.canvas_ui
    local detail = vm.detail
    if not detail then text(app, "Select a palette idea, row, or clip."); return end
    local node = detail.node
    local location = Canvas.location(vm.sketchbook, vm.graph, node.id, ui.row_id) or vm.canvas_location
    api.ImGui_Text(ctx, node.label)
    text(app, string.format("%g beats  /  %d events", detail.material and detail.material.duration or 0, detail.event_count))
    text(app, "State: " .. detail.status.state)
    if detail.status.error then text(app, detail.status.error.message or "This clip needs attention.") end
    api.ImGui_Separator(ctx)
    if location and location.clip_id then
        draw_transformation_settings(app, vm, node, location)
        if api.ImGui_Button(ctx, "Duplicate Clip") then command(app, { kind = "duplicate", source_id = node.id, row_id = location.row_id, index = location.index + 1 }) end
        api.ImGui_SameLine(ctx)
        if api.ImGui_Button(ctx, "Remove Clip") then command(app, { kind = "remove", clip_id = node.id, row_id = location.row_id }) end
        if api.ImGui_Button(ctx, "Move Left") then command(app, { kind = "move", clip_id = node.id, row_id = location.row_id, index = math.max(1, location.index - 1) }) end
        api.ImGui_SameLine(ctx)
        if api.ImGui_Button(ctx, "Move Right") then command(app, { kind = "move", clip_id = node.id, row_id = location.row_id, index = location.index + 2 > #Graph.inputs(vm.graph, location.row_id) + 1 and #Graph.inputs(vm.graph, location.row_id) + 1 or location.index + 2 }) end
        text(app, "Each clip follows its source. Changes here affect this placement.")
    elseif location and location.row_id then
        local label = input(app, node.id .. "/row_name", "Row name", node.label)
        if api.ImGui_Button(ctx, "Rename Row") then command(app, { kind = "rename_row", row_id = node.id, label = label }) end
        local operation = Data.copy(node.operation)
        operation.repeats = number(app, node.id .. "/row_repeats", "Row repeats", operation.repeats or 1, true)
        if api.ImGui_Button(ctx, "Apply Row Repeats") then
            local id = node.id; app.enqueue(function() return app.presenter.dispatch({ { kind = "configure", node_id = id, operation = operation } }) end)
        end
        text(app, "Clips run from left to right. Different rows play together.")
    elseif node.operation.kind == "source" then
        text(app, "Reusable source material. Drag this card to a canvas row, or select a row and choose + Clip.")
        if api.ImGui_Button(ctx, "Edit Material") then ui.surface, ui.inspector_tab = "Inspector", "Stage" end
    else
        text(app, "Use this realization as material for another phrase or section.")
    end
    if api.ImGui_Button(ctx, "Keep In This Palette") then command(app, { kind = "file_material", node_id = node.id, palette_id = ui.palette_id }) end
    if api.ImGui_Button(ctx, "Detailed Inspector") then ui.surface = "Inspector" end
    if #detail.bindings > 0 and app.mode == "reaper" then
        if api.ImGui_Button(ctx, "Listen In Context") then local id = detail.bindings[1].id; app.enqueue(function() return app.listen(id) end) end
    end
end
function Ui.draw_canvas(app, vm)
    local api, ctx, ui = app.api, app.ctx, Ui.ensure(app, vm)
    api.ImGui_BeginDisabled(ctx, vm.historical or vm.recovery ~= nil)
    draw_palette(app, vm)
    api.ImGui_Separator(ctx)
    if api.ImGui_Button(ctx, "+ Canvas Tab") then ui.form = { kind = "page" } end
    api.ImGui_SameLine(ctx)
    local filters = { { id = "all", label = "All sketches" } }; for _, id in ipairs(Canvas.categories) do filters[#filters + 1] = { id = id, label = category_labels[id] } end
    api.ImGui_SetNextItemWidth(ctx, 180)
    ui.filter = choose(app, "Canvas type", ui.filter, filters)
    api.ImGui_SameLine(ctx)
    api.ImGui_SetNextItemWidth(ctx, 170)
    local _, zoom = api.ImGui_SliderInt(ctx, "Zoom", ui.zoom, 12, 70); ui.zoom = zoom
    draw_form(app, vm)
    local available_w, available_h = api.ImGui_GetContentRegionAvail(ctx)
    local inspector_width = available_w >= 900 and 292 or 242
    local stacked = available_w < 680
    child(app, "##musical_canvas", stacked and 0 or math.max(320, available_w - inspector_width - 10), stacked and math.max(160, available_h * 0.55) or available_h, function()
        local count = 0
        if api.ImGui_BeginTabBar(ctx, "##canvas_tabs") then
            for _, page in ipairs(vm.sketchbook.pages) do
                if ui.filter == "all" or page.category == ui.filter then
                    count = count + 1
                    if api.ImGui_BeginTabItem(ctx, page.label .. "##canvas/" .. page.id, nil, tab_flags(app, "request_page", page.id)) then
                        ui.page_id = page.id
                        local output = find(vm.catalog, page.output_id)
                        text(app, category_labels[page.category] .. "  /  " .. output.duration .. " beats")
                        if api.ImGui_Button(ctx, "+ Row##" .. page.id) then ui.form = { kind = "row", page_id = page.id } end
                        api.ImGui_SameLine(ctx)
                        if api.ImGui_Button(ctx, "Rename Canvas##" .. page.id) then ui.form = { kind = "rename_page", page_id = page.id, initial = page.label } end
                        api.ImGui_SameLine(ctx)
                        if api.ImGui_Button(ctx, "Use Canvas As Material") then
                            ui.material_id = page.output_id; select_node(app, page.output_id, vm)
                            command(app, { kind = "file_material", node_id = page.output_id, palette_id = ui.palette_id })
                        end
                        child(app, "##rows/" .. page.id, 0, math.max(130, available_h - 115), function()
                            for _, row_id in ipairs(page.row_ids) do draw_row(app, vm, row_id) end
                        end, true)
                        api.ImGui_EndTabItem(ctx)
                    end
                end
            end
            api.ImGui_EndTabBar(ctx)
        end
        if count == 0 then text(app, "Create a canvas tab, add named rows, then drag palette material into the rows. Use separate tabs for phrases, harmony, rhythm, and sections.") end
    end)
    if not stacked then api.ImGui_SameLine(ctx) end
    child(app, "##clip_inspector", stacked and 0 or inspector_width, stacked and 0 or available_h, function() draw_clip_inspector(app, vm) end)
    api.ImGui_EndDisabled(ctx)
end
function Ui.draw_arrangement(app, vm)
    local api, ctx, ui = app.api, app.ctx, Ui.ensure(app, vm)
    api.ImGui_BeginDisabled(ctx, vm.historical or vm.recovery ~= nil)
    api.ImGui_Text(ctx, "AVAILABLE SECTIONS")
    local count = 0
    child(app, "##section_palette", 0, 85, function()
        for _, page in ipairs(vm.sketchbook.pages) do if page.category == "sections" then
            if count > 0 then api.ImGui_SameLine(ctx) end; count = count + 1
            if api.ImGui_Button(ctx, page.label .. "##section/" .. page.id, 154, 48) then ui.material_id = page.output_id; select_node(app, page.output_id, vm) end
            drag_source(app, "REAFORM_MATERIAL", page.output_id)
        end end
        if count == 0 then text(app, "Create section canvases in Palette & Canvas, then combine them here into the piece's flow.") end
    end, true)
    if not vm.sketchbook.flow_id then
        if api.ImGui_Button(ctx, "Create Piece Flow") then command(app, { kind = "create_flow" }) end
    else
        text(app, "PIECE FLOW — drag sections into order; repeat a section with a new placement")
        child(app, "##piece_flow", 0, 115, function() draw_row(app, vm, vm.sketchbook.flow_id) end, true)
        local _, zoom = api.ImGui_SliderInt(ctx, "Flow zoom", ui.zoom, 12, 70); ui.zoom = zoom
        child(app, "##flow_inspector", 0, 0, function() draw_clip_inspector(app, vm) end)
    end
    api.ImGui_EndDisabled(ctx)
end
function Ui.draw_map(app, vm)
    local api, ctx, ui = app.api, app.ctx, Ui.ensure(app, vm)
    local _, detailed = api.ImGui_Checkbox(ctx, "Show individual clip transformations", ui.detailed_map == true); ui.detailed_map = detailed
    local _, height = api.ImGui_GetContentRegionAvail(ctx)
    local selected, result = Diagram.draw(ctx, detailed and vm.recipe_flow or vm.musical_flow, app.mermaid, 0, math.max(240, height - 42))
    if selected then select_node(app, selected, vm) end
    for _, diagnostic in ipairs(result.diagnostics or {}) do text(app, tostring(diagnostic)) end
    text(app, "Select a musical object to share its selection with the palette, canvas, and inspector. Rows combine voices; clips retain their source relationships.")
    if api.ImGui_Button(ctx, "Open Selected On Canvas") then
        local location = Canvas.location(vm.sketchbook, vm.graph, app.presenter.selected_node_id)
        ui.surface = location and location.flow and "Arrange Piece" or "Palette & Canvas"
    end
end
return Ui
