#!/bin/sh
# Runs INSIDE the build container as root (tests/test_runtimes_image.sh starts it), against the graphics image's built root (/t, a copy of
# output/target): every runtime's programs and libraries resolve their libraries there, each engine says its version, Pyxel imports on the
# image's Python, the benchmark games and AGS's auto-test game are in, busybox's date gives nanoseconds, and Ren'Py compiles the benchmark
# game's script (no display: SDL's dummy driver). Prints "IMG <name> PASS|FAIL ...".
T=/t
# the runtimes that are packages: gone from the image, then installed from the debs where pockette-apps puts them
A=/data/apps
for n in solarus ags godot renpy pyxel; do
  [ -e "$T/usr/lib/pockette-runtimes/$n" ] || [ -e "$T/usr/bin/$n-run" ] && { echo "IMG split-$n FAIL still in the image"; }
  mkdir -p "$T$A/runtime-$n" && dpkg-deb -x "/debs/r36s-runtime-$n.deb" "$T$A/runtime-$n" && echo "IMG split-$n PASS from its package" || echo "IMG split-$n FAIL no package"
done
ch() { chroot "$T" /usr/bin/env -i PATH=/usr/bin:/bin:/usr/sbin:/sbin HOME=/tmp SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$@"; }
mkdir -p "$T/tmp" "$T/proc" "$T/dev"; mount -t proc proc "$T/proc" 2>/dev/null; mount --bind /dev "$T/dev" 2>/dev/null
# libraries: the loader lists each ELF's needs; any "not found" fails
for f in $(cd "$T" && find usr/lib/love-11.5 usr/lib/love-12.0 data/apps usr/bin/dosbox usr/lib/libSDL3* usr/lib/libluajit* usr/bin/nttfiles usr/bin/ffmpeg usr/bin/bsdtar usr/bin/nttplay usr/bin/nttview usr/sbin/mkfs.exfat -type f 2>/dev/null); do
  case $(head -c 4 "$T/$f" | od -An -c | tr -d ' ') in *ELF*) ;; *) continue;; esac
  out=$(ch env LD_LIBRARY_PATH=$A/runtime-solarus/usr/lib:$A/runtime-renpy/usr/lib/pockette-runtimes/renpy/lib/py3-linux-aarch64 /lib/ld-linux-aarch64.so.1 --list "/$f" 2>&1); case $out in *"not found"*|*"error while loading"*) echo "IMG libs FAIL /$f: $(echo "$out" | grep -e "not found" -e "error while" | head -n 3 | tr "\n" " ")"; bad=1;; esac
