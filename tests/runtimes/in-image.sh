#!/bin/sh
# Runs INSIDE the build container as root (tests/test_runtimes_image.sh starts it), against the graphics image's built root (/t, a copy of
# output/target): every runtime's programs and libraries resolve their libraries there, each engine says its version, Pyxel imports on the
# image's Python, the benchmark games and AGS's auto-test game are in, busybox's date gives nanoseconds, and Ren'Py compiles the benchmark
# game's script (no display: SDL's dummy driver). Prints "IMG <name> PASS|FAIL ...".
T=/t
ch() { chroot "$T" /usr/bin/env -i PATH=/usr/bin:/bin:/usr/sbin:/sbin HOME=/tmp SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$@"; }
mkdir -p "$T/tmp" "$T/proc" "$T/dev"; mount -t proc proc "$T/proc" 2>/dev/null; mount --bind /dev "$T/dev" 2>/dev/null
# libraries: the loader lists each ELF's needs; any "not found" fails
for f in $(cd "$T" && find usr/lib/love-11.5 usr/lib/love-12.0 usr/lib/pockette-runtimes usr/bin/solarus-run usr/bin/dosbox usr/lib/libsolarus* usr/lib/libSDL3* usr/lib/libluajit* -type f 2>/dev/null); do
  case $(head -c 4 "$T/$f" | od -An -c | tr -d ' ') in *ELF*) ;; *) continue;; esac
  out=$(ch /lib/ld-linux-aarch64.so.1 --list "/$f" 2>&1); case $out in *"not found"*|*"error while loading"*) echo "IMG libs FAIL /$f: $(echo "$out" | grep -e "not found" -e "error while" | head -n 3 | tr "\n" " ")"; bad=1;; esac
done
[ -z "${bad:-}" ] && echo "IMG libs PASS every runtime ELF resolves its libraries in the image"
v=$(ch /usr/lib/love-11.5/bin/love --version 2>&1); case $v in "LOVE 11.5"*) echo "IMG love115 PASS $v";; *) echo "IMG love115 FAIL $v";; esac
v=$(ch /usr/lib/love-12.0/bin/love --version 2>&1); case $v in "LOVE 12"*) echo "IMG love120 PASS $v";; *) echo "IMG love120 FAIL $v";; esac
v=$(ch /usr/bin/solarus-run -help 2>&1 | head -n 3 | tr '\n' ' '); case $v in *[Uu]sage*|*solarus*) echo "IMG solarus PASS $v";; *) echo "IMG solarus FAIL $v";; esac
v=$(ch /usr/lib/pockette-runtimes/ags/ags --version 2>&1 | grep -m1 -i 'version'); case $v in *"3.6.3.17"*) echo "IMG ags PASS $v";; *) echo "IMG ags FAIL $v";; esac
v=$(ch /usr/lib/pockette-runtimes/godot/frt_3.6 --version 2>&1 | tail -n 1); case $v in *frt*|*3.6*) echo "IMG godot PASS $v";; *) echo "IMG godot FAIL $v";; esac
v=$(ch /usr/bin/pockette-run-pyxel --version 2>&1 | tail -n 1); case $v in "pyxel 2.2.8") echo "IMG pyxel PASS $v on $(ch python3 --version 2>&1)";; *) echo "IMG pyxel FAIL $v";; esac
v=$(ch /usr/bin/dosbox --version 2>&1 | head -n 1); case $v in *[0-9].[0-9]*) echo "IMG dos PASS $v";; *) echo "IMG dos FAIL $v";; esac
rm -rf "$T/tmp/rp"; cp -R "$T/usr/share/pockette/games/Renpy/Pockette_Bench" "$T/tmp/rp"
ch /usr/lib/pockette-runtimes/renpy/startRENPY /tmp/rp compile > /tmp/rp.out 2>&1
if [ -s "$T/tmp/rp/game/script.rpyc" ]; then echo "IMG renpy PASS the benchmark game's script compiles"; else echo "IMG renpy FAIL $(tail -n 3 /tmp/rp.out | tr '\n' ' ')"; fi
for g in "Love 11.5/Pockette_Bench" "Love 12.0/Pockette_Bench" Pyxel/Pockette_Bench Renpy/Pockette_Bench Solarus/Pockette_Bench Godot/Pockette_Bench.pck DOS/Pockette_Bench/PBENCH.COM AGS/Pockette_Bench/Pockette_Bench.ags; do
  [ -e "$T/usr/share/pockette/games/$g" ] || { echo "IMG games FAIL missing $g"; gbad=1; }
done
[ -z "${gbad:-}" ] && echo "IMG games PASS the benchmark games are built in"
[ -s "$T/usr/lib/pockette-runtimes/ags/auto-test/ags3-auto-test.ags" ] && [ -s "$T/usr/lib/pockette-runtimes/ags/auto-test/LICENSE.txt" ] && echo "IMG ags-test PASS AGS's auto-test game is beside the engine" || echo "IMG ags-test FAIL no auto-test game"
v=$(ch date +%s.%N 2>&1); case $v in *.[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]) echo "IMG date PASS nanoseconds ($v), for AGS's first-frame time";; *) echo "IMG date FAIL $v";; esac
[ -L "$T/opt/loveos/theme" ] && ch test -f /opt/loveos/theme/r3i6nos_ansiapps.lua && echo "IMG theme PASS /opt/loveos/theme" || echo "IMG theme FAIL"
umount "$T/dev" "$T/proc" 2>/dev/null
