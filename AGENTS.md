# Repository instructions

## Engineering workflow
- Read this file and the relevant project documentation before changing build logic.
- Preserve existing work. Never reset, force-push, delete branches, or overwrite files without inspecting their current state.
- Keep hardware claims evidence-based. Label static analysis, cross-builds, emulation, and hardware tests separately.
- Record source revisions, build inputs, logs, test results, and unresolved risks.
- Prefer small, reviewable commits and reproducible scripts.
- Do not flash GPU VBIOS, modify firmware, or apply persistent device settings from automated build/provisioning scripts.
- Do not bundle proprietary firmware, game BIOS files, game images, or other copyrighted payloads. Document user-supplied provisioning separately.
- For Armbian changes, follow the current upstream build framework's documented hooks and board configuration; pin external inputs where practical.
- Do not claim MI50 ROCm/HIP, Vulkan, display, or PCIe functionality until each has a test with recorded hardware and software details.

## Common-core and distribution boundary

- `mi50-arm` is the shared hardware/platform core. Put reusable RK3588 platform diagnostics, kernel/driver enablement, and hardware-independent common tests there when they are genuinely shared.
- This repository owns the Orange Pi 5 Plus Armbian distribution: its Armbian build hooks, board-specific boot chain, selected DDR/BL31/U-Boot inputs, image composition, and distro release policy stay here.
- Carbide is a separate distribution that consumes a pinned `mi50-arm` core revision. Do not make Carbide depend on VexRock's distro packaging or copy VexRock-specific boot policy into the common core.
- Keep distro-specific test wiring in this repository. If a shared-core API or artifact contract changes, update its owner first and consume an immutable tested revision here.
- The production image entry point is `scripts/build-vexrock-image.sh`, which delegates kernel/AMDGPU/KFD/firmware/ROCm ownership to the pinned `mi50-arm` core. The old `scripts/build-image.sh` and `.github/workflows/kernel-config.yml` are manual-only legacy experiments; the script requires an explicit `VEXROCK_ALLOW_LEGACY_IMAGE_BUILD=1` opt-in and must never be used to build production images or qualify the shared-core kernel.
- QEMU ARM64 userspace or generic-machine tests do not emulate RK3588 DDR initialization or qualify modified LPDDR4X timing. Keep those limitations explicit in CI and release claims.

## Validation
- Run shell linting and script-level tests for changed scripts.
- Validate image customization in a disposable build environment before recommending a flash.
- Distinguish PCIe enumeration, driver binding, DRM render-node availability, Vulkan device enumeration, KFD/ROCm discovery, and actual compute execution as separate gates.
- Update `docs/PROGRESS.md` and `docs/PLAN.md` with material changes.

## FEX and Windows-runtime separation

- Keep the ARM64 FEX host and x86-64 guest separate. The image customizer may install only the immutable `HelaFaye/FEX` ARM64 artifact selected by `userpatches/config/fex-source.lock` and verified by `scripts/fetch-vexrock-fex-artifact.sh`; do not use the upstream FEX PPA, upstream binaries, floating tags or an alternate source fallback. The shared core must stage the artifact through its hash-verified downstream payload API. Do not download a full x86-64 RootFS or install guest Wine during image assembly.
- `fex-emu-wine` is the FEX ARM64EC/WoW64 compatibility-module package; it is not the Windows Wine runtime. Do not mark ARM64EC Wine as available until an actual AArch64 Wine build has been produced and tested with those modules.
- Provision the Ubuntu 24.04 x86-64 guest per user with `vexrock-setup-fex-rootfs`. It must run unprivileged, verify the FEX catalog XXH3-64, extract a writable guest, preserve existing FEX configuration, and fail closed on corrupt archives/configuration.
- Use FEX's official `chroot.py` path through `vexrock-fex-guest-chroot` for guest package management. Do not use `FEXBash` as a chroot or package installer; reserve it for unprivileged guest command execution/smoke tests.
- Guest Windows Wine is a separate opt-in operation through `vexrock-install-guest-wine`. Keep the pinned x86-64 Wine packages inside the guest; never install x86 Wine packages into the ARM64 host. Do not install Proton, Steam, or VKD3D-Proton until separate package/version and Vulkan-feature qualification is recorded.
- After a guest Wine install, use `vexrock-wine-smoke` to confirm the x86-64 Wine loader starts and reports the expected version. Then use `vexrock-windows-pe-smoke` to exercise Wine's built-in `cmd.exe /c ver` and check the `Microsoft Windows` banner. The native ARM64 CI job executes Wine in a real FEX guest; the shell fixtures mock the wrappers. Do not claim Windows PE execution until the real guest smoke passes, and do not claim Direct3D 12 compatibility until separately tested.
- CI fixtures use fake package managers, fetchers, chroot tools, and FEX launchers. They establish script control flow only; they do not download a guest, run FEX, install Wine, execute Windows applications, or qualify the Orange Pi/MI50 hardware.
- The ARM64EC/WoW64 approach is an experimental alternative. Do not treat the presence of the FEX module package as proof of a complete ARM64 Wine runtime or title compatibility.


