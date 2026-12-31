-- Musical counterpart of GUI concept B. Pure Lua, privately realized.
local Composition = require("reaform.core.composition")
local Workflow = require("reaform.workflows.composition_workflow")
local Memory = require("reaform.hosts.memory_host")
local Data = require("reaform.utils.data")
local Example = {}
function Example.create()
    local state = assert(Composition.demo().data)
    state.title, state.graph.nodes, state.graph.edges = "Evening Sketch", {}, {}
    local function node(id, label, kind, level, operation)
        state.graph.nodes[#state.graph.nodes + 1] = { id = id, label = label,
            phase = kind == "source" and "materials" or (level == "section" or level == "piece") and "arrangement" or "development",
            operation = operation or { kind = kind }, musical = level and { level = level } or nil }
    end
    local function edge(from, to, order)
        state.graph.edges[#state.graph.edges + 1] = { id = from .. "/" .. to, from = from, to = to, mode = "auto", order = order }
    end
    state.sources.motif.duration = 8
    state.outputs.motif, state.generated.motif = Data.copy(state.sources.motif), Data.copy(state.sources.motif)
    node("motif", "Opening Motif", "source", "motif")
    node("augment", "Augment", "relation", nil, { kind = "relation", duration_scale = 2 })
    node("melody", "Melody", "relation", "phrase")
    node("invert", "Invert + Repeat", "relation", nil, { kind = "relation", inversion_axis = 60, repeats = 2 })
    node("counterphrase", "Counterphrase", "relation", "phrase")
    node("phrase", "Phrase 1", "parallel", "phrase")
    node("section_a", "Section A", "sequence", "section")
    node("section_b", "Section B", "sequence", "section", { kind = "sequence", repeats = 2 })
    node("piece", "Evening Sketch", "sequence", "piece")
    edge("motif", "augment"); edge("augment", "melody"); edge("motif", "invert"); edge("invert", "counterphrase")
    edge("melody", "phrase"); edge("counterphrase", "phrase")
    edge("phrase", "section_a", 1); edge("phrase", "section_b", 1)
    edge("section_a", "piece", 1); edge("section_b", "piece", 2)
    require("examples.workspace_graph").add(state.graph, state.sources)
    local workflow = assert(Workflow.create({ state = state, host = Memory.create() }).data)
    local realized = workflow.run(); assert(realized.ok, realized.errors[1] and realized.errors[1].message)
    return workflow.snapshot()
end
return Example
