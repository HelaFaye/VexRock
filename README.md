# VexRock — Orange Pi 5 Plus + Radeon-flashed MI50 Armbian

This repository is intended to hold a reproducible Armbian image recipe for an Orange Pi 5 Plus (RK3588, 16 GB) paired with an AMD Instinct MI50 32 GB accelerator through an M.2-to-OCuLink PCIe connection.

**Current status: the fork-local FEX ARM64 artifact and its hosted ARM64 guest/Wine/Windows-PE/OpenEra CLI smoke path are validated; no complete VexRock image or physical Orange Pi 5 Plus + MI50 qualification has been completed.** The repository contains read-only hardware diagnostics, pinned `mi50-arm` integration, a guarded Ubuntu Resolute ARM64 gaming layer, per-user x86-64 FEX guest provisioning, tests, and GitHub Actions checks. Windows Wine is not installed by the image build; a gaming user can explicitly run `vexrock-install-guest-wine` inside the writable x86-64 guest. Proton and VKD3D-Proton remain uninstalled. No bootable image or physical MI50 qualification is claimed.

## Target architecture

- Board: Orange Pi 5 Plus, RK3588, 16 GB RAM.
- Accelerator: Radeon-flashed AMD Instinct MI50 32 GB, Vega 20 / gfx906.
- Link: board M.2 PCIe connection to OCuLink adapter/cabling and externally powered GPU.
- OS/build framework: Armbian. Current upstream board metadata advertises `current`, `edge`, and `vendor` kernel targets. `vendor` is the working candidate; release selection is being updated against current published images rather than retaining the older Noble handoff assumption.
- Intended workloads: desktop gaming/emulation and GPU-accelerated inference, with CPU fallback.

## Shared MI50 platform core

