-- recent_files.lua
-- Tracks the last 10 played files and shows them in a persistent OSD overlay.
-- Auto-loads the last played video when mpv starts idle (no file argument).
-- Keybinding: Ctrl+R  →  toggle recent-files menu
-- History stored in: portable_config/recent_files.json

local utils = require "mp.utils"
local msg   = require "mp.msg"

-- ── Config ─────────────────────────────────────────────────────────────────────
local MAX_ENTRIES      = 10
local MENU_KEY         = "ctrl+r"
local AUTO_RESUME_LAST = true   -- auto-open the most recent video on idle startup
-- ───────────────────────────────────────────────────────────────────────────────

-- Resolve history file path (same folder as mpv.conf)
local config_dir = mp.find_config_file("mpv.conf")
if config_dir then
    config_dir = config_dir:match("^(.*)[/\\][^/\\]+$")
else
    config_dir = mp.get_property("working-directory")
end
local history_file = utils.join_path(config_dir, "recent_files.json")

-- ── Persistence ─────────────────────────────────────────────────────────────────
local function load_history()
    local f = io.open(history_file, "r")
    if not f then return {} end
    local raw = f:read("*a")
    f:close()
    if raw:match("^%s*$") then return {} end
    local parsed, err = utils.parse_json(raw)
    if not parsed or type(parsed) ~= "table" then
        msg.warn("recent_files: failed to parse history JSON"
                 .. (err and (": " .. err) or "") .. " — starting fresh")
        return {}
    end
    -- Keep only valid, non-corrupted string entries
    local clean = {}
    for _, entry in ipairs(parsed) do
        if type(entry) == "string"
           and entry ~= ""
           and not entry:find("\0")          -- leaked null-byte sentinel
           and not entry:find("BACKSLASH")   -- leaked sentinel text
        then
            clean[#clean + 1] = entry
        end
    end
    return clean
end

local function save_history(list)
    local f = io.open(history_file, "w")
    if not f then
        msg.warn("recent_files: cannot write to " .. history_file)
        return
    end
    f:write(utils.format_json(list) .. "\n")
    f:close()
end

-- ── History management ───────────────────────────────────────────────────────────
local history = load_history()

local function is_url(path)
    return path:match("^%a[%w+.-]*://") ~= nil
end

local function is_playable_entry(path)
    if not path or path == "" then return false end
    if path:match("^av://") then return false end
    if is_url(path) then return true end
    local info = utils.file_info(path)
    return info ~= nil and info.is_file == true
end

local function add_to_history(path)
    if not path or path == "" or path:match("^av://") then return end
    for i = #history, 1, -1 do
        if history[i] == path then table.remove(history, i) end
    end
    table.insert(history, 1, path)
    while #history > MAX_ENTRIES do table.remove(history) end
    save_history(history)
end

mp.register_event("file-loaded", function()
    local path = mp.get_property("path")
    add_to_history(path)
end)

-- ── Auto-resume last video on idle startup ──────────────────────────────────────
if AUTO_RESUME_LAST then
    local startup_checked = false
    local function try_auto_resume()
        if startup_checked then return end
        startup_checked = true
        -- Only auto-open when mpv was launched with no file/playlist argument
        if not mp.get_property_native("idle-active") then return end
        if mp.get_property_number("playlist-count", 0) > 0 then return end
        if mp.get_property("path") ~= nil then return end

        for _, path in ipairs(history) do
            if is_playable_entry(path) then
                msg.info("recent_files: auto-resuming last video: " .. path)
                mp.commandv("loadfile", path, "replace")
                return
            end
        end
        msg.info("recent_files: no accessible recent video to auto-resume")
    end

    -- Cancel auto-resume immediately if a file starts loading from CLI/drop
    mp.register_event("start-file", function()
        startup_checked = true
    end)

    -- Wait briefly for mpv to finish parsing CLI/playlist startup state
    mp.add_timeout(0.15, try_auto_resume)
end

-- ── OSD overlay (persistent — not affected by osd-duration) ──────────────────────
local overlay     = mp.create_osd_overlay("ass-events")
local menu_active = false
local selected    = 1
local refresh_timer = nil

-- ASS escape: protect special characters
local function ass_escape(s)
    return s:gsub("\\", "\\\\ "):gsub("{", "\\{"):gsub("}", "\\}")
end

local function basename(path)
    return path:match("[/\\]([^/\\]+)$") or path
end

local function render_menu()
    if not menu_active then return end

    -- Build ASS-formatted text
    -- Style: white text, bold header, highlighted selection in yellow
    local header_style  = "{\\an7\\pos(20,30)\\fs22\\bord1\\shad1\\c&HFFFFFF&\\b1}"
    local normal_style  = "{\\an7\\fs20\\bord1\\shad1\\c&HDDDDDD&\\b0}"
    local select_style  = "{\\an7\\fs20\\bord1\\shad1\\c&H00FFFF&\\b1}"  -- cyan highlight

    local lines = {}
    lines[#lines + 1] = header_style .. "── Recent Files (↑↓ navigate · Enter open · Esc close) ──"

    for i, path in ipairs(history) do
        local name = ass_escape(basename(path))
        if i == selected then
            lines[#lines + 1] = select_style .. "▶  " .. i .. ".  " .. name
        else
            lines[#lines + 1] = normal_style .. "    " .. i .. ".  " .. name
        end
    end

    overlay.data = table.concat(lines, "\n")
    overlay:update()
end

local function clear_overlay()
    overlay.data = ""
    overlay:update()
end

local function close_menu()
    menu_active = false
    clear_overlay()
    if refresh_timer then
        refresh_timer:kill()
        refresh_timer = nil
    end
    mp.remove_key_binding("recent-up")
    mp.remove_key_binding("recent-down")
    mp.remove_key_binding("recent-enter")
    mp.remove_key_binding("recent-esc")
    for i = 0, 9 do
        mp.remove_key_binding("recent-" .. i)
    end
end

local function open_selected()
    local path = history[selected]
    close_menu()
    if path then mp.commandv("loadfile", path) end
end

local function open_menu()
    if #history == 0 then
        mp.osd_message("Recent files: no history yet", 3)
        return
    end
    menu_active = true
    selected    = 1
    render_menu()

    -- Keep overlay alive by re-rendering every 500ms (survives seek/OSD clears)
    refresh_timer = mp.add_periodic_timer(0.5, function()
        if menu_active then render_menu() end
    end)

    mp.add_forced_key_binding("UP",    "recent-up",   function()
        selected = math.max(1, selected - 1); render_menu()
    end)
    mp.add_forced_key_binding("DOWN",  "recent-down", function()
        selected = math.min(#history, selected + 1); render_menu()
    end)
    mp.add_forced_key_binding("ENTER", "recent-enter", open_selected)
    mp.add_forced_key_binding("ESC",   "recent-esc",   close_menu)

    -- Number shortcuts 1–9 and 0 (→ entry 10)
    for i = 1, 9 do
        mp.add_forced_key_binding(tostring(i), "recent-" .. i, function()
            if history[i] then selected = i; open_selected() end
        end)
    end
    mp.add_forced_key_binding("0", "recent-0", function()
        if history[10] then selected = 10; open_selected() end
    end)
end

-- Close menu when a new file is loaded via the menu
mp.register_event("start-file", function()
    if menu_active then close_menu() end
end)

mp.add_key_binding(MENU_KEY, "recent-files-menu", function()
    if menu_active then close_menu() else open_menu() end
end)

msg.info("recent_files.lua loaded — press " .. MENU_KEY .. " to open recent files menu")
msg.info("History file: " .. history_file)
