local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Ids = require("reaform.core.ids")
local Store = {}
local function fail(code, message) return Data.fail("revision." .. code, message) end
local function named(value) return type(value) == "string" and value:match("%S") ~= nil end

local function validate(document)
    local safe = Data.check(document)
    if not safe.ok then return safe end
    if type(document) ~= "table" or document.schema_version ~= 1 or not named(document.current_branch)
        or type(document.revisions) ~= "table" or type(document.branches) ~= "table"
        or type(document.order) ~= "table" then return fail("invalid_document", "Invalid revision document.") end
    local seen = {}
    for index, id in ipairs(document.order) do
        local revision = document.revisions[id]
        if not named(id) or seen[id] or type(revision) ~= "table" or revision.id ~= id or revision.sequence ~= index
            or type(revision.state) ~= "table" or type(revision.metadata) ~= "table" then
            return fail("invalid_revision", "Invalid revision or revision order.")
        end
        if index == 1 and revision.parent_id ~= nil or index > 1 and not seen[revision.parent_id] then
            return fail("invalid_parent", "Revision parents must precede their children.")
        end
        if revision.fingerprint ~= Data.fingerprint(revision.state) then return fail("invalid_checksum", "Revision content checksum does not match.") end
        seen[id] = true
    end
    if #document.order == 0 then return fail("empty_document", "Revision history cannot be empty.") end
    for id in pairs(document.revisions) do if not seen[id] then return fail("invalid_revision", "Unordered revision.") end end
    for branch, head in pairs(document.branches) do
        if not named(branch) or not seen[head] then return fail("invalid_branch", "Branch head is missing.") end
    end
    if not document.branches[document.current_branch] then return fail("invalid_branch", "Current branch is missing.") end
    return Result.ok(Data.copy(document))
end

local function open(document)
    local checked = validate(document)
    if not checked.ok then return checked end
    local state, epoch, pending = checked.data, 0, {}
    local store = {}
    local function current() return state.revisions[state.branches[state.current_branch]] end
    local function token() return { branch = state.current_branch, head_id = current().id, epoch = epoch } end
    local function valid_token(candidate) return type(candidate) == "table" and Data.equal(candidate, token()) end
    function store.token() return Data.copy(token()) end
    function store.head() return Data.copy(current()) end
    function store.get(id)
        if not state.revisions[id] then return fail("missing_revision", "Unknown revision.") end
        return Result.ok(Data.copy(state.revisions[id]))
    end
    function store.export() return Data.copy(state) end
    function store.branches() return Data.copy(state.branches) end
    function store.prepare(next_state, metadata, base)
        if base and not valid_token(base) then return fail("stale_work", "Composition changed while this work was being prepared.") end
        local safe = Data.check({ state = next_state, metadata = metadata or {} })
        if not safe.ok then return safe end
        if type(next_state) ~= "table" or type(metadata or {}) ~= "table" then return fail("invalid_state", "Revision state and metadata must be objects.") end
        local id = Ids.generate("revision")
        while state.revisions[id] or pending[id] do id = Ids.generate("revision") end
        local draft = { id = id, base = token(), revision = { id = id, parent_id = current().id,
            sequence = #state.order + 1, created_at = Ids.timestamp(), state = Data.copy(next_state),
            fingerprint = Data.fingerprint(next_state), metadata = Data.copy(metadata or {}) } }
        pending[id] = Data.copy(draft)
        return Result.ok(Data.copy(draft))
    end
    function store.can_commit(draft)
        local stored = type(draft) == "table" and pending[draft.id]
        return stored ~= nil and valid_token(stored.base) and Data.equal(draft, stored)
    end
    function store.abort(draft) if type(draft) == "table" then pending[draft.id] = nil end end
    function store.commit(draft)
        if not store.can_commit(draft) then return fail("stale_work", "Prepared revision is stale, modified, or already committed.") end
        local revision = pending[draft.id].revision
        state.revisions[revision.id] = revision
        state.order[#state.order + 1] = revision.id
        state.branches[state.current_branch] = revision.id
        epoch, pending = epoch + 1, {}
        return Result.ok(Data.copy(revision))
    end
    function store.record(next_state, metadata, base)
        local draft = store.prepare(next_state, metadata, base)
        if not draft.ok then return draft end
        return store.commit(draft.data)
    end
    function store.branch(name, from_id)
        if not named(name) or state.branches[name] then return fail("invalid_branch", "Choose a new non-empty branch name.") end
        from_id = from_id or current().id
        if not state.revisions[from_id] then return fail("missing_revision", "Branch source does not exist.") end
        state.branches[name] = from_id
        return Result.ok({ name = name, head_id = from_id })
    end
    function store.checkout(name)
        if not state.branches[name] then return fail("invalid_branch", "Unknown branch.") end
        state.current_branch = name
        epoch, pending = epoch + 1, {}
        return Result.ok(store.head())
    end
    function store.restore(id)
        local revision = state.revisions[id]
        if not revision then return fail("missing_revision", "Unknown restore revision.") end
        return store.record(revision.state, { kind = "restore", restored_revision_id = id })
    end
    function store.compare(a, b)
        if not state.revisions[a] or not state.revisions[b] then return fail("missing_revision", "Comparison revision is missing.") end
        return Result.ok(Data.diff(state.revisions[a].state, state.revisions[b].state))
    end
    function store.history()
        local result, id = {}, current().id
        while id do local revision = state.revisions[id]; result[#result + 1] = Data.copy(revision); id = revision.parent_id end
        return result
    end
    function store.headers()
        local headers = {}
        for index = #state.order, 1, -1 do
            local revision = state.revisions[state.order[index]]
            headers[#headers + 1] = { id = revision.id, parent_id = revision.parent_id, sequence = revision.sequence,
                created_at = revision.created_at, kind = revision.metadata.kind, message = revision.metadata.message,
                fingerprint = revision.fingerprint }
        end
        return headers
    end
    return Result.ok(store)
end
function Store.create(initial_state, metadata)
    local safe = Data.check({ state = initial_state, metadata = metadata or {} })
    if not safe.ok then return safe end
    if type(initial_state) ~= "table" then return fail("invalid_state", "Initial state must be an object.") end
    local id = Ids.generate("revision")
    return open({ schema_version = 1, current_branch = "main", branches = { main = id }, order = { id }, revisions = {
        [id] = { id = id, sequence = 1, state = Data.copy(initial_state), metadata = Data.copy(metadata or { kind = "initial" }),
            created_at = Ids.timestamp(), fingerprint = Data.fingerprint(initial_state) },
    } })
end
Store.import = open
Store.validate = validate
return Store
