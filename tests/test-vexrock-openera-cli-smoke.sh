#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
SCRIPT="$ROOT/scripts/vexrock-openera-cli-smoke.sh"
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/fex-rootfs/usr/lib" "$TMP/fex-rootfs/opt/vexrock-openera"
: > "$TMP/fex-rootfs/opt/vexrock-openera/openera.exe"
export VEXROCK_OPENERA_SMOKE_ROOTFS="$TMP/fex-rootfs"

cat > "$TMP/bin/setup" <<'SETUP'
#!/usr/bin/env bash
case "${1:-}" in
  --path) printf '%s\n' "$VEXROCK_OPENERA_SMOKE_ROOTFS" ;;
  *) exit 64 ;;
esac
SETUP
cat > "$TMP/bin/FEXBash" <<'FEX'
#!/usr/bin/env bash
printf 'ROOTFS=%s OPENERA_DIR=%s %s\n' "${VEXROCK_FEX_ROOTFS_PATH:-}" "${VEXROCK_OPENERA_DIR:-}" "$*" >> "$VEXROCK_OPENERA_SMOKE_LOG"
case "${2:-}" in
  *OPENERA_GUEST_VISIBLE*)
    printf '%s' "${2:-}" > "$VEXROCK_OPENERA_SMOKE_PROBE"
    printf '%s\n' "${VEXROCK_OPENERA_SMOKE_VISIBLE-OPENERA_GUEST_VISIBLE=$VEXROCK_OPENERA_DIR/openera.exe}"
    exit 0
    ;;
esac
printf '%s' "${2:-}" > "$VEXROCK_OPENERA_SMOKE_COMMAND"
printf '%s\n' "${VEXROCK_OPENERA_SMOKE_OUTPUT:-FEX_GUEST_ARCH=x86_64
WINE_GUEST_VERSION=wine-9.0
OPENERA_CLI_HELP=passed}"
exit "${VEXROCK_OPENERA_SMOKE_EXIT:-0}"
FEX
chmod 0755 "$TMP/bin/setup" "$TMP/bin/FEXBash"
export VEXROCK_FEX_SETUP="$TMP/bin/setup"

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
grep -Fq 'OPENERA_WINE_STATUS=' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "a failed OpenEra launch does not report Wine's exit status"
grep -Fq 'WINEDEBUG=err+all,+loaddll,+module' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "a failed OpenEra launch is not retraced with Wine loader errors"
sh -n "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "guest CLI command is not valid POSIX shell"
if grep -Fq '<<<' "$VEXROCK_OPENERA_SMOKE_COMMAND"; then fail "guest command uses Bash-only here-string syntax"; fi

OPENERA_DIR="$TMP/fex-rootfs/opt/vexrock-openera"
grep -Fq 'cd "$VEXROCK_OPENERA_DIR" && test -f ./openera.exe' "$VEXROCK_OPENERA_SMOKE_PROBE" || fail "the probe does not enter the staged directory the launch uses"
head -n 1 "$VEXROCK_OPENERA_SMOKE_LOG" | grep -Fq "OPENERA_DIR=$OPENERA_DIR " || fail "probe does not receive the RootFS host staging directory"
head -n 1 "$VEXROCK_OPENERA_SMOKE_LOG" | grep -Fq 'OPENERA_GUEST_VISIBLE' || fail "visibility probe does not run before Wine is launched"
sed -n 2p "$VEXROCK_OPENERA_SMOKE_LOG" | grep -Fq "ROOTFS=$TMP/fex-rootfs OPENERA_DIR=$OPENERA_DIR " || fail "launch does not receive the RootFS host path and staging directory"
grep -Fq 'cd "$openera_dir"' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "OpenEra is not launched from the passed RootFS host staging directory"
grep -Fq 'ln -sfn "$guest_root" "$wine_prefix/dosdevices/z:"' "$VEXROCK_OPENERA_SMOKE_COMMAND" || fail "Wine Z: is not mapped to the extracted RootFS"
for redirected in 'cd /opt/vexrock-openera' 'cd /tmp/vexrock-openera'; do
  if grep -Fq "$redirected" "$VEXROCK_OPENERA_SMOKE_COMMAND"; then fail "OpenEra is entered through a FEX-redirected guest path: $redirected"; fi
done
for workflow in "$ROOT/.github/workflows/openera-integration-fex.yml" "$ROOT/.github/workflows/ci.yml"; do
  grep -Fq 'cp -a openera-dist/. "$guest_root/opt/vexrock-openera/"' "$workflow" || fail "$(basename "$workflow") does not stage OpenEra under the guest RootFS /opt"
  if grep -Fq '$guest_root/tmp/vexrock-openera' "$workflow"; then fail "$(basename "$workflow") still stages OpenEra under guest /tmp"; fi
  grep -B3 'run: bash scripts/vexrock-openera-cli-smoke.sh' "$workflow" | grep -Fq 'VEXROCK_FEX_SETUP:' || fail "$(basename "$workflow") does not give the OpenEra smoke its RootFS setup command"
done

: > "$VEXROCK_OPENERA_SMOKE_LOG"
rm "$TMP/fex-rootfs/opt/vexrock-openera/openera.exe"
if bash "$SCRIPT" >/dev/null 2>"$TMP/unstaged.err"; then fail "an unstaged openera.exe was accepted"; fi
grep -Fq 'is not staged in the extracted FEX RootFS' "$TMP/unstaged.err" || fail "unstaged executable error is not specific"
[ ! -s "$VEXROCK_OPENERA_SMOKE_LOG" ] || fail "FEXBash ran although openera.exe was not staged"
: > "$TMP/fex-rootfs/opt/vexrock-openera/openera.exe"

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
printf 'PASS: openera.exe is staged in the RootFS /opt, entered by its host path, and must be visible inside FEX before Wine starts.\n'
printf 'PASS: wrong architecture, Wine major, missing CLI output, and FEX launch errors fail closed.\n'
