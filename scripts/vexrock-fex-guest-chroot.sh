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
