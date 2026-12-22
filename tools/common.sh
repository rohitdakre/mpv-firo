#!/usr/bin/env bash
# Shared helpers for Linux upgrade scripts (mirrors tools/common.ps1).

COMMON_SH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$COMMON_SH_DIR/.." && pwd)"
LOGS_DIR="$REPO_ROOT/logs"
MANIFEST_PATH="$COMMON_SH_DIR/.versions.json"
STAGING_ROOT="$COMMON_SH_DIR/.tmp"
BACKUP_ROOT="$COMMON_SH_DIR/.backup"
LOG_MAX_BYTES=$((2 * 1024 * 1024))
USER_AGENT="mpv-portable-upgrader/1.0"

get_repo_root() {
    printf '%s\n' "$REPO_ROOT"
}

get_logs_dir() {
    mkdir -p "$LOGS_DIR"
    printf '%s\n' "$LOGS_DIR"
}

write_upgrade_log() {
    local level="$1"
    local message="$2"
    local log_dir log_file size ts
    log_dir="$(get_logs_dir 2>/dev/null)" || return 0
    log_file="$log_dir/upgrade.log"
    if [[ -f "$log_file" ]]; then
        size="$(wc -c < "$log_file" | tr -d ' ')"
        if [[ "$size" -ge "$LOG_MAX_BYTES" ]]; then
            mv -f "$log_file" "$log_file.1" 2>/dev/null || true
        fi
    fi
    ts="$(date '+%Y-%m-%d %H:%M:%S')"
    printf '[%s] [%s] %s\n' "$ts" "$level" "$message" >> "$log_file" 2>/dev/null || true
}

write_status() {
    local level="$1"
    local message="$2"
    local color="" reset=""
    if [[ -t 1 ]]; then
        reset=$'\033[0m'
        case "$level" in
            INFO) color=$'\033[36m' ;;
            OK)   color=$'\033[32m' ;;
            SKIP) color=$'\033[90m' ;;
            WARN) color=$'\033[33m' ;;
            ERR)  color=$'\033[31m' ;;
        esac
    fi
    printf '%s[%s] %s%s\n' "$color" "$level" "$message" "$reset"
    write_upgrade_log "$level" "$message"
}

die() {
    write_status ERR "$1"
    exit 1
}

require_cmd() {
    local cmd="$1"
    local hint="${2:-$1}"
    if ! command -v "$cmd" >/dev/null 2>&1; then
        die "Required command '$cmd' not found. Install $hint and retry."
    fi
}

get_github_latest_release() {
    local repo="$1"
    require_cmd curl "curl"
    local uri="https://api.github.com/repos/$repo/releases/latest"
    curl -L -sS --fail \
        -A "$USER_AGENT" \
        -H "Accept: application/vnd.github+json" \
        "$uri"
}

download_file() {
    local url="$1"
    local out_file="$2"
    require_cmd curl "curl"
    mkdir -p "$(dirname "$out_file")"
    curl -L -sS --fail -A "$USER_AGENT" -o "$out_file" "$url" \
        || die "Download failed for '$url'."
}

assert_file_sha256() {
    local file_path="$1"
    local expected_hash="$2"
    local actual expected
    expected="$(printf '%s' "$expected_hash" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')"
    if command -v sha256sum >/dev/null 2>&1; then
        actual="$(sha256sum "$file_path" | awk '{print tolower($1)}')"
    elif command -v shasum >/dev/null 2>&1; then
        actual="$(shasum -a 256 "$file_path" | awk '{print tolower($1)}')"
    else
        die "No SHA-256 tool found (install coreutils/sha256sum)."
    fi
    if [[ "$actual" != "$expected" ]]; then
        die "SHA-256 mismatch for '$file_path'. Expected $expected, got $actual."
    fi
}

expand_archive_safe() {
    local archive_path="$1"
    local destination="$2"
    rm -rf "$destination"
    mkdir -p "$destination"

    case "${archive_path,,}" in
        *.zip)
            if command -v unzip >/dev/null 2>&1; then
                unzip -q -o "$archive_path" -d "$destination" \
                    || die "unzip extraction failed for '$archive_path'."
                return
            fi
            if command -v python3 >/dev/null 2>&1; then
                python3 -m zipfile -e "$archive_path" "$destination" \
                    || die "python3 zipfile extraction failed for '$archive_path'."
                return
            fi
            if command -v 7z >/dev/null 2>&1; then
                7z x "$archive_path" "-o$destination" -y >/dev/null \
                    || die "7z extraction failed for '$archive_path'."
                return
            fi
            die "No zip extractor found for '$archive_path' (install unzip or python3)."
            ;;
        *)
            if command -v tar >/dev/null 2>&1; then
                tar -xf "$archive_path" -C "$destination" \
                    || die "tar extraction failed for '$archive_path'."
                return
            fi
            die "No archive extractor found for '$archive_path' (install tar)."
            ;;
    esac
}

assert_no_running_mpv() {
    local pids=""
    if command -v pgrep >/dev/null 2>&1; then
        pids="$(pgrep -x mpv 2>/dev/null | paste -sd ', ' - || true)"
    fi
    if [[ -n "$pids" ]]; then
        die "mpv is currently running (PID: $pids). Close mpv before modifying mpv binaries."
    fi
}

