# VexRock licensing policy and implementation status

**Project name:** VexRock  
**Repository:** `HelaFaye/VexRock`  
**Review date:** 2026-12-17  
**Reviewed baseline:** `main@0ddfa3ca3558ac006c2c2a9469d511d3b3ec1e6b`  
**Status:** recommendation/inventory only; no root project license is in force.

## Recommendation

Use **Apache-2.0** for clearly identified VexRock-authored build tooling, read-only diagnostics, tests, documentation and original image-customization glue. This is a proposed scope, not a license grant. Verify contributor and rights-holder provenance before adding a root `LICENSE` or SPDX tags.

VexRock is the Orange Pi 5 Plus Armbian distribution. It consumes the shared `mi50-arm` platform core, but owns its board-specific Armbian build hooks, U-Boot/DDR/BL31 selection, image composition and distribution policy. Do not put VexRock-specific distro packaging into `mi50-arm` or treat the two projects as one license scope.

## Separate license conditions — source, boot firmware, image payloads

**Current legal state:** no operative VexRock root license exists in the reviewed baseline. Apache-2.0 is a proposal only for rights-cleared, original VexRock tooling, diagnostics, tests, documentation, and board-specific image glue. It does not license the Armbian framework, Linux/U-Boot code, Rockchip binaries, firmware, or installed packages.

VexRock is a separate distro project. It consumes the shared `mi50-arm` platform core, but that does not merge the projects' ownership or license scopes. Keep distro policy and board-specific integration in VexRock; follow the `mi50-arm` terms for the independently maintained core.

| Material | Separate license / condition | What VexRock must do |
|---|---|---|
| Original VexRock scripts, tests, docs, and board-specific glue | **Proposed Apache-2.0**, only after rights clearance | Keep the grant limited to VexRock-owned material. The current contributor-history review is evidence, not a full rights assignment. |
| Armbian build framework | **GPL-2.0** at the pinned framework revision | Preserve its license and notices; local modifications to framework code remain under the applicable GPL terms. Do not relabel framework files Apache-2.0. |
| Linux kernel and VexRock AMDGPU scheduler patch | **GPL-2.0-only** for the reviewed kernel-derived patch/source scope | Keep kernel patches and any derived kernel code outside the Apache candidate scope. Retain upstream source attribution, patch provenance, and applicable kernel exceptions on the exact files that carry them. |
| U-Boot | **GPL-2.0 default with per-file exceptions / alternative notices** | Inspect the exact source files included in a build; do not assume every U-Boot file has identical terms. Preserve file-level notices and exceptions. |
| Rockchip DDR/boot binary assets from `rkbin` | **Rockchip Binary Software License Agreement**, not an open-source license | The reviewed agreement restricts the binary to use with a Rockchip IC platform, prohibits standalone distribution and modification/reverse engineering, and requires the agreement to accompany permitted redistribution. Verify the exact blob and agreement version before use or redistribution. |
| Rockchip `rkbin` extractor source | **Separate custom source license**, not the binary agreement and not an SPDX expression established by this review | Retain the exact license text and notices. Its source grant and restrictions must be applied independently; do not assume the extractor inherits the binary agreement or vice versa. |
| AMD firmware, boot firmware, VBIOS, and other downloaded blobs | **Per-file vendor/package terms** | Record exact source package, version, hash, license, and redistribution permission. Do not imply that Apache-2.0 covers them. |
| Debian/Ubuntu packages and other image contents | **Per-package upstream licenses** | Generate notices and an SBOM from the actual built root filesystem. An Armbian/VexRock image is a mixed distribution, not one Apache-licensed work. |
| Shared `mi50-arm` core | **Independent project scope** | Use the core's own license and notices once established; VexRock's root policy cannot relicense it. |
| FEX host runtime from `HelaFaye/FEX@153aac214c230695dc9e78ef994292068ca20a32` | Main FEX source is **MIT**; every pinned FEX submodule retains its own license terms | The ARMv8.0-baseline build records full recursive submodule revisions and bundles tracked `LICENSE`, `COPYING`, `NOTICE`, and `COPYRIGHT` texts under `/usr/share/doc/vexrock-fex/licenses/`, with per-file SHA-256 entries in the embedded build manifest. Verify the completed artifact and its full license inventory before redistribution; do not treat the artifact as Apache-2.0 VexRock code. |

### Distribution rule

Do not place Rockchip DDR binaries, AMD firmware, Linux/U-Boot code, or package payloads under the proposed VexRock Apache grant. For every image release, identify the exact payloads, preserve their individual license texts and required source/notices, and confirm that any restricted binary is being used and redistributed only within its agreement. A successful image build or CI run does not establish redistribution permission.


