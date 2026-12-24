# VexRock third-party source and license inventory

**Review date:** 2026-12-21  
**Reviewed default branch:** historical `main@0ddfa3ca3558ac006c2c2a9469d511d3b3ec1e6b`; the current candidate is the VexRock integration PR branch  
**Project name:** VexRock (canonical repository slug `VexRock`; old slug appears only in pre-rename records)  
**Purpose:** source/provenance ledger; not a complete image SBOM or distribution notice bundle.

## Armbian build baseline (open PR #10)

The candidate Armbian desktop/kernel baseline in PR #10 records these immutable inputs:

| Component | Repository | Pinned revision | License treatment |
|---|---|---|---|
| Armbian build framework | [armbian/build](https://github.com/armbian/build) | `906a5aed259d29c20329a098445dbfe31d094e78` | GPL-2.0 |
| RK35xx kernel tree | [armbian/linux-rockchip](https://github.com/armbian/linux-rockchip) | `ca8deded5f725d8079cbb1520d50a8765c49f7ab` | Linux kernel default GPL-2.0-only; inspect individual file exceptions |
| U-Boot | [radxa/u-boot](https://github.com/radxa/u-boot) | `39cd993e5d6296635438e84f4576b3a9bf76f86e` | U-Boot default is GPL-2.0-or-later, with per-file exceptions; inspect actual selected files |
| Orange Pi 5 Plus board config | Armbian build framework | SHA-256 `207f793cadd8fc9812ca005d4e39f8ebf9befb1f25402f2da322215ccda9329e` | Configuration within GPL-2.0 framework; retain upstream origin |

The new patch `userpatches/kernel/rk35xx-vendor-6.1/0001-drm-amdgpu-pass-client-id-to-scheduler.patch` modifies Linux AMDGPU source to pass DRM client IDs to scheduler jobs. Treat it as a GPL-2.0-only kernel-derived patch, not as VexRock Apache-2.0 code. The upstream commit referenced by its patch is Linux commit `2956554823cedb390b7ec4534afa898176317638`; retain the pinned kernel source and patch context.

## Shared platform core

VexRock consumes [HelaFaye/mi50-arm](https://github.com/HelaFaye/mi50-arm) as the shared RK3588/MI50 core. VexRock owns the distro-specific Orange Pi 5 Plus image, boot-chain choices and overlays. Do not duplicate or relicense the shared core. Refer to the MI50 repository's `CREDITS.md` and `docs/PATCH-PROVENANCE.md` for its detailed Linux, Armbian, ROCm and community-source ledger.

## FEX ARM64 host runtime (candidate integration PR #19)

| Component | Repository / immutable revision | License treatment | Distribution handling |
|---|---|---|---|
| FEX host runtime | [HelaFaye/FEX](https://github.com/HelaFaye/FEX) commit `b0cd8f7f6aea0e570b77545a6bad33e9aa93860b` | Main FEX repository `LICENSE` is MIT. The runtime also consumes pinned submodules with their own license terms; do not flatten them into a single MIT/Apache claim. | Build only in the FEX fork's `ccpp.yml` `vexrock_armv8_0_artifact` job (GitHub-hosted `ubuntu-24.04-arm`, compiled with `-march=armv8-a+crc`). VexRock fetches the artifact by exact source SHA, checks its SHA-256 and build manifest, and installs its ARM64 `/usr` tree. No upstream FEX PPA or upstream package fallback is allowed. |
| FEX build submodules and notices | Recursive submodule revisions recorded by the FEX artifact manifest | Each dependency keeps its own license and copyright notices. | The build artifact copies tracked `LICENSE`, `COPYING`, `NOTICE`, and `COPYRIGHT` files from the main checkout and initialized submodules into `/usr/share/doc/vexrock-fex/licenses/`; each file path and SHA-256 is included in `fex-build-manifest.json`. |

The exact locked FEX artifact was built and published by [FEX `main` push workflow #51391616080](https://github.com/HelaFaye/FEX/actions/runs/51391616080) at `b0cd8f7f6aea0e570b77545a6bad33e9aa93860b` (artifact ID `17689036198`, published zip digest `sha256:3a4267b3a0299288962ad50a697eb3cad241ea358b2a8996e50a59d9bd1da7cb`). Its runtime source and `vexrock_armv8_0_artifact` job are identical to the previous pin `153aac2`, whose artifact `17537000955` had archive SHA-256 `1024844a1ff1b5ab9ab238ab0e0a15c1cecdd7bf3dd2b00ff2295ecd6662b44d` (verified by VexRock job [#51214934874](https://github.com/HelaFaye/VexRock/actions/runs/51214934874)); for the previous pin `6ef390c` (same code), VexRock's exact-head hosted ARM64 job [#51003096887](https://github.com/HelaFaye/VexRock/actions/runs/51003096887) fetched and verified the artifact, then passed x86-64 guest, Wine 9.0, Windows PE `cmd.exe`, and OpenEra CLI `--help` smoke tests. The FEX build manifest records tests requiring a self-hosted RootFS that were not run. The generic hash-verified downstream payload staging API remains in draft [mi50-arm PR #24](https://github.com/HelaFaye/mi50-arm/pull/24); the current VexRock shared-core pin does not contain it, and the image wrapper intentionally blocks rather than falling back to another package source.

## Rockchip DDR inputs (open PR #8)

| Material | Exact pin | License / restriction | Handling |
|---|---|---|---|
| DDR binary from Armbian's Rockchip firmware repository | [armbian/rkbin](https://github.com/armbian/rkbin) commit `98f106532c684c1741c10d027566bfd3662a4698`; Git blob `c6288879fb6e1af8d4354d5a82854bc26fc5452a` | Rockchip Binary Software License Agreement (`LICENSE.TXT`) | Binary-only distribution; not standalone; permitted conjunction with platforms incorporating Rockchip ICs; no modification; include agreement with allowed distribution. |
| Extractor `tools/ddrbin_tool.py` | [rockchip-linux/rkbin](https://github.com/rockchip-linux/rkbin) commit `3e288fe814e059dd06833495f845cab04ac20a5c`; Git blob `745a50063c6761ff6a4e4f153b0079db85465d62`; adjacent `LICENSE` blob `f62330155a581ea22aed1c41ce9ca32eed23164f` | Separate custom Rockchip source license; no conventional SPDX identifier | The exact license grants non-exclusive use, copy, distribution, source modification (if part of the Software) and sublicensing; it prohibits decompilation/reverse engineering/disassembly and removal or obscuring of notices. Currently CI-only/external. If vendored or redistributed, retain the exact upstream license and notices and verify file scope. |

These are different licensing situations. The extractor's custom source license is not the DDR binary agreement. PR #8 verifies pinned Git blob identities and performs read-only extraction; it does not modify the binary, build an image or qualify RowHammer mitigation.

## Other image inputs

- **AMD graphics firmware:** PR #10 selects Ubuntu's `linux-firmware-amd-graphics` package for the scoped target. Package selection does not make individual firmware blobs Apache-2.0. Review the exact package version, package copyright/DEP-5 metadata and each firmware file's notice before redistribution.
- **Armbian packages and Debian/Ubuntu base:** every binary package keeps its own license and copyright/notice information.
- **BL31, SPL, DDR, U-Boot and trusted firmware:** track each binary, source repository, hash and license/contract independently.
- **Gaming/emulation assets:** VBIOS, console BIOS, firmware, ROMs, game images and user-supplied copyrighted payloads are not licensed by VexRock and are not to be bundled by the automated build.
- **MI50 firmware/VBIOS:** do not copy proprietary GPU firmware or flashed VBIOS images into this repository.

## Release inventory required

For an actual image, retain at least: source URL, immutable commit/tag, file/blob SHA, package name/version, SPDX expression or named custom agreement, copyright/license-file path, patch modifications, whether shipped or build-only, artifact path and hash. Include full license texts/required agreements in the final notice bundle where redistribution is allowed.

No image has been built by the reviewed `main` baseline, so this register is not a generated SBOM. A passing parameter-extraction CI workflow is not proof of binary redistribution permission or hardware safety.


## 2026-12-17 verification addendum — pinned upstream license texts

The exact license files at the recorded source pins were fetched and checked:

| Source and path | Exact evidence | Finding |
|---|---|---|
| `armbian/build@906a5aed259d29c20329a098445dbfe31d094e78/LICENSE` | Git blob `d7f105139782ab695d86613e343916f7372f4ac0` | Full GNU GPL version 2 text. This corrects the path reference: the file is `LICENSE`, not `COPYING`. |
| `armbian/linux-rockchip@ca8deded5f725d8079cbb1520d50a8765c49f7ab/COPYING` | Exact pinned file | States `GPL-2.0 WITH Linux-syscall-note`; other file-specific licenses and exceptions still apply. |
| `radxa/u-boot@39cd993e5d6296635438e84f4576b3a9bf76f86/Licenses/README` | Git blob `5ad921ddfc9a5b231fbd8356eb9f4eeb9570a3c0` | U-Boot describes GPL version 2 as the default, with most code optionally under later GPL versions and per-file exceptions. Inspect every selected file. |
| `armbian/rkbin@98f106532c684c1741c10d027566bfd3662a4698/LICENSE.TXT` | Binary blob `c6288879fb6e1af8d4354d5a82854bc26fc5452a`; license text fetched at the same commit | Binary agreement restricts distribution to binary form, bars standalone distribution and modification/reverse engineering, permits distribution only with platforms incorporating Rockchip ICs, and requires a copy of the agreement. This is distinct from the extractor's source license. |
| `rockchip-linux/rkbin@3e288fe814e059dd06833495f845cab04ac20a5c/LICENSE` | Adjacent license in the same pinned repository | Separate custom source grant permits use/copy/distribution and modification of source code included in the Software, and sublicensing of such modifications; it prohibits reverse engineering/disassembly and removal/obscuring of notices. It is not a standard SPDX license. |

The root Armbian framework license does not replace file-level licenses in Linux, U-Boot, firmware, packages or nested dependencies. The DDR binary agreement and extractor source license must not be conflated. The source extractor remains external in the reviewed VexRock workflow; no extractor or DDR binary is copied into this repository by this documentation update.




## 2026-12-17 maintainer authorship declaration

The maintainer, Alisha Faye (HelaFaye), declares authorship of original VexRock-specific work unless a file or component is explicitly identified as upstream, third-party, copied or adapted material. The regenerated repository history records Alisha Faye as the author and committer of the current branch snapshots.

This declaration does not apply to Linux, Armbian, U-Boot, Rockchip binaries or extractor source, firmware, package payloads, or other sources listed above. Their original copyright notices and license conditions remain in force. No root Apache-2.0 license has been issued; the proposal covers only cleared original VexRock material.
