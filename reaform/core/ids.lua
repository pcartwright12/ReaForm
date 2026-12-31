local Ids = {}

local counter = 0
-- Include a Lua-instance nonce so independent scripts and quick restarts do
-- not generate the same action ticket merely by starting in the same second.
local instance = (tostring(Ids):match("0x(%x+)") or tostring(Ids):gsub("[^%w]", ""))
    .. string.format("%x", math.floor(os.clock() * 1000000000))

function Ids.timestamp()
    return os.date("!%Y-%m-%dT%H:%M:%SZ")
end

function Ids.generate(prefix)
    counter = counter + 1
    local safe_prefix = type(prefix) == "string" and prefix ~= "" and prefix or "reaform"
    return string.format("%s_%d_%s_%d", safe_prefix, os.time(), instance, counter)
end

return Ids
