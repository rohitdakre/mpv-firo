-- recent_files.lua
-- Tracks the last 10 played files and shows them in an OSD menu.
-- Keybinding: Ctrl+R  →  open recent-files menu
-- The history is stored in: portable_config/recent_files.json

local utils   = require "mp.utils"
local msg     = require "mp.msg"

-- ── Config ────────────────────────────────────────────────────────────────────
local MAX_ENTRIES = 10          -- how many files to remember
local MENU_KEY    = "ctrl+r"   -- keybinding to open the menu
-- ─────────────────────────────────────────────────────────────────────────────

-- Resolve the path to recent_files.json  (same folder as mpv.conf)
local config_dir  = mp.find_config_file("mpv.conf")
if config_dir then
    config_dir = config_dir:match("^(.*)[/\\][^/\\]+$")  -- strip filename
else
    config_dir = mp.get_property("working-directory")
end
local history_file = utils.join_path(config_dir, "recent_files.json")

-- ── Persistence ───────────────────────────────────────────────────────────────
local function load_history()
    local f = io.open(history_file, "r")
    if not f then return {} end
    local raw = f:read("*a")
    f:close()
    -- Minimal JSON array parser for strings
    local list = {}
    for entry in raw:gmatch('"(.-[^\\])"') do
        -- unescape basic JSON escape sequences
        entry = entry:gsub('\\"', '"'):gsub("\\\\", "\\"):gsub("\\n", "\n")
        table.insert(list, entry)
    end
    return list
end

local function save_history(list)
    local f = io.open(history_file, "w")
    if not f then
        msg.warn("recent_files: cannot write " .. history_file)
        return
    end
    f:write("[\n")
    for i, path in ipairs(list) do
        local escaped = path:gsub("\\", "\\\\"):gsub('"', '\\"')
        local comma = (i < #list) and "," or ""
        f:write('  "' .. escaped .. '"' .. comma .. "\n")
    end
    f:write("]\n")
    f:close()
end

-- ── History management ────────────────────────────────────────────────────────
local history = load_history()

local function add_to_history(path)
    if not path or path == "" then return end
    -- Remove duplicate
    for i = #history, 1, -1 do
        if history[i] == path then table.remove(history, i) end
    end
    table.insert(history, 1, path)                      -- prepend
    while #history > MAX_ENTRIES do table.remove(history) end  -- trim
    save_history(history)
end

-- Hook: record each file when it starts playing
mp.register_event("file-loaded", function()
    local path = mp.get_property("path")
    add_to_history(path)
end)

-- ── OSD menu ──────────────────────────────────────────────────────────────────
local menu_active   = false
local selected      = 1
local osd_duration  = 0   -- 0 = keep until explicitly cleared

local function basename(path)
    return path:match("[/\\]([^/\\]+)$") or path
end

local function render_menu()
    if #history == 0 then
        mp.osd_message("Recent files: (empty)", 3)
        menu_active = false
        return
    end

    local lines = { "── Recent Files (↑/↓ select, Enter open, Esc close) ──" }
    for i, path in ipairs(history) do
        local prefix = (i == selected) and "▶ " or "  "
        lines[#lines + 1] = string.format("%s%d. %s", prefix, i, basename(path))
    end
    mp.osd_message(table.concat(lines, "\n"), osd_duration)
end

local function close_menu()
    menu_active = false
    mp.osd_message("", 0)    -- clear OSD
    -- Unbind navigation keys
    mp.remove_key_binding("recent-up")
    mp.remove_key_binding("recent-down")
    mp.remove_key_binding("recent-enter")
    mp.remove_key_binding("recent-esc")
    mp.remove_key_binding("recent-1")
    mp.remove_key_binding("recent-2")
    mp.remove_key_binding("recent-3")
    mp.remove_key_binding("recent-4")
    mp.remove_key_binding("recent-5")
    mp.remove_key_binding("recent-6")
    mp.remove_key_binding("recent-7")
    mp.remove_key_binding("recent-8")
    mp.remove_key_binding("recent-9")
    mp.remove_key_binding("recent-0")
end

local function open_selected()
    local path = history[selected]
    close_menu()
    if path then mp.commandv("loadfile", path) end
end

local function open_menu()
    if #history == 0 then
        mp.osd_message("Recent files: (no history yet)", 3)
        return
    end
    menu_active = true
    selected    = 1
    render_menu()

    mp.add_forced_key_binding("UP",    "recent-up",    function()
        selected = math.max(1, selected - 1); render_menu()
    end)
    mp.add_forced_key_binding("DOWN",  "recent-down",  function()
        selected = math.min(#history, selected + 1); render_menu()
    end)
    mp.add_forced_key_binding("ENTER", "recent-enter", open_selected)
    mp.add_forced_key_binding("ESC",   "recent-esc",   close_menu)

    -- Number shortcuts 1-9 and 0 (for 10)
    for i = 1, 9 do
        mp.add_forced_key_binding(tostring(i), "recent-" .. i, function()
            if history[i] then selected = i; open_selected() end
        end)
    end
    mp.add_forced_key_binding("0", "recent-0", function()
        if history[10] then selected = 10; open_selected() end
    end)
end

-- Register the main keybinding
mp.add_key_binding(MENU_KEY, "recent-files-menu", function()
    if menu_active then close_menu() else open_menu() end
end)

msg.info("recent_files.lua loaded — press " .. MENU_KEY .. " to open recent files menu")
msg.info("History file: " .. history_file)
