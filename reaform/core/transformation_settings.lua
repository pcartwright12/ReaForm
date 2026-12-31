-- Persistent relation settings describe a realization of its input. Defaults
-- are projected for editing; existing saved recipes need no migration.
local Data = require("reaform.utils.data")
local Settings = {}
local defaults = { transpose = 0, duration_scale = 1, repeats = 1, retrograde = false,
    trim_start = false, trim_end = false, leading_silence = 0, ending_silence = 0, bypass = false }
function Settings.normalize(operation)
    local result = Data.copy(operation)
    for key, value in pairs(defaults) do if result[key] == nil then result[key] = value end end
    return result
end
function Settings.reset(operation)
    local result = Data.copy(operation)
    for key in pairs(defaults) do result[key] = nil end
    result.inversion_axis = nil
    return result
end
function Settings.summary(operation)
    if operation.bypass then return "Transformations bypassed" end
    local labels = {}
    if (operation.transpose or 0) ~= 0 then labels[#labels + 1] = string.format("%+d st", operation.transpose) end
    if operation.inversion_axis ~= nil then labels[#labels + 1] = "Invert @ " .. operation.inversion_axis end
    if operation.retrograde then labels[#labels + 1] = "Retrograde" end
    if (operation.duration_scale or 1) ~= 1 then labels[#labels + 1] = "Time x" .. operation.duration_scale end
    if (operation.repeats or 1) ~= 1 then labels[#labels + 1] = "Repeat x" .. operation.repeats end
    if operation.trim_start or operation.trim_end then labels[#labels + 1] = "Trim rests" end
    if (operation.leading_silence or 0) > 0 then labels[#labels + 1] = "Rest before " .. operation.leading_silence end
    if (operation.ending_silence or 0) > 0 then labels[#labels + 1] = "Rest after " .. operation.ending_silence end
    return #labels > 0 and table.concat(labels, " / ") or "Source unchanged"
end
return Settings
