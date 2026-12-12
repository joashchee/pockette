#!/bin/sh
# Tests the runtimes' shell side (docs/RUNTIMES.md) against fakes: the games list and r3i6nos's folder rules, the pad's SDL mapping from a fake
# mainline pad, the Select+Start watcher, pockette-run-game (environment, log, bench file and its system section, DOS's BENCH.TXT, a read-only
# DOS folder, AGS's bench file from its save folder and its renderer, which GPU driver a game drew with), pockette-runtime-check on one
# driver and on both, AGS's four runs (its benchmark on software and on OpenGL ES, the auto-test's TAP) (a fake pockette-gpu), the theme copy against its SOURCE.txt, and the committed Godot pack and DOS program against their sources.
# usage: sh tests/test_runtimes.sh   (run it with dash and with bash: SH=bash sh tests/test_runtimes.sh)
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
SH=${SH:-sh}
OV=$REPO/image/br2-external/board/r36s/overlay
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-rt.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

# a fake root: /run, /proc/uptime, the unit's folder on BOOT, a pad
R=$W/root; mkdir -p "$R/run/pockette" "$R/proc/bus/input" "$R/boot" "$R/roms" "$R/etc" "$R/sys/class/input/event3/device/id" "$R/sys/class/input/event3/device/capabilities"
echo "123.45 100.00" > "$R/proc/uptime"; echo "0.0.8 (dos)" > "$R/etc/pockette-version"; echo u-test > "$R/run/pockette/unit-id"
printf 'I: Bus=0019 Vendor=484b Product=1100 Version=0100\nN: Name="r36s_Gamepad"\nH: Handlers=event3 js0\n\n' > "$R/proc/bus/input/devices"
D=$R/sys/class/input/event3/device
echo 0019 > "$D/id/bustype"; echo 484b > "$D/id/vendor"; echo 1100 > "$D/id/product"; echo 0100 > "$D/id/version"; echo r36s_Gamepad > "$D/name"
# our pad's keys (the stock codes since 2026-12-09): BTN_SOUTH..BTN_TR2 (304, 305, 307, 308, 310-313), BTN_DPAD_UP..RIGHT (544-547) and
# Select, Start, L3, R3, Fn as BTN_TRIGGER_HAPPY1-5 (704-708); axes X, Y, RX, RY
python3 - "$D/capabilities" <<'EOF'
import sys
def bitmap(codes):
    v = 0
    for c in codes: v |= 1 << c
    words = []
    while v: words.append(v & (2**64 - 1)); v >>= 64
    return " ".join("%x" % w for w in reversed(words))
open(sys.argv[1] + "/key", "w").write(bitmap([304, 305, 307, 308] + list(range(310, 314)) + [544, 545, 546, 547] + list(range(704, 709))) + "\n")
open(sys.argv[1] + "/abs", "w").write(bitmap([0, 1, 3, 4]) + "\n")
EOF
export PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette PK_ROMS=$R/roms PK_BUILTIN_GAMES=$W/builtin
B=$W/bin; mkdir -p "$B"; for f in "$OV"/usr/bin/pockette-games "$OV"/usr/bin/pockette-quit "$OV"/usr/bin/pockette-renpy-prepare "$OV"/usr/bin/pockette-run-game "$OV"/usr/bin/pockette-runtime-check; do cp "$f" "$B/"; done
export PATH="$B:$PATH"
# macOS has no setsid (busybox has, on the image): the same thing in perl, for these tests only
command -v setsid >/dev/null 2>&1 || { printf '#!/bin/sh\nexec perl -MPOSIX -e "POSIX::setsid(); exec @ARGV or die" -- "$@"\n' > "$B/setsid"; chmod +x "$B/setsid"; }

echo "# games list"
G=$R/roms
mkdir -p "$G/Love 11.5/My_Game" "$G/Love 12.0" "$G/Pyxel/Py_Game" "$G/Pyxel/no_main" "$G/Renpy/VN/game" "$G/Renpy/Empty/game" "$G/Solarus/Quest/data" \
  "$G/AGS/Adv" "$G/AGS/Nothing" "$G/DOS/Prog" "$G/Godot/Folder" "$G/Godot/Folder2"
