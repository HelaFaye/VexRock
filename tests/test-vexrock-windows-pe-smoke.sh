#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
SCRIPT="$ROOT/scripts/vexrock-windows-pe-smoke.sh"
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin"
mkdir -p "$TMP/fex-rootfs/usr/lib"
export VEXROCK_PE_SMOKE_ROOTFS="$TMP/fex-rootfs"
cat > "$TMP/bin/setup" <<'SETUP'
#!/usr/bin/env bash
case "${1:-}" in
  --check) printf '%s\n' "$1" >> "$VEXROCK_PE_SMOKE_LOG" ;;
  --path) printf '%s\n' "$VEXROCK_PE_SMOKE_ROOTFS" ;;
  *) exit 64 ;;
esac
SETUP
cat > "$TMP/bin/FEXBash" <<'FEX'
#!/usr/bin/env bash
printf 'FEXBash ROOTFS=%s' "${VEXROCK_FEX_ROOTFS_PATH:-}" >> "$VEXROCK_PE_SMOKE_LOG"
printf ' <%s>' "$@" >> "$VEXROCK_PE_SMOKE_LOG"
printf '\n' >> "$VEXROCK_PE_SMOKE_LOG"
printf '%s' "${2:-}" > "$VEXROCK_PE_SMOKE_COMMAND"
printf '%s\n' "${VEXROCK_PE_SMOKE_OUTPUT:-FEX_GUEST_ARCH=x86_64
WINE_GUEST_VERSION=wine-9.0
WINDOWS_PE_BANNER=Microsoft Windows 10.0 test}"
exit "${VEXROCK_PE_SMOKE_EXIT:-0}"
FEX
chmod 0755 "$TMP/bin/setup" "$TMP/bin/FEXBash"
export VEXROCK_PE_SMOKE_LOG="$TMP/smoke.log"
export VEXROCK_PE_SMOKE_COMMAND="$TMP/guest-command.sh"
export VEXROCK_FEX_SETUP="$TMP/bin/setup"
export VEXROCK_FEXBASH="$TMP/bin/FEXBash"
export PATH="$TMP/bin:$PATH"

