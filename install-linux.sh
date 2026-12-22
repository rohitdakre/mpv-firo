#!/usr/bin/env bash
# Optional user-local Linux installer for mpv-firo (no sudo required).
# - Symlinks mpv-firo launcher into ~/.local/bin/mpv-firo (or $BIN_DIR)
# - Installs XDG desktop entry into ~/.local/share/applications/mpv-firo.desktop
#
# Usage:
#   ./install-linux.sh
#   ./install-linux.sh --uninstall

set -euo pipefail

REPO_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAUNCHER="$REPO_DIR/mpv-firo"
BIN_DIR="${MPV_FIRO_BIN_DIR:-$HOME/.local/bin}"
APPS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
LINK_PATH="$BIN_DIR/mpv-firo"
DESKTOP_PATH="$APPS_DIR/mpv-firo.desktop"

ACTION="install"
while [[ $# -gt 0 ]]; do
    case "$1" in
        --uninstall|-u) ACTION="uninstall" ;;
        -h|--help)
            cat <<'EOF'
Usage: ./install-linux.sh [--uninstall]

Installs (or removes) a user-local symlink and desktop entry for mpv-firo:
  ~/.local/bin/mpv-firo
  ~/.local/share/applications/mpv-firo.desktop
EOF
            exit 0
            ;;
        *)
            printf '[ERR] Unknown option: %s (try --help)\n' "$1" >&2
            exit 1
            ;;
    esac
    shift
done

if [[ "$ACTION" == "uninstall" ]]; then
    rm -f "$LINK_PATH" "$DESKTOP_PATH"
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
    fi
    printf '[OK] Removed %s and %s\n' "$LINK_PATH" "$DESKTOP_PATH"
    exit 0
fi

chmod +x "$LAUNCHER" "$REPO_DIR/upgrade.sh" "$REPO_DIR"/tools/*.sh
if [[ -f "$REPO_DIR/portable_config/scripts/uosc/bin/ziggy-linux" ]]; then
    chmod +x "$REPO_DIR/portable_config/scripts/uosc/bin/ziggy-linux"
fi

mkdir -p "$BIN_DIR" "$APPS_DIR" "$REPO_DIR/logs"
ln -sf "$LAUNCHER" "$LINK_PATH"

EXEC_PATH="$LINK_PATH"
if [[ "$EXEC_PATH" == *[[:space:]]* ]]; then
    EXEC_PATH="\"$EXEC_PATH\""
fi

cat > "$DESKTOP_PATH" <<EOF
[Desktop Entry]
Type=Application
Name=mpv (firo)
GenericName=Media Player
Comment=Portable mpv with uosc, thumbfast, quality-menu, and Anime4K
Exec=$EXEC_PATH %U
Icon=mpv
Terminal=false
Categories=AudioVideo;Audio;Video;Player;TV;
MimeType=video/mp4;video/x-matroska;video/webm;video/avi;video/x-msvideo;video/mpeg;video/quicktime;video/x-flv;video/x-ogm+ogg;audio/mpeg;audio/flac;audio/ogg;audio/opus;audio/wav;audio/mp4;audio/x-matroska;application/x-mpegurl;
StartupWMClass=mpv
EOF

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
fi

printf '[OK] Installed launcher symlink: %s -> %s\n' "$LINK_PATH" "$LAUNCHER"
printf '[OK] Installed desktop entry:    %s\n' "$DESKTOP_PATH"
case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *) printf '[WARN] %s is not on your PATH. Add it to your shell profile to run `mpv-firo` directly.\n' "$BIN_DIR" ;;
esac
