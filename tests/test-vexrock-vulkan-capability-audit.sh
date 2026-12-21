#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
SCRIPT="$ROOT/scripts/vexrock-vulkan-capability-audit.sh"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT

mkdir -p "$TMP/bin" "$TMP/home"
cat >"$TMP/bin/vulkaninfo" <<'VULKANINFO'
#!/usr/bin/env bash
set -euo pipefail
case "${1:-}" in
  --summary)
    printf '%s\n' 'GPU id = 0 (Synthetic RADV)' 'GPU id = 1 (Synthetic PanVK)'
    ;;
  --json=0)
    printf '%s\n' '{"deviceName":"Synthetic RADV","vendorID":4098}' >"VP_VULKANINFO_RADV.json"
    ;;
  --json=1)
    printf '%s\n' '{"deviceName":"Synthetic PanVK","vendorID":0x13b5}' >"VP_VULKANINFO_PanVK.json"
    ;;
  "")
    printf '%s\n' 'GPU0:' 'deviceName = Synthetic RADV' 'VK_EXT_robustness2' 'VK_KHR_push_descriptor' 'GPU1:' 'deviceName = Synthetic PanVK'
    ;;
  *)
    printf 'unexpected arguments: %s\n' "$*" >&2
    exit 64
    ;;
esac
VULKANINFO
chmod 0755 "$TMP/bin/vulkaninfo"

export HOME="$TMP/home"
export VEXROCK_VULKANINFO="$TMP/bin/vulkaninfo"
export VEXROCK_VULKAN_AUDIT_DIR="$TMP/audit"
bash "$SCRIPT" >/dev/null
[[ -s "$TMP/audit/vulkaninfo-summary.txt" ]] || { printf 'FAIL: summary missing\n' >&2; exit 1; }
[[ -s "$TMP/audit/vulkaninfo-full.txt" ]] || { printf 'FAIL: full report missing\n' >&2; exit 1; }
[[ -s "$TMP/audit/system-and-icd-inventory.txt" ]] || { printf 'FAIL: platform inventory missing\n' >&2; exit 1; }
[[ -s "$TMP/audit/per-device-json/GPU-0/VP_VULKANINFO_RADV.json" ]] || { printf 'FAIL: GPU0 JSON missing\n' >&2; exit 1; }
[[ -s "$TMP/audit/per-device-json/GPU-1/VP_VULKANINFO_PanVK.json" ]] || { printf 'FAIL: GPU1 JSON missing\n' >&2; exit 1; }
grep -Fq 'does not create a Vulkan device' "$TMP/audit/README.txt"

if VEXROCK_VULKANINFO="$TMP/bin/missing-vulkaninfo" VEXROCK_VULKAN_AUDIT_DIR="$TMP/missing" bash "$SCRIPT" >/dev/null 2>&1; then
  printf 'FAIL: missing vulkaninfo executable was accepted\n' >&2
  exit 1
fi
if VEXROCK_VULKANINFO="$TMP/bin/vulkaninfo" VEXROCK_VULKAN_AUDIT_DIR="$TMP/audit" bash "$SCRIPT" >/dev/null 2>&1; then
  printf 'FAIL: existing output directory was overwritten\n' >&2
  exit 1
fi

printf 'PASS: Vulkan audit captures summaries, full output, per-GPU JSON, host/ICD inventory, and fail-closed paths.\n'