## Xbox Series X|S GameCore target

- The intended GTA VI target is the local Xbox Series X|S edition, not a Windows PC release. Keep FEX/Wine/Proton Windows-PE experiments labelled as generic Windows-PC groundwork; they are not an Xbox GameCore runtime.
- Track the owned `HelaFaye/OpenEra` repository at immutable commits recorded in `docs/GTA-VI-FEASIBILITY.md`. The fork has a growing set of open candidate PRs covering RDNA2 decoder/texture correctness, XMem safety, local profile/save persistence, LDS shader lowering, cache concurrency, and XAsync lifetime. Some PRs add regression tests for behavior already present. OpenEra is GPL-3.0, Windows x64-only, experimental, and follows its own clean-room policy. Keep its implementation in its own repository; do not vendor, copy, relicense, or silently make it part of VexRock's candidate Apache-2.0 scope.
- OpenEra's supported content input is an already-unpacked title folder. Its XVD/XVC parser supports only unencrypted metadata; encrypted packages/decryption are explicitly out of scope. Do not implement or automate retail XVC decryption, key extraction, security circumvention, leaked SDK use, or proprietary package handling.
- Do not place retail game packages, executable payloads, assets, keys, console dumps, proprietary firmware, or personal console data in Git, CI, workflow artifacts, issues, or test fixtures. Use original synthetic test programs and permitted public specifications for CI.
- A Wine/FEX process-start smoke for the OpenEra Windows executable proves only that the CLI starts. It does not qualify GameCore APIs, XVC/package access, D3D12.x, audio, input, title loading, or GTA VI compatibility.
- Keep OpenEra's upstream Windows x64 build, ARM64-hosted FEX/Wine experiment, generic synthetic PE tests, Orange Pi/MI50 hardware validation, and actual title compatibility as separate evidence gates. See `docs/GTA-VI-FEASIBILITY.md`.

## Tool economy and cost control

- Before choosing a tool or external service, assess whether it consumes a finite quota, metered credits, paid compute, or other billable resources. Prefer methods that avoid recurring or finite usage costs when they can achieve the same result reliably.
- Prefer existing local capabilities, cached artifacts, built-in integrations, direct APIs, and free/public resources where appropriate. Use metered browser automation or paid external services only when the required interaction or capability is genuinely unavailable through lower-cost methods.
- Do not use a costly or quota-limited capability for routine work when an equivalent lower-cost method is available. Batch related read operations, avoid redundant polling and searches, reuse verified results, and keep test matrices and validation runs proportionate to the question being answered.
- Do not incur charges, purchase credits, enable paid services, start paid compute, or change billing plans without the repository owner's explicit approval. If a required operation has a material or uncertain cost, stop and explain the cost/benefit before proceeding.
- Never trade away correctness, security, provenance, or required validation merely to save cost. Record when a lower-cost check is only partial, synthetic, or otherwise weaker than the required qualification.
