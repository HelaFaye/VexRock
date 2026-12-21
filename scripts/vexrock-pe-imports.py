#!/usr/bin/env python3
"""List the DLLs a Windows PE imports (normal and delay-load), without running it.

With --forbid-debug-crt, fail when any MSVC debug C/C++ runtime DLL is imported.
Those DLLs (ucrtbased.dll, vcruntime140d.dll, msvcp140d.dll, ...) ship only with
Visual Studio, are not redistributable, and are not provided by Wine, so a /MDd
(CMake Debug default) build cannot start under Wine.
"""
import argparse
import struct
import sys

DEBUG_CRT = {
    "ucrtbased.dll", "vcruntime140d.dll", "vcruntime140_1d.dll", "msvcp140d.dll",
    "msvcp140_1d.dll", "msvcp140_2d.dll", "msvcp140d_atomic_wait.dll", "concrt140d.dll",
}


def u16(data, off):
    return struct.unpack_from("<H", data, off)[0]


def u32(data, off):
    return struct.unpack_from("<I", data, off)[0]


def u64(data, off):
    return struct.unpack_from("<Q", data, off)[0]


def pe_imports(data):
    if data[:2] != b"MZ":
        raise ValueError("not an MZ executable")
    pe = u32(data, 0x3C)
    if data[pe:pe + 4] != b"PE\0\0":
        raise ValueError("missing PE signature")
    coff = pe + 4
    sections = u16(data, coff + 2)
    opt = coff + 20
    opt_size = u16(data, coff + 16)
    magic = u16(data, opt)
    if magic == 0x20B:
        image_base, ndirs_off, dirs = u64(data, opt + 24), opt + 108, opt + 112
    elif magic == 0x10B:
        image_base, ndirs_off, dirs = u32(data, opt + 28), opt + 92, opt + 96
    else:
        raise ValueError(f"unknown optional header magic 0x{magic:x}")
    ndirs = u32(data, ndirs_off)
    table = opt + opt_size
    spans = []
    for i in range(sections):
        s = table + 40 * i
        vsize, vaddr, rawsize, rawptr = struct.unpack_from("<IIII", data, s + 8)
        spans.append((vaddr, max(vsize, rawsize), rawptr))

    def offset(rva):
        for vaddr, size, rawptr in spans:
            if vaddr <= rva < vaddr + size:
                return rawptr + rva - vaddr
        raise ValueError(f"RVA 0x{rva:x} is outside every section")

    def cstring(rva):
        start = offset(rva)
        end = data.index(b"\0", start)
        return data[start:end].decode("ascii")

    names = []
    if ndirs > 1 and u32(data, dirs + 8):
        desc = offset(u32(data, dirs + 8))
        while any(data[desc:desc + 20]):
            names.append(cstring(u32(data, desc + 12)))
            desc += 20
    if ndirs > 13 and u32(data, dirs + 13 * 8):
        desc = offset(u32(data, dirs + 13 * 8))
        while any(data[desc:desc + 32]):
            attributes, name = u32(data, desc), u32(data, desc + 4)
            names.append(cstring(name if attributes & 1 else name - image_base))
            desc += 32
    return names


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--forbid-debug-crt", action="store_true")
    parser.add_argument("files", nargs="+")
    args = parser.parse_args()
    status = 0
    for path in args.files:
        with open(path, "rb") as stream:
            imports = pe_imports(stream.read())
        for name in imports:
            print(f"{path}: {name}")
        debug = sorted({name.lower() for name in imports} & DEBUG_CRT)
        if args.forbid_debug_crt and debug:
            print(f"ERROR: {path} imports MSVC debug runtime DLLs that Wine does not provide: "
                  f"{', '.join(debug)}; build with the release DLL runtime (MultiThreadedDLL)",
                  file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
