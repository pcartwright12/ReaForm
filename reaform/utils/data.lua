-- Plain, finite, deterministic data shared by revisions and host receipts.
local Result = require("reaform.utils.result")
local Validation = require("reaform.utils.validation")
local Data = {}
function Data.fail(code, message, details)
    return Result.fail({ { code = code, message = message, severity = "error", metadata = details } })
end
function Data.check(value)
    local ancestors = {}
    local function visit(item, depth)
        if depth > 64 then error("Data nesting exceeds 64 levels") end
        local kind = type(item)
        if kind == "number" then
            if item ~= item or item == math.huge or item == -math.huge then error("Non-finite number") end
        elseif kind == "table" then
            if getmetatable(item) or ancestors[item] then error("Metatables and cycles are not persistent data") end
            ancestors[item] = true
            local array = Validation.is_array(item)
            for key, entry in pairs(item) do
                if not array and type(key) ~= "string" then error("Object keys must be strings") end
                visit(entry, depth + 1)
            end
            ancestors[item] = nil
        elseif kind ~= "nil" and kind ~= "string" and kind ~= "boolean" then error("Unsupported data type: " .. kind) end
    end
    local ok, err = pcall(visit, value, 0)
    if not ok then return Data.fail("data.invalid", tostring(err)) end
    return Result.ok(value)
end
function Data.copy(value) return Validation.copy_table(value) end
function Data.equal(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for key, value in pairs(a) do if not Data.equal(value, b[key]) then return false end end
    for key in pairs(b) do if a[key] == nil then return false end end
    return true
end
function Data.canonical(value)
    local kind = type(value)
    if kind == "nil" then return "z" end
    if kind == "string" then return "s" .. #value .. ":" .. value end
    if kind == "number" then return "n" .. string.format("%.17g", value == 0 and 0 or value) .. ";" end
    if kind == "boolean" then return value and "t" or "f" end
    local parts, keys = { "{" }, {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) if type(a) == type(b) then return a < b end; return type(a) < type(b) end)
    for _, key in ipairs(keys) do
        parts[#parts + 1] = Data.canonical(key)
        parts[#parts + 1] = Data.canonical(value[key])
    end
    parts[#parts + 1] = "}"
    return table.concat(parts)
end
-- Diagnostic checksum, not a security boundary. Equality always compares data.
function Data.fingerprint(value)
    local bytes, hash = Data.canonical(value), 2166136261
    for index = 1, #bytes do hash = ((hash ~ bytes:byte(index)) * 16777619) & 0xFFFFFFFF end
    return string.format("%08x", hash)
end
function Data.diff(before, after)
    local changes = {}
    local function walk(a, b, path)
        if Data.equal(a, b) then return end
        if type(a) == "table" and type(b) == "table" then
            local keys, seen = {}, {}
            for key in pairs(a) do keys[#keys + 1] = key; seen[key] = true end
            for key in pairs(b) do if not seen[key] then keys[#keys + 1] = key end end
            table.sort(keys, function(x, y) return tostring(x) < tostring(y) end)
            for _, key in ipairs(keys) do walk(a[key], b[key], path .. "/" .. tostring(key):gsub("~", "~0"):gsub("/", "~1")) end
        else
            changes[#changes + 1] = { path = path, before = Data.copy(a), after = Data.copy(b),
                before_present = a ~= nil, after_present = b ~= nil }
        end
    end
    walk(before, after, "")
    return changes
end
return Data
