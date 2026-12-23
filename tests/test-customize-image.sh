#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
hook="$repo_root/userpatches/customize-image.sh"
overlay="$repo_root/userpatches/overlay"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
root="$tmp/root"
test_overlay="$tmp/overlay"
mkdir -p "$test_overlay/etc/profile.d"
cp "$overlay/etc/profile.d/vexrock-gpu.sh" "$test_overlay/etc/profile.d/vexrock-gpu.sh"

VEXROCK_ROOT="$root" VEXROCK_OVERLAY="$test_overlay" bash "$hook" resolute rk35xx orangepi5-plus yes
installed="$root/etc/profile.d/vexrock-gpu.sh"
[[ -f "$installed" ]]
cmp "$test_overlay/etc/profile.d/vexrock-gpu.sh" "$installed"
[[ "$(stat -c '%a' "$installed")" == 644 ]]

# Re-running the hook must produce the same installed file.
VEXROCK_ROOT="$root" VEXROCK_OVERLAY="$test_overlay" bash "$hook" resolute rk35xx orangepi5-plus yes
cmp "$test_overlay/etc/profile.d/vexrock-gpu.sh" "$installed"

# Other boards must not receive the VexRock-specific profile.
other="$tmp/other"
VEXROCK_ROOT="$other" VEXROCK_OVERLAY="$test_overlay" bash "$hook" resolute rk35xx another-board yes
[[ ! -e "$other/etc/profile.d/vexrock-gpu.sh" ]]

# Missing overlay is a hard error for the selected profile.
if VEXROCK_ROOT="$tmp/missing" VEXROCK_OVERLAY="$tmp/no-overlay" bash "$hook" resolute rk35xx orangepi5-plus yes >/dev/null 2>&1; then
  echo "ERROR: hook accepted a missing overlay." >&2
  exit 1
fi

grep -q 'HSA_USERPTR_FOR_PAGED_MEM=0' "$installed"
! grep -q 'HSA_OVERRIDE_GFX_VERSION=' "$installed"
! grep -q 'RADV_PERFTEST=' "$installed"
printf 'PASS: VexRock image hook target guard, idempotent overlay install, and conservative GPU environment.\n'
