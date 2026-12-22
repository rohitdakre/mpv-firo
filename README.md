# Portable mpv Configuration

This repository tracks **only your mpv configuration, scripts, keybindings, and UI setup** (`portable_config/`). Binaries (`mpv.exe`, `yt-dlp.exe`, `yt-dlp`, `vulkan-1.dll`), external shaders (`.glsl`), and runtime files (`cache/`, `watch_later/`, `recent_files.json`, logs) are excluded via `.gitignore` so you can upgrade mpv and shaders independently.

## Getting Started

### Windows

#### Prerequisites
- Windows 10/11 (64-bit) with PowerShell 5.1+
- [Git](https://git-scm.com/)

#### Setup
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
   > **Note:** `upgrade.ps1` defaults to the `full` (`x86_64-w64-mingw32-full`) build of `mpv`. You can pass `-Variant msvc` for the smaller Clang/Windows SDK build.

3. **Launch the player:**
   ```powershell
   .\mpv.exe
   ```
   *(Optional)* Run `mpv-register.bat` as Administrator (bundled with the `mpv` release) if you want Windows file associations and "Open with mpv" integration.

### Linux

#### Prerequisites
- `mpv` installed via your distro package manager (**mpv 0.40+** recommended for native `menu.conf` context menu, `select.lua`, and `autocreate-playlist`; older versions fall back cleanly to `uosc/menu` on right-click)
  - Debian/Ubuntu: `sudo apt install mpv`
  - Fedora: `sudo dnf install mpv`
  - Arch: `sudo pacman -S mpv`
  - openSUSE: `sudo zypper install mpv`
- `bash`, `curl`, `jq`, `sha256sum` (`coreutils`), and `unzip` (or `python3`)
- [Git](https://git-scm.com/)

#### Setup
1. **Clone the repository:**
   ```bash
   git clone https://github.com/rohitdakre/mpv-firo.git
   cd mpv-firo
   ```

2. **Download `yt-dlp` and Anime4K shaders (and check your `mpv` version):**
   ```bash
   ./upgrade.sh
   ```
   > **Note:** Official `mpv-player/mpv` releases do not ship prebuilt Linux binaries, so `mpv` is managed by your OS package manager. `./upgrade.sh` checks your installed version against upstream and prints the matching package-manager command.

3. **Launch the player:**
   ```bash
   ./mpv-firo
   ```
   *(Optional)* Install a user-local launcher symlink (`~/.local/bin/mpv-firo`) and desktop entry (`~/.local/share/applications/mpv-firo.desktop`) with no `sudo` required:
   ```bash
   ./install-linux.sh
   # To remove later:
   ./install-linux.sh --uninstall
   ```

> **Linux Notes:**
> - `./mpv-firo` passes `--config-dir=<repo>/portable_config` so `logs/`, `portable_config/shaders/`, `recent_files.json`, repo-local `yt-dlp`, and `app_updater.lua` all resolve relative to the repository root.
> - `sub-font` / `osd-font` default to `Segoe UI` (Windows); fontconfig automatically falls back to your system sans-serif font on Linux.
> - `uosc`'s bundled `ziggy-linux` binary is `x86_64`. On ARM64 Linux, set `MPV_UOSC_ZIGGY` to a compatible build if needed.

### Arch Linux (Official Repos & AUR)
Arch Linux's official `extra` repository ships up-to-date `mpv` and `yt-dlp`, and the official AUR provides `anime4k-git` (which installs shaders to `/usr/share/anime4k/`, automatically detected by `anime4k_toggle.lua` when `portable_config/shaders/` is empty) and `mpv-git`.

#### Option A: Install with `makepkg` (AUR-ready `PKGBUILD`)
```bash
# Install mpv and recommended optional packages from official Arch repos
sudo pacman -S --needed mpv yt-dlp wl-clipboard xclip trash-cli noto-fonts

# (Optional) Install Anime4K shaders from the official AUR
paru -S anime4k-git   # or: yay -S anime4k-git

# Build and install mpv-firo-git from packaging/arch/PKGBUILD
cd packaging/arch
makepkg -si
```
Launch with `mpv-firo` or from your desktop application menu (**mpv (firo)**). The system-packaged launcher keeps immutable files under `/usr/share/mpv-firo/portable_config/` and symlinks them into a writable `~/.config/mpv-firo/` directory (with logs in `~/.config/mpv-firo/logs/`), without overwriting any custom files you create there.

*(Note: After merging `feature/linux-support` into `main`, remove `#branch=feature/linux-support` from `packaging/arch/PKGBUILD` and run `makepkg --printsrcinfo > .SRCINFO` before publishing to AUR.)*

#### Option B: Portable git clone
The general Linux workflow (`./upgrade.sh` + `./mpv-firo`) also works on Arch:
```bash
sudo pacman -S --needed mpv yt-dlp curl jq coreutils unzip
git clone https://github.com/rohitdakre/mpv-firo.git
cd mpv-firo
# Optional: install repo-local yt-dlp + Anime4K shaders (skip if using pacman/AUR packages)
# ./upgrade.sh
./mpv-firo
```

## Tracked Files
- `portable_config/mpv.conf` — video (`vo=gpu-next`, `hwdec=auto-safe`), audio, subtitle, screenshot, and UI settings
- `portable_config/input.conf` — keyboard and mouse bindings (`Ctrl+R` Recent Files, `F` / `Alt+F` / `Ctrl+Shift+R` quality-menu)
- `portable_config/menu.conf` — right-click context menu (`mpv 0.40+`)
- `portable_config/scripts/` & `portable_config/script-opts/` — `uosc`, `thumbfast`, `quality-menu`, `recent_files.lua`, `z_rmb_context_menu.lua`, `app_updater.lua`, `anime4k_toggle.lua`, `error_logger.lua`
- `portable_config/fonts/` — `uosc` icon and texture fonts
- `upgrade.ps1` / `tools/*.ps1` — Windows upgrader & rollback scripts
- `upgrade.sh` / `tools/*.sh` / `mpv-firo` / `install-linux.sh` — Linux upgrader, launcher, and optional desktop integration
- `packaging/arch/` — AUR-ready Arch Linux `PKGBUILD`, `.SRCINFO`, system launcher, and desktop entry

## Anime4K Shaders
- **Control bar toggle**: Click the sparkle (`✨`) button on the `uosc` bottom bar to toggle Anime4K shaders ON/OFF without interrupting playback.
- **Preset modes**: Right-click → **Video → Anime4K shaders** to switch between **Off**, **Mode A/B/C (HQ)**, and **Mode A/B/C (Fast)**. The control bar button toggles between Off and your last selected preset (default: `Mode A (HQ)`).

## Automated Upgrades
On startup, `app_updater.lua` checks for updates asynchronously in the background without pausing playback (using `upgrade.ps1` on Windows and `upgrade.sh` on Linux). If an update is available, a soft notification appears in the top-right corner with an **Update Now** button (you can also trigger a check manually via right-click → **Tools → Check for updates**).

You can also run the upgrader directly without touching `portable_config/`:

**Windows (PowerShell):**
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

**Linux (Bash):**
```bash
# Check current vs latest official versions (dry run)
./upgrade.sh --check-only

# Upgrade yt-dlp + Anime4K shaders (and check system mpv)
./upgrade.sh

# Upgrade a single component
./upgrade.sh --target ytdlp
./upgrade.sh --target shaders

# Roll back to the previous release (automatic backup saved before each upgrade)
./upgrade.sh --rollback
./upgrade.sh --target ytdlp --rollback
```

### Architecture
- `upgrade.ps1` / `upgrade.sh` — single entry points per platform (`all`, `mpv`, `ytdlp`, `shaders`, check-only, force, rollback)
- `tools/common.ps1` / `tools/common.sh` — shared GitHub API, download, SHA-256 verification, extraction, logging, manifest (`tools/.versions.json`), and backup/rollback helpers
- `tools/upgrade-mpv.ps1` / `tools/upgrade-mpv.sh` — official `mpv-player/mpv` releases (Windows downloads; Linux checks system `mpv` and prints package-manager command)
- `tools/upgrade-ytdlp.ps1` / `tools/upgrade-ytdlp.sh` — official `yt-dlp/yt-dlp` (with `SHA2-256SUMS` verification and Linux arch/libc detection)
- `tools/upgrade-shaders.ps1` / `tools/upgrade-shaders.sh` — official `bloc97/Anime4K` into `portable_config/shaders/`

## Logs (git-ignored)
All runtime and upgrade logs are stored in `logs/`:
- `logs/mpv.log` — full log of the latest mpv session (`log-file` in `mpv.conf`)
- `logs/mpv-errors.log` — persistent timestamped warnings/errors across mpv sessions (`error_logger.lua`, auto-rotates at 2 MB)
- `logs/upgrade.log` — timestamped upgrade/rollback activity (`upgrade.ps1` / `upgrade.sh`, auto-rotates at 2 MB)
