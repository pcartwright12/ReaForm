-- Only trusted application code installs providers. Documents carry keys.
local Registry={}
local default={input_count=function() return nil end}
function Registry.install(provider)
    for _,key in ipairs({"input_count","valid_options","run"}) do
        assert(type(provider[key])=="function","Missing generator provider method "..key)
    end
    default=provider
end
function Registry.current() return default end
return Registry
