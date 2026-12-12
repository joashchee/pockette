#!/usr/bin/env python3
"""Compare a trimmed kernel build with the full one (image/build.sh --config stage2, and again with --full-kernel).

Fails when the trimmed kernel loses a built-in driver that claims a node of the device tree, or a module in modules.allow.
It compares what was built, not what runs: only a boot on a unit shows that.
usage: tools/check-kernel-trim.py [build-out] [stage2|dos]
"""
import re, sys
from pathlib import Path

out = Path(sys.argv[1] if len(sys.argv) > 1 else "build-out")
cfg = sys.argv[2] if len(sys.argv) > 2 else "stage2"
allow = Path(__file__).resolve().parent.parent / "image/br2-external/board/r36s/modules.allow"

# device tree names that may lose their driver, each with why
UNUSED = {"jedec,spi-nor": "flash under rockchip,sfc, which our device tree leaves disabled"}


def read(name):
    return (out / name).read_bytes()

def norm(n):
    return n.rsplit("/", 1)[-1].removesuffix(".ko").replace("-", "_")

def drivers(suffix, names):
    """the device tree names a built-in driver's match table holds (a NUL-padded string in the Image)"""
    image = read(f"Image-{suffix}")
    return {c for c in names if b"\0" + c.encode() + b"\0" in image}


dtb = read(f"rk3326-r36s-{cfg}.dtb")
nodes = {s.decode() for s in re.findall(rb"[a-z0-9-]+,[A-Za-z0-9,._+-]+", dtb)}
full, trim = drivers(cfg + "-full", nodes), drivers(cfg, nodes)
if not full:
    sys.exit("FAIL no device tree name was found in the full Image: the check cannot tell anything")
bad = [f"no built-in driver for {c}" for c in sorted(full - trim - set(UNUSED))]

mods = {k: {norm(l) for l in read(f"kernel-{k}.modules").decode().split()} for k in (cfg + "-full", cfg)}
for line in allow.read_text().splitlines():
    name = line.split("#")[0].strip()
    if name and norm(name) in mods[cfg + "-full"] and norm(name) not in mods[cfg]:
        bad.append(f"module {name} (modules.allow) is gone")

for k in (cfg + "-full", cfg):
    text = read(f"kernel-{k}.config").decode()
    print(f"{k}: Image {len(read('Image-' + k)) / 1e6:.1f} MB, {text.count('=y' + chr(10))} built in, {len(mods[k])} modules, "
          f"{len(drivers(k, nodes))} device tree names with a built-in driver")
print("\n".join("FAIL " + b for b in bad) or "PASS: nothing the device tree or modules.allow uses was lost")
sys.exit(1 if bad else 0)