## Path-level scope map

| Path / file class | Proposed classification | Qualification |
|---|---|---|
| `scripts/collect-hardware-report.sh`, `scripts/validate-armbian-board-config.sh` | Apache-2.0 candidate | Original VexRock diagnostic/validation scripts; verify authorship history. |
| `tests/**` | Apache-2.0 candidate where original | Review fixtures and any copied source snippets independently. |
| `docs/**`, `README.md`, `AGENTS.md` | Apache-2.0 candidate for original prose | Identify quoted/copied excerpts and retain their source licenses. |
| Open PR #10 `userpatches/kernel/**/0001-drm-amdgpu-pass-client-id-to-scheduler.patch` | GPL-2.0-only kernel-derived patch | Not part of reviewed `main`; if merged, preserve Linux licensing and provenance. |
| Open PR #9 customization hook and overlay | Apache-2.0 candidate for original VexRock glue | It uses documented Armbian hooks; Armbian framework code itself remains GPL-2.0. |
| Open PR #8 CI extractor and binary input | Two different Rockchip licenses | Keep extractor and binary external; do not bundle them based on project license. |
| Downloaded firmware, boot blobs, OS packages and user-supplied payloads | Per-file/package license | Never implied to be Apache-2.0 by the VexRock root license. |

This is not yet a REUSE-compliant inventory. No `.reuse/dep5` or bulk SPDX identifiers are added while contribution/rights clearance and candidate PR review remain open.

## Current open PR scope (not merged into reviewed main)

- [PR #10](https://github.com/HelaFaye/OrangePi5P-Gaming-Armbian/pull/10), candidate head `f01ba83d744221120ffb82dfb706cf6672d4a94f`: pinned Armbian/kernel/U-Boot baseline and AMDGPU scheduler API compatibility patch. That patch modifies Linux AMDGPU source and must retain GPL-2.0-only terms.
- [PR #9](https://github.com/HelaFaye/OrangePi5P-Gaming-Armbian/pull/9), head `c214e323f7dc125f2c766265d0a64c80238390d1`: target-scoped customization script and overlay. Keep project-authored glue separate from Armbian framework source.
- [PR #8](https://github.com/HelaFaye/OrangePi5P-Gaming-Armbian/pull/8), head `38928105961fa836761f646f0eadd393d10adb25`: read-only DDR binary audit. It downloads separately pinned Rockchip assets, verifies Git blob identities, and extracts parameters. It does not modify or package the binary.

Recheck exact PR heads and changed-file lists before merge. PR #9 is stacked on PR #10; do not rebase/merge it as though it were independent.

## Licensing gates

1. Verify all commit/PR contributors and rights in VexRock-authored paths.
2. Preserve GPL-2.0-only on the kernel patch, if accepted.
3. Track Armbian, Linux, U-Boot and Rockchip inputs at immutable revisions with exact license-file paths and artifact hashes.
4. Do not redistribute Rockchip DDR firmware except within the exact binary agreement's allowed platform context and with the agreement supplied.
5. Keep Rockchip's extractor source under its separate custom license. The exact pinned text grants non-exclusive use, copying, distribution, source modification (if source is part of the Software) and sublicensing; it prohibits decompiling, reverse-engineering or disassembling the Software and removing/obscuring notices. Preserve the exact license and notices on redistribution; do not invent an SPDX identifier.
6. Record Ubuntu AMD firmware package and each firmware file's actual license.
7. Generate image-derived SBOMs and notices after a complete build; the present repository has no image or full artifact SBOM.

No root license or firmware binaries are introduced by this documentation change. This record is technical provenance, not legal advice.




## 2026-12-17 maintainer authorship declaration

The maintainer, Alisha Faye (HelaFaye), declares authorship of original VexRock-specific project work, including board-specific build tooling, diagnostics, tests, image-customization glue and documentation, except where an identifiable upstream source, third-party contributor, copied material or adapted component is separately identified in this inventory.

This declaration does not change third-party conditions. Linux-derived AMDGPU changes remain GPL-2.0-only; Armbian framework material remains GPL-2.0; U-Boot retains its default GPL-2.0-or-later terms and per-file exceptions; Rockchip DDR binaries and extractor source retain their distinct agreement terms; firmware, boot payloads and packages retain their individual notices.

No root license is in force yet. Apache-2.0 remains a proposed license for rights-cleared original VexRock work only. A build, successful CI run or repository location is not a substitute for source and license review.
