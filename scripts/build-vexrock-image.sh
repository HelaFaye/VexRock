#!/usr/bin/env bash
# Build VexRock on the shared mi50-arm image builder. The core owns all
# kernel/AMDGPU/KFD/firmware/ROCm work; VexRock supplies only its pinned
# downstream user-space customizer.
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
# shellcheck source=scripts/vexrock-origin.sh
source "$ROOT/scripts/vexrock-origin.sh"
fail() { printf '[vexrock-build] ERROR: %s\n' "$*" >&2; exit 1; }
log() { printf '[vexrock-build] %s\n' "$*"; }

usage() {
  cat <<'USAGE'
Usage: scripts/build-vexrock-image.sh [all|image] [--check-only]

  all          Build the MI50 core ROCm prefix and VexRock image (first build).
  image        Reuse an existing validated MI50 ROCm prefix and rebuild the image.
  --check-only Run the shared mi50-arm preflight only; no image is built.

Required environment:
  MI50_BUILDER_ROOT  Persistent x86-64 build storage (at least 120 GiB for all,
                     or 50 GiB for image mode).

The script delegates all kernel/AMDGPU/KFD/firmware/ROCm work to the pinned
platform/mi50-arm submodule. VexRock fetches the exact tested HelaFaye/FEX
ARMv8.0 artifact and supplies it through the core's verified downstream payload contract.
USAGE
}

MODE=all
MODE_SET=0
ARGS=()
for arg in "$@"; do
  case "$arg" in
    all|image)
      [ "$MODE_SET" -eq 0 ] || fail 'Specify only one build mode.'
      MODE=$arg
      MODE_SET=1
      ;;
    --check-only)
      ARGS+=("$arg")
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    --publish|--no-publish)
      fail 'VexRock image publication is not enabled by this wrapper; build locally and publish only after the image has been qualified.'
      ;;
    *)
      usage
      fail "Unknown argument: $arg"
      ;;
  esac
done

[ -n "${MI50_BUILDER_ROOT:-}" ] || fail 'Set MI50_BUILDER_ROOT to a persistent build volume; do not build in the repository.'
mkdir -p -- "$MI50_BUILDER_ROOT"
BUILDER_ROOT=$(cd -- "$MI50_BUILDER_ROOT" && pwd -P)
case "$BUILDER_ROOT" in
  "$ROOT"|"$ROOT"/*) fail 'MI50_BUILDER_ROOT must resolve outside the VexRock checkout.' ;;
esac
export MI50_BUILDER_ROOT="$BUILDER_ROOT"
[ -d "$ROOT/platform/mi50-arm" ] || fail 'The platform/mi50-arm submodule is missing; initialize submodules before building.'
[ -x "$ROOT/platform/mi50-arm/scripts/run-mi50-resolute-image-local.sh" ] \
  || fail 'The pinned mi50-arm image runner is missing or not executable.'

bash "$ROOT/scripts/validate-platform-core.sh" || fail 'The VexRock shared-core pin check failed.'

CORE_ROOT=$(cd -- "$ROOT/platform/mi50-arm" && pwd -P)
CORE_SHA=$(git -C "$CORE_ROOT" rev-parse HEAD)
LOCK_SHA=$(sed -n 's/^MI50_CORE_COMMIT="\([0-9a-f]\{40\}\)"$/\1/p' "$ROOT/userpatches/config/platform-core.lock")
[ "$CORE_SHA" = "$LOCK_SHA" ] || fail "Core checkout $CORE_SHA does not match the lock $LOCK_SHA."

VEXROCK_SHA=$(git -C "$ROOT" rev-parse HEAD)
VEXROCK_ORIGIN=$(git -C "$ROOT" remote get-url origin)
vexrock_is_canonical_origin "$VEXROCK_ORIGIN" \
  || fail "Unexpected VexRock origin (expected HelaFaye/VexRock): $VEXROCK_ORIGIN"
[ -z "$(git -C "$ROOT" status --porcelain --untracked-files=all)" ] \
  || fail 'VexRock checkout must be clean and committed before image assembly.'

HOOK_PATH=scripts/vexrock-customize-image.sh
HOOK="$ROOT/$HOOK_PATH"
[ -f "$HOOK" ] && [ ! -L "$HOOK" ] || fail "Missing or unsafe downstream customizer: $HOOK"
git -C "$ROOT" ls-files --error-unmatch -- "$HOOK_PATH" >/dev/null 2>&1 \
  || fail 'VexRock image customizer is not tracked by Git.'
HOOK_SHA256=$(sha256sum "$HOOK" | awk '{print $1}')
bash -n "$HOOK" || fail 'VexRock image customizer has invalid Bash syntax.'

export MI50_DOWNSTREAM_ID=vexrock
export MI50_DOWNSTREAM_ROOT="$ROOT"
export MI50_DOWNSTREAM_REPOSITORY="$VEXROCK_ORIGIN"
export MI50_DOWNSTREAM_COMMIT="$VEXROCK_SHA"
export MI50_DOWNSTREAM_HOOK_PATH="$HOOK_PATH"
export MI50_DOWNSTREAM_HOOK_SHA256="$HOOK_SHA256"

# --check-only validates builder capacity and source pins without fetching
# binaries or entering the image preparation pipeline.
CHECK_ONLY=0
for arg in "${ARGS[@]}"; do
  [[ "$arg" == --check-only ]] && CHECK_ONLY=1
done
if [ "$CHECK_ONLY" -eq 0 ]; then
  # Require the immutable shared-core revision to implement the generic,
  # checksum-verified payload API before trying to build a FEX-backed image.
  grep -q 'MI50_DOWNSTREAM_PAYLOAD_PATH' "$CORE_ROOT/scripts/mi50-downstream-layer.sh" \
    || fail "Pinned mi50-arm core $CORE_SHA predates the verified downstream payload API; update the platform-core pin after mi50-arm PR #24 is validated and merged."

  # The fetcher fails closed unless a successful FEX PR workflow exists for
  # the exact source SHA in fex-source.lock. There is no PPA fallback.
  # shellcheck source=userpatches/config/fex-source.lock
  source "$ROOT/userpatches/config/fex-source.lock"
  FEX_CACHE_DIR="$MI50_BUILDER_ROOT/artifacts/vexrock-fex/$FEX_SOURCE_COMMIT"
  FEX_ARTIFACT_PATH=$(bash "$ROOT/scripts/fetch-vexrock-fex-artifact.sh" --output-dir "$FEX_CACHE_DIR") \
    || fail "Could not obtain the tested fork-local FEX artifact."
  FEX_ARTIFACT_SHA256=$(sha256sum "$FEX_ARTIFACT_PATH" | awk '{print $1}')
  export MI50_DOWNSTREAM_PAYLOAD_PATH="$FEX_ARTIFACT_PATH"
  export MI50_DOWNSTREAM_PAYLOAD_NAME="vexrock-fex-runtime.tar.gz"
  export MI50_DOWNSTREAM_PAYLOAD_SHA256="$FEX_ARTIFACT_SHA256"
  log "FEX source: $FEX_REPOSITORY @ $FEX_SOURCE_COMMIT"
  log "FEX install artifact SHA-256: $FEX_ARTIFACT_SHA256"
fi

log "VexRock source: $VEXROCK_SHA"
log "Shared platform core: $CORE_SHA"
log "Downstream customizer SHA-256: $HOOK_SHA256"
log "Delegating mode '$MODE' to mi50-arm; no parallel kernel/ROCm build is performed."

bash "$CORE_ROOT/scripts/run-mi50-resolute-image-local.sh" "$MODE" "${ARGS[@]}"
