# Initial technical feasibility audit

**Scope:** Orange Pi 5 Plus (RK3588, 16 GB) + Radeon-flashed AMD Instinct MI50 32 GB through an M.2-to-OCuLink PCIe connection.

**Evidence level:** desk research only. No target hardware, PCIe logs, build tree, or image was available during this audit.

## 1. PCIe topology and resource allocation — blocking gate

The proposed connection must be treated as a PCIe host/endpoint integration problem, not simply an adapter compatibility question.

Required evidence from the actual board:
- Which RK3588 root port and device-tree node serve the M.2 slot.
- Negotiated link generation and width with the complete adapter/cable/card chain.
- Root-complex outbound and inbound address windows.
- Endpoint BAR sizes, types, and assigned CPU/bus addresses.
- MSI/MSI-X, DMA mask, IOMMU/SMMU, and reset behavior.
- Whether U-Boot/firmware resource assignments survive the kernel handoff.

The Linux Rockchip DesignWare PCIe driver is useful implementation evidence, but source code alone cannot prove the Orange Pi board's configured host windows or the MI50 endpoint's BAR allocation. Do not add `pci=realloc=off` or other global PCI resource overrides without a captured failure and a demonstrated fix.

## 2. MI50 power, cooling, and firmware

The exact 32 GB card variant matters. Record PCI vendor/device and subsystem IDs, board label, VBIOS version, memory configuration, and whether display output is actually supported by that firmware.

The accelerator requires a separate power and thermal design. Do not assume the SBC's supply or the M.2 connector powers the card. Verify the card's own power connectors, PSU capacity, airflow, junction-temperature monitoring, and safe shutdown behavior. Avoid automated VBIOS flashing, PowerPlay table injection, or overclocking.

## 3. Kernel and AMDGPU

The pinned baseline kernel config and source have now been inspected. Armbian's `linux-rk35xx-vendor.config` includes generic DRM, RK3588 DesignWare/Rockchip PCIe host support, ARM SMMU v3, and CMA, but it omits `CONFIG_DRM_AMDGPU` and `CONFIG_HSA_AMD`. The pinned Linux source contains AMDGPU device-table entries for Vega 20 (gfx906) and its KFD Kconfig permits ARM64. This establishes that the driver source exists and that the Kconfig expresses an ARM64 path; it does not establish that the vendor kernel compiles or works with MI50 on RK3588.

PR #1 now adds a board- and vendor-branch-scoped Armbian `custom_kernel_config` hook requesting AMDGPU as a module, HSA/KFD, PCI MSI, and PCIe AER. The MSI request matters because the pinned Rockchip host-controller Kconfig depends on `PCI_MSI_IRQ_DOMAIN`. A separate validator checks the post-`olddefconfig` configuration, including AMDGPU, HSA, userptr, PCIe host-controller, AER, ARM SMMU, and compressed firmware-loader options. The pinned kernel workflow now checks out the actual framework/kernel commits, applies the same requested options, runs `make ARCH=arm64 olddefconfig`, validates the resolved config, and cross-builds `Image` plus `modules` using the ARM64 GNU toolchain. The job asserts that `amdgpu.ko` is produced. This is cross-compile evidence, not a boot test or hardware test.

A successful module build is only a compile result; it does not prove the driver will bind or execute correctly on this AArch64 platform. The board-scoped family config now selects Ubuntu's `linux-firmware-amd-graphics` package. Ubuntu Resolute-updates publishes the Vega 20 firmware names referenced by the pinned driver as compressed `.bin.zst` files, and the pinned vendor config enables the Zstandard firmware loader. This does not prove the files are present in a built image or that the driver loads them successfully; that must be checked after the image build. HSA SVM/DEVICE_PRIVATE is not enabled by this first-stage hook. Do not add global PCI resource-reallocation or SMMU bypass settings without target logs establishing the need.

Separate validation stages:
1. PCIe endpoint enumerates.
2. BARs and resources are assigned without conflicts.
3. AMDGPU binds and loads firmware.
4. DRM device and render node appear.
5. KFD exposes the expected GPU.
6. Userspace runtime initializes.
7. GPU memory allocation works.
8. Compute queue creation works.
9. A real GPU kernel executes and passes correctness checks.
10. Sustained workloads complete without reset, hangs, or thermal/power faults.

## 4. ROCm/HIP on AArch64

The public AMD MI50 driver download page surfaced Linux packages identified for x86-64 distributions. This does not prove that no ARM64 path exists, but it is insufficient to claim vendor-supported ROCm on this target.

