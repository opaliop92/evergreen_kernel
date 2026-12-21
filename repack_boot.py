#!/usr/bin/env python3
"""Repack Android Boot Image Header v2 (POCO M4 Pro 5G / evergreen, mt6833) with a new kernel image."""

import argparse
import hashlib
import struct
from pathlib import Path


def pad_page(buf: bytes, page_size: int) -> bytes:
    rem = len(buf) % page_size
    return buf + (b"\x00" * (page_size - rem) if rem else b"")


def align_up(size: int, page_size: int) -> int:
    return ((size + page_size - 1) // page_size) * page_size


def main() -> None:
    parser = argparse.ArgumentParser(description="Repack Android Boot Image v2 with a custom kernel (Image.gz-dtb / Image.gz)")
    parser.add_argument("--stock-boot", required=True, help="Path to stock boot_a.img dump")
    parser.add_argument("--kernel", required=True, help="Path to compiled kernel (Image.gz-dtb or Image.gz)")
    parser.add_argument("--dtb", default=None, help="Optional path to replacement DTB image (evergreen.dtb)")
    parser.add_argument("--output", default="dist/boot_new.img", help="Output boot image path")
    args = parser.parse_args()

    stock = Path(args.stock_boot).read_bytes()
    new_kernel = Path(args.kernel).read_bytes()
    new_dtb = Path(args.dtb).read_bytes() if args.dtb else None

    magic = stock[:8]
    if magic != b"ANDROID!":
        raise SystemExit(f"ERROR: Invalid boot magic: {magic!r}")

    (
        old_ksize, _kaddr,
        rsize, _raddr,
        ssize, _saddr,
        _tags_addr, page_size, hdr_ver, _os_ver,
    ) = struct.unpack_from("<10I", stock, 8)

    if hdr_ver != 2:
        raise SystemExit(f"ERROR: Expected boot header v2 for evergreen, got v{hdr_ver}")
    if page_size not in (2048, 4096):
        raise SystemExit(f"ERROR: Unexpected page size: {page_size}")

    # Boot header v2 extra fields (right after name[16] + cmdline[512] + id[32] + extra_cmdline[1024])
    # Offsets: recovery_dtbo_size @ 1632 (uint32), recovery_dtbo_offset @ 1636 (uint64),
    #          header_size @ 1644 (uint32), dtb_size @ 1648 (uint32), dtb_addr @ 1652 (uint64)
    rec_dtbo_size, _rec_dtbo_off, hdr_size, old_dtb_size, _dtb_addr = struct.unpack_from("<IQIIQ", stock, 1632)

    off = page_size
    off += align_up(old_ksize, page_size)
    ramdisk = stock[off : off + rsize]
    off += align_up(rsize, page_size)
    second = stock[off : off + ssize]
    off += align_up(ssize, page_size)
    rec_dtbo = stock[off : off + rec_dtbo_size]
    off += align_up(rec_dtbo_size, page_size)
    dtb = new_dtb if new_dtb is not None else stock[off : off + old_dtb_size]

    hdr = bytearray(stock[:page_size])
    struct.pack_into("<I", hdr, 8, len(new_kernel))     # kernel_size
    struct.pack_into("<I", hdr, 16, len(ramdisk))       # ramdisk_size
    struct.pack_into("<I", hdr, 24, len(second))        # second_size
    struct.pack_into("<I", hdr, 1632, len(rec_dtbo))    # recovery_dtbo_size
    struct.pack_into("<I", hdr, 1648, len(dtb))         # dtb_size

    # Recompute recovery_dtbo_offset if present
    if rec_dtbo:
        new_rec_off = page_size + align_up(len(new_kernel), page_size) + align_up(len(ramdisk), page_size) + align_up(len(second), page_size)
        struct.pack_into("<Q", hdr, 1636, new_rec_off)

    # Recompute SHA-1 id field (offset 576, 32 bytes)
    h = hashlib.sha1()
    for part in (new_kernel, ramdisk, second, rec_dtbo, dtb):
        if part:
            h.update(part)
            h.update(struct.pack("<I", len(part)))
    digest = h.digest()
    hdr[576 : 576 + 32] = digest + b"\x00" * (32 - len(digest))

    out = (
        bytes(hdr)
        + pad_page(new_kernel, page_size)
        + pad_page(ramdisk, page_size)
        + pad_page(second, page_size)
        + pad_page(rec_dtbo, page_size)
        + pad_page(dtb, page_size)
    )

    if len(out) > len(stock):
        raise SystemExit(f"ERROR: Repacked image ({len(out)} bytes) exceeds stock boot size ({len(stock)} bytes)")

    out_path = Path(args.output)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_bytes(out)

    print(f"Created {out_path} ({len(out)} bytes / {len(out)/1024/1024:.2f} MB)")
    print(f"  Header: v{hdr_ver} (hdr_size={hdr_size}, page_size={page_size})")
    print(f"  kernel={len(new_kernel)}, ramdisk={len(ramdisk)}, second={len(second)}, rec_dtbo={len(rec_dtbo)}, dtb={len(dtb)}")
    print(f"  SHA256: {hashlib.sha256(out).hexdigest()}")


if __name__ == "__main__":
    main()
