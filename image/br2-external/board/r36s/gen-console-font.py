#!/usr/bin/env python3
"""gen-console-font.py ansiapps_cp437.lua OUT.psf - the console's font: ANSIapps Mono 10x20 as a PSF2 font (docs/UI.md), so the shell
tools draw 64x24 cells on the 640x480 panel. 256 glyphs, code page 437, with their Unicode table; MIT, as the font is."""
import re
import struct
import sys

W, H = 10, 20
# characters the scripts print that code page 437 lacks: shown as the nearest one it has
ALIKE = {"-": "‐‒–—−", "'": "‘’", '"': "“”"}


def table(lua, name):
    m = re.search(name + r"\s*=\s*\{(.*?)\}", lua, re.S)
    if not m:
        sys.exit(f"no {name} table in the font file")
    return m.group(1)


def build(lua):
    glyphs = re.findall(r'"([0-9a-fA-F]+)"', table(lua, "glyphs10"))
    codes = [int(x, 0) for x in re.findall(r"0x[0-9a-fA-F]+|\d+", table(lua, "unicode"))]
    if len(glyphs) != 256 or len(codes) != 256:
        sys.exit(f"expected 256 glyphs and code points, found {len(glyphs)} and {len(codes)}")
    stride = (W + 7) // 8
    out = bytearray(struct.pack("<8I", 0x864AB572, 0, 32, 1, 256, stride * H, H, W))
    for g in glyphs:
        if len(g) != 3 * H:
            sys.exit("a glyph is not 10x20")
        for y in range(H):
            row = int(g[3 * y:3 * y + 3], 16)                     # bit 9 is the leftmost pixel
            out += (row << (8 * stride - W)).to_bytes(stride, "big")
    for i, cp in enumerate(codes):
        chars = chr(cp) if i else "\0"
        chars += ALIKE.get(chars, "")
        out += chars.encode("utf-8") + b"\xff"
    return bytes(out)


if __name__ == "__main__":
    with open(sys.argv[1], encoding="utf-8") as f:
        data = build(f.read())
    with open(sys.argv[2], "wb") as f:
        f.write(data)