echo x > "$G/Love 11.5/My_Game/main.lua"; echo x > "$G/Love 12.0/Twelve.love"; echo x > "$G/Love 12.0/notes.txt"
echo x > "$G/Pyxel/Py_Game/main.py"; echo x > "$G/Pyxel/app.pyxapp"; echo x > "$G/Renpy/VN/game/script.rpy"; echo x > "$G/Solarus/Quest/data/quest.dat"
echo x > "$G/AGS/Adv/GAME.EXE"; echo x > "$G/DOS/Prog/RUN.BAT"; echo x > "$G/DOS/TOOL.COM"; echo x > "$G/Godot/One.PCK"; echo x > "$G/Godot/Folder/g.pck"
mkdir -p "$W/builtin/Love 11.5/My_Game" "$W/builtin/Pyxel/Builtin_Only"; echo x > "$W/builtin/Love 11.5/My_Game/main.lua"; echo x > "$W/builtin/Pyxel/Builtin_Only/main.py"
L=$($SH "$B/pockette-games")
chk "every runtime's folder is read, by r3i6nos's rules (12 games)" "[ $(printf '%s\n' "$L" | wc -l) -eq 12 ]"
chk "LÖVE: a folder with main.lua and a .love file" "printf '%s\n' \"\$L\" | grep -q '^love115	My Game	' && printf '%s\n' \"\$L\" | grep -q '^love120	Twelve	'"
chk "not games: no main.py, an empty game/, no program, no .pck, a .txt" "! printf '%s\n' \"\$L\" | grep -q -e no_main -e Empty -e Nothing -e Folder2 -e notes"
chk "AGS .EXE, DOS .BAT folder and .COM file, Godot .PCK in any case" "printf '%s\n' \"\$L\" | grep -q '^ags	Adv	' && printf '%s\n' \"\$L\" | grep -q '^dos	Prog	' && printf '%s\n' \"\$L\" | grep -q '^dos	TOOL	' && printf '%s\n' \"\$L\" | grep -q '^godot	One	'"
chk "a card game replaces the built-in one of the same name; a built-in one alone is listed" "[ \$(printf '%s\n' \"\$L\" | grep -c 'My Game') -eq 1 ] && printf '%s\n' \"\$L\" | grep -q '	$G/Love 11.5/My_Game	S\$' && printf '%s\n' \"\$L\" | grep -q 'Builtin Only'"
chk "sorted by title, case ignored" "[ \"\$(printf '%s\n' \"\$L\" | cut -f2 | head -n 2 | tr '\n' ,)\" = 'Adv,app,' ]"

echo "# the pad for SDL"
M=$($SH "$B/pockette-games" --pad)
chk "GUID from the pad's ids, CRC zeroed" "case \"\$M\" in 190000004b4800000011000000010000,r36s_Gamepad,*) true;; *) false;; esac"
chk "a second line with SDL's CRC of the name in the GUID (Godot looks the GUID up exactly), the same mapping" "[ \$(printf '%s\\n' \"\$M\" | wc -l) -eq 2 ] && [ \"\$(printf '%s\\n' \"\$M\" | sed -n 2p)\" = \"\$(printf '%s\\n' \"\$M\" | sed -n 1p | sed 's/^19000000/19003982/')\" ]"
chk "SDL's CRC: the stock pad's name gives the stock GUID's 3ebb" "[ \"\$(. $OV/usr/lib/pockette/common.sh; . $OV/usr/lib/pockette/games.sh; pk_crc16 'GO-Super Gamepad')\" = 3ebb ]"
chk "A accepts, B goes back (r3i6nos's roles) on the mainline numbers" "case \"\$M\" in *a:b1,b:b0,x:b2,y:b3,*) true;; *) false;; esac"
chk "the D-pad after R2, then Select, Start, L3, R3, Fn: the stock numbers, as r3i6nos's run_app.sh gives them" "case \"\$M\" in *back:b12,start:b13,guide:b16,leftstick:b14,rightstick:b15,dpup:b8,dpdown:b9,dpleft:b10,dpright:b11,*) true;; *) false;; esac"
chk "sticks: left a0/a1, right a2/a3" "case \"\$M\" in *leftx:a0,lefty:a1,rightx:a2,righty:a3,platform:Linux,) true;; *) false;; esac"

