---
trigger: always_on
description: Project architecture, mpv configuration conventions, upgrade/rollback rules, logging, and git practices for mpv-firo.
---

# mpv-firo Workspace Rules

## 1. Repository & Separation of Concerns
- Track **only** configuration, scripts, keybindings, UI assets, automation, and docs (`portable_config/`, `upgrade.ps1`, `tools/`, `README.md`, `.gitignore`, `.agents/`).
- **Never commit** downloaded binaries (`/*.exe`, `/*.com`, `/*.dll`, `/*.bat`), external `.glsl` shaders (`portable_config/shaders/`, `portable_config/shaders_bkp/`), runtime session/history/cache (`cache/`, `watch_later/`, `portable_config/recent_files.json`), logs (`logs/`, `*.log`), backup copies (`*Copy*`), or upgrader state (`tools/.versions.json`, `tools/.tmp/`, `tools/.backup/`).
- Keep `uosc`'s bundled `ziggy-*` binaries in `portable_config/scripts/uosc/bin/` tracked as part of `uosc`.
- When converting or exporting git history on Windows (e.g., SHA-1 ↔ SHA-256), use a binary-safe `cmd /c` pipe (`git fast-export --all | git -C <dest> fast-import`), never PowerShell `>` or `Get-Content` (which corrupt binary streams with UTF-16LE/BOM).

## 2. mpv Configuration & Script Conventions
- **Rendering & UI (`portable_config/mpv.conf`)**: Keep `vo=gpu-next`, `hwdec=auto-safe`, `profile=gpu-hq`, `osc=no`, `osd-bar=no`, `autocreate-playlist=filter`, `save-position-on-quit=yes`, and `video-sync=display-resample`.
- **Keybinding precedence (`portable_config/input.conf`)**: `input.conf` (priority 19) overrides script defaults. Keep `Ctrl+r` free for `recent_files.lua`; bind `quality_menu/reload` to `Ctrl+Shift+r`.
- **Context menu (`portable_config/menu.conf` & `portable_config/scripts/z_rmb_context_menu.lua`)**:
  - In `menu.conf`, separate all columns (`Title`, `Command`, and each `hidden=`/`checked=`/`disabled=` expression) with **tabs (`\t`)**, use leading spaces for submenu nesting, and **never add `#` comment lines** (mpv parses them as clickable items).
  - Keep `menu.conf` aligned with `uosc` (`script-binding uosc/toggle-ui`, `script-binding uosc/menu`) and `mpv.conf` (`hwdec` cycling `no`/`auto-safe`)—never reference disabled `osc/*` bindings.
  - Keep `z_rmb_context_menu.lua` as a normal (non-forced) `MBTN_RIGHT` binding with no polling `enable-section` timer, so `uosc` secondary clicks retain hover priority.
- **Recent files & auto-resume (`portable_config/scripts/recent_files.lua`)**: Auto-resume (`AUTO_RESUME_LAST`) must only trigger on idle startup with no file/CLI argument, and must ignore `av://` pseudo-streams.

## 3. Upgrade & Rollback Architecture (`upgrade.ps1`, `tools/`)
- Keep `upgrade.ps1` as the single entry point delegating to modular per-component scripts (`tools/upgrade-mpv.ps1`, `tools/upgrade-ytdlp.ps1`, `tools/upgrade-shaders.ps1`) with shared helpers in `tools/common.ps1` (no duplicated download, extraction, logging, or backup logic).
- **Official releases only**: `zhongfly/mpv-winbuild` (`mpv.io`), `yt-dlp/yt-dlp` (with `SHA2-256SUMS` verification), and `bloc97/Anime4K`.
- **Safety & speed**: Always run `Assert-NoRunningMpv` before modifying `mpv.exe`/DLLs, call `Backup-TargetFiles` before overwriting files so `-Rollback` works cleanly, and download via `curl.exe` / `WebClient` (avoid slow PowerShell 5.1 `Invoke-WebRequest` buffering).

## 4. Logging & Verification
- Route all runtime and upgrade logs to `logs/` (git-ignored): `logs/mpv.log` (latest session), `logs/mpv-errors.log` (`error_logger.lua`, 2 MB rotation), and `logs/upgrade.log` (`tools/common.ps1`, 2 MB rotation).
- After editing configs or scripts, verify with `mpv.com` (`--no-save-position-on-quit` when testing real media, and restore `recent_files.json` if touched) to confirm zero `[warn]`/`[error]` log lines, valid `menu-data`, and expected `input-bindings`. Verify upgrader changes with `.\upgrade.ps1 -CheckOnly`.
