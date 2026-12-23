# VexRock interactive-shell defaults for the documented non-coherent RK3588 PCIe host.
# ROCm/HIP processes using the MI50 may opt into kernel-backed GTT for pageable
# host memory. This does not enable ROCm, prove KFD operation, or affect systemd
# services that do not source /etc/profile.d.
export HSA_USERPTR_FOR_PAGED_MEM=0

# The MI50 is natively gfx906; do not spoof its identity.
unset HSA_OVERRIDE_GFX_VERSION

# Leave RADV_PERFTEST unset until a workload-specific benchmark demonstrates
# that an individual Mesa experimental feature is correct and beneficial.
