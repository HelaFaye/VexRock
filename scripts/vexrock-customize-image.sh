#!/usr/bin/env bash
# VexRock downstream user-space layer. mi50-arm owns the kernel/driver/ROCm base.
set -euo pipefail

RELEASE=${1:-}
LINUXFAMILY=${2:-}
BOARD=${3:-}
BUILD_DESKTOP=${4:-}
ROOTFS=${VEXROCK_ROOTFS:-/}
APT_GET=${VEXROCK_APT_GET:-apt-get}
DPKG=${VEXROCK_DPKG:-dpkg}

fail() {
  printf '[vexrock] ERROR: %s\n' "$*" >&2
  exit 1
}

log() {
  printf '[vexrock] %s\n' "$*"
}

# Must equal FEX_SOURCE_COMMIT in userpatches/config/fex-source.lock; this hook
# is shipped standalone, and tests/test-vexrock-customize-image.sh checks it.
FEX_SOURCE_COMMIT="153aac214c230695dc9e78ef994292068ca20a32"
FEX_RUNTIME_ARCHIVE_NAME="mi50-downstream-payload-vexrock-fex-runtime.tar.gz"
READELF=${VEXROCK_READELF:-readelf}
LDCONFIG=${VEXROCK_LDCONFIG:-ldconfig}

install_fex_runtime() {
  local archive=$1 target_root=$2 target_arch
  [[ -f "$archive" && ! -L "$archive" && -s "$archive" ]] \
    || fail "fork-built FEX runtime archive is missing or unsafe: $archive"
  [[ -d "$target_root" ]] || fail "FEX target rootfs does not exist: $target_root"
  target_arch=$("$DPKG" --print-architecture) || fail "could not query target dpkg architecture"
  [[ "$target_arch" == arm64 ]] || fail "fork-built FEX runtime requires an arm64 target (got: $target_arch)"
  [[ ! -e "$target_root/usr/bin/FEX" && ! -L "$target_root/usr/bin/FEX" ]] \
    || fail "FEX already exists in the target rootfs; refusing to overlay a second source."

  python3 - "$archive" "$FEX_SOURCE_COMMIT" <<'PY'
import json
import sys
import tarfile
from pathlib import PurePosixPath

archive_path, expected_commit = sys.argv[1:]
expected = {
    "schema": "vexrock-fex-install-v1",
    "repository": "HelaFaye/FEX",
    "source_commit": expected_commit,
    "architecture": "arm64",
    "cpu_baseline": "armv8.0-a+crc",
    "cmake_tune_arch": "generic",
    "cmake_tune_cpu": "none",
    "install_prefix": "/usr",
    "build_thunks": True,
    "binfmt_registration": False,
    "experimental_memory_access_telemetry": "default-off; not enabled by this build",
}
required = {
    "usr/bin/FEX",
    "usr/bin/FEXBash",
    "usr/bin/FEXServer",
    "usr/bin/FEXRootFSFetcher",
    "usr/share/fex-emu",
    "usr/lib/fex-emu/HostThunks",
    "usr/share/fex-emu/GuestThunks",
    "usr/share/doc/vexrock-fex/licenses",
    "usr/share/vexrock/fex-build-manifest.json",
}
seen = set()
with tarfile.open(archive_path, "r:gz") as archive:
    members = archive.getmembers()
    if not members:
        raise SystemExit("FEX install archive is empty.")
    for member in members:
        path = PurePosixPath(member.name)
        if member.name == "usr":
            if not member.isdir():
                raise SystemExit("FEX install archive root 'usr' must be a directory.")
            continue
        if path.is_absolute() or ".." in path.parts or not member.name.startswith("usr/"):
            raise SystemExit(f"Unsafe FEX install archive path: {member.name}")
        if not (member.isdir() or member.isfile() or member.issym() or member.islnk()):
            raise SystemExit(f"Unsupported special file in FEX install archive: {member.name}")
        if member.issym():
            target = PurePosixPath(member.linkname)
            resolved = target if target.is_absolute() else path.parent.joinpath(target)
            parts = []
            for part in resolved.parts:
                if part in ("", "/", "."):
                    continue
                if part == "..":
                    if not parts:
                        raise SystemExit(f"FEX symlink escapes /usr: {member.name} -> {member.linkname}")
                    parts.pop()
                else:
                    parts.append(part)
            if not parts or parts[0] != "usr":
                raise SystemExit(f"FEX symlink escapes /usr: {member.name} -> {member.linkname}")
        if member.islnk():
            target = PurePosixPath(member.linkname)
            if target.is_absolute() or ".." in target.parts or not member.linkname.startswith("usr/"):
                raise SystemExit(f"Unsafe FEX hardlink: {member.name} -> {member.linkname}")
        if "/binfmt.d/" in member.name or (
            path.name.startswith("FEX") and path.name.endswith(".conf")
        ):
            raise SystemExit(f"FEX binfmt registration is not part of the VexRock artifact: {member.name}")
        seen.add(member.name)
    missing = sorted(required - seen)
    if missing:
        raise SystemExit(f"FEX install archive is missing required paths: {missing!r}")
    manifest_file = archive.extractfile("usr/share/vexrock/fex-build-manifest.json")
    if manifest_file is None:
        raise SystemExit("FEX install archive has no embedded build manifest.")
    manifest = json.load(manifest_file)
    license_files = manifest.get("license_files")
    if not isinstance(license_files, list) or not license_files:
        raise SystemExit("FEX build manifest has no bundled license/notice inventory.")
    license_paths = set()
    member_by_name = {member.name: member for member in members}
    import hashlib
    for item in license_files:
        if not isinstance(item, dict):
            raise SystemExit(f"Invalid FEX license inventory entry: {item!r}")
        license_path = item.get("path")
        digest = item.get("sha256")
        if not isinstance(license_path, str) or not license_path.startswith("usr/share/doc/vexrock-fex/licenses/"):
            raise SystemExit(f"FEX license path is outside its notice directory: {item!r}")
        if license_path in license_paths or not isinstance(digest, str) or len(digest) != 64 or any(char not in "0123456789abcdef" for char in digest):
            raise SystemExit(f"Invalid or duplicate FEX license inventory entry: {item!r}")
        license_paths.add(license_path)
        member = member_by_name.get(license_path)
        if member is None or not member.isfile():
            raise SystemExit(f"FEX license text is missing from the install archive: {license_path}")
        source = archive.extractfile(member)
        if source is None:
            raise SystemExit(f"Could not read FEX license text: {license_path}")
        if hashlib.sha256(source.read()).hexdigest() != digest:
            raise SystemExit(f"FEX license text hash mismatch: {license_path}")
for key, value in expected.items():
    if manifest.get(key) != value:
        raise SystemExit(f"FEX build manifest mismatch for {key}: {manifest.get(key)!r} != {value!r}")
submodules = manifest.get("submodules")
if not isinstance(submodules, list):
    raise SystemExit("FEX build manifest has no recursive submodule provenance.")
for item in submodules:
    if (
        not isinstance(item, dict)
        or not isinstance(item.get("path"), str)
        or not item["path"]
        or not isinstance(item.get("commit"), str)
        or len(item["commit"]) != 40
        or any(char not in "0123456789abcdef" for char in item["commit"])
    ):
        raise SystemExit(f"Invalid FEX submodule provenance entry: {item!r}")
print(f"Validated HelaFaye/FEX {expected_commit}, ARMv8.0-A+CRC artifact and bundled notices.")
PY

  tar -xzf "$archive" -C "$target_root" --no-same-owner
  local binary
  for binary in FEX FEXBash FEXServer FEXRootFSFetcher; do
    [[ -x "$target_root/usr/bin/$binary" ]] || fail "fork-built FEX artifact did not install usr/bin/$binary"
    "$READELF" -h "$target_root/usr/bin/$binary" | grep -Fq 'AArch64' \
      || fail "installed FEX tool is not an AArch64 ELF binary: $binary"
  done
  [[ -d "$target_root/usr/lib/fex-emu/HostThunks" ]] \
    || fail "FEX host thunk library directory is missing after extraction."
  [[ -d "$target_root/usr/share/fex-emu/GuestThunks" ]] \
    || fail "FEX guest thunk data directory is missing after extraction."
  "$LDCONFIG" -r "$target_root" || fail "ldconfig failed for the target rootfs."
  log "Installed fork-built FEX ARM64 host runtime from HelaFaye/FEX @ $FEX_SOURCE_COMMIT."
}

