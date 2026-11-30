#!/usr/bin/env python3
# SPDX-License-Identifier: BSD-2-Clause
"""ld64.lld cannot write a dynamic linker (-dylinker is not implemented): make one of the executable it writes.

    mkdylinker.py IN OUT

The header's file type becomes MH_DYLINKER and the LC_LOAD_DYLINKER that names /usr/lib/dyld becomes the image's own
LC_ID_DYLINKER (the two commands have the same layout).  Everything else stays: darwinator takes the entry from LC_MAIN.
"""
import struct
import sys

MH_MAGIC_64, MH_EXECUTE, MH_DYLINKER = 0xfeedfacf, 2, 7
LC_LOAD_DYLIB, LC_LOAD_DYLINKER, LC_ID_DYLINKER, LC_SEGMENT_64 = 0xc, 0xe, 0xf, 0x19
LC_DYLD_CHAINED_FIXUPS = 0x80000034


def main(src, dst):
    data = bytearray(open(src, "rb").read())
    magic, _, _, filetype, ncmds = struct.unpack_from("<IiiII", data, 0)
    if magic != MH_MAGIC_64 or filetype != MH_EXECUTE:
        sys.exit(f"{src}: not a 64-bit Mach-O executable")
    off, seen, imports = 32, set(), 0
    for _ in range(ncmds):
        cmd, size = struct.unpack_from("<II", data, off)
        seen.add(cmd)
        if cmd == LC_LOAD_DYLINKER:
            struct.pack_into("<I", data, off, LC_ID_DYLINKER)
        elif cmd == LC_LOAD_DYLIB:
            sys.exit(f"{src}: it links a dylib; dyld cannot")
        elif cmd == LC_SEGMENT_64:
            name = data[off + 8:off + 24].rstrip(b"\0")
            vmaddr = struct.unpack_from("<Q", data, off + 24)[0]
            if name == b"__PAGEZERO" and struct.unpack_from("<Q", data, off + 32)[0]:
                sys.exit(f"{src}: has a __PAGEZERO (link with -pagezero_size 0)")
            if name == b"__TEXT" and vmaddr:
                sys.exit(f"{src}: __TEXT at {vmaddr:#x}, not 0: the kernel adds its own base")
        if cmd == LC_DYLD_CHAINED_FIXUPS:
            dataoff = struct.unpack_from("<I", data, off + 8)[0]
            imports = struct.unpack_from("<I", data, dataoff + 16)[0]	# dyld_chained_fixups_header.imports_count
        off += size
    if imports:
        sys.exit(f"{src}: {imports} binds (weak symbols?): dyld only rebases itself, it cannot bind (export only the entry point)")
    if LC_DYLD_CHAINED_FIXUPS not in seen:
        sys.exit(f"{src}: no chained fixups (dyld rebases itself through them)")
    if LC_LOAD_DYLINKER not in seen:
        sys.exit(f"{src}: no LC_LOAD_DYLINKER to turn into LC_ID_DYLINKER")
    struct.pack_into("<I", data, 12, MH_DYLINKER)
    open(dst, "wb").write(data)


if __name__ == "__main__":
    main(*sys.argv[1:3])