echo "# Select+Start"
setsid sleep 30 & SP=$!   # its own group, as pockette-run-game starts a game
sleep 0.2
printf 'Event: time 1, type 1 (EV_KEY), code 704 (BTN_TRIGGER_HAPPY1), value 1\nEvent: time 1, type 1 (EV_KEY), code 705 (BTN_TRIGGER_HAPPY2), value 1\nt+150\nt+60\n' > "$W/q1"
POCKETTE_QUIT_INPUT=$W/q1 POCKETTE_QUIT_GRACE=50 $SH "$B/pockette-quit" "$SP" 2> "$W/q1.err"
sleep 0.3
chk "held 2.1 s: the game's group is ended" "! kill -0 $SP 2>/dev/null && grep -q 'ending the game' $W/q1.err" || cat $W/q1.err
setsid sleep 30 & SP=$!; sleep 0.2
printf 'Event: time 1, type 1 (EV_KEY), code 704 (BTN_TRIGGER_HAPPY1), value 1\nEvent: time 1, type 1 (EV_KEY), code 705 (BTN_TRIGGER_HAPPY2), value 1\nt+150\nEvent: time 1, type 1 (EV_KEY), code 705 (BTN_TRIGGER_HAPPY2), value 0\nt+100\n' > "$W/q2"
POCKETTE_QUIT_INPUT=$W/q2 $SH "$B/pockette-quit" "$SP" 2>/dev/null
chk "let go after 1.5 s: the game keeps running" "kill -0 $SP 2>/dev/null"
kill "$SP" 2>/dev/null
# a game that traps SIGTERM (Ren'Py's quit confirm) is ended at once by the first signal when it is KILL
setsid sleep 30 & SP=$!; sleep 0.2
POCKETTE_QUIT_SIGNAL=KILL POCKETTE_QUIT_INPUT=$W/q1 POCKETTE_QUIT_GRACE=500 $SH "$B/pockette-quit" "$SP" 2> "$W/q3.err"
chk "POCKETTE_QUIT_SIGNAL=KILL: the first signal is SIGKILL (no grace wait, no 'still running')" "! kill -0 $SP 2>/dev/null && ! grep -q 'still running' $W/q3.err"
echo "# Ren'Py: a read-only game runs from a copy in the cache, its scripts compiled first with a progress file, once"
RO=$W/renro; mkdir -p "$RO/Hello/game" "$W/fakert" "$W/cache"; echo "label start:" > "$RO/Hello/game/script.rpy"
cat > "$W/fakert/startRENPY" <<EOT
#!/bin/sh
case "\$2" in compile) echo "compile \$1" >> "$W/ran.txt"; sleep 1; touch "\$1/game/script.rpyc";; *) echo "ran in \$1" >> "$W/ran.txt";; esac
EOT
chmod +x "$W/fakert/startRENPY"
chmod 555 "$RO/Hello/game"   # not writable (a read-only mount on the unit; root in a container would write, so the test runs as the caller)
if ( : > "$RO/Hello/game/.t" ) 2>/dev/null; then rm -f "$RO/Hello/game/.t"; echo "skip  (running as a user that can write to a mode 555 folder)"
else
  export POCKETTE_RENPY_DIR=$W/fakert XDG_CACHE_HOME=$W/cache HOME=$W/home PK_RENPY_PROGRESS=$W/prog
  sh "$B/pockette-renpy-prepare" "$RO/Hello" > "$W/prep.out" 2>/dev/null & PP=$!
  sleep 0.4
  chk "while it compiles: a progress file 'STEP OF START EXPECTED text' for the menu's bar" "grep -Eq '^1 1 [0-9]+ [0-9]+ compiling' $W/prog"
  wait $PP
  chk "prepare printed the cache copy, compiled there once, and removed the progress file" "[ \"\$(tail -n 1 $W/prep.out)\" = $W/cache/renpy-games/Hello ] && [ \$(grep -c '^compile' $W/ran.txt) -eq 1 ] && [ ! -e $W/prog ] && [ -f $W/cache/renpy-games/Hello/game/script.rpyc ]"
  chk "it remembers how long the compile took (the next bar's expected time)" "[ \$(cat $W/cache/renpy-games/Hello/.pockette-compile-s) -ge 1 ]"
  sh "$OV/usr/bin/pockette-run-renpy" "$RO/Hello" >/dev/null 2>&1
  chk "the start then runs from the cache without compiling again" "grep -q 'ran in $W/cache/renpy-games/Hello' $W/ran.txt && [ \$(grep -c '^compile' $W/ran.txt) -eq 1 ]"
  # with the data partition mounted and no cache variable (the menu's call), the copy goes where pockette-run-game looks: /data/cache
  unset XDG_CACHE_HOME; mkdir -p "$RO/Two/game" "$W/dr/proc" "$W/dr/data"; echo "label start:" > "$RO/Two/game/script.rpy"; chmod 555 "$RO/Two/game"
  echo "x $W/dr/data ext4 rw 0 0" > "$W/dr/proc/mounts"
  PK_ROOT=$W/dr sh "$B/pockette-renpy-prepare" "$RO/Two" > "$W/prep2.out" 2>/dev/null
  chk "prepare puts a copy on the data partition's cache when it is mounted" "[ \"\$(tail -n 1 $W/prep2.out)\" = $W/dr/data/cache/renpy-games/Two ]"
  chmod 755 "$RO/Two/game"
  unset POCKETTE_RENPY_DIR XDG_CACHE_HOME PK_RENPY_PROGRESS
  chmod 755 "$RO/Hello/game"
fi

