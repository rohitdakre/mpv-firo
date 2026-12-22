#!/usr/bin/env bash
# Upgrades yt-dlp and Anime4K shaders from official GitHub releases and checks
# system mpv against official mpv-player/mpv releases without touching portable_config/.
#
# Usage:
#   ./upgrade.sh --check-only
#   ./upgrade.sh
#   ./upgrade.sh --target ytdlp
#   ./upgrade.sh --target shaders --force
#   ./upgrade.sh --rollback
#   ./upgrade.sh --target ytdlp --rollback

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS_DIR="$SCRIPT_DIR/tools"
# shellcheck source=tools/common.sh
source "$TOOLS_DIR/common.sh"

TARGET="all"
CHECK_ONLY=false
FORCE=false
ROLLBACK=false

usage() {
    cat <<'EOF'
Usage: ./upgrade.sh [options]

Options:
  -t, --target <all|mpv|ytdlp|shaders>  Component to check or upgrade (default: all)
  -c, --check-only                      Dry run: compare current vs latest versions
  -f, --force                           Reinstall even if already on latest version
  -r, --rollback                        Roll back to the previous backup
  -h, --help                            Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -t|--target)
            shift
            [[ $# -gt 0 ]] || die "Missing value for --target"
            TARGET="$1"
            ;;
        --target=*)
            TARGET="${1#*=}"
            ;;
        -c|--check-only) CHECK_ONLY=true ;;
        -f|--force)      FORCE=true ;;
        -r|--rollback)   ROLLBACK=true ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            die "Unknown argument: $1 (try --help)"
            ;;
    esac
    shift
done

case "$TARGET" in
    all|mpv|ytdlp|shaders) ;;
    *) die "Invalid target '$TARGET'. Expected one of: all, mpv, ytdlp, shaders." ;;
esac

COMMON_ARGS=()
if $ROLLBACK; then
    COMMON_ARGS+=(--rollback)
else
    $CHECK_ONLY && COMMON_ARGS+=(--check-only)
    $FORCE && COMMON_ARGS+=(--force)
fi

write_upgrade_log "INFO" "--- upgrade.sh started (Target=$TARGET, CheckOnly=$CHECK_ONLY, Force=$FORCE, Rollback=$ROLLBACK) ---"

if [[ "$TARGET" == "all" || "$TARGET" == "mpv" ]]; then
    "$TOOLS_DIR/upgrade-mpv.sh" "${COMMON_ARGS[@]}"
fi
if [[ "$TARGET" == "all" || "$TARGET" == "ytdlp" ]]; then
    "$TOOLS_DIR/upgrade-ytdlp.sh" "${COMMON_ARGS[@]}"
fi
if [[ "$TARGET" == "all" || "$TARGET" == "shaders" ]]; then
    "$TOOLS_DIR/upgrade-shaders.sh" "${COMMON_ARGS[@]}"
fi

write_upgrade_log "INFO" "--- upgrade.sh finished ---"
