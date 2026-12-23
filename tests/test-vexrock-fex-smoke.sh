#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
SCRIPT="$ROOT/scripts/vexrock-fex-smoke.sh"
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin"
cat > "$TMP/bin/setup" <<'SETUP'
#!/usr/bin/env bash
[[ "${1:-}" == --check ]] || exit 64
printf 'setup:%s\n' "$1" >> "$VEXROCK_FEX_LOG"
SETUP
cat > "$TMP/bin/FEXBash" <<'FEX'
#!/usr/bin/env bash
printf 'FEXBash' >> "$VEXROCK_FEX_LOG"
printf ' <%s>' "$@" >> "$VEXROCK_FEX_LOG"
printf '\n' >> "$VEXROCK_FEX_LOG"
printf '%s' "${2:-}" > "$VEXROCK_FEX_COMMAND"
printf '%s\n' "${VEXROCK_FEX_OUTPUT:-FEX_GUEST_ARCH=x86_64}"
exit "${VEXROCK_FEX_EXIT:-0}"
FEX
chmod 0755 "$TMP/bin/setup" "$TMP/bin/FEXBash"
export VEXROCK_FEX_LOG="$TMP/fex.log"
export VEXROCK_FEX_COMMAND="$TMP/guest-command.sh"
export VEXROCK_FEX_SETUP="$TMP/bin/setup"
export VEXROCK_FEXBASH="$TMP/bin/FEXBash"
export PATH="$TMP/bin:$PATH"

bash "$SCRIPT" > "$TMP/output.log"
grep -Fqx 'FEX_GUEST_ARCH=x86_64' "$TMP/output.log" || fail "successful guest architecture marker missing"
grep -Fqx 'setup:--check' "$VEXROCK_FEX_LOG" || fail "full RootFS integrity check was not requested"
grep -Fq 'FEXBash <-c>' "$VEXROCK_FEX_LOG" || fail "FEXBash was not launched in command mode"
dash -n -c "$(cat "$VEXROCK_FEX_COMMAND")" || fail "guest command is not valid POSIX shell syntax"

if VEXROCK_FEX_OUTPUT='FEX_GUEST_ARCH=aarch64' bash "$SCRIPT" >/dev/null 2>&1; then
  fail "non-x86_64 guest output was accepted"
fi
if VEXROCK_FEX_EXIT=1 bash "$SCRIPT" >/dev/null 2>&1; then
  fail "FEXBash execution failure was accepted"
fi
if STEAM_COMPAT_DATA_PATH="$TMP/steam" bash "$SCRIPT" >/dev/null 2>&1; then
  fail "Steam compatibility environment was accepted"
fi

printf 'PASS: FEX smoke wrapper requires a verified guest and confirms x86-64 execution output.\n'
