# Progress

## 2026-12-15 — Initial repository audit

- GitHub contents API reported the repository empty.
- Branch search returned no branches.
- Commit search returned no commits.
- Repository code search returned no files.
- No existing `AGENTS.md`, Armbian configuration, scripts, patches, workflows, or test suite were available to inspect.
- Added repository engineering instructions and a documentation-only baseline.
- Added `scripts/collect-hardware-report.sh`, a read-only collector for PCIe configuration, BAR/resource data, negotiated link properties, driver binding, kernel logs, boot arguments, kernel config, and device-tree identity. It does not flash firmware or change system settings.
- The diagnostic script has not yet been run on the target board; its output is expected to be reviewed and redacted before sharing.
- No image build scripts or kernel patches have been made.
- No image has been built and no physical hardware test has been performed.

### Initial findings

- The proposed target combines an RK3588 PCIe root complex and a server-class MI50 accelerator. Enumeration, BAR assignment, DMA, and stable link operation are separate feasibility gates.
- AMD's published accelerator specification material identifies MI50-class boards as high-power PCIe add-in cards; the exact board variant and cooling/power envelope must be recorded rather than assumed.
- AMD's public MI50 driver download page surfaced x86-64 Linux driver packages. This does not establish official ROCm support for the proposed AArch64 host.
- A community report documents ARM64 KFD queue-creation failures even after GPU discovery and allocation on another AMD GPU/platform. This is not proof of an MI50 failure, but it demonstrates why discovery alone is not compute qualification.
- A Radeon-flashed MI50 is not a single uniform configuration. Firmware, board revision, memory configuration, display capability, and power limits need exact identification before enabling display or tuning assumptions.

### Evidence references

- AMD accelerator specifications: https://www.amd.com/en/products/specifications/accelerators.html
- AMD MI50 driver downloads: https://www.amd.com/en/support/downloads/previous-drivers.html/accelerators/instinct/instinct-mi-series/instinct-mi50.html
- Linux Rockchip DesignWare PCIe host/endpoint implementation: https://github.com/torvalds/linux/blob/master/drivers/pci/controller/dwc/pcie-dw-rockchip.c
- Armbian Orange Pi 5 board configuration (related RK3588 family reference; verify the Plus-specific configuration before implementation): https://github.com/armbian/build/tree/main/config/boards
- Community ARM64 KFD queue report (anecdotal, not an authoritative support statement): https://github.com/ROCm/ROCm/issues/5818

These references are leads for further validation, not proof that the target combination works.


## 2026-12-15 — CI foundation

- Added `.github/workflows/ci.yml`: ShellCheck, Bash syntax, both script test suites, workflow linting, and a live upstream Armbian board metadata check.
- Script lint and syntax checks passed on both `ubuntu-24.04` (x64) and `ubuntu-24.04-arm` (native ARM64). These runners test host-architecture portability only; they are not RK3588 or MI50 hardware tests.
- The workflow linter passed.
- The live Armbian board-metadata check passed against the upstream Orange Pi 5 Plus definition. The board definition confirms `BOARD_NAME="Orange Pi 5+"`, the RK3588 family, the expected Plus DTB, and a `vendor` kernel target.
- The first collector smoke-test attempt failed because scripts created via the GitHub contents API are stored without executable mode. The tests were corrected to invoke scripts through `bash`; the subsequent complete CI run passed.
- No full Armbian image build has been added to standard GitHub runners: their available storage is substantially below the Armbian framework's documented build-space requirement. A reproducible large-runner build remains a later step after the framework and desktop release are pinned.
- Current Armbian board download catalog shows vendor-kernel images based on Debian 13 (Trixie) and Ubuntu 26.04 (Resolute), including KDE Plasma desktop. The old Noble handoff assumption should be revisited before writing the build config.


### Verified CI run

