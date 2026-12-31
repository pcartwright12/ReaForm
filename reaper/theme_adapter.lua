-- reaper/theme_adapter.lua
-- Reads the active REAPER theme palette, builds semantic UI tokens, and
-- derives hover/active/disabled variants for ImGui style application.
-- Requires: reaper/color_utils.lua
-- Safe to require outside REAPER: build_tokens and derive_missing_tokens work
-- without a reaper_api argument and will return fallback defaults.

local ColorUtils = require("reaper.color_utils")

local ThemeAdapter = {}

-- ─── REAPER theme-color sampling keys ────────────────────────────────────────
-- Each entry has the ini_key used with reaper.GetThemeColor and the semantic
-- token name(s) it anchors.  Keys that return -1 are skipped gracefully.

local SAMPLE_KEYS = {
    { key = "col_main_bg",       token = "window_bg"     },
    { key = "col_main_text",     token = "text"          },
    { key = "col_main_bg2",      token = "surface_bg_alt" },
    { key = "col_main_editbk",   token = "input_bg"      },
    { key = "col_buttonbg",      token = "button_bg"     },
    { key = "col_toolbar_frame", token = "border"        },
    { key = "col_seltrack",      token = "selection_bg"  },
    { key = "col_toolbar_text_on",token = "accent"        },
    { key = "col_cursor",        token = "cursor"        },
    { key = "col_playcursor",    token = "play"          },
    { key = "col_mi_fades",      token = "alert"         },
    { key = "col_tracklistbg",   token = "panel_bg"      },
}

-- ─── Default tokens (REAPER default light theme palette) ─────────────────────
-- Used as fallback when REAPER is unavailable or a key returns -1.
-- Values were sampled from the REAPER 7 "Default_5.0" theme.

local DEFAULT_TOKENS = {
    window_bg      = { r = 0.820, g = 0.827, b = 0.827, a = 1.0 },
    panel_bg       = { r = 0.855, g = 0.859, b = 0.859, a = 1.0 },
    surface_bg     = { r = 0.900, g = 0.902, b = 0.902, a = 1.0 },
    surface_bg_alt = { r = 0.788, g = 0.796, b = 0.796, a = 1.0 },
    frame_bg       = { r = 1.000, g = 1.000, b = 1.000, a = 1.0 },
    input_bg       = { r = 1.000, g = 1.000, b = 1.000, a = 1.0 },
    border         = { r = 0.600, g = 0.604, b = 0.604, a = 1.0 },
    text           = { r = 0.040, g = 0.040, b = 0.040, a = 1.0 },
    text_muted     = { r = 0.340, g = 0.340, b = 0.340, a = 1.0 },
    text_disabled  = { r = 0.520, g = 0.520, b = 0.520, a = 1.0 },
    button_bg      = { r = 0.769, g = 0.776, b = 0.776, a = 1.0 },
    button_text    = { r = 0.040, g = 0.040, b = 0.040, a = 1.0 },
    button_hover   = { r = 0.700, g = 0.710, b = 0.710, a = 1.0 },
    button_active  = { r = 0.620, g = 0.632, b = 0.632, a = 1.0 },
    header_bg      = { r = 0.740, g = 0.750, b = 0.750, a = 1.0 },
    header_hover   = { r = 0.690, g = 0.700, b = 0.700, a = 1.0 },
    header_active  = { r = 0.620, g = 0.632, b = 0.632, a = 1.0 },
    tab_bg         = { r = 0.200, g = 0.200, b = 0.200, a = 1.0 },
    tab_hover      = { r = 0.280, g = 0.280, b = 0.280, a = 1.0 },
    tab_active     = { r = 0.320, g = 0.320, b = 0.320, a = 1.0 },
    tab_unfocused  = { r = 0.160, g = 0.160, b = 0.160, a = 1.0 },
    tab_unfocused_active = { r = 0.240, g = 0.240, b = 0.240, a = 1.0 },
    title_bg       = { r = 0.200, g = 0.200, b = 0.200, a = 1.0 },
    title_bg_active = { r = 0.240, g = 0.240, b = 0.240, a = 1.0 },
    selection_bg   = { r = 0.259, g = 0.573, b = 0.847, a = 0.65 },
    selection_text = { r = 1.000, g = 1.000, b = 1.000, a = 1.0  },
    scrollbar_bg   = { r = 0.800, g = 0.805, b = 0.805, a = 1.0 },
    scrollbar_grab = { r = 0.620, g = 0.628, b = 0.628, a = 1.0 },
    separator      = { r = 0.580, g = 0.584, b = 0.584, a = 1.0 },
    accent         = { r = 0.259, g = 0.573, b = 0.847, a = 1.0 },
}

