-- reaper/imgui_style.lua
-- Maps semantic theme tokens into ReaImGui PushStyleColor / PushStyleVar calls.
-- All pushes are performed per-frame and must be matched with Pop calls.
-- Requires: reaper/color_utils.lua
-- Requires ReaImGui 0.8+ (REAPER 6.44+ compatible extension).

local ColorUtils = require("reaper.color_utils")

local ImGuiStyle = {}

-- ─── Internal helpers ─────────────────────────────────────────────────────────

-- Pack a token table entry as an ImGui u32 RGBA integer.
-- Accepts an optional alpha override.
local function u32(token, alpha_override)
    if token == nil then
        return ColorUtils.to_imgui_u32({ r = 0, g = 0, b = 0, a = 1 })
    end
    if alpha_override ~= nil then
        return ColorUtils.to_imgui_u32(ColorUtils.with_alpha(token, alpha_override))
    end
    return ColorUtils.to_imgui_u32(token)
end

-- ─── Style var metrics ────────────────────────────────────────────────────────

-- Compact, REAPER-like spacing and rounding values.
-- Returned as a plain table; used by apply_context_defaults.
function ImGuiStyle.get_compact_metrics()
    return {
        window_rounding   = 2.0,
        child_rounding    = 2.0,
        popup_rounding    = 3.0,
        frame_rounding    = 2.0,
        grab_rounding     = 2.0,
        tab_rounding      = 2.0,
        scrollbar_rounding = 3.0,
        window_border_size = 1.0,
        frame_border_size  = 1.0,
        child_border_size  = 1.0,
        popup_border_size  = 1.0,
        scrollbar_size     = 12.0,
        grab_min_size      = 8.0,
        frame_padding_x    = 6.0,
        frame_padding_y    = 3.0,
        item_spacing_x     = 6.0,
        item_spacing_y     = 4.0,
        item_inner_spacing_x = 4.0,
        item_inner_spacing_y = 4.0,
        cell_padding_x     = 4.0,
        cell_padding_y     = 2.0,
        indent_spacing     = 16.0,
    }
end

-- ─── Public API ───────────────────────────────────────────────────────────────

-- Push compact REAPER-like style variables onto the ImGui style stack.
-- Returns the number of vars pushed; caller must call
--   reaper.ImGui_PopStyleVar(ctx, n)
-- after the frame content is drawn.
function ImGuiStyle.apply_context_defaults(ctx, reaper_api)
    local m = ImGuiStyle.get_compact_metrics()
    local pushed = 0

    local function push_scalar(var_fn, val)
        reaper_api.ImGui_PushStyleVar(ctx, var_fn(), val)
        pushed = pushed + 1
    end

    local function push_vec2(var_fn, x, y)
        reaper_api.ImGui_PushStyleVar(ctx, var_fn(), x, y)
        pushed = pushed + 1
    end

    push_scalar(reaper_api.ImGui_StyleVar_WindowRounding,    m.window_rounding)
    push_scalar(reaper_api.ImGui_StyleVar_ChildRounding,     m.child_rounding)
    push_scalar(reaper_api.ImGui_StyleVar_PopupRounding,     m.popup_rounding)
    push_scalar(reaper_api.ImGui_StyleVar_FrameRounding,     m.frame_rounding)
    push_scalar(reaper_api.ImGui_StyleVar_GrabRounding,      m.grab_rounding)
    push_scalar(reaper_api.ImGui_StyleVar_TabRounding,       m.tab_rounding)
    push_scalar(reaper_api.ImGui_StyleVar_ScrollbarRounding, m.scrollbar_rounding)
    push_scalar(reaper_api.ImGui_StyleVar_WindowBorderSize,  m.window_border_size)
    push_scalar(reaper_api.ImGui_StyleVar_FrameBorderSize,   m.frame_border_size)
    push_scalar(reaper_api.ImGui_StyleVar_ChildBorderSize,   m.child_border_size)
    push_scalar(reaper_api.ImGui_StyleVar_PopupBorderSize,   m.popup_border_size)
    push_scalar(reaper_api.ImGui_StyleVar_ScrollbarSize,     m.scrollbar_size)
    push_scalar(reaper_api.ImGui_StyleVar_GrabMinSize,       m.grab_min_size)
    push_scalar(reaper_api.ImGui_StyleVar_IndentSpacing,     m.indent_spacing)
    push_vec2(reaper_api.ImGui_StyleVar_FramePadding,        m.frame_padding_x,       m.frame_padding_y)
    push_vec2(reaper_api.ImGui_StyleVar_ItemSpacing,         m.item_spacing_x,        m.item_spacing_y)
    push_vec2(reaper_api.ImGui_StyleVar_ItemInnerSpacing,    m.item_inner_spacing_x,  m.item_inner_spacing_y)
    push_vec2(reaper_api.ImGui_StyleVar_CellPadding,         m.cell_padding_x,        m.cell_padding_y)

    return pushed
end

