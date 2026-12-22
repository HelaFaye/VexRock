# Implementation plan

## Phase 0 — Establish evidence and constraints

- [x] Establish repository instructions and a documentation-only baseline.
- [x] Record the target architecture and explicit non-qualification status.
- [ ] Record the exact Orange Pi 5 Plus hardware revision, firmware/U-Boot revision, PCIe adapter, cable, PSU, and MI50 board/VBIOS identifiers.
- [ ] Collect board schematic and device-tree PCIe topology; identify the active root port, lane width, maximum link speed, and address windows.
- [ ] Capture PCIe configuration/resource data from a known-good boot with the MI50 attached.
- [ ] Verify the exact MI50 32 GB board variant, PCI device/subsystem IDs, VBIOS identity, and cooling/power requirements.

## Phase 1 — PCIe and kernel feasibility

- [ ] Validate link training and stability at the negotiated speed/width.
- [ ] Validate all endpoint BARs, including 64-bit and prefetchable windows; record any firmware or kernel resource reassignment.
- [ ] Confirm MSI/MSI-X operation and DMA/IOMMU behavior.
- [x] Verify current upstream Armbian Orange Pi 5 Plus board metadata and confirm the vendor kernel target is advertised; CI rechecks the moving upstream branch at a recorded SHA.
- [ ] Select and pin the exact Armbian framework revision, vendor kernel source revision, and desktop/release combination.
- [ ] Build AMDGPU as a module and verify required DRM/KFD options against the selected kernel source.
- [ ] Test driver binding, firmware loading, render-node creation, reset/recovery, and sustained stability on the physical target.

## Phase 2 — Graphics and compute capability

- [ ] Verify Mesa/RADV Vulkan device enumeration and a real Vulkan workload on the MI50.
- [ ] Verify PRIME/offload behavior independently from Vulkan ICD selection.
- [ ] Test KFD discovery, `rocminfo`, HIP runtime initialization, memory allocation, queue creation, and actual kernel execution as separate gates.
- [ ] If official ROCm ARM64 support is unavailable for the chosen stack, document the exact unsupported boundary and evaluate a narrowly scoped community build without representing it as vendor-supported.
- [ ] Build and test llama.cpp backends independently (Vulkan first; HIP only if the complete stack is proven).
- [ ] Establish CPU fallback and deterministic device selection.

## Phase 3 — Gaming and desktop integration

- [ ] Validate the RK3588 iGPU desktop path without the MI50.
- [ ] Validate MI50 display output only if the exact flashed VBIOS and board wiring support it.
- [ ] Test Gamescope, xemu, FEX, and any Proton/Wine path individually; record architecture/thunk requirements and limitations.
- [ ] For every future VexRock release that packages FEX, build it from the maintained [HelaFaye/FEX](https://github.com/HelaFaye/FEX) fork, not an upstream FEX-Emu/FEX package, rolling PPA, or unpinned distro source. Pin an immutable fork commit only after it passes the FEX project's AArch64 build/tests and VexRock's guest smoke tests; record the commit, submodule/source pins, build options, toolchain, package version, and artifact hashes. Keep fork-local changes in HelaFaye/FEX; do not submit them upstream.
- [ ] Keep FEX's experimental guest-memory telemetry opt-in and separately qualified before enabling it in a VexRock release. It is not a replacement for QEMU TCG or native Windows telemetry and must not be treated as a performance-qualified default.
- [ ] Remove unsupported or stale package sources and avoid unpinned installer scripts.
- [ ] Keep user-owned BIOS/ROM/ISO provisioning separate from the image build.

## Phase 4 — Reproducible image and CI

- [ ] Pin Armbian framework and external source revisions (the metadata CI records but does not yet pin the selected production build revision).
- [ ] Implement idempotent Armbian customization hooks with shell linting and fixture tests.
- [x] Add CI for Bash syntax, ShellCheck, script smoke tests, GitHub Actions linting, and current Armbian board metadata; run script checks on x64 and native ARM64 GitHub-hosted runners.
- [ ] Add cross-builds or kernel configuration/build checks after the Armbian framework and patch baseline are pinned.
- [ ] Publish build manifest, checksums, SBOM/package inventory, and test report.
- [ ] Keep physical PCIe, graphics, compute, thermals, and application qualification as explicit hardware test requirements.

## Release criteria

A release must not be described as MI50-supported until the exact target has passed PCIe enumeration/resource assignment, AMDGPU binding, Vulkan workload, and (if claimed) KFD/HIP compute execution. Gaming/emulation claims require application-specific tests. Any CI or emulation evidence must be labelled as such.

For any release containing FEX, the package must be built from an immutable, validated commit in `HelaFaye/FEX`. Do not silently fall back to upstream FEX-Emu/FEX packages or rolling distribution packages. The chosen fork revision must pass its own AArch64 build/tests plus VexRock's application smoke tests; an open or unvalidated telemetry PR is not a production pin.


## Licensing and provenance

**Status: inventory started; no root license has been adopted.** Apache-2.0 is proposed only for cleared VexRock-authored build tooling, diagnostics, tests, documentation and original image customization glue. The Armbian/Linux/U-Boot patch and Rockchip DDR inputs retain their upstream GPL/custom-agreement terms. See [LICENSING.md](LICENSING.md) and [THIRD_PARTY_INVENTORY.md](THIRD_PARTY_INVENTORY.md). Do not add bulk SPDX/REUSE metadata or package proprietary firmware before contributor rights and exact source/redistribution terms are confirmed.
