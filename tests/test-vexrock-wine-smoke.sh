#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
SCRIPT="$ROOT/scripts/vexrock-wine-smoke.sh"
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin"
cat > "$TMP/bin/setup" <<'SETUP'
#!/usr/bin/env bash
[[ "${1:-}" == --check ]] || exit 64
printf '%s\n' "$1" >> "$VEXROCK_WINE_SMOKE_LOG"
SETUP
cat > "$TMP/bin/FEXBash" <<'FEX'
#!/usr/bin/env bash
printf 'FEXBash' >> "$VEXROCK_WINE_SMOKE_LOG"
printf ' <%s>' "$@" >> "$VEXROCK_WINE_SMOKE_LOG"
printf '\n' >> "$VEXROCK_WINE_SMOKE_LOG"
printf '%s' "${2:-}" > "$VEXROCK_WINE_SMOKE_COMMAND"
printf '%s\n' "${VEXROCK_WINE_SMOKE_OUTPUT:-FEX_GUEST_ARCH=x86_64
WINE_GUEST_VERSION=wine-9.0}"
exit "${VEXROCK_WINE_SMOKE_EXIT:-0}"
FEX
chmod 0755 "$TMP/bin/setup" "$TMP/bin/FEXBash"
export VEXROCK_WINE_SMOKE_LOG="$TMP/smoke.log"
export VEXROCK_WINE_SMOKE_COMMAND="$TMP/guest-command.sh"
export VEXROCK_FEX_SETUP="$TMP/bin/setup"
export VEXROCK_FEXBASH="$TMP/bin/FEXBash"
export PATH="$TMP/bin:$PATH"

bash "$SCRIPT" > "$TMP/out"
grep -Fqx 'FEX_GUEST_ARCH=x86_64' "$TMP/out" || fail "guest architecture marker was not accepted"
grep -Eq '^WINE_GUEST_VERSION=wine-9\.' "$TMP/out" || fail "Wine version marker was not accepted"
grep -Fq '<-c>' "$VEXROCK_WINE_SMOKE_LOG" || fail "FEXBash command mode was not used"
grep -Fqx -- '--check' "$VEXROCK_WINE_SMOKE_LOG" || fail "RootFS integrity check was not performed"
grep -Fq 'command -v wine-stable' "$VEXROCK_WINE_SMOKE_COMMAND" || fail "packaged Wine wrapper is not checked"
grep -Fq '"$wine_command" --version' "$VEXROCK_WINE_SMOKE_COMMAND" || fail "version smoke does not invoke the packaged Wine wrapper"
grep -Fq "grep -Eo 'wine-9" "$VEXROCK_WINE_SMOKE_COMMAND" || fail "version smoke does not parse Wine version"
sh -n "$VEXROCK_WINE_SMOKE_COMMAND" || fail "guest Wine command is not valid POSIX shell"
if grep -Fq '<<<' "$VEXROCK_WINE_SMOKE_COMMAND"; then fail "guest command uses Bash-only here-string syntax"; fi

if VEXROCK_WINE_SMOKE_OUTPUT='FEX_GUEST_ARCH=aarch64
WINE_GUEST_VERSION=wine-9.0' bash "$SCRIPT" >/dev/null 2>&1; then
  fail "non-x86-64 guest output was accepted"
fi
if VEXROCK_WINE_SMOKE_OUTPUT='FEX_GUEST_ARCH=x86_64
WINE_GUEST_VERSION=wine-10.0' bash "$SCRIPT" >/dev/null 2>&1; then
  fail "unexpected Wine major version was accepted"
fi
if VEXROCK_WINE_SMOKE_EXIT=44 bash "$SCRIPT" >/dev/null 2>&1; then
  fail "FEXBash launch failure was accepted"
fi
if STEAM_COMPAT_DATA_PATH="$TMP/steam" bash "$SCRIPT" >/dev/null 2>&1; then
  fail "Steam compatibility environment was accepted"
fi

printf 'PASS: Wine smoke validates FEX x86-64 guest and Wine 9.x startup markers.\n'
printf 'PASS: wrong guest architecture, wrong Wine major, launch failures, and Steam context fail closed.\n'