echo "# pockette-run-game"
cat > "$B/pockette-run-love" <<'EOF'
#!/bin/sh
# a fake LÖVE: says what it was given and writes a bench file as the benchmark game does
echo "fake love $1 $2 SDL=$SDL_VIDEODRIVER theme=$R3I6NOS_THEME layout=${R3I6NOS_PAD_LAYOUT:-stock} home=$HOME"
echo "cache=$XDG_CACHE_HOME"
printf '# pockette runtime bench 1\nruntime: LOVE fake\nended: done\nphase objects=0 frames=60 seconds=1.00 fps=60.0\nend\n' > "$POCKETTE_BENCH_OUT"
EOF
cat > "$B/pockette-run-dos" <<'EOF'
#!/bin/sh
# a fake DOS runtime: the program writes BENCH.TXT in its folder, with DOS line ends
printf '# pockette runtime bench 1\r\nended: done\r\nphase objects=0 frames=10 ticks=91 fps10=20\r\nend\r\n' > "$1/BENCH.TXT"
EOF
cat > "$B/pockette-run-godot" <<'EOF'
#!/bin/sh
exit 3
EOF
chmod +x "$B"/pockette-run-*
U=$R/boot/pockette-units/u-test
$SH "$B/pockette-run-game" love115 "$G/Love 11.5/My_Game" > "$W/rg.out" 2>&1; rc=$?
chk "a LÖVE game runs through pockette-run-love 115, exit 0" "[ $rc -eq 0 ] && grep -q 'fake love 115 $G/Love 11.5/My_Game' $U/runtime-love115.log"
chk "SDL on KMS, r3i6nos's theme, the stock layout, saves on the card" "grep -q 'SDL=kmsdrm theme=/usr/share/pockette/theme layout=stock home=$G/pockette/saves/love115' $U/runtime-love115.log"
chk "the log has the command, the pad mapping and the exit" "grep -q '^cmd: pockette-run-love 115' $U/runtime-love115.log && grep -q '^pad: 1900' $U/runtime-love115.log && grep -q '^== exit 0' $U/runtime-love115.log"
chk "the bench file gets the system section" "grep -q '^== system (pockette-run-game)' $U/bench-love115-1.txt && grep -q '^image: 0.0.8 (dos)' $U/bench-love115-1.txt && grep -q '^samples: ' $U/bench-love115-1.txt && [ \"\$(tail -n 1 $U/bench-love115-1.txt)\" = end ]"
mkdir -p "$R/sys/devices/system/cpu/cpu0/cpufreq"; echo schedutil > "$R/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor"
$SH "$B/pockette-run-game" love115 "$G/Love 11.5/My_Game" > /dev/null 2>&1
chk "the game runs under the performance governor, and the one before is put back" "grep -q '^governor: performance (during the game; schedutil before and after)' $U/bench-love115-2.txt && grep -q '^governor: performance for the game (schedutil before)' $U/runtime-love115.log && [ \"\$(cat $R/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor)\" = schedutil ]"
POCKETTE_GAME_GOVERNOR=keep $SH "$B/pockette-run-game" love115 "$G/Love 11.5/My_Game" > /dev/null 2>&1
chk "POCKETTE_GAME_GOVERNOR=keep leaves the governor alone" "grep -q '^governor: schedutil for the game (schedutil before)' $U/runtime-love115.log"
# the game clock (docs/CLOCK.md): pockette/game-mhz.txt names a boost clock; boost on and the cap at it for the game, all put back after
CF=$R/sys/devices/system/cpu/cpu0/cpufreq; mkdir -p "$R/sys/devices/system/cpu/cpufreq" "$R/boot/pockette"
echo 600000 1296000 > "$CF/scaling_available_frequencies"; echo 1416000 1512000 > "$CF/scaling_boost_frequencies"; echo 1296000 > "$CF/scaling_max_freq"
echo 0 > "$R/sys/devices/system/cpu/cpufreq/boost"; echo 1416 > "$R/boot/pockette/game-mhz.txt"
$SH "$B/pockette-run-game" love115 "$G/Love 11.5/My_Game" > /dev/null 2>&1
chk "game-mhz.txt 1416: the game runs with boost on, capped at 1416" "grep -q '^clock: performance, 1416 MHz at most, boost on (1416 MHz asked)' $U/runtime-love115.log"
chk "and boost, the cap and the governor are put back after" "[ \"\$(cat $R/sys/devices/system/cpu/cpufreq/boost)\" = 0 ] && [ \"\$(cat $CF/scaling_max_freq)\" = 1296000 ] && [ \"\$(cat $CF/scaling_governor)\" = schedutil ]"
rm -f "$R/boot/pockette/game-mhz.txt" "$CF/scaling_boost_frequencies" "$R/sys/devices/system/cpu/cpufreq/boost" "$CF/scaling_available_frequencies" "$CF/scaling_max_freq"
chk "no data partition: Mesa's cache in /tmp" "grep -q '^cache=/tmp/pockette-cache' $U/runtime-love115.log"
mkdir -p "$R/data"; echo "/dev/mmcblk0p4 $R/data ext4 rw,noatime 0 0" >> "$R/proc/mounts"
$SH "$B/pockette-run-game" love115 "$G/Love 11.5/My_Game" > /dev/null 2>&1
chk "the data partition mounted: Mesa's cache on it (docs/DATA-PARTITION.md)" "grep -q '^cache=$R/data/cache' $U/runtime-love115.log"
grep -v " $R/data " "$R/proc/mounts" > "$R/proc/mounts.n"; mv "$R/proc/mounts.n" "$R/proc/mounts"
chk "a second run writes bench-love115-2.txt" "[ -s $U/bench-love115-2.txt ]"
$SH "$B/pockette-run-game" godot "$G/Godot/One.PCK" > /dev/null 2>&1; rc=$?
chk "a runtime's failure is the exit status, and no bench file is made" "[ $rc -eq 3 ] && [ ! -e $U/bench-godot-1.txt ]"
$SH "$B/pockette-run-game" dos "$G/DOS/Prog" > /dev/null 2>&1
chk "DOS: the program's BENCH.TXT becomes the bench file, line ends fixed" "grep -q '^phase objects=0 frames=10 ticks=91 fps10=20\$' $U/bench-dos-1.txt && grep -q '^== system' $U/bench-dos-1.txt"
mkdir -p "$W/ro/RoProg"; echo x > "$W/ro/RoProg/RUN.BAT"; chmod 555 "$W/ro/RoProg"
$SH "$B/pockette-run-game" dos "$W/ro/RoProg" > /dev/null 2>&1
TD=${TMPDIR:-/tmp}/pockette-dos
chk "DOS: a read-only folder runs from a copy in /tmp" "grep -q '^== .* dos $TD/RoProg' $U/runtime-dos.log && [ -s $U/bench-dos-2.txt ]"
chmod 755 "$W/ro/RoProg"; rm -rf "$TD/RoProg"
# a fake AGS engine: the benchmark game may write only in its save folder (here as AGS on Linux keeps it, under XDG_DATA_HOME); the auto-test
# game writes agstest.tap there. It says which renderer it was given.
cat > "$W/ags-real" <<'EOF'
#!/bin/sh
echo "fake ags $1 renderer=${POCKETTE_AGS_GFXDRIVER:-unset}"; sed 's/^/cfg: /' "$PK_AGS_BENCH_CFG" 2>/dev/null
d=$XDG_DATA_HOME/ags/game; mkdir -p "$d"
case $1 in
  */auto-test) printf 'TAP version 14\nok 1 - one\nnot ok 2 - two\n# Graphics renderer: %s\nok 3 - three\n1..3\n' "${POCKETTE_AGS_GFXDRIVER:-?}" > "$d/agstest.tap" ;;
  *) printf '# pockette runtime bench 1\nruntime: AGS fake\nrenderer: %s\nended: done\nphase objects=0 frames=60 seconds=1.00 fps=60.0 ft_ms p50=16.00 p95=17.00 p99=17.00 max=18.00 late=0\nend\n' "${POCKETTE_AGS_GFXDRIVER:-?}" > "$d/pockette-bench.txt" ;;
