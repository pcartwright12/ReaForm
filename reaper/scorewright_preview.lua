-- ScoreWright SDK v1. Draw cached images on the existing graph draw list so
-- notation never competes with the canvas for mouse or keyboard input.
local Score = {}
local width, height = 428, 144

function Score.available(api)
    return type(api.ScoreWright_GetAPIVersion) == "function" and api.ScoreWright_GetAPIVersion() == 1
end

local function check(api, result)
    if not result or result == 0 then error(api.ScoreWright_GetLastError(), 0) end
    return result
end

function Score.release(cache, api)
    if cache.id then
        api.ScoreWright_DestroyView(cache.id)
        cache.id = nil
    end
    cache.previous, cache.current = nil, nil
end

local function render(cache, api, notes)
    local rows, total = {}, 0
    for i, n in ipairs(notes) do
        if n.start >= 8 then break end
        if n.duration > 0 and n.start >= 0 and n.start + n.duration <= 4096 then
            -- Close short release gaps for engraving only. Keep larger rests.
            local next_start = notes[i + 1] and notes[i + 1].start or notes.duration
            local span = next_start - n.start
            local duration = n.duration
            if span > duration and duration + 1e-8 >= span * .9 and span - duration <= .2 + 1e-8 then
                duration = span
            end
            duration = math.min(duration, 8 - n.start)
            rows[#rows + 1] = "[" .. n.pitch .. "," .. string.format("%.17g", n.start):gsub(",", ".")
                .. "," .. string.format("%.17g", duration):gsub(",", ".") .. "]"
            total = total + n.pitch
        end
    end
    if #rows == 0 then return end
    -- Reuse one scratch view so ScoreWright keeps its font atlas loaded.
    cache.id = cache.id or check(api, api.ScoreWright_CreateView())
    local id = cache.id
    check(api, api.ScoreWright_SetNotation(id, total / #rows < 58 and "bass" or "treble", notes.key_signature or "C", "4/4"))
    check(api, api.ScoreWright_SetNotes(id, "[" .. table.concat(rows, ",") .. "]"))
    check(api, api.ScoreWright_Render(id, width, height, 1.06, 0, 0))
    local pixels = api.new_array(width * height)
    check(api, api.ScoreWright_CopyRows(id, 0, height, pixels))
    -- Convert black ink on paper into a tintable transparent mask.
    local mask = pixels.table()
    for i, pixel in ipairs(mask) do mask[i] = 0xffffff00 | (255 - ((pixel >> 8) & 255)) end
    pixels.copy(mask)
    local texture = api.ImGui_CreateImageFromSize(width, height)
    api.ImGui_Image_SetPixels_Array(texture, 0, 0, width, height, pixels)
    return texture
end

function Score.begin_frame(cache)
    cache.previous, cache.current, cache.remaining = cache.current or {}, {}, 2
end

function Score.image(cache, api, notes)
    if not notes or #notes == 0 then return end
    local key = notes.key
    local entry = cache.current[key] or cache.previous[key]
    if entry and entry.image and not api.ImGui_ValidatePtr(entry.image, "ImGui_Image*") then entry = nil end
    if not entry and cache.remaining > 0 then
        cache.remaining = cache.remaining - 1
        local ok, result = pcall(render, cache, api, notes)
        entry = {}
        if ok then entry.image = result else entry.error = tostring(result) end
    end
    cache.current[key] = entry
    if entry then return entry.image, entry.error end
end
return Score
