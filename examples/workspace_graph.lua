-- Add the two linked workspaces in one graph transaction. No host bindings.
local Ids = require("reaform.core.ids")
local Example = {}
function Example.add(graph, sources)
    local function node(space, kind, name)
        local id = Ids.generate("stage")
        graph.nodes[#graph.nodes + 1] = { id = id, label = name, workspace = space,
            phase = kind == "source" and "materials" or "development", operation = { kind = kind } }
        return id
    end
    local function wire(from, to, port)
        graph.edges[#graph.edges + 1] = { id = Ids.generate("edge"), from = from, to = to, port = port, mode = "auto" }
    end
    local function motif(label, name, pitches, lengths)
        local source = node("Motifs", "source", label)
        local material = { id = source, events = {}, duration = 0 }
        for i, pitch in ipairs(pitches) do
            local length = lengths[i] or 2 / 3
            material.events[i] = { id = source .. "/" .. i, kind = "note", pitch = pitch, velocity = 90,
                start = material.duration, duration = length * .9 }
            material.duration = material.duration + length
        end
        material.duration = math.floor(material.duration + .5)
        sources[source] = material
        local definition = node("Motifs", "definition", name)
        local reference = node("Phrases", "reference", name)
        wire(source, definition)
        wire(definition, reference)
        return definition, reference
    end
    local first, pitch = motif("Melody take", "Motif A", { 60, 62, 64, 67, 62, 60 }, {})
    local _, rhythm = motif("Rhythm take", "Motif B", { 60, 60, 60, 60, 60, 60 }, { 2, 1, 1, 2, 1, 1 })
    local compose = node("Phrases", "compose", "Compose")
    wire(pitch, compose, "Pitch")
    wire(rhythm, compose, "Rhythm")
    wire(compose, node("Phrases", "definition", "Phrase A"))
    return first
end
return Example