esac
EOF
printf '#!/bin/sh\necho fake ags that writes nothing\n' > "$W/ags-quiet"
chmod +x "$W/ags-real" "$W/ags-quiet"; cp "$W/ags-real" "$B/pockette-run-ags"
AS=$G/pockette/saves/ags/.local/share/ags/game
export PK_AGS_BENCH_CFG=$W/pockette-bench.cfg
$SH "$B/pockette-run-game" ags "$G/AGS/Adv" > /dev/null 2>&1
chk "AGS: the bench file the game wrote in its save folder becomes the bench file, and is taken from there" "grep -q '^runtime: AGS fake' $U/bench-ags-1.txt && grep -q '^== system' $U/bench-ags-1.txt && [ ! -e '$AS/pockette-bench.txt' ]"
echo stale > "$AS/pockette-bench.txt"; cp "$W/ags-quiet" "$B/pockette-run-ags"
$SH "$B/pockette-run-game" ags "$G/AGS/Adv" > /dev/null 2>&1
chk "AGS: a bench file left from an earlier run is not taken for this one" "[ ! -e $U/bench-ags-2.txt ]"
cp "$W/ags-real" "$B/pockette-run-ags"
POCKETTE_AGS_GFXDRIVER=ogl $SH "$B/pockette-run-game" ags "$G/AGS/Adv" > /dev/null 2>&1
chk "AGS: POCKETTE_AGS_GFXDRIVER reaches the engine's command and the log says it" "grep -q 'renderer=ogl' $U/runtime-ags.log && grep -q '^gpu: .*(AGS renderer: ogl)' $U/runtime-ags.log"
chk "AGS: the game's settings file had the phase length, the OS and when the engine started, and is gone after" "grep -q '^cfg: seconds=5\$' $U/runtime-ags.log && grep -q '^cfg: os=' $U/runtime-ags.log && grep -q '^cfg: started=[0-9]' $U/runtime-ags.log && [ ! -e $W/pockette-bench.cfg ]"
$SH "$B/pockette-run-game" pyxel "$G/Pyxel/Py_Game" > "$W/rg2.out" 2>&1; rc=$?
chk "a runtime not in the image says so" "[ $rc -ne 0 ] && grep -q 'Pyxel is not in this image' $W/rg2.out"
$SH "$B/pockette-run-game" bogus x > /dev/null 2>&1; chk "an unknown type is a usage error" "[ $? -eq 2 ]"

