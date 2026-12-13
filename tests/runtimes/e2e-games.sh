#!/bin/sh
# Runs INSIDE a Debian 12 arm64 container (tests/test_runtime_games.sh starts it; /g is tools/runtimes/games, read only).
# Each benchmark game (docs/RUNTIMES.md, "The benchmark games") runs on a real engine under a virtual X display with Mesa's software GL, finishes by
# itself (POCKETTE_BENCH_SECONDS=1, four phases) and must write a whole "pockette runtime bench 1" log. Engines: Ren'Py as Pockette builds it
# from source; the PortMaster files (pinned, hash-checked) for Godot (FRT), Solarus and Pyxel; Debian's LÖVE 11.4 and DOSBox 0.74 stand in for
# Pockette's LÖVE 11.5 and mididos (a Debian container cannot run mididos) (LÖVE 12 needs SDL3, which Debian 12 lacks). Prints "GAME <name> PASS|FAIL ...".
set -u
apt-get update -qq >/dev/null 2>&1
apt-get install -y -qq --no-install-recommends ca-certificates curl squashfs-tools xvfb xauth python3 libsdl2-2.0-0 libsdl2-image-2.0-0 libsdl2-ttf-2.0-0 \
  libopenal1 libphysfs1 zlib1g libvorbisfile3 libmodplug1 libfreetype6 libasound2 libegl1 libgles2 libgl1-mesa-dri libglx-mesa0 libgl1 love dosbox >/dev/null 2>&1 \
  || { echo "GAME setup FAIL apt"; exit 1; }
PM=https://raw.githubusercontent.com/PortsMaster/PortMaster-New/16a1a4b7d3712ec59558d3281c0108abf370c24b/runtimes
mkdir -p /rt /w && cd /rt || exit 1
fetch() {   # fetch FILE SHA256 DIR: the pinned squashfs, checked and unpacked
  [ -f "/cache/$1" ] || curl -fsSL -o "/cache/$1" "$PM/$1" || { echo "GAME fetch FAIL $1"; return 1; }
  echo "$2  /cache/$1" | sha256sum -c - >/dev/null || { echo "GAME hash FAIL $1"; return 1; }
  unsquashfs -no-xattrs -q -f -d "$3" "/cache/$1" >/dev/null
}
fetch frt_3.6.aarch64.squashfs 0907fdda3d78bad97b69ad9fe5084d016a8525a778bd382dd9a9db0f873e493e /rt/godot
fetch solarus-1.6.5.aarch64.squashfs 922069905930002a2d4fbfba4013f1ac7d8e0f8d25ba304e84be4ea341d36ea9 /rt/solarus
fetch pyxel_2.2.8_python_3.11_aarch64.squashfs 9d17666211dbfcc73338f0d89e7cdcadda01eaabbd7c06af91df261f50d91210 /rt/pyxel
export SDL_AUDIODRIVER=dummy POCKETTE_BENCH_SECONDS=1
X="xvfb-run -a -s -screen\ 0\ 640x480x24"
check() {   # check NAME LOGFILE OUTFILE
  if [ -s "$2" ] && grep -q '^# pockette runtime bench 1' "$2" && [ "$(grep -c '^phase objects=' "$2")" -ge 4 ] && grep -q '^ended: done' "$2" && [ "$(tail -n 1 "$2")" = end ]; then
    echo "GAME $1 PASS $(grep '^runtime:' "$2" | head -n 1) | $(grep '^phase objects=0 ' "$2" | cut -d' ' -f2-5)"
    sed 's/^/  /' "$2" > "/out/bench-$1.txt" 2>/dev/null
  else echo "GAME $1 FAIL"; [ -f "$2" ] && sed 's/^/  log: /' "$2" | head -n 20; tail -n 15 "$3" | sed 's/^/  out: /'; fi
}
cp -R /g /w/g
# LÖVE (Debian's 11.4 for the 11.5 game; LÖVE 12 is not tested here)
POCKETTE_BENCH_OUT=/w/love.txt timeout 120 xvfb-run -a -s "-screen 0 640x480x24" love "/w/g/Love 11.5/Pockette_Bench" > /w/love.out 2>&1
check love115 /w/love.txt /w/love.out
# Pyxel: the wheel on Debian's Python 3.11
POCKETTE_BENCH_OUT=/w/pyxel.txt PYTHONPATH=/rt/pyxel/lib/python3.11/site-packages timeout 120 xvfb-run -a -s "-screen 0 640x480x24" sh -c 'cd /w/g/Pyxel/Pockette_Bench && python3 -s main.py' > /w/pyxel.out 2>&1
check pyxel /w/pyxel.txt /w/pyxel.out
# Ren'Py: the image's own build from source (build-out/renpy-runtime, tools/renpy-build), a writable copy so it can compile
[ -x /built-renpy/startRENPY ] && cp -a /built-renpy /rt/renpy || echo "GAME renpy-build FAIL no build-out/renpy-runtime (tools/renpy-build)"
POCKETTE_BENCH_OUT=/w/renpy.txt timeout 240 xvfb-run -a -s "-screen 0 640x480x24" /rt/renpy/startRENPY /w/g/Renpy/Pockette_Bench > /w/renpy.out 2>&1
check renpy /w/renpy.txt /w/renpy.out
# Godot (FRT 3.6), GLES2 on Mesa
POCKETTE_BENCH_OUT=/w/godot.txt timeout 120 xvfb-run -a -s "-screen 0 640x480x24" /rt/godot/frt_3.6 --video-driver GLES2 --main-pack /w/g/Godot/Pockette_Bench.pck > /w/godot.out 2>&1
check godot /w/godot.txt /w/godot.out
# Solarus (PortMaster's 1.6.5 here; the image builds its own with a newer LuaJIT)
POCKETTE_BENCH_OUT=/w/solarus.txt LD_LIBRARY_PATH=/rt/solarus timeout 120 xvfb-run -a -s "-screen 0 640x480x24" /rt/solarus/solarus-1.6.5 /w/g/Solarus/Pockette_Bench > /w/solarus.out 2>&1
if grep -q 'bad light userdata pointer' /w/solarus.out; then echo "GAME solarus SKIP PortMaster's LuaJIT on a 48-bit address space (bad light userdata pointer); the image's Solarus has its own LuaJIT"
else check solarus /w/solarus.txt /w/solarus.out; fi
# DOS: Debian's DOSBox 0.74 runs PBENCH.COM; BENCH.TXT is written in the program's folder
cp -R /w/g/DOS/Pockette_Bench /w/dos
printf '[sdl]\nfullscreen=false\n[cpu]\ncycles=8000\n[autoexec]\nmount c /w/dos\nc:\nPBENCH.COM\nexit\n' > /w/dos.conf
timeout 120 xvfb-run -a -s "-screen 0 640x480x24" dosbox -conf /w/dos.conf > /w/dos.out 2>&1
f=$(ls /w/dos/BENCH.TXT /w/dos/bench.txt 2>/dev/null | head -n 1)
if [ -n "$f" ] && tr -d '\r' < "$f" > /w/dos.txt && grep -q '^ended: done' /w/dos.txt && [ "$(grep -c '^phase objects=' /w/dos.txt)" -eq 4 ] && grep -q '^cpu_loops_1s: [1-9]' /w/dos.txt; then
  echo "GAME dos PASS $(grep '^phase objects=0 ' /w/dos.txt)"; sed 's/^/  /' /w/dos.txt > /out/bench-dos.txt
else echo "GAME dos FAIL"; [ -n "$f" ] && sed 's/^/  log: /' "$f"; tail -n 10 /w/dos.out | sed 's/^/  out: /'; fi
