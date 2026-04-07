-- Right-click menu: OSC re-enables its forced "input" section when the bar shows,
-- which normally steals MBTN_RIGHT. Re-push our forced section so RMB keeps working.
-- Opens OSD menu from menu.conf (load-context-menu=yes), else select/menu.

local RMB_SECTION = "input_forced_z_rmb_context_menu"

local function menu_has_items()
    local md = mp.get_property_native("menu-data")
    return type(md) == "table" and md[1] ~= nil
end

local function on_rmb(e)
    if e.event == "up" then
        if mp.get_property_native("load-context-menu") then
            mp.command_native({ "script-message-to", "context_menu", "select" })
        end
        return
    end
    if e.event ~= "down" and e.event ~= "press" then
        return
    end
    if mp.get_property_native("load-context-menu") and menu_has_items() then
        mp.command_native({ "script-message-to", "context_menu", "open" })
    else
        mp.command("script-binding select/menu")
    end
end

mp.add_forced_key_binding("MBTN_RIGHT", "z-rmb-context-menu", on_rmb, {
    complex = true,
    repeatable = false,
})

-- OSC re-enables its forced "input" when the bar appears; refresh ours periodically
-- so MBTN_RIGHT is not stuck on a dead OSC handler (cheap: enable-section is idempotent).
mp.add_periodic_timer(0.2, function()
    pcall(function()
        mp.command_native({
            "enable-section",
            RMB_SECTION,
            "allow-hide-cursor+allow-vo-dragging",
        })
    end)
end)