echo "# pockette-runtime-check"
mkdir -p "$W/builtin/Love 11.5/Pockette_Bench" "$W/builtin/DOS/Pockette_Bench" "$W/builtin/Godot"; echo x > "$W/builtin/Love 11.5/Pockette_Bench/main.lua"
echo x > "$W/builtin/DOS/Pockette_Bench/PBENCH.COM"; echo x > "$W/builtin/Godot/Pockette_Bench.pck"
f=$(PK_AGS_TEST=$W/none $SH "$B/pockette-runtime-check" --seconds 1 love115 dos godot ags ags-test 2>/dev/null)
chk "no pockette-gpu: the driver that runs only, a line for each runtime asked" "[ -s \"$f\" ] && grep -q '^drivers: current' \"$f\" && grep -q '^none *LÖVE 11.5 PASS fps 60' \"$f\" && grep -q '^none *DOS *PASS fps 2' \"$f\" && grep -q '^none *Godot *FAIL exit 3' \"$f\" && grep -q '^none *AGS *SKIP' \"$f\" && grep -q '^none *AGS test *SKIP' \"$f\""
chk "each runtime's phases are in the summary file, and as rows of the runs table" "grep -q '  phase objects=0 frames=60' \"$f\" && grep -q '^none	LÖVE 11.5	0	60.0	' \"$f\" && grep -q '^none	DOS	0	2.0	' \"$f\""
chk "no comparison with one driver" "! grep -q \"^== Arm's driver against Panfrost\" \"$f\""
mkdir -p "$W/builtin/AGS/Pockette_Bench" "$W/auto-test"; echo x > "$W/builtin/AGS/Pockette_Bench/Pockette_Bench.ags"; echo x > "$W/auto-test/ags3-auto-test.ags"
f=$(PK_AGS_TEST=$W/auto-test $SH "$B/pockette-runtime-check" --seconds 1 ags ags-gl ags-test ags-test-gl 2>/dev/null)
chk "AGS: the benchmark game on software and on OpenGL ES, each its own bench file" "grep -q '^none *AGS *PASS fps 60' \"$f\" && grep -q '^none *AGS GL *PASS fps 60' \"$f\" && grep -q '^renderer: software' $U/bench-ags-check-*-none.txt && grep -q '^renderer: ogl' $U/bench-ags-gl-check-*-none.txt"
chk "AGS: the auto-test's tests passed of those planned, its failures and renderer listed, the TAP kept" "grep -q '^none *AGS test *PASS 2/3 tests in' \"$f\" && grep -q '^none *AGS test GL *PASS 2/3 tests' \"$f\" && grep -q '^== none AGS test: PASS ran to the end (exit 0): 2 of 3 tests passed, 1 failed' \"$f\" && grep -q '^  not ok 2 - two' \"$f\" && grep -q '^  renderer: ogl' \"$f\" && ls $U/agstest-check-*-none-ags-test-gl.tap > /dev/null"
printf '#!/bin/sh\nd=$XDG_DATA_HOME/ags/game; mkdir -p "$d"; printf "TAP version 14\\nok 1 - one\\n" > "$d/agstest.tap"; exit 1\n' > "$B/pockette-run-ags"
f=$(PK_AGS_TEST=$W/auto-test $SH "$B/pockette-runtime-check" --seconds 1 ags-test 2>/dev/null)
chk "AGS: an auto-test that stops early is a FAIL that says how far it got" "grep -q '^none *AGS test *FAIL 1 of ? tests ran' \"$f\""

echo "# the Runtime check on both GPU drivers"
# a fake pockette-gpu: the driver in a file, every switch logged; Arm's driver checked unless FAKE_ARM says otherwise
cat > "$B/pockette-gpu" <<'EOF2'
#!/bin/sh
S=$PK_ROOT/run/pockette/fake-gpu; [ -s "$S" ] || echo panfrost > "$S"
case $1 in
  status) echo "driver: $(cat "$S")"; echo "arm driver: ${FAKE_ARM:-checked}" ;;
  use) [ "$2" = mali ] && [ -n "${FAKE_NOSWITCH:-}" ] && { echo "pockette-gpu: the GPU is in use" >&2; exit 1; }
       echo "$2" > "$S"; echo "$2" >> "$S.log"; echo "$2" ;;
  env) echo "export POCKETTE_GPU=$(cat "$S")" ;;
