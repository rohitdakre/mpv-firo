-- anime4k_toggle.lua
-- Toggles Anime4K upscaling shaders on/off and switches between official presets.
-- Integrates with uosc's controls bar (anime4k@anime4k_toggle) and menu.conf (user-data/anime4k*).

local utils = require "mp.utils"
local msg   = require "mp.msg"

local PRESETS = {
    ["a-hq"] = {
        label = "Mode A (HQ)",
        shaders = {
            "~~/shaders/Anime4K_Clamp_Highlights.glsl",
            "~~/shaders/Anime4K_Restore_CNN_VL.glsl",
            "~~/shaders/Anime4K_Upscale_CNN_x2_VL.glsl",
            "~~/shaders/Anime4K_AutoDownscalePre_x2.glsl",
            "~~/shaders/Anime4K_AutoDownscalePre_x4.glsl",
            "~~/shaders/Anime4K_Upscale_CNN_x2_M.glsl",
        },
    },
    ["b-hq"] = {
        label = "Mode B (HQ)",
        shaders = {
            "~~/shaders/Anime4K_Clamp_Highlights.glsl",
            "~~/shaders/Anime4K_Restore_CNN_Soft_VL.glsl",
            "~~/shaders/Anime4K_Upscale_CNN_x2_VL.glsl",
            "~~/shaders/Anime4K_AutoDownscalePre_x2.glsl",
            "~~/shaders/Anime4K_AutoDownscalePre_x4.glsl",
            "~~/shaders/Anime4K_Upscale_CNN_x2_M.glsl",
        },
    },
    ["c-hq"] = {
        label = "Mode C (HQ)",
        shaders = {
            "~~/shaders/Anime4K_Clamp_Highlights.glsl",
            "~~/shaders/Anime4K_Upscale_Denoise_CNN_x2_VL.glsl",
            "~~/shaders/Anime4K_AutoDownscalePre_x2.glsl",
            "~~/shaders/Anime4K_AutoDownscalePre_x4.glsl",
            "~~/shaders/Anime4K_Upscale_CNN_x2_M.glsl",
        },
    },
    ["a-fast"] = {
        label = "Mode A (Fast)",
        shaders = {
            "~~/shaders/Anime4K_Clamp_Highlights.glsl",
            "~~/shaders/Anime4K_Restore_CNN_M.glsl",
            "~~/shaders/Anime4K_Upscale_CNN_x2_M.glsl",
            "~~/shaders/Anime4K_AutoDownscalePre_x2.glsl",
            "~~/shaders/Anime4K_AutoDownscalePre_x4.glsl",
            "~~/shaders/Anime4K_Upscale_CNN_x2_S.glsl",
        },
    },
    ["b-fast"] = {
        label = "Mode B (Fast)",
        shaders = {
            "~~/shaders/Anime4K_Clamp_Highlights.glsl",
            "~~/shaders/Anime4K_Restore_CNN_Soft_M.glsl",
            "~~/shaders/Anime4K_Upscale_CNN_x2_M.glsl",
            "~~/shaders/Anime4K_AutoDownscalePre_x2.glsl",
            "~~/shaders/Anime4K_AutoDownscalePre_x4.glsl",
            "~~/shaders/Anime4K_Upscale_CNN_x2_S.glsl",
        },
    },
    ["c-fast"] = {
        label = "Mode C (Fast)",
        shaders = {
            "~~/shaders/Anime4K_Clamp_Highlights.glsl",
            "~~/shaders/Anime4K_Upscale_Denoise_CNN_x2_M.glsl",
            "~~/shaders/Anime4K_AutoDownscalePre_x2.glsl",
            "~~/shaders/Anime4K_AutoDownscalePre_x4.glsl",
            "~~/shaders/Anime4K_Upscale_CNN_x2_S.glsl",
        },
    },
}

local PRESET_ORDER = { "a-hq", "b-hq", "c-hq", "a-fast", "b-fast", "c-fast" }

