#!/usr/bin/env bash
# Run a tiny x86-64 guest command through FEXBash. Run as the gaming user.
set -euo pipefail

fail() {
  printf '[vexrock-fex-smoke] ERROR: %s\n' "$*" >&2
  exit 1
}

[[ "$(id -u)" -ne 0 ]] || fail "run as the gaming user, not root."
[[ -z "${STEAM_COMPAT_DATA_PATH:-}" && -z "${STEAM_COMPAT_SHADER_PATH:-}" ]] \
  || fail "run outside a Steam compatibility environment."

SETUP=${VEXROCK_FEX_SETUP:-vexrock-setup-fex-rootfs}
FEXBASH=${VEXROCK_FEXBASH:-FEXBash}
command -v "$SETUP" >/dev/null 2>&1 || fail "VexRock FEX RootFS setup command is missing."
command -v "$FEXBASH" >/dev/null 2>&1 || fail "FEXBash is missing; install the pinned FEX host package."
"$SETUP" --check || fail "the per-user writable FEX guest is not ready or failed integrity verification."

output=$("$FEXBASH" -c 'test -x /bin/bash && test "$(uname -m)" = x86_64 && printf "FEX_GUEST_ARCH=%s\n" "$(uname -m)"' 2>&1) \
  || fail "FEXBash could not execute the x86-64 guest shell: $output"
printf '%s\n' "$output"
grep -Fqx 'FEX_GUEST_ARCH=x86_64' <<< "$output" \
  || fail "the guest did not report x86_64; this is not a successful translation test."
printf '[vexrock-fex-smoke] PASS: FEX executed a command in the x86-64 guest.\n'
