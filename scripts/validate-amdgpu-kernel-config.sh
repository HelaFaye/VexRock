#!/usr/bin/env bash
# Check the final, post-olddefconfig Linux .config for the OPI5+ MI50 driver path.
set -euo pipefail

usage() {
  printf 'Usage: %s <kernel-build>/.config\n' "$0" >&2
}

if (($# != 1)); then
  usage
  exit 2
fi

config_file=$1
if [[ ! -f "$config_file" ]]; then
  printf 'ERROR: kernel config not found: %s\n' "$config_file" >&2
  exit 2
fi

failures=0

read_symbol() {
  local symbol=$1
  awk -v key="CONFIG_$symbol" '
    $0 == "# " key " is not set" { print "n"; found=1; exit }
    index($0, key "=") == 1 { sub("^" key "=", ""); print; found=1; exit }
    END { if (!found) print "n" }
  ' "$config_file"
}

require_y() {
  local symbol=$1
  local value
  value=$(read_symbol "$symbol")
  if [[ "$value" == "y" ]]; then
    printf 'PASS: CONFIG_%s=y\n' "$symbol"
  else
    printf 'FAIL: CONFIG_%s expected y, found %s\n' "$symbol" "${value:-n}" >&2
    failures=$((failures + 1))
  fi
}

require_driver() {
  local value
  value=$(read_symbol DRM_AMDGPU)
  case "$value" in
    m)
      printf 'PASS: CONFIG_DRM_AMDGPU=m (module)\n'
      ;;
    y)
      printf 'PASS: CONFIG_DRM_AMDGPU=y (built-in)\n'
      ;;
    *)
      printf 'FAIL: CONFIG_DRM_AMDGPU expected m or y, found %s\n' "${value:-n}" >&2
      failures=$((failures + 1))
      ;;
  esac
}

# DRM/KFD and user-pointer support.
require_y DRM
require_driver
require_y HSA_AMD
require_y DRM_AMDGPU_USERPTR
require_y MMU
require_y MMU_NOTIFIER
require_y FW_LOADER_COMPRESS
require_y FW_LOADER_COMPRESS_ZSTD

# Host PCIe, MSI delivery, error reporting, and the RK3588 DesignWare host.
require_y PCI
require_y PCI_MSI
require_y PCI_MSI_IRQ_DOMAIN
require_y PCIEPORTBUS
require_y PCIEAER
require_y PCIE_DW_ROCKCHIP
require_y PCIE_ROCKCHIP_HOST

# Preserve the platform's ARM SMMU v3 support.
require_y ARM_SMMU_V3

if ((failures > 0)); then
  printf 'AMDGPU/KFD kernel config validation failed (%s issue(s)).\n' "$failures" >&2
  exit 1
fi

printf 'AMDGPU/KFD kernel config prerequisites are present. This is configuration evidence only; it does not prove driver binding or GPU execution.\n'
