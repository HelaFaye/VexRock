#!/usr/bin/env bash
# Launch only OpenEra's CLI help under the x86-64 FEX guest and a fresh Wine prefix.
set -euo pipefail

fail() {
  printf '[vexrock-openera-smoke] ERROR: %s\n' "$*" >&2
  exit 1
}
log() {
  printf '[vexrock-openera-smoke] %s\n' "$*"
}

FEXBASH=${VEXROCK_FEXBASH:-FEXBash}
command -v "$FEXBASH" >/dev/null 2>&1 || fail "FEXBash is missing."

GUEST_COMMAND=$(cat <<'GUEST'
set -eu
guest_arch=$(uname -m)
[ "$guest_arch" = x86_64 ] || {
  echo "unexpected guest architecture: $guest_arch" >&2
  exit 61
}

cd /opt/vexrock-openera
[ -f ./openera.exe ] || {
  echo "OpenEra CLI executable is missing from the staged guest directory" >&2
  exit 62
}

wine_command=$(command -v wine-stable || true)
[ -n "$wine_command" ] && [ -x "$wine_command" ] || {
  echo "the packaged Wine command wrapper (wine-stable) is missing" >&2
  exit 63
}
wineboot_command=$(command -v wineboot-stable || true)
[ -n "$wineboot_command" ] && [ -x "$wineboot_command" ] || {
  echo "the packaged Wine prefix initializer (wineboot-stable) is missing" >&2
  exit 64
}
wine_server=$(command -v wineserver-stable || true)
[ -n "$wine_server" ] && [ -x "$wine_server" ] || {
  echo "the packaged Wine server wrapper (wineserver-stable) is missing" >&2
  exit 65
}

wine_output=$("$wine_command" --version 2>&1) || {
  echo "wine-stable could not report its version" >&2
  exit 66
}
wine_version=$(printf '%s\n' "$wine_output" | grep -Eo 'wine-9\.[0-9]+' | tail -n 1)
[ -n "$wine_version" ] || {
  echo "unexpected Wine version output: $wine_output" >&2
  exit 67
}

wine64_kernel32=$(dpkg-query -L libwine:amd64 | awk '$0 ~ /\/x86_64-windows\/kernel32\.dll$/ { print; exit }')
wine32_kernel32=$(dpkg-query -L libwine:i386 | awk '$0 ~ /\/i386-windows\/kernel32\.dll$/ { print; exit }')
[ -n "$wine64_kernel32" ] || {
  echo "libwine:amd64 does not expose its x86_64 builtin kernel32.dll" >&2
  exit 72
}
[ -n "$wine32_kernel32" ] || {
  echo "libwine:i386 does not expose its i386 builtin kernel32.dll" >&2
  exit 73
}
wine64_suffix='/x86_64-windows/kernel32.dll'
wine32_suffix='/i386-windows/kernel32.dll'
case "$wine64_kernel32" in
  *"$wine64_suffix") wine64_dll_root=${wine64_kernel32%"$wine64_suffix"} ;;
  *) echo "unexpected x86_64 Wine builtin DLL path: $wine64_kernel32" >&2; exit 74 ;;
esac
case "$wine32_kernel32" in
  *"$wine32_suffix") wine32_dll_root=${wine32_kernel32%"$wine32_suffix"} ;;
  *) echo "unexpected i386 Wine builtin DLL path: $wine32_kernel32" >&2; exit 75 ;;
esac
[ -d "$wine64_dll_root/x86_64-unix" ] || {
  echo "Wine x86_64 Unix builtin directory is missing: $wine64_dll_root/x86_64-unix" >&2
  exit 76
}
[ -d "$wine32_dll_root/i386-unix" ] || {
  echo "Wine i386 Unix builtin directory is missing: $wine32_dll_root/i386-unix" >&2
  exit 77
}
for dll in kernel32.dll kernelbase.dll ntdll.dll; do
  [ -f "$wine64_dll_root/x86_64-windows/$dll" ] || {
    echo "Wine x86_64 builtin is missing: $wine64_dll_root/x86_64-windows/$dll" >&2
    exit 78
  }
  [ -f "$wine32_dll_root/i386-windows/$dll" ] || {
    echo "Wine i386 builtin is missing: $wine32_dll_root/i386-windows/$dll" >&2
    exit 79
  }
