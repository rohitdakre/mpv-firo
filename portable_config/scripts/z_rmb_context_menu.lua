-- Right-click menu: opens OSD menu from menu.conf (load-context-menu=yes), else select/menu.
-- Uses a normal (non-forced) binding so uosc elements that handle secondary_click
-- (e.g. Volume right-click mute) keep priority while hovered.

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

mp.add_key_binding("MBTN_RIGHT", "z-rmb-context-menu", on_rmb, {
    complex = true,
    repeatable = false,
})
