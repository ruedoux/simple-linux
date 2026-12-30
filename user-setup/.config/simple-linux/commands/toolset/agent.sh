#!/usr/bin/env bash
set -euo pipefail

. "$SL_ROOT_DIR/.sl-lib.sh"
load_config

usage() {
  echo "Usage: sl-user toolset agent <claudecode|opencode> [--build]"
  echo ""
  echo "Runs a coding agent in a container with the current directory (or \$WORKSPACE) mounted."
  echo ""
  echo "  --build   Rebuild the image before starting"
}

require_config() {
  local name
  for name in "$@"; do
    [[ -n "${!name:-}" ]] || { error "$name not set. Add it to $SL_CONFIG_PATH" >&2; exit 1; }
  done
}

configure_claudecode() {
  require_config SL_CLAUDECODE_DIR SL_CLAUDECODE_VERSION
  local config="${CLAUDE_CONFIG:-$SL_CLAUDECODE_DIR}"
  local state_file="${CLAUDE_STATE:-$SL_CONTAINERS_PERSISTENT_DIR/claude/claude.json}"

  BUILD_TARGET="claude"
  VERSION_ARG="CLAUDE_VERSION"
  VERSION="$SL_CLAUDECODE_VERSION"
  MOUNTS=(
    -v "$config:/root/.claude"
    -v "$state_file:/root/.claude.json"
  )

  mkdir -p "$config" "$(dirname "$state_file")"
  [[ -s "$state_file" ]] || echo '{}' > "$state_file"
}

configure_opencode() {
  require_config SL_OPENCODE_DIR SL_OPENCODE_VERSION
  local config="${OPENCODE_CONFIG:-$SL_OPENCODE_DIR}"
  local persistent="$SL_CONTAINERS_PERSISTENT_DIR/opencode"
  local cache="${OPENCODE_CACHE:-$persistent/cache}"
  local share="${OPENCODE_SHARE:-$persistent/share}"
  local state="${OPENCODE_STATE:-$persistent/state}"

  BUILD_TARGET="opencode"
  VERSION_ARG="OPENCODE_VERSION"
  VERSION="$SL_OPENCODE_VERSION"
  MOUNTS=(
    -v "$config:/root/.config/opencode"
    -v "$cache:/root/.cache/opencode"
    -v "$share:/root/.local/share/opencode"
    -v "$state:/root/.local/state/opencode"
  )

  mkdir -p "$config" "$cache" "$share" "$state"
}

AGENT="${1:-}"
case "$AGENT" in
  claudecode|opencode) shift ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 1 ;;
esac

BUILD=false
case "${1:-}" in
  "") ;;
  --build) BUILD=true ;;
  *) error "Unknown option: $1" >&2; usage >&2; exit 1 ;;
esac

require_config SL_CONTAINERS_DIR SL_CONTAINERS_PERSISTENT_DIR
"configure_$AGENT"

WORKSPACE="$(realpath "${WORKSPACE:-$PWD}")"
IMAGE="$BUILD_TARGET-custom:$VERSION"
CONTAINER_NAME="$BUILD_TARGET-custom-$$"

if [[ "$BUILD" == true ]]; then
  nerdctl build --no-cache -f "$SL_CONTAINERS_DIR/agents.Dockerfile" \
    --target "$BUILD_TARGET" \
    --build-arg "$VERSION_ARG=$VERSION" \
    -t "$IMAGE" \
    "$SL_CONTAINERS_DIR"
fi

cleanup() {
  nerdctl rm -f "$CONTAINER_NAME" >/dev/null 2>&1 || true
}
trap cleanup EXIT

nerdctl run -it \
  --name "$CONTAINER_NAME" \
  --net internet \
  -v "$WORKSPACE:/workspace" \
  "${MOUNTS[@]}" \
  -w /workspace \
  "$IMAGE"
