-- Identify the source snapshot once per launch, independently of Git and project data.
local Build = {}
local section = "ReaForm.Build"

local function hash(value, bytes)
    for i = 1, #bytes do
        value = (value ~ bytes:byte(i)) * 0x100000001b3
    end
    return value
end

local function digest(bytes)
    return string.format("%016x", hash(0xcbf29ce484222325, bytes))
end

local function collect(host, root, folder, paths)
    local directory = root .. "/" .. folder
    host.EnumerateFiles(directory, -1)
    for i = 0, math.huge do
        local name = host.EnumerateFiles(directory, i)
        if not name then break end
        if name:match("%.lua$") then paths[#paths + 1] = folder .. "/" .. name end
    end
    host.EnumerateSubdirectories(directory, -1)
    local children = {}
    for i = 0, math.huge do
        local name = host.EnumerateSubdirectories(directory, i)
        if not name then break end
        if name:sub(1, 1) ~= "." and folder .. "/" .. name ~= "reaform/tests" then
            children[#children + 1] = name
        end
    end
    for _, name in ipairs(children) do collect(host, root, folder .. "/" .. name, paths) end
end

local function read(path)
    local file = assert(io.open(path, "rb"))
    local bytes = file:read("a")
    file:close()
    return assert(bytes)
end

function Build.resolve(host, root, today, read_file)
    local paths = { "main.lua" }
    for _, folder in ipairs({ "reaform", "reaper", "examples" }) do
        collect(host, root, folder, paths)
    end
    table.sort(paths)
    local manifest = {}
    for _, path in ipairs(paths) do
        manifest[#manifest + 1] = path .. ":" .. digest((read_file or read)(root .. "/" .. path))
    end
    local fingerprint = digest(table.concat(manifest, "\n"))
    local key = digest(root)
    local previous, date, revision = host.GetExtState(section, key):match("^(%x+) (%d%d%d%d%.%d%d%.%d%d) (%d+)$")
    if previous == fingerprint then return date .. "." .. revision end

    -- Continue from the last manually numbered build, even if the clock moves back.
    date, revision = date or "2026.12.27", tonumber(revision) or 1
    if today > date then date, revision = today, 0 end
    revision = revision + 1
    local record = fingerprint .. " " .. date .. " " .. revision
    host.SetExtState(section, key, record, true)
    assert(host.GetExtState(section, key) == record)
    return date .. "." .. revision
end

return Build
