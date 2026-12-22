# VexRock — Orange Pi 5 Plus + Radeon-flashed MI50 Armbian

This repository is intended to hold a reproducible Armbian image recipe for an Orange Pi 5 Plus (RK3588, 16 GB) paired with an AMD Instinct MI50 32 GB accelerator through an M.2-to-OCuLink PCIe connection.

**Current status: CI and diagnostic foundation; no image build yet.** The repository was empty when work began. It now contains engineering documentation, read-only hardware diagnostics, an upstream Armbian board-metadata validator, tests, and GitHub Actions checks. There are still no kernel patches, image customization scripts, image artifacts, or hardware qualification results. Nothing here claims a bootable or GPU-qualified image.

## Target architecture

- Board: Orange Pi 5 Plus, RK3588, 16 GB RAM.
- Accelerator: Radeon-flashed AMD Instinct MI50 32 GB, Vega 20 / gfx906.
- Link: board M.2 PCIe connection to OCuLink adapter/cabling and externally powered GPU.
- OS/build framework: Armbian. Current upstream board metadata advertises `current`, `edge`, and `vendor` kernel targets. `vendor` is the working candidate; release selection is being updated against current published images rather than retaining the older Noble handoff assumption.
- Intended workloads: desktop gaming/emulation and GPU-accelerated inference, with CPU fallback.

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
- Future VexRock releases that package FEX must build it from the maintained [HelaFaye/FEX](https://github.com/HelaFaye/FEX) fork at an immutable, validated commit. The current repository does not yet contain FEX packaging or an image build entrypoint; see [the implementation plan](docs/PLAN.md).
- VBIOS flashing and proprietary/copyrighted game payload provisioning are explicitly outside the automated image build.
- CI, cross-compilation, and emulation are not substitutes for testing on the actual Orange Pi 5 Plus and exact MI50 card.

## Continuous integration

The GitHub Actions workflow in `.github/workflows/ci.yml` runs on x64 and native ARM64 GitHub-hosted runners. It performs Bash syntax checks, ShellCheck, diagnostic-collector smoke tests, board-metadata validator tests, and actionlint validation. A scheduled job also rechecks the current upstream Armbian Orange Pi 5 Plus board configuration at a recorded commit SHA.

These checks validate scripts and upstream metadata; they do not build a bootable Armbian image or emulate the RK3588 PCIe root complex. GitHub's standard runners expose 14 GB of storage, while Armbian documents roughly 50 GB of free disk for builds, so a full image build is not placed on the standard runner path.

## Build status

No image build entrypoint is published yet. The initial reproducible build baseline should use the Armbian-supported Orange Pi 5 Plus vendor branch. For an initial lightweight build-framework validation, the official board page documents `RELEASE=trixie`, `BUILD_MINIMAL=yes`, and `BUILD_DESKTOP=no`; the current desktop catalog also lists Ubuntu 26.04 (Resolute) KDE Plasma on the vendor kernel. The desktop release and KDE configuration need to be pinned and tested before implementing the image customization layer.


The project is named **VexRock**; the GitHub repository slug remains `OrangePi5P-Gaming-Armbian`. Licensing scope and upstream provenance are tracked in [docs/LICENSING.md](docs/LICENSING.md) and [docs/THIRD_PARTY_INVENTORY.md](docs/THIRD_PARTY_INVENTORY.md). No root license has been adopted.
