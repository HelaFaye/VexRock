# Legacy standalone Armbian build baseline

**State:** legacy/manual experiment only. This is not the production VexRock image path and must not be used to assemble a production image. The supported production entry point is `scripts/build-vexrock-image.sh`, which consumes the pinned `mi50-arm` shared platform core. No production VexRock image has been built from the current candidate.

## Selected target

The initial stock desktop image profile uses:

| Input | Selection |
|---|---|
| Board | Orange Pi 5 Plus (`orangepi5-plus`) |
| Kernel branch | `vendor` |
| Userspace | Ubuntu 26.04 (`resolute`) |
| Desktop | KDE Plasma, minimal desktop tier |
| Armbian framework | `906a5aed259d29c20329a098445dbfe31d094e78` |
| Board definition SHA-256 | `207f793cadd8fc9812ca005d4e39f8ebf9befb1f25402f2da322215ccda9329e` |
| Vendor kernel source | `armbian/linux-rockchip` commit `ca8deded5f725d8079cbb1520d50a8765c49f7ab` |
| U-Boot source | `radxa/u-boot` commit `39cd993e5d6296635438e84f4576b3a9bf76f86e` |

Armbian's current Orange Pi 5 Plus catalog lists Ubuntu 26.04 KDE Plasma images on both current and vendor kernels. The vendor profile is selected here as the initial board-supported baseline; the kernel/MI50 compatibility question remains open. The board's vendor desktop hook adds the Panthor overlay for the RK3588 integrated GPU on modern releases. That is not an MI50 driver or a test of the external accelerator.

The framework commit sets the Orange Pi 5 Plus vendor profile to the Linux RK35xx family, kernel branch `rk-6.1-rkr7.2`, and Radxa U-Boot branch `next-dev-v2024.10`. The project lock replaces those moving branch names with immutable commit references. The override is deliberately located at `userpatches/config/sources/families/rk35xx.conf`, because the vendor board configuration sets `LINUXFAMILY=rk35xx`.

## Legacy/manual-only framework checkout

Use an existing Armbian build-framework checkout at the exact locked revision. The wrapper does not clone, fetch, pull, checkout, reset, or otherwise change that checkout. It refuses an unexpected remote, revision, board definition, or any tracked/untracked working-tree changes. Prepare a separate clean checkout if your existing framework tree contains local work.

Run only the read-only preflight with:

```bash
scripts/build-image.sh --check /path/to/armbian/build
```

An actual legacy build is disabled by default and requires an explicit two-part opt-in. It invokes a separate `orange-pi-gaming` Armbian profile and bypasses the shared-core image builder, so it is not suitable for production VexRock images:

```bash
VEXROCK_ALLOW_LEGACY_IMAGE_BUILD=1 scripts/build-image.sh --legacy-build /path/to/armbian/build
```

The script refuses to build without both `--legacy-build` and
`VEXROCK_ALLOW_LEGACY_IMAGE_BUILD=1`. Use
`bash scripts/build-vexrock-image.sh all --check-only` followed by
`bash scripts/build-vexrock-image.sh all` for the production shared-core
image. The production wrapper delegates kernel/AMDGPU/KFD/firmware/ROCm work
to the immutable `platform/mi50-arm` pin; the legacy script does not.

## What is and is not pinned

The Armbian framework, the selected vendor kernel source, and the selected U-Boot source are pinned to Git commit IDs. The board-definition checksum is checked as a guard against an unexpected framework tree.

This is a pinned source baseline, not a claim of bit-for-bit reproducible images. Distribution package repositories, package versions, build-host toolchains, some framework-downloaded tools, and other external artifacts still need a separately captured build manifest/SBOM and, where practical, immutable version or checksum pins.

### Desktop package definition boundary

