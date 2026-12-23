#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp_dir="$(mktemp -d)"
trap 'rm -rf -- "$tmp_dir"' EXIT

export USERPATCHES_PATH="$root/userpatches"
source "$USERPATCHES_PATH/config/armbian-build.lock"
source "$USERPATCHES_PATH/config-orange-pi-gaming.conf"
PACKAGE_LIST_FAMILY=ethtool
source "$USERPATCHES_PATH/config/sources/families/rk35xx.conf"
[[ "$PACKAGE_LIST_FAMILY" == "ethtool linux-firmware-amd-graphics" ]]

reset_kernel_options() {
  opts_y=()
  opts_m=()
  kernel_config_modifying_hashes=()
}

reset_kernel_options
custom_kernel_config__orangepi5_mi50_amdgpu_kfd
[[ " ${opts_m[*]} " == *" DRM_AMDGPU "* ]]
[[ " ${opts_y[*]} " == *" HSA_AMD "* ]]
[[ " ${opts_y[*]} " == *" PCI_MSI "* ]]
[[ " ${opts_y[*]} " == *" PCIEAER "* ]]
[[ " ${kernel_config_modifying_hashes[*]} " == *" orangepi5-mi50-amdgpu-kfd=v1 "* ]]

# The package dependency must not affect another board or another kernel branch.
(
  export BOARD=some-other-board BRANCH=vendor
  PACKAGE_LIST_FAMILY=ethtool
  source "$USERPATCHES_PATH/config/sources/families/rk35xx.conf"
  [[ "$PACKAGE_LIST_FAMILY" == "ethtool" ]]
)
(
  export BOARD=orangepi5-plus BRANCH=current
  PACKAGE_LIST_FAMILY=ethtool
  source "$USERPATCHES_PATH/config/sources/families/rk35xx.conf"
  [[ "$PACKAGE_LIST_FAMILY" == "ethtool" ]]
)

# The kernel option hook must not affect another board or another branch.
reset_kernel_options
export BOARD=some-other-board BRANCH=vendor
custom_kernel_config__orangepi5_mi50_amdgpu_kfd
[[ ${#opts_y[@]} -eq 0 && ${#opts_m[@]} -eq 0 && ${#kernel_config_modifying_hashes[@]} -eq 0 ]]

reset_kernel_options
export BOARD=orangepi5-plus BRANCH=current
custom_kernel_config__orangepi5_mi50_amdgpu_kfd
[[ ${#opts_y[@]} -eq 0 && ${#opts_m[@]} -eq 0 && ${#kernel_config_modifying_hashes[@]} -eq 0 ]]

validator="$root/scripts/validate-amdgpu-kernel-config.sh"
valid_config="$tmp_dir/valid.config"
cat >"$valid_config" <<'EOF'
CONFIG_DRM=y
CONFIG_DRM_AMDGPU=m
CONFIG_HSA_AMD=y
CONFIG_DRM_AMDGPU_USERPTR=y
CONFIG_MMU=y
CONFIG_MMU_NOTIFIER=y
CONFIG_FW_LOADER_COMPRESS=y
CONFIG_FW_LOADER_COMPRESS_ZSTD=y
CONFIG_PCI=y
CONFIG_PCI_MSI=y
CONFIG_PCI_MSI_IRQ_DOMAIN=y
CONFIG_PCIEPORTBUS=y
CONFIG_PCIEAER=y
CONFIG_PCIE_DW_ROCKCHIP=y
CONFIG_PCIE_ROCKCHIP_HOST=y
CONFIG_ARM_SMMU_V3=y
EOF

bash "$validator" "$valid_config" >"$tmp_dir/valid.log"
grep -q 'AMDGPU/KFD kernel config prerequisites are present' "$tmp_dir/valid.log"

# Reject a missing AMDGPU driver.
sed '/^CONFIG_DRM_AMDGPU=/d' "$valid_config" >"$tmp_dir/no-amdgpu.config"
if bash "$validator" "$tmp_dir/no-amdgpu.config" >/dev/null 2>&1; then
  printf 'ERROR: validator accepted a config without AMDGPU.\n' >&2
  exit 1
fi

# Reject a missing KFD/HSA enablement.
sed '/^CONFIG_HSA_AMD=/d' "$valid_config" >"$tmp_dir/no-kfd.config"
if bash "$validator" "$tmp_dir/no-kfd.config" >/dev/null 2>&1; then
  printf 'ERROR: validator accepted a config without HSA_AMD.\n' >&2
  exit 1
fi

# AMDGPU may be built-in or modular.
sed 's/^CONFIG_DRM_AMDGPU=m$/CONFIG_DRM_AMDGPU=y/' "$valid_config" >"$tmp_dir/builtin.config"
bash "$validator" "$tmp_dir/builtin.config" >/dev/null

printf 'PASS: board-scoped AMDGPU/KFD kernel config hook and validator tests.\n'
