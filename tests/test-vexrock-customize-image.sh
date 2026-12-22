#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
HOOK="$ROOT/scripts/vexrock-customize-image.sh"
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
# shellcheck source=userpatches/config/fex-source.lock
source "$ROOT/userpatches/config/fex-source.lock"
grep -Fqx "FEX_SOURCE_COMMIT=\"$FEX_SOURCE_COMMIT\"" "$HOOK" \
  || fail "vexrock-customize-image.sh FEX_SOURCE_COMMIT does not match userpatches/config/fex-source.lock ($FEX_SOURCE_COMMIT)."

TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/rootfs-install" "$TMP/rootfs-normal/tmp/overlay" "$TMP/rootfs-bad" "$TMP/rootfs-amd64"
cat > "$TMP/bin/dpkg" <<'DPKG'
#!/usr/bin/env bash
[[ "${1:-}" == --print-architecture ]] || exit 64
printf '%s\n' "$VEXROCK_TEST_ARCH"
DPKG
cat > "$TMP/bin/apt-get" <<'APT'
#!/usr/bin/env bash
printf 'apt-get %s\n' "$*" >> "$VEXROCK_APT_LOG"
APT
cat > "$TMP/bin/readelf" <<'READELF'
#!/usr/bin/env bash
printf 'Machine: AArch64\n'
READELF
cat > "$TMP/bin/ldconfig" <<'LDCONFIG'
#!/usr/bin/env bash
printf 'ldconfig %s\n' "$*" >> "$VEXROCK_LDCONFIG_LOG"
[[ "$1" == -r && -d "$2" ]]
LDCONFIG
chmod 0755 "$TMP/bin/dpkg" "$TMP/bin/apt-get" "$TMP/bin/readelf" "$TMP/bin/ldconfig"
export VEXROCK_ROOTFS="$TMP/rootfs-install"
export VEXROCK_APT_LOG="$TMP/apt.log"
export VEXROCK_LDCONFIG_LOG="$TMP/ldconfig.log"
export VEXROCK_DPKG="$TMP/bin/dpkg"
export VEXROCK_APT_GET="$TMP/bin/apt-get"
export VEXROCK_READELF="$TMP/bin/readelf"
export VEXROCK_LDCONFIG="$TMP/bin/ldconfig"
export VEXROCK_TEST_ARCH=arm64
export PATH="$TMP/bin:$PATH"

make_archive() {
  local output=$1 commit=$2
  python3 - "$output" "$commit" <<'PY'
import hashlib
import io
import json
import sys
import tarfile

output, commit = sys.argv[1:]
license_path = "usr/share/doc/vexrock-fex/licenses/LICENSE"
license_data = b"MIT License\\nSynthetic test-only notice\\n"
manifest = {
    "schema": "vexrock-fex-install-v1",
    "repository": "HelaFaye/FEX",
    "source_commit": commit,
    "architecture": "arm64",
    "cpu_baseline": "armv8.0-a+crc",
    "cmake_tune_arch": "generic",
    "cmake_tune_cpu": "none",
    "install_prefix": "/usr",
    "build_thunks": True,
    "binfmt_registration": False,
    "experimental_memory_access_telemetry": "default-off; not enabled by this build",
    "submodules": [{"path": "External/example", "commit": "a" * 40}],
    "license_files": [{"path": license_path, "sha256": hashlib.sha256(license_data).hexdigest()}],
    "source_date_epoch": 1,
}
files = {
    "usr/bin/FEX": b"#!/bin/sh\nexit 0\n",
    "usr/bin/FEXBash": b"#!/bin/sh\nexit 0\n",
    "usr/bin/FEXServer": b"#!/bin/sh\nexit 0\n",
    "usr/bin/FEXRootFSFetcher": b"#!/bin/sh\nexit 0\n",
    "usr/share/vexrock/fex-build-manifest.json": (json.dumps(manifest, sort_keys=True) + "\n").encode(),
    license_path: license_data,
}
directories = {
    "usr", "usr/bin", "usr/lib", "usr/lib/fex-emu",
    "usr/lib/fex-emu/HostThunks", "usr/share", "usr/share/fex-emu",
    "usr/share/fex-emu/GuestThunks", "usr/share/vexrock",
    "usr/share/doc", "usr/share/doc/vexrock-fex",
    "usr/share/doc/vexrock-fex/licenses",
}
with tarfile.open(output, "w:gz") as archive:
    for name in sorted(directories):
        item = tarfile.TarInfo(name)
        item.type = tarfile.DIRTYPE
        item.mode = 0o755
        archive.addfile(item)
    for name, data in files.items():
        item = tarfile.TarInfo(name)
        item.size = len(data)
        item.mode = 0o755 if name.startswith("usr/bin/") else 0o644
        archive.addfile(item, io.BytesIO(data))
PY
}