manifest_get() {
    local key="$1"
    local default_val="${2:-}"
    if [[ ! -f "$MANIFEST_PATH" ]] || [[ ! -s "$MANIFEST_PATH" ]]; then
        printf '%s\n' "$default_val"
        return
    fi
    require_cmd jq "jq"
    local val
    val="$(jq -r --arg k "$key" 'if has($k) and .[$k] != null then .[$k] else empty end' "$MANIFEST_PATH" 2>/dev/null || true)"
    if [[ -n "$val" ]]; then
        printf '%s\n' "$val"
    else
        printf '%s\n' "$default_val"
    fi
}

manifest_set() {
    local key="$1"
    local val="$2"
    require_cmd jq "jq"
    local tmp
    tmp="$(mktemp "$COMMON_SH_DIR/.versions.json.XXXXXX")"
    if [[ -f "$MANIFEST_PATH" ]] && [[ -s "$MANIFEST_PATH" ]]; then
        jq --arg k "$key" --arg v "$val" '.[$k] = $v' "$MANIFEST_PATH" > "$tmp"
    else
        jq -n --arg k "$key" --arg v "$val" '{($k): $v}' > "$tmp"
    fi
    mv -f "$tmp" "$MANIFEST_PATH"
}

manifest_delete() {
    local key="$1"
    if [[ ! -f "$MANIFEST_PATH" ]] || [[ ! -s "$MANIFEST_PATH" ]]; then
        return
    fi
    require_cmd jq "jq"
    local tmp
    tmp="$(mktemp "$COMMON_SH_DIR/.versions.json.XXXXXX")"
    jq --arg k "$key" 'del(.[$k])' "$MANIFEST_PATH" > "$tmp"
    mv -f "$tmp" "$MANIFEST_PATH"
}

new_staging_dir() {
    local name="$1"
    local dir="$STAGING_ROOT/$name"
    rm -rf "$dir"
    mkdir -p "$dir"
    printf '%s\n' "$dir"
}

remove_staging_root() {
    rm -rf "$STAGING_ROOT" 2>/dev/null || true
}

backup_target_files() {
    local target="$1"
    local dest_dir="$2"
    local prev_version="$3"
    shift 3
    local file_names=("$@")

    require_cmd jq "jq"
    local backup_dir="$BACKUP_ROOT/$target"
    local files_dir="$backup_dir/files"
    rm -rf "$backup_dir"
    mkdir -p "$files_dir"

    local added_files=()
    local name src
    for name in "${file_names[@]}"; do
        src="$dest_dir/$name"
        if [[ -e "$src" ]]; then
            cp -pf "$src" "$files_dir/$name"
        else
            added_files+=("$name")
        fi
    done

    local rel_dest="$dest_dir"
    if [[ "$dest_dir" == "$REPO_ROOT" ]]; then
        rel_dest="."
    elif [[ "$dest_dir" == "$REPO_ROOT/"* ]]; then
        rel_dest="${dest_dir#"$REPO_ROOT/"}"
    fi

    local added_json="[]"
    if [[ "${#added_files[@]}" -gt 0 ]]; then
        added_json="$(printf '%s\n' "${added_files[@]}" | jq -R . | jq -s .)"
    fi

    local ts
    ts="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    jq -n \
        --arg target "$target" \
        --arg destination "$rel_dest" \
        --arg previousVersion "$prev_version" \
        --argjson addedFiles "$added_json" \
        --arg timestamp "$ts" \
        '{target: $target, destination: $destination, previousVersion: $previousVersion, addedFiles: $addedFiles, timestamp: $timestamp}' \
        > "$backup_dir/meta.json"
}

restore_target_backup() {
    local target="$1"
    require_cmd jq "jq"
    local backup_dir="$BACKUP_ROOT/$target"
    local meta_path="$backup_dir/meta.json"

    if [[ ! -f "$meta_path" ]]; then
        write_status WARN "No backup found for '$target' to roll back."
        return 0
    fi

    if [[ "$target" == "mpv" ]]; then
        assert_no_running_mpv
    fi

    local rel_dest prev_version dest_dir
    rel_dest="$(jq -r '.destination' "$meta_path" | tr '\\' '/')"
    prev_version="$(jq -r '.previousVersion' "$meta_path")"
    if [[ "$rel_dest" == "." ]]; then
        dest_dir="$REPO_ROOT"
    elif [[ "$rel_dest" == /* ]]; then
        dest_dir="$rel_dest"
    else
        dest_dir="$REPO_ROOT/$rel_dest"
    fi
    mkdir -p "$dest_dir"

    local added
    while IFS= read -r added; do
        if [[ -n "$added" && -e "$dest_dir/$added" ]]; then
            rm -f "$dest_dir/$added"
        fi
    done < <(jq -r '.addedFiles[]?' "$meta_path")

    local files_dir="$backup_dir/files"
    if [[ -d "$files_dir" ]]; then
        local file
        for file in "$files_dir"/*; do
            [[ -e "$file" ]] || continue
            cp -pf "$file" "$dest_dir/$(basename "$file")"
        done
    fi

    case "$prev_version" in
        "not installed"|"unknown"|"")
            manifest_delete "$target"
            ;;
        *)
            manifest_set "$target" "$prev_version"
            ;;
    esac
    write_status OK "Rolled back $target to $prev_version."
}