done
# WINEDLLPATH feeds Wine's Unix builtin-library lookup.
# The PE builtin loader uses WINEDLLDIR<n> and appends its PE architecture
# directory (x86_64-windows or i386-windows) to each root.
export WINEDLLPATH="$wine64_dll_root:$wine32_dll_root${WINEDLLPATH:+:$WINEDLLPATH}"
export WINEDLLDIR0="$wine64_dll_root"
export WINEDLLDIR1="$wine32_dll_root"

wine_prefix=$(mktemp -d /tmp/vexrock-openera-wine.XXXXXX)
preserve_prefix=0
cleanup() {
  status=$?
  "$wine_server" -k >/dev/null 2>&1 || true
  if [ "$preserve_prefix" -eq 1 ] || [ "$status" -ne 0 ]; then
    printf 'WINE_PREFIX_PRESERVED=%s\\n' "$wine_prefix" >&2
  else
    rm -rf -- "$wine_prefix"
  fi
  return "$status"
}
trap cleanup EXIT

export WINEPREFIX="$wine_prefix"
export WINEARCH=win64
export WINEDEBUG=-all
"$wineboot_command" --init > "$wine_prefix/wineboot.log" 2>&1 || {
  preserve_prefix=1
  echo "Wine could not initialize the fresh 64-bit prefix" >&2
  tail -n 80 "$wine_prefix/wineboot.log" >&2 || true
  exit 68
}

output=$("$wine_command" ./openera.exe --help 2>&1) || {
  printf '%s\n' "$output" >&2
  exit 69
}
printf '%s\n' "$output" | grep -Fq 'Usage:' || {
  echo "OpenEra CLI help banner is missing" >&2
  printf '%s\n' "$output" >&2
  exit 70
}
printf '%s\n' "$output" | grep -Fq 'openera run <title folder>' || {
  echo "OpenEra run usage line is missing" >&2
  printf '%s\n' "$output" >&2
  exit 71
}

printf 'FEX_GUEST_ARCH=%s\n' "$guest_arch"
printf 'WINE_GUEST_VERSION=%s\n' "$wine_version"
printf 'WINEDLLPATH=%s\n' "$WINEDLLPATH"
printf 'WINE_BUILTIN_DLL_DIRS=%s\n' "$WINEDLLDIR0:$WINEDLLDIR1"
printf 'OPENERA_CLI_HELP=passed\n'
GUEST
)

# FEXBash is not a chroot: guest /tmp is the host's /tmp, so the executable is staged in the
# extracted RootFS under /opt and must be visible there before Wine is started.
OPENERA_GUEST_DIR=/opt/vexrock-openera
visibility=$("$FEXBASH" -c "test -f $OPENERA_GUEST_DIR/openera.exe && echo OPENERA_GUEST_VISIBLE=$OPENERA_GUEST_DIR/openera.exe" 2>&1) || true
grep -Fqx "OPENERA_GUEST_VISIBLE=$OPENERA_GUEST_DIR/openera.exe" <<< "$visibility" \
  || fail "openera.exe is not visible inside the FEX guest at $OPENERA_GUEST_DIR (stage it under the extracted RootFS's /opt, not /tmp): $visibility"
log "openera.exe is visible inside the FEX guest at $OPENERA_GUEST_DIR."

log "Launching only openera.exe --help through wine-stable inside FEX."
output=$("$FEXBASH" -c "$GUEST_COMMAND" 2>&1) || fail "OpenEra CLI did not start under FEX + Wine: $output"
printf '%s\n' "$output"
grep -Fqx 'FEX_GUEST_ARCH=x86_64' <<< "$output" || fail "FEX guest did not report x86_64."
grep -Eq '^WINE_GUEST_VERSION=wine-9\.' <<< "$output" || fail "Wine 9.x version marker is missing."
grep -Fqx 'OPENERA_CLI_HELP=passed' <<< "$output" || fail "OpenEra CLI help smoke marker is missing."
log "PASS: OpenEra CLI help ran under the x86-64 FEX guest using a fresh initialized Wine prefix."
log "This does not launch a game title or validate GameCore, Direct3D 12, VKD3D-Proton, or GTA VI."
