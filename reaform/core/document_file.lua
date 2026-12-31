local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Persistence = require("reaform.core.persistence")
local Ids = require("reaform.core.ids")
local File = {}
local function read(path)
    local handle, err = io.open(path, "rb")
    if not handle then return nil, err end
    local text = handle:read("*a"); handle:close(); return text
end
function File.exists(path)
    if type(path) ~= "string" then return false end
    for _, candidate in ipairs({ path, path .. ".backup" }) do
        local handle = io.open(candidate, "rb")
        if handle then handle:close(); return true end
    end
    return false
end
function File.save(path, document, options)
    if type(path) ~= "string" or path == "" then return Data.fail("document.invalid_path", "Choose a document path.") end
    local safe = Data.check(document)
    if not safe.ok then return safe end
    local encoded = Persistence.encode_value({ format = "reaform-composition", version = 1,
        checksum = Data.fingerprint(document), payload = document })
    if not encoded.ok then return encoded end
    local suffix = Ids.generate("save")
    -- A predictable backup makes the Windows two-rename gap recoverable even
    -- when the process stops before it can report its temporary paths.
    local temporary, backup = path .. "." .. suffix .. ".tmp", path .. ".backup"
    local handle, err = io.open(temporary, "wb")
    if not handle then return Data.fail("document.write_failed", tostring(err)) end
    local ok, problem = pcall(function() assert(handle:write(encoded.data)); assert(handle:flush()) end)
    local closed, close_error = handle:close()
    if not ok or not closed or read(temporary) ~= encoded.data then
        os.remove(temporary)
        return Data.fail("document.write_failed", tostring(problem or close_error or "Temporary file verification failed"))
    end
    if options and options.expected_checksum ~= nil then
        local expected = options.expected_checksum
        local current = File.exists(path) and File.load(path) or nil
        if current and not current.ok then os.remove(temporary); return current end
        local actual = current and Data.fingerprint(current.data) or false
        if actual ~= expected then
            os.remove(temporary)
            return Data.fail("document.external_change", "The composition file changed in another session. Save to another path to preserve both versions.")
        end
    end
    local exists = read(path) ~= nil
    if exists then
        if read(backup) ~= nil then
            local removed, remove_error = os.remove(backup)
            if not removed then os.remove(temporary); return Data.fail("document.replace_failed", tostring(remove_error)) end
        end
        local moved, move_error = os.rename(path, backup)
        if not moved then os.remove(temporary); return Data.fail("document.replace_failed", tostring(move_error)) end
    end
    local moved, move_error = os.rename(temporary, path)
    if not moved then
        local restored = not exists or os.rename(backup, path)
        if restored then os.remove(temporary) end
        return Data.fail("document.replace_failed", tostring(move_error), { temporary = temporary, backup = exists and backup or nil, restored = restored == true })
    end
    os.remove(backup)
    return Result.ok({ path = path, checksum = Data.fingerprint(document) })
end
function File.load(path)
    if type(path) ~= "string" or path == "" then return Data.fail("document.invalid_path", "Choose a document path.") end
    local text, err = read(path)
    local recovered = false
    if not text then text = read(path .. ".backup"); recovered = text ~= nil end
    if not text then return Data.fail("document.read_failed", tostring(err)) end
    local parsed = Persistence.decode_value(text)
    if not parsed.ok then return parsed end
    local safe = Data.check(parsed.data)
    if not safe.ok then return safe end
    local wrapper = parsed.data
    if type(wrapper) ~= "table" or wrapper.format ~= "reaform-composition" or wrapper.version ~= 1
        or type(wrapper.payload) ~= "table" or wrapper.checksum ~= Data.fingerprint(wrapper.payload) then
        return Data.fail("document.invalid_format", "Document format/version/checksum is invalid.")
    end
    return Result.ok(wrapper.payload, recovered and { { code = "document.recovered_backup",
        message = "Recovered the last verified document from its replacement backup. Save to restore the primary file.", metadata = { path = path .. ".backup" } } } or nil)
end
return File