A public community report for a different AMD GPU/platform describes ARM64 KFD discovery and memory allocation succeeding while queue creation fails. Treat that as a warning about validation depth, not as direct MI50 evidence.

Do not advertise ROCm/HIP support until the exact runtime, thunk, compiler, code object, kernel driver, and real kernel execution have all been tested on the target.

## 5. Vulkan, Mesa, and PRIME

Vulkan, OpenGL, PRIME render offload, and KFD/ROCm are distinct stacks. Validate each independently.

- Confirm that the MI50 is exposed by the selected Mesa/RADV build and that a real Vulkan workload executes.
- Do not assume `DRI_PRIME=1!` selects the MI50; device ordering and driver exposure must be measured.
- Do not assume `GGML_VK_VISIBLE_DEVICES=0` identifies the MI50; enumerate devices and verify llama.cpp's reported backend/device.
- Treat `AMD_VULKAN_ICD` as an application-specific setting unless the target application's documentation establishes otherwise. Prefer the Vulkan loader's documented driver-selection mechanism where needed.

## 6. Armbian build strategy

Use the current Armbian framework's actual Orange Pi 5 Plus board configuration and supported hooks. The pinned board definition identifies the board as `Orange Pi 5+`, uses `BOARDFAMILY=rockchip-rk3588`, selects `rockchip/rk3588-orangepi-5-plus.dtb`, and advertises `KERNEL_TARGET=current,edge,vendor`. The vendor branch is selected for the initial stock desktop profile.

The pinned stock desktop profile selects Ubuntu 26.04 (Resolute) with KDE Plasma minimal. The upstream board catalog also documents a Trixie minimal configuration, which remains a useful low-footprint framework smoke-test option but is not the selected desktop profile. The project build guide records the selected framework, board-definition checksum, vendor kernel source commit, and U-Boot source commit.

A critical family detail: the Orange Pi 5 Plus vendor family config selects `LINUXFAMILY=rk35xx`. Its source-family override must therefore be placed under `userpatches/config/sources/families/rk35xx.conf`, not the similarly named RK3588 family path. The guarded build entrypoint verifies the framework revision, clean checkout, remote origin, board checksum, and board metadata before it invokes the named Armbian user configuration. Its preflight-only mode does not start a build.

Prefer:
- Pinned Armbian framework and external source revisions; the separate live metadata check can still detect upstream board changes without silently moving the production build pins.
- Userpatches/config fragments over editing generated build trees.
- Idempotent image customization.
- Explicit package availability checks.
- No unpinned remote shell installers in release builds.
- Build manifests, checksums, package inventories, and CI logs.

## 7. Gaming, emulation, and inference

Do not treat package installation as application validation.

- xemu: verify ARM64 availability, renderer requirements, input/audio behavior, and legal user-supplied firmware/media handling.
- Gamescope: verify the required DRM/KMS and Vulkan features on the actual display path.
- FEX: verify current AArch64 host support, x86-64 guest ABI, and Vulkan thunk configuration from upstream documentation.
- llama.cpp: build and run each backend separately; record model, quantization, context length, memory use, and correctness/performance results.
- CPU fallback must remain available when the MI50 backend is absent or fails.

## 8. Preliminary verdict

<em>Not yet qualified.</em> This initial feasibility assessment was written before the diagnostic and build foundation was added. Desk research still identifies PCIe resource allocation and ARM64 KFD/ROCm execution as major unknowns. The stock Armbian desktop baseline has since been pinned (see Section 9), but image creation and MI50-specific customization remain gated by the exact board/card identities, live PCIe topology, and kernel feasibility.

## 9. Pinned build baseline — 2026-12-16

The initial stock desktop profile is now pinned and implemented in PR #1. The Armbian framework revision is `906a5aed259d29c20329a098445dbfe31d094e78`; the board configuration checksum is `207f793cadd8fc9812ca005d4e39f8ebf9befb1f25402f2da322215ccda9329e`. The selected vendor sources are Linux RK35xx commit `ca8deded5f725d8079cbb1520d50a8765c49f7ab` and Radxa U-Boot commit `39cd993e5d6296635438e84f4576b3a9bf76f86e`.

An important Armbian configuration detail is that the Orange Pi 5 Plus vendor family configuration selects `LINUXFAMILY=rk35xx`. Therefore the project kernel/U-Boot source override belongs at `userpatches/config/sources/families/rk35xx.conf`; a `rockchip-rk3588.conf` override would not target the family selected by this vendor profile.