bash "$SCRIPT" > "$TMP/out"
grep -Fqx 'FEX_GUEST_ARCH=x86_64' "$TMP/out" || fail "guest architecture marker was not accepted"
grep -Eq '^WINE_GUEST_VERSION=wine-9\.' "$TMP/out" || fail "Wine version marker was not accepted"
grep -Eq '^WINDOWS_PE_BANNER=.*Microsoft Windows' "$TMP/out" || fail "Windows PE banner was not accepted"
grep -Fq '<-c>' "$VEXROCK_PE_SMOKE_LOG" || fail "FEXBash command mode was not used"
grep -Fq 'wineboot-stable' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine prefix bootstrap wrapper is not used"
grep -Fq "dpkg-query -W -f='\${Version}' 'wine32:i386'" "$VEXROCK_PE_SMOKE_COMMAND" || fail "matching Wine i386 runtime is not checked"
grep -Fq "dpkg-query -L libwine:amd64" "$VEXROCK_PE_SMOKE_COMMAND" || fail "amd64 Wine builtin package paths are not discovered"
grep -Fq "dpkg-query -L libwine:i386" "$VEXROCK_PE_SMOKE_COMMAND" || fail "i386 Wine builtin package paths are not discovered"
grep -Fq 'export WINEDLLPATH="$wine64_dll_root:$wine32_dll_root${WINEDLLPATH:+:$WINEDLLPATH}"' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine Unix builtin search path must contain package roots"
grep -Fq 'export WINEDLLDIR0="$wine64_dll_root"' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine PE builtin amd64 search root is missing"
grep -Fq 'export WINEDLLDIR1="$wine32_dll_root"' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine PE builtin i386 search root is missing"
grep -Fq 'WINEDLLPATH=' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine Unix builtin package roots are not reported"
grep -Fq 'WINE_BUILTIN_DLL_DIRS=' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine PE builtin search roots are not reported"
grep -Fq '"$wine64_dll_root/x86_64-windows/$dll"' "$VEXROCK_PE_SMOKE_COMMAND" || fail "amd64 PE builtin files are not validated beneath the package root"
grep -Fq '"$wine32_dll_root/i386-windows/$dll"' "$VEXROCK_PE_SMOKE_COMMAND" || fail "i386 PE builtin files are not validated beneath the package root"
grep -Fq 'x86_64-windows/kernel32.dll' "$VEXROCK_PE_SMOKE_COMMAND" || fail "amd64 Wine kernel32 is not validated"
grep -Fq 'i386-windows/kernel32.dll' "$VEXROCK_PE_SMOKE_COMMAND" || fail "i386 Wine kernel32 is not validated"
grep -Fq 'wine-stable' "$VEXROCK_PE_SMOKE_COMMAND" || fail "packaged Wine command wrapper is not used"
grep -Fq "grep -Eo 'wine-9" "$VEXROCK_PE_SMOKE_COMMAND" || fail "PE smoke does not parse Wine version"
sh -n "$VEXROCK_PE_SMOKE_COMMAND" || fail "guest PE command is not valid POSIX shell"
if grep -Fq '<<<' "$VEXROCK_PE_SMOKE_COMMAND"; then fail "guest command uses Bash-only here-string syntax"; fi
grep -Fq 'WINEARCH=win64' "$VEXROCK_PE_SMOKE_COMMAND" || fail "64-bit Wine prefix is not forced"
grep -Fq 'WINEDEBUG=+file,+loaddll,+module,+seh' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine file and loader diagnostics are not enabled"
grep -Fq 'print_builtin_lookup_trace' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine builtin lookup failures are not traced"
grep -Fq 'ln -sfn "$guest_root" "$wine_prefix/dosdevices/z:"' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine Z: must target the extracted FEX RootFS directory, not the host root"\ngrep -Fq 'guest_root=$(cd "$guest_root" && pwd -P)' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine Z: target must be canonicalized to the extracted FEX RootFS"
grep -Fq 'ln -sfn ../drive_c "$wine_prefix/dosdevices/c:"' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine C: prefix drive is not initialized before PE startup"
grep -Fq 'WINE_PREFIX_Z_DRIVE=' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine Z: mapping is not reported"\ngrep -Fq 'FEX_ROOTFS_HOST_PATH=' "$VEXROCK_PE_SMOKE_COMMAND" || fail "FEX RootFS host path is not reported"\ngrep -Fq 'VEXROCK_FEX_ROOTFS_PATH="$GUEST_ROOT"' "$SCRIPT" || fail "actual extracted RootFS path is not passed into FEXBash"
grep -Fq 'WINE_PACKAGE_X64_KERNEL32=' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine x86_64 kernel32 path is not reported"
grep -Fq 'WINE_PREFIX_Z_X64_FILE=' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine Z: resolved x86_64 PE path is not reported"

grep -Fq -- '--init' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine prefix initialisation is missing"
grep -Fq 'WINE_PREFIX_PRESERVED=' "$VEXROCK_PE_SMOKE_COMMAND" || fail "failed prefix preservation is missing"
grep -Fq 'wineserver-stable' "$VEXROCK_PE_SMOKE_COMMAND" || fail "Wine server cleanup wrapper is not used"

if VEXROCK_PE_SMOKE_OUTPUT='FEX_GUEST_ARCH=x86_64
WINE_GUEST_VERSION=wine-9.0
WINDOWS_PE_BANNER=not-a-Windows-banner' bash "$SCRIPT" >/dev/null 2>&1; then
  fail "missing Windows version banner was accepted"
fi
if VEXROCK_PE_SMOKE_OUTPUT='FEX_GUEST_ARCH=aarch64
WINE_GUEST_VERSION=wine-9.0
WINDOWS_PE_BANNER=Microsoft Windows 10.0' bash "$SCRIPT" >/dev/null 2>&1; then
  fail "non-x86-64 guest output was accepted"
fi
if VEXROCK_PE_SMOKE_EXIT=54 bash "$SCRIPT" >/dev/null 2>&1; then
  fail "FEX/Wine Windows PE launch error was accepted"
fi
if STEAM_COMPAT_DATA_PATH="$TMP/steam" bash "$SCRIPT" >/dev/null 2>&1; then
  fail "Steam compatibility environment was accepted"
fi

printf 'PASS: Wine Windows-PE smoke wrapper requires the FEX guest and Windows cmd version banner.\n'
printf 'PASS: wrong architecture, missing banner, FEX/Wine errors, and Steam context fail closed.\n'
