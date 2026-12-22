# Portable mpv Configuration

This repository tracks **only your mpv configuration, scripts, keybindings, and UI setup** (`portable_config/`). Binaries (`mpv.exe`, `yt-dlp.exe`, `vulkan-1.dll`), external shaders (`.glsl`), and runtime files (`cache/`, `watch_later/`, `recent_files.json`, logs) are excluded via `.gitignore` so you can upgrade mpv and shaders independently.

## Getting Started

### Prerequisites
- Windows 10/11 (64-bit) with PowerShell 5.1+
- [Git](https://git-scm.com/)
- `7z` ([7-Zip](https://www.7-zip.org/)) or Windows built-in `tar` (for extracting `.7z` mpv releases)

### Setup
1. **Clone the repository:**
   ```powershell
   git clone https://github.com/rohitdakre/mpv-firo.git
   cd mpv-firo
   ```

2. **Download `mpv`, `yt-dlp`, and Anime4K shaders:**
   ```powershell
   # Allow running local scripts for this PowerShell session (if restricted)
   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass

   # Fetch the latest official builds and shaders
   .\upgrade.ps1
   ```
   > **Note:** `upgrade.ps1` defaults to the `x86_64-v3` build of `mpv` (CPUs with AVX2). On older CPUs, run `.\upgrade.ps1 -Variant x86_64`.

3. **Launch the player:**
   ```powershell
   .\mpv.exe
   ```
   *(Optional)* Run `mpv-register.bat` as Administrator (bundled with the `mpv` release) if you want Windows file associations and "Open with mpv" integration.

## Tracked Files
- `portable_config/mpv.conf` — video (`vo=gpu-next`, `hwdec=auto-safe`), audio, subtitle, screenshot, and UI settings
- `portable_config/input.conf` — keyboard and mouse bindings (`Ctrl+R` Recent Files, `F` / `Alt+F` / `Ctrl+Shift+R` quality-menu)
- `portable_config/menu.conf` — native Windows right-click context menu
- `portable_config/scripts/` & `portable_config/script-opts/` — `uosc`, `thumbfast`, `quality-menu`, `recent_files.lua`, `z_rmb_context_menu.lua`, `app_updater.lua`, `anime4k_toggle.lua`, `error_logger.lua`
- `portable_config/fonts/` — `uosc` icon and texture fonts

## Anime4K Shaders
- **Control bar toggle**: Click the sparkle (`✨`) button on the `uosc` bottom bar to toggle Anime4K shaders ON/OFF without interrupting playback.
- **Preset modes**: Right-click → **Video → Anime4K shaders** to switch between **Off**, **Mode A/B/C (HQ)**, and **Mode A/B/C (Fast)**. The control bar button toggles between Off and your last selected preset (default: `Mode A (HQ)`).

## Automated Upgrades
On startup, `app_updater.lua` checks for updates asynchronously in the background without pausing playback. If an update is available, a soft notification appears in the top-right corner with an **Update Now** button (you can also trigger a check manually via right-click → **Tools → Check for updates**).

You can also run `upgrade.ps1` directly from PowerShell to upgrade from official GitHub releases without touching `portable_config/`:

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
