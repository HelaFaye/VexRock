# RK3588 RowHammer experiment: current evidence and gates

**Status: baseline binary audit only. No mitigation image or hardware efficacy claim.**

## Objective

Establish a reproducible baseline for the Orange Pi 5 Plus (RK3588, 16 GB) before attempting any refresh-policy experiment. The first CI stage extracts the selected DDR initialization binary's encoded parameters without modifying it.

## Exact baseline inputs

The Armbian framework source inspected for the current Orange Pi 5 Plus build selects:

- DDR binary: `rk35/rk3588_ddr_lp4_2112MHz_lp5_2400MHz_v1.20_20250926.bin`
- BL31: `rk35/rk3588_bl31_v1.48.elf`
- Boot scenario: `spl-blobs` (proprietary DDR initialization binary + mainline U-Boot SPL + ATF).

For reproducibility, the audit workflow pins the DDR artifact to:

- Repository: [armbian/rkbin](https://github.com/armbian/rkbin)
- Repository commit: `98f106532c684c1741c10d027566bfd3662a4698`
- DDR binary Git blob: `c6288879fb6e1af8d4354d5a82854bc26fc5452a`

The extractor is pinned separately:

- Repository: [rockchip-linux/rkbin](https://github.com/rockchip-linux/rkbin)
- Repository commit: `3e288fe814e059dd06833495f845cab04ac20a5c`
- `tools/ddrbin_tool.py` Git blob: `745a50063c6761ff6a4e4f153b0079db85465d62`

CI verifies each downloaded file against its Git blob object ID before invoking the extractor. It records SHA-256 checksums and uploads the extracted parameter report and logs.

## What upstream documents

The pinned Rockchip DDR binary tool guide lists RK3588 support for `per_bank_ref_en` and `derate_en` beginning with DDR binary V1.09. It lists `ext_temp_ref` for other SoCs, not RK3588, and states that `ext_temp_ref` does not take effect when `derate_en=1`.

Consequently:

- Do not use `ext_temp_ref` as an assumed RK3588 2× refresh switch.
- `per_bank_ref_en` is not, by itself, proof of RowHammer mitigation.
- `derate_en` is temperature-dependent behavior, not a fixed 2× refresh setting.
- Do not directly write controller refresh registers or modify an IDB/DDR blob until the complete RK3588 timing/configuration path and recovery method are verified.

## CI scope and limitations

The workflow `.github/workflows/rk3588-ddr-audit.yml`:

1. Downloads only the pinned DDR binary and pinned extractor source.
2. Verifies their Git blob IDs.
3. Runs the extractor's documented `-g` mode for `rk3588` on x86_64.
4. Repeats the extraction in an ARM64 Ubuntu userspace under QEMU user-mode emulation.
5. Records the executing userspace architecture and SHA-256 of the extracted report so x86_64 and ARM64 outputs can be compared.
6. Checks the same expected baseline fields in both runs and uploads architecture-specific reports, logs, and checksums.

The QEMU job validates the ARM64 userspace execution path of the Python extractor. It does **not** emulate RK3588 silicon, the DDR controller, LPDDR4X, Rockchip SPL/DDR initialization, or electrical memory behavior. It is not a QEMU boot test of a modified DDR firmware image. The workflow does **not** build an Armbian image, alter the DDR binary, create a hardened variant, flash storage, boot hardware, or measure bit flips. A passing workflow proves artifact identity and reproducible parameter extraction only.

## Extracted baseline result (CI run 50008165559)

**CI passed.** The first GitHub Actions extraction completed successfully on 2026-12-17. It verified both pinned Git blob IDs, ran Rockchip's extractor, produced the complete 13,532-byte parameter report, and uploaded the artifact.

The extracted configuration begins with:

```text
/* DDR b8ce94f14b cym 25/09/26-15:48.05,fwver: v1.20 */
lp4_freq=2112
lp4x_freq=2112
lp5_freq=2400
ext_temp_ref=0
per_bank_ref_en=1
derate_en=1
trfc_mode=0
first_init_dram_type=8
```

The tool guide maps `first_init_dram_type=8` to LPDDR4X. This is what the pinned binary requests for initial DRAM training; it is not an independent measurement of the physical DRAM fitted to the user's board.

**Important baseline discovery:** the selected DDR binary already enables both `per_bank_ref_en=1` and `derate_en=1`. It also has `ext_temp_ref=0`. Per the tool guide, `ext_temp_ref` has no effect when `derate_en=1` anyway. Therefore the proposed experiment cannot be described as “turning on per-bank refresh” or “enabling temperature derating” relative to this baseline: both are already enabled.

The extracted text exposes `trfc_mode=0`, but no direct `tREFI` parameter. This extractor output therefore does not establish a supported direct `tREFI` edit path. A refresh interval change must not be invented by mapping unrelated fields or editing undocumented binary offsets.

### Recorded checksums

- DDR binary SHA-256: `4986b4711fee4a32f716fcf6e3491291f43193ded98caff7cff3e2f081b506e6`
- Extractor SHA-256: `1edfd0cbfed0f7650523d03881822015ba1301bb412629d54b2fca892eea86a7`
- Artifact ZIP SHA-256: `bdc85b670f330f6ac48b257ae7b73b4867813dc9be4b0c1d1345e6318daa14d2`
- Artifact: [rk3588-ddr-baseline-audit-b3924c82c77936579554c453ad13ecfce563d225](https://github.com/HelaFaye/OrangePi5P-Gaming-Armbian/actions/runs/50008165559/artifacts/17095020282)

## Required gates before an A/B mitigation build

1. Review the extracted baseline parameters and identify all relevant refresh fields and frequency sets.
2. Confirm that the extractor can round-trip the untouched RK3588 binary byte-for-byte (or explain every expected metadata/checksum difference) in a disposable CI job. Do not assume a generated file is equivalent merely because it parses.
3. Establish the exact DRAM type, density, topology, and timing configuration for the 16 GB Orange Pi 5 Plus board variant.
4. Find authoritative RK3588 documentation for a supported refresh-rate increase and its interaction with temperature derating, per-bank refresh, self-refresh, and dynamic frequency switching.
5. Verify that the resulting binary remains compatible with the board's DRAM and boot chain; test recovery with a separate, disposable SD card before any persistent boot-media change.
6. Only then prepare two images from identical pinned inputs, with the validated refresh policy as the sole intended difference.
7. Validate the active boot artifacts on the physical board before conducting controlled A/B memory-disturbance measurements.

## Test interpretation

A finite run with no observed flips is not proof of RowHammer immunity. Record board revision, DRAM identity where discoverable, boot artifact hashes, ambient and DRAM temperatures where available, test duration, workload parameters, memory coverage, resets, ECC/error reporting, and bit-flip addresses. Randomize baseline/hardened run order and repeat trials. Keep valuable data off the test device.

## Evidence classification

| Evidence | What it can establish |
|---|---|
| GitHub Actions extraction | Input identity, tool reproducibility, encoded baseline parameters |
| CI round-trip and static checks | Binary-tool consistency, not electrical behavior |
| Successful boot on the target | Boot compatibility for that board and configuration |
| Controlled physical A/B trials | Observed behavior under the recorded conditions |
| Repeated testing across board/temperature/DRAM variation | Stronger empirical evidence, still not universal immunity |

