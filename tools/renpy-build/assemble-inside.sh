#!/bin/bash
# Runs in the build container (assemble.sh): /src is the finished renpy tree (read only), /out the output folder.
set -euo pipefail
D=/out/renpy-8.3.4-aarch64
python3 - "$D" <<'PY'
import shutil, os, sys
d = sys.argv[1]
if os.path.isdir(d):
    shutil.rmtree(d)
os.makedirs(d + "/lib")
shutil.copytree("/src/renpy", d + "/renpy", ignore=shutil.ignore_patterns("*.pyx", "*.pxd", "__pycache__", "*.pyc"))
shutil.copytree("/src/lib/py3-linux-aarch64", d + "/lib/py3-linux-aarch64")
shutil.copytree("/src/lib/python3.9", d + "/lib/python3.9")
sh = "/src/renpy.sh" if os.path.exists("/src/renpy.sh") else "/src/renpy3.sh"
shutil.copy(sh, d + "/startRENPY")
shutil.copy("/src/renpy.py", d + "/startRENPY.py")
PY
cd "$D"
patchelf --remove-needed libGL.so.1 lib/py3-linux-aarch64/librenpython.so
# the launcher finds <name>.py beside lib/ from its own name: startRENPY runs startRENPY.py (PortMaster's folder has the same pair)
cp lib/py3-linux-aarch64/renpy lib/py3-linux-aarch64/startRENPY
chmod 755 startRENPY lib/py3-linux-aarch64/*
strip --strip-unneeded lib/py3-linux-aarch64/librenpython.so 2>/dev/null || true
# the version Ren'Py would read from its git checkout (the build tree has none, so it said "8.4.0.0+unofficial"): the tag this is built from
cat > renpy/vc_version.py <<'VC'
official = False
nightly = False
version_name = "Pockette build"
version = "8.3.4.24120703"
VC
export RENPY_PLATFORM=linux-aarch64
# compile the engine now: the image is read only, and a first start would compile it (slowly) into nowhere
lib/py3-linux-aarch64/python -m compileall -q -j 4 renpy >/dev/null
lib/py3-linux-aarch64/python -c 'import sys; print("python", sys.version.split()[0])'
du -sh "$D"
