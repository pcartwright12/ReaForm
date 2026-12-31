-- Versioned binding shared by the action GUI and the pipeline GUI.
local Api = {}
function Api.load(reaper_api, version)
    local binding = dofile(reaper_api.ImGui_GetBuiltinPath() .. "/imgui.lua")(version)
    local api = setmetatable({ binding_version=version, theme_path=reaper_api.GetLastColorThemeFile }, { __index = reaper_api })
    for name, value in pairs(binding) do
        if type(value) == "function" then api["ImGui_" .. name] = value
        else
            local constant = value
            api["ImGui_" .. name] = function() return constant end
        end
    end
    return api
end
return Api
