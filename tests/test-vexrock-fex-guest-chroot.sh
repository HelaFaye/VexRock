#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
SCRIPT="$ROOT/scripts/vexrock-fex-guest-chroot.sh"
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT
GUEST="$TMP/guest"
mkdir -p "$TMP/bin" "$GUEST/usr/bin" "$GUEST/chroot/var/tmp" "$GUEST/var/tmp"
printf '#!/usr/bin/env python3\\n# mock FEX guest chroot entrypoint\\n' > "$GUEST/chroot.py"
printf '#!/bin/sh\n' > "$GUEST/usr/bin/python3"
chmod 0755 "$GUEST/usr/bin/python3"

cat > "$TMP/bin/setup" <<'SETUP'
#!/usr/bin/env bash
case "${1:-}" in
  --path) printf '%s\n' "$VEXROCK_TEST_GUEST" ;;
  --check|--status) printf 'setup:%s\n' "$1" >> "$VEXROCK_FEX_LOG" ;;
  *) exit 64 ;;
esac
SETUP
cat > "$TMP/bin/python3" <<'PYTHON'
#!/usr/bin/env bash
set -euo pipefail
[[ "$1" == "$VEXROCK_TEST_GUEST/chroot.py" ]] || exit 71
shift
printf 'python3' >> "$VEXROCK_FEX_LOG"
printf ' <%s>' "$@" >> "$VEXROCK_FEX_LOG"
printf '\n' >> "$VEXROCK_FEX_LOG"
if [[ "${3:-}" == -lc ]]; then
  payload=${4:?missing guest shell payload}
  relative=$(printf '%s\n' "$payload" | sed -n "s/.* > '\([^']*\)'.*/\1/p" | tail -n 1)
  [[ "$relative" == /var/tmp/.vexrock-chroot-*.status ]] || exit 72
  mkdir -p "$VEXROCK_TEST_GUEST/chroot/var/tmp"
  printf '%s\n' "${VEXROCK_TEST_GUEST_STATUS:-0}" > "$VEXROCK_TEST_GUEST/chroot$relative"
fi
PYTHON
for tool in sudo mount umount chroot patchelf readelf ldd FEX FEXServer; do
  cat > "$TMP/bin/$tool" <<'TOOL'
#!/usr/bin/env bash
printf '%s' "${0##*/}" >> "$VEXROCK_FEX_LOG"
printf ' <%s>' "$@" >> "$VEXROCK_FEX_LOG"
printf '\n' >> "$VEXROCK_FEX_LOG"
TOOL
  chmod 0755 "$TMP/bin/$tool"
done
cat > "$TMP/bin/mountpoint" <<'MOUNTPOINT'
#!/usr/bin/env bash
[[ "${VEXROCK_TEST_STALE_MOUNT:-0}" == 1 ]] && exit 0
exit 1
MOUNTPOINT
chmod 0755 "$TMP/bin/setup" "$TMP/bin/python3" "$TMP/bin/mountpoint"

export VEXROCK_TEST_GUEST="$GUEST"
export VEXROCK_FEX_LOG="$TMP/fex.log"
export VEXROCK_FEX_SETUP="$TMP/bin/setup"
export VEXROCK_PYTHON="$TMP/bin/python3"
export PATH="$TMP/bin:$PATH"

bash "$SCRIPT" --help >/dev/null
bash "$SCRIPT" --check
bash "$SCRIPT" --status
! grep -q '^sudo ' "$VEXROCK_FEX_LOG" || fail "read-only preflight unexpectedly requested sudo"
! grep -q '^python3 ' "$VEXROCK_FEX_LOG" || fail "read-only preflight unexpectedly entered the guest"

bash "$SCRIPT" --command 'apt-get update && apt-get install -y wine64'
grep -Fq 'python3 <' "$VEXROCK_FEX_LOG" || fail "chroot.py did not run"
grep -Fq '<chroot> </bin/bash> <-lc>' "$VEXROCK_FEX_LOG" || fail "guest Bash command was not passed to chroot.py"
for status_file in "$GUEST/chroot/var/tmp/".vexrock-chroot-*.status; do
  [[ ! -e "$status_file" ]] || fail "guest command status marker was not cleaned up"
done

set +e
VEXROCK_TEST_GUEST_STATUS=37 bash "$SCRIPT" --command 'apt-get install intentionally-missing-package' >/dev/null 2>&1
status=$?
set -e
[[ "$status" -eq 37 ]] || fail "guest command exit status was not propagated (got $status)"

: > "$VEXROCK_FEX_LOG"
bash "$SCRIPT"
grep -Fq '<chroot> </bin/bash> <-i>' "$VEXROCK_FEX_LOG" || fail "interactive guest shell was not opened"

if VEXROCK_TEST_STALE_MOUNT=1 bash "$SCRIPT" --check >/dev/null 2>&1; then
  fail "stale guest mount was accepted"
fi
if STEAM_COMPAT_DATA_PATH="$TMP/steam" bash "$SCRIPT" --check >/dev/null 2>&1; then
  fail "Steam compatibility environment was accepted"
fi

printf 'PASS: official FEX chroot wrapper preflight, command execution, status propagation, and interactive shell.\n'
printf 'PASS: stale mounts and Steam compatibility environments fail closed.\n'
