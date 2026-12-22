#!/usr/bin/env bash
# Checks system mpv against the latest official mpv-player/mpv release.
# mpv-player/mpv does not publish prebuilt Linux binaries; this script never
# downloads unofficial third-party binaries or runs sudo silently.

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=tools/common.sh
source "$SCRIPT_DIR/common.sh"

CHECK_ONLY=false
FORCE=false
ROLLBACK=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --check-only) CHECK_ONLY=true ;;
        --force)      FORCE=true ;;
        --rollback)   ROLLBACK=true ;;
        *) die "Unknown option for upgrade-mpv.sh: $1" ;;
    esac
    shift
done

if $ROLLBACK; then
    write_status WARN "mpv on Linux is managed by your system package manager; use it to downgrade/roll back."
    exit 0
fi

detect_install_hint() {
    local action="${1:-install}"
    if command -v apt-get >/dev/null 2>&1; then
        if [[ "$action" == "upgrade" ]]; then
            printf 'sudo apt update && sudo apt install --only-upgrade mpv\n'
        else
            printf 'sudo apt update && sudo apt install mpv\n'
        fi
    elif command -v dnf >/dev/null 2>&1; then
        if [[ "$action" == "upgrade" ]]; then
            printf 'sudo dnf upgrade mpv\n'
        else
            printf 'sudo dnf install mpv\n'
        fi
    elif command -v pacman >/dev/null 2>&1; then
        if [[ "$action" == "upgrade" ]]; then
            printf 'sudo pacman -Syu mpv'
        else
            printf 'sudo pacman -S mpv'
        fi
        if command -v paru >/dev/null 2>&1; then
            printf '  (or AUR git build: paru -S mpv-git)'
        elif command -v yay >/dev/null 2>&1; then
            printf '  (or AUR git build: yay -S mpv-git)'
        fi
        printf '\n'
    elif command -v zypper >/dev/null 2>&1; then
        if [[ "$action" == "upgrade" ]]; then
            printf 'sudo zypper update mpv\n'
        else
            printf 'sudo zypper install mpv\n'
        fi
    elif command -v apk >/dev/null 2>&1; then
        printf 'sudo apk add mpv\n'
    elif command -v flatpak >/dev/null 2>&1; then
        if [[ "$action" == "upgrade" ]]; then
            printf 'flatpak update io.mpv.Mpv\n'
        else
            printf 'flatpak install flathub io.mpv.Mpv\n'
        fi
    else
        printf 'Install mpv using your distribution package manager.\n'
    fi
}

require_cmd jq "jq"
write_status INFO "Checking official mpv-player/mpv release..."
release_json="$(get_github_latest_release 'mpv-player/mpv')"
latest_tag="$(printf '%s' "$release_json" | jq -r '.tag_name')"

if ! command -v mpv >/dev/null 2>&1; then
    write_status WARN "mpv (system): not installed (latest official release: $latest_tag)"
    write_status INFO "mpv-player/mpv does not ship prebuilt Linux binaries. Install via: $(detect_install_hint install)"
    exit 0
fi

current_raw="$(mpv --version 2>/dev/null | head -n 1 | awk '{print $2}' || true)"
current_ver="${current_raw%%-*}"
[[ "$current_ver" == v* ]] || current_ver="v$current_ver"

# Note: keep label as 'mpv (system):' so app_updater.lua does not offer a Windows-only self-update button.
if ! $FORCE && [[ "$current_ver" == "$latest_tag" ]]; then
    write_status SKIP "mpv (system) is up to date ($current_ver)."
    exit 0
fi

write_status INFO "mpv (system): current=$current_ver -> latest=$latest_tag (managed by OS package manager)"
if ! $CHECK_ONLY; then
    write_status INFO "mpv-player/mpv does not ship prebuilt Linux binaries. Upgrade via: $(detect_install_hint upgrade)"
fi
