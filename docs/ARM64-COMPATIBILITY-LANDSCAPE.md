# ARM64 Windows compatibility and Xbox-runtime landscape

**Research snapshot:** 2026-12-19  
**Purpose:** compare public projects relevant to VexRock (Orange Pi 5 Plus / RK3588 / MI50) and OpenEra (Xbox Series X|S GameCore). This is a public-project survey, not a compatibility certification.

## Executive assessment

Several projects cover parts of the same problem, but none reviewed is a direct drop-in for this stack.

- **Highball / highball-engine** is the closest engineering-pattern analogue for Windows PC games on an ARM64 machine. It combines an Apple-Silicon/macOS runtime, Wine and FEX-related x86-64 execution, renderer packaging/cross-build workflows, pinned engine components, and compatibility evidence. Its Metal-backed graphics stack is not a Linux/RK3588/MI50 solution.
- **Hangover** is the closest open Linux/ARM64 Wine architecture. Native ARM64 Wine handles Windows API/system calls while FEX handles x86/x86-64 application code (with Box64 also used in some configurations). It is the most useful candidate for a separate VexRock native-ARM64-Wine experiment.
- **CodeWeavers CrossOver ARM64 Linux** has publicly demonstrated a similar ARM64 Wine + FEX design on a larger Ampere ARM server platform with an NVIDIA GPU. This establishes that the broad architecture is practical, not that it works on RK3588 or MI50.
- **FEX, Box64, and Winlator** provide adjacent emulation/runtime layers or packaging ideas. None supplies Xbox Series X|S GameCore.
- **Xenia and xemu** target earlier Xbox generations, not GameCore.

For VexRock, keep the current x86-64 Ubuntu guest + x86-64 Wine route as one experimental lane. Test native ARM64 Wine/ARM64EC + FEX as a second lane, without conflating evidence or replacing the current route before the alternative is demonstrated on the Orange Pi.

For OpenEra, no direct public Series X|S/GameCore reimplementation equivalent was identified in this survey. OpenEra remains the relevant owned-fork candidate, subject to its own clean-room and API-evidence rules.

## Project comparison