The chosen userspace is Ubuntu 26.04 Resolute with KDE Plasma minimal tier. Armbian's vendor desktop hook enables the Panthor overlay for the RK3588 integrated GPU on modern releases. This is unrelated to the external MI50 and does not imply MI50 graphics or compute support. The current upstream `armbian/configng` KDE Plasma definition lists Resolute for arm64/amd64 and includes a minimal tier, but desktop package resolution is delegated to the separate `armbian-config` package at image-build time. Its exact package/YAML revision is not covered by the source lock, so a real image build and captured package manifest remain necessary.

The new guarded build entrypoint and profile tests pass CI. This validates the recipe's configuration and preflight logic only. No image has yet been built from this recipe, and no physical Orange Pi 5 Plus/MI50 validation has been performed. All PCIe, AMDGPU, DRM, Vulkan, KFD/ROCm, power/thermal, and workload gates in this audit remain outstanding.


## 10. AMDGPU/KFD source and configuration audit — 2026-12-16

The pinned Armbian vendor kernel configuration is `config/kernel/linux-rk35xx-vendor.config` at framework commit `906a5aed259d29c20329a098445dbfe31d094e78`. It includes PCI, the RK3588 DesignWare/Rockchip host-controller drivers, generic DRM, ARM SMMU v3, and CMA. It does not request AMDGPU or HSA/KFD.

At pinned Linux RK35xx commit `ca8deded5f725d8079cbb1520d50a8765c49f7ab`:
- `drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c` includes AMD vendor/device IDs mapped to `CHIP_VEGA20`, the GFX9 family used by gfx906.
- `drivers/gpu/drm/amd/amdkfd/Kconfig` defines `HSA_AMD` with `ARM64` among the accepted architectures. It selects AMDGPU userptr support, HMM mirror, and MMU notifier support.
- The Rockchip PCIe host Kconfig depends on `PCI_MSI_IRQ_DOMAIN`; the new config hook requests PCI MSI and AER along with AMDGPU/KFD.
- The Armbian `custom_kernel_config` hook is deliberately scoped to `BOARD=orangepi5-plus` and `BRANCH=vendor`. AMDGPU is requested as a module; HSA/KFD is enabled through the AMDGPU build. The family package list selects `linux-firmware-amd-graphics` only for this same board/branch.

The pinned kernel CI workflow now runs `olddefconfig` with the requested options, executes the validator against the resolved `.config`, and builds the ARM64 kernel Image and modules; it asserts that `amdgpu.ko` exists. This proves Kconfig dependency resolution and cross-compilation on the pinned source, not runtime operation. The validator includes Zstandard firmware-loader prerequisites because Ubuntu supplies these Vega 20 firmware blobs compressed. The hook fixtures test board/branch scoping and the synthetic-config validator behavior. The Ubuntu firmware package is selected but has not been verified inside a built image or loaded by the kernel. No kernel build, image, driver binding, render node, Vulkan, KFD discovery, or compute test has been completed.

### ROCm support boundary

AMD's ROCm 6.3.0 system requirements described MI50/gfx906 as deprecated. AMD's current ROCm 7.14.1 compatibility matrix no longer lists MI50. Therefore any older gfx906 userspace route must be treated as community/unsupported, not as a current AMD-supported ROCm configuration. This does not prove an older, locally built stack cannot work; it raises the burden of exact version pinning and end-to-end testing.

References:
- [Pinned AMDGPU device table](https://github.com/armbian/linux-rockchip/blob/ca8deded5f725d8079cbb1520d50a8765c49f7ab/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c)
- [Pinned KFD Kconfig](https://github.com/armbian/linux-rockchip/blob/ca8deded5f725d8079cbb1520d50a8765c49f7ab/drivers/gpu/drm/amd/amdkfd/Kconfig)
- [Pinned Rockchip PCIe controller Kconfig](https://github.com/armbian/linux-rockchip/blob/ca8deded5f725d8079cbb1520d50a8765c49f7ab/drivers/pci/controller/Kconfig)
- [AMD ROCm 6.3.0 system requirements](https://rocm.docs.amd.com/projects/install-on-linux/en/docs-6.3.0/reference/system-requirements.html)
- [AMD ROCm 7.14.1 compatibility matrix](https://rocm.docs.amd.com/en/docs-7.14.1/compatibility/compatibility-matrix.html)


- [Ubuntu Resolute AMDGPU firmware package](https://packages.ubuntu.com/resolute/linux-firmware-amd-graphics)
- [Ubuntu Resolute-updates Vega 20 firmware file list](https://packages.ubuntu.com/resolute-updates/all/linux-firmware-amd-graphics/filelist)
