-- Offline native smoke test. Run in a separate instance.
local root=debug.getinfo(1,"S").source:sub(2):gsub("\\","/"):match("^(.*)/scripts/")
package.path=root.."/?.lua;"..package.path
local f=assert(io.open(root.."/output/theme-check.txt","w"))
local function log(...) f:write(table.concat({...}," "),"\n");f:flush() end
local start=reaper.time_precise()
local function check()
    local path=reaper.GetLastColorThemeFile()
    local spec=assert(require("reaper.theme_font").read(path))
    log(spec.name,spec.size)
    local api=require("reaper.imgui_api")
    local mermaid=assert(require("reaper.pipeline_graph").load().data)
    for _,name in ipairs({"composition_main","pipeline_main","gui_imgui"}) do
        log(name)
        local gui=require("reaper."..name)
        local host=api.load(reaper,name=="gui_imgui" and "0.9" or "0.10")
        local app=assert(gui.create_app({api=host,example="graph",load=false,autosave=false}).data)
        app.ctx,app.api,app.mermaid=host.ImGui_CreateContext("Check "..name),host,mermaid
        local original=host.ImGui_Begin
        host.ImGui_Begin=function(ctx,...)
            local visible,open=original(ctx,...)
            assert(visible)
            local state=app.theme or app.theme_state
            assert(state.font and host.ImGui_GetFont(ctx)==state.font)
            assert(host.ImGui_GetStyleColor(ctx,host.ImGui_Col_WindowBg())==
                require("reaper.color_utils").to_imgui_u32(state.tokens.window_bg))
            local bg=host.GetThemeColor("col_main_bg",0)
            assert(bg~=-1 and host.ImGui_GetStyleColor(ctx,host.ImGui_Col_WindowBg())==
                require("reaper.color_utils").to_imgui_u32(require("reaper.color_utils").from_native(bg)))
            log("font and colors",host.ImGui_GetFontSize(ctx),string.format("%06x",bg & 0xffffff))
            return visible,open
        end
        gui.render_frame(app)
    end
    log("PASS")
end
local function tick()
    if reaper.time_precise()-start<2 then reaper.defer(tick);return end
    local ok,err=xpcall(check,debug.traceback)
    if not ok then log("FAIL",err) end
    f:close()
end
tick()