esac
EOF2
# a fake LÖVE that stays up a moment and holds a GPU driver's files as a real one would (its /proc entry in the fake root): Arm's under mali,
# Panfrost's otherwise (FAKE_GL overrides), and draws 10 % faster under mali
cat > "$B/pockette-run-love" <<'EOF2'
#!/bin/sh
P=$PK_ROOT/proc/$$; mkdir -p "$P/fd"; echo "$$ (fake love) S 1 $$ $$ 0 0 0 0 0 0 0 5 2 1 1 0 0 1 0 0 0 300" > "$P/stat"
# and a child in its group, as a launcher script's engine is: 200 pages, 3 ticks
mkdir -p "$PK_ROOT/proc/99999"; echo "99999 (fake engine) S $$ $$ $$ 0 0 0 0 0 0 0 2 1 0 0 0 0 1 0 0 0 200" > "$PK_ROOT/proc/99999/stat"
gl=${FAKE_GL:-$POCKETTE_GPU}
if [ "$gl" = mali ]; then ln -s /dev/mali0 "$P/fd/5"; echo "7f00-7f01 r-xp 0 00:00 1 /boot/pockette/libmali/libmali-bifrost-g31-g29p1.so" > "$P/maps"; fps=66.0
else ln -s /dev/dri/renderD128 "$P/fd/5"; echo "7f00-7f01 r-xp 0 00:00 1 /usr/lib/libgallium-26.0.1.so" > "$P/maps"; fps=60.0; fi
sleep 0.8
printf '# pockette runtime bench 1\nruntime: LOVE fake\nended: done\nphase objects=0 frames=60 seconds=1.00 fps=%s ft_ms p50=16.6 p95=17.0 p99=18.0 max=20.0 late=0\nend\n' "$fps" > "$POCKETTE_BENCH_OUT"
rm -rf "$P" "$PK_ROOT/proc/99999"
EOF2
chmod +x "$B/pockette-gpu" "$B/pockette-run-love"
export POCKETTE_SAMPLE_EVERY=0.2
rm -f "$R/run/pockette/fake-gpu" "$R/run/pockette/fake-gpu.log"
f=$(PK_AGS_TEST=$W/auto-test $SH "$B/pockette-runtime-check" --drivers both --seconds 1 love115 ags ags-test 2>/dev/null)
chk "AGS's software auto-test runs on the first driver only" "grep -q '^panfrost AGS test ' \"$f\" && grep -q '^mali *AGS test *SKIP run on panfrost' \"$f\""
chk "both drivers run, Panfrost first, and the driver that ran before is put back" "grep -q '^drivers: panfrost mali' \"$f\" && [ \"\$(tr '\n' ' ' < $R/run/pockette/fake-gpu.log)\" = 'panfrost mali panfrost ' ]"
chk "a bench file a driver" "[ -s $U/bench-love115-check-4-panfrost.txt ] && [ -s $U/bench-love115-check-4-mali.txt ]"
chk "the launcher's own figures for the game's whole process group: its most memory and its CPU time" "grep -q '^game_rss_kb_max: 2000 ' $U/bench-love115-check-4-panfrost.txt && grep -q '^game_cpu_s: 0.12 ' $U/bench-love115-check-4-panfrost.txt"
chk "gpu_used: the game drew through Panfrost's render node and Mesa" "grep -q '^gpu_used: panfrost (/dev/dri/renderD128 libgallium-26.0.1.so)' $U/bench-love115-check-4-panfrost.txt"
chk "gpu_used: the game drew through /dev/mali0 and libmali" "grep -q '^gpu_used: mali (/dev/mali0 libmali-bifrost-g31-g29p1.so)' $U/bench-love115-check-4-mali.txt"
chk "the summary names the driver and what drew" "grep -q '^panfrost LÖVE 11.5 PASS fps 60 drew:panfrost' \"$f\" && grep -q '^mali *LÖVE 11.5 PASS fps 66 drew:mali' \"$f\""
chk "the runs table has each driver's phase with frame times, watts and what drew" "grep -q '^mali	LÖVE 11.5	0	66.0	16.6	17.0	18.0	20.0	0	?	?	mali\$' \"$f\""
chk "Arm's driver against Panfrost, side by side: +10%" "grep -q \"^== Arm's driver against Panfrost\" \"$f\" && grep -q '^LÖVE 11.5 *0 *60.0 *66.0 *+10%' \"$f\""
rm -f "$R/run/pockette/fake-gpu.log"
f=$(PK_AGS_TEST=$W/auto-test $SH "$B/pockette-runtime-check" --seconds 1 2>/dev/null)
chk "by default: Panfrost only (no Mali run, no switch to it), the driver that ran before put back" "grep -q '^drivers: panfrost\$' \"$f\" && ! grep -q '^mali ' \"$f\" && ! grep -q mali $R/run/pockette/fake-gpu.log"
chk "by default: each runtime's own benchmark, no AGS OpenGL run and no auto-test (12 minutes)" "grep -q '^panfrost *LÖVE 11.5 *PASS' \"$f\" && grep -q '^panfrost *DOS *PASS' \"$f\" && ! grep -q 'AGS GL' \"$f\" && ! grep -q 'AGS test' \"$f\""
f=$(FAKE_ARM=absent $SH "$B/pockette-runtime-check" --drivers both --seconds 1 love115 2>/dev/null)
chk "Arm's driver not on the card: Panfrost only, and the note says why" "grep -q '^drivers: panfrost\$' \"$f\" && grep -q \"^note: Arm's driver is absent\" \"$f\" && ! grep -q '^mali ' \"$f\""
f=$(FAKE_NOSWITCH=1 $SH "$B/pockette-runtime-check" --drivers both --seconds 1 love115 2>/dev/null)
chk "a switch that fails is in the file, and Panfrost's runs still are" "grep -q '^== mali: switch FAILED: pockette-gpu: the GPU is in use' \"$f\" && grep -q '^panfrost LÖVE 11.5 PASS' \"$f\""
echo panfrost > "$R/run/pockette/fake-gpu"
FAKE_GL=mali $SH "$B/pockette-run-game" love115 "$G/Love 11.5/My_Game" > /dev/null 2>&1
nb=$(ls -t $U/bench-love115-[0-9]*.txt | head -n 1)
chk "gpu_used: MISMATCH when the game holds the other driver's files" "grep -q '^gpu_used: MISMATCH mali.s files with panfrost loaded' $nb"
cat > "$B/pockette-run-love" <<'EOF2'
#!/bin/sh
echo "Info: OpenGL renderer: Mali-G31 MC1 (Panfrost)"
printf '# pockette runtime bench 1\nended: done\nend\n' > "$POCKETTE_BENCH_OUT"
EOF2
$SH "$B/pockette-run-game" love115 "$G/Love 11.5/My_Game" > /dev/null 2>&1
nb=$(ls -t $U/bench-love115-[0-9]*.txt | head -n 1)
chk "no GPU device held: gpu_used none; the renderer the engine logged is kept" "grep -q '^gpu_used: none' $nb && grep -q '^engine_renderer: Mali-G31 MC1 (Panfrost)\$' $nb"
printf '#!/bin/sh\nprintf "OpenGL adapter info:\\n\\tOpenGL: OpenGL ES 3.2 Mesa\\n\\tRenderer: Mali-G31 MC1\\n"\nprintf "ended: done\\nend\\n" > "$POCKETTE_BENCH_OUT"\n' > "$B/pockette-run-love"
$SH "$B/pockette-run-game" love115 "$G/Love 11.5/My_Game" > /dev/null 2>&1
nb=$(ls -t $U/bench-love115-[0-9]*.txt | head -n 1)
chk "AGS's indented Renderer line is kept too" "grep -q '^engine_renderer: Mali-G31 MC1\$' $nb"
rm -f "$B/pockette-gpu"; unset POCKETTE_SAMPLE_EVERY

