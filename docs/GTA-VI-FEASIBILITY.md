# GTA VI — Xbox Series X|S feasibility

**Target decision:** local execution of the Xbox Series X|S edition. The Windows PC Wine path is generic compatibility groundwork, not the intended game target.

**Status:** research candidate identified; no VexRock Xbox runtime or game execution is qualified.

## Candidate: OpenEra

OpenEra is the most relevant public project identified for the target. It describes itself as an experimental Xbox GameCore (Series X|S) compatibility runtime. It loads an unpacked title folder containing `MicrosoftGame.config`, reimplements console system modules, translates console graphics to desktop Direct3D 12, and runs the x86-64 title code.

- Owned fork: https://github.com/HelaFaye/OpenEra (parent: https://github.com/PlutonusDev/OpenEra).
- Combined integration review: [OpenEra PR #22](https://github.com/HelaFaye/OpenEra/pull/22) is a draft containing the current PR #1–21 candidate series; its exact candidate head is now `e8bfac353779d4bb6e95e1916d9599f379332912`. The candidate includes the provider-directory guard correction, LDS atomic VDST/RTN operand semantics, explicit mask formatting and Clang-CL/lint fixes. Its exact-head Windows build and tests remain pending; it is not merged or release-qualified.
- Fork `main` baseline: `4512c123b1c4330e91daa361ebd2cc5c04b63573` (2026-12-04, `graphics: recompile graphics pipelines made from native code`), identical to the upstream commit at the time of audit.
- Current OpenEra review portfolio: [PR #1](https://github.com/HelaFaye/OpenEra/pull/1) operandless VOP1 decode/GFX10 texture validation; [PR #2](https://github.com/HelaFaye/OpenEra/pull/2) XMem default-free ownership safety; [PR #3](https://github.com/HelaFaye/OpenEra/pull/3) offline XUser/XGameSave design; [PR #4](https://github.com/HelaFaye/OpenEra/pull/4) transactional local save-store; [PRs #5–10](https://github.com/HelaFaye/OpenEra/pulls) LDS instruction lowering, local profile persistence, and graphics coverage; [PR #11](https://github.com/HelaFaye/OpenEra/pull/11) shader-cache single-flight/torn-entry repair; [PR #12](https://github.com/HelaFaye/OpenEra/pull/12) VOP3 `v_cmpx` EXEC regression; [PR #13](https://github.com/HelaFaye/OpenEra/pull/13) XAsync completion lifetime; [PR #14](https://github.com/HelaFaye/OpenEra/pull/14) wave32 logical-subwave regression; [PR #15](https://github.com/HelaFaye/OpenEra/pull/15) null XSystem analytics-output regression; [PR #16](https://github.com/HelaFaye/OpenEra/pull/16) DS_MSKOR LDS atomics (raw-register fixture correction); [PR #17](https://github.com/HelaFaye/OpenEra/pull/17) DS_CMPST LDS atomics (raw DS-field fixture correction); [PR #18](https://github.com/HelaFaye/OpenEra/pull/18) atomic byte/halfword LDS stores (raw DS-field fixture correction); [PR #19](https://github.com/HelaFaye/OpenEra/pull/19) signed/unsigned narrow LDS reads with D16 destination updates (raw DS-field fixture correction); [PR #20](https://github.com/HelaFaye/OpenEra/pull/20) atomic unsigned LDS subtraction (raw DS-field fixture correction); and [PR #21](https://github.com/HelaFaye/OpenEra/pull/21) LDS reverse-subtract, bounded increment, and bounded decrement atomics (raw DS-field fixture correction). All are open draft candidates; none is claimed merged. VexRock Windows MSVC + C++ Core Check + Catch2 jobs pin PRs #16–21 to their immutable candidate heads; exact-head results are pending.
- License: GPL-3.0. Keep the OpenEra implementation in its own repository and license scope; do not vendor it into VexRock or silently include it in VexRock's proposed Apache-2.0 scope.
- Upstream CI for the common baseline commit: https://github.com/PlutonusDev/OpenEra/actions/runs/47327138219 — all four jobs passed (compatibility docs, MSVC + C++ Core Check build/test, Clang-CL build/test, and clang-format/clang-tidy). This baseline evidence does not cover HelaFaye/OpenEra PR #1.

### Upstream constraints observed at the audited commit

- **Host platform:** Windows 10 22H2 or Windows 11, x64; MSVC v143+ or Clang-CL; Windows 11 SDK 10.0.22621+. Its CMake configuration rejects non-MSVC compilers and requires a 64-bit build. It is not an ARM64 Linux application.
- **Target:** GameCore / Xbox Series X|S first. Xbox One Era support is listed as a later goal.
- **Maturity:** the Series X|S first-title-to-menu milestone is not marked complete. The README says no commercial titles run yet; the compatibility page also contains an anonymized early title report describing startup data and empty frames before progress stops. Treat this as an early experimental observation, not a playable title or a completed milestone.
- **API coverage:** the published compatibility matrix records 110 implemented, 42 partial, and 99 missing functions. Important gaps include console user and save services, GameInput, XAudio2, parts of the GameCore runtime, DirectStorage, D3D12.x and command-list behavior. The aggregate matrix is not a game-compatibility percentage.
- **Graphics:** the project translates Xbox D3D12.x to desktop D3D12 and recompiles RDNA2 shader code to DXIL. Textures, descriptor tables, parts of shader memory access, pipeline state and presentation remain incomplete in the audited compatibility notes.
- **Packages:** the XVD/XVC parser handles header/section/region metadata for unencrypted inputs. Reading unencrypted volumes is listed as future work; encrypted packages are explicitly out of scope under its clean-room policy. OpenEra does not decrypt or unpack game packages and requires an already-unpacked title folder supplied by the user.

Primary references (audited at the immutable commit above):
- README: https://github.com/HelaFaye/OpenEra/blob/4512c123b1c4330e91daa361ebd2cc5c04b63573/README.md
- Compatibility matrix: https://github.com/HelaFaye/OpenEra/blob/4512c123b1c4330e91daa361ebd2cc5c04b63573/COMPATIBILITY.md
- Clean-room / contribution policy: https://github.com/HelaFaye/OpenEra/blob/4512c123b1c4330e91daa361ebd2cc5c04b63573/CONTRIBUTING.md
- Build constraints: https://github.com/HelaFaye/OpenEra/blob/4512c123b1c4330e91daa361ebd2cc5c04b63573/CMakeLists.txt
- Microsoft package formats: https://learn.microsoft.com/en-us/gaming/game-publishing/tutorial-xbox-managed/how-to-create-a-package

## Fit against VexRock's target

| Layer | VexRock target | OpenEra candidate | Gap |
|---|---|---|---|
| Host OS | ARM64 Linux / Armbian | Windows 10/11 | No native Linux ARM64 build |
| CPU | RK3588 AArch64 | Native x86-64 | Experimental Wine + FEX route only |
| GPU | MI50, Vega 20 / gfx906 | Desktop D3D12 host; RDNA2 console shader translation | Linux D3D12/VKD3D-Proton/Vulkan route and MI50 feature coverage untested |
| Console runtime | Xbox Series GameCore | Early GameCore compatibility layer | Many APIs are partial or missing |
| Game input/audio | Linux desktop/controller and MI50 host | GameInput/XAudio2 incomplete | Not qualified |
| Content | User-owned Xbox Series title | Unpacked title folder | No encrypted XVC support or package decryption |

A Windows x64 OpenEra binary may be tested as a process under Wine inside the FEX x86-64 guest on an ARM64 runner. That is a narrow portability experiment: successful `openera --help` or `--version` execution proves only that the executable starts. It does not prove title loading, GameCore APIs, graphics translation, Xbox services, encrypted XVC access, or GTA VI compatibility.

MI50 gfx906 is not an RDNA2 GPU. OpenEra's RDNA2-to-DXIL recompiler does not by itself establish that the translated desktop D3D12 workload will run through Wine/VKD3D-Proton on Mesa/RADV for gfx906. Required Vulkan features and an actual workload must be measured on the target.

## Safety, provenance and content boundary

- Keep OpenEra source and binaries in the owned `HelaFaye/OpenEra` repository and under its GPL-3.0 license. Do not vendor or copy its implementation into VexRock.
- Follow OpenEra's clean-room policy: use public specifications and permitted observations; do not use leaked source, private SDK material, console firmware, keys, certificates, or decompiled Microsoft binaries.
- Do not implement or automate decryption of retail XVC packages, key extraction, console security circumvention, or package bypass. Encrypted-package support is explicitly outside the candidate runtime's scope.
- Do not place game packages, executables, dumps, assets, keys, personal console data, or compatibility logs containing such material in GitHub, CI artifacts, issues, or VexRock.
- A legal, supported route to an unpacked GameCore title folder is a prerequisite. If one is not available for the retail GTA VI package, the local execution path is blocked at content acquisition; do not invent a workaround.

## CI and qualification sequence

1. Build the owned `HelaFaye/OpenEra` fork at immutable candidate commits with its supported Windows x64 toolchain and run its unit tests. VexRock tests individual candidate heads independently, rather than relying on the fork's upstream baseline CI.
2. VexRock PR #18 ([merged](https://github.com/HelaFaye/VexRock/pull/18)) corrects the Wine 9 `WINEDLLPATH` model: entries are package/search roots, while Wine appends the architecture-specific `*-windows` and `*-unix` children. The PE script validates the builtin DLLs and derives those package roots from the installed amd64/i386 package manifests. Its exact-head run [#50510263000](https://github.com/HelaFaye/VexRock/actions/runs/50510263000) passed both shell-test matrices, workflow lint, and live Armbian board metadata. However, the separate legacy OpenEra fork build pinned at `ffc3f41df928c45e1605ac642acf305b11805229` failed two LDS CTest cases, so the dependent FEX/Wine CLI job was skipped; other independent candidate jobs remained queued or in progress at the last poll. This run therefore does not validate the combined OpenEra head or demonstrate Windows-PE execution. The focused follow-up workflow now builds the exact combined candidate `94d9e20af5ddf04fd8ec5bc4037f1588d0a4b5d5` and runs the native ARM64 FEX/Wine/PE/CLI sequence. The previous exact-head run at `f15543036b4a47299fbb46667b97d756a177e121` completed its Windows build but CTest failed two translator string assertions; the next run uses the corrected mask and RTN-only destination tests.
3. If that succeeds, test an original synthetic GameCore-style PE fixture only after its `MicrosoftGame.config` format and OpenEra's test interface are verified. It must contain no proprietary or retail game content.
4. Assess whether OpenEra's Windows graphics/runtime dependencies can operate under Wine/FEX and whether a Linux/ARM64 port is realistically maintainable without copying GPL-3.0 code into VexRock's separate license scope.
5. Separately qualify the MI50 path: PCIe/BAR, AMDGPU/DRM, Vulkan enumeration, required Vulkan extensions/features, and real Vulkan workload. Then validate D3D12/VKD3D-Proton translation and the specific GameCore graphics APIs.
6. Verify a lawful, supported unpacked-title input path before any title-specific test. Only then consider the user's GTA VI game. No retail package decryption or proprietary payload in CI.
7. Report local physical hardware and title tests separately from x64 CI, ARM64 hosted CI, emulation, and static/documentation audits.

## Current result

No local GTA VI execution path is currently demonstrated. OpenEra is a concrete upstream research candidate, but its Windows x64 host assumptions, early GameCore API coverage, incomplete D3D12.x translation, MI50 graphics gap, and encrypted-package exclusion are significant blockers. The next bounded experiment is the focused exact-head workflow: build/test OpenEra `94d9e20af5ddf04fd8ec5bc4037f1588d0a4b5d5` with MSVC + C++ Core Check, then run the native ARM64 FEX guest, Wine version, built-in Windows PE, and OpenEra CLI `--help` gates in order. A successful CLI smoke would still prove process startup only; graphics, GameCore title loading, physical-board behavior, and GTA VI remain separate unqualified gates.


## 2026-12-19 — Wine 9.0 PE loader path correction

Wine 9.0 uses `WINEDLLPATH` for Unix-side builtin library search, but its PE builtin fallback separately reads `WINEDLLDIR0`, `WINEDLLDIR1`, and subsequent numbered roots, appending the architecture-specific PE directory to each. The previous candidate supplied the package roots through `WINEDLLPATH` but omitted the PE-specific environment variables; Wine consequently failed to locate `kernel32.dll` during prefix initialization. The updated smoke exports the amd64 and i386 package roots through both interfaces. It must be rerun on native ARM64 before Windows PE or OpenEra CLI startup can be claimed.


## 2026-12-19 — updated architecture comparison and execution status

The external landscape review is recorded in [ARM64-COMPATIBILITY-LANDSCAPE.md](ARM64-COMPATIBILITY-LANDSCAPE.md). It found:
- Highball/highball-engine as an Apple-Silicon/macOS engineering analogue for pinned Wine/renderer manifests, compatibility evidence, and x86-64 Windows renderer DLL integration.
- Hangover as the closest open Linux/ARM64 native-Wine + FEX architecture to evaluate in a separate branch.
- CodeWeavers' CrossOver ARM64 Linux preview as public evidence of Wine ARM64 + FEX on Ampere/NVIDIA hardware, but not evidence for RK3588/MI50.
- No direct public Xbox Series X|S/GameCore counterpart among the projects reviewed. Xenia and xemu target earlier Xbox generations.

### Updated VexRock validation evidence

- OpenEra PR #22 baseline e8bfac353779d4bb6e95e1916d9599f379332912 passed its exact-head four-job Windows CI in [#50519210500](https://github.com/HelaFaye/OpenEra/actions/runs/50519210500).
- OpenEra PR #23 source head 62ac30b9d691bf2f9aef8ad548c4d0ce5d9762cb passed MSVC/Core Check, Clang-CL, CTest, compatibility docs, clang-format and clang-tidy in [#50524036681](https://github.com/HelaFaye/OpenEra/actions/runs/50524036681). A subsequent docs-only commit moved PR #23 to 1ea0d2a52764d6ce1aa8752337ce4832f2ee4119; exact-head CI [#50527284910](https://github.com/HelaFaye/OpenEra/actions/runs/50527284910) is active and must finish before describing the branch head itself as green.
- OpenEra PR #24's physical-page candidate had passed both compiler/test suites, clang-tidy and compatibility docs at 05b84ba...; clang-format alone failed in five files. A follow-up formatting commit exists at 494154f..., but PR #24 is now two commits behind the current PR #23 base and GitHub reports it non-mergeable. Sync the branch to the current PR #23 base, finish formatting, and rerun exact-head CI before merging.
- VexRock PR #19 aggregate head d50b746... passed the Windows OpenEra build, both shell test matrices, workflow lint, Armbian metadata, pinned Armbian profile, and read-only DDR audit; the dependent Wine PE stage failed and OpenEra CLI was skipped. Its pinned AMDGPU/KFD cross-build passed [#50521540261](https://github.com/HelaFaye/VexRock/actions/runs/50521540261). None of this proves physical MI50 operation.
- VexRock PR #20 code head 4a5bed... passed general shell/metadata CI in [#50526905998](https://github.com/HelaFaye/VexRock/actions/runs/50526905998); focused FEX run [#50526906029](https://github.com/HelaFaye/VexRock/actions/runs/50526906029) remains in progress. Documentation updates then advanced the branch to 2cd1892... and triggered another focused run [#50527342962](https://github.com/HelaFaye/VexRock/actions/runs/50527342962), also in progress at the last poll. The focused workflow's immutable OpenEra checkout is still e8bfac..., so PR #23's later source changes still need downstream validation.

A successful FEX/Wine command smoke or OpenEra --help result would remain only process-start evidence. It would not qualify title imports, Xbox Gaming Runtime services, D3D12.x, Vulkan/VKD3D-Proton, MI50, or GTA VI.

### Target-specific graphics constraints

- Keep the Mali-G610 and MI50 as distinct Vulkan devices and compare their actual driver-reported API version, extension set, descriptor-indexing limits, feature structures, and memory properties.
- VKD3D-Proton's pinned release requirements must be checked exactly, including the Vulkan 1.3 baseline and descriptor indexing. Do not install Proton/VKD3D-Proton as part of the distro by assumption.
- MI50 gfx906 is not RDNA2. A successful OpenEra build or RADV enumeration is not proof the target's translated D3D12 workload works.

### Next research/engineering decision

Run a bounded Hangover/native ARM64 Wine + FEX experiment as a separate branch after the current Wine PE workflow has produced a clean failure/pass record. Do not discard the x86-64 guest route or change image policy until the native ARM64 path has been built, run through an original Windows PE smoke, and measured on the actual Orange Pi 5 Plus.