done
[ -z "${bad:-}" ] && echo "IMG libs PASS every runtime ELF resolves its libraries in the image"
v=$(ch /usr/lib/love-11.5/bin/love --version 2>&1); case $v in "LOVE 11.5"*) echo "IMG love115 PASS $v";; *) echo "IMG love115 FAIL $v";; esac
v=$(ch /usr/lib/love-12.0/bin/love --version 2>&1); case $v in "LOVE 12"*) echo "IMG love120 PASS $v";; *) echo "IMG love120 FAIL $v";; esac
v=$(ch env LD_LIBRARY_PATH=$A/runtime-solarus/usr/lib $A/runtime-solarus/usr/bin/solarus-run -help 2>&1 | head -n 3 | tr '\n' ' '); case $v in *[Uu]sage*|*solarus*) echo "IMG solarus PASS $v";; *) echo "IMG solarus FAIL $v";; esac
v=$(ch $A/runtime-ags/usr/lib/pockette-runtimes/ags/ags --version 2>&1 | grep -m1 -i 'version'); case $v in *"3.6.3.17"*) echo "IMG ags PASS $v";; *) echo "IMG ags FAIL $v";; esac
v=$(ch $A/runtime-godot/usr/lib/pockette-runtimes/godot/frt_3.6 --version 2>&1 | tail -n 1); case $v in *frt*|*3.6*) echo "IMG godot PASS $v";; *) echo "IMG godot FAIL $v";; esac
v=$(ch /usr/bin/pockette-run-pyxel --version 2>&1 | tail -n 1); case $v in "pyxel 2.2.8") echo "IMG pyxel PASS $v on $(ch python3 --version 2>&1)";; *) echo "IMG pyxel FAIL $v";; esac
v=$(ch /usr/bin/mididos --version 2>&1 | head -n 1); case $v in *[0-9].[0-9]*) echo "IMG dos PASS $v";; *) echo "IMG dos FAIL $v";; esac
# mididos's built-in synthesizer (its bank-loading line is only in a SYNTH=1 build) and its sound bank at mididos's pinned hash
sf=$(sha256sum "$T/usr/share/mididos/FluidR3_GM.sf2" 2>/dev/null | cut -d' ' -f1)
if grep -q 'sound bank %s: in after' "$T/usr/bin/mididos" && [ "$sf" = 74594e8f4250680adf590507a306655a299935343583256f3b722c48a1bc1cb0 ] && [ -s "$T/usr/share/pockette/licences/mididos/FluidR3_GM-COPYING" ]
then echo "IMG dos-synth PASS mididos has its synthesizer; FluidR3_GM.sf2 at the pinned hash, its licence in the licences folder"
else echo "IMG dos-synth FAIL synthesizer $(grep -c 'sound bank %s: in after' "$T/usr/bin/mididos"), bank ${sf:-missing}"; fi
rm -rf "$T/tmp/rp"; cp -R "$T$A/runtime-renpy/usr/share/pockette/games/Renpy/Pockette_Bench" "$T/tmp/rp"
ch $A/runtime-renpy/usr/lib/pockette-runtimes/renpy/startRENPY /tmp/rp compile > /tmp/rp.out 2>&1
if [ -s "$T/tmp/rp/game/script.rpyc" ]; then echo "IMG renpy PASS the benchmark game's script compiles"; else echo "IMG renpy FAIL $(tail -n 3 /tmp/rp.out | tr '\n' ' ')"; fi
n=$(find "$T$A/runtime-renpy/usr/lib/pockette-runtimes/renpy/renpy/common" -name '*.rpyc' | wc -l); [ "$n" -gt 50 ] && [ -s "$T$A/runtime-renpy/usr/share/pockette/games/Renpy/Pockette_Bench/game/script.rpyc" ] && echo "IMG renpy-compiled PASS $n common scripts and the built-in games are compiled" || echo "IMG renpy-compiled FAIL $n common scripts compiled"
# Ren'Py's own SDL must have KMS/DRM, the only video driver the console has (the unit, 2026-12-12: "kmsdrm not available")
if grep -q KMSDRM_VideoInit "$T$A/runtime-renpy/usr/lib/pockette-runtimes/renpy/lib/py3-linux-aarch64/librenpython.so" 2>/dev/null; then echo "IMG renpy-kms PASS Ren'Py's SDL has the KMS/DRM driver"; else echo "IMG renpy-kms FAIL Ren'Py's SDL has no KMS/DRM driver"; fi
v=$(ch env LD_LIBRARY_PATH=$A/runtime-renpy/usr/lib/pockette-runtimes/renpy/lib/py3-linux-aarch64 $A/runtime-renpy/usr/lib/pockette-runtimes/renpy/lib/py3-linux-aarch64/python -c 'import sys; sys.path.insert(0, "/data/apps/runtime-renpy/usr/lib/pockette-runtimes/renpy"); import renpy.vc_version as v; print(v.version)' 2>&1 | tail -n 1); [ "$v" = 8.3.4.24120703 ] && echo "IMG renpy-version PASS $v" || echo "IMG renpy-version FAIL $v"
[ -x "$T/usr/bin/pockette-midi-check" ] && [ -s "$T/usr/share/pockette/midi-check/MIDICHK.COM" ] && echo "IMG midi-check PASS the MIDI check and MIDICHK.COM are in the image" || echo "IMG midi-check FAIL the MIDI check or MIDICHK.COM is missing"
[ -x "$T/usr/bin/pockette-led-check" ] && echo "IMG led-check PASS the LED check is in the image" || echo "IMG led-check FAIL the LED check is missing"
[ -x "$T/usr/bin/pockette-usb-port-check" ] && echo "IMG usb-port-check PASS the USB port check is in the image" || echo "IMG usb-port-check FAIL the USB port check is missing"
for g in "Love 11.5/Pockette_Bench" "Love 12.0/Pockette_Bench" Pyxel/Pockette_Bench Renpy/Pockette_Bench Solarus/Pockette_Bench Godot/Pockette_Bench.pck DOS/Pockette_Bench/PBENCH.COM AGS/Pockette_Bench/Pockette_Bench.ags; do
  ls -d "$T/usr/share/pockette/games/$g" "$T"$A/runtime-*/usr/share/pockette/games/"$g" 2>/dev/null | grep -q . || { echo "IMG games FAIL missing $g"; gbad=1; }