| Project | What it does | Relevance | Important boundary |
|---|---|---|---|
| [Highball](https://github.com/gauthierpiarrette/highball) and [highball-engine](https://github.com/gauthierpiarrette/highball-engine) | Apple-Silicon/macOS Windows-gaming environment with Wine, FEX-related ARM64/x86-64 runtime plumbing, renderer distribution, pinned engine components, and public per-game evidence | Best reference for reproducible engine manifests, checksums, renderer combinations, test matrices, and confidence/provenance tracking | Apple Silicon + macOS + Metal/MoltenVK/Mesa-specific graphics path. Not a Linux distribution or RK3588/MI50 solution |
| [Hangover](https://github.com/AndreRH/hangover) | Open ARM64 Wine integration using FEX for x86/x86-64 Windows application code; some configurations also support Box64 | Closest Linux/ARM64 native-Wine design to evaluate on VexRock | Separate Wine/FEX integration with its own patches and release cadence. Review exact revision, package dependencies, architecture support, and LGPL terms before reuse |
| [CrossOver ARM64 Linux preview](https://www.codeweavers.com/blog/mjohnson/2025/11/6/twist-our-arm64-heres-the-latest-crossover-preview) | Commercial Wine distribution with FEX-backed x86/x86-64 application execution on ARM64 Linux | Public evidence that native ARM64 Wine + FEX can run real Windows applications/games on ARM64 Linux | The published demonstration used Ampere Altra-class hardware and an NVIDIA RTX 4060 Ti, not RK3588/MI50. Proprietary integration; not a drop-in source project |
| [FEX-Emu](https://github.com/FEX-Emu/FEX) | Runs x86/x86-64 Linux user-space programs on ARM64 Linux; includes ARM64EC/WoW64-related integration packages and documentation | Existing VexRock foundation; can support either an x86-64 guest or ARM64 Wine/ARM64EC approach | FEX itself is not Wine and is not a Windows runtime. The fex-emu-wine module package alone does not prove a complete AArch64 Wine installation |
| [Box64](https://github.com/ptitSeb/box64) | x86-64 Linux user-space translation on ARM64, with Wine-related use cases | Alternative or complementary execution backend; worth comparing only through bounded tests | Not a substitute for validating the exact Wine build, guest ABI, graphics stack, or Windows APIs |
| [Winlator](https://github.com/brunodev85/winlator) | Android-oriented Windows application runtime combining Wine with Box64/Box86 and graphics translation options | Useful UX/packaging reference for configuration and runtime selection | Android-focused; not an Armbian desktop distro, not an MI50 qualification path, and not GameCore |
| [ROCKNIX](https://github.com/ROCKNIX/distribution) and similar SBC gaming distributions | Linux distributions focused on console/retro-gaming front ends and emulators on supported SBCs | Relevant to controller UX, emulator packaging, boot images, and device-specific distribution practices | Not a native Windows-on-ARM64 + FEX + Wine + VKD3D desktop stack; board support varies by release |
| [Xenia](https://github.com/xenia-project/xenia) | Xbox 360 emulator | Relevant to earlier-generation Xbox emulation research | Targets Xbox 360, not Xbox Series X|S/GameCore |
| [xemu](https://github.com/xemu-project/xemu) | Original Xbox emulator | Relevant to original Xbox compatibility research | Targets the first Xbox generation, not Series X|S/GameCore |

### Highball: what is worth learning from it

Highball is the strongest adjacent reference for engineering discipline rather than a platform to port wholesale. Its engine repository has an ARM64 renderer build workflow and an engine manifest that records selected component revisions and runtime inputs. Its compatibility database distinguishes tested combinations and records evidence rather than treating a successful install as universal compatibility.

Patterns worth adapting in VexRock as original design (not copied implementation):
1. A machine-readable runtime manifest pinning Wine, FEX, renderer packages, and relevant shared-library inputs.
2. SHA-256 verification of downloaded archives and installed runtime components.
3. Per-device/per-renderer compatibility records with hardware, driver, package version, test command, and captured output.
4. Separate renderer build/package gates for D3D11/DXVK and D3D12/VKD3D-Proton.
5. Clear distinction between “runtime installed”, “loader starts”, “Windows PE executes”, “renderer creates a device”, and “game works”.

The Highball graphics stack is designed around Apple Silicon and Metal-backed Vulkan translation. Do not assume its patches or renderer build recipe work unchanged on Linux or AMD RADV.

### Hangover: the best native ARM64 Wine experiment

Hangover is the closest open-source architecture to the question “can we avoid running an entire x86-64 Linux guest and instead run Windows processes through ARM64 Wine with FEX handling x86 code?”

A bounded experiment should:
1. Inspect the current Hangover release, Wine base revision, FEX revision, build instructions, patches, package dependencies, and target architectures.
2. Determine whether a supported build/package combination exists for Ubuntu 24.04 ARM64 or the VexRock Resolute base; do not assume a Debian/Ubuntu package is ABI-compatible with VexRock without testing.
3. Build or install in a disposable ARM64 environment and record exact hashes, versions, and package metadata.
4. Run a minimal original x86-64 Windows PE test and the OpenEra CLI only after the lower-level Windows PE gate succeeds.
5. Keep this experiment in its own branch and runtime policy. Do not replace the x86-64 guest path until a measured target-board comparison exists.

Hangover's LGPL licensing is not permission to copy its implementation into OpenEra or VexRock. Review exact source files, linked dependencies, license version/“or later” wording, and distribution obligations before any code adaptation. A first pass should be architectural evaluation and package testing only.

### CrossOver: external proof of the broad ARM64 Linux model

CodeWeavers publicly demonstrated an ARM64 Linux preview combining Wine's ARM64 support and FEX x86/x86-64 execution on an Ampere Altra workstation with an NVIDIA RTX 4060 Ti. This is important evidence that native ARM64 Wine plus x86 translation is a viable system design. The different CPU generation, GPU, driver, memory bandwidth, and commercial integration mean it cannot be used as a performance or compatibility proxy for RK3588/MI50.

## Graphics implications for RK3588 / MI50

Do not infer renderer readiness from a GPU name, a successful driver build, or Vulkan enumeration alone.

- The **Mali-G610** and **MI50 (gfx906 / Vega 20)** are separate Vulkan devices with different capabilities. Keep evidence per physical adapter and record PCI identity, Vulkan API version, driver/ICD, extensions, feature structs, descriptor limits, and memory properties.
- Mesa RADV documents support for GCN/RDNA generations, so gfx906 is a plausible RADV target in principle. That is not a claim that the user's MI50 enumerates correctly on the board or satisfies a particular VKD3D-Proton build.
- The current VKD3D-Proton 3.2 documentation/release has a Vulkan 1.3 baseline and substantial descriptor-indexing requirements. Compare the exact device feature report against the pinned release, including descriptor indexing and UpdateAfterBind limits, robust buffer access/robustness2, push descriptors, shader draw parameters, and any release-specific extensions. A GPU that merely reports Vulkan 1.3 is not automatically sufficient.
- Published RK3588/Mali-G610 specifications commonly identify Vulkan 1.2 capability. The runtime driver's actual vulkaninfo output is authoritative. If the device only exposes Vulkan 1.2, it does not meet VKD3D-Proton 3.2's Vulkan 1.3 baseline without a different driver/API implementation.
- The MI50's GFX906 ISA is not RDNA2. OpenEra's RDNA2 shader translation and desktop D3D12 assumptions do not prove that VKD3D-Proton on RADV/gfx906 can execute the translated workload.

Recommended device-specific ladder:
1. PCIe enumeration and stable BAR allocation.
2. AMDGPU binding and firmware load.
3. DRM render node and permissions.
4. KFD/ROCm discovery (separate from Vulkan).
5. Vulkan device enumeration and complete per-device feature/extension report.
6. A real Vulkan compute or graphics workload.
7. Pinned VKD3D-Proton device creation and a minimal D3D12 workload.
8. OpenEra-specific graphics path.
9. GameCore API and actual title compatibility.

## Xbox Series X|S / GameCore landscape

The reviewed public projects target other domains:
- Xenia is an Xbox 360 emulator.
- xemu targets the original Xbox.
- Wine/FEX/Hangover/CrossOver target Windows-on-ARM or Windows-PC application compatibility, not the Xbox Series X|S GameCore ABI, console system modules, XG runtime, XVC package format, or D3D12.x console extensions.
- Highball and Winlator target Windows PC games; neither implements Xbox GameCore.

No direct public Series X|S/GameCore equivalent was identified in this survey. This is a search finding, not proof that no private, unpublished, or newly announced work exists. OpenEra remains the relevant candidate to advance, and its clean-room restrictions remain controlling.

OpenEra's supported input is an already-unpacked title folder. Do not add retail package decryption, key extraction, leaked SDK material, console firmware, or proprietary title data to either repository or CI. A Windows CLI smoke under Wine/FEX proves process startup only, not GameCore compatibility.

## Public references

- Highball: https://github.com/gauthierpiarrette/highball
- Highball engine: https://github.com/gauthierpiarrette/highball-engine
- Highball ARM64 renderer workflow: https://github.com/gauthierpiarrette/highball-engine/blob/main/.github/workflows/build-renderers-arm64.yml
- Highball engine manifest design: https://github.com/gauthierpiarrette/highball/blob/main/docs/engine-manifest.md
- Hangover: https://github.com/AndreRH/hangover
- Hangover build guide: https://github.com/AndreRH/hangover/blob/master/docs/COMPILE.md
- CrossOver ARM64 Linux preview: https://www.codeweavers.com/blog/mjohnson/2025/11/6/twist-our-arm64-heres-the-latest-crossover-preview
- FEX: https://github.com/FEX-Emu/FEX
- FEX ARM64EC documentation: https://wiki.fex-emu.com/index.php/Development:ARM64EC
- Box64: https://github.com/ptitSeb/box64
- Winlator: https://github.com/brunodev85/winlator
- ROCKNIX: https://github.com/ROCKNIX/distribution
- Xenia: https://github.com/xenia-project/xenia
- xemu: https://github.com/xemu-project/xemu
- Mesa RADV documentation: https://docs.mesa3d.org/drivers/radv.html
- VKD3D-Proton releases: https://github.com/HansKristian-Work/vkd3d-proton/releases