-- ─── Internal helpers ─────────────────────────────────────────────────────────

local function copy_defaults()
    local t = {}
    for k, v in pairs(DEFAULT_TOKENS) do
        t[k] = { r = v.r, g = v.g, b = v.b, a = v.a }
    end
    return t
end

-- Detect whether the token is a "dark" surface (for deriving text contrast).
local function is_dark(rgba)
    return ColorUtils.relative_luminance(rgba) < 0.35
end

-- ─── Public API ───────────────────────────────────────────────────────────────

-- Read raw theme-color values from REAPER.
-- reaper_api: the REAPER global table (may be nil outside REAPER).
-- Returns a table { key → native_integer } for each SAMPLE_KEYS entry that
-- returned a value other than -1.
function ThemeAdapter.read_reaper_theme(reaper_api)
    local sample = {}
    if type(reaper_api) ~= "table" or type(reaper_api.GetThemeColor) ~= "function" then
        return sample
    end
    for _, entry in ipairs(SAMPLE_KEYS) do
        local native = reaper_api.GetThemeColor(entry.key, 0)
        if math.type(native) == "integer" and native ~= -1 then
            sample[entry.token] = native
        end
    end

    return sample
end

-- Build a semantic token table from a raw theme sample.
-- theme_sample: result of read_reaper_theme (may be empty).
-- Returns a full token table; missing entries are filled from DEFAULT_TOKENS.
function ThemeAdapter.build_tokens(theme_sample, _options)
    theme_sample = type(theme_sample) == "table" and theme_sample or {}
    local tokens = copy_defaults()

    -- Apply any sampled values over the defaults.
    if type(theme_sample) == "table" then
        for token_name, native_color in pairs(theme_sample) do
            local rgba = ColorUtils.from_native(native_color)
            if tokens[token_name] ~= nil or token_name=="cursor" or token_name=="play" or token_name=="alert" then
                tokens[token_name] = rgba
            end
        end
    end

    -- Derive panel_bg from window_bg if not sampled.
    if theme_sample["panel_bg"] == nil then
        tokens.panel_bg = ColorUtils.lighten(tokens.window_bg, 0.03)
    end

    -- Sampled themes may mix dark panels with system-colored controls. ImGui
    -- shares one text color, so keep its surfaces in a compatible palette.
    local dark = is_dark(tokens.window_bg)
    local function surface(amount)
        return dark and ColorUtils.lighten(tokens.window_bg, amount) or ColorUtils.darken(tokens.window_bg, amount)
    end
    if theme_sample.input_bg == nil then tokens.input_bg = surface(0.04) end
    -- The legacy button key is pure green in several modern themes.
    if not theme_sample.button_bg or theme_sample.button_bg & 0xffffff == 0x00ff00 then
        tokens.button_bg = theme_sample.surface_bg_alt and tokens.surface_bg_alt or surface(0.08)
    end
    if not theme_sample.accent then tokens.accent = tokens.selection_bg end
    if not theme_sample.border then tokens.border=ColorUtils.lerp(tokens.text,tokens.window_bg,.7) end
    tokens.header_bg = surface(0.08)
    if ColorUtils.contrast_ratio(tokens.text, tokens.window_bg) < 4.5 then
        local black, white = { r = 0, g = 0, b = 0, a = 1 }, { r = 1, g = 1, b = 1, a = 1 }
        tokens.text = ColorUtils.contrast_ratio(black, tokens.window_bg) > ColorUtils.contrast_ratio(white, tokens.window_bg) and black or white
    end
    local function readable(background)
        for step = 0, 10 do
            local candidate = ColorUtils.lerp(background, tokens.window_bg, step / 10)
            if ColorUtils.contrast_ratio(tokens.text, candidate) >= 4.5 then return candidate end
        end
        return tokens.window_bg
    end
    for _, field in ipairs({ "panel_bg", "input_bg", "button_bg", "header_bg" }) do tokens[field] = readable(tokens[field]) end

    -- Derive surface_bg from input_bg / window_bg if not separately sampled.
    tokens.surface_bg = ColorUtils.lerp(tokens.window_bg, tokens.input_bg, 0.5)

    -- Derive frame_bg from input_bg.
    tokens.frame_bg = { r = tokens.input_bg.r, g = tokens.input_bg.g,
                        b = tokens.input_bg.b, a = tokens.input_bg.a }

    -- Derive text_muted and text_disabled from the text color.
    tokens.text_muted    = ColorUtils.lerp(tokens.text, tokens.window_bg, 0.42)
    tokens.text_disabled = ColorUtils.lerp(tokens.text, tokens.window_bg, 0.60)

    -- Derive button_text from general text unless explicitly sampled.
    if theme_sample["button_text"] == nil then
        tokens.button_text = { r = tokens.text.r, g = tokens.text.g,
                               b = tokens.text.b, a = tokens.text.a }
    end

    return tokens
