-- Workspace describes the activity; musical scale and purpose belong to each node.
-- Keep persisted phase identifiers stable so existing documents remain readable.
local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Workspace = {}
Workspace.order = { "materials", "development", "arrangement", "orchestration" }
Workspace.definitions = {
    materials = { label = "Gather", question = "What material and possibilities do I have?",
        help = "Invent, record, import, extract, and select ideas. Material can be a gesture, rhythm, harmony, texture, motif, or an entire section." },
    development = { label = "Develop", question = "What can these ideas become?",
        help = "Explore variations and transformations at any musical scale. Compare alternatives and hear them in context." },
    arrangement = { label = "Arrange", question = "How should events unfold and relate over time?",
        help = "Shape introductions, contrasts, transitions, returns, climaxes, and endings. Order, omit, repeat, and leave space." },
    orchestration = { label = "Orchestrate", question = "How should voices, instruments, registers, and textures realize these events?",
        help = "Explore instrumental sound from the start. Distribution and texture can generate new ideas and reshape the form." },
}
Workspace.levels = { "unspecified", "gesture", "motif", "phrase", "section", "piece", "rhythm", "harmonic field", "texture", "process", "lyric" }
Workspace.review_states = { "unreviewed", "revisit", "keep" }
Workspace.prompts = {
    "Is the idea recognizable, and does this version serve its purpose?",
    "Do the transition, pacing, contrast, and return work in context?",
    "Does the register, texture, and instrumental balance make the important material audible?",
}
local function contains(values, value)
    for _, item in ipairs(values) do if item == value then return true end end
    return false
end
function Workspace.validate_musical(value)
    if value == nil then return Result.ok(true) end
    if type(value) ~= "table" then return Data.fail("composition.invalid_musical", "Musical context must be an object.") end
    if value.level ~= nil and not contains(Workspace.levels, value.level) then
        return Data.fail("composition.invalid_musical", "Choose a supported musical scale.")
    end
    for _, field in ipairs({ "role", "intent", "review_notes", "reviewed_fingerprint" }) do
        if value[field] ~= nil and type(value[field]) ~= "string" then
            return Data.fail("composition.invalid_musical", "Musical purpose and review fields must be text.", { field = field })
        end
    end
    if value.review_state ~= nil and not contains(Workspace.review_states, value.review_state) then
        return Data.fail("composition.invalid_musical", "Choose unreviewed, revisit, or keep.")
    end
    return Result.ok(true)
end
return Workspace