FEX_ARCHIVE="$TMP/fex-install-arm64-armv8.0.tar.gz"
make_archive "$FEX_ARCHIVE" "$FEX_SOURCE_COMMIT"
bash "$HOOK" --install-fex-runtime "$FEX_ARCHIVE" "$TMP/rootfs-install"
for tool in FEX FEXBash FEXServer FEXRootFSFetcher; do
  [[ -x "$TMP/rootfs-install/usr/bin/$tool" ]] || fail "fork-built FEX tool was not installed: $tool"
done
[[ -s "$TMP/rootfs-install/usr/share/vexrock/fex-build-manifest.json" ]] \
  || fail "embedded FEX source manifest was not installed"
[[ -s "$TMP/rootfs-install/usr/share/doc/vexrock-fex/licenses/LICENSE" ]] \
  || fail "bundled FEX license text was not installed"
grep -Fq "ldconfig -r $TMP/rootfs-install" "$VEXROCK_LDCONFIG_LOG" \
  || fail "target-rootfs linker cache was not refreshed"

BAD_ARCHIVE="$TMP/fex-wrong-source.tar.gz"
make_archive "$BAD_ARCHIVE" "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
if bash "$HOOK" --install-fex-runtime "$BAD_ARCHIVE" "$TMP/rootfs-bad" >/dev/null 2>&1; then
  fail "an archive built from a different FEX commit was accepted"
fi
[[ ! -e "$TMP/rootfs-bad/usr/bin/FEX" ]] || fail "bad FEX archive was partially extracted"
export VEXROCK_TEST_ARCH=amd64
if bash "$HOOK" --install-fex-runtime "$FEX_ARCHIVE" "$TMP/rootfs-amd64" >/dev/null 2>&1; then
  fail "non-ARM64 FEX target rootfs was accepted"
fi
[[ ! -e "$TMP/rootfs-amd64/usr/bin/FEX" ]] || fail "wrong-architecture FEX archive was partially extracted"
export VEXROCK_TEST_ARCH=arm64

cp "$FEX_ARCHIVE" "$TMP/rootfs-normal/tmp/overlay/mi50-downstream-payload-vexrock-fex-runtime.tar.gz"
export VEXROCK_ROOTFS="$TMP/rootfs-normal"
bash "$HOOK" resolute rockchip-rk3588 orangepi5-plus yes
grep -Fq 'install -y --no-install-recommends binutils gamemode mesa-vulkan-drivers patchelf squashfs-tools sudo util-linux vulkan-tools vulkan-validationlayers xwayland' "$VEXROCK_APT_LOG" \
  || fail "expected Resolute ARM64 gaming diagnostics package set was not requested"
if grep -Eiq 'ppa:fex-emu/fex|fex-emu-(armv8|wine)' "$VEXROCK_APT_LOG"; then
  fail "the image customizer attempted to install FEX from the upstream PPA"
fi
[[ -s "$TMP/rootfs-normal/etc/vexrock/runtime-policy.conf" ]] || fail "VexRock runtime policy was not installed"
grep -Fq "VEXROCK_FEX=installed-from-HelaFaye-FEX-$FEX_SOURCE_COMMIT" "$TMP/rootfs-normal/etc/vexrock/runtime-policy.conf" \
  || fail "the exact fork-local FEX source commit was not recorded"
grep -Fq 'VEXROCK_FEX_CPU_BASELINE=armv8.0-a+crc' "$TMP/rootfs-normal/etc/vexrock/runtime-policy.conf" \
  || fail "the ARMv8.0-A+CRC baseline was not recorded"
grep -Fq 'VEXROCK_FEX_WINE_MODULES=not-installed-not-required-for-x86-64-guest-wine' "$TMP/rootfs-normal/etc/vexrock/runtime-policy.conf" \
  || fail "the unused ARM64EC/WoW64 module package was reported as installed"
grep -Fq 'VEXROCK_ARM64EC_WINE=not-installed-experimental' "$TMP/rootfs-normal/etc/vexrock/runtime-policy.conf" \
  || fail "the unqualified ARM64EC Wine runtime was misreported as installed"
