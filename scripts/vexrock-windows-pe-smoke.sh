#!/usr/bin/env bash
# Verify Wine loads and executes its built-in x86-64 Windows cmd.exe PE.
set -euo pipefail

fail() {
  printf '[vexrock-pe-smoke] ERROR: %s\n' "$*" >&2
  exit 1
}
log() {
  printf '[vexrock-pe-smoke] %s\n' "$*"
}

[[ "$(id -u)" -ne 0 ]] || fail "run as the gaming user, not root."
[[ -z "${STEAM_COMPAT_DATA_PATH:-}" && -z "${STEAM_COMPAT_SHADER_PATH:-}" ]] \
  || fail "run from the normal desktop session, outside a Steam compatibility environment."

SETUP=${VEXROCK_FEX_SETUP:-vexrock-setup-fex-rootfs}
FEXBASH=${VEXROCK_FEXBASH:-FEXBash}
command -v "$SETUP" >/dev/null 2>&1 || fail "the per-user FEX RootFS setup command is missing."
command -v "$FEXBASH" >/dev/null 2>&1 || fail "FEXBash is missing."
"$SETUP" --check || fail "the user's FEX archive/guest failed its integrity check."
GUEST_ROOT=$("$SETUP" --path) || fail "could not determine the extracted FEX RootFS directory."
[[ "$GUEST_ROOT" == /* && -d "$GUEST_ROOT" && ! -L "$GUEST_ROOT" ]] \
  || fail "the extracted FEX RootFS path is not a real absolute directory: $GUEST_ROOT"

GUEST_COMMAND=$(cat <<'GUEST'
set -eu
guest_arch=$(uname -m)
[ "$guest_arch" = x86_64 ] || {
  echo "unexpected guest architecture: $guest_arch" >&2
  exit 51
}
guest_root=${VEXROCK_FEX_ROOTFS_PATH:-}
[ -n "$guest_root" ] && [ -d "$guest_root" ] || {
  echo "the host-side path to the extracted FEX RootFS is unavailable inside FEXBash" >&2
  exit 61
}
case "$guest_root" in
  /*) ;;
  *) echo "FEX RootFS host path must be absolute: $guest_root" >&2; exit 62 ;;
esac
guest_root=$(cd "$guest_root" && pwd -P) || {
  echo "could not canonicalize the extracted FEX RootFS path" >&2
  exit 63
}
[ -d "$guest_root/usr/lib" ] || {
  echo "the extracted FEX RootFS does not expose its guest /usr/lib tree: $guest_root" >&2
  exit 64
}

wine_binary=$(dpkg-query -L wine64 | awk '$0 == "/usr/lib/wine/wine64" {print; exit}')
[ -n "$wine_binary" ] && [ -x "$wine_binary" ] || {
  echo "the pinned wine64 loader is not installed in the guest" >&2
  exit 52
}
wine32_version=$(dpkg-query -W -f='${Version}' 'wine32:i386' 2>/dev/null || true)
[ "$wine32_version" = "9.0~repack-4build3" ] || {
  echo "the matching pinned wine32:i386 loader is missing; Wine prefix initialisation requires it" >&2
  exit 60
}
wine_command=$(command -v wine-stable || true)
[ -n "$wine_command" ] && [ -x "$wine_command" ] || {
  echo "the Ubuntu Wine command wrapper (wine-stable) is not installed" >&2
  exit 53
}
wineboot_binary=$(command -v wineboot-stable || true)
[ -n "$wineboot_binary" ] && [ -x "$wineboot_binary" ] || {
  echo "the pinned Wine standard suite did not install wineboot-stable" >&2
  exit 56
}
wine_server=$(command -v wineserver-stable || true)
[ -n "$wine_server" ] && [ -x "$wine_server" ] || {
  echo "the pinned Wine standard suite did not install wineserver-stable" >&2
  exit 57
}

wine_output=$("$wine_command" --version 2>&1) || {
  echo "the packaged Wine command wrapper failed to start" >&2
  exit 58
}
wine_version=$(printf '%s\n' "$wine_output" | grep -Eo 'wine-9\.[0-9]+' | tail -n 1)
[ -n "$wine_version" ] || {
  echo "unexpected Wine version output: $wine_output" >&2
  exit 58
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
printf 'WINEDLLPATH=%s\n' "$WINEDLLPATH"
printf 'WINE_BUILTIN_DLL_DIRS=%s\n' "$WINEDLLDIR0:$WINEDLLDIR1"

wine_prefix=$(mktemp -d /tmp/vexrock-wine-pe.XXXXXX)

# Wine's PE loader can be asked to resolve builtin files through the prefix's
# Z: drive before wineboot has completed its first-run drive setup. Pre-create
# the standard C: and Z: links so those first PE lookups can reach the guest's
# package files. The links are confined to this disposable prefix.
mkdir -p "$wine_prefix/dosdevices" "$wine_prefix/drive_c"
ln -sfn ../drive_c "$wine_prefix/dosdevices/c:"
ln -sfn "$guest_root" "$wine_prefix/dosdevices/z:"
printf 'WINE_PACKAGE_X64_KERNEL32=%s\n' "$wine64_kernel32"
printf 'WINE_PACKAGE_I386_KERNEL32=%s\n' "$wine32_kernel32"
printf 'WINE_PREFIX=%s\n' "$wine_prefix"
printf 'WINE_PREFIX_Z_LINK=%s\n' "$(readlink "$wine_prefix/dosdevices/z:" || true)"
printf 'WINE_PREFIX_Z_DRIVE=%s\n' "$(readlink -f "$wine_prefix/dosdevices/z:" || true)"
printf 'FEX_ROOTFS_HOST_PATH=%s\n' "$guest_root"
printf 'WINE_PREFIX_Z_X64_FILE=%s\n' "$(readlink -m "$wine_prefix/dosdevices/z:/usr/lib/x86_64-linux-gnu/wine/x86_64-windows/kernel32.dll")"
printf 'WINE_PREFIX_Z_I386_FILE=%s\n' "$(readlink -m "$wine_prefix/dosdevices/z:/usr/lib/i386-linux-gnu/wine/i386-windows/kernel32.dll")"
ls -ld "$wine_prefix" "$wine_prefix/dosdevices" "$wine_prefix/dosdevices/z:" \
  /usr /usr/lib /usr/lib/x86_64-linux-gnu /usr/lib/i386-linux-gnu >&2
stat -Lc 'WINE_PACKAGE_STAT=%a %u:%g %s %n' "$wine64_kernel32" "$wine32_kernel32" >&2
[ "$(readlink -f "$wine_prefix/dosdevices/z:")" = "$guest_root" ] || {
  echo "Wine prefix Z: drive does not resolve to the extracted FEX RootFS directory" >&2
  exit 80
}
[ -r "$wine_prefix/dosdevices/z:/usr/lib/x86_64-linux-gnu/wine/x86_64-windows/kernel32.dll" ] || {
  echo "Wine prefix Z: drive cannot read the x86_64 kernel32.dll package file" >&2
  stat -L "$wine_prefix/dosdevices/z:/usr/lib/x86_64-linux-gnu/wine/x86_64-windows/kernel32.dll" >&2 || true
  exit 81
}
[ -r "$wine_prefix/dosdevices/z:/usr/lib/i386-linux-gnu/wine/i386-windows/kernel32.dll" ] || {
  echo "Wine prefix Z: drive cannot read the i386 kernel32.dll package file" >&2
  stat -L "$wine_prefix/dosdevices/z:/usr/lib/i386-linux-gnu/wine/i386-windows/kernel32.dll" >&2 || true
  exit 82
}
preserve_prefix=0
cleanup() {
  status=$?
  WINEPREFIX="$wine_prefix" "$wine_server" -k >/dev/null 2>&1 || true
  if [ "$preserve_prefix" -eq 1 ] || [ "$status" -ne 0 ]; then
    printf 'WINE_PREFIX_PRESERVED=%s\n' "$wine_prefix" >&2
    for dll in kernel32.dll kernelbase.dll ntdll.dll; do
      path="$wine_prefix/drive_c/windows/system32/$dll"
      if [ -e "$path" ]; then
        printf 'WINE_PREFIX_FILE_PRESENT=%s\n' "$path" >&2
      else
        printf 'WINE_PREFIX_FILE_MISSING=%s\n' "$path" >&2
      fi
    done
    find "$wine_prefix/drive_c/windows" -maxdepth 2 -type f \
      \( -iname 'kernel32.dll' -o -iname 'kernelbase.dll' -o -iname 'ntdll.dll' \) \
      -print 2>/dev/null | head -n 30 >&2 || true
  else
    rm -rf -- "$wine_prefix"
  fi
  return "$status"
}
trap cleanup EXIT

# Use Ubuntu's stable wrappers for both prefix initialisation and PE launch.
# Calling /usr/lib/wine/wine64 directly bypasses the wrapper's loader setup.
# Force a clean 64-bit prefix and retain loader diagnostics when startup fails.
export WINEPREFIX="$wine_prefix"
export WINEARCH=win64
export WINEDEBUG=+file,+loaddll,+module,+seh

print_builtin_lookup_trace() {
  log_file=$1
  echo "Wine builtin DLL lookup trace (package roots and kernel32 paths):" >&2
  grep -Ei 'kernel32|kernelbase|ntdll|x86_64-windows|i386-windows|x86_64-unix|i386-unix|WINEDLLDIR|status=c0000135|err:module|open.*wine' \
    "$log_file" | tail -n 180 >&2 || true
}

if "$wineboot_binary" --init > "$wine_prefix/wineboot.log" 2>&1; then
  :
else
  preserve_prefix=1
  echo "wineboot-stable failed while initialising the 64-bit prefix" >&2
  print_builtin_lookup_trace "$wine_prefix/wineboot.log"
  tail -n 100 "$wine_prefix/wineboot.log" >&2 || true
  exit 54
fi

# Wine's built-in cmd.exe is a Windows PE shipped by Wine; invoking "ver"
# exercises the x86-64 Windows loader without a user-supplied executable.
if "$wine_command" cmd /c ver > "$wine_prefix/cmd.log" 2>&1; then
  :
else
  preserve_prefix=1
  echo "wine-stable could not execute its built-in Windows cmd.exe" >&2
  print_builtin_lookup_trace "$wine_prefix/cmd.log"
  tail -n 120 "$wine_prefix/cmd.log" >&2 || true
  exit 55
fi
if ! grep -Fq 'Microsoft Windows' "$wine_prefix/cmd.log"; then
  preserve_prefix=1
  echo "Wine cmd.exe did not return a Microsoft Windows version banner" >&2
  tail -n 120 "$wine_prefix/cmd.log" >&2 || true
  exit 59
fi

cmd_banner=$(grep -m 1 -F 'Microsoft Windows' "$wine_prefix/cmd.log" | tr -d '\r')
printf 'FEX_GUEST_ARCH=%s\n' "$guest_arch"
printf 'WINE_GUEST_VERSION=%s\n' "$wine_version"
printf 'WINE32_GUEST_VERSION=%s\n' "$wine32_version"
printf 'WINE_COMMAND=%s\n' "$wine_command"
printf 'WINEDLLPATH=%s\n' "$WINEDLLPATH"
printf 'WINDOWS_PE_BANNER=%s\n' "$cmd_banner"
GUEST
)

log "Executing Wine's built-in x86-64 Windows cmd.exe under FEX."
output=$(VEXROCK_FEX_ROOTFS_PATH="$GUEST_ROOT" "$FEXBASH" -c "$GUEST_COMMAND" 2>&1) || fail "Wine could not execute its built-in Windows PE: $output"
printf '%s\n' "$output"
grep -Fqx 'FEX_GUEST_ARCH=x86_64' <<< "$output" || fail "FEX guest did not report x86_64."
grep -Eq '^WINE_GUEST_VERSION=wine-9\.' <<< "$output" || fail "Wine 9.x version marker is missing."
grep -Eq '^WINDOWS_PE_BANNER=.*Microsoft Windows' <<< "$output" || fail "Windows PE version banner is missing."
log "PASS: Wine executed its built-in Windows cmd.exe PE under FEX."
log "This does not test Direct3D 12, VKD3D-Proton, game launch, or GTA VI."
