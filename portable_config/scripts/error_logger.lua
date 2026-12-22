-- error_logger.lua
-- Captures mpv warnings, errors, and fatal messages across sessions into <project_root>/logs/mpv-errors.log
-- Rotates log automatically when exceeding 2 MB.

local utils = require "mp.utils"
local msg   = require "mp.msg"

local MAX_BYTES = 2 * 1024 * 1024

local log_dir = mp.command_native({ "expand-path", "~~/../logs" })
local log_file = utils.join_path(log_dir, "mpv-errors.log")

local function ensure_log_dir()
    local info = utils.file_info(log_dir)
    if info and info.is_dir then return true end
    if package.config:sub(1, 1) == "\\" then
        os.execute('mkdir "' .. log_dir:gsub('"', '') .. '" >nul 2>&1')
    else
        local quoted = "'" .. log_dir:gsub("'", "'\\''") .. "'"
        os.execute("mkdir -p " .. quoted .. " >/dev/null 2>&1")
    end
    local after = utils.file_info(log_dir)
    return after ~= nil and after.is_dir == true
end

local function rotate_if_needed()
    local info = utils.file_info(log_file)
    if info and info.size and info.size >= MAX_BYTES then
        local backup = log_file .. ".1"
        os.remove(backup)
        os.rename(log_file, backup)
    end
end

local function append_line(level, prefix, text)
    if not ensure_log_dir() then return end
    rotate_if_needed()
    local f = io.open(log_file, "a")
    if not f then return end
    local ts = os.date("%Y-%m-%d %H:%M:%S")
    local current = mp.get_property("filename") or "idle"
    local clean = (text or ""):gsub("[\r\n]+$", "")
    f:write(string.format("[%s] [%s] [%s] (%s) %s\n", ts, level, prefix or "mpv", current, clean))
    f:close()
end

if ensure_log_dir() then
    mp.enable_messages("warn")
    mp.register_event("log-message", function(e)
        if e.level == "warn" or e.level == "error" or e.level == "fatal" then
            -- Skip noisy harmless probe messages
            if e.prefix == "error_logger" then return end
            append_line(e.level:upper(), e.prefix, e.text)
        end
    end)
    msg.verbose("error_logger: logging warnings/errors to " .. log_file)
end