done
[ -z "${gbad:-}" ] && echo "IMG games PASS the benchmark games are built in"
[ -s "$T$A/runtime-ags/usr/lib/pockette-runtimes/ags/auto-test/ags3-auto-test.ags" ] && [ -s "$T$A/runtime-ags/usr/lib/pockette-runtimes/ags/auto-test/LICENSE.txt" ] && echo "IMG ags-test PASS AGS's auto-test game is beside the engine" || echo "IMG ags-test FAIL no auto-test game"
v=$(ch date +%s.%N 2>&1); case $v in *.[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]) echo "IMG date PASS nanoseconds ($v), for AGS's first-frame time";; *) echo "IMG date FAIL $v";; esac
# NTTFiles (when given) and what it runs (docs/NTTFILES.md). Its --selftest needs SDL's dummy video driver, which the image's SDL2
# (KMS/DRM only) does not have: NTTFiles's own build runs it. Here Info, which needs no screen, on a tiny MIDI file
printf 'MThd\000\000\000\006\000\000\000\001\000\140MTrk\000\000\000\004\000\377\057\000' > "$T/tmp/t.mid"
if [ -x "$T/usr/bin/nttfiles" ]; then
  v=$(ch /usr/bin/nttfiles --version 2>&1); case $v in nttfiles*) echo "IMG nttfiles PASS $v";; *) echo "IMG nttfiles FAIL $v";; esac
  v=$(ch /usr/bin/nttfiles --info /tmp/t.mid 2>&1 | head -n 1); case $v in *MIDI*) echo "IMG nttfiles-info PASS $v";; *) echo "IMG nttfiles-info FAIL $v";; esac
else echo "IMG nttfiles SKIP not given (image/build.sh --nttfiles)"; fi
v=$(ch /usr/bin/ffmpeg -hide_banner -version 2>&1 | head -n 1); case $v in "ffmpeg version 5.1.6"*) echo "IMG ffmpeg PASS $v";; *) echo "IMG ffmpeg FAIL $v";; esac
ch /usr/bin/ffmpeg -hide_banner -decoders 2>/dev/null | grep -q ' h264 ' && ch /usr/bin/ffmpeg -hide_banner -encoders 2>/dev/null | grep -q libx264 && echo "IMG ffmpeg-parts PASS h264 decoder, libx264 encoder" || echo "IMG ffmpeg-parts FAIL"
v=$(ch /usr/bin/bsdtar --version 2>&1 | head -n 1); case $v in bsdtar*) echo "IMG bsdtar PASS $v";; *) echo "IMG bsdtar FAIL $v";; esac
[ -x "$T/usr/sbin/mkfs.exfat" ] && echo "IMG exfat PASS mkfs.exfat" || echo "IMG exfat FAIL no mkfs.exfat"
for t in nttplay nttview; do if [ -x "$T/usr/bin/$t" ]; then echo "IMG $t PASS $(cat "$T/usr/share/pockette/licences/$t/SOURCE" 2>/dev/null)"; else echo "IMG $t SKIP not given (image/build.sh --ntt)"; fi; done
if [ -x "$T/usr/bin/nttplay" ]; then v=$(ch /usr/bin/nttplay probe /tmp/t.mid 2>&1 | head -n 1); case $v in *"no music"*|kind=*) echo "IMG nttplay-runs PASS $v";; *) echo "IMG nttplay-runs FAIL $v";; esac; fi
# PlayFont (when given): its self-test, with SDL's dummy drivers if the image's SDL2 has them (it has KMS/DRM only, so it may say it cannot)
if [ -x "$T/usr/bin/playfont" ]; then
  out=$(ch timeout 60 /usr/bin/playfont --selftest 2>&1); rc=$?; last=$(echo "$out" | tail -n 3 | tr '\n' ' ')
  case "$rc:$out" in 0:*) echo "IMG playfont PASS --selftest: $last";; *"No available video device"*|*"dummy not available"*) echo "IMG playfont SKIP --selftest needs SDL's dummy video driver, which the image's SDL2 does not have: $last";; *) echo "IMG playfont FAIL --selftest exit $rc: $last";; esac
else echo "IMG playfont SKIP not given (image/build.sh --playfont)"; fi
[ -L "$T/opt/loveos/theme" ] && ch test -f /opt/loveos/theme/r3i6nos_ansiapps.lua && echo "IMG theme PASS /opt/loveos/theme" || echo "IMG theme FAIL"
umount "$T/dev" "$T/proc" 2>/dev/null
