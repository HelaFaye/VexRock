#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$root/userpatches/config/armbian-build.lock"
export USERPATCHES_PATH="$root/userpatches"
source "$USERPATCHES_PATH/config-orange-pi-gaming.conf"
[[ "$BOARD/$BRANCH/$RELEASE" == orangepi5-plus/vendor/resolute ]]
[[ "$BUILD_DESKTOP/$DESKTOP_ENVIRONMENT/$DESKTOP_TIER" == yes/kde-plasma/minimal ]]
source "$USERPATCHES_PATH/config/sources/families/rk35xx.conf"
[[ "$KERNELBRANCH" == "commit:$ARMBIAN_KERNEL_COMMIT" ]]
[[ "$BOOTBRANCH" == "commit:$ARMBIAN_UBOOT_COMMIT" ]]
if bash "$root/scripts/build-image.sh" >/dev/null 2>&1; then
  printf 'ERROR: legacy wrapper accepted missing arguments.\n' >&2
  exit 1
fi
guard_output=$(bash "$root/scripts/build-image.sh" --legacy-build "$root/does-not-exist" 2>&1) && {
  printf 'ERROR: legacy image build bypassed its explicit opt-in.\n' >&2
  exit 1
}
[[ "$guard_output" == *"legacy standalone Armbian image builds are disabled"* ]] || {
  printf 'ERROR: legacy guard did not explain the production boundary: %s\n' "$guard_output" >&2
  exit 1
}
enabled_output=$(VEXROCK_ALLOW_LEGACY_IMAGE_BUILD=1 bash "$root/scripts/build-image.sh" --legacy-build "$root/does-not-exist" 2>&1) || true
[[ "$enabled_output" == *"framework checkout not found"* ]] || {
  printf 'ERROR: explicit legacy opt-in did not reach the legacy preflight: %s\n' "$enabled_output" >&2
  exit 1
}
printf 'PASS: pinned legacy Armbian profile, source overrides, and explicit manual-build guard.\n'