- Workflow run #8 (`49717556678`) completed successfully for project commit `937edbec0b1714a7bcf6a481344f823d84ae913d`.
- All four jobs passed: x64 shell checks/tests, native ARM64 shell checks/tests, actionlint, and live Armbian board-metadata validation.
- The Armbian metadata job fetched and validated framework commit `906a5aed259d29c20329a098445dbfe31d094e78`.
- Both architecture jobs passed the collector output/permission smoke test and the board-validator positive/negative tests.
- The result is host CI evidence only, not a board boot, PCIe, AMDGPU, Vulkan, KFD, or MI50 compute test.

### Current Armbian references

- Board and image catalog: https://armbian.com/boards/orangepi5-plus
- Exact board config validated by CI: https://github.com/armbian/build/blob/906a5aed259d29c20329a098445dbfe31d094e78/config/boards/orangepi5-plus.conf
- GitHub-hosted runner specifications: https://docs.github.com/en/actions/reference/runners/github-hosted-runners



## 2026-12-21 — FEX source decision for future VexRock releases

- The maintainer has directed that future VexRock versions use the maintained [HelaFaye/FEX](https://github.com/HelaFaye/FEX) fork as their FEX source, rather than upstream FEX-Emu/FEX or a rolling distribution package.
- Updated `docs/PLAN.md` to make the fork source, immutable validated commit pin, build manifest, artifact hashes, and VexRock application smoke tests release requirements.
- The current VexRock `main` baseline still has no FEX build/package integration and no image build entrypoint. This entry records a future release requirement; no current package source or image build was changed.
- FEX fork `main` remains based on commit `6fa382e582db374b49bcc3b348fbb125d098c602`. Experimental fork-local telemetry work is in draft PR #1 and has not yet reported an AArch64 build/test run or guest-runtime qualification. Do not treat that PR head as a production package pin.
- FEX's repository root license is MIT. The future package and notice/SBOM inventory must retain the FEX copyright/license text and account for its separately licensed dependencies and bundled assets.
- FEX telemetry must remain opt-in and separately validated before VexRock enables it; the FEX, QEMU TCG, and native Windows telemetry backends are distinct.
- No FEX source has been vendored, built, packaged, or qualified in VexRock at this stage.


## 2026-12-17 — VexRock licensing and source inventory

The project name is VexRock; repository slug remains `OrangePi5P-Gaming-Armbian`. Added a scoped licensing policy and third-party source inventory on a documentation-only branch. Apache-2.0 is proposed only for original VexRock tooling/docs/tests after rights clearance. Open PR #1's AMDGPU scheduler patch is kernel-derived GPL-2.0-only; PR #2's hook/overlay is an Apache candidate; PR #3's DDR blob and extractor have separate Rockchip terms. The Armbian build, kernel and Radxa U-Boot pins are recorded in the inventory.

No root license, SPDX tags, `.reuse/dep5`, firmware binary or DDR binary was added. PRs #1-#3 remain unmerged in the reviewed main baseline. No image build, firmware modification, board boot or hardware qualification is claimed. Remaining work: review contributor rights, verify exact Rockchip agreement coverage, inventory AMD firmware/package notices, and generate an SBOM/notice bundle from an actual image.


## 2026-12-17 — licensing baseline and branch-reference refresh

Refreshed VexRock's licensing policy and third-party inventory to identify current `main@1e9b4842263510aff28587bd736d6241b2aece02`. Updated the implementation PR references: PR #1 `0a1351fc58769e201573ba197b4a4b75dcf11c1a`, PR #2 `83b19ff9747805698e4143484770e557e0f9a542` (stacked on #1), and PR #3 `2cb364f1711d40fe919a53c975413311d075aee1`. The contributor-history follow-up is PR #5. Apache-2.0 remains a candidate only for cleared VexRock-authored tooling/docs/tests and original image glue; Armbian, Linux, U-Boot, Rockchip DDR and extractor terms remain independent. No root license, image, firmware binary, SBOM or notice bundle was added.
