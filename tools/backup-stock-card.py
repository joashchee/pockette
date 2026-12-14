#!/usr/bin/env python3
"""Back up an R36S stock card without its games, to study it and to rebuild it if the card is lost.

What it keeps (all in OUT, never committed: units/ is ignored by git):
  BOOT/                every file of the FAT boot partition
  EASYROMS/            every file of the ROMs partition except games and their scraped artwork:
                       themes, tools, ports, bios, BGM, gamelists, configs, saves, cheats and the like
  easyroms-files.tsv   every file on EASYROMS, games included (size, mtime, path, kept or why not)
  easyroms-git-folders.tar  the .git folders of the themes that are git checkouts
  layout.txt           the card's partition table as macOS sees it
  SHA256SUMS           of every file copied
  head-image.sh        the command (needs sudo) that images the card from sector 0 to the end of the
                       Linux root partition: MBR, boot loader, BOOT and the root file system, without EASYROMS

Re-running copies only what changed. usage: tools/backup-stock-card.py OUT [--boot DIR] [--roms DIR]
"""
import argparse, hashlib, os, re, shutil, subprocess, sys, tarfile, time

SKIP_NAMES = {".Spotlight-V100", ".fseventsd", ".Trashes", ".DS_Store"}
# top-level EASYROMS folders that hold no games: kept whole
KEEP_TOP = {"bios", "themes", "tools", "ports", "bgm", "bgmusic", "launchimages", "backup", ".update"}
# folders an emulator keeps its own files in (configs, saves, cheats): kept whole
KEEP_DIRS = {"ppsspp"}
# DraStic's screen backgrounds (pictures, not games)
KEEP_PREFIX = ("nds/bg/", "nds/optional/")
# scraped artwork and videos of the games
MEDIA_DIRS = {"images", "image", "downloaded_images", "downloaded_videos", "videos", "media", "wheel", "boxart",
              "cartart", "snap", "snaps", "marquees", "screenshots", "titles", "thumbnails", "manuals"}
# in a system folder, files that are not games: lists, configs, saves, states, high scores, NVRAM
KEEP_EXT = re.compile(r"^(xml|old|cfg|ini|txt|md|json|conf|sh|keep|dat|srm|sav|sra|eep|fla|mpk|mcr|mcd|dsv|nv|hi|fs|"
                      r"ldci|rtc|state\d*|st\d|ss\d|auto)$", re.I)


def walk(root):
    for d, dirs, files in os.walk(root):
        dirs[:] = sorted(x for x in dirs if x not in SKIP_NAMES)
        for f in sorted(files):
            if f in SKIP_NAMES or f.startswith("._"):
                continue
            p = os.path.join(d, f)
            yield os.path.relpath(p, root), p


def verdict(rel):
    """'keep' or why the file is left out."""
    parts = rel.split(os.sep)
    if len(parts) == 1 or parts[0].lower() in KEEP_TOP:
        return "keep"
    low = [x.lower() for x in parts[:-1]]
    if any(x in KEEP_DIRS for x in low) or rel.startswith(KEEP_PREFIX):
        return "keep"
    if any(x in MEDIA_DIRS for x in low):
        return "artwork"
    ext = parts[-1].rsplit(".", 1)[1] if "." in parts[-1] else ""
    if ext and KEEP_EXT.match(ext):
        return "keep"
    return "game"


def copy(src, dst):
    st = os.stat(src)
    try:
        d = os.stat(dst)
        if d.st_size == st.st_size and int(d.st_mtime) == int(st.st_mtime):
            return False
    except FileNotFoundError:
        pass
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    shutil.copy2(src, dst)
    return True


