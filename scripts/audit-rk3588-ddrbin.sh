#!/usr/bin/env bash
# Read-only extraction of the pinned Orange Pi 5 Plus RK3588 DDR blob.
# This does not modify firmware, build an image, or access target hardware.
set -u

readonly RKBIN_REPO_COMMIT="98f106532c684c1741c10d027566bfd3662a4698"
readonly RKBIN_DDR_PATH="rk35/rk3588_ddr_lp4_2112MHz_lp5_2400MHz_v1.20_20250926.bin"
readonly RKBIN_DDR_GIT_BLOB="c6288879fb6e1af8d4354d5a82854bc26fc5452a"
readonly TOOL_REPO_COMMIT="3e288fe814e059dd06833495f845cab04ac20a5c"
readonly TOOL_PATH="tools/ddrbin_tool.py"
readonly TOOL_GIT_BLOB="745a50063c6761ff6a4e4f153b0079db85465d62"

out_dir="${1:-${RUNNER_TEMP:-/tmp}/rk3588-ddr-audit}"
mkdir -p -- "$out_dir" || {
  printf 'ERROR: cannot create output directory: %s\n' "$out_dir" >&2
  exit 1
}

download_and_verify() {
  local url="$1"
  local destination="$2"
  local expected_blob="$3"
  local actual_blob

  curl --fail --silent --show-error --location --retry 3 "$url" --output "$destination" || return 1
  actual_blob="$(git hash-object "$destination")" || return 1
  if [[ "$actual_blob" != "$expected_blob" ]]; then
    printf 'ERROR: Git blob SHA mismatch for %s\nexpected: %s\nactual:   %s\n' "$destination" "$expected_blob" "$actual_blob" >&2
    return 1
  fi
}

tool_url="https://raw.githubusercontent.com/rockchip-linux/rkbin/$TOOL_REPO_COMMIT/$TOOL_PATH"
ddr_url="https://raw.githubusercontent.com/armbian/rkbin/$RKBIN_REPO_COMMIT/$RKBIN_DDR_PATH"

download_and_verify "$tool_url" "$out_dir/ddrbin_tool.py" "$TOOL_GIT_BLOB" || exit 1
download_and_verify "$ddr_url" "$out_dir/rk3588-ddr.bin" "$RKBIN_DDR_GIT_BLOB" || exit 1

uname -m > "$out_dir/toolchain.txt"
python3 --version >> "$out_dir/toolchain.txt" 2>&1
python3 -c 'import platform; print("python machine:", platform.machine())' >> "$out_dir/toolchain.txt"
printf 'rkbin tool repository: rockchip-linux/rkbin @ %s\n' "$TOOL_REPO_COMMIT" >> "$out_dir/toolchain.txt"
printf 'rkbin DDR repository: armbian/rkbin @ %s\n' "$RKBIN_REPO_COMMIT" >> "$out_dir/toolchain.txt"
printf 'DDR blob path: %s\n' "$RKBIN_DDR_PATH" >> "$out_dir/toolchain.txt"
printf 'DDR blob Git object: %s\n' "$RKBIN_DDR_GIT_BLOB" >> "$out_dir/toolchain.txt"
printf 'Tool Git object: %s\n' "$TOOL_GIT_BLOB" >> "$out_dir/toolchain.txt"
sha256sum "$out_dir/ddrbin_tool.py" "$out_dir/rk3588-ddr.bin" > "$out_dir/sha256sums.txt"

python3 "$out_dir/ddrbin_tool.py" rk3588 -g "$out_dir/rk3588-ddr-parameters.txt" "$out_dir/rk3588-ddr.bin" > "$out_dir/extractor.log" 2>&1
extract_status=$?
if (( extract_status != 0 )); then
  cat "$out_dir/extractor.log" >&2
  printf 'ERROR: ddrbin_tool.py extraction failed with status %s\n' "$extract_status" >&2
  exit "$extract_status"
fi

if [[ ! -s "$out_dir/rk3588-ddr-parameters.txt" ]] || ! grep -qx 'end' "$out_dir/rk3588-ddr-parameters.txt"; then
  printf 'ERROR: extracted parameter report is missing or incomplete.\n' >&2
  exit 1
fi


# These assertions make the pinned baseline configuration an executable CI
# contract. They do not imply that these flags are sufficient RowHammer
# mitigations or that the physical board uses the same DRAM.
for expected in \
  'first_init_dram_type=8' \
  'lp4x_freq=2112' \
  'ext_temp_ref=0' \
  'per_bank_ref_en=1' \
  'derate_en=1'; do
  if ! grep -qx "$expected" "$out_dir/rk3588-ddr-parameters.txt"; then
    printf 'ERROR: expected pinned baseline parameter not found: %s\n' "$expected" >&2
    exit 1
  fi
done

sha256sum "$out_dir/rk3588-ddr-parameters.txt" >> "$out_dir/sha256sums.txt"

{
  printf 'Read-only RK3588 DDR binary extraction\n'
  printf '=======================================\n'
  cat "$out_dir/toolchain.txt"
  printf '\nRelevant extracted parameters (if present):\n'
  grep -Ein 'derate_en|per_bank_ref_en|ext_temp_ref|trefi|refresh|fsp|freq_mhz|version' "$out_dir/rk3588-ddr-parameters.txt" || true
  printf '\nSHA-256:\n'
  cat "$out_dir/sha256sums.txt"
  printf '\nExtraction status: PASS\n'
  printf 'This is a binary-configuration inspection only; it is not a mitigation or hardware-efficacy test.\n'
} > "$out_dir/summary.txt"

cat "$out_dir/summary.txt"
printf '\nFull extracted report: %s\n' "$out_dir/rk3588-ddr-parameters.txt"
