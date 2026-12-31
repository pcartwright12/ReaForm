local Data = require("reaform.utils.data")
local Result = require("reaform.utils.result")
local Validation = require("reaform.utils.validation")
local Workspace = require("reaform.core.composition_workspace")
local TransformOptions=require("reaform.core.transform_options")
local Graph = {}
Graph.PHASES = Workspace.order
local phases = {}; for _, phase in ipairs(Graph.PHASES) do phases[phase] = true end
local function fail(code, message, details) return Data.fail("graph." .. code, message, details) end
local function named(value) return type(value) == "string" and value ~= "" end
function Graph.workspace(node) return node.workspace or "Composition" end
function Graph.workspaces(graph)
    local names = { "Motifs", "Phrases", "Sections", "Composition" }
    for _, name in ipairs(graph.workspaces or {}) do names[#names + 1] = name end
    return names
end
function Graph.ports(node,provider)
    if node.operation.kind=="process" then
        provider=provider or require("reaform.core.generator_registry").current()
        local d=provider.processes and provider.processes.index[node.operation.ruleset]
        return d and d.ports or {}
    end
    if node.operation.kind=="evaluate" then
        provider=provider or require("reaform.core.generator_registry").current()
        local d=provider.describe and provider.describe(node.operation.ruleset)
        return d and d.min==1 and {"Candidate",d.inputs[1].name} or {"Candidate"}
    end
    if node.operation.dynamics then return { "Pitch", "Rhythm", "Dynamics" } end
    return { "Pitch", "Rhythm" }
end

function Graph.validate(graph,provider)
    provider=provider or require("reaform.core.generator_registry").current()
    local safe = Data.check(graph)
    if not safe.ok then return safe end
    if type(graph) ~= "table" or not Validation.is_array(graph.nodes) or not Validation.is_array(graph.edges) then
        return fail("invalid", "Graph requires node and edge arrays.")
    end
    if graph.workspaces ~= nil and not Validation.is_array(graph.workspaces) then return fail("workspace", "Expected workspace names.") end
    local spaces, definitions, ports = {}, {}, {}
    for _, name in ipairs(Graph.workspaces(graph)) do
        if not named(name) or not name:match("%S") or name:find("[#%c]") or spaces[name:lower()] then
            return fail("workspace", "Use a unique workspace name without # or line breaks.")
        end
        spaces[name:lower()] = name
    end
    local nodes, indegree, outbound, edge_ids, pairs_seen = {}, {}, {}, {}, {}
    for _, node in ipairs(graph.nodes) do
        if type(node) ~= "table" or not named(node.id) or nodes[node.id] or not phases[node.phase]
            or not named(node.label) or type(node.operation) ~= "table" then return fail("invalid_node", "Invalid or duplicate composition node.") end
        local kind = node.operation.kind
        local space = Graph.workspace(node)
        if not named(space) or spaces[space:lower()] ~= space then return fail("workspace", "Unknown node workspace.") end
        if kind == "definition" then
            local key = space .. "\0" .. node.label:lower()
            if definitions[key] or not node.label:match("%S") or node.label:find("[#%c]") then
                return fail("definition", "Choose a unique definition name in this workspace without # or line breaks.")
            end
            definitions[key] = true
        elseif kind == "compose" or kind=="evaluate" or kind=="process" then
            ports[node.id] = {}
            for _, port in ipairs(Graph.ports(node,provider)) do ports[node.id][port] = true end
        end
        local validControls,problem=TransformOptions.validate(node.operation,provider)
        if not validControls then return fail("transform",problem) end
        local musical = Workspace.validate_musical(node.musical)
        if not musical.ok then return musical end
        if kind=="process" then
            if not provider.processes or not provider.processes.valid(node.operation) then return fail("recipe","Unknown process.") end
        elseif kind=="evaluate" then
            local d=provider.describe and provider.describe(node.operation.ruleset)
            if not d or not d.evaluate or not provider.valid_options(node.operation.options,d.key) then
                return fail("recipe","Unsupported evaluation recipe.")
            end
        elseif kind == "generate" then
            if not provider.input_count(node.operation.ruleset) or not provider.valid_options(node.operation.options,node.operation.ruleset) then
                return fail("recipe", "Invalid generator recipe.")
            end
        elseif kind ~= "source" and kind ~= "action" and kind ~= "relation" and kind ~= "sequence" and kind ~= "parallel"
            and kind ~= "definition" and kind ~= "reference" and kind ~= "compose" then
            return fail("invalid_operation", "Unknown node operation.", { node_id = node.id })
        end
        local roles = { material = "source", clip = "relation", row = "sequence", canvas = "parallel", flow = "sequence" }
        if node.canvas_role ~= nil and roles[node.canvas_role] ~= kind then return fail("invalid_node", "Canvas objects must retain their musical operation type.") end
        nodes[node.id], indegree[node.id], outbound[node.id] = node, 0, {}
    end
    for _, node in ipairs(graph.nodes) do if node.graph_scope ~= nil then
        local owner = nodes[node.graph_scope]
        if not owner or owner.id == node.id or Graph.workspace(owner) ~= Graph.workspace(node) or (owner.operation.kind ~= "parallel" and owner.operation.kind ~= "sequence") then
            return fail("invalid_scope", "Graph views belong to an existing phrase or section.")
        end
        local seen, current = {}, node
        while current and current.graph_scope do
            if seen[current.id] then return fail("scope_cycle", "Nested graph views cannot contain themselves.") end
            seen[current.id], current = true, nodes[current.graph_scope]
        end
    end end
    if graph.groups~=nil then
        if not Validation.is_array(graph.groups) then return fail("groups","Invalid group list.") end
        for _,f in ipairs(graph.groups) do
            if type(f)~="table" or type(f.members)~="table" or not named(f.id) or not named(f.label) or type(f.size)~="number" then
                return fail("groups","Invalid group.")
            end
            for id in pairs(f.members) do
                if not nodes[id] or Graph.workspace(nodes[id])~=f.space then return fail("groups","Ungroup before moving these members.") end
            end
        end
    end
    local driven,morphs={},{}
    for _, edge in ipairs(graph.edges) do
        if type(edge) ~= "table" or not named(edge.id) or edge_ids[edge.id] or not nodes[edge.from] or not nodes[edge.to]
            or edge.from == edge.to or (edge.mode ~= "auto" and edge.mode ~= "manual" and edge.mode ~= "pinned") then
            return fail("invalid_edge", "Invalid connection, endpoint, or update mode.")
        end
        local source, target = nodes[edge.from], nodes[edge.to]
        if source.operation.kind=="process" and provider.processes.index[source.operation.ruleset].family=="Output" then
            return fail("terminal","An output is a destination. Connect the preceding card instead.")
        end
        if (edge.output~=nil or edge.relationship~=nil) and (not provider.ports or not provider.ports.valid(source.operation,target.operation,edge)) then
            return fail("output","The selected property is incompatible with this input.")
        end
        if target.operation.kind == "reference" then
            if source.operation.kind ~= "definition" or edge.mode == "manual" then
                return fail("reference", "References require a linked or pinned definition.")
            end
        elseif source.operation.kind == "definition" or Graph.workspace(source) ~= Graph.workspace(target) then
            return fail("workspace_edge", "Add a reference from Published Material to use this definition.")
        end
        if edge.morph~=nil then
            if edge.morph~=true or edge.parameter or edge.port or edge.output or edge.relationship or edge.enabled~=nil
                or edge.gap_before or morphs[edge.to] or not target.operation.mechanisms
                or not TransformOptions.supports(source.operation,provider) then
                return fail("morph","Choose one other transformation as the morph target.")
            end
            morphs[edge.to]=true
        elseif edge.parameter~=nil then
            driven[target.id]=driven[target.id] or {}
            if edge.port or edge.output or not provider.controls or not provider.controls.valid(source.operation,target.operation,edge.parameter)
                or driven[target.id][edge.parameter] then return fail("control","Invalid or duplicate parameter connection.") end
            driven[target.id][edge.parameter]=true
        elseif source.operation.kind=="process" and provider.processes.index[source.operation.ruleset].family=="Control" then
            return fail("control","Assign controls through the parameter menu.")
        elseif ports[target.id] then
            if not ports[target.id][edge.port] then return fail("port", "Choose an available input on this card.") end
            ports[target.id][edge.port] = nil
        elseif edge.port ~= nil then return fail("port", "This card does not accept named ports.") end
        local key = edge.from .. "\0" .. edge.to .. "\0" .. (edge.morph and "@morph" or edge.port or edge.parameter or "")
        if pairs_seen[key] then return fail("duplicate_edge", "Duplicate connection between the same nodes.") end
        if edge.mode == "pinned" and not named(edge.revision_id) then return fail("missing_pin", "Pinned connections need a revision id.") end
        if edge.order ~= nil and type(edge.order) ~= "number" then return fail("invalid_edge", "Connection order must be numeric.") end
        if edge.enabled ~= nil and type(edge.enabled) ~= "boolean" then return fail("invalid_edge", "Input inclusion must be true or false.") end
        if edge.gap_before ~= nil and (type(edge.gap_before) ~= "number" or edge.gap_before < 0) then
            return fail("invalid_edge", "Silence before an input must be nonnegative beats.")
        end
        if (edge.enabled ~= nil or edge.gap_before ~= nil) and nodes[edge.to].operation.kind ~= "sequence" then
            return fail("invalid_edge", "Input omission and silence apply to ordered arrangements.")
        end
        pairs_seen[key], edge_ids[edge.id] = true, true
        indegree[edge.to] = indegree[edge.to] + 1
        outbound[edge.from][#outbound[edge.from] + 1] = edge.to
    end
    local ordered, ready = {}, {}
    for id, count in pairs(indegree) do if count == 0 then ready[#ready + 1] = id end end
    table.sort(ready)
    while #ready > 0 do
        local id = table.remove(ready, 1)
        ordered[#ordered + 1] = id
        for _, target in ipairs(outbound[id]) do
            indegree[target] = indegree[target] - 1
            if indegree[target] == 0 then ready[#ready + 1] = target; table.sort(ready) end
        end
    end
    if #ordered ~= #graph.nodes then return fail("cycle", "Automatic composition graphs must be acyclic.") end
    for id, node in pairs(nodes) do
        local count = #Graph.inputs(graph, id)
        if node.operation.kind == "generate" then
            local waiting = node.operation.await_input == true and count == 0 and provider.input_count(node.operation.ruleset) == 1
            if not waiting and count ~= provider.input_count(node.operation.ruleset) and not (provider.accepts_inputs and provider.accepts_inputs(node.operation.ruleset,count)) then return fail("input_count", "Wrong number of generator inputs.") end
        end
        if (node.operation.kind == "definition" or node.operation.kind == "reference") and count ~= 1 then
            return fail("input_count", "Definitions and references require exactly one source.")
        end
        if node.operation.kind == "source" and count ~= 0 then return fail("source_input", "Source nodes cannot have incoming connections.") end
        if (node.operation.kind == "action" or node.operation.kind == "relation") and count == 0 then return fail("missing_input", "Processing nodes require an input.", { node_id = id }) end
        if (node.operation.kind == "action" or node.operation.kind == "relation") and count ~= 1 then
            return fail("input_count", "Action and realization nodes require exactly one input.")
        end
    end
    return Result.ok({ order = ordered, nodes = nodes })
end
function Graph.inputs(graph, id,include_parameters)
    local inputs = {}
    for _, edge in ipairs(graph.edges) do if edge.to == id and (include_parameters or not edge.parameter and not edge.morph) then inputs[#inputs + 1] = edge end end
    table.sort(inputs, function(a, b)
        if (a.order or 0) ~= (b.order or 0) then return (a.order or 0) < (b.order or 0) end
        return a.id < b.id
    end)
    return inputs
end
function Graph.affected(graph, roots, automatic_only)
    local affected, pending = {}, {}
    for _, id in ipairs(roots) do affected[id] = true; pending[#pending + 1] = id end
    while #pending > 0 do
        local id = table.remove(pending, 1)
        for _, edge in ipairs(graph.edges) do
            if edge.from == id and not affected[edge.to] and edge.mode ~= "pinned" and (not automatic_only or edge.mode == "auto") then
                affected[edge.to] = true; pending[#pending + 1] = edge.to
            end
        end
    end
    return affected
end
function Graph.node(graph, id) for _, node in ipairs(graph.nodes) do if node.id == id then return node end end end
return Graph
