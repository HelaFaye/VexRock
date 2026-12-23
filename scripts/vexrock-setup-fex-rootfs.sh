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
