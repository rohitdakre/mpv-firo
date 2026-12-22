-- app_updater.lua
-- Soft in-player update checker and updater backed by <project_root>/upgrade.ps1 (Windows)
-- or <project_root>/upgrade.sh (Linux/Unix).
-- Checks for updates asynchronously on startup without pausing or blocking playback.
-- Shows a non-intrusive top-right corner notification with clickable Update / Dismiss buttons.

local utils = require "mp.utils"
local msg   = require "mp.msg"

local STARTUP_DELAY_SEC  = 2.5
local AUTO_DISMISS_SEC   = 20.0
local STATUS_DISMISS_SEC = 5.0

local is_windows = (mp.get_property_native("platform") == "windows")
    or (package.config:sub(1, 1) == "\\")
local root_dir = mp.command_native({ "expand-path", "~~/.." })
local upgrade_ps1 = utils.join_path(root_dir, "upgrade.ps1")
local upgrade_sh = utils.join_path(root_dir, "upgrade.sh")
local mpv_exe = utils.join_path(root_dir, "mpv.exe")

local overlay = mp.create_osd_overlay("ass-events")

local state = {
    visible = false,
    checking = false,
    updating = false,
    updates = {},          -- list of { target = "mpv"|"ytdlp"|"shaders", label = "...", current = "...", latest = "..." }
    status_text = nil,     -- optional transient status message
    status_is_err = false,
    hover_btn = nil,       -- "update" | "close" | "card" | nil
    hovered_any = false,
    boxes = {},            -- hit-test rects in OSD pixels
    dismiss_timer = nil,
    mouse_bound = false,
}

local function trim(s)
    return (s or ""):match("^%s*(.-)%s*$")
end

local function ass_escape(s)
    return tostring(s or ""):gsub("\\", "\\\\"):gsub("{", "\\{"):gsub("}", "\\}")
end

local function ps_quote(s)
    return "'" .. tostring(s):gsub("'", "''") .. "'"
end

local function stop_dismiss_timer()
    if state.dismiss_timer then
        state.dismiss_timer:kill()
        state.dismiss_timer = nil
    end
end

local function start_dismiss_timer(seconds)
    stop_dismiss_timer()
    state.dismiss_timer = mp.add_timeout(seconds, function()
        if state.hovered_any or state.updating then
            start_dismiss_timer(5.0)
            return
        end
        state.visible = false
        state.status_text = nil
        state.hover_btn = nil
        state.boxes = {}
        overlay.data = ""
        overlay:update()
        if state.mouse_bound then
            mp.remove_key_binding("app-updater-click")
            state.mouse_bound = false
        end
    end)
end

local function set_mouse_binding(enable)
    if enable and not state.mouse_bound then
        mp.add_forced_key_binding("MBTN_LEFT", "app-updater-click", function()
            if not state.visible then return end
            if state.hover_btn == "update" and not state.updating then
                -- Triggered below via forward reference
                state.on_update_click()
            elseif state.hover_btn == "close" then
                state.on_close_click()
            end
        end)
        state.mouse_bound = true
    elseif not enable and state.mouse_bound then
        mp.remove_key_binding("app-updater-click")
        state.mouse_bound = false
    end
end

local function hide_notification()
    stop_dismiss_timer()
    state.visible = false
    state.status_text = nil
    state.hover_btn = nil
    state.hovered_any = false
    state.boxes = {}
    overlay.data = ""
    overlay:update()
    set_mouse_binding(false)
end

state.on_close_click = hide_notification

local function point_in_rect(px, py, r)
    return r and px >= r.x1 and px <= r.x2 and py >= r.y1 and py <= r.y2
end

local function draw_rect_ass(x1, y1, x2, y2, r)
    r = r or 6
    local w = x2 - x1
    local h = y2 - y1
    if r * 2 > w then r = w / 2 end
    if r * 2 > h then r = h / 2 end
    local k = r * 0.5522847498
    return string.format(
        "m %d %d l %d %d b %d %d %d %d %d %d l %d %d b %d %d %d %d %d %d l %d %d b %d %d %d %d %d %d l %d %d b %d %d %d %d %d %d",
        x1 + r, y1,
        x2 - r, y1,
        x2 - r + k, y1, x2, y1 + r - k, x2, y1 + r,
        x2, y2 - r,
        x2, y2 - r + k, x2 - r + k, y2, x2 - r, y2,
        x1 + r, y2,
        x1 + r - k, y2, x1, y2 - r + k, x1, y2 - r,
        x1, y1 + r,
        x1, y1 + r - k, x1 + r - k, y1, x1 + r, y1
    )