grep -Fq 'VEXROCK_FEX_ROOTFS=per-user-setup-required-writable-ubuntu-24.04-x86-64' "$TMP/rootfs-normal/etc/vexrock/runtime-policy.conf" \
  || fail "the missing x86-64 guest RootFS was not recorded"
[[ -x "$TMP/rootfs-normal/usr/local/bin/vexrock-runtime-check" ]] || fail "runtime check utility was not installed"
grep -Fq 'for tool in FEX FEXBash FEXRootFSFetcher FEXServer' "$TMP/rootfs-normal/usr/local/bin/vexrock-runtime-check" \
  || fail "runtime check does not report the fork-built FEX tools"
if grep -Fq 'FEXLoader' "$TMP/rootfs-normal/usr/local/bin/vexrock-runtime-check"; then
  fail "runtime check reports a loader tool not built by the pinned source target set"
fi
[[ -x "$TMP/rootfs-normal/usr/local/bin/vexrock-setup-fex-rootfs" ]] \
  || fail "per-user FEX RootFS setup command was not installed"
cmp -s "$ROOT/scripts/vexrock-setup-fex-rootfs.sh" "$TMP/rootfs-normal/usr/local/bin/vexrock-setup-fex-rootfs" \
  || fail "installed per-user FEX RootFS command differs from its tracked source"
[[ -x "$TMP/rootfs-normal/usr/local/bin/vexrock-fex-smoke" ]] \
  || fail "FEX guest smoke command was not installed"
cmp -s "$ROOT/scripts/vexrock-fex-smoke.sh" "$TMP/rootfs-normal/usr/local/bin/vexrock-fex-smoke" \
  || fail "installed FEX guest smoke command differs from its tracked source"
[[ -x "$TMP/rootfs-normal/usr/local/bin/vexrock-fex-guest-chroot" ]] \
  || fail "FEX guest chroot command was not installed"
cmp -s "$ROOT/scripts/vexrock-fex-guest-chroot.sh" "$TMP/rootfs-normal/usr/local/bin/vexrock-fex-guest-chroot" \
  || fail "installed FEX guest chroot command differs from its tracked source"
[[ -x "$TMP/rootfs-normal/usr/local/bin/vexrock-install-guest-wine" ]] \
  || fail "pinned guest Wine installer was not installed"
cmp -s "$ROOT/scripts/vexrock-install-guest-wine.sh" "$TMP/rootfs-normal/usr/local/bin/vexrock-install-guest-wine" \
  || fail "installed guest Wine installer differs from its tracked source"
[[ -x "$TMP/rootfs-normal/usr/local/bin/vexrock-wine-smoke" ]] \
  || fail "FEX guest Wine smoke command was not installed"
cmp -s "$ROOT/scripts/vexrock-wine-smoke.sh" "$TMP/rootfs-normal/usr/local/bin/vexrock-wine-smoke" \
  || fail "installed Wine smoke command differs from its tracked source"
[[ -x "$TMP/rootfs-normal/usr/local/bin/vexrock-windows-pe-smoke" ]] \
  || fail "Windows PE smoke command was not installed"
cmp -s "$ROOT/scripts/vexrock-windows-pe-smoke.sh" "$TMP/rootfs-normal/usr/local/bin/vexrock-windows-pe-smoke" \
  || fail "installed Windows PE smoke command differs from its tracked source"

: > "$TMP/apt.log"
if bash "$HOOK" noble rockchip-rk3588 orangepi5-plus yes >/dev/null 2>&1; then
  fail "unsupported Ubuntu release was accepted"
fi
[[ ! -s "$TMP/apt.log" ]] || fail "package installation started before release validation"
if bash "$HOOK" resolute rockchip-rk3588 orangepi5p yes >/dev/null 2>&1; then
  fail "wrong board was accepted"
fi
if bash "$HOOK" resolute rockchip-rk3588 orangepi5-plus no >/dev/null 2>&1; then
  fail "non-desktop profile was accepted"
fi
export VEXROCK_TEST_ARCH=amd64
if bash "$HOOK" resolute rockchip-rk3588 orangepi5-plus yes >/dev/null 2>&1; then
  fail "non-ARM64 target rootfs was accepted"
fi

printf 'PASS: fork-built FEX artifact source, architecture, paths, thunks, and target ELF checks are enforced.\n'
printf 'PASS: VexRock installs only HelaFaye/FEX @ %s; no upstream PPA or ARM64EC/WoW64 module package is used.\n' "$FEX_SOURCE_COMMIT"
printf 'PASS: per-user x86-64 guest provisioning remains separate; Windows Wine/Proton and VKD3D-Proton remain unqualified.\n'