local enabled = false
local active_preset = "a-hq"

local SYSTEM_SHADER_DIRS = {
    "/usr/share/anime4k/Restore",
    "/usr/share/anime4k/Upscale",
    "/usr/share/anime4k/Upscale+Denoise",
    "/usr/share/anime4k/Deblur",
    "/usr/share/anime4k/Denoise",
    "/usr/share/anime4k/Experimental-Effects",
    "/usr/share/anime4k",
}

local function is_file(path)
    local info = utils.file_info(path)
    return info ~= nil and info.is_file == true
end

local function resolve_shader_path(shader_spec)
    local expanded = mp.command_native({ "expand-path", shader_spec })
    if is_file(expanded) then
        return shader_spec
    end
    local filename = shader_spec:match("([^/\\]+)$")
    if filename and package.config:sub(1, 1) ~= "\\" then
        for _, dir in ipairs(SYSTEM_SHADER_DIRS) do
            local candidate = utils.join_path(dir, filename)
            if is_file(candidate) then
                return candidate
            end
        end
    end
    return nil, expanded
end

local function resolve_shaders(list)
    local resolved = {}
    for _, s in ipairs(list) do
        local path, missing = resolve_shader_path(s)
        if not path then
            return nil, missing
        end
        resolved[#resolved + 1] = path
    end
    return resolved
end

local function sync_state(show_osd)
    local val = enabled and "yes" or "no"
    mp.set_property("user-data/anime4k", val)
    mp.set_property("user-data/anime4k-mode", enabled and active_preset or "off")
    mp.commandv("script-message-to", "uosc", "set", "anime4k", val)
    if show_osd then
        if enabled then
            mp.osd_message("Anime4K Shaders: " .. PRESETS[active_preset].label, 2)
        else
            mp.osd_message("Anime4K Shaders: OFF", 2)
        end
    end
end

local function apply_preset(preset_id, show_osd)
    if preset_id == "off" then
        mp.commandv("change-list", "glsl-shaders", "clr", "")
        enabled = false
        sync_state(show_osd)
        return
    end

    local preset = PRESETS[preset_id] or PRESETS["a-hq"]
    local resolved_id = PRESETS[preset_id] and preset_id or "a-hq"
    local resolved, missing = resolve_shaders(preset.shaders)
    if not resolved then
        enabled = false
        local is_win = (mp.get_property_native("platform") == "windows")
            or (package.config:sub(1, 1) == "\\")
        local hint = is_win and "run upgrade.ps1" or "run upgrade.sh or install anime4k-git from AUR"
        mp.osd_message("Anime4K shaders not found (" .. hint .. ")", 3)
        msg.warn("anime4k_toggle: missing shader file: " .. tostring(missing))
        sync_state(false)
        return
    end

    active_preset = resolved_id
    mp.set_property_native("glsl-shaders", resolved)
    enabled = true
    sync_state(show_osd)
end

-- Handle uosc CycleButton clicks: script-message-to anime4k_toggle set anime4k yes|no
mp.register_script_message("set", function(prop, val)
    if prop ~= "anime4k" then return end
    if val == "yes" or val == "true" then
        apply_preset(active_preset, true)
    else
        apply_preset("off", true)
    end
end)

-- Handle menu.conf preset selection: script-message-to anime4k_toggle set-preset <id>
mp.register_script_message("set-preset", function(preset_id)
    apply_preset(preset_id, true)
end)

mp.add_key_binding(nil, "toggle", function()
    apply_preset(enabled and "off" or active_preset, true)
end)

mp.add_key_binding(nil, "cycle-preset", function()
    if not enabled then
        apply_preset(PRESET_ORDER[1], true)
        return
    end
    for i, id in ipairs(PRESET_ORDER) do
        if id == active_preset then
            local next_id = PRESET_ORDER[i + 1] or "off"
            apply_preset(next_id, true)
            return
        end
    end
    apply_preset("off", true)
end)

-- Initialize state for uosc and menu.conf
sync_state(false)
