#!/usr/bin/env bash
# LEGACY ONLY: production images must use scripts/build-vexrock-image.sh.
set -euo pipefail

usage() {
  printf 'Usage: %s --check <armbian-build-checkout>\n' "$0" >&2
  printf '       VEXROCK_ALLOW_LEGACY_IMAGE_BUILD=1 %s --legacy-build <armbian-build-checkout>\n' "$0" >&2
}
if [[ $# == 2 && $1 == --check ]]; then
  mode=check
  framework=$2
elif [[ $# == 2 && $1 == --legacy-build ]]; then
  mode=build
  framework=$2
  [[ "\${VEXROCK_ALLOW_LEGACY_IMAGE_BUILD:-}" == 1 ]] || {
    printf 'ERROR: legacy standalone Armbian image builds are disabled. Use scripts/build-vexrock-image.sh for production; set VEXROCK_ALLOW_LEGACY_IMAGE_BUILD=1 only for an intentional legacy experiment.\n' >&2
    exit 1
  }
else
  usage
  exit 2
fi

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck source=../userpatches/config/armbian-build.lock
source "$root/userpatches/config/armbian-build.lock"
die() { printf 'ERROR: %s\n' "$1" >&2; exit 1; }
[[ -d "$framework" ]] || die "framework checkout not found: $framework"
framework="$(cd -- "$framework" && pwd -P)"
[[ "$(git -C "$framework" rev-parse --show-toplevel)" == "$framework" ]] || die 'use the framework repository root'
remote="$(git -C "$framework" remote get-url origin)"
[[ "$remote" == "$ARMBIAN_REPOSITORY_URL" || "$remote" == https://github.com/armbian/build ]] || die "unexpected framework origin: $remote"
[[ "$(git -C "$framework" rev-parse HEAD)" == "$ARMBIAN_FRAMEWORK_COMMIT" ]] || die 'framework commit does not match source lock'
[[ -z "$(git -C "$framework" status --porcelain --untracked-files=all)" ]] || die 'framework checkout is dirty; preserve it and use a separate clean checkout'
board="$framework/config/boards/orangepi5-plus.conf"
[[ -f "$board" ]] || die 'Orange Pi 5 Plus board definition is missing'
[[ "$(sha256sum "$board" | awk '{print $1}')" == "$ARMBIAN_BOARD_CONFIG_SHA256" ]] || die 'board definition checksum mismatch'
bash "$root/scripts/validate-armbian-board-config.sh" "$board"
[[ -x "$framework/compile.sh" ]] || die 'compile.sh is missing or not executable'
printf 'Pinned Armbian sources and clean checkout validated.\n'
if [[ "$mode" == check ]]; then printf 'Preflight only; no image build started.\n'; exit 0; fi
(
  cd -- "$framework"
  USERPATCHES_PATH="$root/userpatches" ./compile.sh orange-pi-gaming
)
