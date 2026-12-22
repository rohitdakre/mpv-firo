#!/usr/bin/env bash
# Installs or upgrades official bloc97/Anime4K shaders into portable_config/shaders/
# with rollback support.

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
        *) die "Unknown option for upgrade-shaders.sh: $1" ;;
    esac
    shift
done

if $ROLLBACK; then
    restore_target_backup "shaders"
    exit 0
fi

require_cmd jq "jq"
root="$(get_repo_root)"
shaders_dir="$root/portable_config/shaders"

write_status INFO "Checking official bloc97/Anime4K release..."
release_json="$(get_github_latest_release 'bloc97/Anime4K')"
latest_tag="$(printf '%s' "$release_json" | jq -r '.tag_name')"

current_tag="$(manifest_get 'shaders' 'unknown')"
if ! $FORCE && [[ "$current_tag" == "$latest_tag" && -d "$shaders_dir" ]]; then
    write_status SKIP "Anime4K shaders are already up to date ($current_tag)."
    exit 0
fi

write_status INFO "Anime4K shaders: current=$current_tag -> latest=$latest_tag"
if $CHECK_ONLY; then
    exit 0
fi

asset_name="$(printf '%s' "$release_json" | jq -r '.assets[] | select(.name | test("^Anime4K_.*\\.zip$")) | .name' | head -n 1)"
asset_url="$(printf '%s' "$release_json" | jq -r --arg n "$asset_name" '.assets[] | select(.name == $n) | .browser_download_url' | head -n 1)"
if [[ -z "$asset_name" || "$asset_name" == "null" || -z "$asset_url" || "$asset_url" == "null" ]]; then
    die "Could not find Anime4K zip asset in release $latest_tag."
fi

stage="$(new_staging_dir 'shaders')"
trap 'remove_staging_root' EXIT

archive="$stage/$asset_name"
extract="$stage/extracted"
write_status INFO "Downloading $asset_name ($latest_tag)..."
download_file "$asset_url" "$archive"
expand_archive_safe "$archive" "$extract"

mapfile -t glsl_paths < <(find "$extract" -type f -name '*.glsl' | sort)
if [[ "${#glsl_paths[@]}" -eq 0 ]]; then
    die "No .glsl shader files found inside $asset_name."
fi

file_names=()
for p in "${glsl_paths[@]}"; do
    file_names+=("$(basename "$p")")
done

mkdir -p "$shaders_dir"
backup_target_files "shaders" "$shaders_dir" "$current_tag" "${file_names[@]}"
for p in "${glsl_paths[@]}"; do
    cp -f "$p" "$shaders_dir/$(basename "$p")"
done

manifest_set "shaders" "$latest_tag"
write_status OK "Installed ${#glsl_paths[@]} Anime4K shaders ($latest_tag) into portable_config/shaders/."
