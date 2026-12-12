#!/bin/bash
# Runs inside the container as rb, in /work/renpy-build (a copy of renpy/renpy-build's tag): fetches renpy and pygame_sdl2 at the tag, then ./build.py for
# linux aarch64 with Python 3. usage (from the host): tools/renpy-build/build.sh
set -euo pipefail
TAG=${TAG:-8.3.4.24120703}
cd /work/renpy-build
export ROOT=$PWD BASE=$PWD REFS=$PWD
mkdir -p tmp
[ -d renpy/.git ] || git clone --depth 1 -b "$TAG" https://github.com/renpy/renpy renpy
[ -d pygame_sdl2/.git ] || git clone --depth 1 -b "renpy-$TAG" https://github.com/renpy/pygame_sdl2 pygame_sdl2 || git clone --depth 1 https://github.com/renpy/pygame_sdl2 pygame_sdl2
[ -e renpy/pygame_sdl2 ] || ln -s "$PWD/pygame_sdl2" renpy/pygame_sdl2
export VENV=$PWD/tmp/virtualenv.py3
[ -e "$VENV/bin" ] || python3 -m venv "$VENV"
. "$VENV/bin/activate"
pip install -q -r requirements.txt
# renpy-build assumes an x86_64 build machine in two places (host Python's config folder, the host libraries for generating Cython sources):
# on this arm64 machine they are aarch64-linux-gnu (idempotent)
HOSTTRIPLE=$(uname -m)-linux-gnu
sed -i "s/x86_64-linux-gnu/$HOSTTRIPLE/g" tasks/hostpython3.py tasks/librenpy.py
# (1) pygame_sdl2's headers: this tag's tasks call `setup.py install_headers`, which installs nothing for Python 3.9; pygame_sdl2 has its own script for it.
# (2) Live2D's SDK is proprietary and not fetched (tars/README.rst): without it Ren'Py is built without Live2D, as renpy/module/setup.py allows.
python3 - <<'PY'
import re
p = "tasks/pygame_sdl2.py"; s = open(p).read()
if "install_headers.py" not in s:
    s = s.replace('''def install3(c: Context):
''', '''def install3(c: Context):
    c.chdir("{{ pygame_sdl2 }}")
    c.run("{{ hostpython }} install_headers.py {{ install }}")
''')
    open(p, "w").write(s)
p = "tasks/live2d.py"; s = open(p).read()
if "cubism_present" not in s:
    s = s.replace('''def annotate(c: Context):
''', '''def annotate(c: Context):
    if not c.path("{{ tars }}/CubismSdkForNative-4-r.6.2.zip").exists():  # cubism_present
        return
''')
    open(p, "w").write(s)
PY
git -C renpy checkout -q -- module/Setup 2>/dev/null || git -C renpy checkout -q -- renpy/module/Setup
sed -i '/renpy.gl2.live2dmodel/d' renpy/module/Setup
# (3) the Steamworks SDK is not used either: its Python rule is allowed to be unused
sed -i 's/^    # used_rules.add("steamapi")/    used_rules.add("steamapi")/' tasks/pythonlib.py
# (4) SDL2 is linked into librenpython.so and renpy-build builds it without KMS/DRM, the only video driver the R36S's console has
# (the unit, 2026-12-12: "kmsdrm not available"): turn it on, with the DRM and GBM headers in the build root (SDL loads the libraries
# at run time, from the image's Mesa). A build made before this is brought up to date: SDL and everything that links it run again.
sed -i '/--disable-video-kmsdrm/d' tasks/sdl2.py
# the build root's libdrm (Ubuntu 16.04) predates two constants SDL's KMS/DRM mouse code uses; they are the kernel's own values
grep -q DRM_CAP_CURSOR_WIDTH tasks/sdl2.py || sed -i 's|^    c.env("ac_cv_header_libunwind_h", "no")|&\n    c.env("CFLAGS", "{{ CFLAGS }} -DDRM_CAP_CURSOR_WIDTH=0x8 -DDRM_CAP_CURSOR_HEIGHT=0x9")|' tasks/sdl2.py
grep -q "'libdrm-dev'" tasks/sysroot.py || sed -i "0,/'libgles1-mesa-dev',/s//'libgles1-mesa-dev',\n    'libdrm-dev',\n    'libgbm-dev',/" tasks/sysroot.py
SR=tmp/sysroot.linux-aarch64
if [ -d "$SR/usr" ] && [ ! -e "$SR/usr/include/gbm.h" ]; then
  sudo cp /etc/resolv.conf "$SR/etc/resolv.conf"
  sudo mount --bind /proc "$SR/proc" 2>/dev/null || true
  sudo chroot "$SR" apt-get install -y --no-install-recommends libdrm-dev libgbm-dev
  sudo umount "$SR/proc" 2>/dev/null || true
  rm -f tmp/complete/build-sdl2.linux-aarch64 tmp/complete/build-renpython.linux-aarch64-py3 tmp/complete/link_linux-renpython.linux-aarch64-py3
fi
./build.py --platforms linux --archs aarch64 --pythons 3 2>&1
