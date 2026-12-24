#!/usr/bin/env python3
"""Rockchip's two loader containers for the RK3326, packed and checked (docs/CARD-IMAGE.md, "The loader with source").

  pack-loader.py uboot U-BOOT.BIN OUT     the U-Boot slot (sector 16384): 4 copies of 1 MiB, loaded at 0x00200000
  pack-loader.py trust BL31.ELF OUT       the trust image (sector 24576): BL31 alone, 2 copies of 2 MiB
  pack-loader.py check FILE               checks either (every copy: checksums, sizes) and says what it holds; exit 1 if it is bad

The layouts were read from a loader that starts the R36S and are written here from that and from U-Boot's published struct names; the tests
pack the pieces of that loader again and get the same bytes. Standard library only.
"""
import hashlib
import struct
import sys

LOAD = 0x00200000
UBOOT_COPY, UBOOT_COPIES = 1 << 20, 4
TRUST_COPY, TRUST_COPIES = 2 << 20, 2
HEAD = 2048
COMPONENTS = 800          # one 48-byte record per piece: SHA-256, load address, sectors
SIGNATURE = 256           # empty; the pieces' list (16 bytes each) comes after it


def crc_rk(data):
    """CRC-32 with Rockchip's own polynomial 0x04c10db7 (not the common 0x04c11db7), high bit first, starting at 0."""
    table = []
    for i in range(256):
        c = i << 24
        for _ in range(8):
            c = (c << 1) ^ (0x04C10DB7 if c & 0x80000000 else 0)
            c &= 0xFFFFFFFF
        table.append(c)
    c = 0
    for b in data:
        c = ((c << 8) & 0xFFFFFFFF) ^ table[(c >> 24) ^ b]
    return c


def js_hash(data):
    h = 0x47C6A7E6
    for b in data:
        h ^= ((h << 5) + b + (h >> 2)) & 0xFFFFFFFF
    return h


def uboot(payload):
    payload += b"\0" * (-len(payload) % 4)
    if HEAD + len(payload) > UBOOT_COPY:
        sys.exit(f"pack-loader: U-Boot is {len(payload)} bytes; a copy holds {UBOOT_COPY - HEAD}")
    tail = struct.pack("<3I", LOAD, len(payload), 32)
    head = struct.pack("<8s6I", b"LOADER  ", 0, 0, LOAD, len(payload), crc_rk(payload), 32)
    head += hashlib.sha256(payload + tail).digest() + struct.pack("<I", js_hash(payload))
    return (head.ljust(HEAD, b"\0") + payload).ljust(UBOOT_COPY, b"\0") * UBOOT_COPIES


def elf_pieces(elf):
    if elf[:5] != b"\x7fELF\x02":
        sys.exit("pack-loader: BL31 is not a 64-bit ELF file")
    at, = struct.unpack_from("<Q", elf, 32)
    count, = struct.unpack_from("<H", elf, 56)
    pieces = []
    for i in range(count):
        kind, _, off, _, addr, size = struct.unpack_from("<IIQQQQ", elf, at + 56 * i)
        if kind == 1 and size:
            pieces.append((b"BL31", addr, elf[off:off + size]))
    return pieces


def trust(pieces):
    """pieces: (name, load address, bytes) in order"""
    records, listing, body = b"", b"", b""
    for name, addr, data in pieces:
        data += b"\0" * (-len(data) % 2048)
        listing += struct.pack("<4s3I", name, (HEAD + len(body)) // 512, len(data) // 512, 0)
        records += hashlib.sha256(data).digest() + struct.pack("<4I", addr, len(data) // 512, 0, 0)
        body += data
    sign = COMPONENTS + len(records)
    head = struct.pack("<4s3I", b"BL3X", 0x100, 0x33, len(pieces) << 16 | sign // 4).ljust(COMPONENTS, b"\0")
    head += records + b"\0" * SIGNATURE + listing
    if len(head) > HEAD or HEAD + len(body) > TRUST_COPY:
        sys.exit("pack-loader: the trust image does not fit")
    return (head.ljust(HEAD, b"\0") + body).ljust(TRUST_COPY, b"\0") * TRUST_COPIES


def trust_pieces(image):
    count = struct.unpack_from("<I", image, 12)[0] >> 16
    at = COMPONENTS + 48 * count + SIGNATURE
    pieces = []
    for i in range(count):
        name, first, sectors, _ = struct.unpack_from("<4s3I", image, at + 16 * i)
        record = image[COMPONENTS + 48 * i:COMPONENTS + 48 * (i + 1)]
        data = image[first * 512:(first + sectors) * 512]
        if hashlib.sha256(data).digest() != record[:32]:
            sys.exit(f"pack-loader: piece {i} of the trust image does not match its SHA-256")
        pieces.append((name, struct.unpack_from("<I", record, 32)[0], data))
    return pieces


def check(image):
    if image[:8] == b"LOADER  ":
        size, = struct.unpack_from("<I", image, 20)
        if uboot(image[HEAD:HEAD + size]) != image[:UBOOT_COPY * UBOOT_COPIES]:
            sys.exit("pack-loader: the U-Boot slot is damaged")
        at = image.find(b"U-Boot 20")
        print(f"U-Boot slot: {size} bytes, 4 good copies, {image[at:at + 60].split(bytes(1))[0].decode('ascii', 'replace').strip()}")
    elif image[:4] == b"BL3X":
        pieces = trust_pieces(image)
        if trust(pieces) != image[:TRUST_COPY * TRUST_COPIES]:
            sys.exit("pack-loader: the trust image is damaged")
        print("trust image: 2 good copies,", ", ".join(f"{n.decode()} {len(d)} bytes at {a:#x}" for n, a, d in pieces))
    else:
        sys.exit("pack-loader: neither a U-Boot slot nor a trust image")


def main():
    if len(sys.argv) == 3 and sys.argv[1] == "check":
        check(open(sys.argv[2], "rb").read())
    elif len(sys.argv) == 4 and sys.argv[1] in ("uboot", "trust"):
        data = open(sys.argv[2], "rb").read()
        out = uboot(data) if sys.argv[1] == "uboot" else trust(elf_pieces(data))
        with open(sys.argv[3], "wb") as f:
            f.write(out)
        check(out)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
