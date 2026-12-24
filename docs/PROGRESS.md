## 2026-12-22 — exact FEX artifact and VexRock hosted runtime gate passed

- VexRock PR #19 runtime-validation baseline: `79b7929f84a25476d882d9df16dbdbe3d5b912a0`. Exact-head CI [#51003096887](https://github.com/HelaFaye/VexRock/actions/runs/51003096887) completed successfully. Windows x64 OpenEra build/CTest, x86-64 and native ARM64 shell/script tests, current Armbian board metadata, workflow lint, and the dependent hosted ARM64 FEX/Wine/PE/OpenEra CLI job passed. Other individual OpenEra instruction-candidate jobs were skipped by workflow conditions; this is not the complete OpenEra PR #22 acceptance matrix. The build-boundary and handoff-document fixes were subsequently added to the same PR #19 branch. The latest completed profile and push-CI runs passed; the newest PR aggregate Windows job and ARM64 DDR audit were still running at this handoff.
- FEX lock: `HelaFaye/FEX@6ef390c4948a4ecc616bf3dd8a35b85de4bb9216`. Exact FEX PR workflow [#50996432630](https://github.com/HelaFaye/FEX/actions/runs/50996432630) passed its ARMv8.0 build, selected host-independent tests, and packaging. It published artifact ID `17521083495`, name `fex-arm64-armv8.0-6ef390c4948a4ecc616bf3dd8a35b85de4bb9216`, archive SHA-256 `2539da9bae1077d6ef6c184d0410f65e194610ce8a9317b723603b31a68b9a73`. The manifest explicitly lists self-hosted-RootFS tests that were not run (including FEX Linux/POSIX and gVisor/struct-verifier paths); do not call this a complete FEX conformance run.
- VexRock ARM64 job `157464194284` in the exact-head run fetched and verified that artifact, executed the Ubuntu 24.04 x86-64 FEX guest, installed/started Wine 9.0 inside the guest, executed Wine's built-in Windows `cmd.exe` PE (`Microsoft Windows 10.0.19043` banner), and launched the OpenEra CLI `--help` path (`OPENERA_CLI_HELP=passed`). This is hosted ARM64 guest/process-start evidence, not physical Orange Pi execution, D3D12, GameCore, title or GTA VI compatibility.
- The VexRock core gitlink remains `d3c9f9a9ef7ceccf6d2a4fccdd26c2fc3874a052`. mi50-arm PR #23 includes the QEMU harness and static release-selection correction committed at `fcf9d6cf0748045ed4cc20c892e9e817cb31af58`; subsequent documentation updates remain on the PR #23 integration branch. PR #24 remains open/draft at `1364805cc4c8556bb7d13075ae323c8cb7992638` and adds the generic hash-verified payload staging interface. Keep the VexRock pin unchanged until the payload API is accepted and merged, then update the immutable pin in a separate tested change. The wrapper deliberately fails closed on the current pin.
- QEMU caveat: mi50-arm QEMU run [#50950349835](https://github.com/HelaFaye/mi50-arm/actions/runs/50950349835) did **not** test the PR image candidate. It fetched the earlier published release from source commit `448b0c8347d6185b788f4e785c699dff71d9b566` (raw image SHA-256 `a5e82f47ff7698b56a2b32eac1474fa9e72e06c1aadbd4563214acd4a420f610`), reached the serial login marker after 263 seconds, and logged synchronous external aborts during Rockchip HDMI/DRM register initialization. Do not use this run as exact-head candidate proof or display qualification. The QEMU harness has since been corrected on mi50-arm PR #23; PR run [#51037675866](https://github.com/HelaFaye/mi50-arm/actions/runs/51037675866) passed shell lint, embedded-Python compilation, and the static release-selection contract. Its actual boot job was skipped because the event was `pull_request`, as intended. The PR's broader CI/gfx906 checks were still in progress at this handoff.
- Still unverified: a full VexRock image build, boot of the exact newly built candidate, physical Orange Pi cold boots, MI50 PCIe/BAR/AMDGPU/KFD/ROCm/HIP/Vulkan behavior, display output, Proton/VKD3D-Proton, D3D12/GameCore, and games. No physical hardware test is claimed.

---

## 2026-12-22 — FEX artifact built on GitHub-hosted ARM64; VexRock re-pinned

- FEX PR #1's `Build + Test` jobs had been queued for hours: `ccpp.yml` ran only on self-hosted `ARMv8.0`/`ARMv8.2`/`ARMv9.0` runners, and the fork has none. So the exact-commit artifact for `0d9dd58cfb594027cd74e14ad5a3a7bce73f6f66` could never exist, and VexRock's OpenEra FEX + Wine job failed at artifact fetch, as designed.
- Fork-local FEX changes on PR #1:
  - The self-hosted matrix now runs only when the repository variable `FEX_SELF_HOSTED_RUNNERS` is `true`.
  - A new `vexrock_armv8_0_artifact` job runs on GitHub-hosted `ubuntu-24.04-arm`. `TUNE_ARCH=generic` makes CMake pass `-march=armv8-a+crc`, so the ARMv8.0 baseline comes from compiler flags, not the runner CPU.
  - Fork main's deletions were merged into the branch, keeping the fork-local `AGENTS.md` and `CONTRIBUTING.md`.
  - The fork's telemetry code was fixed: register types in `MemoryOps.cpp`, an integer narrowing in `TelemetryAccess.cpp`, and the API-test link.
  - The `FutexSpin-Timed` tests now measure the wait's own `CNTVCT_EL0` timebase. `CLOCK_MONOTONIC` measured a full 250 ms timeout as 249,997,341 ns on the hosted VM.
  - `CMAKE_INSTALL_LIBDIR=lib` keeps host thunks at `/usr/lib/fex-emu/HostThunks`.
- FEX run [#50996432630](https://github.com/HelaFaye/FEX/actions/runs/50996432630) on `6ef390c4948a4ecc616bf3dd8a35b85de4bb9216` (`pull_request`, `ccpp.yml`) passed:
  - the build with thunks;
  - tests that need no self-hosted RootFS: `api_tests`, `fexcore_apitests`, `emitter_tests`, `thunkgen_tests` and `asm_tests`;
  - packaging, uploading `fex-arm64-armv8.0-6ef390c4948a4ecc616bf3dd8a35b85de4bb9216`.
  - **Not run:** gcc target, FEX Linux, POSIX, gVisor and struct-verifier tests, which need the self-hosted RootFS. The artifact manifest records `build_runner`, `build_host_cpu`, `tests_run` and `tests_not_run`.
- `userpatches/config/fex-source.lock`, `docs/LICENSING.md` and `docs/THIRD_PARTY_INVENTORY.md` now target `6ef390c4948a4ecc616bf3dd8a35b85de4bb9216`. The VexRock OpenEra FEX + Wine job on the new head is the gate for the fetch, verification and runtime of this artifact. No FEX runtime result on this artifact is claimed until that job passes.

## 2026-12-21 — current FEX fork build and VexRock integration status

- VexRock PR #19 remains draft and GitHub reports `mergeable=true`. It includes current `main` `1a6ed5b1bdf0fe2891fb4cc6f46a5b4c0701b0b3` through two-parent merge commit `a06f08d7bb862e812f4a28f05028563319fe74b4`; compare reports 479 ahead / 0 behind. The VexRock source/script behavior remains unchanged from tested code head `1636c60db9fdffe0de39b990160f75049d7719b7`; later commits update documentation and the immutable FEX source pin only. The current progress-document update is documentation-only.
- Exact code-head VexRock CI [#50940180682](https://github.com/HelaFaye/VexRock/actions/runs/50940180682) passed board metadata, workflow lint, and x86-64 plus ARM64 shell lint/script tests. A later pull-request CI run [#50942306960](https://github.com/HelaFaye/VexRock/actions/runs/50942306960) passed those checks and the Windows OpenEra build/CTest, but its dependent ARM64 FEX/Wine job failed closed because it queried the old FEX source pin `f19b5a65...` before the fork workflow was enabled; the API returned 404 for that old source SHA. No upstream PPA/package fallback was attempted.
- GitHub now reports FEX fork workflow `.github/workflows/ccpp.yml` active (workflow ID `463273883`). A no-content-change synchronize commit advanced FEX PR #1 to `0d9dd58cfb594027cd74e14ad5a3a7bce73f6f66`. Its Git tree is exactly identical to the earlier `f19b5a65...` commit; the commit metadata changed only to retrigger PR Actions.
- FEX native `Build + Test` suite [#50949660327](https://github.com/HelaFaye/FEX/actions/runs/50949660327) has queued self-hosted ARMv8.0, ARMv8.2 and ARMv9.0 legs. Other standard FEX PR checks are also queued. None has completed at this status point; FEX has zero workflow artifacts. Native build/test, install tree, artifact verification, and runtime are not yet established.
- VexRock's `userpatches/config/fex-source.lock`, `docs/LICENSING.md`, `docs/THIRD_PARTY_INVENTORY.md`, and this progress record now target FEX `0d9dd58cfb594027cd74e14ad5a3a7bce73f6f66`. New VexRock pull-request CI [#50949832089](https://github.com/HelaFaye/VexRock/actions/runs/50949832089) is queued at head `f1869ec04c951b94bdb5ccaada2da76257ad125f`; the associated profile, kernel cross-build, and DDR-audit workflows are also queued. The exact FEX/Wine artifact-consuming job has not yet run successfully.
- mi50-arm PR #24 remains draft at `1364805cc4c8556bb7d13075ae323c8cb7992638`. Exact-head CI [#50938874857](https://github.com/HelaFaye/mi50-arm/actions/runs/50938874857) and gfx906 compile [#50938874784](https://github.com/HelaFaye/mi50-arm/actions/runs/50938874784) passed. VexRock's platform-core gitlink remains unchanged until the generic payload API is reviewed and merged.
- All three PRs remain draft. No complete VexRock image build, fork-built FEX runtime, Windows PE/Wine result on the new artifact, Proton/game compatibility, or physical Orange Pi 5 Plus + MI50 qualification is claimed.

---

# Progress

## 2026-12-19 — latest exact branch and workflow status

- Current VexRock focused-validation branch head: `392b87585639166e35f9e97debd7a7872afb72f4`. The source/script candidate was last changed at `4a5bed3536588aac6be7721a8ef27af6d301e6f0`; commits after that are documentation-only.
- General CI [#50527715278](https://github.com/HelaFaye/VexRock/actions/runs/50527715278) is running on this branch head. At last poll, workflow lint, Armbian board metadata, and x86-64 shell/script tests passed; ARM64 shell/script tests were still in progress. OpenEra individual candidate builds were skipped by the docs-only path filter.
- Focused native FEX/Wine workflow [#50527715395](https://github.com/HelaFaye/VexRock/actions/runs/50527715395) is also running on this branch head. The Windows x64 OpenEra build with MSVC + C++ Core Check is the active prerequisite; the ARM64 FEX job has not yet started.
- The focused workflow still checks out OpenEra `e8bfac353779d4bb6e95e1916d9599f379332912`, not PR #23's current branch head `1ea0d2a52764d6ce1aa8752337ce4832f2ee4119`. After this run completes, update the pin and rerun before claiming the latest profile/save code was tested under Wine/FEX.
- OpenEra PR #23 source head `62ac30b9d691bf2f9aef8ad548c4d0ce5d9762cb` passed all four jobs in [#50524036681](https://github.com/HelaFaye/OpenEra/actions/runs/50524036681). The docs-only update moved the branch to `1ea0d2a...`; [#50527284910](https://github.com/HelaFaye/OpenEra/actions/runs/50527284910) remains in progress at last poll.
- OpenEra PR #24 remains at `494154f9809d3295be6876827f7f76b7bcb97ffc`, based on the older PR #23 head `62ac30b...`. It is 46 commits ahead / 2 behind the current PR #23 head and is currently non-mergeable. Sync it after PR #23's current CI, finish formatting, and rerun exact-head checks.
- Full handoff and external project comparison: [`docs/HANDOFF-2026-12-19.md`](HANDOFF-2026-12-19.md) and [`docs/ARM64-COMPATIBILITY-LANDSCAPE.md`](ARM64-COMPATIBILITY-LANDSCAPE.md).

The older records below are retained as history. Their earlier branch-head and in-progress labels are superseded by this status.

---


## 2026-12-19 — Wine 9 PE builtin directory search follow-up

- Native ARM64 FEX run [#50519439982](https://github.com/HelaFaye/VexRock/actions/runs/50519439982), with OpenEra `e8bfac353779d4bb6e95e1916d9599f379332912`, passed the Windows x64 build/CTest, provisioned the pinned Ubuntu 24.04 x86-64 guest, installed Wine 9.0 amd64 and i386 packages, and passed the Wine version smoke. The generic Windows PE smoke then failed during prefix initialization because Wine could not locate builtin `kernel32.dll`; OpenEra CLI was correctly not attempted.
- Verified Wine 9.0 source: `WINEDLLPATH` feeds the Unix loader's shared-library lookup, whereas the PE builtin fallback loop reads `WINEDLLDIR0`, `WINEDLLDIR1`, ... and appends the PE architecture subdirectory itself (`x86_64-windows` or `i386-windows`). The previous candidate set only `WINEDLLPATH`; it did not populate the PE loader roots.
- Updated the PE smoke, OpenEra CLI smoke and embedded image-customizer PE helper to export `WINEDLLDIR0` from `libwine:amd64` and `WINEDLLDIR1` from `libwine:i386`, while retaining `WINEDLLPATH` for Unix libraries. Fixtures now require both interfaces and the reported PE-root pair.
- This is a source-backed correction awaiting a fresh native ARM64 run; Windows PE execution and OpenEra CLI startup are still unpassed. No D3D12/VKD3D-Proton, MI50, physical board or GTA VI qualification is claimed.

## 2026-12-19 — OpenEra exact-head pin corrected after syntax regression

- OpenEra integration head `7bd6b543f59daa315edca238f5f23e4b3733c11d` attempted to add the explicit `noexcept` guarantee to the private save-update constructor but duplicated the specifier on its definition. Clang-CL run [#50518862041](https://github.com/HelaFaye/OpenEra/actions/runs/50518862041) stopped at the syntax error; its MSVC and clang-tidy jobs were left running.
- OpenEra corrected the definition without changing behavior and advanced to immutable head `e8bfac353779d4bb6e95e1916d9599f379332912`. This is now the VexRock focused workflow's downstream pin.
- The previous VexRock workflow attempt at `94d9e20af5ddf04fd8ec5bc4037f1588d0a4b5d5` remains preserved as exact-head evidence; the new revision gets a separate run because the FEX workflow concurrency group includes the PR head SHA.
- No FEX/Wine, PE, CLI, Vulkan, D3D12, GameCore, MI50 or physical Orange Pi success is claimed.

## 2026-12-19 — Read-only Vulkan capability evidence collector

- Added `scripts/vexrock-vulkan-capability-audit.sh` to preserve multi-GPU `vulkaninfo` summary/full output, per-GPU Vulkan Profiles JSON where supported, PCI/sysfs identity, active ICD manifest contents, and Mesa/Vulkan package versions.
- Added synthetic two-adapter fixture coverage for per-GPU JSON capture, raw report preservation, missing-tool handling, and refusal to overwrite prior audit output.
- Documented the upstream VKD3D-Proton driver feature requirements and the distinction between enumeration/feature inventory, actual Vulkan workload execution, D3D12 device creation, and title compatibility.
- The change is isolated in the VexRock validation branch; CI covers script control flow only. No Orange Pi/MI50 device report has yet been collected and no VKD3D-Proton readiness is claimed.

## 2026-12-19 — OpenEra exact-head save/LDS test follow-up

- The combined OpenEra [PR #22](https://github.com/HelaFaye/OpenEra/pull/22) now points to corrected source SHA `94d9e20af5ddf04fd8ec5bc4037f1588d0a4b5d5`. This includes the explicit `noexcept` declaration fix, the save-update move-ownership test corrected to retain the original container identity, and the parenthesized LDS reverse-subtract output assertion.
- The preceding OpenEra head `360b8a41bd63a3e633e8ffb0782e08a92c7febde` had passed clang-format/clang-tidy and compatibility docs; Windows CTest then failed two assertions (one move-assignment expectation and one HLSL string spelling), while MSVC C++ Core Check reported C26440 for the private Update constructor. The corrected constructor signature and test assertions are now in the current head. The new exact-head aggregate run is queued.
- VexRock's focused downstream workflow is repinned to the same immutable OpenEra SHA. It will rebuild/test on Windows, then only on success run the native ARM64 FEX/Wine/Windows-PE/OpenEra CLI chain.
- No FEX/Wine success, Vulkan device result, D3D12/VKD3D-Proton compatibility, GameCore title, MI50 or physical Orange Pi qualification is claimed.

## 2026-12-19 — OpenEra exact-head LDS regression follow-up

- The previous dedicated validation [#50514525764](https://github.com/HelaFaye/VexRock/actions/runs/50514525764) built OpenEra `f15543036b4a47299fbb46667b97d756a177e121`. Windows MSVC/Core Check completed the build and CTest but the suite reported 360/362 passed. The two failures were translator string assertions: subword output used decimal masks where the tests expected hexadecimal tokens, and the legacy counter test expected base LDS encodings to write VDST despite the GFX10 operand grammar.
- OpenEra corrected both issues and advanced the integration candidate to `e6a710de7ecc7250780393c422b1a2a6f1ed10c8`. VexRock's focused downstream workflow is now pinned to that immutable SHA. The next Windows build/CTest and dependent FEX/Wine/PE/CLI smoke run are pending.
- Earlier exact-head validation attempts remain preserved as diagnostic evidence. Workflow concurrency is keyed by the pull-request head SHA and `cancel-in-progress: false`.
- No physical Orange Pi/MI50, D3D12/VKD3D-Proton, GameCore title, or GTA VI qualification is claimed.

## 2026-12-19 — OpenEra combined candidate refreshed after compiler and LDS corrections

- OpenEra's combined PR #22 advanced from `a70adbc9a7102c4b1cacf2f3f44c8deecdd37802` through the public-ISA/LLVM LDS VDST correction at `c3d34e33aef9ee656981df2ceb6b56d99b1b41a5`, then fixed the Clang-CL warning-as-error for `Manifest::Blobs` with explicit `.Blobs = {}` initialization.
- Current immutable integration candidate: `f15543036b4a47299fbb46667b97d756a177e121`. The focused downstream workflow now pins this exact revision.
- The Windows x64 combined build and full CTest, then native ARM64 FEX/Wine/Windows-PE/OpenEra CLI gates, remain pending. Earlier VexRock and OpenEra candidate runs stay recorded against their own source heads.
- The focused FEX/Wine workflow now keys concurrency by pull-request head SHA and disables in-progress cancellation. This lets exact-head runs coexist instead of replacing queued validation runs for earlier SHAs.
- No D3D12, VKD3D-Proton, GameCore title, MI50, physical Orange Pi, or GTA VI qualification is claimed.

## 2026-12-19 — Combined OpenEra candidate and independent FEX/Wine gate

- OpenEra's combined candidate PR #22 is now at immutable head `a70adbc9a7102c4b1cacf2f3f44c8deecdd37802`. Its preceding aggregate run [#50513027500](https://github.com/HelaFaye/OpenEra/actions/runs/50513027500) enabled MSVC C++ Core Check successfully, then failed the build on MSVC C4702 in the provider-directory guard. The guard's loop returned on the first entry, making its iterator increment unreachable. The integration candidate now uses a single-entry probe and includes a regression test that an unmarked non-empty provider directory is rejected rather than adopted.
- OpenEra's new exact-head pull-request run [#50513669661](https://github.com/HelaFaye/OpenEra/actions/runs/50513669661) was queued at the last status check. The earlier MSVC failure is not a pass; compatibility docs, Clang-CL, lint and MSVC must all complete against the updated head.
- VexRock PR #18 merged the Wine package-root fix and expanded LDS candidate matrix into `integration/all-open-prs-20261219`. Its run [#50510263000](https://github.com/HelaFaye/VexRock/actions/runs/50510263000) passed x64 and ARM64 shell suites, workflow lint, and Armbian board metadata. The initial combined-fork build pinned to the older OpenEra PR #1 head failed two LDS CTest cases; consequently the dependent FEX/Wine CLI job was skipped. Independent feature-candidate builds remain in progress/queued; do not treat this as an aggregate pass.
- Added a separate `.github/workflows/openera-integration-fex.yml` experiment, pinned to the exact OpenEra combined head above. It builds with MSVC + C++ Core Check + CTest, uploads only the runtime output, then runs on a native ARM64 hosted runner through FEX guest setup, pinned Wine startup, built-in Windows PE execution, and OpenEra CLI `--help`. This does not invoke a title or proprietary content.
- Wine 9's loader uses each `WINEDLLPATH` item as a package/search root and appends architecture-specific PE/Unix directories. The current scripts validate both amd64/i386 package contents and export those package roots. Real PE/CLI results remain pending.
- No D3D12/VKD3D-Proton, GameCore title, MI50, physical Orange Pi, or GTA VI qualification is claimed.
# Progress

## 2026-12-19 — current exact-head handoff and compatibility research

### FEX/Wine validation — PR #20
- Current validation branch `validation/openera-integration-fex-20261219`, head `4a5bed3536588aac6be7721a8ef27af6d301e6f0`, based on integration PR #19 at `d50b746f0f72e22b01e22a076a564651a3152701`.
- General CI [#50526905998](https://github.com/HelaFaye/VexRock/actions/runs/50526905998) passed exact-head workflow lint, Armbian board metadata, and shell lint/script suites on Ubuntu x86-64 and native ARM64.
- Focused [FEX/Wine workflow #50526906029](https://github.com/HelaFaye/VexRock/actions/runs/50526906029) is still in progress at this status check. Its Windows x64 job is building/testing the workflow's pinned OpenEra candidate `e8bfac353779d4bb6e95e1916d9599f379332912`; the dependent native ARM64 FEX job has not yet started.
- The current focused pin is older than OpenEra PR #23's green integration head `62ac30b9d691bf2f9aef8ad548c4d0ce5d9762cb`. Once the current workflow completes, update the immutable downstream pin and rerun on the newer OpenEra head; do not report PR #23 under Wine until that exact head is tested.
- The PE helper now uses separate Wine 9 search interfaces: `WINEDLLPATH` for Unix-side builtin libraries and `WINEDLLDIR0/1` for PE builtins. It also creates a relative `dosdevices/z:` target of `../../..` as an experiment. The earlier run [#50524623273](https://github.com/HelaFaye/VexRock/actions/runs/50524623273) passed guest provisioning and Wine 9.0 version smoke, but the script's Z-drive package-path preflight failed with ENOENT before Wine prefix initialization. It therefore did not execute a Windows PE. The relative-Z follow-up has passed static/script fixture CI only; it remains unproven until the live ARM64 run produces the Microsoft Windows banner.

### Platform integration — PR #19
- Current aggregate branch `integration/all-open-prs-20261219`, head `d50b746f0f72e22b01e22a076a564651a3152701`, based on VexRock `main` `4ee7545db6b72574098cd827b14cade1de92ae5b`.
- General CI [#50521540281](https://github.com/HelaFaye/VexRock/actions/runs/50521540281) failed only at the dependent native ARM64 FEX/Wine Windows-PE stage after the Windows OpenEra aggregate build, board metadata, workflow lint, and both script matrices passed. The OpenEra CLI stage was skipped because PE had not passed.
- The pinned AMDGPU/KFD cross-build [#50521540261](https://github.com/HelaFaye/VexRock/actions/runs/50521540261) completed successfully on this exact head. The pinned Armbian profile and read-only RK3588 DDR extraction checks passed in the same aggregate CI.
- These results validate the source cross-build, board metadata/profile, and read-only userspace audit. They do not validate a flashed image, RK3588 DDR timing/electrical behavior, PCIe enumeration, MI50 driver binding, KFD, Vulkan workloads, or hardware operation.

### OpenEra dependency heads
- OpenEra PR #22 baseline: `e8bfac353779d4bb6e95e1916d9599f379332912`, aggregate run [#50519210500](https://github.com/HelaFaye/OpenEra/actions/runs/50519210500) passed all four jobs.
- OpenEra PR #23 local profile/save integration: `62ac30b9d691bf2f9aef8ad548c4d0ce5d9762cb`, exact-head run [#50524036681](https://github.com/HelaFaye/OpenEra/actions/runs/50524036681) passed MSVC/Core Check, Clang-CL, CTest, compatibility docs, clang-format, and clang-tidy.
- OpenEra PR #24 DirectStorage physical-page destinations: `05b84baaeabde9aa50ce882968fae8854269a973`, exact-head run [#50524859133](https://github.com/HelaFaye/OpenEra/actions/runs/50524859133) passed both compiler/test suites, clang-tidy, and compatibility docs; clang-format alone failed in five changed files. Formatter repair artifact [17324591739](https://github.com/HelaFaye/OpenEra/actions/runs/50524859133/artifacts/17324591739) is available. PR #24 is stacked on PR #23 and remains draft.

### External project landscape
- Added [`docs/ARM64-COMPATIBILITY-LANDSCAPE.md`](ARM64-COMPATIBILITY-LANDSCAPE.md). Highball is an Apple-Silicon/macOS architecture analogue with pinned Wine/renderer components and x86-64 Windows renderer DLLs run through FEX; Hangover is the closest open Linux/ARM64 native-Wine + FEX design; CrossOver has publicly demonstrated an ARM64 Linux preview on Ampere/NVIDIA hardware. None is a drop-in for RK3588/MI50 or GameCore.
- A separate native ARM64 Wine/ARM64EC + FEX module experiment is worth a bounded branch. Keep it independent of the current x86-64 guest/Wine work, use Hangover as a reference, inspect exact license and source revisions, and prove the actual AArch64 Wine+FEX combination before changing VexRock's runtime policy.
- No direct public Xbox Series X|S/GameCore equivalent was identified in this review. Xenia and xemu target earlier Xbox generations and are not substitutes for OpenEra.

### Immediate next steps
1. Let #50526906029 finish; do not cancel its active Windows prerequisite.
2. If the current PE smoke reaches the Windows version banner, stage/launch only OpenEra CLI `--help`; record that as process-start evidence only. If it fails, use the exact trace and do not bypass its assertions.
3. Repin/retest the focused workflow against OpenEra PR #23 head `62ac30b...` after the current run, then reassess whether PR #20 can be folded into PR #19.
4. Apply the formatter artifact to OpenEra PR #24's five named files, inspect the diff, and rerun exact-head CI.
5. Keep native ARM64 Wine/Hangover as a separate feasibility spike; do not alter the currently running x86-64 guest path.
6. Run on actual Orange Pi 5 Plus hardware before making PCIe, AMDGPU, KFD, Vulkan, MI50, display, or gaming claims. Keep Mali-G610 and MI50 per-device evidence separate.
7. Do not install Proton/VKD3D-Proton until the target GPU independently satisfies the pinned release's Vulkan/descriptor requirements and a real Vulkan workload works.
8. Keep OpenEra's GPL-3.0 source in its own repository and preserve its clean-room restrictions. No retail XVC decryption, proprietary payloads, firmware, keys, dumps, or title data in Git/CI.

Historical progress below is retained. Its older branch heads and "pending" labels are superseded where this dated status entry reports newer exact-head results.

---

## 2026-12-19 — Wine 9 PE builtin directory search follow-up

- Native ARM64 FEX run [#50519439982](https://github.com/HelaFaye/VexRock/actions/runs/50519439982), with OpenEra `e8bfac353779d4bb6e95e1916d9599f379332912`, passed the Windows x64 build/CTest, provisioned the pinned Ubuntu 24.04 x86-64 guest, installed Wine 9.0 amd64 and i386 packages, and passed the Wine version smoke. The generic Windows PE smoke then failed during prefix initialization because Wine could not locate builtin `kernel32.dll`; OpenEra CLI was correctly not attempted.
- Verified Wine 9.0 source: `WINEDLLPATH` feeds the Unix loader's shared-library lookup, whereas the PE builtin fallback loop reads `WINEDLLDIR0`, `WINEDLLDIR1`, ... and appends the PE architecture subdirectory itself (`x86_64-windows` or `i386-windows`). The previous candidate set only `WINEDLLPATH`; it did not populate the PE loader roots.
- Updated the PE smoke, OpenEra CLI smoke and embedded image-customizer PE helper to export `WINEDLLDIR0` from `libwine:amd64` and `WINEDLLDIR1` from `libwine:i386`, while retaining `WINEDLLPATH` for Unix libraries. Fixtures now require both interfaces and the reported PE-root pair.
- This is a source-backed correction awaiting a fresh native ARM64 run; Windows PE execution and OpenEra CLI startup are still unpassed. No D3D12/VKD3D-Proton, MI50, physical board or GTA VI qualification is claimed.

## 2026-12-19 — OpenEra exact-head pin corrected after syntax regression

- OpenEra integration head `7bd6b543f59daa315edca238f5f23e4b3733c11d` attempted to add the explicit `noexcept` guarantee to the private save-update constructor but duplicated the specifier on its definition. Clang-CL run [#50518862041](https://github.com/HelaFaye/OpenEra/actions/runs/50518862041) stopped at the syntax error; its MSVC and clang-tidy jobs were left running.
- OpenEra corrected the definition without changing behavior and advanced to immutable head `e8bfac353779d4bb6e95e1916d9599f379332912`. This is now the VexRock focused workflow's downstream pin.
- The previous VexRock workflow attempt at `94d9e20af5ddf04fd8ec5bc4037f1588d0a4b5d5` remains preserved as exact-head evidence; the new revision gets a separate run because the FEX workflow concurrency group includes the PR head SHA.
- No FEX/Wine, PE, CLI, Vulkan, D3D12, GameCore, MI50 or physical Orange Pi success is claimed.

## 2026-12-19 — Read-only Vulkan capability evidence collector

- Added `scripts/vexrock-vulkan-capability-audit.sh` to preserve multi-GPU `vulkaninfo` summary/full output, per-GPU Vulkan Profiles JSON where supported, PCI/sysfs identity, active ICD manifest contents, and Mesa/Vulkan package versions.
- Added synthetic two-adapter fixture coverage for per-GPU JSON capture, raw report preservation, missing-tool handling, and refusal to overwrite prior audit output.
- Documented the upstream VKD3D-Proton driver feature requirements and the distinction between enumeration/feature inventory, actual Vulkan workload execution, D3D12 device creation, and title compatibility.
- The change is isolated in the VexRock validation branch; CI covers script control flow only. No Orange Pi/MI50 device report has yet been collected and no VKD3D-Proton readiness is claimed.

## 2026-12-19 — OpenEra exact-head save/LDS test follow-up

- The combined OpenEra [PR #22](https://github.com/HelaFaye/OpenEra/pull/22) now points to corrected source SHA `94d9e20af5ddf04fd8ec5bc4037f1588d0a4b5d5`. This includes the explicit `noexcept` declaration fix, the save-update move-ownership test corrected to retain the original container identity, and the parenthesized LDS reverse-subtract output assertion.
- The preceding OpenEra head `360b8a41bd63a3e633e8ffb0782e08a92c7febde` had passed clang-format/clang-tidy and compatibility docs; Windows CTest then failed two assertions (one move-assignment expectation and one HLSL string spelling), while MSVC C++ Core Check reported C26440 for the private Update constructor. The corrected constructor signature and test assertions are now in the current head. The new exact-head aggregate run is queued.
- VexRock's focused downstream workflow is repinned to the same immutable OpenEra SHA. It will rebuild/test on Windows, then only on success run the native ARM64 FEX/Wine/Windows-PE/OpenEra CLI chain.
- No FEX/Wine success, Vulkan device result, D3D12/VKD3D-Proton compatibility, GameCore title, MI50 or physical Orange Pi qualification is claimed.

## 2026-12-19 — OpenEra exact-head LDS regression follow-up

- The previous dedicated validation [#50514525764](https://github.com/HelaFaye/VexRock/actions/runs/50514525764) built OpenEra `f15543036b4a47299fbb46667b97d756a177e121`. Windows MSVC/Core Check completed the build and CTest but the suite reported 360/362 passed. The two failures were translator string assertions: subword output used decimal masks where the tests expected hexadecimal tokens, and the legacy counter test expected base LDS encodings to write VDST despite the GFX10 operand grammar.
- OpenEra corrected both issues and advanced the integration candidate to `e6a710de7ecc7250780393c422b1a2a6f1ed10c8`. VexRock's focused downstream workflow is now pinned to that immutable SHA. The next Windows build/CTest and dependent FEX/Wine/PE/CLI smoke run are pending.
- Earlier exact-head validation attempts remain preserved as diagnostic evidence. Workflow concurrency is keyed by the pull-request head SHA and `cancel-in-progress: false`.
- No physical Orange Pi/MI50, D3D12/VKD3D-Proton, GameCore title, or GTA VI qualification is claimed.

## 2026-12-19 — OpenEra combined candidate refreshed after compiler and LDS corrections

- OpenEra's combined PR #22 advanced from `a70adbc9a7102c4b1cacf2f3f44c8deecdd37802` through the public-ISA/LLVM LDS VDST correction at `c3d34e33aef9ee656981df2ceb6b56d99b1b41a5`, then fixed the Clang-CL warning-as-error for `Manifest::Blobs` with explicit `.Blobs = {}` initialization.
- Current immutable integration candidate: `f15543036b4a47299fbb46667b97d756a177e121`. The focused downstream workflow now pins this exact revision.
- The Windows x64 combined build and full CTest, then native ARM64 FEX/Wine/Windows-PE/OpenEra CLI gates, remain pending. Earlier VexRock and OpenEra candidate runs stay recorded against their own source heads.
- The focused FEX/Wine workflow now keys concurrency by pull-request head SHA and disables in-progress cancellation. This lets exact-head runs coexist instead of replacing queued validation runs for earlier SHAs.
- No D3D12, VKD3D-Proton, GameCore title, MI50, physical Orange Pi, or GTA VI qualification is claimed.

## 2026-12-19 — Combined OpenEra candidate and independent FEX/Wine gate

- OpenEra's combined candidate PR #22 is now at immutable head `a70adbc9a7102c4b1cacf2f3f44c8deecdd37802`. Its preceding aggregate run [#50513027500](https://github.com/HelaFaye/OpenEra/actions/runs/50513027500) enabled MSVC C++ Core Check successfully, then failed the build on MSVC C4702 in the provider-directory guard. The guard's loop returned on the first entry, making its iterator increment unreachable. The integration candidate now uses a single-entry probe and includes a regression test that an unmarked non-empty provider directory is rejected rather than adopted.
- OpenEra's new exact-head pull-request run [#50513669661](https://github.com/HelaFaye/OpenEra/actions/runs/50513669661) was queued at the last status check. The earlier MSVC failure is not a pass; compatibility docs, Clang-CL, lint and MSVC must all complete against the updated head.
- VexRock PR #18 merged the Wine package-root fix and expanded LDS candidate matrix into `integration/all-open-prs-20261219`. Its run [#50510263000](https://github.com/HelaFaye/VexRock/actions/runs/50510263000) passed x64 and ARM64 shell suites, workflow lint, and Armbian board metadata. The initial combined-fork build pinned to the older OpenEra PR #1 head failed two LDS CTest cases; consequently the dependent FEX/Wine CLI job was skipped. Independent feature-candidate builds remain in progress/queued; do not treat this as an aggregate pass.
- Added a separate `.github/workflows/openera-integration-fex.yml` experiment, pinned to the exact OpenEra combined head above. It builds with MSVC + C++ Core Check + CTest, uploads only the runtime output, then runs on a native ARM64 hosted runner through FEX guest setup, pinned Wine startup, built-in Windows PE execution, and OpenEra CLI `--help`. This does not invoke a title or proprietary content.
- Wine 9's loader uses each `WINEDLLPATH` item as a package/search root and appends architecture-specific PE/Unix directories. The current scripts validate both amd64/i386 package contents and export those package roots. Real PE/CLI results remain pending.
- No D3D12/VKD3D-Proton, GameCore title, MI50, physical Orange Pi, or GTA VI qualification is claimed.
## 2026-12-19 — DS assembler fixture corrections and exact-head CI pins

- Corrected OpenEra PRs #17–21 to pass raw 8-bit VGPR indices to the DS instruction assembler instead of VOP-encoded `V(n)` operands. Added operand-specific translator assertions so a malformed fixture cannot falsely validate only the presence of an atomic intrinsic.
- Updated VexRock Windows candidate jobs to immutable corrected heads: PR #17 `357b98c1a9f74e4f52ce4a4bfeb6e858c222eb54`; PR #18 `674b540d77b9df7b6cf1eb80e294993a03341372`; PR #19 `2e99dbd9c5bad4f85e71fc7432099198624c1b88`; PR #20 `0a74ba811cefc1b5f57ad17e8102dead064fd269`; PR #21 `238f50e9ebc929c7ce2140fad523becd78a451a9`. PR #16 remains pinned to corrected head `984d6a088b33499ef56aeb0cf7468bfc7a72a15d`.
- Confirmed the VexRock Wine PE script and OpenEra CLI helper pass package/search roots in `WINEDLLPATH`. Wine's loader adds the PE/Unix architecture subdirectories itself; passing `x86_64-windows`/`i386-windows` as the roots was the earlier incorrect hypothesis. The real ARM64 PE smoke remains unpassed and is still the next execution gate.
- Rechecked that the image-customizer's embedded PE smoke remains byte-for-byte identical to the tracked script; fixture assertions check the package-root path form.
- Exact-head Windows and FEX/Wine results for the corrected pins are pending; no game launch or MI50 hardware qualification is claimed.

## 2026-12-19 — Wine loader path correction and LDS atomic follow-up

- Inspected Wine 9.0 `dlls/ntdll/unix/loader.c`: `WINEDLLPATH` values are search prefixes; the loader itself appends the PE machine directory (for example `/x86_64-windows` or `/i386-windows`) and the matching Unix directory. Therefore the `*-windows` child directories must not be passed as the path roots.
- Corrected the PE smoke to pass the `libwine:amd64` and `libwine:i386` package roots, while retaining explicit validation of their PE builtin files and architecture directories. The previous candidate's architecture-subdirectory value was incorrect; this is a source-backed correction to test next, not a claim the FEX/Wine launch now works.
- The Wine trace `load_dll looking for kernel32.dll in (null)` is the Windows loader's per-DLL search-path argument; it does not by itself prove that the process environment's `WINEDLLPATH` is unset. The preserved-prefix/log capture remains in place.
- Refreshed the OpenEra DS_MSKOR Windows job to PR #16's corrected head `984d6a088b33499ef56aeb0cf7468bfc7a72a15d` after the original candidate's Catch2 fixture failed because it encoded DS VGPR operands incorrectly.
- Added a Windows MSVC + C++ Core Check + Catch2 job for OpenEra PR #21's `DS_RSUB`/`DS_INC`/`DS_DEC` atomic variants, pinned to `238f50e9ebc929c7ce2140fad523becd78a451a9`.
- Fresh x86/ARM64 shell matrices, PE smoke, OpenEra #16/#21 Windows jobs, and the native FEX/Wine path remain pending on this branch.

## 2026-12-19 — LDS unsigned subtraction candidate

- OpenEra PR #20 adds atomic lowering for `ds_sub_u32` and `ds_sub_rtn_u32` by adding the modulo-2^32 two's-complement operand with `InterlockedAdd`; only the `_rtn` form writes the pre-operation value to VDST.
- Catch2 covers both decoder/translator paths, checks the unsigned subtraction expression, and verifies the VDST return-mode difference.
- Added a VexRock Windows MSVC + C++ Core Check + Catch2 job pinned to PR #20 head `0a74ba811cefc1b5f57ad17e8102dead064fd269`; exact-head build/test and DXC results are pending.

## 2026-12-19 — LDS narrow-read candidate

- OpenEra PR #19 adds signed and unsigned byte/halfword LDS reads for the existing RDNA2 opcode-table entries, including lower/upper D16 variants. Signed forms sign-extend; unsigned forms zero-extend; D16 forms preserve the untouched half of the destination VGPR.
- Catch2 covers byte and halfword, signed and unsigned, and both D16 destination halves through the public decoder/translator path.
- Added a separate VexRock Windows MSVC + C++ Core Check + Catch2 job pinned to PR #19 head `2e99dbd9c5bad4f85e71fc7432099198624c1b88`; the exact-head run and DXC result are pending.

## 2026-12-19 — LDS byte/halfword store candidate

- OpenEra PR #18 adds `ds_write_b8` translation and changes byte/halfword masked stores to a compare-exchange retry loop so adjacent subword writes do not clobber each other through separate atomic AND/OR operations.
- Catch2 covers `ds_write_b8`, `ds_write_b16`, and `ds_write_b16_d16_hi`, including the byte/halfword masks and high-half source extraction.
- Added a separate VexRock Windows MSVC + C++ Core Check + Catch2 job pinned to PR #18 head `674b540d77b9df7b6cf1eb80e294993a03341372`; exact-head CI and DXC result are pending.

## 2026-12-19 — Parallel LDS compare-store candidate

- OpenEra PR #17 adds native C++ lowering for `ds_cmpst_b32` while preserving the existing `ds_cmpst_rtn_b32` return behavior; Catch2 coverage verifies that only the return encoding writes VDST.
- Added an independent VexRock Windows MSVC + C++ Core Check + Catch2 job pinned to PR #17 head `357b98c1a9f74e4f52ce4a4bfeb6e858c222eb54`.
- This job is intentionally in a separate VexRock PR from the Wine/D S_MSKOR follow-up so its CI run does not cancel the in-flight PR #13 run. The new exact-head CI result is pending.

## 2026-12-19 — Wine builtin DLL search-path follow-up

- Rechecked VexRock exact-head CI run [#50467472835](https://github.com/HelaFaye/VexRock/actions/runs/50467472835): all wired OpenEra Windows MSVC/C++ Core Check/Catch2 jobs, both Linux shell matrices, workflow lint, and Armbian board metadata passed.
- The native ARM64 FEX job still fails at Wine's builtin `kernel32.dll` lookup before any OpenEra binary is staged or launched. Its Wine trace reports the DLL search path as null.
- Corrected the next PE-smoke candidate to pass the package-discovered `x86_64-windows` and `i386-windows` directories themselves through `WINEDLLPATH`, print the selected paths, and keep the image-customizer embedded copy byte-for-byte synchronized with the source script.
- Updated fixture assertions to require the exact architecture-specific directories. Fresh x64/ARM64 CI and the real Wine PE smoke are pending; no Windows PE or OpenEra CLI launch success is claimed.
- OpenEra PR #16 adds native C++ lowering and regression coverage for both `ds_mskor_b32` and `ds_mskor_rtn_b32`; the non-return form does not write VDST, while the `_rtn` form returns the pre-operation value. VexRock CI now has a dedicated MSVC + C++ Core Check + Catch2 job pinned to the exact PR head; its result is pending.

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

## 2026-12-16 — Pinned stock Armbian build baseline

- Audited the repository instructions, documentation, source tree, recent commits, pull requests, issues, and current GitHub Actions state. No open issues or pull requests existed at the start of this work.
- Confirmed the Orange Pi 5 Plus board definition at Armbian framework commit `906a5aed259d29c20329a098445dbfe31d094e78`; its vendor profile selects `LINUXFAMILY=rk35xx`.
- Added a pinned stock desktop profile: Orange Pi 5 Plus, vendor kernel, Ubuntu 26.04 Resolute, and KDE Plasma minimal tier.
- Pinned the Armbian framework, RK35xx Linux source, and Radxa U-Boot source to immutable commit IDs. Added a board-definition SHA-256 guard.
- Added the vendor source override at `userpatches/config/sources/families/rk35xx.conf`, matching the actual family selected by the Orange Pi 5 Plus vendor configuration.
- Added `scripts/build-image.sh`. It requires an existing clean Armbian checkout at the locked commit and validates its origin and board-definition checksum. Its `--check` mode performs preflight only; it does not clone, fetch, pull, reset, or change the supplied checkout.
- Added profile/source-override smoke tests, a dedicated GitHub Actions workflow, and the initial build instructions in `docs/BUILD.md`.
- Local validation passed: Bash syntax checks and `bash tests/test-build-image.sh`.
- Verified that the current upstream `armbian/configng` KDE Plasma definition lists Ubuntu Resolute for `arm64` and `amd64` and defines a minimal tier. This package-definition source is consumed separately through `armbian-config`; its version/YAML revision is not pinned by the framework lock, and actual APT/package resolution still requires a real image build.
- GitHub Actions passed for PR #1 commit `d47a6160153ad67b99feaf6fd2f63d1f030d4e16`: the dedicated pinned-profile workflow and all four existing CI jobs (x64 shell tests, native ARM64 shell tests, workflow lint, and live Armbian board metadata validation).
- PR #1 is open for review: https://github.com/HelaFaye/VexRock/pull/1
- No Armbian image was built in this work. No Orange Pi 5 Plus/MI50 hardware test was performed. PCIe resource assignment, AMDGPU binding, DRM, Vulkan, KFD/ROCm, power, cooling, and application qualification remain open.
- The RK3588 vendor desktop's Panthor overlay concerns the integrated RK3588 GPU; it is not MI50 support or evidence about the external accelerator.


## 2026-12-16 — AMDGPU/KFD kernel configuration audit

- Audited the exact pinned Armbian vendor kernel configuration `linux-rk35xx-vendor.config` and the pinned `armbian/linux-rockchip` source at `ca8deded5f725d8079cbb1520d50a8765c49f7ab`.
- Found that the stock vendor config includes generic DRM, the RK3588 DesignWare/Rockchip PCIe host drivers, ARM SMMU v3, and CMA, but omits `CONFIG_DRM_AMDGPU` and `CONFIG_HSA_AMD`.
- Confirmed the pinned kernel source contains AMDGPU Vega 20 device IDs (gfx906) and KFD's Kconfig permits ARM64. This establishes source-code presence and Kconfig eligibility only, not successful AArch64 compilation or hardware support.
- Confirmed that the Rockchip PCIe host Kconfig depends on `PCI_MSI_IRQ_DOMAIN`; the board-scoped hook therefore requests `CONFIG_PCI_MSI=y` as well as `CONFIG_PCIEAER=y`.
- Added a vendor/Orange Pi 5 Plus-only Armbian `custom_kernel_config` hook requesting `CONFIG_DRM_AMDGPU=m`, `CONFIG_HSA_AMD=y`, PCI MSI, and PCIe AER. The AMDGPU module choice preserves independent operation of the RK3588 integrated display stack.
- Added `scripts/validate-amdgpu-kernel-config.sh` to validate the final post-`olddefconfig` .config, and fixture tests for valid/missing AMDGPU/KFD options and board/branch scoping.
- Added CI coverage for the new hook and validator tests on x86-64 and native ARM64 runners.
- The current AMD ROCm 7.14.1 GPU compatibility matrix does not list MI50/gfx906; the older ROCm 6.3.0 documentation lists MI50 as deprecated. Any older MI50 ROCm route must be documented as community/unsupported, not AMD-supported.
- Not yet done: run the actual pinned kernel `olddefconfig`, inspect its resolved .config, compile the kernel/module, build the image, confirm the selected firmware package's files in the rootfs, verify firmware loading and MI50 binding/KFD, or execute a real GPU workload. No hardware or image qualification is claimed.


## 2026-12-16 — Vega 20 firmware package selection

- Inspected the pinned kernel's AMDGPU firmware declarations for GFX9, SDMA, PSP, SMC, VCE, and UVD.
- Confirmed Ubuntu Resolute publishes `linux-firmware-amd-graphics` as an architecture-independent package. The Resolute-updates file list includes the Vega 20 firmware filenames declared by the pinned driver, including the GFX, SDMA, PSP, SMC, and media blobs, compressed as `.bin.zst`.
- Added that package to `PACKAGE_LIST_FAMILY` only for `orangepi5-plus/vendor`; no firmware binaries are copied into this repository.
- Extended the final kernel-config validator to require `CONFIG_FW_LOADER_COMPRESS=y` and `CONFIG_FW_LOADER_COMPRESS_ZSTD=y`, both already present in the pinned vendor config. Added tests for firmware package scoping and the compression prerequisites.
- This is package-source and configuration evidence only. A real image build must still verify the installed files and kernel firmware-load results; no physical MI50 driver test has been performed.


## 2026-12-16 — Pinned kernel Kconfig resolution CI

- Added `.github/workflows/kernel-config.yml`, which reads the immutable Armbian framework/kernel pins from the project lock and checks out those exact commits.
- The job starts from the framework's `linux-rk35xx-vendor.config`, applies the same AMDGPU module, HSA/KFD, PCI MSI, and PCIe AER options requested by the project hook, runs `make ARCH=arm64 olddefconfig`, and validates the resolved kernel `.config`.
- This catches real Kconfig dependency resolution on the pinned source. It is not a kernel/module compile, image build, firmware-load, driver-binding, or physical hardware test.


## 2026-12-16 — Pinned ARM64 kernel/module cross-build CI

- Extended the pinned-source kernel workflow to install the ARM64 cross toolchain and Linux kernel build dependencies.
- The job checks out the exact Armbian framework and Linux RK35xx commits, starts from the pinned Armbian vendor kernel config, applies AMDGPU/KFD/PCIe options, runs `olddefconfig`, and validates the resolved config.
- It then builds `Image` and `modules` with `ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-` and asserts that the kernel Image and `amdgpu.ko` exist.
- The build is a cross-compile on an Ubuntu x86-64 GitHub runner. It is not a boot test, full Armbian image build, firmware load, MI50 hardware test, or ROCm/HIP workload test.


## AMDGPU scheduler API compatibility patch — 2026-12-16

The pinned-source kernel build previously failed because `include/drm/gpu_scheduler.h` exposes the five-argument `drm_sched_job_init` API (including `drm_client_id`), but the pinned AMDGPU job allocator and its callers still used the old four-argument interface.

Added `userpatches/kernel/rk35xx-vendor-6.1/0001-drm-amdgpu-pass-client-id-to-scheduler.patch`. It updates the AMDGPU allocator declaration/definition, propagates the submitting DRM file's client ID for userspace CS jobs, and supplies zero for internal/KFD jobs. The pinned kernel workflow now verifies and applies this exact patch before Kconfig resolution and cross-build. Exact-head validation is pending; no successful kernel build is claimed yet.


## AMDGPU scheduler API patch validation update — 2026-12-17

The corrected userpatches patch is now accepted by the exact pinned-source workflow. On PR head `b450f40114056bd4780a50afbde495fc7c97a34b`, run [50006300241](https://github.com/HelaFaye/VexRock/actions/runs/50006300241) passed:
- exact pinned framework and kernel source checkout;
- `git apply --check` and application of the AMDGPU scheduler client-ID patch;
- ARM64 Kconfig resolution and the final AMDGPU/KFD config validator.

The full `Image modules` ARM64 cross-build is still in progress. No successful compile, image build, driver binding, or hardware qualification is claimed yet.


## 2026-12-17 — VexRock licensing and source inventory

The repository has since been renamed to the canonical `HelaFaye/VexRock` slug. Added a scoped licensing policy and third-party source inventory on a documentation-only branch. Apache-2.0 is proposed only for original VexRock tooling/docs/tests after rights clearance. Open PR #1's AMDGPU scheduler patch is kernel-derived GPL-2.0-only; PR #2's hook/overlay is an Apache candidate; PR #3's DDR blob and extractor have separate Rockchip terms. The Armbian build, kernel and Radxa U-Boot pins are recorded in the inventory.

No root license, SPDX tags, `.reuse/dep5`, firmware binary or DDR binary was added. PRs #1-#3 remain unmerged in the reviewed main baseline. No image build, firmware modification, board boot or hardware qualification is claimed. Remaining work: review contributor rights, verify exact Rockchip agreement coverage, inventory AMD firmware/package notices, and generate an SBOM/notice bundle from an actual image.

## 2026-12-17 — exact pinned AMDGPU kernel cross-build passed

The updated exact-head run [50006586216](https://github.com/HelaFaye/VexRock/actions/runs/50006586216) completed successfully for PR head `ebc6befba93c13612071c0ec9224305dd3eecca6`.

- The workflow applied `userpatches/kernel/rk35xx-vendor-6.1/0001-drm-amdgpu-pass-client-id-to-scheduler.patch` to the exact pinned Linux source.
- ARM64 `olddefconfig` completed and the AMDGPU/KFD, PCI/MSI, PCIe/AER, Rockchip host, ARM SMMU and compressed-firmware configuration assertions passed.
- The `Image modules` build completed. The log identifies `arch/arm64/boot/Image` as an ARM64 boot image and `drivers/gpu/drm/amd/amdgpu/amdgpu.ko` as an AArch64 ELF relocatable module.
- This supersedes the earlier failed run/comment [49764434474](https://github.com/HelaFaye/VexRock/actions/runs/49764434474), which reported the scheduler API mismatch before the compatibility patch was corrected.

This is pinned-source AArch64 cross-build evidence only. No bootable Armbian image, Orange Pi hardware, PCIe/BAR allocation, firmware loading, AMDGPU binding, DRM/Vulkan, KFD, ROCm/HIP execution, or sustained GPU stability has been demonstrated.

## 2026-12-16 — Guarded image customization hook

- Added `userpatches/customize-image.sh`, using Armbian's documented chroot hook and the four documented arguments (release, Linux family, board, desktop selection).
- The hook is narrowly scoped to the pinned `resolute/rk35xx/orangepi5-plus/yes` desktop target. Other targets are left unchanged.
- Added `userpatches/overlay/etc/profile.d/vexrock-gpu.sh`. It sets `HSA_USERPTR_FOR_PAGED_MEM=0` for interactive shells on the documented non-coherent RK3588 PCIe host. It explicitly does not spoof the MI50 gfx version or set experimental `RADV_PERFTEST` flags.
- The hook does not install packages, enable services, change PCIe configuration, pin IRQs, configure zram, flash firmware, or claim GPU support. Systemd services must receive their own reviewed environment configuration.
- Added `tests/test-customize-image.sh` for target scoping, idempotent overlay installation, permissions, and missing-overlay rejection; added Bash syntax and test execution to the existing x64/native-ARM64 CI matrix.
- PR #2 remains stacked on PR #1. Its branch has now incorporated the synchronized PR #1 head `0a1351fc58769e201573ba197b4a4b75dcf11c1a` via a two-parent merge commit; the customization hook remains a separate change.
- Exact-head CI run [50004684039](https://github.com/HelaFaye/VexRock/actions/runs/50004684039) passed on head `558cfe420c48ec7b0f141db6da4b5ed06610e31e`: x64 ShellCheck/tests, native ARM64 ShellCheck/tests, actionlint, and current Armbian board metadata validation.
- No full image build or physical Orange Pi/MI50 test has been performed. CI validates the hook and fixture behavior only.

## 2026-12-17 — Establish VexRock dependency on the shared mi50-arm core

- Confirmed the ownership boundary: `HelaFaye/mi50-arm` is the common RK3588/MI50 platform core; VexRock is the downstream Orange Pi gaming distribution. Kernel/AMDGPU/KFD/coherency/firmware/ROCm platform work belongs in the core; gaming desktop packages, FEX/Wine/Proton, VKD3D-Proton, controllers, launchers, and per-game configuration belong in VexRock.
- Added `.gitmodules` and the immutable `platform/mi50-arm` gitlink, pinned to core main commit `6ba8629ca3b32f0c9fbafc56a79c9eb2625786b5`. Added `userpatches/config/platform-core.lock` and `scripts/validate-platform-core.sh` / `tests/test-platform-core.sh` to cross-check the gitlink, lock, submodule URL, and checked-out SHA.
- Updated CI to initialize the pinned submodule and run the pin-validation test on x86-64 and native ARM64 runners.
- Documented the downstream boundary and image-build limitation in `docs/PLATFORM-CORE.md`. The core currently provides a platform base image; VexRock still needs a reviewed downstream overlay contract before it can produce a complete gaming image.
- Deliberately did not import VexRock PR #10's separate RK35xx vendor kernel path. It must be reconciled with the shared core before any image-build integration; no duplicate AMDGPU/KFD patch stack is intended.
- This branch has not yet passed its new exact-head CI. No VexRock gaming image has been built, and no physical Orange Pi/MI50 or GTA VI test has been performed.

### Exact-head CI — VexRock core pin

- The first run of the new branch exposed a ShellCheck warning: the parsed gitlink path was not used. The validator was tightened to compare the path as well as gitlink mode, type and SHA.
- Final exact-head workflow run [50215915390](https://github.com/HelaFaye/VexRock/actions/runs/50215915390) (run #76) passed all four jobs at commit `480b1bf4b745c1b269972bc2fd91a8feba47cabf`: x86-64 shell lint/tests, native ARM64 shell lint/tests, workflow lint, and live Armbian board metadata.
- Both native architectures checked out `platform/mi50-arm` at the immutable lock SHA and passed `tests/test-platform-core.sh`.
- The evidence is limited to repository metadata and script CI. It is not a platform image build, board boot, PCIe/AMDGPU/Vulkan/KFD test, or game execution.

## 2026-12-17 — VexRock downstream Vulkan diagnostic layer

- Added `scripts/vexrock-customize-image.sh`, a target-guarded Armbian downstream hook for Resolute / Orange Pi 5 Plus / ARM64 / desktop images. It adds only `gamemode`, `mesa-vulkan-drivers`, `vulkan-tools`, `vulkan-validationlayers`, and `xwayland`; it does not replace the shared kernel, AMDGPU/KFD, coherency, firmware, or ROCm layer.
- Added `/usr/local/bin/vexrock-runtime-check` and `/etc/vexrock/runtime-policy.conf`. The utility reports FEX/Wine/Proton tool availability and captures the current Vulkan device summary; this is a diagnostic, not a hardware-qualification test.
- Added `tests/test-vexrock-customize-image.sh` with fake dpkg/apt-get, temporary rootfs, and negative tests for wrong release, board, desktop mode, and architecture. CI now runs the test and ShellCheck.
- Ubuntu package catalogue evidence checked on 2026-12-17: Resolute ARM64 packages are available for mesa-vulkan-drivers, vulkan-tools, vulkan-validationlayers, xwayland, and gamemode. No package is pulled from an external PPA.
- FEX Resolute ARM64 host packages are now version-pinned and the x86-64 guest provisioning command is implemented. The remaining validation is actual package installation on a Resolute image, actual guest download/extraction on the gaming user, and a synthetic FEX x86-64 process test. Windows Wine/Proton and VKD3D-Proton remain separate.
- Updated the VexRock gitlink and lock to mi50-arm PR #22 head `e05c4df0043d14bf651cb1bb0aaa99c37f9d2e71`, which provides the downstream hook interface. This is a stacked review dependency, not a production pin until PR #22 passes exact-head CI and merges.
- No full VexRock image build, Orange Pi boot, MI50 PCIe/Vulkan test, FEX/Wine/Proton runtime test, or GTA VI launch has been performed.


### Shared core validation update — 2026-12-17

- mi50-arm PR #22 exact head `e05c4df0043d14bf651cb1bb0aaa99c37f9d2e71` passed standard CI run [50218101093](https://github.com/HelaFaye/mi50-arm/actions/runs/50218101093) and GFX906 compile workflow [50218101095](https://github.com/HelaFaye/mi50-arm/actions/runs/50218101095).
- The GFX906 workflow successfully compiled a test HSACO kernel and the bitsandbytes HIP backend for gfx906, and passed x86-64/AArch64 libdrm compile experiments. The physical self-hosted MI50 job was skipped. These are compile results, not GPU execution or Orange Pi hardware qualification.
- Advanced VexRock's submodule and lock candidate to the exact tested core PR head. It remains a draft dependency until core PR #22 merges; the VexRock exact-head CI must pass again on the updated gitlink.

## 2026-12-17 — Add VexRock image build delegation wrapper

- Added `scripts/build-vexrock-image.sh`. It verifies the immutable platform-core gitlink, clean VexRock checkout, expected GitHub origin, tracked customizer, and SHA-256, then exports the downstream source identity and calls the pinned core runner.
- Supports `all` for the first core+VexRock image build and `image` to reuse a previously built MI50 ROCm prefix. Both support the core's non-writing `--check-only` preflight. It requires an explicit `MI50_BUILDER_ROOT` outside the VexRock checkout and does not expose image publication.
- Added `tests/test-build-vexrock-image.sh` to check help, missing/external storage, and unsupported modes; added it to CI. ShellCheck is already applied to all scripts/tests.
- Updated the operator documentation and plan. The first image has not yet been built; CI validates wrapper guardrails only. The next target-side step is local `all --check-only` on the configured x86-64 builder, then a full build and physical Orange Pi/MI50 qualification.

### Exact-head VexRock integration CI — 2026-12-17

- VexRock PR #12 is now stacked directly on PR #11's verified core-pin branch; its diff contains only the downstream gaming-layer changes.
- Exact-head workflow run [50219113075](https://github.com/HelaFaye/VexRock/actions/runs/50219113075) passed all four jobs at commit `8aa053eec736756fa4bb21b8387411ae316ccbde`: x86-64 shell lint/tests, native ARM64 shell lint/tests, workflow lint, and upstream Armbian board-metadata validation.
- Both architecture jobs passed the shared `mi50-arm` gitlink check, VexRock customizer fixture, build-wrapper guard test, ShellCheck, Bash syntax, and existing diagnostic tests.
- This validates repository integration and script guardrails only. It does not build the image, boot the Orange Pi, execute Vulkan on the MI50, install FEX/Wine/Proton/VKD3D, or launch GTA VI.

## 2026-12-17 — Verify FEX host packages on Resolute

- Fetched the official FEX PPA's live Resolute ARM64 package index. It publishes `fex-emu-armv8.0`, `fex-emu-armv8.2`, `fex-emu-armv8.4`, and `fex-emu-wine`, all at version `2612.1-1~r`.
- Updated the VexRock customizer to request `fex-emu-armv8.0=2612.1-1~r` and `fex-emu-wine=2612.1-1~r` from the official FEX PPA. The companion `fex-emu-wine` package is not the Windows Wine/Proton runtime.
- Captured the package-index SHA-256 entries: ARMv8.0 host package `a13b7b4bc7911e3a9f0f29c8aaeb5d576930846525529afa6fae30396d91b205`; FEX companion `146bcf48276fd8d57bbf799ff0297113ff62972449cb0651694b48ce62de6532`. The build currently pins package versions and relies on apt's signed repository metadata; CI tests command selection with fake apt tools, not a real network download.
- FEX's official RootFS catalog provides Ubuntu 24.04 x86-64 SquashFS at `https://rootfs.fex-emu.gg/Ubuntu_24_04/2026-08-11/Ubuntu_24_04.sqsh`, catalog XXH3-64 hash `3517e0e5ea25a473`. No Ubuntu 26.04 guest is listed. Per-user download, archive hash verification, extraction into a writable `RootFS/Ubuntu_24_04/` directory, and default selection are implemented in `vexrock-setup-fex-rootfs`.
- Corrected the runtime policy so the FEX ARM64 host runtime and the x86-64 guest RootFS are separate states. Windows Wine/Proton, VKD3D-Proton, and game launch remain deferred.
- Latest VexRock exact-head CI run [50219944706](https://github.com/HelaFaye/VexRock/actions/runs/50219944706) passed all four jobs, including the customizer and build-wrapper fixtures on x86-64 and native ARM64. This validates the scripted install intent only; no FEX package has yet been installed in a built image or run on RK3588.

## 2026-12-17 — Add per-user FEX guest RootFS provisioning

- Added `scripts/vexrock-setup-fex-rootfs.sh` and installed it as `/usr/local/bin/vexrock-setup-fex-rootfs` from the downstream image customizer.
- The setup command must run as the gaming user, not root or from a Steam compatibility environment. It follows FEX's legacy/XDG data and config directory precedence (including `FEX_APP_CONFIG_LOCATION` priority), downloads the catalogued Ubuntu 24.04 x86-64 SquashFS archive, verifies the official XXH3-64 hash `3517e0e5ea25a473` by invoking `FEXRootFSFetcher <file>`, and selects `RootFS=Ubuntu_24_04.sqsh` in that user's FEX `Config.json` without discarding other settings. `--check` recomputes the archive hash; `--status` checks only file/config presence and is used by the runtime report to avoid rehashing a large guest on every report.
- Existing valid archives are reused. Existing mismatched archives, malformed FEX configuration, root invocation, and concurrent/stale provisioning lock conditions fail closed. Downloads use a temporary file and are renamed into place only after hash validation.
- Added `squashfs-tools` to the Resolute ARM64 user-space package set. Ubuntu's Resolute ARM64 package index lists version `1:4.7.5-1`, which provides `unsquashfs` for extracting the FEX guest into a writable directory.
- Added `tests/test-vexrock-fex-rootfs.sh`: fake curl/fetcher/unsquashfs fixture exercises first install, hash verification, writable guest extraction, XDG placement, preservation of existing config fields, custom config override precedence, Steam-context refusal, idempotent reruns, and corrupt/malformed fail-closed behavior. The image-customizer test also compares the installed helper byte-for-byte with its tracked source.
- Added the test and ShellCheck coverage to the x86-64 and native ARM64 CI matrix. This is synthetic test evidence; it does not download the real guest or prove FEX execution on RK3588.
- The next validation gate is an actual guest download/install in a built VexRock image as a non-root gaming user, followed by a minimal FEX x86-64 user-space test. Windows Wine/Proton and VKD3D-Proton remain uninstalled.

### Writable guest refinement

- The downloaded `.sqsh` is a read-only filesystem image. To support installing x86-64 guest packages later, VexRock now installs `squashfs-tools` and extracts the verified image with `unsquashfs` into the gaming user's writable `RootFS/Ubuntu_24_04/` directory.
- FEX `Config.json` now selects the directory name `Ubuntu_24_04`, not the compressed archive filename. The original `.sqsh` is retained to allow a future full XXH3-64 integrity check.
- The test fixture supplies a fake `unsquashfs`, verifies the guest has executable `bin/bash` and Ubuntu 24.04 `etc/os-release`, checks config selection and proves repeat setup does not redownload or re-extract.
- Ubuntu Resolute ARM64 package index reports `squashfs-tools` version `1:4.7.5-1` (includes `unsquashfs`). Source: [Ubuntu Resolute ARM64 package metadata](https://aptpeek.dev/ubuntu/resolute/main/arm64/squashfs-tools/1%3A4.7.5-1).

## 2026-12-17 — Writable x86-64 FEX guest and execution smoke command

- Changed per-user RootFS setup from selecting the read-only `.sqsh` file to extracting the verified image with `unsquashfs` into a writable `RootFS/Ubuntu_24_04/` directory. FEX `Config.json` now selects `RootFS=Ubuntu_24_04`. The compressed archive remains alongside the extracted guest for future XXH3-64 rechecks.
- Replaced `squashfuse` with `squashfs-tools` in the Resolute ARM64 image package set. The public package index lists ARM64 `squashfs-tools` version `1:4.7.5-1`, which provides `unsquashfs`.
- Expanded `tests/test-vexrock-fex-rootfs.sh` with a fake `unsquashfs`; it checks the extracted guest has executable `/bin/bash` and an Ubuntu 24.04 `/etc/os-release`, config selects the directory, and repeat runs do not re-download/re-extract. Corrupt archive and malformed config cases remain fail-closed.
- Added `scripts/vexrock-fex-smoke.sh`, an explicit non-root command. It performs the full RootFS archive check and runs `FEXBash -c` to verify the guest reports `uname -m=x86_64`.
- Added `tests/test-vexrock-fex-smoke.sh` and installed the smoke command through the VexRock image customizer. CI runs both new FEX tests on x86-64 and native ARM64, with ShellCheck.
- FEX source `Source/Tools/FEXBash/FEXBash.cpp` confirms that command mode invokes `FEX /bin/sh -c` inside the configured RootFS. This establishes the correct smoke-test mechanism; no actual FEX execution on the board has been demonstrated yet.

## 2026-12-17 — Add x86-64 Wine guest fallback

- Added `scripts/vexrock-fex-guest-chroot.sh` around the FEX RootFS project's supported `chroot.py chroot` workflow. It checks `sudo`, mount tools, `patchelf`, `readelf`, `ldd`, `FEX`, and `FEXServer`; it refuses stale mountpoints and Steam compatibility contexts; it runs an interactive guest shell or a supplied package command.
- The wrapper records the guest command's exit code in the guest's `/var/tmp` and reads it after `chroot.py` moves `/var/tmp` into its backup area. This compensates for upstream `chroot.py` returning success after a child command exits even when that child command failed.
- Added `scripts/vexrock-install-guest-wine.sh`. It is a per-user opt-in; it invokes the chroot wrapper to run `apt-get update` and install the exact Ubuntu Noble amd64 packages `wine64=9.0~repack-4build3` and `wine64-preloader=9.0~repack-4build3`, then discovers and checks the actual Wine loader path via `dpkg-query`.
- Verified the Ubuntu package metadata: `wine64` depends on `libwine` (same version); `wine64-preloader` is available at the same version. This is a minimal x86-64 guest fallback, not Proton or a complete D3D12 stack.
- Added fake-chroot fixtures for the chroot wrapper and guest Wine installer, including real command exit-status propagation. Exact-head VexRock CI run [50226355669](https://github.com/HelaFaye/VexRock/actions/runs/50226355669) passed both x86-64 and native ARM64 test matrices, including the chroot wrapper, guest RootFS, FEX smoke, customizer, build wrapper, ShellCheck, actionlint and Armbian board metadata.
- FEX 2612 release notes now describe updated ARM64EC AVX support in Wine and removal of a downstream Wine patch. The PPA's `fex-emu-wine` modules are installed on the ARM64 host, but no ARM64 Wine is bundled. FEX's ARM64EC guide still documents a custom Wine fork as the best-results path; keep ARM64EC as a separate experiment until a current upstream-compatible Wine build is produced and tested.
- No actual guest package install, FEX process run, Wine launch, Vulkan workload, image build, physical board boot, or GTA VI execution has been performed.

## 2026-12-17 — Add Wine-under-FEX startup smoke command

- Added `scripts/vexrock-wine-smoke.sh`, an unprivileged user-level command that first verifies the per-user FEX guest/archive, executes a package-database lookup for the installed `wine64` loader inside FEXBash, runs `wine64 --version`, and requires a Wine 9.x version string.
- Added `tests/test-vexrock-wine-smoke.sh` and installed the command in the image customizer. CI tests the successful version marker and rejects wrong guest architecture, wrong Wine major, FEX launch failure, and Steam compatibility context.
- The command validates FEX guest shell + Wine loader startup only. It does not launch a Windows PE executable, exercise WoW64/ARM64EC, create a Wine prefix, test graphics, or run GTA VI.

## 2026-12-17 — Wine loader startup under FEX

- Added `scripts/vexrock-wine-smoke.sh`, installed as `vexrock-wine-smoke` for the gaming user. It verifies the guest archive/hash, runs the installed `/usr/lib/wine/wine64 --version` through FEXBash, requires the guest to report `x86_64`, and requires Wine 9.x.
- Added `tests/test-vexrock-wine-smoke.sh` and byte-for-byte customizer integration coverage. The fixture mocks FEXBash and rejects the wrong guest architecture, wrong Wine major, Steam compatibility environments, and FEX launch errors.
- Latest exact-head CI run [50228282011](https://github.com/HelaFaye/VexRock/actions/runs/50228282011) passed all four jobs at `44be6d562e9c680e9237123a73b43f2763cb9d93`: native x86-64 script/lint tests, native ARM64 script/lint tests, workflow lint, and live Armbian board metadata.
- CI exercises fake FEX/Wine output; it does not start Wine on the real guest or run a Windows PE executable. The next target-side gates are actual FEX guest extraction, guest Wine package installation, Wine 9.x startup, then a minimal x86-64 Windows PE program before any Direct3D 12/VKD3D-Proton test.

## 2026-12-17 — Add Windows PE smoke under Wine/FEX

- Added `scripts/vexrock-windows-pe-smoke.sh`, installed as `vexrock-windows-pe-smoke`. It runs Wine's built-in x86-64 `cmd.exe /c ver` in a temporary prefix via FEXBash and requires both the x86-64 guest marker and a `Microsoft Windows` version banner.
- Added `tests/test-vexrock-windows-pe-smoke.sh`; the fixture rejects wrong guest architecture, missing/false version banner, FEX launch failure, and Steam compatibility context. The image customizer verifies its embedded copy matches the tracked script.
- The first fixture used an overly broad `*Windows*` check, which accepted a negative test string. The implementation and fixture were tightened to require `Microsoft Windows`.
- Exact-head VexRock CI run [50229187973](https://github.com/HelaFaye/VexRock/actions/runs/50229187973) passed all four jobs at `cb4d81c4a12062d21e7e5878d59999f31f3fce06`: x86-64 scripts/tests, native ARM64 scripts/tests, workflow lint, and live Armbian board metadata.
- Evidence is still synthetic: CI mocks FEXBash output. The command has not yet been run against the real guest on the Orange Pi. It does not test third-party Windows PE files, Direct3D 12, VKD3D-Proton, or GTA VI.

### Exact-head Windows PE smoke CI — 2026-12-17

- Exact-head run [50229509045](https://github.com/HelaFaye/VexRock/actions/runs/50229509045) passed the full x86-64 and native ARM64 matrices after the Windows PE smoke helper and documentation landed. The run covered the Windows PE smoke wrapper, FEX/Wine startup wrapper, guest Wine installer, guest chroot wrapper, RootFS setup, customizer, image wrapper, ShellCheck, workflow lint, and Armbian metadata.
- The Windows PE smoke wrapper requires the exact `Microsoft Windows` banner from Wine's built-in `cmd.exe /c ver`. An earlier false-positive that accepted any occurrence of the word `Windows` was corrected before this green run.
- Evidence boundary: FEXBash output is mocked in CI. No Wine process, cmd.exe PE, user game executable, D3D12 workload, or GTA VI session has been run on the actual Orange Pi/MI50.


## 2026-12-17 — Reconcile repository ownership boundaries

- Re-read the branch's root `AGENTS.md`, `README.md`, `docs/PLAN.md`, and `docs/PLATFORM-CORE.md` before continuing the gaming integration.
- Reconciled the VexRock architecture document with the four-repository ownership model: `mi50-arm` remains the shared platform foundation; VexRock owns gaming distribution and GTA VI-specific compatibility; Carbide remains the separate hardened Proxmox/serving distribution; OmniCortex remains its independently maintained AI workbench. No direct VexRock dependency on Carbide or OmniCortex is implied.
- Removed stale references assigning title compatibility/runtime ownership to an unlisted `VIctory` repository. GTA VI compatibility remains in VexRock, consistent with its stated game-compatibility ownership.
- Exact-head CI before this documentation-only reconciliation passed on VexRock PR #12 head `c2b339a6f5a8bb1e2dba5d281e46479ddc10240f` (run [50229697135](https://github.com/HelaFaye/VexRock/actions/runs/50229697135)); VexRock PR #11 head `8ec9ef1efc7a22f69d0a1d9db97274baca90749c` passed run [50218147953](https://github.com/HelaFaye/VexRock/actions/runs/50218147953); mi50-arm PR #22 core contract head `e05c4df0043d14bf651cb1bb0aaa99c37f9d2e71` passed standard CI [50218101093](https://github.com/HelaFaye/mi50-arm/actions/runs/50218101093) and gfx906 compile checks [50218101095](https://github.com/HelaFaye/mi50-arm/actions/runs/50218101095).
- These CI runs are historical evidence for the prior code heads. The new documentation commits require fresh exact-head PR CI. No image build, Orange Pi boot, physical MI50/Vulkan test, real FEX guest execution, Wine/Windows PE runtime test, or GTA VI launch is claimed.
- Next: verify the new documentation head and exact-head CI; then resolve the stacked core dependency/review state and move from mocked FEX/Wine tests to a real VexRock image and target-side validation. Keep Proton/VKD3D-Proton and GTA VI execution gated on measured Vulkan/D3D12 capability.


## 2026-12-17 — Verify GTA VI target platform and package boundary

- Checked Rockstar's current platform/edition support and launch announcement. As of 2026-12-17, the available GTA VI release is listed for PlayStation 5 and Xbox Series X|S; no Windows PC edition is listed. Sources: [Rockstar platform/edition support](https://support.rockstargames.com/articles/4QfG4FmZCf5W1gS8jy4UVT/grand-theft-auto-vi-platform-editions-and-versions) (last updated 2026-11-18) and [Rockstar launch announcement](https://www.rockstargames.com/newswire/article/39akk424a9oo53/grand-theft-auto-vi-now-available) (2026-11-19).
- Verified Microsoft's GDK package distinction: Xbox console games use XVC; Windows PC games use MSIXVC. Source: [Microsoft game-package guidance](https://learn.microsoft.com/en-us/gaming/game-publishing/tutorial-xbox-managed/how-to-create-a-package).
- Consequence: the existing FEX x86-64 Linux guest + Wine path is generic Windows-PC groundwork, not an Xbox Series runtime. The Wine `cmd.exe /c ver` smoke exercises a generic Windows PE path only; it does not validate XVC parsing/install/launch, Xbox OS/GDK services, or GTA VI. No PC executable is available to test based on the current official platform listing.
- Updated `docs/PLATFORM-CORE.md` and `docs/PLAN.md` to make this a hard compatibility gate, keep Xbox package feasibility separate from Wine, and prohibit GTA VI claims based on mocked Windows-PE CI. Any future console-package research must keep proprietary game packages, keys, dumps, and assets out of git/CI.
- This is a source/documentation audit only. No console package was accessed, no Xbox runtime was implemented, and no GTA VI process was launched. The new documentation head still requires exact-head CI; previous green CI runs do not validate these new commits.


## 2026-12-17 — Add OpenEra Windows x64 / ARM64 FEX-Wine CI experiment

- Audited external `PlutonusDev/OpenEra` at immutable commit `4512c123b1c4330e91daa361ebd2cc5c04b63573`. The project is GPL-3.0, Windows x64-only, early GameCore compatibility work, and follows a strict clean-room policy. Its XVC parser is limited to unencrypted metadata; encrypted package/decryption support is explicitly out of scope. The code remains external: nothing from OpenEra was copied or vendored into VexRock.
- Verified upstream CI for that exact OpenEra commit: [run 47327138219](https://github.com/PlutonusDev/OpenEra/actions/runs/47327138219) passed Compatibility docs, MSVC + C++ Core Check build/tests, Clang-CL build/tests, and clang-format/clang-tidy. This is upstream Windows x64 evidence only.
- Added two conditional jobs to the existing VexRock PR workflow. The Windows job builds and tests the pinned OpenEra source and uploads only its app/runtime output. The dependent native ARM64 job installs FEX 2612.1 Noble ARM64 packages, provisions the real FEX Ubuntu 24.04 x86-64 guest, installs the existing pinned Wine guest packages, executes the FEX/Wine/Windows-PE smokes, and attempts only `openera.exe --help` through FEXBash/Wine. No title folder, game executable, XVC/MSIXVC package, key, dump, or proprietary game payload is involved.
- Verified that the official FEX PPA publishes ARM64 `fex-emu-armv8.0` and `fex-emu-wine` packages at version `2612.1-1~n` (2026-12-11 package uploads). This is the Noble package revision; the Resolute image's `~r` pin remains unchanged.
- Hardened the CI step after review: OpenEra output existence is checked after the build; helper scripts created through the contents API are chmod'd executable in the ephemeral runner; the test executable is staged into the guest's writable `/tmp` rather than root's private home; and the failure log quoting was corrected.
- The new workflow jobs are implemented but **have not yet returned an exact-head result**. No OpenEra process-start success is claimed, and no FEX/Wine runtime, GameCore API, title loading, Vulkan/D3D12, XVC, or GTA VI functionality is qualified by the upstream Windows CI.
- Still unverified: whether Wine in the FEX guest can load OpenEra's Windows runtime dependencies, whether OpenEra's Windows desktop-D3D12 architecture can be adapted to Linux/VKD3D-Proton, whether gfx906 meets the required graphics feature set, and whether any lawful supported unpacked GameCore title input path exists. Keep encrypted retail XVC handling out of scope.
- No VexRock image build or physical Orange Pi 5 Plus + MI50 test was run. Hardware-specific diagnostics and Vulkan workload testing require the actual target and will be requested locally only when automated CI cannot provide meaningful evidence.


## 2026-12-18 — Correct FEX smoke command in image customizer

- The first real ARM64 FEX run (CI #172, [50234508595](https://github.com/HelaFaye/VexRock/actions/runs/50234508595)) installed FEX 2612.1 and Wine prerequisites, downloaded the official 501 MB Ubuntu 24.04 x86-64 RootFS, verified its catalog hash, and extracted the writable guest. It then exposed a stray closing parenthesis in the tracked `vexrock-fex-smoke.sh` command before guest shell execution. Corrected that command at `224b76a` and added a regression assertion that the guest command parses as POSIX shell.
- The following CI run #174 used head `69264fa17b0724d9596e37728c437fedcda7d23e`. Workflow lint passed, Armbian board metadata validation passed, and the Windows OpenEra build started. Both x64 and ARM64 shell matrices stopped in the shared image-customizer test because its embedded copy of the FEX smoke command did not match the tracked script after the syntax fix. Corrected the embedded command at `ee1abe2`.
- Exact-head CI for `ee1abe22c80847a679bbbc65e052e5e5fc3b8eb6` is pending. No OpenEra CLI-under-Wine result, GameCore title run, Vulkan/D3D12 qualification, or physical-board test is claimed yet.


## 2026-12-18 — Use owned OpenEra fork and correct Wine prefix initialization

- User clarified that the active OpenEra repository is `HelaFaye/OpenEra`. Its `main` is identical to parent `PlutonusDev/OpenEra` at baseline `4512c123b1c4330e91daa361ebd2cc5c04b63573`. The VexRock CI workflow now checks out the owned fork, pinned to candidate commit `ffc3f41df928c45e1605ac642acf305b11805229` from [OpenEra PR #1](https://github.com/HelaFaye/OpenEra/pull/1), which contains the RDNA2 VOP1 and texture-layout validation fixes.
- VexRock CI run [#176 / 50237241951](https://github.com/HelaFaye/VexRock/actions/runs/50237241951) completed with these results: Armbian board metadata validation passed; x86-64 and ARM64 ShellCheck/script-test matrices passed; workflow lint passed; the pinned OpenEra baseline Windows MSVC + C++ Core Check build/tests passed; the native ARM64 job installed FEX 2612.1, hash-verified and provisioned the writable Ubuntu 24.04 x86-64 guest, and passed the real guest-shell FEX smoke.
- The same ARM64 job installed Wine 9.0 and passed `wine64 --version` through FEX. Its first real Windows-PE `cmd.exe /c ver` test failed with `wine: could not load kernel32.dll, status c0000135`. The failure is before OpenEra launch and does not indicate an OpenEra defect.
- Diagnosis: the guest installer had installed only `wine64` and `wine64-preloader`; it did not install Ubuntu's `wine` standard-suite package, which supplies the `wineboot-stable` prefix bootstrap utility. The PE smoke attempted to launch `cmd.exe` using a new temporary prefix without explicitly initializing it.
- Corrected the guest installer to install the exact same pinned `wine` metapackage plus `wine64` and `wine64-preloader`, verify `wineboot-stable`, and corrected the PE smoke to run `wineboot-stable --init` against its temporary prefix before launching `cmd.exe`. Regression tests now assert the package and prefix-initialization commands.
- Updated `.github/workflows/ci.yml` to fetch the user's owned OpenEra fork at the immutable PR #1 candidate SHA, not from the upstream parent. Updated `AGENTS.md`, `docs/GTA-VI-FEASIBILITY.md`, and `docs/PLAN.md` to reflect the owned-fork boundary, current candidate, and actual CI evidence.
- Exact-head CI after the Wine bootstrap and fork-pin changes is pending. No Windows-PE execution success, OpenEra-under-Wine launch success, GameCore title loading, D3D12/VKD3D-Proton/Vulkan qualification, physical MI50 test, or GTA VI execution is claimed.


## 2026-12-18 — Synchronize embedded Wine and Windows-PE guest tools

- VexRock CI run [#185 / 50238860296](https://github.com/HelaFaye/VexRock/actions/runs/50238860296) began testing the owned OpenEra fork candidate, but both shell matrices stopped at the image-customizer's byte-for-byte embedded Wine-installer comparison. The embedded copy had the new Wine package code but its heading comment differed from the tracked script. The Windows build was cancelled by the subsequent branch update before a result.
- Updated the tracked Wine installer header to exactly match the embedded script. Run [#186 / 50239034010](https://github.com/HelaFaye/VexRock/actions/runs/50239034010) then identified the next expected source-of-truth mismatch: the image customizer's embedded Windows-PE smoke script did not include the newly added Wine prefix bootstrap. The shell matrices stopped at that comparison; the Windows job was superseded by the next synchronized commit.
- Replaced the customizer's embedded Windows-PE smoke body with the exact tracked `scripts/vexrock-windows-pe-smoke.sh` source, preserving the test's `cmp` equality assertion. Current commit: `fbdce324b42b7c6cdda9b701aa74b5714d250f20`. PR #12 remains mergeable and draft.
- Exact-head CI for the synchronized head is pending. The next real ARM64 run must first pass both customizer consistency checks, install the Ubuntu Wine standard suite, initialize its temporary prefix with `wineboot-stable --init`, and retry `cmd.exe /c ver`. OpenEra CLI launch is gated on that passing.


## 2026-12-18 — Add XMem safety transfer candidate to OpenEra and CI

- Audited OpenEra's `XMemFreeDefaultShim`: it dereferenced a presumed heap header immediately before the caller-provided address. Belobug-HUD-Audit-Handoff PR #7 identified the same invalid-marker free hazard in VIctory.
- Added an OpenEra-native ownership registry in `HelaFaye/OpenEra` PR #2, branch `fix/xmem-safe-default-free`, head `7f3af31953e44b68a02341864f9724e7c81faf22`. `XMemAllocDefault` records the exact returned address and its underlying HeapAlloc block; `XMemFreeDefault` releases only registered addresses, ignores unowned/stale/duplicate frees, and keeps the separate 32-bit VirtualAlloc path unchanged. Registry allocation failure frees the just-created heap block and returns null.
- Added Catch2 coverage through the registered `xmem.dll` exports for a sentinel address, a misaligned address, null, an ordinary allocation/free, repeated free, and an aligned allocation/free. The pull request records Belobug PR #7 as the GPL-3.0-or-later discovery lead; OpenEra implementation is native C++ and does not copy or translate the Rust code.
- Added a separate VexRock PR CI job to build/test the immutable OpenEra PR #2 candidate on Windows x64 with MSVC + C++ Core Check; it is separate from the existing OpenEra graphics PR #1 candidate job. Current workflow candidate ref is `7f3af31953e44b68a02341864f9724e7c81faf22`.
- Current OpenEra PRs: [#1 RDNA2 VOP1 and texture-mode validation](https://github.com/HelaFaye/OpenEra/pull/1), [#2 XMem default free ownership validation](https://github.com/HelaFaye/OpenEra/pull/2). Both are drafts pending review and CI.
- VexRock CI run #189 [50239422690](https://github.com/HelaFaye/VexRock/actions/runs/50239422690) passed board metadata validation, workflow lint, and both x86-64 and ARM64 shell/script matrices, including the Wine/PE embedded-source equality tests. Its OpenEra #1 Windows build was cancelled when this subsequent workflow branch update superseded the run; no pass is claimed for that step.
- Exact-head VexRock CI run #190 [50240084679](https://github.com/HelaFaye/VexRock/actions/runs/50240084679) is queued at head `e101715ec30f59458aad5d2213b0b761f424fa79`; it will build/test the OpenEra #1 and #2 candidates independently.
- Still pending: exact-head Windows build/tests for both fork candidates; real Wine prefix initialization plus Windows-PE `cmd.exe /c ver` smoke under native ARM64 FEX; OpenEra CLI launch under Wine/FEX; OpenEra GameCore API implementation; MI50 hardware Vulkan/D3D12 qualification; and actual game/title execution. No GTA VI launch is claimed.

## 2026-12-18 — Fix C++ Core Check diagnostics in OpenEra XMem candidate

- VexRock run [#191 / 50240156906](https://github.com/HelaFaye/VexRock/actions/runs/50240156906) passed workflow lint, Armbian board metadata validation, and both x86-64 and ARM64 shell/script matrices. The OpenEra #2 Windows build then exposed C++ Core Check warning C26447: the new Core::LogWarn literal call sites in the noexcept free shim require construction of std::format_string, which analysis treats as potentially throwing before entering the logger.
- Replaced the two diagnostic calls with Core::DefaultLogger().Log(Core::LogLevel::Warn, literal), which takes a std::string_view and is explicitly noexcept. This retains one-time logging of unowned frees without introducing a throwing format-string conversion into XMemFreeDefaultShim.
- OpenEra PR #2 now points to immutable head fe9959b410527f25875086cf5087044db396edfc; compare against main reports three commits ahead, zero behind, and only the intended two files changed. Updated the VexRock CI's pinned XMem candidate to that head.
- Exact-head CI for this revised candidate is pending. The previous XMem build result was a C++ Core Check failure, not a test failure; no build/test pass is claimed yet.

## 2026-12-17 — FEX/Wine Windows-PE smoke diagnosis

- The prior exact-head ARM64 CI run passed FEX guest provisioning, the x86-64 guest smoke, and Wine 9 version startup. The Windows-PE step still failed when Wine reported `could not load kernel32.dll, status c0000135`; no OpenEra executable was launched in that failed job.
- Review found that the PE smoke invoked `/usr/lib/wine/wine64` directly after prefix initialization. Ubuntu Noble's `wine` package provides the `wine-stable`, `wineboot-stable`, and `wineserver-stable` command wrappers. The updated smoke uses those wrappers for version/init/PE launch and forces `WINEARCH=win64`.
- The smoke enables Wine loader/module/exception diagnostics and preserves the temporary prefix on failure, printing the retained prefix path and relevant system DLL presence checks. Successful runs still remove the temporary prefix.
- Updated installer and smoke tests verify wrapper availability and invocation. These fixture tests are mocked; the new exact-head native ARM64 run is required to determine whether the wrapper correction resolves the failure.
- No claim is made for Windows application execution until the actual FEX/Wine PE smoke passes. No D3D12, VKD3D-Proton, GameCore, or GTA VI qualification is implied.


## 2026-12-18 — Wine version output and OpenEra save-store validation

- VexRock CI run [#202 / 50245667318](https://github.com/HelaFaye/VexRock/actions/runs/50245667318) passed workflow lint, board metadata, both x86-64 and ARM64 shell/script matrices, and both Windows builds/tests for OpenEra PR #1 and the XMem PR #2 candidate.
- The ARM64 FEX job installed the pinned Ubuntu Noble Wine 9.0 packages successfully. It then failed in the Wine version smoke because `wine-stable --version` emitted the informational `wine32 is missing` warning before its valid `wine-9.0` version line. The smoke had compared the complete output to the version pattern. It failed before the Windows PE launch and before OpenEra CLI launch.
- Updated the guest installer, Wine startup smoke, and Windows-PE smoke to extract the `wine-9.x` token while preserving command failure checks. This does not suppress or mislabel the 32-bit warning; it distinguishes it from the version token. Re-synchronized all three embedded helpers with their tracked source files byte-for-byte.
- Added an exact-commit Windows MSVC + C++ Core Check build/test job for OpenEra local-save-store PR #4. The pinned candidate is `779a3589cece7f7d5df249ff6e1fda83609d6eea`.
- Exact-head CI after these changes is pending. No successful Wine PE or OpenEra CLI-under-FEX result is claimed yet.


## 2026-12-18 — OpenEra CLI Wine-prefix integration

- The earlier ARM64 CLI workflow step bypassed `wine-stable` and invoked `/usr/lib/wine/wine64` directly after the Windows-PE smoke had already cleaned up its temporary prefix. That left the actual OpenEra CLI step without an initialized prefix.
- Added `scripts/vexrock-openera-cli-smoke.sh`: it checks the x86-64 guest and packaged `wine-stable`, `wineboot-stable`, and `wineserver-stable` wrappers; creates a fresh `WINEARCH=win64` prefix; initializes it; and launches only `openera.exe --help`. Failed prefixes are retained for diagnosis.
- Added a mocked fixture test and wired it into both Linux shell matrices. The native ARM64 workflow now uses this helper rather than invoking the internal Wine loader directly, and its staging preflight verifies the wrappers.
- The OpenEra local save-store candidate in the Windows CI job is pinned to `779a3589cece7f7d5df249ff6e1fda83609d6eea`, including the remaining-quota API. The previous candidate still had Core Check findings; the new exact-head Windows build/test remains pending.


## 2026-12-18 — Additional OpenEra LDS shader instruction port

- OpenEra PR #5 adds native C++ HLSL lowering for RDNA2 `ds_wrap_rtn_b32`, implementing its documented ring-buffer operation with a compare-exchange retry loop and old-value return.
- Added a compute-shader translation test; existing helper compiles emitted HLSL with DXC where available.
- Semantics checked against AMD's public ISA reference; Belobug PR #7 is recorded as the discovery lead only.
- VexRock CI now has an independent Windows MSVC + C++ Core Check + Catch2 job pinned to `50fa0b43297afb5fb52a1c052905154f3e79c219`.
- The local save-store candidate remains independently pinned at `779a3589cece7f7d5df249ff6e1fda83609d6eea`; the two candidate builds do not share mutable refs.


## 2026-12-18 — Save-store file I/O Core Check refinement

- VexRock run [#50251825834](https://github.com/HelaFaye/VexRock/actions/runs/50251825834) passed board metadata, workflow lint, and both Linux shell matrices. Its Windows save-store job compiled through earlier diagnostics but then failed on bounded file-size casts and raw pointer arithmetic in chunked reads/writes.
- Updated the local backend to use a checked non-negative file length represented with a same-width bit cast and bounded spans for chunked ReadFile/WriteFile calls. The next exact candidate is `779a3589cece7f7d5df249ff6e1fda83609d6eea`.
- VexRock's independent DS_WRAP_RTN_B32 candidate job remains pinned at `50fa0b43297afb5fb52a1c052905154f3e79c219`.


## 2026-12-18 — Parallel LDS shader ports and FEX guest-shell correction

- OpenEra PR #5 now pins the corrected `ds_wrap_rtn_b32` test: DS operand and destination fields are 8-bit VGPR indices, so its fixture now uses raw indices instead of VOP source-code encodings. The returned VGPR assertion also matches OpenEra's active-lane guard.
- OpenEra PR #6 adds `ds_add_rtn_f32` translation using an LDS compare-exchange retry loop and pre-operation return value. Its independent Windows validation candidate is `3c79efa1eb90d5de610c1330fb2cee6aab5faff2`.
- The DS_WRAP_RTN_B32 CI candidate is independently pinned at `f034b6851ad18df681b10fc58393eccd0b0aa6e7`; the local save-store CI candidate is `779a3589cece7f7d5df249ff6e1fda83609d6eea`.
- The FEX guest executes command strings through `/bin/sh`, not Bash. Wine version parsing and OpenEra CLI output checks now use POSIX `printf | grep` pipelines. The Wine, PE, and CLI fixture tests capture each guest command, reject here-string syntax, and run `sh -n` over it.
- The image customizer's embedded Wine and PE helpers are synchronized byte-for-byte with their tracked scripts.
- The previous CI workflow had a duplicate `openera-ds-wrap-windows-build` YAML job key, which prevented GitHub from creating usable job runs. Removed the duplicate and added a separate DS_ADD job. New pull-request validation is required before treating these changes as tested.


## 2026-12-18 — SCID marker serialization Core Check refinement

- The first complete Windows pass for the bounded-span save-store candidate reached provider-marker serialization and found one remaining C++ Core Check narrowing warning: a validated SCID byte length (capped at 128 by construction) was converted to the fixed-width manifest field.
- Added a narrowly scoped `type.1` suppression to the provider-marker writer with the constructor bound documented at the function. The next immutable save-store candidate is `779a3589cece7f7d5df249ff6e1fda83609d6eea`.


## 2026-12-18 — DS_PERMUTE_B32 and wave64 half-wave correction

- OpenEra PR #7 adds forward `ds_permute_b32` scatter translation. It scans the current 32-lane half-wave, honors source EXEC, applies the byte offset, and writes the selected source value to active destination lanes.
- The same change corrects the existing `ds_bpermute_b32` gather path: RDNA2 wave64 permutes are two independent 32-lane halves, not one 64-lane permute. Both paths now preserve the half-wave base and wrap indexes within 0–31.
- Duplicate scatter targets are unspecified by the ISA; this HLSL translation chooses the highest-numbered active source lane deterministically and documents that limit.
- Added wave32 and wave64 tests and an independent VexRock Windows MSVC + C++ Core Check + Catch2 job pinned at `b1d03abadfc4267b4b2b3d01edeeb4e416844680`.


## 2026-12-18 — Best-effort blob cleanup Core Check refinement

- The current save-store Windows build progressed beyond SCID marker serialization and reported that `CleanupUnreferencedBlobs` was declared `noexcept` while calling `std::set::contains`, which the analyzer considers potentially throwing.
- Removed the unnecessary `noexcept` promise. The cleanup remains best-effort with an internal catch-all; the committed manifest remains authoritative if cleanup cannot complete.
- New exact candidate: `779a3589cece7f7d5df249ff6e1fda83609d6eea`.


## 2026-12-18 — LocalProfileStore implementation and validation gate

- OpenEra PR #8 adds the persistent OpenEra-local profile catalog: cryptographically random RFC 4122 v4 IDs, validated UTF-8 local labels, versioned binary records, atomic profile/selection writes, explicit profile selection, per-profile directory resolution, and process/file locking.
- Added tests for multiple profiles, enumeration, retrieval, explicit selection, persistence across store instances, invalid labels/IDs, and corrupted profile/selection records.
- Strict identity boundary is preserved: the profile ID is not an Xbox XUID or XUserLocalId; the display label is not a gamertag; the profile catalog does not authenticate or create an Xbox user.
- VexRock now has a separate Windows MSVC + C++ Core Check + Catch2 job pinned at `9c88d52a11056ac27f95bb262d3d5a87432d23ef`.
- Updated immutable candidate pins: LocalSaveStore `1e96f5e11ca67b4e6504fe74de383ebcdde85016`; DS_WRAP `f034b6851ad18df681b10fc58393eccd0b0aa6e7`; DS_ADD `3c79efa1eb90d5de610c1330fb2cee6aab5faff2`; DS_PERMUTE `4b3c63b5177b630f09d7da184e482c32483d884e`.
- Exact-head VexRock CI is required before claiming the local profile implementation compiles or passes its tests.


## 2026-12-18 — LDS subword access port

- OpenEra PR #9 adds RDNA2 LDS `ds_read_u8`, `ds_read_i8`, `ds_read_i16`, and `ds_write_b8` lowering.
- Signed loads extend the addressed byte/halfword to a full VGPR. Byte stores update the selected byte through a compare-exchange loop over its containing dword, preserving writes by concurrent lanes to neighboring bytes.
- Public contract checked against AMD's RDNA2 LDS field and operation tables.
- Added a separate VexRock Windows MSVC + C++ Core Check + Catch2 job pinned at `b658f666fa6927e699de89db8d244639a52271cc`.
- Current independent OpenEra pins: LocalSaveStore `1e96f5e11ca67b4e6504fe74de383ebcdde85016`, LocalProfileStore `9c88d52a11056ac27f95bb262d3d5a87432d23ef`, DS_WRAP `f034b6851ad18df681b10fc58393eccd0b0aa6e7`, DS_ADD `3c79efa1eb90d5de610c1330fb2cee6aab5faff2`, DS_PERMUTE `4b3c63b5177b630f09d7da184e482c32483d884e`.


## 2026-12-18 — LocalProfileStore Core Check refinement

- The first Windows compile reached the profile catalog and reported C26497 on the pure `IsHex` predicate. Marked it `constexpr`; no runtime semantics changed.
- The next immutable profile candidate is `9c88d52a11056ac27f95bb262d3d5a87432d23ef`.


## 2026-12-18 — LDS D16 masked subword variants

- Expanded OpenEra PR #9 to include `ds_read_u8_d16`, `ds_read_u8_d16_hi`, `ds_read_i8_d16`, `ds_read_i8_d16_hi`, `ds_read_u16_d16`, `ds_read_u16_d16_hi`, and `ds_write_b8_d16_hi`.
- D16 loads update only the selected low/high 16-bit half of the destination VGPR. The high-half byte store sources DATA[23:16] and uses the same atomic byte-merge loop.
- Added tests that assert untouched destination halves are preserved. Semantics referenced from the RDNA2 and AMD MI200 public LDS tables.
- Current LDS subword candidate pin: `0d10d71d7213c5ff818359a3c0c10ed40dbab0dd`.


## 2026-12-18 — DS_PERMUTE Core Check refinement

- The corrected DS_PERMUTE/BPERMUTE candidate compiled through its prior missing-lane-width issue but then Core Check reported C4189 for the now-obsolete `width` local in `EmitDs`.
- Removed only the stale declaration; the separate lane-width calculation used by `EmitValuSpecial` remains intact for `v_writelane_b32`.
- New immutable candidate: `4b3c63b5177b630f09d7da184e482c32483d884e`.


## 2026-12-18 — Unsigned LDS 32-bit arithmetic atomics

- OpenEra PR #10 adds `ds_sub_u32`, `ds_sub_rtn_u32`, `ds_rsub_u32`, `ds_rsub_rtn_u32`, `ds_inc_u32`, `ds_inc_rtn_u32`, `ds_dec_u32`, and `ds_dec_rtn_u32`.
- All variants use an LDS compare-exchange retry loop; RTN forms return the pre-operation word, and non-RTN forms do not write a destination VGPR.
- INC and DEC use the exact unsigned threshold/underflow rules from AMD's public ISA table.
- Added an independent VexRock Windows MSVC + C++ Core Check + Catch2 job pinned at `1fc70eac285a60e64463a3753f9f61d2b55ddfb4`.


## 2026-12-18 — DS_NOP addition to unsigned LDS atomics

- Added explicit `ds_nop` handling to the unsigned LDS atomic candidate. It emits no shader operation rather than being reported unsupported.
- Added `ds_nop` to the unsigned atomic translator test program.
- Updated immutable candidate to `1fc70eac285a60e64463a3753f9f61d2b55ddfb4`.


## 2026-12-19 — FEX + Wine Windows-PE validation

- The VexRock native ARM64 hosted-runner job successfully provisioned the official Ubuntu 24.04 x86-64 FEX guest, ran an x86-64 Linux guest command, installed the pinned Ubuntu Noble Wine 9.0 packages, and passed the Wine version smoke.
- The first Windows-PE smoke failed during 64-bit prefix initialisation. Wine explicitly reported that `wine32` was missing; `kernel32.dll`, `kernelbase.dll`, and `ntdll.dll` were consequently absent from the incomplete prefix. OpenEra CLI staging and launch were correctly skipped after this failure.
- Root cause: Noble's `wine64` package recommends the matching `wine32` loader, while the guest installer uses `--no-install-recommends` and had requested only the amd64 packages. Ubuntu Noble publishes `wine32` at the same pinned `9.0~repack-4build3` version.
- Corrected the guest installer to enable i386 multiarch, explicitly install the matching `wine32:i386` package, and verify its installed version. The Windows-PE smoke now fails early with a precise missing/mismatched-package diagnostic. Added regression assertions and updated the setup documentation.
- The exact-head rerun is required before marking the Windows-PE and OpenEra-under-Wine/FEX gates green. This test does not qualify Direct3D 12, VKD3D-Proton, a game, or GTA VI.

## 2026-12-19 — OpenEra VIctory audit ports and VexRock rename

- VexRock's canonical GitHub repository is [HelaFaye/VexRock](https://github.com/HelaFaye/VexRock). Historical CI links in this log now use the canonical repository URL.
- The image-build wrapper now validates canonical VexRock HTTPS/SSH origin forms through a reusable helper; its fixture explicitly rejects the pre-rename origin.
- OpenEra PR #11 ports shader-cache single-flight/torn-entry handling; PR #12 adds VOP3 `v_cmpx` EXEC regressions; PR #13 defers XAsync completion callbacks until in-flight work drains; PR #14 covers wave32 logical subwaves; PR #15 covers null analytics output at the mapped runtime-interface boundary.
- VexRock exact-head run [#50467472835](https://github.com/HelaFaye/VexRock/actions/runs/50467472835), at `d60fd75ec2d129387d1cf81563ec77194cb96039`, passed workflow lint, both shell matrices, Armbian board metadata, and all 12 Windows OpenEra candidate jobs then wired into CI for PRs #1–13. This includes XMem, local save/profile stores, LDS subword/atomic ports, shader cache, VOP3 `v_cmpx`, and XAsync lifetime tests.
- That same ARM64 hosted job provisioned and hash-verified the real Ubuntu 24.04 x86-64 FEX guest, passed the guest-shell smoke, installed pinned Wine 9.0 amd64 and i386 loaders, and passed the Wine version smoke. The real Windows-PE prefix initialization still failed: the trace reported the Wine builtin DLL search path as null and could not load `kernel32.dll`. OpenEra CLI staging/launch was skipped. No PE or CLI success is claimed.
- The next PE/CLI candidate discovers the amd64/i386 Wine builtin roots from the installed `libwine` package manifests, verifies `kernel32.dll`, `kernelbase.dll`, and `ntdll.dll` for both architectures, and exports those roots via Wine's documented `WINEDLLPATH`. A fresh real ARM64 FEX run is required to validate this hypothesis.
- OpenEra PRs #14 and #15 now have independent immutable Windows CI jobs. Their results are pending the next exact-head VexRock run.
- OpenEra remains in its own GPL-3.0 repository. Windows CI validates compilation/static analysis/unit tests only; it does not qualify MI50 hardware, D3D12/VKD3D-Proton, GameCore title loading, or GTA VI.


## 2026-12-17 — RK3588 DDR baseline audit CI

- Added `.github/workflows/rk3588-ddr-audit.yml` and `scripts/audit-rk3588-ddrbin.sh` on branch `feat/rk3588-ddrbin-readonly-audit`.
- The job pins the exact Armbian RK3588 DDR binary from `armbian/rkbin` commit `98f106532c684c1741c10d027566bfd3662a4698` (Git blob `c6288879fb6e1af8d4354d5a82854bc26fc5452a`) and the Rockchip extractor from `rockchip-linux/rkbin` commit `3e288fe814e059dd06833495f845cab04ac20a5c` (Git blob `745a50063c6761ff6a4e4f153b0079db85465d62`).
- CI verifies both downloaded inputs against their Git blob object IDs, extracts the encoded RK3588 parameters using the tool's documented `-g` mode, records SHA-256 checksums, and uploads the extracted report and log.
- The extraction job is read-only. It does not rebuild/modify the DDR blob, generate an A/B image, flash media, or test physical RowHammer behavior.
- The tool guide identifies `per_bank_ref_en` and `derate_en` as RK3588 options from DDR binary V1.09; `ext_temp_ref` is not listed for RK3588. This rules out treating `ext_temp_ref` as an established RK3588 2× refresh control.
- The next gate is to review the actual extracted parameter report, establish a supported refresh-policy change and round-trip semantics, and verify the exact board DRAM topology and recovery path before proposing a hardened image.
- CI run #50008165559 passed, then the tightened baseline assertions passed in run #50008467774; the repository's general CI also passed in run #50008467909. The latter extraction artifact is [artifact 17095036104](https://github.com/HelaFaye/VexRock/actions/runs/50008467774/artifacts/17095036104), ZIP digest `e39504ae44dfa1a6b199503e208d8f5affa2ddfc3b97b85e13e770c582749bda`. The extracted binary identifies firmware v1.20, `first_init_dram_type=8` (LPDDR4X per the guide), `per_bank_ref_en=1`, `derate_en=1`, `ext_temp_ref=0`, and `trfc_mode=0`. The extractor report has no direct `tREFI` parameter. The binary requests LPDDR4X initial training; physical DRAM identity still requires hardware/board evidence.
- Baseline SHA-256: DDR binary `4986b4711fee4a32f716fcf6e3491291f43193ded98caff7cff3e2f081b506e6`; extractor `1edfd0cbfed0f7650523d03881822015ba1301bb412629d54b2fca892eea86a7`. Artifact ZIP digest `bdc85b670f330f6ac48b257ae7b73b4867813dc9be4b0c1d1345e6318daa14d2`.
- Updated the workflow script to assert the known pinned baseline values, so unexpected upstream artifact substitution or extractor drift fails CI.
- No hardware mitigation claim is made. This successful Actions run proves input identity and parameter extraction only.


## 2026-12-17 — ARM64 QEMU validation added

- Added a second job to the VexRock-owned `.github/workflows/rk3588-ddr-audit.yml`: it runs the exact pinned extractor in an ARM64 Ubuntu 24.04 container under QEMU user-mode emulation, then uploads a separate ARM64 report.
- The existing x86_64 job now installs ShellCheck explicitly (the previous workflow invoked it without installing it) and uses the repository's established checkout action major version.
- Both jobs assert the same extracted baseline fields, including `first_init_dram_type=8`, `lp4x_freq=2112`, `ext_temp_ref=0`, `per_bank_ref_en=1`, and `derate_en=1`.
- QEMU coverage is limited to ARM64 userspace execution of the Python extractor. It cannot execute or validate Rockchip SPL/DDR firmware or model RK3588 DDR/LPDDR4X electrical behavior. No firmware is modified or booted.
- Ownership boundary recorded in VexRock `AGENTS.md`: `mi50-arm` is the shared hardware/platform core; Carbide and VexRock own separate distribution integration and boot/image policies. The VexRock-specific DDR blob selection and audit remain here.
- Previous baseline extraction CI passed on exact commit `16f3924d5c188c88270c86e7377fd87377412709` (run [50008638021](https://github.com/HelaFaye/VexRock/actions/runs/50008638021)); the general distro CI also passed on that commit (run [50008638022](https://github.com/HelaFaye/VexRock/actions/runs/50008638022)). The newly added QEMU job has not yet been run at this progress entry.
- No shared-core implementation was added to VexRock, and no changes were made to Carbide or OmniCortex.


### QEMU execution result — 2026-12-17

- Exact PR head `1737f0525592509dae6012bf8c0f0bdd73389162` passed both jobs in [workflow run 50009158084](https://github.com/HelaFaye/VexRock/actions/runs/50009158084): x86_64 extraction and ARM64 Ubuntu userspace under QEMU.
- QEMU job successfully ran the same pinned Python extractor against the same verified DDR blob; it produced the same expected parameter values and the same tool/binary SHA-256 values as x86_64.
- Artifacts: [x86_64 report](https://github.com/HelaFaye/VexRock/actions/runs/50009158084/artifacts/17095640034) and [ARM64/QEMU report](https://github.com/HelaFaye/VexRock/actions/runs/50009158084/artifacts/17093724891).
- Follow-up improvement adds the actual userspace architecture to the report and hashes the extracted parameter file itself, enabling exact cross-architecture output comparison. That improved version is queued for a fresh exact-head run.


## 2026-12-17 — VexRock licensing and source inventory

The repository has since been renamed to the canonical `HelaFaye/VexRock` slug. Added a scoped licensing policy and third-party source inventory on a documentation-only branch. Apache-2.0 is proposed only for original VexRock tooling/docs/tests after rights clearance. Open PR #1's AMDGPU scheduler patch is kernel-derived GPL-2.0-only; PR #2's hook/overlay is an Apache candidate; PR #3's DDR blob and extractor have separate Rockchip terms. The Armbian build, kernel and Radxa U-Boot pins are recorded in the inventory.

No root license, SPDX tags, `.reuse/dep5`, firmware binary or DDR binary was added. PRs #1-#3 remain unmerged in the reviewed main baseline. No image build, firmware modification, board boot or hardware qualification is claimed. Remaining work: review contributor rights, verify exact Rockchip agreement coverage, inventory AMD firmware/package notices, and generate an SBOM/notice bundle from an actual image.

## 2026-12-17 — pinned RK3588 DDR audit CI passed

Exact-head workflow [50009634035](https://github.com/HelaFaye/VexRock/actions/runs/50009634035) completed successfully on PR #3:
- the x86-64 job linted and ran the read-only DDR extractor against the pinned Armbian Rockchip binary;
- the ARM64 job repeated the extraction in an Ubuntu ARM64 userspace under QEMU;
- both jobs uploaded separate baseline extraction evidence artifacts with checksums recorded by GitHub.

The two extracted artifacts are validation evidence only. This does not authorize redistributing the proprietary DDR binary, prove Rockchip agreement coverage for another platform, establish RowHammer mitigation, or qualify physical RK3588 memory safety. Do not modify or package the firmware as part of this PR.

## 2026-12-19 — licensing closeout candidate integration

- Integrated VexRock licensing closeout PR #7, head `6121fdc7e5089d4018171db696207195c745c7ca`, into `integration/all-open-prs-20261219` using a two-parent candidate-branch commit. This is candidate-only and does not merge into `main`.
- Expanded `docs/LICENSING.md` to distinguish proposed Apache-2.0 coverage for rights-cleared VexRock-owned work from Armbian GPL-2.0, Linux-derived GPL-2.0-only code, U-Boot file-level conditions, the Rockchip DDR binary agreement, the separate extractor source license, per-file firmware terms, distribution package licenses, and the independent `mi50-arm` project scope.
- The policy remains an inventory/recommendation: no operative root license, bulk SPDX declaration, Rockchip binary, AMD firmware, image SBOM, or release notice bundle was added.
- Updated the repository identifier in the licensing document to the canonical `HelaFaye/VexRock` repository name.
- PR #8's read-only DDR audit source is present in this candidate branch from the earlier integration commit. The original PR remains open because GitHub rejected retargeting it after finding no new commits between its head and the candidate base; do not report that PR as merged.
- No DDR firmware was changed or packaged. The x86-64 and ARM64/QEMU extraction checks validate the read-only userspace extractor and pinned inputs only, not RK3588 DRAM behavior or physical RowHammer mitigation.


## 2026-12-19 — refresh combined OpenEra validation pin

- The combined OpenEra Windows validation on prior pin `6abea58cad59ce64a04309f718d2e5accf48e5c8` failed at MSVC C++ Core Check with C26439 for `LocalSaveStore::Update`'s private move-taking constructor. The OpenEra integration branch corrected the constructor to `noexcept`, corrected move-ownership and generated-HLSL regression expectations, and recorded the failure in its integration validation ledger.
- Updated this PR's Windows build input to exact OpenEra aggregate candidate `7bd6b543f59daa315edca238f5f23e4b3733c11d`. This includes all integrated work and the new Core Check/test corrections.
- The Windows build must pass before the dependent native ARM64 FEX + Wine CLI launch job runs. The earlier failure and skipped FEX job are not a validation pass.
- The new exact-head workflow run is required; this change does not qualify a game title, MI50 hardware, D3D12/VKD3D-Proton, or production distro image.


### OpenEra aggregate validation pin correction

- The intermediate OpenEra candidate `7bd6b543f59daa315edca238f5f23e4b3733c11d` had a duplicate `noexcept` token in the out-of-line `LocalSaveStore::Update` constructor definition from concurrent changes. OpenEra fixed it in `e8bfac353779d4bb6e95e1916d9599f379332912`; the header and definition now each have one `noexcept`.
- Updated the combined OpenEra Windows build input in this validation branch to `e8bfac353779d4bb6e95e1916d9599f379332912`. Re-run Windows build and CTest on this exact pin before attempting the dependent ARM64 FEX/Wine CLI smoke.
- The prior run against the older pin was superseded; its failure is not evidence about this updated candidate.


## 2026-12-19 — Wine 9 PE loader trace for exact-path diagnosis

- The current native FEX/Wine follow-up [#50521060041](https://github.com/HelaFaye/VexRock/actions/runs/50521060041) has passed the Windows x64 MSVC/Core Check + CTest job. Its ARM64 job has provisioned the FEX guest and is installing the pinned amd64/i386 Wine 9.0 packages; no PE or OpenEra CLI result is available yet.
- Additional source review of Wine 9.0 `dlls/ntdll/unix/env.c` shows `WINEDLLDIR<n>` is classified as a dynamic/internal variable: Wine regenerates those Windows-process variables from its Unix `dll_paths` array rather than treating shell exports as authoritative overrides. `WINEDLLPATH` is the Unix-side input that populates `dll_paths`; the explicit `WINEDLLDIR0/1` exports are retained as declared expected roots, but the next trace must prove the paths Wine actually attempted.
- Enabled Wine's `+file` debug channel alongside `+loaddll,+module,+seh`. On prefix/PE failure the script now filters and prints the kernel32/kernelbase/ntdll, architecture-specific PE/Unix directory and failed-module lookup trace, while preserving the full log in the disposable CI prefix artifact/output path.
- Updated the smoke fixture to require this lookup-diagnostic path. This progress-file update is also a trigger for a fresh exact-head native ARM64 FEX/Wine workflow run on the current validation branch.
- Do not call the WINEDLLDIR export a proven fix unless the next native run demonstrates successful Wine PE execution. The OpenEra CLI step remains strictly downstream of that gate.

## 2026-12-19 — refresh the aggregate OpenEra pin after exact-head CI failure

- VexRock integration head `84b936f8192d03cb1c024d4de9f407be438252ab` passed shell checks on both x86-64 and ARM64, workflow lint, board-metadata validation, and the pinned AMDGPU kernel build.
- Windows job [#50512248348](https://github.com/HelaFaye/VexRock/actions/runs/50512248348) built the then-pinned OpenEra revision `6abea58cad59ce64a04309f718d2e5accf48e5c8`, but 2 of 360 CTest cases failed. The failing LDS byte/short and reverse-subtract/increment/decrement checks assert generated-HLSL text that has changed in the newer consolidated candidate; the other 358 tests passed.
- The current aggregate OpenEra candidate `e8bfac353779d4bb6e95e1916d9599f379332912` passed its own exact-head Windows MSVC/Core Check + CTest and Clang-CL test run [#50519210500](https://github.com/HelaFaye/OpenEra/actions/runs/50519210500). The downstream VexRock CI checkout was therefore stale, not a valid reason to weaken the LDS assertions.
- Updated only the combined OpenEra fork job's immutable checkout pin in `.github/workflows/ci.yml` from `6abea58...` to `e8bfac...`. The per-feature Windows jobs remain pinned to their respective individual PR heads so they continue to test those isolated changes.
- Fresh VexRock integration CI on the updated branch head is required before the aggregate candidate can be marked green. No source-test assertions were relaxed.
- Separately, VexRock PR #20 remains a draft validation branch. Its first ARM64 FEX/Wine run passed x86-64 guest startup and Wine 9.0 version checks but failed Windows PE prefix initialization because builtin `kernel32.dll` was not found; the OpenEra CLI stage was skipped. The follow-up adds Wine 9 PE search-root configuration and is awaiting native validation. This is not yet integrated into this platform candidate.



## 2026-12-19 — synchronize embedded PE smoke after exact-head shell regression

- Focused validation head `7d51ff9091a95a37d9c30ea81de4a28a5c33eb79` correctly failed both x86-64 and ARM64 shell matrices in [CI #50522298729](https://github.com/HelaFaye/VexRock/actions/runs/50522298729): the image customizer's embedded `vexrock-windows-pe-smoke` helper did not match the newly instrumented tracked helper. Shell syntax, ShellCheck, other script tests, workflow lint and board metadata had passed.
- Replaced only the embedded `PESMOKE` heredoc in `scripts/vexrock-customize-image.sh` with the exact tracked `scripts/vexrock-windows-pe-smoke.sh` contents. The customizer fixture already performs a byte-for-byte comparison between the embedded installed command and tracked source; it remains enabled and was not relaxed.
- Added the PE/CLI scripts, relevant package/RootFS helpers, the customizer and their shell fixtures to the focused FEX workflow's path filters. A change to one of these runtime helpers must now schedule both the normal shell validation and the native ARM64 FEX/Wine workflow.
- The FEX run [#50522298717](https://github.com/HelaFaye/VexRock/actions/runs/50522298717) was started on the prior head and does not validate this embedded-helper fix. Current validation branch head after the correction is `857f0009399ce232d9c08c8376ad89642ec84dd3`; a new exact-head run is required.


## 2026-12-19 — pre-create Wine prefix drive mappings

The detailed run [#50522423500](https://github.com/HelaFaye/VexRock/actions/runs/50522423500) proves that Wine 9.0's package manifests and the x86_64/i386 `kernel32.dll` files are present and readable in the guest. The loader then tries the expected PE paths through `Z:\\usr\\lib\\...`, but the new prefix's `dosdevices/z:` mapping is not yet available during the first `wineboot --init` loader bootstrap. This is distinct from a missing package or a wrong `WINEDLLPATH`.

The disposable PE smoke prefix now creates the standard `dosdevices/c:` relative link to `../drive_c` and `dosdevices/z:` root link to `/` before invoking `wineboot-stable --init`. It verifies that Z: resolves to the guest root and that the Z:-mapped amd64 and i386 `kernel32.dll` paths are readable. The image-customizer embedded helper is synchronized byte-for-byte with the tracked script, and the shell fixture asserts these mappings are established. This is a source-backed hypothesis to test, not a claimed fix: the focused native ARM64 FEX/Wine rerun must execute cmd.exe and print its Windows version banner before the PE gate can pass.


## 2026-12-19 — investigate inaccessible Wine Z: package paths

The first explicit prefix-drive check in run [#50523600543](https://github.com/HelaFaye/VexRock/actions/runs/50523600543), validation head `0bfd1cffb78c3f321546d5b3c7309b448f836e52`, showed that `dosdevices/z:` resolved to `/` but the subsequent package-file read through Z: returned false. That run passed the Windows aggregate build and the x86_64 Linux/Wine version smokes, but failed before prefix initialization and before any Windows PE was launched. The run predates the current diagnostic update and is not a pass.

The PE helper now records the exact dpkg kernel32 paths, prefix path, Z: symlink target, resolved Z:-relative paths, directory metadata and package-file stat data before failing. It reports the actual filesystem-visible reason instead of assuming the symlink model is correct. The image customizer's embedded helper and the source fixture are synchronized with this trace. A new exact-head FEX/Wine run is required.


## 2026-12-19 — use relative Wine Z: mapping for FEX path resolution

The exact-head native run [#50524623273](https://github.com/HelaFaye/VexRock/actions/runs/50524623273)
confirmed that the package DLLs exist and are readable through their direct
guest paths, but an absolute `dosdevices/z:` symlink to `/` does not resolve
the same files in FEX's path view. `readlink -f` reported `/`, while a
`stat` through the symlink returned `ENOENT`. This is now documented as a
guest path-resolution limitation to investigate, not a missing Wine package.

The current probe replaces the absolute target with a relative
`../../..` link from `$WINEPREFIX/dosdevices` to the guest root. The helper
prints the resolved paths and retains the failing lookup trace. The embedded
image-customizer copy and shell fixture are synchronized. This is still a
hypothesis until Wine executes the Windows `cmd.exe` PE and emits the version
banner.


## 2026-12-21 — VexRock aggregate candidate synchronized

VexRock PR #19 branch `integration/all-open-prs-20261219` was forward-synchronized with current `main` by a two-parent merge commit:

- Previous candidate first parent: `d50b746f0f72e22b01e22a076a564651a3152701`.
- Current `main` second parent: `3d64e6d2a0a2bb4d24b66dc9644a04524862f511`.
- New candidate head: `247763bca14b9fca64377f96d7e88a60d102a67c` (374 ahead, zero behind current main).
- The shared `mi50-arm` gitlink remains unchanged at `d3c9f9a9ef7ceccf6d2a4fccdd26c2fc3874a052`. The current MI50 candidate `4f5fdf89...` is two commits ahead of that pin and the reviewed range is limited to release-readiness documentation; update the pin only after the exact-head MI50 CI completes and through a focused VexRock pin-update change.

Exact-head checks:
- Pinned Armbian build profile [#50765935440](https://github.com/HelaFaye/VexRock/actions/runs/50765935440): passed.
- Read-only DDR audit [#50765935490](https://github.com/HelaFaye/VexRock/actions/runs/50765935490): passed.
- Pinned AMDGPU kernel build [#50765935425](https://github.com/HelaFaye/VexRock/actions/runs/50765935425): in progress at this update.
- Aggregate CI [#50765935459](https://github.com/HelaFaye/VexRock/actions/runs/50765935459): in progress at this update.

VexRock PR #20's FEX/Wine validation branch was also forward-synchronized with the new PR #19 base. Its new head is `e19e1a23addbb816910de64938065973365b88b5`, comparing 42 ahead and zero behind base `247763bca14b9fca64377f96d7e88a60d102a67c`. This synchronization changed repository guidance only; it did not change the smoke implementation. The preceding source-equivalent focused run [#50528066415](https://github.com/HelaFaye/VexRock/actions/runs/50528066415) passed Windows build/CTest, FEX provisioning and Wine package/version checks, then failed its Z: path preflight before Wine prefix initialization. Both `kernel32.dll` package files were readable directly but not through `dosdevices/z:`; the Windows `cmd.exe` PE and OpenEra CLI were skipped.

No full VexRock image or physical Orange Pi/MI50 qualification is claimed. The read-only DDR audit does not validate DRAM integrity or RowHammer mitigation.

## 2026-12-21 — stage OpenEra under the guest RootFS /opt

Focused FEX/Wine run [#50770963599](https://github.com/HelaFaye/VexRock/actions/runs/50770963599) at PR #20 head `a78517e1eacdb093350a0a18fe42ab7508b4c1c3` passed every step through Wine's built-in Windows `cmd.exe` PE, then failed in the OpenEra CLI step with `cd: can't cd to /tmp/vexrock-openera`. The workflows had copied the build to `$guest_root/tmp/vexrock-openera/`, but inside FEXBash `/tmp` is the host's `/tmp`: the same run's PE smoke created and used its Wine prefix at the host path `/tmp/vexrock-wine-pe.*`.

- Both workflows (`openera-integration-fex.yml` and the `ci.yml` OpenEra job) now stage under `$guest_root/opt/vexrock-openera/`.
- `scripts/vexrock-openera-cli-smoke.sh` first runs a FEXBash probe that requires `/opt/vexrock-openera/openera.exe` to be visible in the guest and fails with a specific message before Wine starts; the launch then runs from `/opt/vexrock-openera`. The Wine prefix stays under host `/tmp`, as in the passing PE smoke.
- `tests/test-vexrock-openera-cli-smoke.sh` checks that the probe runs first, that an invisible executable fails before any Wine launch, that the launch never uses guest `/tmp`, and that both workflows stage under `/opt`. Against the previous script and workflows it fails at the new probe check.

Exact-head run [#50780573090](https://github.com/HelaFaye/VexRock/actions/runs/50780573090) at `3bcadaed39ebc4d8506f8ea45cfb7b2d937f1bfe` showed FEX's behaviour more precisely: the probe `test -f /opt/vexrock-openera/openera.exe` succeeded inside FEXBash, but the launch's `cd /opt/vexrock-openera` still failed. FEX resolves the RootFS-only guest path for file lookups, not for `chdir`.

- The smoke now does what the passing Windows PE smoke does: it obtains the extracted RootFS's real host path from `vexrock-setup-fex-rootfs --path` (both workflows pass `VEXROCK_FEX_SETUP` to the step), checks `openera.exe` is staged there, and passes `VEXROCK_FEX_ROOTFS_PATH` and `VEXROCK_OPENERA_DIR=<RootFS>/opt/vexrock-openera` into FEXBash.
- The probe now performs exactly the launch's operations (`cd` into that directory and find `./openera.exe`) before Wine starts. The guest command enters the same host directory and, as in the PE smoke, pre-creates `C:` and points `Z:` at the extracted RootFS before `wineboot`.
- The shell regression rejects an unstaged executable before any FEXBash call, checks that the probe and launch receive the RootFS host path, requires the `Z:` mapping, and rejects entering OpenEra through the redirected guest `/opt` or `/tmp` paths. It fails against the `3bcadae` script.

Exact-head run [#50829618850](https://github.com/HelaFaye/VexRock/actions/runs/50829618850) at `0f4becaa706cf3e240ee1c6c73ff6dde1af27062` passed the probe and entered the staged directory; Wine then ran for about 21 s and the launch failed with no output under `WINEDEBUG=-all`.

- Inferred cause, not yet observed: this workflow builds OpenEra with `-DCMAKE_BUILD_TYPE=Debug`, and OpenEra's `cmake_minimum_required(VERSION 3.25)` makes CMake's default runtime `/MDd` for `openera.exe` and `OpenEraTlsSlot.dll` (only its test fixtures set `MultiThreadedDLL`). A `/MDd` image imports `ucrtbased.dll`/`vcruntime140d.dll`, which are not redistributable and not provided by Wine. The artifact could not be downloaded from this investigation's network to confirm the imports directly. OpenEra source at `e8bfac35` uses no debug-CRT-only APIs.
- The focused Windows build keeps Debug code and its CTest gate but links the release DLL runtime (`-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL`). `ci.yml`'s OpenEra FEX job already builds Release.
- New `scripts/vexrock-pe-imports.py` lists a PE's normal and delay-load DLL imports without executing it; both ARM64 jobs run it with `--forbid-debug-crt` on every staged `.exe`/`.dll` before Wine. `tests/test-vexrock-pe-imports.sh` covers synthetic PE32+ images; the lister also matched `objdump -p` on a real MSVC-built PE (setuptools `cli-64.exe`, 10 imports).
- On a failed launch the smoke now reports `OPENERA_WINE_STATUS` and reruns once with `WINEDEBUG=err+all,+loaddll,+module`, printing the loader trace.

Exact-head runs at `9fb800840447a8da5fd86ee0ad2efc968d93f788` passed: focused FEX/Wine [#50832389116](https://github.com/HelaFaye/VexRock/actions/runs/50832389116) (Windows x64 build and CTest; native ARM64 job) and general CI [#50832389047](https://github.com/HelaFaye/VexRock/actions/runs/50832389047). The ARM64 job reported `FEX_GUEST_ARCH=x86_64`, `WINE_GUEST_VERSION=wine-9.0`, the built-in `cmd.exe` banner `Microsoft Windows 10.0.19043`, release-runtime-only imports for `openera.exe` (`MSVCP140.dll`, `MSVCP140_ATOMIC_WAIT.dll`, `VCRUNTIME140.dll`, `VCRUNTIME140_1.dll`, `api-ms-win-crt-*`) and `OpenEraTlsSlot.dll`, and `OPENERA_CLI_HELP=passed` (the `Usage:` and `openera run <title folder>` lines). The debug-runtime cause is supported by the fix but was not directly observed, because the earlier Debug artifact's imports were never listed. A passing CLI help start proves only that the OpenEra CLI starts under FEX + Wine; it does not qualify GameCore, D3D12, title loading or GTA VI.


## 2026-12-21 — fork-local FEX artifact migration

The VexRock integration candidate now selects the ARM64 FEX host runtime only from the owned `HelaFaye/FEX` fork. The source lock is `userpatches/config/fex-source.lock`, currently pinned to `6ef390c4948a4ecc616bf3dd8a35b85de4bb9216`. VexRock no longer installs `ppa:fex-emu/fex` or the upstream `fex-emu-armv8.0` / `fex-emu-wine` packages in its image customizer or native ARM64 test workflows.

- The FEX fork's draft PR #1 [build workflow](https://github.com/HelaFaye/FEX/pull/1) now stages a generic `/usr` install tree only from the ARMv8.0 native build after its existing test steps. It records the exact source commit, recursive submodule SHAs, AArch64 baseline/tuning, thunk and binfmt settings, and default-off experimental memory telemetry. It also bundles tracked license/copyright/notice texts from the source checkout and pinned submodules under `/usr/share/doc/vexrock-fex/licenses/`, with per-file SHA-256 entries in the build manifest. The artifact is not yet produced: no successful Actions run exists for this source SHA at this review point.
- `scripts/fetch-vexrock-fex-artifact.sh` searches for a completed successful FEX `ccpp.yml` pull-request run at the exact locked SHA, selects only the one expected unexpired artifact, checks the ZIP member set, SHA-256 sidecar, embedded/external manifests, recursive submodule entries, license-file hashes, and install-tree paths. There is no PPA, release-tag, or alternate-source fallback.
- `scripts/vexrock-customize-image.sh` consumes the staged payload, verifies the lock's source SHA, ARM64 architecture, required FEX tools/thunks, archive path/link safety, manifest settings, and bundled license hashes before extraction. The target linker cache is refreshed after installation. Host-side `fex-emu-wine` ARM64EC/WoW64 modules are intentionally not installed; the ordinary Windows Wine experiment remains x86-64 Wine inside the x86-64 guest.
- Both the general native-ARM64 integration job and the focused FEX/Wine job now fetch and install this same fork artifact before provisioning the guest. The customizer fixture builds a synthetic source-manifest archive and checks successful extraction, wrong-source rejection, wrong-architecture rejection, bundled notices, and the absence of upstream PPA package installation.
- The image wrapper fetches the artifact and supplies it as the shared core's three-variable verified payload. It deliberately refuses a full image build while VexRock's current `mi50-arm` submodule pin (`d3c9f9a9ef7ceccf6d2a4fccdd26c2fc3874a052`) predates that generic payload API. The API is being reviewed separately in [mi50-arm PR #24](https://github.com/HelaFaye/mi50-arm/pull/24); update the gitlink and lock only after that PR's exact-head CI and review are complete.

Validation boundary: VexRock PR #19 remains draft. FEX PR #1 remains draft and has no successful build run/artifact at the locked SHA, so no fork FEX binary has been tested yet. The historical ARM64 guest/Wine results cited earlier used the old upstream-PPA host packages and do not qualify this fork migration. The updated static/fixture checks and the pending native ARM64 run must be reported separately; no complete image, Orange Pi 5 Plus boot, MI50 PCIe/ROCm, Windows PE, Proton or GTA VI compatibility claim is made by this work.

## 2026-12-23 — FEX pin moved to the merged fork `main`

- **Change:** `fex-source.lock` and the customize hook move from `HelaFaye/FEX@6ef390c` (the PR #1 branch) to `153aac214c230695dc9e78ef994292068ca20a32`, the fork's `main` after PR #1 was merged. The code is identical: `git diff 6ef390c 153aac2` changes only `docs/TELEMETRY-MEMORY-ACCESS-DESIGN.md`.
- **Artifact:** `main`'s push run [#51031658709](https://github.com/HelaFaye/FEX/actions/runs/51031658709) (`ccpp.yml`) passed and produced `fex-arm64-armv8.0-153aac214c230695dc9e78ef994292068ca20a32`, artifact ID `17537000955`. It expires 2027-03-22.
- **Fetcher:** `scripts/fetch-vexrock-fex-artifact.sh` accepted only `pull_request` runs. It now also accepts a successful `push` run whose branch is exactly `main` (only maintainers push there). Runs from other events or other pushed branches are still rejected.
- **Checked here:** the fetcher's run and artifact lookup against the live API selected run `51031658709` and artifact `17537000955`. The download is blocked by this session's network policy, so the archive SHA-256 is still unverified.
- **Pending:** the archive SHA-256, manifest and license check, and the FEX + Wine + OpenEra smoke, all from VexRock CI's hosted ARM64 job.
- **Local tests:** `test-vexrock-customize-image.sh` passes with the new pin, and `shellcheck --severity=warning` is clean. Seven tests fail identically with and without this change, because they need a non-root user and the pinned mi50-arm checkout; CI provides both.
- **Result (2026-12-23):** exact-head VexRock job [#51214934874](https://github.com/HelaFaye/VexRock/actions/runs/51214934874) ("Launch OpenEra CLI under FEX + Wine (ARM64)") passed.
  - It verified `HelaFaye/FEX@153aac2` (run 51031658709, artifact 17537000955), archive SHA-256 `1024844a1ff1b5ab9ab238ab0e0a15c1cecdd7bf3dd2b00ff2295ecd6662b44d`, plus the ARMv8.0-A+CRC manifest and bundled notices.
  - Smokes: the x86-64 guest, Wine 9.0, Windows `cmd.exe` PE (`Microsoft Windows 10.0.19043`) and `OPENERA_CLI_HELP=passed`.
  - All 13 non-skipped checks on `4445553` passed. This is hosted ARM64 emulation, not Orange Pi hardware.

## 2026-12-23 — shared core pin moved to mi50-arm `main` at `71efc86`

- mi50-arm PR #23 (combined platform candidate, Linux 6.18.68) and PR #24 (hash-verified downstream payload API) merged into mi50-arm `main` on 2026-12-23 at `503f1f6` and `71efc86f96f71ccf0111afc75b8e862789069aad`.
- `platform/mi50-arm` and `userpatches/config/platform-core.lock` move from `d3c9f9a9ef7ceccf6d2a4fccdd26c2fc3874a052` (an ancestor) to `71efc86`. The range adds the payload API, QEMU-harness, CI and documentation changes; it changes no kernel, kernel config or patch.
- Review before merging PR #24: its downstream-layer, prepare and CI tests passed locally and shellcheck reported nothing. Its payload naming matches this repository: `build-vexrock-image.sh` passes `vexrock-fex-runtime.tar.gz`, and `vexrock-customize-image.sh` reads `mi50-downstream-payload-vexrock-fex-runtime.tar.gz`.
- Not yet run: a full VexRock image build at this pin, and any physical Orange Pi boot.


## 2026-12-23 — FEX artifact without a token or the GitHub CLI

- The first local full-image attempt stopped in `scripts/fetch-vexrock-fex-artifact.sh`: GitHub serves Actions artifact zips only to authenticated requests, and the maintainer does not use the GitHub CLI.
- The fetcher now accepts `--artifact-zip PATH` (or `VEXROCK_FEX_ARTIFACT_ZIP`) for a zip downloaded from the FEX run page in a signed-in browser. It still finds the successful run and artifact anonymously, requires the zip's SHA-256 to equal the digest GitHub publishes for that artifact (`sha256:e843a06b…` for artifact `17537000955`), and then applies the unchanged archive checksum, manifest and license checks. A token download now checks the same published digest.
- `tests/test-fetch-vexrock-fex-artifact.sh` covers this with a fake `curl` and no network: missing token guidance, digest mismatch, missing published digest, symlinked zip, the environment-variable path reaching the member checks, and the token path's digest check. It runs in CI and the scripts are added to the ShellCheck step.
- Not verified here: a download of the real artifact through a browser, and the full image build that follows. This session's network cannot reach GitHub's artifact storage host.

## 2026-12-23 — shared core pin moved to mi50-arm `main` at `48c9b33`

- The first local Carbide build at `71efc86` built and audited its image, then failed in the mi50-arm notice bundle: it could not read the root-owned Armbian kernel worktree, and Armbian's patch commits mean that tree's HEAD never equals `kernel_source_ref`. VexRock at `71efc86` would have failed the same way.
- mi50-arm PR #25 fixed it and merged at `48c9b33288070cfda133851d18bb1c9cd6cc845b`. `platform/mi50-arm` and `userpatches/config/platform-core.lock` move there from `71efc86` (an ancestor). The range changes only the notice-bundle kernel lookup, its test and CI; no kernel, kernel config, patch or image content changes.
- Not yet run: a full VexRock image build at this pin, and any physical Orange Pi boot.

## 2026-12-24 — FEX pin moved to fork `main` at `b0cd8f7`

- **Change:** `fex-source.lock` and the customize hook move from `HelaFaye/FEX@153aac2` to `b0cd8f7f6aea0e570b77545a6bad33e9aa93860b`, the fork's `main` after FEX PR #2 merged.
- **What differs:** `git diff 153aac2 b0cd8f7` touches 40 files, none of them runtime source. The changes are GitHub workflows, `Scripts/CI_Hosted*`, `Scripts/CheckSelfHostedWorkflowGates.py`, `AGENTS.md` and regenerated `unittests/InstructionCountCI` expectations. The `vexrock_armv8_0_artifact` job in `ccpp.yml` is byte-identical between the two commits.
- **Artifact:** `main`'s push run [#51391616080](https://github.com/HelaFaye/FEX/actions/runs/51391616080) (`ccpp.yml`) passed and produced `fex-arm64-armv8.0-b0cd8f7f6aea0e570b77545a6bad33e9aa93860b`, artifact ID `17689036198`, published zip digest `sha256:3a4267b3a0299288962ad50a697eb3cad241ea358b2a8996e50a59d9bd1da7cb`.
- **Result (2026-12-24):** VexRock PR #26's exact-head job [#159368452748](https://github.com/HelaFaye/VexRock/actions/runs/51562348288/job/159368452748) ("Launch OpenEra CLI under FEX + Wine (ARM64)") passed.
  - It verified `HelaFaye/FEX@b0cd8f7` (run 51391616080, artifact 17689036198), archive SHA-256 `de9ccccc937268ef4d3de45cd592da76f492423e7da16219b6e8d7f50e0c6eee`, the ARMv8.0-A+CRC manifest and the bundled notices.
  - Smokes: `WINDOWS_PE_BANNER=Microsoft Windows 10.0.19043` and `OPENERA_CLI_HELP=passed`. This is hosted ARM64 emulation, not Orange Pi hardware.

## 2026-12-24 — shared core pin moved to mi50-arm `main` at `667cc20`

- mi50-arm PR #26 merged at `96206a80975e89d872b99080f0757d9e225ea331`. It moves the Armbian framework from `db15c9e` to `3342199` and the Orange Pi 5 Plus current kernel from Linux 6.18.68 to 6.18.70.
- It also retires two workarounds that Armbian `3342199` made obsolete: the empty CAN patch override and the `rk3588-1302` HDMI build fix. Its preparation step removes the exact copies an earlier build staged in a builder worktree.
- mi50-arm PR #27 then merged at `667cc20f3a75e3758e1f6edda0d14addd14319f5`. Without it, an existing ROCm prefix whose manifest records the previous Armbian ref `db15c9e` would be refused, forcing a full ROCm rebuild. The cross-build reads nothing from Armbian, so the prefix is reused when its input digest matches, and the image manifest records `rocm_prefix_armbian_ref`.
- `platform/mi50-arm` and `userpatches/config/platform-core.lock` move from `48c9b33` (an ancestor) to `667cc20`. ROCm stays on 6.3.3.
- Checked in mi50-arm before merging, all outside a full build: the full Armbian 6.18 patch series applies to 6.18.70; the watchdog, Rockchip DRM, amdgpu and TTM objects cross-compile; and all its fast CI checks pass.
- Not yet run: a full VexRock image build at this pin, or a physical Orange Pi boot.

## 2026-12-24 — shared core pin moved to mi50-arm `main` at `860b28c`

- `platform/mi50-arm` and `platform-core.lock` move from `667cc20` (an ancestor) to `860b28c9b6d26568b7688f8132d7f7f566206b2d`, mi50-arm `main` after PR #28 and PR #29.
  - PR #28: patch mode now retires the exact empty CAN override and `rk3588-1302` HDMI fix an earlier build staged, before its empty-override check. The first local Carbide build at `667cc20` stopped on that override.
  - PR #29: `prepare-mi50-resolute-image.sh` no longer has a machine-specific default `MI50_VOLUME`; its callers already set it.
- No kernel, kernel config, patch or image-content change. Not yet run: a full VexRock image build at this pin.