if [[ "${1:-}" == --install-fex-runtime ]]; then
  [[ $# -eq 3 ]] || fail "usage: $0 --install-fex-runtime ARCHIVE TARGET_ROOTFS"
  install_fex_runtime "$2" "$3"
  exit 0
fi

if [[ -z ${VEXROCK_ROOTFS:-} && "$EUID" -ne 0 ]]; then
  fail "must run as root inside the Armbian target-rootfs chroot"
fi
[[ -d "$ROOTFS" ]] || fail "target rootfs does not exist: $ROOTFS"
[[ "$RELEASE" == "resolute" ]] || fail "this VexRock profile targets Ubuntu Resolute (got: $RELEASE)"
[[ "$BOARD" == "orangepi5-plus" ]] || fail "unexpected board argument: $BOARD"
[[ "$BUILD_DESKTOP" == "yes" ]] || fail "VexRock gaming profile requires BUILD_DESKTOP=yes"

target_arch=$("$DPKG" --print-architecture) || fail "could not query target dpkg architecture"
[[ "$target_arch" == "arm64" ]] || fail "target rootfs must be arm64 (got: $target_arch)"

# Install only Ubuntu packages with published Resolute ARM64 builds.
# The shared mi50-arm customizer has already installed the kernel/AMDGPU/KFD
# and ROCm foundation before this downstream hook runs.
packages=(
  binutils
  gamemode
  mesa-vulkan-drivers
  patchelf
  squashfs-tools
  sudo
  util-linux
  vulkan-tools
  vulkan-validationlayers
  xwayland
)
log "Installing Resolute ARM64 gaming diagnostics and user-space prerequisites."
DEBIAN_FRONTEND=noninteractive "$APT_GET" install -y --no-install-recommends "${packages[@]}"

# The fork-built FEX runtime is staged by the shared core as an opaque,
# checksum-verified downstream payload. Install only the exact locked source.
FEX_RUNTIME_ARCHIVE="$ROOTFS/tmp/overlay/$FEX_RUNTIME_ARCHIVE_NAME"
install_fex_runtime "$FEX_RUNTIME_ARCHIVE" "$ROOTFS"

install -d -m 0755 "$ROOTFS/etc/vexrock" "$ROOTFS/usr/local/bin"
cat > "$ROOTFS/etc/vexrock/runtime-policy.conf" <<'POLICY'
# VexRock downstream gaming-runtime policy.
VEXROCK_PROFILE=gaming-desktop
VEXROCK_HOST_ARCH=arm64
VEXROCK_HOST_RELEASE=resolute
VEXROCK_VULKAN_DIAGNOSTICS=installed
VEXROCK_GAMEMODE=installed
VEXROCK_FEX=installed-from-HelaFaye-FEX-153aac214c230695dc9e78ef994292068ca20a32
VEXROCK_FEX_CPU_BASELINE=armv8.0-a+crc
VEXROCK_FEX_WINE_MODULES=not-installed-not-required-for-x86-64-guest-wine
VEXROCK_FEX_ROOTFS=per-user-setup-required-writable-ubuntu-24.04-x86-64
VEXROCK_ARM64EC_WINE=not-installed-experimental
VEXROCK_GUEST_WINE=not-installed-user-runs-vexrock-install-guest-wine
VEXROCK_WINE_PROTON=not-installed

VEXROCK_VKD3D_PROTON=not-installed
VEXROCK_GAME_PAYLOAD=local-user-provisioning-only
POLICY

cat > "$ROOTFS/usr/local/bin/vexrock-setup-fex-rootfs" <<'SETUP'
#!/usr/bin/env bash
# Provision a pinned, writable x86-64 FEX guest for the invoking user.
set -euo pipefail
umask 077

fail() {
  printf '[vexrock-fex] ERROR: %s\n' "$*" >&2
  exit 1
}
log() {
  printf '[vexrock-fex] %s\n' "$*"
}

MODE=setup
case "${1:-}" in
  "") ;;
  --check) MODE=check ;;
  --status) MODE=status ;;
  --path) MODE=path ;;
  -h|--help)
    cat <<'USAGE'
