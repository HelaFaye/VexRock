#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
SCRIPT="$ROOT/scripts/vexrock-pe-imports.py"
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT

# Build synthetic PE32+ images (no real binaries in the repository): one import
# directory entry per DLL in "imports" and one delay-load entry per DLL in "delay".
python3 - "$TMP" <<'PY'
import struct, sys
out = sys.argv[1]

def image(path, imports, delay):
    sect_rva, sect_raw, sect_size = 0x1000, 0x200, 0x200
    body = bytearray(sect_size)
    names_at = 0x100
    name_rvas = []
    for name in imports + delay:
        name_rvas.append(sect_rva + names_at)
        body[names_at:names_at + len(name) + 1] = name.encode() + b"\0"
        names_at += len(name) + 1
    imp_off = 0
    for i in range(len(imports)):
        struct.pack_into("<IIIII", body, imp_off + 20 * i, 0, 0, 0, name_rvas[i], 0)
    delay_off = 0x80
    for j in range(len(delay)):
        struct.pack_into("<IIIIIIII", body, delay_off + 32 * j, 1, name_rvas[len(imports) + j], 0, 0, 0, 0, 0, 0)
    pe = 0x40
    opt_size = 112 + 16 * 8
    hdr = bytearray(sect_raw)
    hdr[0:2] = b"MZ"
    struct.pack_into("<I", hdr, 0x3C, pe)
    hdr[pe:pe + 4] = b"PE\0\0"
    struct.pack_into("<HHIIIHH", hdr, pe + 4, 0x8664, 1, 0, 0, 0, opt_size, 0x22)
    opt = pe + 24
    struct.pack_into("<H", hdr, opt, 0x20B)
    struct.pack_into("<Q", hdr, opt + 24, 0x140000000)
    struct.pack_into("<I", hdr, opt + 108, 16)
    dirs = opt + 112
    if imports:
        struct.pack_into("<II", hdr, dirs + 8, sect_rva + imp_off, 20 * (len(imports) + 1))
    if delay:
        struct.pack_into("<II", hdr, dirs + 13 * 8, sect_rva + delay_off, 32 * (len(delay) + 1))
    sect = opt + opt_size
    hdr[sect:sect + 8] = b".idata\0\0"
    struct.pack_into("<IIII", hdr, sect + 8, sect_size, sect_rva, sect_size, sect_raw)
    with open(path, "wb") as stream:
        stream.write(hdr + body)

image(f"{out}/debug.exe", ["KERNEL32.dll", "VCRUNTIME140D.dll"], ["ucrtbased.dll"])
image(f"{out}/release.exe", ["KERNEL32.dll", "VCRUNTIME140.dll", "MSVCP140.dll"], ["api-ms-win-crt-runtime-l1-1-0.dll"])
PY

python3 "$SCRIPT" "$TMP/release.exe" > "$TMP/release.out"
for dll in KERNEL32.dll VCRUNTIME140.dll MSVCP140.dll api-ms-win-crt-runtime-l1-1-0.dll; do
  grep -Fqx "$TMP/release.exe: $dll" "$TMP/release.out" || fail "release import $dll was not listed"
done
python3 "$SCRIPT" --forbid-debug-crt "$TMP/release.exe" >/dev/null || fail "a release-runtime image was rejected"

python3 "$SCRIPT" "$TMP/debug.exe" > "$TMP/debug.out" || fail "listing alone must not fail"
grep -Fqx "$TMP/debug.exe: ucrtbased.dll" "$TMP/debug.out" || fail "delay-load import was not listed"
if python3 "$SCRIPT" --forbid-debug-crt "$TMP/debug.exe" >/dev/null 2>"$TMP/debug.err"; then
  fail "an image importing the MSVC debug runtime was accepted"
fi
grep -Fq 'ucrtbased.dll, vcruntime140d.dll' "$TMP/debug.err" || fail "debug runtime DLLs are not named case-insensitively"
if python3 "$SCRIPT" "$TMP/missing.exe" >/dev/null 2>&1; then fail "a missing file was accepted"; fi
printf 'not a pe' > "$TMP/bogus.exe"
if python3 "$SCRIPT" "$TMP/bogus.exe" >/dev/null 2>&1; then fail "a non-PE file was accepted"; fi

printf 'PASS: PE import listing covers normal and delay-load imports of synthetic PE32+ images.\n'
printf 'PASS: --forbid-debug-crt rejects MSVC debug runtime imports and accepts the release DLL runtime.\n'
