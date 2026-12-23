#!/usr/bin/env bash
# Armbian image hook. Arguments: RELEASE LINUXFAMILY BOARD BUILD_DESKTOP.
# Runs in the target rootfs chroot immediately before image finalization.
set -euo pipefail

RELEASE=${1:-}
LINUXFAMILY=${2:-}
BOARD=${3:-}
BUILD_DESKTOP=${4:-}

if [[ "$RELEASE/$LINUXFAMILY/$BOARD/$BUILD_DESKTOP" != "resolute/rk35xx/orangepi5-plus/yes" ]]; then
  printf 'Skipping VexRock profile hook for %s/%s/%s/desktop=%s.\n' "$RELEASE" "$LINUXFAMILY" "$BOARD" "$BUILD_DESKTOP"
  exit 0
fi

OVERLAY=${VEXROCK_OVERLAY:-/tmp/overlay}
ROOT=${VEXROCK_ROOT:-}
source_file="$OVERLAY/etc/profile.d/vexrock-gpu.sh"
destination="${ROOT%/}/etc/profile.d/vexrock-gpu.sh"

if [[ ! -f "$source_file" ]]; then
  printf 'ERROR: required VexRock overlay file is missing: %s\n' "$source_file" >&2
  exit 1
fi

install -D -m 0644 "$source_file" "$destination"
printf 'Installed VexRock interactive-shell GPU environment for %s.\n' "$BOARD"
printf 'No kernel, firmware, PCIe, IRQ, zram, Vulkan, or ROCm settings were changed.\n'
