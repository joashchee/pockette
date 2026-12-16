#!/usr/bin/env python3
"""tools/catalog.py OUT_DIR URL_PREFIX FILE.deb...: writes OUT_DIR/index.json for pockette-pkg (docs/PACKAGES-OTA.md).
The catalog's name for a package is its Package without r36s-, the name pockette-apps installs it as."""
import hashlib
import io
import json
import re
import sys
import tarfile
from pathlib import Path


def control(deb):
    data = deb.read_bytes()
    if data[:8] != b"!<arch>\n":
        sys.exit(f"{deb.name}: not a Debian package")
    at, members = 8, {}
    while at + 60 <= len(data):
        name, size = data[at:at + 16].decode().strip().rstrip("/"), int(data[at + 48:at + 58])
        members[name] = data[at + 60:at + 60 + size]
        at += 60 + size + (size & 1)
    body = next((v for k, v in members.items() if k.startswith("control.tar")), None)
    if body is None:
        sys.exit(f"{deb.name}: no control member")
    with tarfile.open(fileobj=io.BytesIO(body)) as t:
        text = next(t.extractfile(m) for m in t.getmembers() if m.name.lstrip("./") == "control").read().decode()
    return dict(line.split(": ", 1) for line in text.splitlines() if ": " in line and line[0] != " ")


def main(argv):
    if len(argv) < 3:
        sys.exit(__doc__)
    out, prefix, entries = Path(argv[0]), argv[1].rstrip("/"), {}
    for f in map(Path, argv[2:]):
        c = control(f)
        name = c.get("Package", "").removeprefix("r36s-")
        if not re.fullmatch(r"[a-z0-9][a-z0-9+.-]{0,63}", name) or c.get("Architecture") not in ("arm64", "all") or not c.get("Version"):
            sys.exit(f"{f.name}: needs a Package, a Version and Architecture arm64 or all")
        if name in entries:
            sys.exit(f"two files are {name}")
        data = f.read_bytes()
        entries[name] = {"name": name, "package": c["Package"], "version": c["Version"], "size": len(data),
                         "sha256": hashlib.sha256(data).hexdigest(), "url": f"{prefix}/{f.name}", "description": c.get("Description", "")}
    out.mkdir(parents=True, exist_ok=True)
    (out / "index.json").write_text(json.dumps({"format": 1, "packages": [entries[n] for n in sorted(entries)]}, indent=1) + "\n")
    print(f"catalog: {len(entries)} package(s) in {out}/index.json")


if __name__ == "__main__":
    main(sys.argv[1:])