end

-- Fill derived hover/active/disabled/alternate variants in-place.
-- Enriches the token table returned by build_tokens; also returns it.
function ThemeAdapter.derive_missing_tokens(tokens, _options)
    -- Button states
    tokens.button_hover  = ColorUtils.darken(tokens.button_bg, 0.07)
    tokens.button_active = ColorUtils.darken(tokens.button_bg, 0.14)

    -- Header states
    tokens.header_hover  = ColorUtils.darken(tokens.header_bg, 0.06)
    tokens.header_active = ColorUtils.darken(tokens.header_bg, 0.13)

    -- Tabs share the sampled text color, so their surfaces follow that palette.
    local tab_base = ColorUtils.lerp(tokens.window_bg, tokens.button_bg, 0.45)
    tokens.tab_bg = tab_base
    tokens.tab_hover          = ColorUtils.lighten(tab_base, 0.07)
    tokens.tab_active         = ColorUtils.lighten(tab_base, 0.12)
    tokens.tab_unfocused      = ColorUtils.darken(tab_base, 0.04)
    tokens.tab_unfocused_active = ColorUtils.lighten(tab_base, 0.04)

    -- Title bar mirrors tab strip.
    tokens.title_bg        = { r = tab_base.r, g = tab_base.g, b = tab_base.b, a = tab_base.a }
    tokens.title_bg_active = tokens.tab_active

    -- Hover/active derivation must also preserve label contrast in dark themes.
    for _, field in ipairs({ "button_hover", "button_active", "header_hover", "header_active",
        "tab_bg", "tab_hover", "tab_active", "tab_unfocused", "tab_unfocused_active", "title_bg", "title_bg_active" }) do
        if ColorUtils.contrast_ratio(tokens.text, tokens[field]) < 4.5 then tokens[field] = ColorUtils.lerp(tokens[field], tokens.window_bg, 0.8) end
    end

    -- Scrollbar derived from panel_bg.
    tokens.scrollbar_bg   = ColorUtils.darken(tokens.panel_bg, 0.04)
    tokens.scrollbar_grab = ColorUtils.darken(tokens.panel_bg, 0.16)

    -- Separator from border.
    tokens.separator = { r = tokens.border.r, g = tokens.border.g,
                         b = tokens.border.b, a = tokens.border.a }

    -- Surface alternating row
    tokens.surface_bg_alt = ColorUtils.darken(tokens.surface_bg, 0.04)

    -- Selection text: white on dark selections, text color on light ones.
    if is_dark(tokens.selection_bg) then
        tokens.selection_text = { r = 1, g = 1, b = 1, a = 1 }
    else
        tokens.selection_text = tokens.text
    end

    -- Accent inherits from selection_bg if not explicitly set.
    if tokens.accent == nil then
        tokens.accent = ColorUtils.with_alpha(tokens.selection_bg, 1.0)
    end

    local function visible(fg,bg,ratio)
        for i=0,10 do
            local v=ColorUtils.lerp(fg,tokens.text,i/10)
            if ColorUtils.contrast_ratio(v,bg)>=ratio then return v end
        end
        return tokens.text
    end
    tokens.accent=visible(tokens.accent,tokens.input_bg,3)
    tokens.selection_bg=ColorUtils.with_alpha(tokens.selection_bg,.48)
    tokens.scrollbar_grab=visible(tokens.scrollbar_grab,tokens.scrollbar_bg,3)
    tokens.text_muted=visible(tokens.text_muted,tokens.panel_bg,4.5)
    return tokens
