-- reaper/color_utils.lua
-- Pure color math utilities for the ReaForm GUI.
-- No REAPER or ImGui dependency; safe to require outside REAPER for tests.

local ColorUtils = {}

-- Convert a REAPER native COLORREF (Windows 0x00BBGGRR format) to an RGBA
-- table with components in [0, 1].  Returns black/opaque on invalid input.
function ColorUtils.from_native(native_color)
    -- REAPER can return signed colors with theme flags in the high byte.
    -- Only -1 means unavailable; RGB is always in the low 24 bits.
    if math.type(native_color) ~= "integer" or native_color == -1 then
        return { r = 0.0, g = 0.0, b = 0.0, a = 1.0 }
    end
    return {
        r = (native_color & 0xFF) / 255.0,
        g = ((native_color >> 8) & 0xFF) / 255.0,
        b = ((native_color >> 16) & 0xFF) / 255.0,
        a = 1.0,
    }
end

-- Pack an RGBA table into an unsigned 32-bit integer in 0xRRGGBBAA order,
-- as expected by reaper.ImGui_PushStyleColor.
function ColorUtils.to_imgui_u32(rgba)
    local r = math.max(0, math.min(255, math.floor((rgba.r or 0) * 255 + 0.5)))
    local g = math.max(0, math.min(255, math.floor((rgba.g or 0) * 255 + 0.5)))
    local b = math.max(0, math.min(255, math.floor((rgba.b or 0) * 255 + 0.5)))
    local a = math.max(0, math.min(255, math.floor((rgba.a or 1) * 255 + 0.5)))
    return (r << 24) | (g << 16) | (b << 8) | a
end

-- Return a new RGBA table with luminance increased by amount (0–1).
function ColorUtils.lighten(rgba, amount)
    local t = amount or 0.1
    return {
        r = math.min(1.0, (rgba.r or 0) + t),
        g = math.min(1.0, (rgba.g or 0) + t),
        b = math.min(1.0, (rgba.b or 0) + t),
        a = rgba.a or 1.0,
    }
end

-- Return a new RGBA table with luminance decreased by amount (0–1).
function ColorUtils.darken(rgba, amount)
    local t = amount or 0.1
    return {
        r = math.max(0.0, (rgba.r or 0) - t),
        g = math.max(0.0, (rgba.g or 0) - t),
        b = math.max(0.0, (rgba.b or 0) - t),
        a = rgba.a or 1.0,
    }
end

-- Return a new RGBA table with the alpha channel replaced.
function ColorUtils.with_alpha(rgba, alpha)
    return {
        r = rgba.r or 0.0,
        g = rgba.g or 0.0,
        b = rgba.b or 0.0,
        a = alpha or 1.0,
    }
end

-- Linear interpolation between two RGBA tables.
-- t = 0 returns a copy of a; t = 1 returns a copy of b.
function ColorUtils.lerp(a, b, t)
    t = math.max(0.0, math.min(1.0, t or 0.0))
    local inv = 1.0 - t
    return {
        r = (a.r or 0.0) * inv + (b.r or 0.0) * t,
        g = (a.g or 0.0) * inv + (b.g or 0.0) * t,
        b = (a.b or 0.0) * inv + (b.b or 0.0) * t,
        a = (a.a or 1.0) * inv + (b.a or 1.0) * t,
    }
end

-- Compute relative luminance (WCAG 2.1) for contrast-ratio calculations.
-- Returns a value in [0, 1] where 0 = black, 1 = white.
function ColorUtils.relative_luminance(rgba)
    local function linearize(c)
        if c <= 0.04045 then
            return c / 12.92
        end
        return ((c + 0.055) / 1.055) ^ 2.4
    end
    return 0.2126 * linearize(rgba.r or 0.0)
        + 0.7152 * linearize(rgba.g or 0.0)
        + 0.0722 * linearize(rgba.b or 0.0)
end

-- WCAG 2.1 contrast ratio between two RGBA colors (ignores alpha).
-- Returns a ratio >= 1.0; 4.5+ passes AA, 7.0+ passes AAA.
function ColorUtils.contrast_ratio(fg, bg)
    local l1 = ColorUtils.relative_luminance(fg)
    local l2 = ColorUtils.relative_luminance(bg)
    local lighter = math.max(l1, l2)
    local darker  = math.min(l1, l2)
    return (lighter + 0.05) / (darker + 0.05)
end

-- Return a copy of rgba with each channel clamped to [0, 1].
function ColorUtils.clamp(rgba)
    return {
        r = math.max(0.0, math.min(1.0, rgba.r or 0.0)),
        g = math.max(0.0, math.min(1.0, rgba.g or 0.0)),
        b = math.max(0.0, math.min(1.0, rgba.b or 0.0)),
        a = math.max(0.0, math.min(1.0, rgba.a or 1.0)),
    }
end

return ColorUtils
