# Shared MI50 platform core

## Ownership boundary

VexRock is the downstream Orange Pi 5 Plus gaming distribution. It is built on the shared `mi50-arm` platform core; it must not fork or duplicate the common RK3588/MI50 hardware enablement.

- **`mi50-arm` owns the shared core:** RK3588/MI50 kernel and AMDGPU/KFD integration, PCIe non-coherency handling, shared diagnostics, firmware/ROCm/HIP integration, and the reusable Armbian platform base.
- **VexRock owns the gaming distribution:** desktop and gaming package composition, FEX/Wine/Proton, VKD3D-Proton, controller/input integration, launchers, per-game configuration, and release packaging on top of the core.
- **VexRock owns gaming compatibility:** gaming-specific FEX/Wine/Proton integration, Vulkan and Direct3D translation, controller/input support, per-title configuration, and GTA VI compatibility work. Keep any shared hardware or driver fix in `mi50-arm` and consume it through the pinned core.

`Carbide` is a separate hardened distribution built on `mi50-arm`; it owns Proxmox VE integration, deployment hardening, and serving policy. `OmniCortex` independently owns the AI workbench integrated into Carbide. Neither is a VexRock dependency, and VexRock must not absorb their distribution or AI-workbench responsibilities. This describes repository ownership, not a claim that every repository directly depends on every other one.

Shared kernel, firmware, coherency, and ROCm changes belong in `mi50-arm` first. VexRock should consume them through this immutable gitlink. Do not copy patches or rebuild a second AMDGPU/KFD stack here.

## Current source pin

| Input | Value |
|---|---|
| Submodule path | `platform/mi50-arm` |
| Repository | `https://github.com/HelaFaye/mi50-arm.git` |
| Pinned commit | `860b28c9b6d26568b7688f8132d7f7f566206b2d` |
| Lock file | `userpatches/config/platform-core.lock` |
| Git submodule declaration | `.gitmodules` |

VexRock pins mi50-arm commit `860b28c9b6d26568b7688f8132d7f7f566206b2d`, mi50-arm `main` after the 2026-12-24 merges of PR #26, which moves the Armbian framework to `3342199` and the kernel to Linux 6.18.70 and retires the CAN and rk3588-1302 HDMI workarounds, and PR #27, which keeps an existing ROCm prefix built under the previous Armbian ref reusable when its input digest matches, then PRs #28 and #29 (patch mode retires the staged CAN/HDMI workarounds; MI50_VOLUME has no machine-specific default). Before that, the pin `48c9b33288070cfda133851d18bb1c9cd6cc845b` followed the 2026-12-23 merges of PR #23 (the combined platform candidate, which moves `main` to Linux 6.18.68), PR #24 (the generic hash-verified downstream payload API) and PR #25 (the notice bundle now finds the patched, root-owned Armbian kernel worktree). The previous pin `d3c9f9a9ef7ceccf6d2a4fccdd26c2fc3874a052` is an ancestor; the range adds only QEMU-harness, CI and documentation changes plus the payload API. The QEMU run [#50950349835](https://github.com/HelaFaye/mi50-arm/actions/runs/50950349835) booted a previously published image from commit `448b0c8347d6185b788f4e785c699dff71d9b566`, reached the serial login marker, and logged Rockchip HDMI/DRM synchronous external aborts. It is not proof of this pin or of the display path.

CI checks out the submodule at the gitlink SHA and runs `tests/test-platform-core.sh`, which compares the submodule configuration, lock file, gitlink object, and checked-out commit. A gitlink pin alone does not build an image or prove hardware operation.

## Image composition: current limitation

The selected `mi50-arm` revision already provides the shared Resolute platform image builder and MI50 base-image customizer. That base image is a core platform image, not a VexRock gaming release. It does not include the VexRock gaming layer or prove Orange Pi/MI50 hardware operation.