Usage: vexrock-setup-fex-rootfs [--check|--status|--path]

Run as the gaming user, not root. This downloads the catalogued Ubuntu 24.04
x86-64 SquashFS guest, verifies the official FEX XXH3-64 hash, extracts it
into a writable per-user RootFS directory, and selects that directory in
this user's FEX Config.json without discarding other settings.

--check  Recompute the archive hash and verify the extracted guest/config.
--status Check only that the extracted guest exists and is selected (fast).
--path   Print this user\047s expected guest directory path (no download).
USAGE
    exit 0
    ;;
  *) fail "unknown argument: $1" ;;
esac

[[ "$(id -u)" -ne 0 ]] || fail "run this command as the gaming user; do not use sudo."
[[ -n "${HOME:-}" && -d "$HOME" ]] || fail "HOME is unset or does not exist."
[[ -w "$HOME" ]] || fail "the invoking user cannot write to HOME=$HOME."
[[ -z "${STEAM_COMPAT_DATA_PATH:-}" && -z "${STEAM_COMPAT_SHADER_PATH:-}" ]] \
  || fail "run this setup command from the normal desktop session, outside a Steam compatibility environment."

FETCHER=${VEXROCK_FEX_HASHER:-FEXRootFSFetcher}
CURL=${VEXROCK_CURL:-curl}
PYTHON=${VEXROCK_PYTHON:-python3}
UNSQUASHFS=${VEXROCK_UNSQUASHFS:-unsquashfs}
command -v "$FETCHER" >/dev/null 2>&1 || fail "FEXRootFSFetcher is missing; install the VexRock FEX host package first."
command -v "$PYTHON" >/dev/null 2>&1 || fail "python3 is required to update the per-user FEX configuration."

# Match FEX's ordinary non-Steam data/config directory precedence.
if [[ -d "$HOME/.fex-emu" ]]; then
  FEX_DATA_DIR="$HOME/.fex-emu"
elif [[ -n "${FEX_APP_DATA_LOCATION:-}" ]]; then
  FEX_DATA_DIR=$FEX_APP_DATA_LOCATION
