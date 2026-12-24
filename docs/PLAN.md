# Implementation plan

## Phase 0 — Establish evidence and constraints
- [x] Establish the shared platform-core boundary and pin `HelaFaye/mi50-arm` at an immutable commit (now `667cc20f3a75e3758e1f6edda0d14addd14319f5`; previously `48c9b33288070cfda133851d18bb1c9cd6cc845b` and `d3c9f9a9ef7ceccf6d2a4fccdd26c2fc3874a052`) as `platform/mi50-arm`; CI verifies the gitlink and initialized submodule SHA.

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
- [x] Select and pin the Armbian framework, vendor kernel source, U-Boot source, and initial desktop/release combination.
- [x] Add a board/vendor-scoped Armbian custom kernel-config hook requesting AMDGPU as a module, HSA/KFD, PCI MSI, and PCIe AER; add final-.config validation and fixture tests.
- [x] Select Ubuntu's `linux-firmware-amd-graphics` package for the Orange Pi 5 Plus vendor image; verify its Resolute file list includes the pinned driver's Vega 20 firmware names.
- [ ] Build the image and verify the firmware files are present and load successfully on the actual target.
- [x] Run the pinned kernel's actual `olddefconfig` in CI and validate the resolved AMDGPU/KFD/PCIe/SMMU/firmware-loader options.
- [x] Confirm the pinned-source ARM64 kernel/Image/module cross-build completes in CI; exact-head run 50006586216 built the ARM64 Image and `amdgpu.ko`.
- [ ] Test driver binding, firmware loading, render-node creation, reset/recovery, and sustained stability on the physical target.

## Phase 2 — Graphics and compute capability

- [x] Add a read-only Vulkan evidence collector that captures per-device summaries, full vulkaninfo properties/features/limits, Vulkan Profiles JSON where supported, ICD manifests, and PCI/package identity. CI validates the collector with synthetic multi-device fixtures only.
- [ ] Run the collector on the physical Orange Pi and identify the Mali-G610 and MI50 adapters independently.
- [ ] Screen each adapter against the exact pinned VKD3D-Proton driver requirements, including Vulkan 1.3, descriptor indexing and UpdateAfterBind limits, required device features, and extensions.
- [ ] Verify Mesa/RADV Vulkan device enumeration and a real Vulkan workload on the MI50.
- [ ] Verify PRIME/offload behavior independently from Vulkan ICD selection.
- [ ] Test KFD discovery, `rocminfo`, HIP runtime initialization, memory allocation, queue creation, and actual kernel execution as separate gates.
- [ ] If official ROCm ARM64 support is unavailable for the chosen stack, document the exact unsupported boundary and evaluate a narrowly scoped community build without representing it as vendor-supported.
- [ ] Build and test llama.cpp backends independently (Vulkan first; HIP only if the complete stack is proven).
- [ ] Establish CPU fallback and deterministic device selection.

## Phase 3 — Gaming and desktop integration
- [x] Add the optional pinned downstream VexRock overlay contract in mi50-arm PR #22; the VexRock hook consumes this source pin while the core owns kernel, AMDGPU/KFD, firmware, coherency, and ROCm/HIP platform integration.

