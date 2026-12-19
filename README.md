# Portable mpv Configuration

This repository tracks **only your mpv configuration, scripts, keybindings, and UI setup** (`portable_config/`). Binaries (`mpv.exe`, `yt-dlp.exe`, `vulkan-1.dll`), external shaders (`.glsl`), and runtime files (`cache/`, `watch_later/`, `recent_files.json`, logs) are excluded via `.gitignore` so you can upgrade mpv and shaders independently.

## Tracked Files
- `portable_config/mpv.conf` — video (`vo=gpu-next`, `hwdec=auto-safe`), audio, subtitle, screenshot, and UI settings
- `portable_config/input.conf` — keyboard and mouse bindings (`Ctrl+R` Recent Files, `F` / `Alt+F` / `Ctrl+Shift+R` quality-menu)
- `portable_config/menu.conf` — native Windows right-click context menu
- `portable_config/scripts/` & `portable_config/script-opts/` — `uosc`, `thumbfast`, `quality-menu`, `recent_files.lua`, `z_rmb_context_menu.lua`
- `portable_config/fonts/` — `uosc` icon and texture fonts

## Automated Upgrades
Use `upgrade.ps1` to upgrade from official GitHub releases without touching `portable_config/`:

```powershell
# Check current vs latest official versions (dry run)
.\upgrade.ps1 -CheckOnly

# Upgrade everything (mpv + yt-dlp + Anime4K shaders)
.\upgrade.ps1

# Upgrade a single component
.\upgrade.ps1 -Target mpv
.\upgrade.ps1 -Target ytdlp
.\upgrade.ps1 -Target shaders

# Roll back to the previous release (automatic backup saved before each upgrade)
.\upgrade.ps1 -Rollback
.\upgrade.ps1 -Target mpv -Rollback
```

### Architecture
- `upgrade.ps1` — single entry point (`-Target all|mpv|ytdlp|shaders`, `-CheckOnly`, `-Force`, `-Rollback`, `-Variant x86_64-v3|x86_64`)
- `tools/common.ps1` — shared GitHub API, download, SHA-256 verification, extraction, and running-process checks
- `tools/upgrade-mpv.ps1` — official `zhongfly/mpv-winbuild` (linked from `mpv.io`)
- `tools/upgrade-ytdlp.ps1` — official `yt-dlp/yt-dlp` (with `SHA2-256SUMS` verification)
- `tools/upgrade-shaders.ps1` — official `bloc97/Anime4K` into `portable_config/shaders/`

## Logs (git-ignored)
All runtime and upgrade logs are stored in `logs/`:
- `logs/mpv.log` — full log of the latest mpv session (`log-file` in `mpv.conf`)
- `logs/mpv-errors.log` — persistent timestamped warnings/errors across mpv sessions (`error_logger.lua`, auto-rotates at 2 MB)
- `logs/upgrade.log` — timestamped upgrade/rollback activity and error stack traces (`upgrade.ps1`, auto-rotates at 2 MB)
