#!/usr/bin/env bash
# Read-only per-adapter Vulkan evidence collector for the VexRock target.
set -euo pipefail
umask 077

usage() {
  cat <<'USAGE'
Usage: vexrock-vulkan-capability-audit.sh [--help]

Captures the active Vulkan loader's summary and full vulkaninfo report,
per-adapter Vulkan Profiles JSON when supported, PCI/sysfs device identity,
installed Mesa/Vulkan package versions, and active ICD manifest contents.

Output defaults to ./build/vulkan-audit-<UTC timestamp>. The command does not
change drivers, ICD selection, firmware, device state, or package state.
Run once with the normal Vulkan loader, then repeat with a specific ICD only
after selecting its real manifest path from the captured ICD inventory.
USAGE
}
if [[ ${1:-} == --help || ${1:-} == -h ]]; then usage; exit 0; fi
if [[ $# -ne 0 ]]; then usage >&2; exit 2; fi

VULKANINFO_BIN=${VEXROCK_VULKANINFO:-vulkaninfo}
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
AUDIT_DIR=${VEXROCK_VULKAN_AUDIT_DIR:-"$PWD/build/vulkan-audit-$STAMP"}
VULKANINFO_PATH="$(command -v "$VULKANINFO_BIN" 2>/dev/null || true)"
if [[ -z "$VULKANINFO_PATH" ]]; then
  printf 'ERROR: vulkaninfo executable not found: %s\n' "$VULKANINFO_BIN" >&2
  exit 127
fi
if [[ -e "$AUDIT_DIR" ]]; then
  printf 'ERROR: output directory already exists: %s\n' "$AUDIT_DIR" >&2
  exit 1
fi
mkdir -p "$AUDIT_DIR"
mkdir -p "$AUDIT_DIR/per-device-json"

{
  printf 'Collected UTC: %s\n' "$STAMP"
  printf 'Host: %s\n' "$(hostname 2>/dev/null || printf unknown)"
  printf 'Kernel: %s\n' "$(uname -a 2>/dev/null || printf unavailable)"
  printf 'Architecture: %s\n' "$(uname -m 2>/dev/null || printf unavailable)"
  printf 'VulkanInfo: %s\n' "$VULKANINFO_PATH"
  printf 'VEXROCK_VULKAN_AUDIT_DIR: %s\n' "$AUDIT_DIR"
  printf 'VK_ICD_FILENAMES: %s\n' "${VK_ICD_FILENAMES:-[not set]}"
  printf '\nOS release:\n'
  if [[ -r /etc/os-release ]]; then cat /etc/os-release; else printf '[unavailable]\n'; fi
  printf '\nVulkan/Mesa package versions:\n'
  if command -v dpkg-query >/dev/null 2>&1; then
    dpkg-query -W -f='${binary:Package} ${Version}\n' libvulkan1 mesa-vulkan-drivers vulkan-tools 2>&1 || true
  elif command -v pacman >/dev/null 2>&1; then
    pacman -Q vulkan-icd-loader vulkan-tools vulkan-radeon mesa 2>&1 || true
  else
    printf '[no supported package query tool]\n'
  fi
  printf '\nPCI inventory (lspci -Dnn):\n'
  if command -v lspci >/dev/null 2>&1; then lspci -Dnn 2>&1; else printf '[lspci unavailable]\n'; fi
  printf '\nPCI sysfs identity:\n'
  shopt -s nullglob
  devices=(/sys/bus/pci/devices/*)
  for device in "${devices[@]}"; do
    printf '%s vendor=%s device=%s' "${device##*/}"       "$(cat "$device/vendor" 2>/dev/null || printf unavailable)"       "$(cat "$device/device" 2>/dev/null || printf unavailable)"
    if [[ -L "$device/driver" ]]; then
      printf ' driver=%s' "$(basename "$(readlink -f "$device/driver")")"
    else
      printf ' driver=[unbound]'
    fi
    printf '\n'
  done
  printf '\nICD manifests (path, hash, contents):\n'
  for directory in /usr/share/vulkan/icd.d /etc/vulkan/icd.d "$HOME/.local/share/vulkan/icd.d"; do
    [[ -d "$directory" ]] || continue
    while IFS= read -r -d '' manifest; do
      printf '\n--- %s ---\n' "$manifest"
      sha256sum "$manifest" 2>&1 || true
      cat "$manifest"
      printf '\n'
    done < <(find "$directory" -maxdepth 1 -type f -name '*.json' -print0)
  done
} > "$AUDIT_DIR/system-and-icd-inventory.txt" 2>&1

printf 'Running vulkaninfo --summary...\n'
if "$VULKANINFO_PATH" --summary >"$AUDIT_DIR/vulkaninfo-summary.txt" 2>"$AUDIT_DIR/vulkaninfo-summary.stderr"; then
  :
else
  result=$?
  printf 'ERROR: vulkaninfo --summary failed (%s). See %s/vulkaninfo-summary.stderr\n' "$result" "$AUDIT_DIR" >&2
  exit "$result"
fi

printf 'Running full vulkaninfo capture...\n'
if "$VULKANINFO_PATH" >"$AUDIT_DIR/vulkaninfo-full.txt" 2>"$AUDIT_DIR/vulkaninfo-full.stderr"; then
  :
else
  result=$?
  printf 'ERROR: full vulkaninfo failed (%s). See %s/vulkaninfo-full.stderr\n' "$result" "$AUDIT_DIR" >&2
  exit "$result"
fi

# Modern Vulkan-Tools can emit a Vulkan Profiles JSON file for each GPU ID.
# Preserve the raw output and treat JSON export as optional for older builds.
mapfile -t gpu_ids < <(sed -nE 's/^[[:space:]]*GPU id = ([0-9]+).*$/\1/p' "$AUDIT_DIR/vulkaninfo-summary.txt" | sort -un)
if (("${#gpu_ids[@]}" == 0)); then
  printf 'No "GPU id = N" records were parsed from summary; raw report is preserved.\n'     > "$AUDIT_DIR/per-device-json/NOTES.txt"
else
  for gpu_id in "${gpu_ids[@]}"; do
    output_dir="$AUDIT_DIR/per-device-json/GPU-$gpu_id"
    mkdir -p "$output_dir"
    (
      cd "$output_dir"
      "$VULKANINFO_PATH" "--json=$gpu_id"
    ) >"$output_dir/vulkaninfo-json.stdout" 2>"$output_dir/vulkaninfo-json.stderr" || {
      printf 'JSON export unavailable or failed for GPU %s; see per-device stderr.\n' "$gpu_id"         >> "$AUDIT_DIR/per-device-json/NOTES.txt"
    }
  done
fi

cat > "$AUDIT_DIR/README.txt" <<'REPORT'
VexRock Vulkan audit interpretation
===================================

1. Match the GPU IDs in vulkaninfo-summary.txt to the deviceName, vendorID,
   deviceID, driverName, driverInfo, and ICD in vulkaninfo-full.txt.
2. Do not assume GPU0 is the MI50 or that features from two GPUs combine.
   The RK3588 Mali-G610 and MI50 must be assessed independently.
3. Inspect descriptor-indexing features and UpdateAfterBind limits, sampler
   mirror clamp, shader draw parameters, VK_EXT_robustness2 and
   VK_KHR_push_descriptor on the specific adapter selected by Wine/VKD3D.
4. VKD3D-Proton upstream's README describes Vulkan 1.3, broad descriptor
   indexing support, >=1,000,000 UpdateAfterBind descriptors for relevant
   types, samplerMirrorClampToEdge, shaderDrawParameters, VK_EXT_robustness2,
   and VK_KHR_push_descriptor as driver requirements. VK_EXT_image_view_min_lod
   is called out for optimal/correct behaviour. Mutable descriptor types and
   descriptor buffers are recommended. Check the exact pinned VKD3D-Proton
   tag before treating optional features as mandatory.
5. Mesh/task shader support is a separate per-device observation. It is not
   a generic substitute for the VKD3D-Proton hard-requirement screen; a
   particular game/shader path may still require it.
6. A passing enumeration/feature inventory does not create a Vulkan device,
   execute a rendering workload, validate DXGI/D3D12, or prove VKD3D-Proton.
7. Keep this report private until PCI/device serials, paths, package details,
   and kernel logs (if added manually) have been reviewed and redacted.

This collector is read-only. It does not set VK_ICD_FILENAMES or change any
driver, firmware, package, or GPU state.
REPORT

printf 'PASS: Vulkan evidence captured at %s\n' "$AUDIT_DIR"
printf 'Review README.txt, vulkaninfo-summary.txt, vulkaninfo-full.txt, and per-device-json/.\n'
