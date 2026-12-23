#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
SCRIPT="$ROOT/scripts/vexrock-install-guest-wine.sh"
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin"
cat > "$TMP/bin/vexrock-fex-guest-chroot" <<'CHROOT'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$VEXROCK_WINE_LOG"
if [[ "${1:-}" == --command ]]; then
  printf '%s\n' "$2" > "$VEXROCK_WINE_COMMAND"
fi
exit "${VEXROCK_WINE_EXIT:-0}"
CHROOT
chmod 0755 "$TMP/bin/vexrock-fex-guest-chroot"

export VEXROCK_WINE_LOG="$TMP/chroot.log"
export VEXROCK_WINE_COMMAND="$TMP/guest-command.sh"
export VEXROCK_FEX_CHROOT="$TMP/bin/vexrock-fex-guest-chroot"
export PATH="$TMP/bin:$PATH"

bash "$SCRIPT"
grep -Fqx -- '--check' "$VEXROCK_WINE_LOG" || fail "writable guest readiness check was not run"
grep -Fq -- '--command ' "$VEXROCK_WINE_LOG" || fail "Wine installation was not delegated to the FEX guest chroot"
grep -Fq "WINE_VERSION='9.0~repack-4build3'" "$VEXROCK_WINE_COMMAND" || fail "Wine version was not explicitly pinned"
grep -Fq 'dpkg --add-architecture i386' "$VEXROCK_WINE_COMMAND" || fail "Wine i386 multiarch is not enabled"
grep -Fq '"wine32:i386=$WINE_VERSION"' "$VEXROCK_WINE_COMMAND" || fail "pinned wine32:i386 runtime package request missing"
grep -Fq "dpkg-query -W -f='\${Version}' 'wine32:i386'" "$VEXROCK_WINE_COMMAND" || fail "Wine i386 package version is not verified"
grep -Fq '"wine=$WINE_VERSION"' "$VEXROCK_WINE_COMMAND" || fail "pinned Wine standard-suite package request missing"
grep -Fq '"wine64=$WINE_VERSION"' "$VEXROCK_WINE_COMMAND" || fail "pinned wine64 package request missing"
grep -Fq 'command -v wine-stable' "$VEXROCK_WINE_COMMAND" || fail "packaged Wine command wrapper is not validated"
grep -Fq 'command -v wineboot-stable' "$VEXROCK_WINE_COMMAND" || fail "Wine prefix bootstrap wrapper is not validated"
grep -Fq '"wine64-preloader=$WINE_VERSION"' "$VEXROCK_WINE_COMMAND" || fail "matching pinned wine64 preloader request missing"
grep -Fq 'dpkg-query -L wine64' "$VEXROCK_WINE_COMMAND" || fail "Wine loader path is not discovered from the package"
grep -Fq '"$wine_command" --version' "$VEXROCK_WINE_COMMAND" || fail "packaged Wine wrapper version verification missing"
grep -Fq "grep -Eo 'wine-9" "$VEXROCK_WINE_COMMAND" || fail "Wine version parser does not tolerate wrapper diagnostics"

if VEXROCK_WINE_EXIT=31 bash "$SCRIPT" >/dev/null 2>&1; then
  fail "guest Wine installation failure was reported as success"
fi
if STEAM_COMPAT_DATA_PATH="$TMP/steam" bash "$SCRIPT" >/dev/null 2>&1; then
  fail "Steam compatibility environment was accepted"
fi

printf 'PASS: pinned Ubuntu 24.04 x86-64 Wine install delegates to the FEX guest chroot.\n'
printf 'PASS: version checks, guest command failures, and Steam environment fail closed.\n'
