#!/usr/bin/env bash
# Installs or upgrades the official yt-dlp Linux binary into <repo>/yt-dlp
# with SHA2-256SUMS verification and rollback support.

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
        *) die "Unknown option for upgrade-ytdlp.sh: $1" ;;
    esac
    shift
done

if $ROLLBACK; then
    restore_target_backup "ytdlp"
    exit 0
fi

require_cmd jq "jq"
root="$(get_repo_root)"
target_bin="$root/yt-dlp"

select_asset_name() {
    local arch is_musl=false
    arch="$(uname -m)"
    if command -v ldd >/dev/null 2>&1 && ldd --version 2>&1 | grep -qi musl; then
        is_musl=true
    fi
    case "$arch" in
        x86_64|amd64)
            if $is_musl; then printf 'yt-dlp_musllinux\n'; else printf 'yt-dlp_linux\n'; fi
            ;;
        aarch64|arm64)
            if $is_musl; then printf 'yt-dlp_musllinux_aarch64\n'; else printf 'yt-dlp_linux_aarch64\n'; fi
            ;;
        *)
            printf 'yt-dlp\n'
            ;;
    esac
}

write_status INFO "Checking official yt-dlp/yt-dlp release..."
release_json="$(get_github_latest_release 'yt-dlp/yt-dlp')"
latest_tag="$(printf '%s' "$release_json" | jq -r '.tag_name')"

current_version="not installed"
if [[ -x "$target_bin" ]]; then
    current_version="$("$target_bin" --version 2>/dev/null | head -n 1 | tr -d '[:space:]' || printf 'unknown')"
fi

if ! $FORCE && [[ "$current_version" == "$latest_tag" ]]; then
    write_status SKIP "yt-dlp is already up to date ($current_version)."
    exit 0
fi

write_status INFO "yt-dlp: current=$current_version -> latest=$latest_tag"
if $CHECK_ONLY; then
    exit 0
fi

asset_name="$(select_asset_name)"
bin_url="$(printf '%s' "$release_json" | jq -r --arg n "$asset_name" '.assets[] | select(.name == $n) | .browser_download_url' | head -n 1)"
if [[ -z "$bin_url" || "$bin_url" == "null" ]]; then
    asset_name="yt-dlp"
    bin_url="$(printf '%s' "$release_json" | jq -r --arg n "$asset_name" '.assets[] | select(.name == $n) | .browser_download_url' | head -n 1)"
fi
if [[ -z "$bin_url" || "$bin_url" == "null" ]]; then
    die "Could not find '$asset_name' asset in yt-dlp release $latest_tag."
fi

sum_url="$(printf '%s' "$release_json" | jq -r '.assets[] | select(.name == "SHA2-256SUMS") | .browser_download_url' | head -n 1)"

stage="$(new_staging_dir 'ytdlp')"
trap 'remove_staging_root' EXIT

tmp_bin="$stage/$asset_name"
write_status INFO "Downloading $asset_name ($latest_tag)..."
download_file "$bin_url" "$tmp_bin"

if [[ -n "$sum_url" && "$sum_url" != "null" ]]; then
    tmp_sums="$stage/SHA2-256SUMS"
    download_file "$sum_url" "$tmp_sums"
    expected_hash="$(awk -v name="$asset_name" '$2 == name { print $1; exit }' "$tmp_sums")"
    if [[ -n "$expected_hash" ]]; then
        assert_file_sha256 "$tmp_bin" "$expected_hash"
        write_status INFO "SHA-256 verified."
    fi
fi

chmod +x "$tmp_bin"
backup_target_files "ytdlp" "$root" "$current_version" "yt-dlp"
mv -f "$tmp_bin" "$target_bin"
chmod +x "$target_bin"
manifest_set "ytdlp" "$latest_tag"
write_status OK "yt-dlp upgraded to $latest_tag."
