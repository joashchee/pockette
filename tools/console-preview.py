#!/usr/bin/env python3
"""console-preview.py [--font ansiapps_cp437.lua] [--cols 64 --rows 24] [--check] [--text OUT.txt] IN.ansi OUT.png

Draws what a shell script printed for the Linux console as the R36S shows it: 64x24 cells of ANSIapps Mono 10x20 (the console's font, made by
gen-console-font.py from the same file), the console's 16 colours (as the script sets them with ESC ] P, else the kernel's defaults), on a
640x480 picture. It reads the sequences Pockette's console screens use: cursor moves (H, C), clears (2J, K), the scroll region (r: a new
line on its last row scrolls only the region, as the console does), colours (SGR 0, 1, 7, 30-37, 39, 40-47, 49, 90-97), the palette
(ESC ] P, ESC ] R); others are skipped. --text writes the screen's characters too, a line a row, for tests. Like the console, a character not in the font's table is drawn as
a blank: with --check each one is listed, and so is anything drawn outside the screen, and the exit status is 1, so a test can keep the
screens to code page 437 and to 64x24. For previews and tests
only: it says nothing about timing or the panel itself. Standard library only."""
import re
import struct
import sys
import zlib

W, H = 10, 20
ALIKE = {"‐": "-", "‒": "-", "–": "-", "—": "-", "−": "-", "‘": "'", "’": "'", "“": '"', "”": '"'}
VGA = ["000000", "aa0000", "00aa00", "aa5500", "0000aa", "aa00aa", "00aaaa", "aaaaaa",
       "555555", "ff5555", "55ff55", "ffff55", "5555ff", "ff55ff", "55ffff", "ffffff"]


def load_font(path):
    lua = open(path, encoding="utf-8").read()

    def table(name):
        return re.search(name + r"\s*=\s*\{(.*?)\}", lua, re.S).group(1)
    glyphs = re.findall(r'"([0-9a-fA-F]+)"', table("glyphs10"))
    codes = [int(x, 0) for x in re.findall(r"0x[0-9a-fA-F]+|\d+", table("unicode"))]
    rows = [[int(g[3 * y:3 * y + 3], 16) for y in range(H)] for g in glyphs]
    return {cp: rows[i] for i, cp in enumerate(codes) if i}, rows[0]


def run(text, cols, rows):
    pal = [bytes.fromhex(c) for c in VGA]
    grid = [[(" ", 7, 0) for _ in range(cols)] for _ in range(rows)]
    y = x = 0
    fg, bg, bold, rev = 7, 0, False, False
    top, bottom = 0, rows - 1
    outside = []
    i = 0
    while i < len(text):
        ch = text[i]
        if ch == "\033":
            if text.startswith("]P", i + 1):
                n, rgb = int(text[i + 3], 16), text[i + 4:i + 10]
                pal[n] = bytes.fromhex(rgb)
                i += 10
                continue
            if text.startswith("]R", i + 1):
                pal = [bytes.fromhex(c) for c in VGA]
                i += 3
                continue
            if text.startswith("7", i + 1) or text.startswith("8", i + 1):
                i += 2
                continue
            m = re.match(r"\[([?0-9;]*)([A-Za-z])", text[i + 1:])
            if not m:
                i += 1
                continue
            args, op = m.group(1), m.group(2)
            nums = [int(a) if a.isdigit() else 0 for a in args.lstrip("?").split(";")] if args else []
            if op == "H":
                y = (nums[0] if nums and nums[0] else 1) - 1
                x = (nums[1] if len(nums) > 1 and nums[1] else 1) - 1
            elif op == "r":
                top = (nums[0] if nums and nums[0] else 1) - 1
                bottom = (nums[1] if len(nums) > 1 and nums[1] else rows) - 1
                y = x = 0
            elif op == "C":
                x += nums[0] if nums and nums[0] else 1
            elif op == "J" and nums[:1] == [2]:
                grid = [[(" ", 7, 0) for _ in range(cols)] for _ in range(rows)]
            elif op == "K" and 0 <= y < rows:
                for c in range(max(x, 0), cols):
                    grid[y][c] = (" ", fg, bg)
            elif op == "m":
                for a in nums or [0]:
                    if a == 0:
                        fg, bg, bold, rev = 7, 0, False, False
                    elif a == 1:
                        bold = True
                    elif a == 7:
                        rev = True
                    elif 30 <= a <= 37:
                        fg = a - 30
                    elif 90 <= a <= 97:
                        fg = a - 90 + 8
                    elif 40 <= a <= 47:
                        bg = a - 40
                    elif a == 39:
                        fg = 7
                    elif a == 49:
                        bg = 0
            i += 1 + m.end()
            continue
        if ch == "\n":
            x = 0
            if y == bottom:   # the region scrolls; the rest of the screen stays
                del grid[top]
                grid.insert(bottom, [(" ", 7, 0) for _ in range(cols)])
            else:
                y += 1
        elif ch == "\r":
            x = 0
        else:
            f = fg + 8 if bold and fg < 8 else fg
            f, b = (bg, f) if rev else (f, bg)
            if 0 <= y < rows and 0 <= x < cols:
                grid[y][x] = (ch, f, b)
            elif ch != " " or y >= rows:
                outside.append((y + 1, x + 1, ch))
            x += 1
        i += 1
    return grid, pal, outside


def png(path, pixels, w, h):
    raw = b"".join(b"\0" + bytes(pixels[y * w * 3:(y + 1) * w * 3]) for y in range(h))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def main(argv):
    font = "image/br2-external/package/pockette-theme/theme/font/ansiapps-mono/ansiapps_cp437.lua"
    cols, rows, check, files, text_out = 64, 24, False, [], None
    it = iter(argv)
    for a in it:
        if a == "--font":
            font = next(it)
        elif a == "--cols":
            cols = int(next(it))
        elif a == "--rows":
            rows = int(next(it))
        elif a == "--check":
            check = True
        elif a == "--text":
            text_out = next(it)
        else:
            files.append(a)
    if len(files) != 2:
        sys.exit(__doc__.split("\n")[0])
    glyphs, blank = load_font(font)
    grid, pal, outside = run(open(files[0], encoding="utf-8").read(), cols, rows)
    w, h = cols * W, rows * H
    pixels = bytearray(w * h * 3)
    missing = set()
    for cy in range(rows):
        for cx in range(cols):
            ch, f, b = grid[cy][cx]
            g = glyphs.get(ord(ALIKE.get(ch, ch)))
            if g is None:
                if ch != " ":
                    missing.add(ch)
                g = blank
            fc, bc = pal[f], pal[b]
            for py in range(H):
                bits = g[py]
                base = ((cy * H + py) * w + cx * W) * 3
                for px in range(W):
                    pixels[base + px * 3:base + px * 3 + 3] = fc if bits >> (W - 1 - px) & 1 else bc
    png(files[1], pixels, w, h)
    if text_out:
        with open(text_out, "w", encoding="utf-8") as f:
            f.write("\n".join("".join(c[0] for c in row) for row in grid) + "\n")
    bad = 0
    if check and missing:
        print("not in the console's font: " + " ".join(f"{c} U+{ord(c):04X}" for c in sorted(missing)))
        bad = 1
    if check and outside:
        print(f"drawn outside the {cols}x{rows} screen: " + " ".join(f"row {r} col {c} {ch!r}" for r, c, ch in outside[:8]))
        bad = 1
    return bad


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