end

local function render()
    if not state.visible then
        overlay.data = ""
        overlay:update()
        return
    end

    local dim = mp.get_property_native("osd-dimensions")
    local osd_w = (dim and dim.w and dim.w > 0) and dim.w or 1280
    local osd_h = (dim and dim.h and dim.h > 0) and dim.h or 720
    overlay.res_x = osd_w
    overlay.res_y = osd_h

    local margin_x = 18
    local margin_y = mp.get_property_native("fullscreen") and 54 or 18
    local card_w = math.min(310, math.max(240, osd_w - margin_x * 2))

    local has_updates = #state.updates > 0
    local has_action = has_updates and not state.updating and not state.status_text

    local summary_lines = {}
    if state.status_text then
        summary_lines[#summary_lines + 1] = state.status_text
    elseif state.updating then
        summary_lines[#summary_lines + 1] = "Updating components..."
    elseif has_updates then
        for _, u in ipairs(state.updates) do
            summary_lines[#summary_lines + 1] = string.format("%s: %s -> %s", u.label, u.current, u.latest)
        end
    end

    local line_h = 18
    local header_h = 26
    local body_h = #summary_lines * line_h
    local footer_h = has_action and 34 or 6
    local pad = 12
    local card_h = pad + header_h + body_h + footer_h + pad

    local x2 = osd_w - margin_x
    local x1 = x2 - card_w
    local y1 = margin_y
    local y2 = y1 + card_h

    state.boxes.card = { x1 = x1, y1 = y1, x2 = x2, y2 = y2 }

    local lines = {}
    -- Card background
    lines[#lines + 1] = string.format(
        "{\\an7\\pos(0,0)\\p1\\bord1\\shad2\\1c&H1E1E1E&\\1a&H18&\\3c&H444444&\\3a&H20&\\4c&H000000&\\4a&H80&}%s{\\p0}",
        draw_rect_ass(x1, y1, x2, y2, 8)
    )

    -- Close button [x]
    local close_size = 20
    local cx2 = x2 - 8
    local cx1 = cx2 - close_size
    local cy1 = y1 + 8
    local cy2 = cy1 + close_size
    state.boxes.close = { x1 = cx1, y1 = cy1, x2 = cx2, y2 = cy2 }
    local close_bg = (state.hover_btn == "close") and "&H454545&" or "&H2B2B2B&"
    lines[#lines + 1] = string.format(
        "{\\an7\\pos(0,0)\\p1\\bord0\\shad0\\1c%s\\1a&H20&}%s{\\p0}",
        close_bg, draw_rect_ass(cx1, cy1, cx2, cy2, 4)
    )
    lines[#lines + 1] = string.format(
        "{\\an5\\pos(%d,%d)\\fs13\\b1\\bord0\\shad0\\1c&HCCCCCC&}×",
        math.floor((cx1 + cx2) / 2), math.floor((cy1 + cy2) / 2)
    )

    -- Title
    local title_color = state.status_is_err and "&H6B6BFF&" or "&HFFFFFF&"
    local title_text = state.status_text and (state.status_is_err and "Update Failed" or "Upgrader")
        or (state.updating and "Updating..." or "Update Available")
    lines[#lines + 1] = string.format(
        "{\\an7\\pos(%d,%d)\\fs15\\b1\\bord0\\shad0\\1c%s}%s",
        x1 + pad, y1 + pad, title_color, ass_escape(title_text)
    )

    -- Body lines
    local cur_y = y1 + pad + header_h
    for _, text in ipairs(summary_lines) do
        lines[#lines + 1] = string.format(
            "{\\an7\\pos(%d,%d)\\fs13\\b0\\bord0\\shad0\\1c&HCCCCCC&}%s",
            x1 + pad, cur_y, ass_escape(text)
        )
        cur_y = cur_y + line_h
    end

    -- Update button
    if has_action then
        local btn_w = 96
        local btn_h = 26
        local bx1 = x1 + pad
        local by1 = y2 - pad - btn_h
        local bx2 = bx1 + btn_w
        local by2 = by1 + btn_h
        state.boxes.update = { x1 = bx1, y1 = by1, x2 = bx2, y2 = by2 }

        local btn_bg = (state.hover_btn == "update") and "&H78D964&" or "&H58B847&"
        lines[#lines + 1] = string.format(
            "{\\an7\\pos(0,0)\\p1\\bord0\\shad0\\1c%s\\1a&H00&}%s{\\p0}",
            btn_bg, draw_rect_ass(bx1, by1, bx2, by2, 5)
        )
        lines[#lines + 1] = string.format(
            "{\\an5\\pos(%d,%d)\\fs13\\b1\\bord0\\shad0\\1c&H111111&}Update Now",
            math.floor((bx1 + bx2) / 2), math.floor((by1 + by2) / 2)
        )
    else
        state.boxes.update = nil
    end

    overlay.data = table.concat(lines, "\n")
    overlay:update()
end

local function on_mouse_pos(_, pos)
    if not state.visible or not pos then return end
    local mx, my = pos.x, pos.y
    if not mx or not my then return end

    local new_hover = nil
    if point_in_rect(mx, my, state.boxes.close) then
        new_hover = "close"
    elseif point_in_rect(mx, my, state.boxes.update) then
        new_hover = "update"
    end

    local in_card = point_in_rect(mx, my, state.boxes.card)
    state.hovered_any = in_card

    if new_hover ~= state.hover_btn then
        state.hover_btn = new_hover
        set_mouse_binding(new_hover ~= nil)
        render()
    end
end

mp.observe_property("mouse-pos", "native", on_mouse_pos)
mp.observe_property("osd-dimensions", "native", function()
    if state.visible then render() end
end)
mp.observe_property("fullscreen", "native", function()
    if state.visible then render() end
end)

local function parse_check_output(stdout)
    local found = {}
    for line in (stdout or ""):gmatch("[^\r\n]+") do
        local comp, cur, lat = line:match("^%[INFO%]%s+([^:]+):%s+current=([^%s]+)%s+%->%s+latest=([^%s]+)")
        if comp and cur and lat then
            local target = nil
            local label = comp
            if comp == "mpv" then
                target = "mpv"
            elseif comp == "yt-dlp" then
                target = "ytdlp"
            elseif comp:match("shaders") then
                target = "shaders"
                label = "Shaders"
            end
            if target then
                found[#found + 1] = {
                    target = target,
                    label = label,
                    current = cur,
                    latest = lat,
                }
            end
        end
    end
    return found
end

local function launch_detached_mpv_upgrade()
    if not is_windows then
        msg.warn("app_updater: automatic mpv binary upgrade is only supported on Windows; use your Linux package manager.")
        return
    end
    local pid = mp.get_property_number("pid", 0)
    local current_path = mp.get_property("path")
    local reopen_arg = ""
    if current_path and current_path ~= "" and not current_path:match("^av://") then
        reopen_arg = string.format(" -ArgumentList %s", ps_quote(current_path))
    end

    -- Wait for this mpv process to exit so Assert-NoRunningMpv passes and DLLs unlock,
    -- run upgrade.ps1, then relaunch mpv.exe.
    local ps_cmd = string.format(
        "$ErrorActionPreference='Stop'; " ..
        "if (%d -gt 0) { Wait-Process -Id %d -ErrorAction SilentlyContinue }; " ..
        "Start-Sleep -Milliseconds 400; " ..
        "try { & %s } catch { Write-Host $_ -ForegroundColor Red; Read-Host 'Press Enter to close'; exit 1 }; " ..
        "Start-Process -FilePath %s%s",
        pid, pid, ps_quote(upgrade_ps1), ps_quote(mpv_exe), reopen_arg
    )

    -- Use cmd /c start so PowerShell is fully detached from mpv's process tree
    mp.command_native({
        name = "subprocess",
        playback_only = false,
        detach = true,
        args = {
            "powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
            "-Command",
            string.format("Start-Process powershell.exe -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-Command',%s)", ps_quote(ps_cmd))
        },
    })
    mp.command("quit")
end

local function run_in_place_upgrades(targets)
    state.updating = true
    state.hover_btn = nil
    set_mouse_binding(false)
    render()

    local idx = 1
    local function next_target()
        if idx > #targets then
            state.updating = false
            state.updates = {}
            state.status_is_err = false
            state.status_text = "Update complete!"
            render()
            start_dismiss_timer(STATUS_DISMISS_SEC)
            return
        end

        local t = targets[idx]
        idx = idx + 1
        local args
        if is_windows then
            args = {
                "powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
                "-File", upgrade_ps1, "-Target", t
            }
        else
            args = { "bash", upgrade_sh, "--target", t }
        end
        mp.command_native_async({
            name = "subprocess",
            playback_only = false,
            capture_stdout = true,
            capture_stderr = true,
            args = args,
        }, function(success, result, err)
            if not success or (result and result.status ~= 0) then
                state.updating = false
                state.status_is_err = true
                state.status_text = "Failed updating " .. t .. " (see logs/upgrade.log)"
                msg.warn("app_updater: failed updating " .. t .. ": " .. tostring(err or (result and result.stderr)))
                render()
                start_dismiss_timer(STATUS_DISMISS_SEC * 2)
                return
            end
            next_target()
        end)
    end

    next_target()
end

state.on_update_click = function()
    if state.updating or #state.updates == 0 then return end
    stop_dismiss_timer()

    local has_mpv = false
    local non_mpv_targets = {}
    for _, u in ipairs(state.updates) do
        if u.target == "mpv" then
            has_mpv = true
        else
            non_mpv_targets[#non_mpv_targets + 1] = u.target
        end
    end

    if has_mpv then
        state.updating = true
        state.status_text = "Closing mpv to apply update..."
        render()
        mp.add_timeout(0.3, launch_detached_mpv_upgrade)
    else
        run_in_place_upgrades(non_mpv_targets)
    end
end

local function check_for_updates(manual)
    if state.checking or state.updating then return end
    local script_path = is_windows and upgrade_ps1 or upgrade_sh
    if not utils.file_info(script_path) then
        msg.verbose("app_updater: upgrade script not found at " .. script_path)
        return
    end

    state.checking = true
    if manual then
        state.status_is_err = false
        state.status_text = "Checking for updates..."
        state.updates = {}
        state.visible = true
        render()
    end

    local args
    if is_windows then
        args = {
            "powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
            "-File", upgrade_ps1, "-CheckOnly"
        }
    else
        args = { "bash", upgrade_sh, "--check-only" }
    end

    mp.command_native_async({
        name = "subprocess",
        playback_only = false,
        capture_stdout = true,
        capture_stderr = true,
        args = args,
    }, function(success, result, err)
        state.checking = false
        if not success or not result or result.status ~= 0 then
            msg.verbose("app_updater: check failed: " .. tostring(err or (result and result.stderr)))
            if manual then
                state.status_is_err = true
                state.status_text = "Update check failed (see logs/upgrade.log)"
                state.visible = true
                render()
                start_dismiss_timer(STATUS_DISMISS_SEC)
            end
            return
        end

        local found = parse_check_output(result.stdout)
        if #found > 0 then
            state.updates = found
            state.status_text = nil
            state.status_is_err = false
            state.visible = true
            render()
            start_dismiss_timer(AUTO_DISMISS_SEC)
        elseif manual then
            state.updates = {}
            state.status_is_err = false
            state.status_text = "Everything is up to date."
            state.visible = true
            render()
            start_dismiss_timer(STATUS_DISMISS_SEC)
        end
    end)
end

mp.add_key_binding(nil, "check", function()
    check_for_updates(true)
end)

mp.add_key_binding(nil, "apply", function()
    state.on_update_click()
end)

mp.add_timeout(STARTUP_DELAY_SEC, function()
    check_for_updates(false)
end)