VexRock is built on the shared [mi50-arm platform core](https://github.com/HelaFaye/mi50-arm). The core owns RK3588/MI50 hardware enablement, kernel/AMDGPU/KFD integration, PCIe coherency handling, firmware, and the reusable platform base. VexRock owns the downstream gaming distribution: desktop packages, FEX/Wine/Proton, VKD3D-Proton, controller/input integration, launchers, and game-specific configuration.

The dependency is pinned as the `platform/mi50-arm` git submodule at `860b28c9b6d26568b7688f8132d7f7f566206b2d`, mi50-arm `main` after mi50-arm PRs #26 (Armbian framework `3342199` and Linux 6.18.70) #27 (reuse a ROCm prefix built under the previous Armbian ref), #28 (patch mode retires the staged CAN/HDMI workarounds) and #29 (no machine-specific default volume) merged on 2026-12-24, on top of PRs #23–#25 (combined platform candidate, hash-verified downstream payloads, notice-bundle fix). That pin contains the verified-payload API the VexRock build needs to stage the fork-built FEX runtime. A published-image RK3588 QEMU run of an earlier core image (`448b0c8`) reached the serial login marker but logged Rockchip HDMI/DRM synchronous external aborts; that is emulator evidence, not a physical-board or display result. See [the platform-core contract](docs/PLATFORM-CORE.md). Do not copy the core's kernel patches or create a second AMDGPU/KFD stack in VexRock.

## Engineering gates

1. Confirm exact board PCIe controller, lane width, link speed, firmware configuration, and resource windows.
2. Prove reliable MI50 enumeration and BAR assignment through the complete adapter/cable chain.
3. Prove kernel AMDGPU binding and stable DRM operation on AArch64.
4. Test Vulkan separately from KFD/ROCm/HIP; neither implies the other.
5. Validate each gaming/emulation application and inference backend independently.
6. Produce a reproducible Armbian image and publish its source pins, build manifest, checksums, and test evidence.

See [the technical audit](docs/TECHNICAL-AUDIT.md), [the plan](docs/PLAN.md), and [progress](docs/PROGRESS.md).

## Important constraints

- A PCIe x4 electrical link is not proof that the host can allocate every BAR/resource the MI50 requires.
- The MI50 is a server accelerator; external power and cooling must be engineered independently of the SBC.
- ROCm support on ARM64 must not be inferred from AMDGPU driver compilation or PCIe enumeration.
- VBIOS flashing and proprietary/copyrighted game payload provisioning are explicitly outside the automated image build.
- CI, cross-compilation, and emulation are not substitutes for testing on the actual Orange Pi 5 Plus and exact MI50 card.

## Continuous integration

The GitHub Actions workflow in `.github/workflows/ci.yml` runs on x64 and native ARM64 GitHub-hosted runners. It performs Bash syntax checks, ShellCheck, diagnostic-collector smoke tests, board-metadata validator tests, and actionlint validation. A scheduled job also rechecks the current upstream Armbian Orange Pi 5 Plus board configuration at a recorded commit SHA.

These checks validate scripts and upstream metadata; they do not build a bootable Armbian image or emulate the RK3588 PCIe root complex. GitHub's standard runners expose 14 GB of storage, while Armbian documents roughly 50 GB of free disk for builds, so a full image build is not placed on the standard runner path.

## Build status

The production entry point is \`bash scripts/build-vexrock-image.sh\`, which validates the pinned shared-core checkout and delegates kernel/AMDGPU/KFD/firmware/ROCm work to \`mi50-arm\`. The core builder requires at least 24 GiB RAM and 120 GiB free persistent storage for a full \`all\` build; run \`bash scripts/build-vexrock-image.sh all --check-only\` before \`bash scripts/build-vexrock-image.sh all\`. The current VexRock core pin is \`860b28c9b6d26568b7688f8132d7f7f566206b2d\`, which contains the generic verified-payload API from mi50-arm PR #24; the production wrapper still fails closed if a pinned core lacks it. The fork-local FEX source lock is \`HelaFaye/FEX@b0cd8f7f6aea0e570b77545a6bad33e9aa93860b\` (artifact from FEX \`main\` push run [#51391616080](https://github.com/HelaFaye/FEX/actions/runs/51391616080)); its runtime source and artifact job are identical to the previous pin \`153aac2\`, whose artifact was built by push run [#51031658709](https://github.com/HelaFaye/FEX/actions/runs/51031658709); that archive's SHA-256 is \`1024844a1ff1b5ab9ab238ab0e0a15c1cecdd7bf3dd2b00ff2295ecd6662b44d\`, verified by VexRock's exact-head hosted ARM64 job [#51214934874](https://github.com/HelaFaye/VexRock/actions/runs/51214934874), which then passed the x86-64 guest, Wine 9.0, Windows \`cmd.exe\` PE and OpenEra CLI \`--help\` smokes. The previous pin \`6ef390c\` has the same code (\`153aac2\` adds only a design-doc change); its artifact was fetched and validated by VexRock's exact-head hosted ARM64 job [#51003096887](https://github.com/HelaFaye/VexRock/actions/runs/51003096887) and used to start the x86-64 Ubuntu 24.04 guest, Wine 9.0, Wine's built-in Windows \`cmd.exe\` PE (Windows 10.0.19043 banner), and OpenEra CLI \`--help\`. The FEX artifact manifest records tests that were not run because the self-hosted FEX RootFS runner is not configured; this smoke path is not a complete FEX qualification. No full VexRock image, physical board boot, MI50 PCIe/BAR, AMDGPU/KFD, Vulkan/HIP, D3D12, Proton, GameCore, or game compatibility is claimed. The old \`scripts/build-image.sh\` and \`.github/workflows/kernel-config.yml\` are manual-only legacy experiments, not production build paths. Per-user x86-64 guest provisioning and guest Wine installation remain separate from image assembly.


The project and canonical GitHub repository are **VexRock**: [github.com/HelaFaye/VexRock](https://github.com/HelaFaye/VexRock). Licensing scope and upstream provenance are tracked in [docs/LICENSING.md](docs/LICENSING.md) and [docs/THIRD_PARTY_INVENTORY.md](docs/THIRD_PARTY_INVENTORY.md). No root license has been adopted.


## Current integration gate status

The latest exact-head integration run [#51003096887](https://github.com/HelaFaye/VexRock/actions/runs/51003096887) passed the Windows x64 OpenEra build/CTest, x86-64 and native ARM64 shell/script matrices, board metadata, workflow lint, and the native ARM64 FEX/Wine/PE/OpenEra CLI job. The native ARM64 job used the exact locked fork artifact and reported \`FEX_GUEST_ARCH=x86_64\`, \`WINE_GUEST_VERSION=wine-9.0\`, \`WINDOWS_PE_BANNER=Microsoft Windows 10.0.19043\`, and \`OPENERA_CLI_HELP=passed\`. This proves generic guest/Windows process startup on a hosted ARM64 runner only; it does not prove target-board behavior or D3D12/GameCore/title compatibility. The MI50 QEMU validation workflow previously booted a separately published image (source commit \`448b0c8347d6185b788f4e785c699dff71d9b566\`, raw SHA-256 \`a5e82f47ff7698b56a2b32eac1474fa9e72e06c1aadbd4563214acd4a420f610\`), not the current PR candidate. It reached a serial login marker but logged synchronous external aborts in the Rockchip HDMI/DRM initialization path; the result is not display qualification or physical Orange Pi evidence.