end

-- Build a lightweight string signature from the primary sampled values for
-- cheap change-detection without hashing.  Returns an empty string when no
-- sample data is available.
function ThemeAdapter.get_theme_signature(theme_sample)
    if type(theme_sample) ~= "table" then
        return ""
    end
    local parts = {}
    for _, entry in ipairs(SAMPLE_KEYS) do
        parts[#parts + 1] = tostring(theme_sample[entry.token] or 0)
    end
    return table.concat(parts, "|")
end

-- Refresh the token set if the active REAPER theme has changed since the last
-- call.  Mutates state in place.
--
-- state:      { last_signature = nil, tokens = nil }  (created externally)
-- reaper_api: the REAPER global table (may be nil)
-- options:    optional table forwarded to build_tokens / derive_missing_tokens
--
-- Returns { changed = boolean, tokens = token_table }.
function ThemeAdapter.refresh_if_needed(state, reaper_api, options)
    local sample    = ThemeAdapter.read_reaper_theme(reaper_api)
    local signature = ThemeAdapter.get_theme_signature(sample)

    if signature == (state.last_signature or "") and state.tokens ~= nil then
        return { changed = false, tokens = state.tokens }
    end

    local tokens = ThemeAdapter.build_tokens(sample, options)
    ThemeAdapter.derive_missing_tokens(tokens, options)

    state.last_signature = signature
    state.tokens = tokens
    return { changed = true, tokens = tokens }
end

-- Build a fresh initial theme state table for use in an app.
function ThemeAdapter.new_state()
    return { last_signature = nil, tokens = nil }
end

-- Called before any ImGui frame operations, including on a live theme switch.
function ThemeAdapter.push_font(state,api,ctx)
    local path=rawget(api,"theme_path")
    if not path then return end
    local file=path()
    local legacy=api.binding_version=="0.9"
    if state.file~=file or state.context~=ctx then
        if state.font and state.context==ctx then api.ImGui_Detach(ctx,state.font) end
        state.file,state.context,state.font=file,ctx,nil
        local spec=require("reaper.theme_font").read(file)
        if spec then
            local flags=(spec.bold and api.ImGui_FontFlags_Bold() or 0) |
                (spec.italic and api.ImGui_FontFlags_Italic() or 0)
            local ok,font
            if legacy then ok,font=pcall(api.ImGui_CreateFont,spec.name,spec.size,flags)
            else ok,font=pcall(api.ImGui_CreateFont,spec.name,flags) end
            if ok and font then
                api.ImGui_Attach(ctx,font)
                state.font,state.size=font,spec.size
            end
        end
    end
    if state.font then
        if legacy then api.ImGui_PushFont(ctx,state.font)
        else api.ImGui_PushFont(ctx,state.font,state.size) end
        return true
    end
end

return ThemeAdapter
