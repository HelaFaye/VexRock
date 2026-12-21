# Vulkan capability evidence collection

VexRock adds a read-only collector at `scripts/vexrock-vulkan-capability-audit.sh`.

Run on the physical Orange Pi 5 Plus:

```bash
bash scripts/vexrock-vulkan-capability-audit.sh
```

The collector preserves the `vulkaninfo --summary` output, the full multi-device `vulkaninfo` report, per-device Vulkan Profiles JSON where supported by the installed Vulkan-Tools, PCI/sysfs identity, Vulkan ICD manifest contents, and Mesa/Vulkan package versions. It does not install drivers, set `VK_ICD_FILENAMES`, change firmware, or create a Vulkan device. Output is private by default (umask 077); inspect and redact it before sharing.

Do not assume GPU0 is the MI50. Match each summary GPU ID to vendor/device IDs, driver, and ICD in the full report. Capture the default loader first, then repeat with an explicit ICD manifest only after selecting its real path from the captured inventory.

## VKD3D-Proton screening

Upstream VKD3D-Proton describes these hard driver requirements in its README: Vulkan 1.3; descriptor indexing with at least 1,000,000 UpdateAfterBind descriptors for relevant descriptor types and essentially all `VkPhysicalDeviceDescriptorIndexingFeatures`; `samplerMirrorClampToEdge`; `shaderDrawParameters`; `VK_EXT_robustness2`; and `VK_KHR_push_descriptor`. It identifies `VK_EXT_image_view_min_lod` as important for optimal/correct behaviour; mutable descriptor types and descriptor buffers are recommended. See [the upstream driver requirements](https://github.com/lutris/vkd3d/blob/master/README.md#drivers).

This collector records raw per-device data rather than declaring a driver compatible from a simplified feature allowlist. Compare the report against the exact VKD3D-Proton release/tag selected for qualification: upstream notes that requirements and optional extensions can change.

Mesh-shader support is a separate per-device check. It is not part of the generic README hard-requirement list above, but a specific game shader path can still require it.

A Vulkan feature inventory does not prove device creation, real workload execution, DXGI, D3D12, VKD3D-Proton, GameCore, or title compatibility. Those remain separate test gates. The CI test uses synthetic output solely to validate collection logic; it is not a hardware capability result.

## Qualification order

1. Capture full inventory from the target without overriding the ICD.
2. Identify which GPU is the Mali-G610 and which is the MI50 using PCI/device identity and `deviceName`/`driverName`.
3. Repeat with each installed ICD separately, using the actual manifest names collected by the script.
4. Compare each adapter's Vulkan version, descriptor indexing feature bits and limits, required extensions, and mesh-shader features.
5. Only if an adapter satisfies the chosen VKD3D-Proton requirements, run a small Vulkan workload and then a D3D12 device-creation smoke. Keep all results tied to exact GPU/driver/Mesa/kernel versions.

Hardware results do not come from generic hosted CI or QEMU.