The current core branch contains the six-field downstream customization contract. It validates the downstream ID, clean Git checkout, exact origin URL, immutable commit SHA, tracked relative hook path, and SHA-256; it stages and invokes the hook after the MI50 core customizer and records the hook identity in the image manifest. VexRock's `scripts/vexrock-customize-image.sh` is now implemented and exercised by its exact-head CI. The generic hash-verified payload interface (all-or-none path/name/SHA-256 values) merged in mi50-arm PR #24 and is in the current pin. `scripts/build-vexrock-image.sh` still checks that the pinned core provides the API and rejects a full build otherwise, rather than omitting FEX. The core retains kernel, AMDGPU/KFD, firmware, PCIe coherency, and ROCm/HIP ownership.

The VexRock downstream consumer is `scripts/vexrock-customize-image.sh`. Its image package set includes Ubuntu Resolute ARM64 gaming diagnostics and prerequisites (`mesa-vulkan-drivers`, `squashfs-tools`, `vulkan-tools`, `vulkan-validationlayers`, `xwayland`, and `gamemode`), plus `vexrock-runtime-check` and `vexrock-setup-fex-rootfs`. It no longer installs FEX host packages from the upstream FEX PPA: the host runtime is supplied only by the exact `HelaFaye/FEX` artifact through the generic hash-verified shared-core payload contract. The current VexRock core pin contains that contract, so the production wrapper no longer blocks the full image build on it. The guest setup command is invoked by the gaming user (without sudo), downloads the catalogued Ubuntu 24.04 x86-64 SquashFS guest, checks FEX's XXH3-64 catalog hash, extracts it with `unsquashfs` into a writable `RootFS/Ubuntu_24_04/` directory, and updates that user's FEX `Config.json` to select the directory while preserving other settings. This remains a per-user provisioning action after image creation, not an image-build-time download. Guest Wine/Proton, VKD3D-Proton, Steam and game payloads remain uninstalled during image assembly.