-- Push all theme token colors onto the ImGui style color stack.
-- tokens: semantic token table from ThemeAdapter.build_tokens +
--         ThemeAdapter.derive_missing_tokens.
-- Returns the number of colors pushed; caller must call
--   reaper.ImGui_PopStyleColor(ctx, n)
-- after the frame content is drawn.
function ImGuiStyle.apply_theme_tokens(ctx, reaper_api, tokens)
    if tokens == nil then
        return 0
    end

    -- Build the ordered list of (col_fn, rgba) pairs.
    -- col_fn is a zero-arg function that returns the ImGui_Col_* constant.
    local mappings = {
        -- Window chrome
        { reaper_api.ImGui_Col_WindowBg,          tokens.window_bg                       },
        { reaper_api.ImGui_Col_ChildBg,            tokens.panel_bg                        },
        { reaper_api.ImGui_Col_PopupBg,            tokens.panel_bg                        },

        -- Borders and separators
        { reaper_api.ImGui_Col_Border,             tokens.border                          },
        { reaper_api.ImGui_Col_BorderShadow,       ColorUtils.with_alpha(tokens.border, 0.0) },
        { reaper_api.ImGui_Col_Separator,          tokens.separator                       },
        { reaper_api.ImGui_Col_SeparatorHovered,   tokens.header_hover                    },
        { reaper_api.ImGui_Col_SeparatorActive,    tokens.header_active                   },

        -- Text
        { reaper_api.ImGui_Col_Text,               tokens.text                            },
        { reaper_api.ImGui_Col_TextDisabled,       tokens.text_disabled                   },

        -- Frame / input backgrounds
        { reaper_api.ImGui_Col_FrameBg,            tokens.input_bg                        },
        { reaper_api.ImGui_Col_FrameBgHovered,     ColorUtils.darken(tokens.surface_bg, 0.05) },
        { reaper_api.ImGui_Col_FrameBgActive,      ColorUtils.darken(tokens.surface_bg, 0.10) },

        -- Title bar (mirrors dark tab strip)
        { reaper_api.ImGui_Col_TitleBg,            tokens.title_bg                        },
        { reaper_api.ImGui_Col_TitleBgActive,      tokens.title_bg_active                 },
        { reaper_api.ImGui_Col_TitleBgCollapsed,   tokens.tab_unfocused                   },

        -- Menu bar
        { reaper_api.ImGui_Col_MenuBarBg,          tokens.header_bg                       },

        -- Scrollbar
        { reaper_api.ImGui_Col_ScrollbarBg,        tokens.scrollbar_bg                    },
        { reaper_api.ImGui_Col_ScrollbarGrab,      tokens.scrollbar_grab                  },
        { reaper_api.ImGui_Col_ScrollbarGrabHovered, ColorUtils.darken(tokens.scrollbar_grab, 0.07) },
        { reaper_api.ImGui_Col_ScrollbarGrabActive,  ColorUtils.darken(tokens.scrollbar_grab, 0.15) },

        -- Buttons
        { reaper_api.ImGui_Col_Button,             tokens.button_bg                       },
        { reaper_api.ImGui_Col_ButtonHovered,      tokens.button_hover                    },
        { reaper_api.ImGui_Col_ButtonActive,       tokens.button_active                   },

        -- Selectable / list headers
        { reaper_api.ImGui_Col_Header,             tokens.header_bg                       },
        { reaper_api.ImGui_Col_HeaderHovered,      tokens.header_hover                    },
        { reaper_api.ImGui_Col_HeaderActive,       tokens.header_active                   },

        -- Tabs
        { reaper_api.ImGui_Col_Tab,                tokens.tab_bg                          },
        { reaper_api.ImGui_Col_TabHovered,         tokens.tab_hover                       },
        { reaper_api.ImGui_Col_TabSelected or reaper_api.ImGui_Col_TabActive, tokens.tab_active },
        { reaper_api.ImGui_Col_TabDimmed or reaper_api.ImGui_Col_TabUnfocused, tokens.tab_unfocused },
        { reaper_api.ImGui_Col_TabDimmedSelected or reaper_api.ImGui_Col_TabUnfocusedActive, tokens.tab_unfocused_active },

        -- Selection and interactive highlights
        { reaper_api.ImGui_Col_TextSelectedBg,     tokens.selection_bg                    },
        { reaper_api.ImGui_Col_NavCursor or reaper_api.ImGui_Col_NavHighlight, ColorUtils.with_alpha(tokens.accent, 0.8) },

        -- Resize grips (keep minimal)
        { reaper_api.ImGui_Col_ResizeGrip,         ColorUtils.with_alpha(tokens.border, 0.4) },
        { reaper_api.ImGui_Col_ResizeGripHovered,  ColorUtils.with_alpha(tokens.border, 0.7) },
        { reaper_api.ImGui_Col_ResizeGripActive,   tokens.accent                          },

        -- Check mark and slider (accent color)
        { reaper_api.ImGui_Col_CheckMark,          tokens.accent                          },
        { reaper_api.ImGui_Col_SliderGrab,         tokens.accent                          },
        { reaper_api.ImGui_Col_SliderGrabActive,   ColorUtils.darken(tokens.accent, 0.1)  },

        -- Table
        { reaper_api.ImGui_Col_TableHeaderBg,      tokens.header_bg                       },
        { reaper_api.ImGui_Col_TableBorderStrong,  tokens.border                          },
        { reaper_api.ImGui_Col_TableBorderLight,   ColorUtils.with_alpha(tokens.border, 0.5) },
        { reaper_api.ImGui_Col_TableRowBg,         ColorUtils.with_alpha(tokens.surface_bg, 0.0) },
        { reaper_api.ImGui_Col_TableRowBgAlt,      ColorUtils.with_alpha(tokens.surface_bg_alt, 0.5) },

        -- Modal dim overlay
        { reaper_api.ImGui_Col_ModalWindowDimBg,   { r = 0, g = 0, b = 0, a = 0.35 }     },
    }

    local pushed = 0
    for _, pair in ipairs(mappings) do
        local col_fn = pair[1]
        local rgba   = pair[2]
        if type(col_fn) == "function" and rgba ~= nil then
            reaper_api.ImGui_PushStyleColor(ctx, col_fn(), u32(rgba))
            pushed = pushed + 1
        end
    end

    return pushed
end

return ImGuiStyle