echo "# committed copies"
T=$REPO/image/br2-external/package/pockette-theme/theme
r=$(cd "$T" && sed -n 's/^\([0-9a-f]\{64\}\)  \(.*\)$/\1  \2/p' SOURCE.txt | (if command -v sha256sum >/dev/null 2>&1; then sha256sum -c -; else shasum -a 256 -c -; fi) 2>&1 | grep -vc ': OK$')
chk "the theme copy matches its SOURCE.txt (never edited here)" "[ \"$r\" = 0 ]"
python3 "$REPO/tools/runtimes/godot-bench/build-pck.py" "$W/gb.pck" > /dev/null
chk "Pockette_Bench.pck is what build-pck.py makes from its sources" "cmp -s $W/gb.pck '$REPO/tools/runtimes/games/Godot/Pockette_Bench.pck'"
if command -v nasm >/dev/null 2>&1; then
  sh "$REPO/tools/runtimes/dos-bench/build.sh" "$W/pb.com"
  chk "PBENCH.COM is what nasm makes from pbench.asm" "cmp -s $W/pb.com '$REPO/tools/runtimes/games/DOS/Pockette_Bench/PBENCH.COM'"
else echo "skip PBENCH.COM (no nasm)"; fi
for f in "$REPO"/tools/runtimes/games/*/Pockette_Bench* ; do :; done
chk "every runtime has a benchmark game" "[ -f '$REPO/tools/runtimes/games/AGS/Pockette_Bench/Pockette_Bench.ags' ] && [ -f '$REPO/tools/runtimes/games/Godot/Pockette_Bench.pck' ] && ! { for d in 'Love 11.5' 'Love 12.0' Pyxel Renpy Solarus DOS; do [ -d \"$REPO/tools/runtimes/games/\$d/Pockette_Bench\" ] || echo missing; done | grep -q missing; }"

[ $fail = 0 ] && echo "ALL PASSED" || echo "SOME FAILED"; exit $fail
