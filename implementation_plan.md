# Add Famous & Stable MPV Customizations on a New Git Branch

Create a new git branch `community-customizations` and add the most popular, battle-tested mpv scripts and configuration from the community.

## What Gets Added

### 1. **uosc** — Modern Proximity-Based UI ⭐ 3.2k stars
- **Source**: [tomasklaen/uosc](https://github.com/tomasklaen/uosc)
- **What it does**: Replaces the default mpv On-Screen Controller with a sleek, modern, proximity-based UI. Elements show/hide based on cursor proximity. Includes menus for subtitles, audio tracks, stream quality, directory navigation, and more.
- **Install method**: Run the official PowerShell installer from within the mpv directory — it auto-detects `portable_config` and installs there.

### 2. **thumbfast** — Seekbar Thumbnail Previews ⭐ 900+ stars
- **Source**: [po5/thumbfast](https://github.com/po5/thumbfast)
- **What it does**: High-performance on-the-fly video thumbnail generation. Shows previews when hovering over the seekbar. Integrates seamlessly with uosc.
- **Files**: `scripts/thumbfast.lua` + `script-opts/thumbfast.conf`

### 3. **quality-menu** — Stream Quality Selector
- **Source**: [christoph-heinrich/mpv-quality-menu](https://github.com/christoph-heinrich/mpv-quality-menu)
- **What it does**: On-the-fly quality switching for YouTube/streaming via `yt-dlp`. Integrates with uosc menus.
- **Files**: `scripts/quality-menu.lua` + `script-opts/quality-menu.conf`

### 4. **mpv.conf adjustments** for uosc integration
- Add `osc=no` (disable built-in OSC so uosc takes over)
- Add `osd-bar=no` (uosc provides its own seeking indicators)
- Keep `border=yes` (your preference; uosc can draw its own border if set to `no`)
- Add `autocreate-playlist=filter` (native replacement for the old `autoload.lua` script — automatically loads neighboring files into a playlist)
- Add `video-sync=display-resample` (smoother UI rendering during playback)

### 5. **input.conf additions** for quality-menu
- `F` → video format selection
- `Alt+f` → audio format selection
- `Ctrl+r` → reload stream

## User Review Required

> [!IMPORTANT]
> **uosc replaces your current OSC**. Your existing `script-opts/osc.conf` (the `bottombar` layout) will no longer apply once `osc=no` is set. uosc has its own configuration via `script-opts/uosc.conf`. Your existing keybindings in `input.conf` will continue to work alongside uosc.

> [!IMPORTANT]
> **uosc installer downloads a binary** (`ziggy`) and Lua scripts from GitHub. The installer runs `irm ... | iex` in PowerShell. I'll run this for you after approval so you can review the command.

> [!WARNING]
> **Your existing custom scripts are preserved**. `recent_files.lua` and `z_rmb_context_menu.lua` will remain untouched and will continue to work alongside the new scripts.

## Open Questions

1. **Border preference**: uosc can draw its own window controls if you set `border=no`. Would you like to keep the native Windows title bar (`border=yes`) or switch to uosc's custom border?
2. **SponsorBlock**: Would you also like the [mpv_sponsorblock](https://github.com/po5/mpv_sponsorblock) script added for auto-skipping YouTube sponsors?

## Proposed Changes

### Git Branch
- Create branch `community-customizations` from `main`

---

### uosc Installation
- Run the official uosc PowerShell installer which places files in `portable_config/scripts/` and `portable_config/script-opts/uosc.conf`

---

### thumbfast Script
#### [NEW] `portable_config/scripts/thumbfast.lua`
Downloaded from [po5/thumbfast](https://github.com/po5/thumbfast)

#### [NEW] `portable_config/script-opts/thumbfast.conf`
Configuration with sensible defaults (larger thumbnails for better visibility)

---

### quality-menu Script
#### [NEW] `portable_config/scripts/quality-menu.lua`
Downloaded from [christoph-heinrich/mpv-quality-menu](https://github.com/christoph-heinrich/mpv-quality-menu)

#### [NEW] `portable_config/script-opts/quality-menu.conf`
Configuration for quality menu defaults

---

### Config Updates
#### [MODIFY] [mpv.conf](file:///c:/Users/rohit/Downloads/mpv-v0.41.0-dev-ge2180e581-24040995550-x86_64-pc-windows-msvc/portable_config/mpv.conf)
- Add `osc=no`, `osd-bar=no` for uosc compatibility
- Add `autocreate-playlist=filter` (native autoload replacement)
- Add `video-sync=display-resample` for smoother UI

#### [MODIFY] [input.conf](file:///c:/Users/rohit/Downloads/mpv-v0.41.0-dev-ge2180e581-24040995550-x86_64-pc-windows-msvc/portable_config/input.conf)
- Add keybindings for quality-menu (`F`, `Alt+f`, `Ctrl+r`)

---

## Verification Plan

### Manual Verification
1. Check `git branch` shows the new branch is active
2. List `portable_config/scripts/` to confirm all scripts are present
3. List `portable_config/script-opts/` to confirm all config files are present
4. Open mpv and verify uosc UI loads (proximity-based controls should appear on hover)
