# Portable mpv Configuration

This repository tracks **only your mpv configuration, scripts, keybindings, and UI setup** (`portable_config/`). Binaries (`mpv.exe`, `yt-dlp.exe`, `vulkan-1.dll`), external shaders (`.glsl`), and runtime files (`cache/`, `watch_later/`, `recent_files.json`, logs) are excluded via `.gitignore` so you can upgrade mpv and shaders independently.

## Tracked Files
- `portable_config/mpv.conf` — video (`vo=gpu-next`, `hwdec=auto-safe`), audio, subtitle, screenshot, and UI settings
- `portable_config/input.conf` — keyboard and mouse bindings (`Ctrl+R` Recent Files, `F` / `Alt+F` / `Ctrl+Shift+R` quality-menu)
- `portable_config/menu.conf` — native Windows right-click context menu
- `portable_config/scripts/` & `portable_config/script-opts/` — `uosc`, `thumbfast`, `quality-menu`, `recent_files.lua`, `z_rmb_context_menu.lua`
- `portable_config/fonts/` — `uosc` icon and texture fonts

## Upgrading mpv
1. Download the new portable mpv build.
2. Either extract the new files (`mpv.exe`, `mpv.com`, `vulkan-1.dll`, etc.) directly into this folder (overwriting the old binaries), **or** copy `portable_config/` into the new mpv folder.
3. Run `git status` — your config repo stays clean.

## Updating `yt-dlp.exe`
Run `.\yt-dlp.exe -U` in this directory, or replace `yt-dlp.exe` with a newer release.

## Installing / Upgrading Shaders
1. Place `.glsl` shader files (such as Anime4K) into `portable_config/shaders/` (git-ignored).
2. Reference them in `mpv.conf` or `input.conf` using `~~/shaders/<shader-name>.glsl`.
3. To upgrade shaders later, replace the `.glsl` files in `portable_config/shaders/` without cluttering git history.
