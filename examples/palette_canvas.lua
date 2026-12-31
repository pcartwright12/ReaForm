-- A private, deterministic palette/canvas example. No files, native actions,
-- project links, or playback are involved in constructing this document.
local Composition = require("reaform.core.composition")
local Workflow = require("reaform.workflows.composition_workflow")
local Presenter = require("reaform.workflows.composition_presenter")
local Memory = require("reaform.hosts.memory_host")
local Data = require("reaform.utils.data")
local Example = {}
local function value(result) assert(result.ok, result.errors[1] and result.errors[1].message); return result.data end
function Example.create()
    local initial = value(Composition.demo())
    initial.title = "Palette and Canvas — Example"
    initial.graph.nodes = { initial.graph.nodes[1] }; initial.graph.nodes[1].label = "Opening motif"
    initial.graph.edges = {}
    local workflow = value(Workflow.create({ state = initial, host = Memory.create() }))
    local presenter = Presenter.create(workflow)
    local function edit(command) value(presenter.canvas(command)); return presenter.selected_node_id end
    local answer = Data.copy(initial.sources.motif)
    for _, event in ipairs(answer.events) do event.pitch = event.pitch + 2 end
    local answer_id = edit({ kind = "add_source", label = "Answer motif", material = answer })
    local chord = { id = "harmony", duration = 8, events = {} }
    for index, pitch in ipairs({ 48, 55, 64 }) do chord.events[index] = { id = "chord" .. index, kind = "note", start = 0, duration = 8, pitch = pitch, velocity = 64 } end
    edit({ kind = "add_source", label = "Harmonic field", level = "harmonic field", material = chord })
    local melody = edit({ kind = "add_page", category = "phrases", label = "Phrase A" })
    local phrase = workflow.snapshot().sketchbook.pages[1]
    edit({ kind = "place", row_id = melody, source_id = "motif" })
    edit({ kind = "place", row_id = melody, source_id = answer_id })
    local bass = edit({ kind = "add_row", page_id = phrase.id, label = "Bass" })
    local bass_clip = edit({ kind = "place", row_id = bass, source_id = "motif" })
    edit({ kind = "transform", clip_id = bass_clip, row_id = bass, operation = { kind = "relation", transpose = -12, duration_scale = 2 } })
    local row_a = edit({ kind = "add_page", category = "sections", label = "Section A" })
    local section_a = workflow.snapshot().sketchbook.pages[2]
    edit({ kind = "place", row_id = row_a, source_id = phrase.output_id, label = "Phrase A" })
    local row_b = edit({ kind = "add_page", category = "sections", label = "Section B" })
    local section_b = workflow.snapshot().sketchbook.pages[3]
    local variation = edit({ kind = "place", row_id = row_b, source_id = phrase.output_id, label = "Phrase A · variation" })
    edit({ kind = "transform", row_id = row_b, clip_id = variation, operation = { kind = "relation", transpose = 5 }, label = "Phrase A · variation" })
    local flow = edit({ kind = "create_flow", label = "A – B – A" })
    for _, id in ipairs({ section_a.output_id, section_b.output_id, section_a.output_id }) do edit({ kind = "place", row_id = flow, source_id = id }) end
    return workflow.snapshot()
end
return Example