def sha256(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def layout(boot):
    """The card's partitions from the IO registry (no root needed)."""
    dev = subprocess.run(["df", boot], capture_output=True, text=True).stdout.split("\n")[1].split()[0]
    disk = re.sub(r"s\d+$", "", os.path.basename(dev))
    out = subprocess.run(["ioreg", "-c", "IOMedia", "-r", "-l", "-w0"], capture_output=True, text=True).stdout
    rows, cur = [], {}
    for line in out.splitlines():
        m = re.search(r'"(BSD Name|Base|Size|Content)" = (.*)$', line)
        if not m:
            continue
        k, v = m.group(1), m.group(2).strip('"')
        if k == "Content" and cur:
            rows.append(cur); cur = {}
        cur[k] = v
    rows.append(cur)
    rows = [r for r in rows if re.fullmatch(disk + r"(s\d+)?", r.get("BSD Name", ""))]
    return disk, rows


def main():
    a = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    a.add_argument("out")
    a.add_argument("--boot", default="/Volumes/BOOT")
    a.add_argument("--roms", default="/Volumes/EASYROMS")
    o = a.parse_args()
    for d in (o.boot, o.roms):
        if not os.path.isdir(d):
            sys.exit(f"{d} is not mounted: put the stock card in (nothing copied)")
    out = os.path.abspath(o.out)
    os.makedirs(out, exist_ok=True)
    copied, sums = 0, []

    for rel, p in walk(o.boot):
        copied += copy(p, os.path.join(out, "BOOT", rel))
        sums.append(os.path.join("BOOT", rel))

    kept = left = kept_b = left_b = 0
    gits = []  # files inside a theme's .git folder go in a tar: git metadata is not written loose
    with open(os.path.join(out, "easyroms-files.tsv"), "w") as tsv:
        tsv.write("size\tmtime\tverdict\tpath\n")
        for rel, p in walk(o.roms):
            st = os.stat(p)
            v = verdict(rel)
            tsv.write(f"{st.st_size}\t{time.strftime('%Y-%m-%d %H:%M:%S', time.gmtime(st.st_mtime))}\t{v}\t{rel}\n")
            if v == "keep" and ".git" in rel.split(os.sep):
                gits.append(rel); kept += 1; kept_b += st.st_size
            elif v == "keep":
                copied += copy(p, os.path.join(out, "EASYROMS", rel))
                sums.append(os.path.join("EASYROMS", rel)); kept += 1; kept_b += st.st_size
            else:
                left += 1; left_b += st.st_size
            if (kept + left) % 2000 == 0:
                print(f"  {kept + left} files read, {kept} kept", flush=True)

    if gits:
        with tarfile.open(os.path.join(out, "easyroms-git-folders.tar"), "w") as t:
            for rel in gits:
                t.add(os.path.join(o.roms, rel), arcname=rel, recursive=False)
        sums.append("easyroms-git-folders.tar")

    # empty folders matter to the menu (one per system): keep them
    for d, dirs, _ in os.walk(o.roms):
        dirs[:] = [x for x in dirs if x not in SKIP_NAMES]
        rel = os.path.relpath(d, o.roms)
        if rel == "." or ".git" in rel.split(os.sep) or verdict(os.path.join(rel, "x.xml")) != "keep":
            continue
        os.makedirs(os.path.join(out, "EASYROMS", rel), exist_ok=True)

    disk, rows = layout(o.boot)
    with open(os.path.join(out, "layout.txt"), "w") as f:
        f.write(f"read {time.strftime('%Y-%m-%d')} from the IO registry; offsets and sizes in bytes\n")
        for r in rows:
            f.write(f"{r.get('BSD Name',''):10} base {r.get('Base','-'):>14} size {r.get('Size',''):>14}  {r.get('Content','')}\n")
    parts = {r["BSD Name"]: r for r in rows if "Base" in r}
    last = max(parts.values(), key=lambda r: int(r["Base"]))
    end = int(last["Base"])  # the head image stops where EASYROMS (the last partition) starts
    mib = -(-end // (1 << 20))  # whole MiB read, cut to the exact byte by head -c
    with open(os.path.join(out, "head-image.sh"), "w") as f:
        f.write("#!/bin/sh\n# Images the card from sector 0 up to EASYROMS: MBR, boot loader, BOOT and the Linux root.\n"
                f"# Run it yourself in Terminal (it needs sudo). The card was /dev/{disk} when this was written: check first.\n"
                "set -eu\ncd \"$(dirname \"$0\")\"\n"
                f"DISK=${{1:-{disk}}}\n"
                f"sudo dd if=/dev/r$DISK bs=1m count={mib} status=progress | head -c {end} | zstd -T0 -10 -o head.img.zst\n"
                f"zstd -dc head.img.zst | shasum -a 256 > head.img.sha256\n"
                f"echo \"head.img: {end} bytes, $(cut -c1-16 head.img.sha256)...\"\n")
    os.chmod(os.path.join(out, "head-image.sh"), 0o755)

    with open(os.path.join(out, "SHA256SUMS"), "w") as f:
        for i, rel in enumerate(sums):
            f.write(f"{sha256(os.path.join(out, rel))}  {rel}\n")
    print(f"BOOT and EASYROMS: {copied} files copied this run")
    print(f"EASYROMS: kept {kept} files ({kept_b / 1e6:.0f} MB), left out {left} ({left_b / 1e9:.1f} GB) -> easyroms-files.tsv")
    print(f"layout: /dev/{disk}, head image {end} bytes -> run {out}/head-image.sh in Terminal")


if __name__ == "__main__":
    main()