- [ ] Validate the RK3588 iGPU desktop path without the MI50.
- [ ] Validate MI50 display output only if the exact flashed VBIOS and board wiring support it.
- [x] Add per-user FEX guest provisioning: `vexrock-setup-fex-rootfs` downloads the catalogued Ubuntu 24.04 x86-64 SquashFS, verifies its XXH3-64 catalog hash with `FEXRootFSFetcher`, extracts a writable `RootFS/Ubuntu_24_04/` directory using `unsquashfs`, preserves the user's existing config, and has mocked-download/idempotence/fail-closed tests. The actual guest download and runtime still need target validation.
- [x] Add `vexrock-fex-smoke` to run `FEXBash -c` against the configured guest and require `uname -m` to report `x86_64`; fixture tests cover the wrapper. Actual execution against the downloaded guest on Orange Pi remains a hardware/user-space validation step.
- [x] Add `vexrock-fex-guest-chroot` using FEX's official `chroot.py` package-management path, and `vexrock-install-guest-wine` to install pinned Ubuntu Noble amd64 `wine` standard-suite, `wine64`, and `wine64-preloader` in the writable guest. Fixture tests validate command delegation and status propagation; actual guest package download/install and execution run through ARM64 CI.
- [x] Add `vexrock-wine-smoke` to run the installed x86-64 `wine64 --version` under FEX and require a Wine 9.x result. The exact-head hosted ARM64 job [#51003096887](https://github.com/HelaFaye/VexRock/actions/runs/51003096887) reports Wine 9.0 under the fork-built FEX runtime; Windows PE and application startup remain separate gates.
- [x] Add `vexrock-windows-pe-smoke` to run Wine's built-in `cmd.exe /c ver` under FEX and require a `Microsoft Windows` version banner. The wrapper fixture remains mocked, but the exact-head hosted ARM64 run [#51003096887](https://github.com/HelaFaye/VexRock/actions/runs/51003096887) executed the real guest path and reported `WINDOWS_PE_BANNER=Microsoft Windows 10.0.19043`. This proves generic Windows PE process startup under hosted ARM64 FEX/Wine only; it does not qualify D3D12 or the physical Orange Pi.
- [ ] Test Gamescope, xemu and Proton/Wine integrations separately; record architecture/thunk requirements and limitations. The hosted ARM64 exact-head run has validated the downloaded x86-64 RootFS, an x86-64 guest command, Wine 9.0, Windows PE `cmd.exe`, and OpenEra CLI `--help`; repeat those runtime checks on the Orange Pi and qualify desktop/display separately before adding Proton/VKD3D-Proton.
- [x] Enable and run the fork-local FEX ARMv8.0 artifact path, now pinned at `HelaFaye/FEX@b0cd8f7f6aea0e570b77545a6bad33e9aa93860b` (artifact [run #51391616080](https://github.com/HelaFaye/FEX/actions/runs/51391616080); same runtime source as the previous pin `153aac2`). The previous pin's exact `main` push artifact build [#51031658709](https://github.com/HelaFaye/FEX/actions/runs/51031658709) passed and produced the manifest/license-verified artifact (archive SHA-256 `1024844a1ff1b5ab9ab238ab0e0a15c1cecdd7bf3dd2b00ff2295ecd6662b44d`, verified by VexRock job [#51214934874](https://github.com/HelaFaye/VexRock/actions/runs/51214934874)). VexRock exact-head CI [#51003096887](https://github.com/HelaFaye/VexRock/actions/runs/51003096887) passed the hosted ARM64 x86-64 guest, Wine 9.0, Windows `cmd.exe` PE, and OpenEra CLI `--help` smokes. FEX tests requiring the absent self-hosted RootFS runner remain unrun; these results do not qualify physical-board execution or D3D12/GameCore.
- [x] Review and merge the generic verified-payload contract in `mi50-arm` PR #24; update VexRock's core gitlink/lock to that immutable commit before enabling full image builds. Merged 2026-12-23; VexRock now pins mi50-arm `main` at `667cc20f3a75e3758e1f6edda0d14addd14319f5` (Linux 6.18.70).
- [ ] Run the first full VexRock image build through `scripts/build-vexrock-image.sh all` at the new core pin, then boot it on the Orange Pi 5 Plus.
- [x] Confirm the intended target is local Xbox Series X|S GameCore, not Windows PC; retain FEX/Wine as generic Windows-PE groundwork only.
- [x] Audit OpenEra at immutable commit `4512c123b1c4330e91daa361ebd2cc5c04b63573`; record its Windows x64 host limitation, early GameCore API/graphics coverage, GPL-3.0 provenance, and unencrypted-only XVC parser boundary in [GTA-VI feasibility](GTA-VI-FEASIBILITY.md).
- [x] Add a focused downstream workflow that builds/tests the combined OpenEra integration candidate at immutable SHA `e8bfac353779d4bb6e95e1916d9599f379332912` on Windows x64, then provisions the pinned FEX Ubuntu 24.04 guest + Wine on native ARM64 and runs the generic Windows-PE and OpenEra CLI `--help` smokes. This is process-portability testing only; no title/game package is used.
- [x] Pass the aggregate VexRock Windows x64 OpenEra build/CTest and dependent hosted native ARM64 FEX/Wine/Windows-PE/OpenEra CLI `--help` sequence on exact VexRock PR #19 head [#51003096887](https://github.com/HelaFaye/VexRock/actions/runs/51003096887). This is process-startup evidence only; individual OpenEra instruction candidates, full GameCore, D3D12, title loading, and hardware remain separate gates.
- [ ] After the CLI smoke, assess an original synthetic GameCore-style PE fixture using only public documentation and OpenEra's supported test interface. Do not use retail game payloads.
- [ ] Determine whether an authorized, supported route exists to provide an unpacked GameCore title folder. Encrypted retail XVC packages and decryption remain out of scope; do not build a package bypass.
- [ ] Evaluate the Windows D3D12-to-Linux/Vulkan path and MI50 gfx906 feature coverage separately. No OpenEra D3D12, RDNA2 shader translation, or GTA VI compatibility claim until the exact route passes tests.
- [ ] Track GameCore kernel/runtime APIs, user/save services, storage/DirectStorage, graphics, audio and GameInput gaps against the pinned upstream compatibility matrix; only attempt title-specific compatibility after a supported unpacked test title is available.
- [ ] Remove unsupported or stale package sources and avoid unpinned installer scripts.
- [ ] Keep user-owned BIOS/ROM/ISO provisioning separate from the image build.

## Phase 4 — Reproducible image and CI

- [x] Integrate the VexRock image build entry point with the pinned `mi50-arm` builder through the verified downstream overlay contract (`scripts/build-vexrock-image.sh`). Keep Armbian/kernel/firmware source pins owned by the shared core rather than introducing a competing VexRock AMDGPU/KFD stack.
- [x] Add the VexRock downstream user-space customizer, build wrapper, and fixture tests. The immutable HelaFaye/FEX ARM64 artifact and hosted ARM64 x86-64 guest/Wine/Windows-PE/OpenEra CLI smoke path are validated in exact-head CI [#51003096887](https://github.com/HelaFaye/VexRock/actions/runs/51003096887). The separate generic verified-payload handoff is still pending mi50-arm PR #24 review/merge and a focused VexRock core-pin update. Proton, VKD3D-Proton, D3D12, and physical target qualification remain untested.
- [x] Add CI for Bash syntax, ShellCheck, script smoke tests, GitHub Actions linting, and current Armbian board metadata; run script checks on x64 and native ARM64 GitHub-hosted runners.
- [ ] Run the pinned RK3588 DDR parameter extractor in x86_64 and ARM64 userspace under QEMU; treat this strictly as extractor portability/reproducibility, not emulation of RK3588 DDR firmware.
- [ ] Add cross-builds or kernel configuration/build checks after the Armbian framework and patch baseline are pinned.
- [ ] Publish build manifest, checksums, SBOM/package inventory, and test report.
- [ ] Keep physical PCIe, graphics, compute, thermals, and application qualification as explicit hardware test requirements.

## Release criteria

A release must not be described as MI50-supported until the exact target has passed PCIe enumeration/resource assignment, AMDGPU binding, Vulkan workload, and (if claimed) KFD/HIP compute execution. Gaming/emulation claims require application-specific tests. Any CI or emulation evidence must be labelled as such.


## Licensing and provenance

**Status: inventory started; no root license has been adopted.** Apache-2.0 is proposed only for cleared VexRock-authored build tooling, diagnostics, tests, documentation and original image customization glue. The Armbian/Linux/U-Boot patch and Rockchip DDR inputs retain their upstream GPL/custom-agreement terms. See [LICENSING.md](LICENSING.md) and [THIRD_PARTY_INVENTORY.md](THIRD_PARTY_INVENTORY.md). Do not add bulk SPDX/REUSE metadata or package proprietary firmware before contributor rights and exact source/redistribution terms are confirmed.


## 2026-12-17 — Wine PE smoke follow-up

- [x] Change the guest smoke to invoke Ubuntu's `wine-stable` wrapper rather than directly launching the internal `/usr/lib/wine/wine64` binary; validate the `wineboot-stable` and `wineserver-stable` wrappers and explicitly create a `WINEARCH=win64` prefix.
- [x] Preserve the failed prefix and collect Wine loader diagnostics so a remaining `kernel32.dll` failure can be classified from the actual prefix and module-load trace.
- [x] Extend fixture tests to check wrapper use, 64-bit prefix selection, and diagnostic retention.
- [ ] Re-run the real FEX/Wine PE test on native ARM64 CI at the new immutable branch head. The wrapper correction is a hypothesis to test, not a demonstrated fix.


## 2026-12-18 — Additional OpenEra and Wine test gates

- [x] Keep the Wine wrapper for PE execution and parse the version token independently of Ubuntu's optional `wine32` warning.
- [x] Add VexRock Windows MSVC + C++ Core Check + Catch2 validation for the OpenEra local save-store candidate at immutable SHA `779a3589cece7f7d5df249ff6e1fda83609d6eea`.
- [ ] Run the new exact-head VexRock CI and resolve any OpenEra compilation/test failures.
- [ ] Re-run the native ARM64 Wine startup and built-in Windows PE test; only after both pass, continue to the OpenEra CLI `--help` launch. These are distinct gates.


## 2026-12-18 — OpenEra CLI Wine-prefix follow-up

- [x] Use `wine-stable` for the OpenEra CLI smoke rather than directly invoking the private loader binary.
- [x] Create and initialize a dedicated 64-bit prefix for the CLI launch; retain it on failure.
- [x] Add a fixture test covering wrapper use, prefix initialization, architecture/version markers, and CLI help output.
- [x] Validate presence of the guest's three Wine wrappers before staging OpenEra.
- [ ] Re-run the native ARM64 PE and OpenEra CLI smokes after all preceding Windows and Wine gates pass.
- [ ] Complete MSVC + C++ Core Check + Catch2 validation for OpenEra local save-store candidate `779a3589cece7f7d5df249ff6e1fda83609d6eea`.


## 2026-12-18 — OpenEra LDS instruction follow-up

- [x] Add `ds_wrap_rtn_b32` ring-buffer atomic lowering in the OpenEra RDNA2 translator.
- [x] Add translator coverage and DXC compilation through the existing test helper where DXC is available.
- [x] Add a dedicated VexRock Windows CI build/test job pinned to `50fa0b43297afb5fb52a1c052905154f3e79c219`.
- [ ] Pass MSVC + C++ Core Check + full Catch2 suite for OpenEra PR #5.
- [ ] Continue the remaining LDS instruction audit only after checking exact semantics and translator memory model.
- [ ] Keep the save-store candidate at its independent immutable pin `779a3589cece7f7d5df249ff6e1fda83609d6eea` while its compile gate is resolved.


## 2026-12-18 — Save-store file I/O follow-up

- [x] Replace unchecked pointer arithmetic in chunked file I/O with bounded `std::span::subspan` views.
- [x] Replace flagged signed/unsigned file-length casts with a same-width bit-preserving conversion after rejecting negative file sizes.
- [ ] Validate the updated save-store candidate `779a3589cece7f7d5df249ff6e1fda83609d6eea` with MSVC + C++ Core Check + Catch2.
- [ ] Keep the DS_WRAP_RTN_B32 test job pinned independently at `50fa0b43297afb5fb52a1c052905154f3e79c219`.


## 2026-12-18 — Parallel shader and FEX validation gates

- [x] Correct the DS_WRAP test's DS register-field encoding and guarded destination assertion.
- [x] Add the independent DS_ADD_RTN_F32 translator port and fixture.
- [x] Use POSIX syntax in all guest-shell Wine/PE/OpenEra CLI commands and statically check them with `sh -n`.
- [x] Remove the duplicate DS-wrap job key from the CI workflow and create one Windows candidate job per OpenEra port.
- [ ] Run the repaired exact-head workflow; validate save-store, DS_WRAP_RTN_B32, DS_ADD_RTN_F32, and existing OpenEra candidates independently.
- [ ] Pass FEX Wine 9 startup, then Windows-PE execution, then OpenEra CLI help as distinct gates.


## 2026-12-18 — SCID marker Core Check follow-up

- [x] Document and narrowly suppress the fixed-width SCID length conversion after the constructor's 128-byte validation bound.
- [ ] Re-run MSVC + C++ Core Check + Catch2 at `779a3589cece7f7d5df249ff6e1fda83609d6eea`.


## 2026-12-18 — DS_PERMUTE validation

- [x] Implement RDNA2 `ds_permute_b32` forward scatter with per-source EXEC filtering and active-destination writes.
- [x] Correct `ds_bpermute_b32` and `ds_permute_b32` to operate within independent 32-lane halves in wave64 mode.
- [x] Add wave32/wave64 translator tests and a separate Windows CI candidate job.
- [ ] Pass MSVC + C++ Core Check + Catch2 for OpenEra PR #7; compile HLSL with DXC when present.
- [ ] Validate all LDS candidate PRs with the same exact-head VexRock workflow.


## 2026-12-18 — Cleanup exception contract

- [x] Remove the inaccurate `noexcept` contract from best-effort cleanup while retaining internal exception containment.
- [ ] Re-run MSVC + C++ Core Check + Catch2 at `779a3589cece7f7d5df249ff6e1fda83609d6eea`.


## 2026-12-18 — LocalProfileStore integration

- [x] Add a persistent OpenEra-local profile catalog with stable UUIDv4 IDs.
- [x] Validate display labels and profile IDs before storage/path construction.
- [x] Persist explicit selected-profile state atomically.
- [x] Add Catch2 tests for persistence, enumeration, selection, validation, and corruption.
- [x] Add an independent VexRock Windows MSVC + C++ Core Check candidate job at `9c88d52a11056ac27f95bb262d3d5a87432d23ef`.
- [ ] Pass the new LocalProfileStore Windows build and Catch2 suite.
- [ ] Pass the updated LocalSaveStore candidate `1e96f5e11ca67b4e6504fe74de383ebcdde85016` and the updated DS_PERMUTE candidate `4b3c63b5177b630f09d7da184e482c32483d884e`.
- [ ] Integrate LocalProfileStore as the profile namespace provider for LocalSaveStore only after both PRs pass review and CI.


## 2026-12-18 — LDS subword and profile validation

- [x] Add persistent OpenEra-local profile creation, enumeration, retrieval, and explicit selection with identity boundaries kept separate from XUser.
- [x] Add LDS signed byte/short reads and atomic byte writes.
- [x] Add independent VexRock Windows MSVC + C++ Core Check + Catch2 jobs for LocalProfileStore and LDS subword access.
- [ ] Pass LocalProfileStore candidate `9c88d52a11056ac27f95bb262d3d5a87432d23ef`.
- [ ] Pass LDS subword candidate `b658f666fa6927e699de89db8d244639a52271cc`.
- [ ] Pass updated LocalSaveStore candidate `1e96f5e11ca67b4e6504fe74de383ebcdde85016`.
- [ ] Pass corrected DS_PERMUTE candidate `4b3c63b5177b630f09d7da184e482c32483d884e`.
- [ ] Once separate profile and save-store gates pass, plan their integration without conflating local profiles with Xbox identities.


## 2026-12-18 — LocalProfileStore follow-up

- [x] Make the pure hexadecimal profile-ID predicate `constexpr` per MSVC C++ Core Check.
- [ ] Re-run LocalProfileStore MSVC + C++ Core Check + Catch2 at `9c88d52a11056ac27f95bb262d3d5a87432d23ef`.


## 2026-12-18 — LDS D16 follow-up

- [x] Add D16 low/high masked reads for U8, I8, and U16 plus the D16 high byte-write form.
- [x] Test that the unselected destination half is preserved.
- [x] Update the VexRock Windows candidate pin to `0d10d71d7213c5ff818359a3c0c10ed40dbab0dd`.
- [ ] Pass MSVC + C++ Core Check + Catch2, with DXC shader compilation where available.


## 2026-12-18 — DS_PERMUTE follow-up

- [x] Remove obsolete `EmitDs` width local after explicitly implementing 32-lane half-wave indexing.
- [ ] Re-run MSVC + C++ Core Check + Catch2 at `4b3c63b5177b630f09d7da184e482c32483d884e`.


## 2026-12-18 — Unsigned LDS atomic follow-up

- [x] Implement 32-bit unsigned SUB/RSUB/INC/DEC with and without RTN.
- [x] Preserve the pre-operation value for RTN and avoid destination writes for non-RTN variants.
- [x] Add tests for exact INC/DEC boundary conditions and return behavior.
- [x] Add VexRock Windows CI job pinned at `1fc70eac285a60e64463a3753f9f61d2b55ddfb4`.
- [ ] Pass MSVC + C++ Core Check + Catch2 for the unsigned LDS atomic candidate.


## 2026-12-18 — DS_NOP coverage

- [x] Treat `ds_nop` as an explicit no-op in DS instruction translation.
- [x] Add it to the unsigned LDS atomic regression test.
- [ ] Validate candidate `1fc70eac285a60e64463a3753f9f61d2b55ddfb4` through Windows MSVC + C++ Core Check + Catch2.


## 2026-12-19 — OpenEra VIctory ports and VexRock rename

- [x] Use `HelaFaye/VexRock` as the canonical repository name and URL.
- [x] Update image-build origin validation to accept canonical HTTPS/SSH VexRock remotes and reject the legacy pre-rename slug.
- [x] Add OpenEra shader-cache single-flight/torn-entry hardening; its Windows MSVC + C++ Core Check + Catch2 candidate passed.
- [x] Add VOP3 `v_cmpx` EXEC regression coverage; its Windows candidate passed.
- [x] Add the XAsync completion lifetime fix; its Windows candidate passed.
- [x] Add the wave32 logical-subwave and null analytics output regression candidates.
- [x] Add separate immutable Windows candidate jobs for OpenEra PRs #14 and #15; exact-head results are pending.
- [x] Confirm exact-head VexRock run [#50467472835](https://github.com/HelaFaye/VexRock/actions/runs/50467472835) passed the Windows OpenEra candidate jobs then wired for PRs #1–13, both shell matrices, workflow lint, and Armbian board metadata.
- [x] Add a dedicated VexRock Windows MSVC + C++ Core Check + Catch2 job for OpenEra PR #16 at immutable SHA `49418e648eee82ad6bb4ef6d038e353519da0233`.
- [ ] Pass the OpenEra PR #16 `DS_MSKOR_B32`/`DS_MSKOR_RTN_B32` candidate through Windows MSVC + C++ Core Check + Catch2; compile generated HLSL with DXC when available.
- [x] Add a separate VexRock Windows MSVC + C++ Core Check + Catch2 job for OpenEra PR #17 at immutable SHA `357b98c1a9f74e4f52ce4a4bfeb6e858c222eb54`.
- [ ] Pass the OpenEra PR #17 `DS_CMPST_B32`/`DS_CMPST_RTN_B32` candidate through Windows MSVC + C++ Core Check + Catch2; compile generated HLSL with DXC when available.
- [x] Add a dedicated VexRock Windows MSVC + C++ Core Check + Catch2 job for OpenEra PR #18 at immutable SHA `674b540d77b9df7b6cf1eb80e294993a03341372`.
- [ ] Pass the OpenEra PR #18 `DS_WRITE_B8`/`DS_WRITE_B16` candidate through Windows MSVC + C++ Core Check + Catch2; compile generated HLSL with DXC when available.
- [x] Add a dedicated VexRock Windows MSVC + C++ Core Check + Catch2 job for OpenEra PR #19 at immutable SHA `2e99dbd9c5bad4f85e71fc7432099198624c1b88`.
- [ ] Pass the OpenEra PR #19 `DS_READ_I8/U8/I16/U16` and D16 candidate through Windows MSVC + C++ Core Check + Catch2; compile generated HLSL with DXC when available.
- [x] Add a dedicated VexRock Windows MSVC + C++ Core Check + Catch2 job for OpenEra PR #20 at immutable SHA `0a74ba811cefc1b5f57ad17e8102dead064fd269`.
- [ ] Pass the OpenEra PR #20 `DS_SUB_U32`/`DS_SUB_RTN_U32` candidate through Windows MSVC + C++ Core Check + Catch2; compile generated HLSL with DXC when available.
- [x] Refresh the VexRock DS_MSKOR Windows job to the corrected OpenEra PR #16 head `984d6a088b33499ef56aeb0cf7468bfc7a72a15d` (raw DS register indices and invalid-operand guards).
- [ ] Pass the refreshed OpenEra PR #16 candidate through Windows MSVC + C++ Core Check + Catch2.
- [x] Add a dedicated VexRock Windows MSVC + C++ Core Check + Catch2 job for OpenEra PR #21 at immutable SHA `238f50e9ebc929c7ce2140fad523becd78a451a9`.
- [ ] Pass the OpenEra PR #21 `DS_RSUB_U32`, `DS_INC_U32`, `DS_DEC_U32` and `_RTN` candidate through Windows MSVC + C++ Core Check + Catch2.
- [ ] Rerun the real ARM64 FEX/Wine Windows-PE smoke after exporting `WINEDLLDIR0`/`WINEDLLDIR1` for PE builtin lookup and `WINEDLLPATH` for Unix builtin libraries.
- [ ] Only after the Windows-PE smoke passes, rerun OpenEra CLI `--help` under FEX + Wine. This still proves process startup only.
- [ ] Keep MI50 physical hardware, Vulkan/D3D12/VKD3D-Proton, authorized GameCore title input, and GTA VI compatibility as independent unqualified gates.


## 2026-12-19 — ARM64 Windows compatibility landscape and handoff

- Added [`docs/ARM64-COMPATIBILITY-LANDSCAPE.md`](ARM64-COMPATIBILITY-LANDSCAPE.md) to compare Highball, Hangover, CrossOver ARM64 Linux, FEX, Box64, Winlator, and SBC gaming distributions. These projects overlap only parts of this work; none of the projects reviewed is a drop-in replacement for VexRock's RK3588/MI50 platform or OpenEra's Xbox Series X|S GameCore runtime.
- Added [`docs/HANDOFF-2026-12-19.md`](HANDOFF-2026-12-19.md) with immutable PR heads, exact CI results, limitations, review order, and next actions.
- VexRock PR #20 (focused FEX/Wine validation) is at head `4a5bed3536588aac6be7721a8ef27af6d301e6f0`. Its general shell/metadata CI [#50526905998](https://github.com/HelaFaye/VexRock/actions/runs/50526905998) passed on both x86-64 and ARM64. Focused workflow [#50526906029](https://github.com/HelaFaye/VexRock/actions/runs/50526906029) is in progress; its Windows x64 build is the active prerequisite. It pins OpenEra `e8bfac353779d4bb6e95e1916d9599f379332912`, so it does not yet exercise OpenEra PR #23's newer `62ac30b9d691bf2f9aef8ad548c4d0ce5d9762cb`.
- The PR #20 relative Z-drive target `../../..` is a diagnostic experiment. The prior exact-head run [#50524623273](https://github.com/HelaFaye/VexRock/actions/runs/50524623273) failed in the script's Z-drive path preflight (`stat` returned ENOENT) before Wine prefix initialization; it is not evidence that Windows PE execution itself failed on that head.
- VexRock PR #19 platform integration head remains `d50b746f0f72e22b01e22a076a564651a3152701`. General CI [#50521540281](https://github.com/HelaFaye/VexRock/actions/runs/50521540281) failed at the dependent FEX/Wine PE gate and skipped the OpenEra CLI stage. Its Windows aggregate build, board metadata, workflow lint, and x86-64/ARM64 script matrices passed. The pinned AMDGPU/KFD cross-build [#50521540261](https://github.com/HelaFaye/VexRock/actions/runs/50521540261) completed successfully; pinned Armbian profile and read-only DDR extraction checks passed. These are cross-build/static/script results, not a physical Orange Pi boot or MI50 runtime result.
- Parallel implementation research: add a separate feasibility spike for native ARM64 Wine/ARM64EC with FEX modules (Hangover is the strongest open Linux ARM64 analogue). Keep the current x86-64 FEX guest + x86-64 Wine path intact until both are compared on the target. Do not mark ARM64EC Wine available until an AArch64 Wine build is actually produced and tested with the matching FEX modules.
- Keep the release evidence ladder separate: x86-64 Windows build; FEX Linux guest command; Wine loader version; Windows PE process execution; OpenEra CLI process startup; Vulkan device enumeration; a real Vulkan workload; D3D12/VKD3D-Proton feature qualification; GameCore API/runtime; physical RK3588/MI50 qualification; lawful title input and title behavior. No gate implies the next.


## 2026-12-21 — synchronized integration baseline and next gates

The aggregate PR #19 now includes current VexRock `main` at `3d64e6d2a0a2bb4d24b66dc9644a04524862f511` as its second merge parent. Candidate head: `247763bca14b9fca64377f96d7e88a60d102a67c`; compare status: 374 ahead / 0 behind. Production `main` remains unchanged.

The focused FEX/Wine PR #20 was also forward-synchronized with PR #19. Its exact head is `e19e1a23addbb816910de64938065973365b88b5`, 42 ahead / 0 behind its current base. This sync did not change the PE helper. The latest source-equivalent test failed before Wine prefix initialization because `dosdevices/z:` could not read the package DLLs even though the direct package paths worked. Do not count this as a Windows PE launch.

Ordered next steps:
1. Finish and inspect exact-head VexRock aggregate CI [#50765935459](https://github.com/HelaFaye/VexRock/actions/runs/50765935459), pinned kernel build [#50765935425](https://github.com/HelaFaye/VexRock/actions/runs/50765935425), and DDR audit [#50765935490](https://github.com/HelaFaye/VexRock/actions/runs/50765935490).
2. Diagnose FEX guest-root mapping by comparing direct guest paths, the physical RootFS path and the prefix Z: symlink's resolved host path. Add a minimal deterministic FEX path-resolution regression before changing Wine lookup policy. Preserve the direct package-file checks and require the real `cmd.exe /c ver` Windows banner before proceeding to OpenEra CLI help.
3. After the MI50 PR #23 exact-head standard CI passes, open a focused VexRock shared-core pin update from `d3c9f9a9...` to the reviewed immutable MI50 candidate. Re-run platform-core, kernel and image-customizer gates.
4. Keep full Armbian image build, physical boot, PCIe/BAR, AMDGPU/KFD, Vulkan, HIP, Proton/VKD3D-Proton and application-specific validation distinct. No hardware/game compatibility claim is earned by the current software CI.

## 2026-12-21 — OpenEra CLI staging

The remaining PR #20 failure was OpenEra staged under guest `/tmp`, which FEXBash maps to the host. Staging now uses the extracted RootFS `/opt/vexrock-openera`, entered by its host path (FEX resolves the guest `/opt` path for lookups but not `chdir`), with a pre-Wine probe of the same operations and the PE smoke's `Z:` mapping (see PROGRESS). The OpenEra build for this path also links the release DLL runtime. Exact-head runs at `9fb80084` passed through `OPENERA_CLI_HELP=passed`. Next: integrate PR #20 into PR #19 and rerun aggregate CI.