The desktop package set is resolved by the separate `armbian-config` / `configng` desktop module during root-filesystem creation. The current upstream [KDE Plasma desktop definition](https://github.com/armbian/configng/blob/main/tools/modules/desktops/yaml/kde-plasma.yaml) lists Ubuntu `resolute` for `arm64` and `amd64`, and includes a `minimal` tier override. This confirms that the selected desktop combination is represented in the current upstream package definition; it does not pin the version of `armbian-config` or the YAML commit that a future image build will consume.

The `--check` preflight validates the pinned framework checkout and board metadata only. It does not install `armbian-config`, resolve APT packages, or test the desktop module. A real image build must confirm that the package repository supplies a compatible `armbian-config` version and that the complete Resolute/ARM64 KDE Plasma minimal package set resolves. Record the exact package versions and repository metadata in the build manifest before claiming reproducibility.

## MI50 AMDGPU/KFD kernel configuration

The vendor-family userpatches file contains a board- and branch-scoped `custom_kernel_config` hook. For `orangepi5-plus/vendor` it requests:

| Kernel option | Requested value | Reason |
|---|---:|---|
| `CONFIG_DRM_AMDGPU` | `m` | Build AMDGPU as a loadable module; the validator also accepts `y` in a finalized config. |
| `CONFIG_HSA_AMD` | `y` | Enable the HSA/KFD code path in the AMDGPU build. |
| `CONFIG_PCI_MSI` | `y` | Enable the PCI MSI interrupt domain required by the RK3588 Rockchip PCIe host Kconfig. |
| `CONFIG_PCIEAER` | `y` | Enable PCIe Advanced Error Reporting for diagnostics. |
| Firmware package | `linux-firmware-amd-graphics` | Install Ubuntu's split AMDGPU firmware package through `PACKAGE_LIST_FAMILY`, only for this board/branch. |

KFD's Kconfig selects AMDGPU user-pointer support, HMM mirror, and MMU notifier support when its dependencies resolve. The existing vendor config already includes the RK3588 DesignWare PCIe host, Rockchip PCIe host, ARM SMMU v3, and generic DRM. The hook is scoped so it does not change other RK35xx boards or non-vendor branches, and it records a kernel-config hash marker for Armbian's artifact cache. The package is not vendored in this repository. Ubuntu's Resolute-updates file list for `linux-firmware-amd-graphics` includes `vega20_ce`, `pfp`, `me`, `mec`, `mec2`, `rlc`, `sdma`, `sdma1`, `sos`, `asd`, `ta`, `smc`, and the VCE/UVD firmware files as compressed `.bin.zst` files. The pinned vendor config already enables `CONFIG_FW_LOADER_COMPRESS=y` and `CONFIG_FW_LOADER_COMPRESS_ZSTD=y`; the final-config validator now checks both.

After Armbian has run kernel `olddefconfig`, validate the resulting kernel build config (not the source defconfig) with:

```bash
scripts/validate-amdgpu-kernel-config.sh /path/to/kernel-build/.config
```

The validator checks that AMDGPU is built-in or modular, HSA/KFD and AMDGPU userptr are enabled, and the PCIe/MSI/AER, RK3588 host-controller, ARM SMMU, and compressed firmware-loader prerequisites survive Kconfig resolution. Fixture tests prove the hook's board/branch scoping and the validator's positive/negative behavior.

The separate [legacy experimental AMDGPU kernel-build workflow](../.github/workflows/kernel-config.yml) is manual-only. It compiles the older VexRock-local RK35xx source/configuration pin for historical comparison; it is not used by the production shared-core image wrapper and does not qualify the `mi50-arm` kernel. The production kernel source/configuration and build evidence are owned by the pinned `mi50-arm` dependency.

The initial hook does not enable HSA SVM/DEVICE_PRIVATE, change PCI resource-reallocation policy, add boot arguments, install ROCm/HIP userspace, or alter GPU VBIOS/power settings. Although the AMD firmware package is now selected, a real image build must confirm the expected files are present and the pinned driver actually loads them. These remaining items require separate evidence and changes. In particular, confirm the exact board's BAR assignment and SMMU/DMA behavior before attempting global PCIe or IOMMU workarounds.

AMD's current ROCm support matrix no longer lists MI50/gfx906 as an officially supported accelerator. Keep any older ROCm 6.3.x path explicitly labelled community/unsupported; do not make vendor-support claims based on successful KFD discovery or an old userspace build.

## Safety and qualification boundaries

- The wrapper only builds an image. It does not flash storage, write SPI/eMMC, change firmware settings, flash a GPU VBIOS, or alter power/clock settings.
- The current profile starts from the stock KDE Plasma Armbian base, requests AMDGPU/KFD kernel options, and selects Ubuntu's `linux-firmware-amd-graphics` package for the Orange Pi 5 Plus vendor image. It does not yet build/verify the kernel or confirm the package and firmware-load results in an image; ROCm/HIP userspace, MI50-specific Vulkan integration, game launchers, emulators, and inference backends remain unimplemented.
- Do not interpret the vendor kernel build, a successful image build, PCIe enumeration, AMDGPU binding, DRM render-node creation, Vulkan enumeration, KFD discovery, or `rocminfo` output as equivalent evidence. The project validation gates remain separate.
- Hardware qualification still requires the actual Orange Pi 5 Plus, exact M.2-to-OCuLink chain, external PSU, cooling arrangement, and exact Radeon-flashed MI50 variant.
- Review and redact the output of `scripts/collect-hardware-report.sh` before sharing it; hardware IDs and kernel logs can be identifying.

## Upstream references

- [Orange Pi 5 Plus Armbian catalog](https://armbian.com/boards/orangepi5-plus)
- [Armbian target switches](https://docs.armbian.com/build-framework/switches/target/)
- [Armbian desktop image switches](https://docs.armbian.com/build-framework/switches/image-type/)
- [Armbian user configurations and source-family overrides](https://docs.armbian.com/build-framework/user-configurations/)
- [Pinned Orange Pi 5 Plus board definition](https://github.com/armbian/build/blob/906a5aed259d29c20329a098445dbfe31d094e78/config/boards/orangepi5-plus.conf)
- [Pinned RK3588 source-family configuration](https://github.com/armbian/build/blob/906a5aed259d29c20329a098445dbfe31d094e78/config/sources/families/rockchip-rk3588.conf)
- [Pinned RK35xx vendor kernel configuration](https://github.com/armbian/build/blob/906a5aed259d29c20329a098445dbfe31d094e78/config/sources/families/include/rockchip_vendor_common.inc)
- [Pinned Linux RK35xx source commit](https://github.com/armbian/linux-rockchip/commit/ca8deded5f725d8079cbb1520d50a8765c49f7ab)
- [Pinned Radxa U-Boot source commit](https://github.com/radxa/u-boot/commit/39cd993e5d6296635438e84f4576b3a9bf76f86e)
- [Current KDE Plasma desktop package definition](https://github.com/armbian/configng/blob/main/tools/modules/desktops/yaml/kde-plasma.yaml)
- [Ubuntu Resolute AMDGPU firmware package](https://packages.ubuntu.com/resolute/linux-firmware-amd-graphics)
- [Ubuntu Resolute-updates AMDGPU firmware file list](https://packages.ubuntu.com/resolute-updates/all/linux-firmware-amd-graphics/filelist)


## AMDGPU scheduler API compatibility patch

The pinned RK35xx kernel tree contains the five-argument `drm_sched_job_init(..., drm_client_id)` API, while its AMDGPU job-allocation call sites still used the older four-argument form. The repository carries a narrowly scoped patch at `userpatches/kernel/rk35xx-vendor-6.1/0001-drm-amdgpu-pass-client-id-to-scheduler.patch`, matching Armbian's userpatches kernel directory convention for `rk35xx-vendor-6.1`.

The patch propagates `p->filp->client_id` for userspace command-submission jobs and uses zero for internal/KFD helper jobs that do not originate from a DRM file. The pinned kernel CI first runs `git apply --check`, applies the patch, then resolves Kconfig and builds the ARM64 kernel/modules. The same patch is automatically in the Armbian userpatches path for a full image build. It is a compatibility fix for the pinned source, not a runtime or hardware qualification result.