The old Resolute FEX PPA package index was inspected during early prototyping, but it is not part of the current FEX host-runtime delivery path and no PPA fallback is permitted. The supported binary is the exact fork-built ARMv8.0 artifact at `HelaFaye/FEX@b0cd8f7f6aea0e570b77545a6bad33e9aa93860b` (FEX workflow [#51391616080](https://github.com/HelaFaye/FEX/actions/runs/51391616080), artifact ID `17689036198`). Its runtime source and artifact job match the previous pin `153aac2`, whose build is recorded in FEX workflow [#51031658709](https://github.com/HelaFaye/FEX/actions/runs/51031658709), artifact ID `17537000955`, archive SHA-256 `1024844a1ff1b5ab9ab238ab0e0a15c1cecdd7bf3dd2b00ff2295ecd6662b44d` (verified by VexRock job [#51214934874](https://github.com/HelaFaye/VexRock/actions/runs/51214934874)). For the previous pin `6ef390c` (same code), VexRock's exact-head hosted ARM64 job [#51003096887](https://github.com/HelaFaye/VexRock/actions/runs/51003096887) fetched and verified the artifact. The build manifest records FEX tests requiring the self-hosted RootFS runner that were not run. FEX's official RootFS catalog publishes Ubuntu 24.04 x86-64 SquashFS at `https://rootfs.fex-emu.gg/Ubuntu_24_04/2026-08-11/Ubuntu_24_04.sqsh` with catalog XXH3-64 hash `3517e0e5ea25a473`. `scripts/vexrock-setup-fex-rootfs.sh` downloads that catalogued image to the invoking user's FEX `RootFS` data directory, validates it using `FEXRootFSFetcher`'s XXH3-64 implementation, extracts it into a writable `RootFS/Ubuntu_24_04/` directory, and selects it in the user's FEX `Config.json`. The compressed archive is retained for `--check` revalidation; `--status` checks the extracted tree/config without rehashing the archive. The setup command refuses root execution, Steam compatibility contexts, bad hashes, malformed configuration, invalid existing guest directories, and silent replacement of an invalid archive. Fixture tests mock download/hash/extraction/config changes; the hosted ARM64 integration job additionally provisioned and executed the guest. That hosted result is not physical Orange Pi qualification.

VexRock also installs `vexrock-fex-guest-chroot` and `vexrock-install-guest-wine`. The former uses the official `chroot.py` path for safe guest package changes (FEXBash is not a package-management chroot); it verifies host dependencies, refuses stale mounts, and preserves the guest command's exit status. The latter, when explicitly run by the gaming user, installs Ubuntu 24.04 amd64 `wine64=9.0~repack-4build3` and `wine64-preloader=9.0~repack-4build3` inside the x86-64 guest and verifies the installed loader using `dpkg-query`. This is a fallback baseline for a Windows x64 process under full x86-64 FEX translation. Exact-head hosted ARM64 CI [#51003096887](https://github.com/HelaFaye/VexRock/actions/runs/51003096887) used the locked fork artifact and actual x86-64 guest, installed Wine 9.0, executed its built-in Windows `cmd.exe` PE (banner `Microsoft Windows 10.0.19043`), and launched the OpenEra CLI `--help` path. Shell fixtures still mock FEXBash for deterministic failure testing; the separate integration run is the real hosted ARM64 smoke evidence. This is not Proton and does not qualify VKD3D-Proton, D3D12/GameCore, the Orange Pi hardware, or any title.

The current VexRock integration installs the locked ARMv8.0 FEX host artifact from `HelaFaye/FEX`; it does not install the old upstream FEX PPA or an ARM64 Wine runtime. The supported Windows experiment is a separately provisioned x86-64 Ubuntu guest with Wine installed inside that guest. Exact-head hosted ARM64 CI passed x86-64 guest startup, Wine 9.0, built-in Windows PE `cmd.exe`, and OpenEra CLI `--help`; this proves generic process startup only. Native ARM64EC/WoW64 remains a separate experimental route and must not be conflated with the x86-64 guest. Keep Proton/VKD3D-Proton and GameCore/D3D12 qualification separate; do not install or claim them from the current evidence.

VKD3D-Proton's driver requirements include Vulkan 1.3, one million update-after-bind descriptors for each applicable descriptor type, the descriptor-indexing features, `samplerMirrorClampToEdge`, `shaderDrawParameters`, `VK_EXT_robustness2`, and `VK_KHR_push_descriptor`. Mesh shaders additionally require `VK_EXT_mesh_shader`. None of these device capabilities is qualified for the physical MI50 on RK3588. The first downstream customizer is not proof of Vulkan functionality or a completed gaming image.

References: [FEX 2612 release notes](https://fex-emu.com/FEX-2612/), [FEX ARM64EC guide](https://wiki.fex-emu.com/index.php/Development:ARM64EC), [Ubuntu Noble amd64 `wine64` package](https://packages.ubuntu.com/en/noble/amd64/wine64), [Ubuntu Noble amd64 `wine64-preloader` package](https://packages.ubuntu.com/noble/amd64/otherosfs/wine64-preloader), [Ubuntu `libwine` dependencies](https://packages.ubuntu.com/en/noble/amd64/libwine), [FEX supported distributions and prerequisites](https://github.com/FEX-Emu/FEX#prerequisites), [FEX x86-64 RootFS quick start](https://github.com/FEX-Emu/FEX#quick-start), [Valve Proton ARM64 build note](https://github.com/ValveSoftware/Proton#arm64-builds), [VKD3D-Proton driver requirements](https://github.com/HansKristian-Work/vkd3d-proton#drivers), [VKD3D-Proton mesh shader requirement](https://github.com/HansKristian-Work/vkd3d-proton/blob/master/CHANGELOG.md).

## Build the VexRock image through the core

The supported VexRock build entry point is `bash scripts/build-vexrock-image.sh`. It verifies the clean VexRock checkout and exact `platform/mi50-arm` gitlink, computes the tracked customizer SHA-256, exports the six downstream source-identity fields, and delegates to the core's `run-mi50-resolute-image-local.sh`. The wrapper does not build or patch a separate kernel/AMDGPU/KFD/ROCm stack.

From a clean, committed VexRock checkout with its submodule initialized and a large external x86-64 Linux build volume:

```bash
MI50_BUILDER_ROOT=/path/to/large-volume/mi50-builder \
  bash scripts/build-vexrock-image.sh all --check-only
```

After preflight succeeds, build:

```bash
MI50_BUILDER_ROOT=/path/to/large-volume/mi50-builder \
  bash scripts/build-vexrock-image.sh all
```

The full build downloads the locked FEX Actions artifact. GitHub serves artifact zips only to authenticated requests, so either export a token with Actions read access as `GH_TOKEN`, or, without a token or the GitHub CLI, download the zip from the FEX run page in a signed-in browser and pass its path:

```bash
MI50_BUILDER_ROOT=/path/to/large-volume/mi50-builder \
VEXROCK_FEX_ARTIFACT_ZIP=/path/to/fex-arm64-armv8.0-<commit>.zip \
  bash scripts/build-vexrock-image.sh image
```

The fetcher still looks up the successful run and artifact anonymously, requires the local zip's SHA-256 to equal the digest GitHub publishes for that artifact, and then applies the same archive checksum, manifest and license checks as a token download.

Use `image` instead of `all` only when the pinned core's validated cross-built ROCm prefix already exists under the selected builder root. The core runner enforces its own resource requirements (at least 24 GiB RAM and 120 GiB free space for `all`; 50 GiB for `image`), Armbian/Docker prerequisites, source pins, and sudo checks. The wrapper deliberately does not expose publication.

The wrapper is covered by shell tests and exact-head CI, but no VexRock image has yet been built through it. The core-pin update to `71efc86` removed the last source-side block (the verified-payload API from mi50-arm PR #24); a full image build has not yet been run. The resulting image still needs a boot on the exact Orange Pi 5 Plus, PCIe/BAR and AMDGPU bring-up, Vulkan feature and workload tests, and then application-specific FEX/Wine validation. Proton/VKD3D-Proton, D3D12/GameCore and physical hardware remain unqualified. Do not build a second kernel/AMDGPU stack here.

Do not merge the existing VexRock PR #10 pinned vendor-kernel baseline as the MI50 platform base without reconciling it with this core. PR #10 selects a separate RK35xx vendor kernel source and its own AMDGPU/KFD config path; independently enabling those alongside the core would create competing kernel/driver ownership and patch provenance.

## GTA VI Xbox Series X|S downstream validation

The intended target is the local Xbox Series X|S GameCore edition, not a Windows PC release. Microsoft distinguishes console XVC packages from PC MSIXVC packages. The current FEX guest + Wine + Windows-PE smoke is generic Windows-PC groundwork only; it does not execute Xbox GameCore titles.

The current public runtime candidate is [OpenEra](https://github.com/PlutonusDev/OpenEra), audited at commit `4512c123b1c4330e91daa361ebd2cc5c04b63573`. It is a GPL-3.0 Windows x64 GameCore compatibility layer in early development, with incomplete console APIs and D3D12.x translation. It requires an already-unpacked title folder and supports only unencrypted XVC metadata; encrypted package support/decryption are explicitly out of scope. Keep it external and follow its clean-room rules. See [docs/GTA-VI-FEASIBILITY.md](GTA-VI-FEASIBILITY.md) for the audited API gaps, platform mismatches, upstream CI evidence and ordered gates.

The next CI experiment is deliberately narrow: build the pinned OpenEra source with its supported Windows x64 toolchain, then run the resulting CLI `--help` / `--version` under Wine inside the FEX x86-64 guest on a native ARM64 runner. This can establish whether the Windows runtime process starts through FEX/Wine; it cannot establish title loading, GameCore services, graphics, package support, or GTA VI execution. The experiment must not use game content.

Only proceed to an original synthetic GameCore PE test if the CLI experiment passes and its test interface is verified. A lawful, supported unpacked-title input path is a separate prerequisite. Do not implement retail XVC decryption, key extraction or package bypass, and do not put proprietary game packages, assets, keys, dumps or console data in Git or CI.

The hardware gate remains unchanged: validate PCIe/BAR resources, AMDGPU/DRM binding and firmware, RADV Vulkan enumeration and real Vulkan workloads on the exact Orange Pi 5 Plus + MI50. Then measure the D3D12/VKD3D-Proton/Vulkan feature path on MI50 gfx906. OpenEra's RDNA2 shader recompiler and Windows desktop D3D12 backend do not establish that this Linux/MI50 route works.

Cloud streaming is a distinct remote-play option, not local execution on RK3588/MI50. All game packages, binaries, assets, dumps, shader caches, screenshots and recordings remain outside Git and CI. Report upstream Windows CI, ARM64-hosted FEX/Wine CI, emulation and physical hardware results separately.
