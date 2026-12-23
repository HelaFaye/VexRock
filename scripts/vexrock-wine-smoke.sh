#!/usr/bin/env bash
# Verify that Wine itself starts inside the x86-64 FEX guest.
set -euo pipefail

fail() {
  printf '[vexrock-wine-smoke] ERROR: %s\n' "$*" >&2
  exit 1
}
log() {
  printf '[vexrock-wine-smoke] %s\n' "$*"
}

[[ "$(id -u)" -ne 0 ]] || fail "run as the gaming user, not root."
[[ -z "${STEAM_COMPAT_DATA_PATH:-}" && -z "${STEAM_COMPAT_SHADER_PATH:-}" ]] \
  || fail "run from the normal desktop session, outside a Steam compatibility environment."

SETUP=${VEXROCK_FEX_SETUP:-vexrock-setup-fex-rootfs}
FEXBASH=${VEXROCK_FEXBASH:-FEXBash}
command -v "$SETUP" >/dev/null 2>&1 || fail "the per-user FEX RootFS setup command is missing."
command -v "$FEXBASH" >/dev/null 2>&1 || fail "FEXBash is missing."
"$SETUP" --check || fail "the user's FEX archive/guest failed its integrity check."

GUEST_COMMAND=$(cat <<'GUEST'
set -eu
guest_arch=$(uname -m)
[ "$guest_arch" = x86_64 ] || {
  echo "unexpected guest architecture: $guest_arch" >&2
  exit 41
}
wine_binary=$(dpkg-query -L wine64 | awk '$0 == "/usr/lib/wine/wine64" {print; exit}')
[ -n "$wine_binary" ] && [ -x "$wine_binary" ] || {
  echo "the pinned wine64 loader is not installed in the guest" >&2
  exit 42
}
wine_command=$(command -v wine-stable || true)
[ -n "$wine_command" ] && [ -x "$wine_command" ] || {
  echo "the Ubuntu Wine command wrapper (wine-stable) is not installed" >&2
  exit 44
}
wine_output=$("$wine_command" --version 2>&1) || {
  echo "the packaged Wine command wrapper failed to start" >&2
  exit 43
}
wine_version=$(printf '%s\n' "$wine_output" | grep -Eo 'wine-9\.[0-9]+' | tail -n 1)
[ -n "$wine_version" ] || {
  echo "unexpected Wine version output: $wine_output" >&2
  exit 43
}
printf 'FEX_GUEST_ARCH=%s\n' "$guest_arch"
printf 'WINE_GUEST_VERSION=%s\n' "$wine_version"
printf 'WINE_COMMAND=%s\n' "$wine_command"
GUEST
)

log "Starting the installed x86-64 Wine loader through FEXBash."
output=$("$FEXBASH" -c "$GUEST_COMMAND" 2>&1) || fail "Wine did not start successfully inside the FEX guest: $output"
printf '%s\n' "$output"
grep -Fqx 'FEX_GUEST_ARCH=x86_64' <<< "$output" || fail "FEX guest did not report x86_64."
grep -Eq '^WINE_GUEST_VERSION=wine-9\.' <<< "$output" || fail "Wine 9.x version marker is missing."
log "PASS: x86-64 Wine starts and reports its version under FEX."
log "This does not test Windows PE execution, Direct3D 12, VKD3D-Proton, or GTA VI."
