-- anime4k_toggle.lua
-- Toggles Anime4K HQ upscaling shaders on/off.
-- Integrates with uosc's controls bar (anime4k@anime4k_toggle) and menu.conf (user-data/anime4k).

local utils = require "mp.utils"
local msg   = require "mp.msg"

local SHADERS = {
    "~~/shaders/Anime4K_Clamp_Highlights.glsl",
    "~~/shaders/Anime4K_Restore_CNN_VL.glsl",
    "~~/shaders/Anime4K_Upscale_CNN_x2_VL.glsl",
    "~~/shaders/Anime4K_AutoDownscalePre_x2.glsl",
    "~~/shaders/Anime4K_AutoDownscalePre_x4.glsl",
    "~~/shaders/Anime4K_Upscale_CNN_x2_M.glsl",
}

local enabled = false

local function shaders_installed()
    for _, s in ipairs(SHADERS) do
        local expanded = mp.command_native({ "expand-path", s })
        local info = utils.file_info(expanded)
        if not info or not info.is_file then
            return false, expanded
        end
    end
    return true
end

local function sync_state(show_osd)
    local val = enabled and "yes" or "no"
    mp.set_property("user-data/anime4k", val)
    mp.commandv("script-message-to", "uosc", "set", "anime4k", val)
    if show_osd then
        mp.osd_message("Anime4K Shaders: " .. (enabled and "ON" or "OFF"), 2)
    end
end

local function set_shaders(want_enabled, show_osd)
    if want_enabled then
        local ok, missing = shaders_installed()
        if not ok then
            enabled = false
            mp.osd_message("Anime4K shaders not found (run upgrade.ps1)", 3)
            msg.warn("anime4k_toggle: missing shader file: " .. tostring(missing))
            sync_state(false)
            return
        end
        mp.commandv("change-list", "glsl-shaders", "set", table.concat(SHADERS, ";"))
        enabled = true
    else
        mp.commandv("change-list", "glsl-shaders", "clr", "")
        enabled = false
    end
    sync_state(show_osd)
end

-- Handle uosc CycleButton clicks: script-message-to anime4k_toggle set anime4k yes|no
mp.register_script_message("set", function(prop, val)
    if prop ~= "anime4k" then return end
    set_shaders(val == "yes" or val == "true", true)
end)

-- Handle menu.conf / keybinding toggle
mp.add_key_binding(nil, "toggle", function()
    set_shaders(not enabled, true)
end)

-- Initialize state for uosc and menu.conf
sync_state(false)