else
  XDG_DATA_HOME=${XDG_DATA_HOME:-"$HOME/.local/share"}
  [[ "$XDG_DATA_HOME" == /* ]] || fail "XDG_DATA_HOME must be an absolute path."
  FEX_DATA_DIR="$XDG_DATA_HOME/fex-emu"
fi

if [[ -n "${FEX_APP_CONFIG_LOCATION:-}" ]]; then
  [[ "$FEX_APP_CONFIG_LOCATION" == /* ]] || fail "relative FEX_APP_CONFIG_LOCATION is unsupported by this setup command."
  FEX_CONFIG_DIR=$FEX_APP_CONFIG_LOCATION
elif [[ -d "$HOME/.fex-emu" ]]; then
  FEX_CONFIG_DIR="$HOME/.fex-emu"
else
  XDG_CONFIG_HOME=${XDG_CONFIG_HOME:-"$HOME/.config"}
  [[ "$XDG_CONFIG_HOME" == /* ]] || fail "XDG_CONFIG_HOME must be an absolute path."
  FEX_CONFIG_DIR="$XDG_CONFIG_HOME/fex-emu"
fi

ROOTFS_DIR="$FEX_DATA_DIR/RootFS"
ROOTFS_NAME="Ubuntu_24_04"
ROOTFS_GUEST_DIR="$ROOTFS_DIR/$ROOTFS_NAME"
ROOTFS_ARCHIVE_NAME="Ubuntu_24_04.sqsh"
ROOTFS_ARCHIVE="$ROOTFS_DIR/$ROOTFS_ARCHIVE_NAME"
ROOTFS_URL="https://rootfs.fex-emu.gg/Ubuntu_24_04/2026-08-11/Ubuntu_24_04.sqsh"
# Official FEX RootFS_links.json XXH3-64 hash for Ubuntu_24_04.sqsh.
EXPECTED_HASH="3517e0e5ea25a473"
CONFIG_FILE="$FEX_CONFIG_DIR/Config.json"

if [[ "$MODE" == path ]]; then
  printf '%s\n' "$ROOTFS_GUEST_DIR"
  exit 0
fi

actual_hash() {
  local file=$1 output actual
  output=$("$FETCHER" "$file" 2>&1) || fail "FEXRootFSFetcher could not hash $file: $output"
  actual=$(printf '%s\n' "$output" | sed -nE 's/^.* has hash: ([[:xdigit:]]+)$/\1/p' | tail -n 1)
  [[ "$actual" =~ ^[[:xdigit:]]+$ ]] || fail "could not parse FEXRootFSFetcher hash output: $output"
  "$PYTHON" - "$actual" "$EXPECTED_HASH" <<'PY'
import sys
actual, expected = (int(value, 16) for value in sys.argv[1:3])
raise SystemExit(0 if actual == expected else 1)
PY
}

guest_valid() {
  local guest=$1
  [[ -d "$guest" && ! -L "$guest" ]] || return 1
  [[ -x "$guest/bin/bash" && -s "$guest/etc/os-release" ]] || return 1
  [[ -s "$guest/chroot.py" && -x "$guest/usr/bin/python3" ]] || return 1
  grep -Eq '^ID="?ubuntu"?$' "$guest/etc/os-release" || return 1
  grep -Eq '^VERSION_ID="?24\.04"?$' "$guest/etc/os-release" || return 1
}

config_matches() {
  "$PYTHON" - "$CONFIG_FILE" "$ROOTFS_NAME" <<'PY'
import json
import sys
path, expected = sys.argv[1:3]
try:
    with open(path, "r", encoding="utf-8") as handle:
        data = json.load(handle)
except (OSError, json.JSONDecodeError):
    raise SystemExit(1)
raise SystemExit(0 if isinstance(data, dict)
                 and isinstance(data.get("Config"), dict)
                 and data["Config"].get("RootFS") == expected else 1)
PY
}

write_config() {
  "$PYTHON" - "$CONFIG_FILE" "$ROOTFS_NAME" <<'PY'
import json
import os
import stat
import sys
import tempfile

path, rootfs_name = sys.argv[1:3]
directory = os.path.dirname(path)
os.makedirs(directory, mode=0o700, exist_ok=True)
document = {}
old_mode = 0o600
if os.path.exists(path):
    old_mode = stat.S_IMODE(os.stat(path).st_mode)
    try:
        with open(path, "r", encoding="utf-8") as handle:
            document = json.load(handle)
    except json.JSONDecodeError as error:
        raise SystemExit(f"refusing to overwrite malformed FEX config {path}: {error}")
    if not isinstance(document, dict):
        raise SystemExit(f"refusing to overwrite non-object FEX config {path}")
config = document.setdefault("Config", {})
if not isinstance(config, dict):
    raise SystemExit(f"refusing to overwrite malformed Config object in {path}")
config["RootFS"] = rootfs_name
fd, temporary = tempfile.mkstemp(prefix=".Config.json.", dir=directory)
try:
    with os.fdopen(fd, "w", encoding="utf-8") as handle:
        json.dump(document, handle, indent=2, sort_keys=True)
        handle.write("\n")
    os.chmod(temporary, old_mode)
    os.replace(temporary, path)
except Exception:
    try:
        os.unlink(temporary)
    except FileNotFoundError:
        pass
    raise
PY
}

mkdir -p -- "$ROOTFS_DIR"
[[ -d "$ROOTFS_DIR" && ! -L "$ROOTFS_DIR" && -O "$ROOTFS_DIR" ]] \
  || fail "FEX RootFS directory must be a real directory owned by this user: $ROOTFS_DIR"

# Keep the compressed archive so future --check runs can revalidate its hash.
if [[ -e "$ROOTFS_ARCHIVE" || -L "$ROOTFS_ARCHIVE" ]]; then
  [[ -f "$ROOTFS_ARCHIVE" && ! -L "$ROOTFS_ARCHIVE" ]] || fail "existing RootFS archive path is not a regular file: $ROOTFS_ARCHIVE"
  if [[ "$MODE" != status ]]; then
    actual_hash "$ROOTFS_ARCHIVE" || fail "existing RootFS archive does not match the pinned FEX catalog hash. It was left untouched: $ROOTFS_ARCHIVE"
  fi
else
  [[ "$MODE" != check && "$MODE" != status ]] || fail "RootFS archive is not installed for this user: $ROOTFS_ARCHIVE"
  command -v "$CURL" >/dev/null 2>&1 || fail "curl is required to download the guest RootFS."
  download_tmp=$(mktemp "$ROOTFS_DIR/.Ubuntu_24_04.sqsh.part.XXXXXX")
  cleanup_download() { rm -f -- "$download_tmp"; }
  trap cleanup_download EXIT
  log "Downloading the official Ubuntu 24.04 x86-64 FEX RootFS."
  "$CURL" --fail --location --show-error --retry 3 --retry-delay 2 \
    --connect-timeout 30 --output "$download_tmp" "$ROOTFS_URL"
  actual_hash "$download_tmp" || fail "downloaded RootFS failed the pinned FEX XXH3-64 hash check; it was not installed."
  chmod 0644 "$download_tmp"
  mv -- "$download_tmp" "$ROOTFS_ARCHIVE"
  trap - EXIT
  log "Downloaded and hash-verified $ROOTFS_ARCHIVE."
fi

# A compressed .sqsh is read-only. Extract it so the guest can later receive
# x86-64 Wine/Proton packages using apt inside the guest.
if [[ -e "$ROOTFS_GUEST_DIR" || -L "$ROOTFS_GUEST_DIR" ]]; then
  guest_valid "$ROOTFS_GUEST_DIR" || fail "existing guest directory is not a valid Ubuntu 24.04 rootfs; it was left untouched: $ROOTFS_GUEST_DIR"
else
  [[ "$MODE" == setup ]] || fail "extracted guest directory is missing: $ROOTFS_GUEST_DIR"
  command -v "$UNSQUASHFS" >/dev/null 2>&1 || fail "unsquashfs is required; install squashfs-tools first."
  extract_tmp=$(mktemp -d "$ROOTFS_DIR/.Ubuntu_24_04.extract.XXXXXX")
  cleanup_extract() { rm -rf -- "$extract_tmp"; }
  trap cleanup_extract EXIT
  log "Extracting the verified SquashFS into a writable per-user guest directory."
  "$UNSQUASHFS" -f -d "$extract_tmp" "$ROOTFS_ARCHIVE"
  guest_valid "$extract_tmp" || fail "extracted filesystem does not look like Ubuntu 24.04; staging directory will be removed."
  mv -- "$extract_tmp" "$ROOTFS_GUEST_DIR"
  trap - EXIT
  log "Installed writable guest RootFS at $ROOTFS_GUEST_DIR."
fi

if [[ "$MODE" == status ]]; then
  config_matches || fail "FEX Config.json does not select $ROOTFS_NAME for this user."
  log "PASS: writable $ROOTFS_NAME guest is present and selected; run --check for full archive hash verification."
  exit 0
fi

if [[ "$MODE" == check ]]; then
  config_matches || fail "FEX Config.json does not select $ROOTFS_NAME for this user."
  log "PASS: archive hash-verified and writable $ROOTFS_NAME guest/config are present."
  exit 0
fi

write_config
config_matches || fail "failed to select writable guest $ROOTFS_NAME in $CONFIG_FILE"
log "PASS: archive hash-verified and writable $ROOTFS_NAME guest is selected in $CONFIG_FILE."
log "FEX guest data: $FEX_DATA_DIR"
log "Use this directory for installing x86-64 guest packages; host packages remain on ARM64."
SETUP
chmod 0755 "$ROOTFS/usr/local/bin/vexrock-setup-fex-rootfs"

cat > "$ROOTFS/usr/local/bin/vexrock-fex-smoke" <<'SMOKE'
#!/usr/bin/env bash
# Run a tiny x86-64 guest command through FEXBash. Run as the gaming user.
set -euo pipefail

fail() {
  printf '[vexrock-fex-smoke] ERROR: %s\n' "$*" >&2
  exit 1
}

[[ "$(id -u)" -ne 0 ]] || fail "run as the gaming user, not root."
[[ -z "${STEAM_COMPAT_DATA_PATH:-}" && -z "${STEAM_COMPAT_SHADER_PATH:-}" ]] \
  || fail "run outside a Steam compatibility environment."

SETUP=${VEXROCK_FEX_SETUP:-vexrock-setup-fex-rootfs}
FEXBASH=${VEXROCK_FEXBASH:-FEXBash}
command -v "$SETUP" >/dev/null 2>&1 || fail "VexRock FEX RootFS setup command is missing."
command -v "$FEXBASH" >/dev/null 2>&1 || fail "FEXBash is missing; install the pinned FEX host package."
"$SETUP" --check || fail "the per-user writable FEX guest is not ready or failed integrity verification."

output=$("$FEXBASH" -c 'test -x /bin/bash && test "$(uname -m)" = x86_64 && printf "FEX_GUEST_ARCH=%s\n" "$(uname -m)"' 2>&1) \
  || fail "FEXBash could not execute the x86-64 guest shell: $output"
printf '%s\n' "$output"
grep -Fqx 'FEX_GUEST_ARCH=x86_64' <<< "$output" \
  || fail "the guest did not report x86_64; this is not a successful translation test."
printf '[vexrock-fex-smoke] PASS: FEX executed a command in the x86-64 guest.\n'
SMOKE
chmod 0755 "$ROOTFS/usr/local/bin/vexrock-fex-smoke"

cat > "$ROOTFS/usr/local/bin/vexrock-fex-guest-chroot" <<'CHROOT'
#!/usr/bin/env bash
# Enter the writable x86-64 guest using FEX's supported chroot.py workflow.
set -euo pipefail

fail() {
  printf '[vexrock-fex-chroot] ERROR: %s\n' "$*" >&2
  exit 1
}
log() {
  printf '[vexrock-fex-chroot] %s\n' "$*"
}
usage() {
  cat <<'USAGE'
Usage:
  vexrock-fex-guest-chroot [--check|--status]
  vexrock-fex-guest-chroot --command 'apt-get update && apt-get install -y wine64'

Run as the gaming user, not root. The command validates the writable FEX
guest and invokes its official chroot.py workflow. It requests sudo to mount
proc/sys/dev and enters the guest as root. A bare invocation opens an
interactive guest shell; --command runs a guest Bash command and returns its
exit status.

--check  Recompute the RootFS archive hash and validate guest/host tools.
--status Perform a fast guest/config/tool check without rehashing the archive.

FEXBash is not used for package installation. The official chroot.py workflow
injects FEX/FEXServer into the guest, mounts required host paths, enters the
x86-64 userspace, and restores mounts after the command exits.
USAGE
}

MODE=interactive
COMMAND_TEXT=
while (($#)); do
  case "$1" in
    --check)
      [[ "$MODE" == interactive ]] || fail "choose only one mode."
      MODE=check
      shift
      ;;
    --status)
      [[ "$MODE" == interactive ]] || fail "choose only one mode."
      MODE=status
      shift
      ;;
    --command)
      [[ "$MODE" == interactive && $# -ge 2 ]] || fail "--command requires one quoted command string and cannot be combined with --check/--status."
      MODE='command'
      COMMAND_TEXT=$2
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      usage
      fail "unknown argument: $1"
      ;;
  esac
done

[[ "$(id -u)" -ne 0 ]] || fail "run as the gaming user, not root."
[[ -z "${STEAM_COMPAT_DATA_PATH:-}" && -z "${STEAM_COMPAT_SHADER_PATH:-}" ]] \
  || fail "run from the normal desktop session, outside a Steam compatibility environment."

SETUP=${VEXROCK_FEX_SETUP:-vexrock-setup-fex-rootfs}
PYTHON=${VEXROCK_PYTHON:-python3}
command -v "$SETUP" >/dev/null 2>&1 || fail "vexrock-setup-fex-rootfs is missing."
command -v "$PYTHON" >/dev/null 2>&1 || fail "python3 is missing on the ARM64 host."

GUEST_ROOT=$("$SETUP" --path) || fail "could not determine this user's FEX guest directory."
[[ -n "$GUEST_ROOT" && -d "$GUEST_ROOT" ]] || fail "writable FEX guest directory is missing: $GUEST_ROOT"
[[ -s "$GUEST_ROOT/chroot.py" && -x "$GUEST_ROOT/usr/bin/python3" ]] \
  || fail "guest is missing the official chroot.py or x86-64 Python 3."

# Use the quick file/config check for runtime status; otherwise perform a full
# archive hash verification before entering a privileged guest chroot.
if [[ "$MODE" == status ]]; then
  "$SETUP" --status || fail "FEX guest directory/config is not ready."
else
  "$SETUP" --check || fail "FEX RootFS integrity or guest validation failed."
fi

REQUIRED_HOST_TOOLS=(
  sudo
  mount
  umount
  mountpoint
  chroot
  patchelf
  readelf
  ldd
  FEX
  FEXServer
)
for tool in "${REQUIRED_HOST_TOOLS[@]}"; do
  command -v "$tool" >/dev/null 2>&1 || fail "required ARM64 host tool is missing: $tool"
done

# Refuse to inherit stale mounts from an interrupted previous chroot session.
for relative in proc sys dev dev/pts tmp; do
  if mountpoint -q "$GUEST_ROOT/$relative"; then
    fail "guest path is already a mount point: $GUEST_ROOT/$relative. Inspect and clean the previous chroot before retrying."
  fi
done

if [[ "$MODE" == check || "$MODE" == status ]]; then
  log "PASS: writable x86-64 guest and all official chroot.py host dependencies are present."
  exit 0
fi

# Cache sudo authorization before the official script begins mounting. This
# avoids a partially prepared guest because an authentication prompt failed.
sudo -v || fail "sudo authorization failed; no guest mounts were started."

if [[ "$MODE" == interactive ]]; then
  log "Entering the x86-64 guest as root. Type 'exit' to restore the guest mounts."
  "$PYTHON" "$GUEST_ROOT/chroot.py" chroot /bin/bash -i
  log "Returned from the guest chroot."
  exit 0
fi

[[ -n "$COMMAND_TEXT" ]] || fail "the guest command string is empty."
status_id="${BASHPID}-${RANDOM}-${RANDOM}"
status_relative="/var/tmp/.vexrock-chroot-${status_id}.status"

# chroot.py moves /var/tmp into its chroot backup during cleanup. Store the
# actual guest command status there because upstream chroot.py currently
# returns success after a child command exits, even when that command failed.
payload="$COMMAND_TEXT
guest_rc=\$?
printf '%s\\n' \"\$guest_rc\" > '$status_relative'
exit 0"

log "Running guest command as root inside the x86-64 userspace."
if ! "$PYTHON" "$GUEST_ROOT/chroot.py" chroot /bin/bash -lc "$payload"; then
  fail "the host chroot.py workflow failed. Check mount state before retrying; do not start another chroot blindly."
fi

status_file="$GUEST_ROOT/chroot/var/tmp/${status_relative##*/}"
if [[ ! -f "$status_file" ]]; then
  # Some chroot.py failure paths can exit before its backup cleanup completes.
  status_file="$GUEST_ROOT/var/tmp/${status_relative##*/}"
fi
[[ -f "$status_file" ]] || fail "chroot.py did not leave a guest command status file. Inspect mount state before retrying."
guest_status=$(cat "$status_file")
rm -f -- "$status_file"
[[ "$guest_status" =~ ^[0-9]{1,3}$ ]] || fail "guest command returned an invalid status value: $guest_status"
if (( guest_status != 0 )); then
  log "Guest command failed with exit status $guest_status."
  exit "$guest_status"
fi
log "PASS: guest command completed successfully and chroot.py returned control."
CHROOT
chmod 0755 "$ROOTFS/usr/local/bin/vexrock-fex-guest-chroot"

cat > "$ROOTFS/usr/local/bin/vexrock-install-guest-wine" <<'WINE'
#!/usr/bin/env bash
# Install pinned x86-64 Wine into this user's writable FEX Ubuntu guest.
set -euo pipefail

fail() {
  printf '[vexrock-wine] ERROR: %s\n' "$*" >&2
  exit 1
}
log() {
  printf '[vexrock-wine] %s\n' "$*"
}

[[ "$(id -u)" -ne 0 ]] || fail "run as the gaming user, not root."
[[ -z "${STEAM_COMPAT_DATA_PATH:-}" && -z "${STEAM_COMPAT_SHADER_PATH:-}" ]] \
  || fail "run from the normal desktop session, outside a Steam compatibility environment."

CHROOT=${VEXROCK_FEX_CHROOT:-vexrock-fex-guest-chroot}
command -v "$CHROOT" >/dev/null 2>&1 || fail "vexrock-fex-guest-chroot is missing."
"$CHROOT" --check || fail "the writable x86-64 FEX guest is not ready."

# Ubuntu Noble's official amd64 Wine standard-suite and matching i386 loader.
# Wine's wine64 package recommends wine32; --no-install-recommends intentionally
# omits recommendations, so request the i386 loader explicitly. This is the
# x86-64 FEX guest runtime, not Proton or the ARM64EC/WoW64 host DLL package.
GUEST_COMMAND=$(cat <<'GUEST'
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
WINE_VERSION='9.0~repack-4build3'
dpkg --add-architecture i386
apt-get update
apt-get install -y --no-install-recommends \
  "wine=$WINE_VERSION" \
  "wine64=$WINE_VERSION" \
  "wine64-preloader=$WINE_VERSION" \
  "wine32:i386=$WINE_VERSION"

wine32_version=$(dpkg-query -W -f='${Version}' 'wine32:i386')
[[ "$wine32_version" == "$WINE_VERSION" ]] || {
  echo "Wine i386 loader version mismatch: $wine32_version" >&2
  exit 1
}

wine_binary=$(dpkg-query -L wine64 | awk '$0 == "/usr/lib/wine/wine64" {print; exit}')
[[ -n "$wine_binary" && -x "$wine_binary" ]] || {
  echo "wine64 package installed but /usr/lib/wine/wine64 is missing" >&2
  exit 1
}
wine_command=$(command -v wine-stable || true)
[[ -n "$wine_command" && -x "$wine_command" ]] || {
  echo "Wine standard suite is missing wine-stable" >&2
  exit 1
}
wineboot_binary=$(command -v wineboot-stable || true)
[[ -n "$wineboot_binary" && -x "$wineboot_binary" ]] || {
  echo "Wine standard suite is missing wineboot-stable" >&2
  exit 1
}
wine_output=$("$wine_command" --version 2>&1) || {
  echo "the packaged Wine command wrapper failed to start" >&2
  exit 1
}
wine_version=$(grep -Eo 'wine-9\.[0-9]+' <<< "$wine_output" | tail -n 1)
[[ -n "$wine_version" ]] || {
  echo "unexpected Wine version output: $wine_output" >&2
  exit 1
}
printf 'WINE_COMMAND=%s\n' "$wine_command"
printf 'WINEBOOT_BINARY=%s\n' "$wineboot_binary"
printf 'WINE_GUEST_VERSION=%s\n' "$wine_version"
printf 'WINE32_GUEST_VERSION=%s\n' "$wine32_version"
GUEST
)

log "Installing pinned Wine 9.0 amd64 + i386 loaders inside the writable x86-64 guest."
"$CHROOT" --command "$GUEST_COMMAND"
log "PASS: the guest package command completed and its wine64 loader reported a version."
log "This does not install Proton, VKD3D-Proton, Steam, or qualify any Windows application."
WINE
chmod 0755 "$ROOTFS/usr/local/bin/vexrock-install-guest-wine"

cat > "$ROOTFS/usr/local/bin/vexrock-wine-smoke" <<'WINESMOKE'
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
WINESMOKE
chmod 0755 "$ROOTFS/usr/local/bin/vexrock-wine-smoke"

cat > "$ROOTFS/usr/local/bin/vexrock-windows-pe-smoke" <<'PESMOKE'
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
PESMOKE
chmod 0755 "$ROOTFS/usr/local/bin/vexrock-windows-pe-smoke"

cat > "$ROOTFS/usr/local/bin/vexrock-runtime-check" <<'CHECK'
#!/usr/bin/env bash
set -u

printf '%s\n' 'VexRock runtime capability report'
printf 'Host: '
. /etc/os-release
printf '%s (%s)\n' "${PRETTY_NAME:-unknown}" "${VERSION_CODENAME:-unknown}"
printf 'Architecture: '
dpkg --print-architecture
printf '\nRuntime policy:\n'
if [ -r /etc/vexrock/runtime-policy.conf ]; then
  # shellcheck source=/dev/null
  . /etc/vexrock/runtime-policy.conf
  printf '  FEX host: %s\n' "${VEXROCK_FEX:-unknown}"
  printf '  x86-64 guest RootFS: %s\n' "${VEXROCK_FEX_ROOTFS:-unknown}"
else
  printf '  MISSING  /etc/vexrock/runtime-policy.conf\n'
fi

printf '\nTool availability:\n'
for tool in FEX FEXBash FEXRootFSFetcher FEXServer patchelf readelf ldd sudo mount umount mountpoint chroot vexrock-setup-fex-rootfs vexrock-fex-guest-chroot vexrock-install-guest-wine vexrock-wine-smoke vexrock-windows-pe-smoke wine wine64 gamemoderun vulkaninfo; do
  if command -v "$tool" >/dev/null 2>&1; then
    printf '  PRESENT  %s\n' "$tool"
  else
    printf '  MISSING  %s\n' "$tool"
  fi
done

printf '\nFEX guest RootFS status:\n'
if command -v vexrock-setup-fex-rootfs >/dev/null 2>&1 && vexrock-setup-fex-rootfs --status; then
  printf '  READY  per-user Ubuntu 24.04 x86-64 guest\n'
else
  printf '  ACTION  run vexrock-setup-fex-rootfs as the gaming user\n'
fi

printf '\\nFEX guest package-management status:\\n'
if command -v vexrock-fex-guest-chroot >/dev/null 2>&1 && vexrock-fex-guest-chroot --status; then
  printf '  READY  official FEX chroot dependencies available\\n'
else
  printf '  ACTION  inspect missing host tools or guest chroot.py dependencies\\n'
fi

printf '\nVulkan device/driver summary:\n'
if command -v vulkaninfo >/dev/null 2>&1; then
  vulkaninfo --summary
  result=$?
  if [ "$result" -ne 0 ]; then
    printf 'ERROR: Vulkan enumeration failed with exit code %s\n' "$result" >&2
    exit "$result"
  fi
else
  printf 'ERROR: vulkaninfo is not installed\n' >&2
  exit 1
fi

printf '\nThis report does not validate mesh shaders, VKD3D-Proton feature limits, KFD/HIP execution, or game compatibility.\n'
CHECK
chmod 0755 "$ROOTFS/usr/local/bin/vexrock-runtime-check"

log "Installed VexRock diagnostic layer for release=$RELEASE family=$LINUXFAMILY board=$BOARD desktop=$BUILD_DESKTOP."
log "Installed fork-built FEX ARM64 host runtime, writable guest setup, and official chroot.py package-management wrapper; guest Wine remains opt-in, and ARM64EC Wine, Proton, and VKD3D-Proton remain unqualified."
