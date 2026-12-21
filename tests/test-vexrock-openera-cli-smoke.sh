#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
SCRIPT="$ROOT/scripts/vexrock-openera-cli-smoke.sh"
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin"

cat > "$TMP/bin/FEXBash" <<'FEX'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$VEXROCK_OPENERA_SMOKE_LOG"
case "${2:-}" in
  *OPENERA_GUEST_VISIBLE*)
    printf '%s' "${2:-}" > "$VEXROCK_OPENERA_SMOKE_PROBE"
    printf '%s\n' "${VEXROCK_OPENERA_SMOKE_VISIBLE-OPENERA_GUEST_VISIBLE=/opt/vexrock-openera/openera.exe}"
    exit 0
    ;;
esac
printf '%s' "${2:-}" > "$VEXROCK_OPENERA_SMOKE_COMMAND"
printf '%s\n' "${VEXROCK_OPENERA_SMOKE_OUTPUT:-FEX_GUEST_ARCH=x86_64
WINE_GUEST_VERSION=wine-9.0
OPENERA_CLI_HELP=passed}"
exit "${VEXROCK_OPENERA_SMOKE_EXIT:-0}"
FEX
chmod 0755 "$TMP/bin/FEXBash"

export VEXROCK_OPENERA_SMOKE_LOG="$TMP/smoke.log"
export VEXROCK_OPENERA_SMOKE_COMMAND="$TMP/guest-command.sh"
export VEXROCK_OPENERA_SMOKE_PROBE="$TMP/guest-probe.sh"
export VEXROCK_FEXBASH="$TMP/bin/FEXBash"
export PATH="$TMP/bin:$PATH"

bash "$SCRIPT" > "$TMP/out"
grep -Fqx 'FEX_GUEST_ARCH=x86_64' "$TMP/out" || fail "guest architecture marker was not accepted"
grep -Eq '^WINE_GUEST_VERSION=wine-9\.' "$TMP/out" || fail "Wine version marker was not accepted"
grep -Fqx 'OPENERA_CLI_HELP=passed' "$TMP/out" || fail "OpenEra CLI help marker was not accepted"
grep -Fq 'wine-stable' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "packaged Wine command wrapper is not used"
grep -Fq "dpkg-query -L libwine:amd64" "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "amd64 Wine builtin package paths are not discovered"
grep -Fq "dpkg-query -L libwine:i386" "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "i386 Wine builtin package paths are not discovered"
grep -Fq 'export WINEDLLPATH="$wine64_dll_root:$wine32_dll_root${WINEDLLPATH:+:$WINEDLLPATH}"' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "Wine Unix builtin search path must use package roots"
grep -Fq 'export WINEDLLDIR0="$wine64_dll_root"' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "Wine PE builtin amd64 search root is missing"
grep -Fq 'export WINEDLLDIR1="$wine32_dll_root"' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "Wine PE builtin i386 search root is missing"
grep -Fq 'WINEDLLPATH=' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "Wine Unix builtin search path is not configured"
grep -Fq 'WINE_BUILTIN_DLL_DIRS=' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "Wine PE builtin search roots are not reported"
grep -Fq 'x86_64-windows/kernel32.dll' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "amd64 Wine kernel32 is not validated"
grep -Fq 'i386-windows/kernel32.dll' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "i386 Wine kernel32 is not validated"
grep -Fq 'wineboot-stable' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "fresh prefix is not initialized"
grep -Fq 'wineserver-stable' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "packaged Wine server wrapper is not used"
grep -Fq 'WINEARCH=win64' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "64-bit prefix is not forced"
grep -Fq -- '--init' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "Wine prefix initialization is missing"
grep -Fq './openera.exe --help' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "OpenEra CLI help invocation is missing"
grep -Fq "grep -Eo 'wine-9" "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "CLI smoke does not parse Wine version"
sh -n "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "guest CLI command is not valid POSIX shell"
if grep -Fq '<<<' "$VEXROCK_OPENERA_SMOKE_COMMAND"; then fail "guest command uses Bash-only here-string syntax"; fi

grep -Fq 'test -f /opt/vexrock-openera/openera.exe' "$VEXROCK_OPENERA_SMOKE_PROBE" || fail "executable visibility is not probed inside FEX"
head -n 1 "$VEXROCK_OPENERA_SMOKE_LOG" | grep -Fq 'OPENERA_GUEST_VISIBLE' || fail "visibility probe does not run before Wine is launched"
grep -Fq 'cd /opt/vexrock-openera' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "OpenEra is not launched from the guest /opt staging directory"
if grep -Fq 'cd /tmp/vexrock-openera' "$VEXROCK_OPENERA_SMOKE_COMMAND"; then fail "OpenEra is launched from guest /tmp, which FEXBash maps to the host"; fi
for workflow in "$ROOT/.github/workflows/openera-integration-fex.yml" "$ROOT/.github/workflows/ci.yml"; do
  grep -Fq 'cp -a openera-dist/. "$guest_root/opt/vexrock-openera/"' "$workflow" || fail "$(basename "$workflow") does not stage OpenEra under the guest RootFS /opt"
  if grep -Fq '$guest_root/tmp/vexrock-openera' "$workflow"; then fail "$(basename "$workflow") still stages OpenEra under guest /tmp"; fi
done

: > "$VEXROCK_OPENERA_SMOKE_LOG"
if VEXROCK_OPENERA_SMOKE_VISIBLE='' bash "$SCRIPT" >/dev/null 2>"$TMP/invisible.err"; then
  fail "an executable invisible inside the FEX guest was accepted"
fi
grep -Fq 'is not visible inside the FEX guest' "$TMP/invisible.err" || fail "invisible executable error is not specific"
[ "$(wc -l < "$VEXROCK_OPENERA_SMOKE_LOG")" -eq 1 ] || fail "Wine was launched although openera.exe was not visible in the guest"

if VEXROCK_OPENERA_SMOKE_OUTPUT='FEX_GUEST_ARCH=aarch64
WINE_GUEST_VERSION=wine-9.0
OPENERA_CLI_HELP=passed' bash "$SCRIPT" >/dev/null 2>&1; then
  fail "non-x86-64 guest output was accepted"
fi
if VEXROCK_OPENERA_SMOKE_OUTPUT='FEX_GUEST_ARCH=x86_64
WINE_GUEST_VERSION=wine-10.0
OPENERA_CLI_HELP=passed' bash "$SCRIPT" >/dev/null 2>&1; then
  fail "unexpected Wine major version was accepted"
fi
if VEXROCK_OPENERA_SMOKE_OUTPUT='FEX_GUEST_ARCH=x86_64
WINE_GUEST_VERSION=wine-9.0
OPENERA_CLI_HELP=missing' bash "$SCRIPT" >/dev/null 2>&1; then
  fail "missing OpenEra CLI help was accepted"
fi
if VEXROCK_OPENERA_SMOKE_EXIT=1 bash "$SCRIPT" >/dev/null 2>&1; then
  fail "FEX/Wine CLI launch failure was accepted"
fi

printf 'PASS: OpenEra CLI smoke requires initialized 64-bit Wine and the expected help output.\n'
printf 'PASS: openera.exe must be visible at /opt/vexrock-openera inside FEX before Wine starts; guest /tmp staging is rejected.\n'
printf 'PASS: wrong architecture, Wine major, missing CLI output, and FEX launch errors fail closed.\n'
