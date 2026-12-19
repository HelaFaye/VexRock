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
- QEMU ARM64 userspace or generic-machine tests do not emulate RK3588 DDR initialization or qualify modified LPDDR4X timing. Keep those limitations explicit in CI and release claims.

## Validation
- Run shell linting and script-level tests for changed scripts.
- Validate image customization in a disposable build environment before recommending a flash.
- Distinguish PCIe enumeration, driver binding, DRM render-node availability, Vulkan device enumeration, KFD/ROCm discovery, and actual compute execution as separate gates.
- Update `docs/PROGRESS.md` and `docs/PLAN.md` with material changes.

## Tool economy and cost control

- Before choosing a tool, assess whether it consumes a finite quota, metered credits, paid compute, or other billable resources. Prefer methods that avoid recurring or finite usage costs when they can achieve the same result reliably.
- Prefer, in order where appropriate: inspect the existing worktree and cached artifacts; use local commands and tests; use already-available GitHub/API or connected-app tools; use free/public documentation and CI allowances; use metered browser automation or paid external services only when interaction or capability is genuinely unavailable through lower-cost methods.
- Use TinyFish/browser automation only for tasks that genuinely require a live interactive browser. Do not use it for routine repository reads, diffs, file edits, GitHub metadata, or other operations supported by direct GitHub/API tools.
- Batch related read operations, avoid redundant polling/searching, reuse verified results, and keep test matrices and CI jobs proportionate to the question being answered. Prefer focused deterministic checks before expensive or broad runs.
- Do not incur charges, purchase credits, enable paid services, start paid compute, or change billing/runner plans without the repository owner's explicit approval. If a required operation has a material or uncertain cost, stop and explain the cost/benefit before proceeding.
- Never trade away correctness, security, provenance, or required validation merely to save cost. Record when a lower-cost check is only partial, synthetic, or otherwise weaker than the required qualification.
