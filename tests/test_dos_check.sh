#!/bin/sh
# Tests pockette-dos-check (IO Checker for DOS's self-run on each GPU driver, docs/DOS-RUNTIME.md) against a fake root: the real
# pockette-run-dos and pockette-gpu, a fake dosbox that writes an IOCHECK.TXT into the folder it mounts as C:, fake modprobe and rmmod, a
# small fake "Arm driver". Checks the program line reaches DOSBox (IOCHECK /A), each driver gets its own run and the library path, the
# table and the verdicts, the logs kept, the driver put back, the refusals (no IO Checker, no DOS runtime). Says nothing about a real R36S.
# usage: sh tests/test_dos_check.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); OV="$REPO/image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-dos.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
R=$W/root; B=$W/bin; mkdir -p "$R/boot" "$R/run" "$R/proc" "$R/dev" "$R/etc" "$R/usr/lib" "$R/roms/DOS/IOCHECK" "$B" "$W/out"
mkdir -p "$R/sys/devices/system/cpu/cpu0/cpufreq"; echo schedutil > "$R/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor"
: > "$R/proc/modules"; : > "$R/usr/lib/libEGL.so.1"; echo "0.0.8 (out-dos)" > "$R/etc/pockette-version"; echo "100.00 50.00" > "$R/proc/uptime"
mkdir -p "$R/sys/class/power_supply/rk817-battery"; echo Battery > "$R/sys/class/power_supply/rk817-battery/type"; echo Discharging > "$R/sys/class/power_supply/rk817-battery/status"
echo -500000 > "$R/sys/class/power_supply/rk817-battery/current_avg"; echo 3800000 > "$R/sys/class/power_supply/rk817-battery/voltage_avg"
cat > "$B/modprobe" <<EOF
#!/bin/sh
m=\$1; [ "\$m" = -b ] && m=\$2
grep -q "^\$m " "$R/proc/modules" || echo "\$m 100 0 - Live 0x0" >> "$R/proc/modules"
case \$m in panfrost) mkdir -p "$R/sys/bus/platform/drivers/panfrost" && : > "$R/sys/bus/platform/drivers/panfrost/ff400000.gpu";; mali_kbase) : > "$R/dev/mali0";; esac
EOF
cat > "$B/rmmod" <<EOF
#!/bin/sh
grep -v "^\$1 " "$R/proc/modules" > "$R/proc/modules.n"; mv "$R/proc/modules.n" "$R/proc/modules"
case \$1 in panfrost) rm -f "$R/sys/bus/platform/drivers/panfrost/ff400000.gpu";; mali_kbase) rm -f "$R/dev/mali0";; esac
EOF
printf '#!/bin/sh\nshift; exec "$@"\n' > "$B/timeout"
command -v sha256sum >/dev/null 2>&1 || printf '#!/bin/sh\nshasum -a 256 "$@"\n' > "$B/sha256sum"
# dosbox: --version; else find C: in the last -conf (mount c "DIR"), note the program line and the library path, write IOCHECK.TXT there.
# On Panfrost the heavy loads fall behind (95 %), on Arm's driver all keep up: so the table has something to tell apart.
cat > "$W/dosbox" <<EOF
#!/bin/sh
[ "\$1" = --version ] && { echo "dosbox-staging 0.81.2 (fake)"; exit 0; }
last=; while [ \$# -gt 0 ]; do [ "\$1" = -conf ] && last=\$2; shift; done
c=\$(sed -n 's/^mount c "\\(.*\\)"\$/\\1/p' "\$last"); prog=\$(sed -n '/^c:\$/{n;p;}' "\$last")
echo "program: \$prog" >> "$W/dosbox.calls"; echo "lib: \${LD_LIBRARY_PATH:-mesa}" >> "$W/dosbox.calls"
case \${LD_LIBRARY_PATH:-} in *gpu/lib*) h=100;; *) h=95; echo "ALSA: underrun occurred";; esac
echo "SDL: renderer opengles2"
cat > "\$c/IOCHECK.TXT" <<T
ansiapps IO Checker for DOS
Processor, 486-class: 8000 cycles
mixing by the program (calculated, not played): 432 voices at 22050 Hz
level                    voices timbres card_Hz moving clock frames  verdict
UltraSound 14                14      14   44100  14/14  100%     70  kept up
UltraSound 32                32      32   19293  32/32   \$h%     61  kept up
US 32 + FM 18 + PCM          51      51   19293  32/32   \$h%     55  kept up
most kept up: US 32 + FM 18 + PCM = 51 voices and as many timbres at once
T
EOF
chmod +x "$B"/* "$W/dosbox"
printf 'fake IO Checker\n' > "$R/roms/DOS/IOCHECK/IOCHECK.EXE"; printf 'ansiapps IO Checker for DOS\n' > "$R/roms/DOS/IOCHECK/README.TXT"
LM=$R/boot/pockette/libmali; mkdir -p "$LM"; printf 'not really libmali\n' > "$LM/libmali-bifrost-g31-g29p1.so"; : > "$LM/SOURCE.txt"
FS=$(wc -c < "$LM/libmali-bifrost-g31-g29p1.so" | tr -d ' '); FH=$( (sha256sum "$LM/libmali-bifrost-g31-g29p1.so" 2>/dev/null || shasum -a 256 "$LM/libmali-bifrost-g31-g29p1.so") | cut -d' ' -f1)
export POCKETTE_MIDIDOS="$W/no-mididos"   # an image without mididos, until the tests at the end
export PATH="$OV/usr/bin:$B:$PATH" PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" PK_GPU_NAP=0.01 PK_DOS_SAMPLE=0.2 PK_GPU_PIN="$FS $FH" POCKETTE_DOSBOX="$W/dosbox" TMPDIR="$W"
dc() { $SH "$OV/usr/bin/pockette-dos-check" "$@"; }
drv() { $SH "$OV/usr/bin/pockette-gpu" status 2>/dev/null | sed -n 's/^driver: //p'; }

$SH "$OV/usr/bin/pockette-gpu" use mali >/dev/null 2>&1
f=$(dc --out "$W/out" 2>"$W/dc.log")
chk "dos-check-1.txt written" "[ \"$f\" = $W/out/dos-check-1.txt ] && [ -r \"$f\" ]"
chk "IO Checker's self-run reached DOSBox (IOCHECK /A), once a driver" "[ \$(grep -c '^program: IOCHECK /A$' $W/dosbox.calls) -eq 2 ]"
chk "Panfrost ran on Mesa, Arm's driver on its library folder" "grep -q '^lib: mesa$' $W/dosbox.calls && grep -q '^lib: .*run/pockette/gpu/lib' $W/dosbox.calls"
chk "both runs passed and kept IOCHECK.TXT" "grep -q '^panfrost	run	PASS' $f && grep -q '^mali	run	PASS' $f && [ -r $W/out/dos-check-1/panfrost-IOCHECK.TXT ] && [ -r $W/out/dos-check-1/mali-IOCHECK.TXT ]"
chk "the table: Panfrost late on the heavy load, Arm's driver kept" "grep -q '^US 32 + FM 18 + PCM .*95% *55 fps LATE .*100% *55 fps kept' $f"
chk "the verdicts count kept loads" "grep -q '^panfrost: 1 of 3 loads kept up' $f && grep -q '^mali: 3 of 3 loads kept up' $f"
chk "underruns counted from the DOSBox log" "grep -q '^panfrost	underruns	INFO	1$' $f && grep -q '^mali	underruns	INFO	0$' $f"
chk "battery draw from rk817-battery's averages" "grep -q '^panfrost	battery	INFO	1.90 W mean' $f"
chk "IO Checker's own lines are kept" "grep -q '^mali	iocheck	INFO	most kept up' $f"
chk "the DOSBox version and IO Checker's folder are named" "grep -q '^dosbox: dosbox-staging 0.81.2' $f && grep -q '^io checker: .*/roms/DOS/IOCHECK' $f"
chk "the driver that ran before (mali) is put back" "[ \"\$(drv)\" = mali ]"
chk "the runs used the performance governor, and schedutil is put back" "grep -q '^cpu: governor performance for the runs (schedutil before and after)' $f && [ \"\$(cat $R/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor)\" = schedutil ]"
printf STALE > "$R/roms/DOS/IOCHECK/IOCHECK.TXT"; printf '#!/bin/sh\n[ "$1" = --version ] && echo v\nexit 0\n' > "$W/dosbox.quiet"; chmod +x "$W/dosbox.quiet"
fq=$(POCKETTE_DOSBOX="$W/dosbox.quiet" dc --out "$W/outq" --driver panfrost 2>/dev/null)
chk "an IOCHECK.TXT left from an earlier run is removed first, not read" "grep -q 'IOCHECK.TXT missing' $fq && ! grep -q STALE $W/outq/dos-check-1/* 2>/dev/null"
: > "$W/dosbox.calls"; f2=$(dc --out "$W/out" --driver panfrost 2>/dev/null)
chk "--driver panfrost runs one" "[ \"$f2\" = $W/out/dos-check-2.txt ] && [ \$(grep -c '^program:' $W/dosbox.calls) -eq 1 ] && ! grep -q '^mali	run' $f2"
chk "no Arm's driver on the card: Panfrost only, and it says why" "rm -f $LM/SOURCE.txt; f3=\$(dc --out $W/out 2>/dev/null) && ! grep -q '^mali	run' \$f3 && grep -q '^drivers: panfrost (Arm.s driver: incomplete)' \$f3"
# IO Checker on BOOT instead of the games card
mkdir -p "$R/boot/pockette/dos"; mv "$R/roms/DOS/IOCHECK" "$R/boot/pockette/dos/"
chk "IO Checker on BOOT (pockette/dos/IOCHECK) is found" "f4=\$(dc --out $W/out --driver panfrost 2>/dev/null) && grep -q '^io checker: .*/boot/pockette/dos/IOCHECK' \$f4"
rm -rf "$R/boot/pockette/dos/IOCHECK"
chk "no IO Checker: refused with where to put it" "! dc --out $W/out 2>$W/e1 && grep -q 'copy its IOCHECK folder to DOS/ on the games card' $W/e1"
chk "a DOSBox that never writes IOCHECK.TXT is a FAIL, not a table" "mkdir -p $R/roms/DOS/IOCHECK && cp $W/dosbox $W/dosbox.real && printf '#!/bin/sh\nexit 3\n' > $W/dosbox && printf x > $R/roms/DOS/IOCHECK/IOCHECK.EXE && f5=\$(dc --out $W/out --driver panfrost 2>/dev/null) && grep -q '^panfrost	run	FAIL	exit 3, .*IOCHECK.TXT missing' \$f5; cp $W/dosbox.real $W/dosbox"

mkdir -p "$W/out/dos-check-9"; f9=$(dc --out "$W/out" --driver panfrost 2>/dev/null); rm -rf "$W/out/dos-check-9" "$W/out/dos-check-10"*
chk "a folder left by a check that froze is not reused" "[ \"$f9\" != $W/out/dos-check-9.txt ] && [ -n \"$f9\" ]"
# the Clock check (docs/CLOCK.md): --mhz runs one a clock on a fake cpufreq with boost entries; the fake DOSBox keeps up better the higher
# the cap (93, 97, 99 % on the heavy loads) and leaves the SoC hotter, so the cool-down between runs has something to wait for
C=$R/sys/devices/system/cpu/cpu0/cpufreq; BST=$R/sys/devices/system/cpu/cpufreq/boost; TZ=$R/sys/class/thermal/thermal_zone0/temp
mkdir -p "$R/sys/devices/system/cpu/cpufreq" "${TZ%/temp}"
echo 600000 816000 1008000 1200000 1296000 > "$C/scaling_available_frequencies"; echo 1416000 1512000 > "$C/scaling_boost_frequencies"
echo 0 > "$BST"; echo 1296000 > "$C/scaling_max_freq"; echo 1296000 > "$C/scaling_cur_freq"; echo 50000 > "$TZ"
cat > "$W/dosbox.clock" <<EOF
#!/bin/sh
[ "\$1" = --version ] && { echo "dosbox-staging 0.81.2 (fake)"; exit 0; }
last=; while [ \$# -gt 0 ]; do [ "\$1" = -conf ] && last=\$2; shift; done
c=\$(sed -n 's/^mount c "\\(.*\\)"\$/\\1/p' "\$last")
mx=\$(cat "$C/scaling_max_freq"); echo "\$mx \$(cat "$BST") \$(cat "$C/scaling_governor")" >> "$W/clock.calls"
cp "$C/scaling_max_freq" "$C/scaling_cur_freq"; sleep 0.5; echo 60000 > "$TZ"
case \$mx in 1296000) h=93;; 1416000) h=97;; *) h=99;; esac
cat > "\$c/IOCHECK.TXT" <<T
level                    voices timbres card_Hz moving clock frames  verdict
UltraSound 14                14      14   44100  14/14  100%     70  kept up
US 32 + FM 18 + PCM          51      51   19293  32/32   \$h%     55  kept up
T
EOF
echo "opted in (test)" > "$R/boot/pockette/cpu-overvolt.txt"   # 1512 is over-volted: in the tops only with the opt-in
chmod +x "$W/dosbox.clock"; mkdir -p "$R/roms/DOS/IOCHECK"; printf x > "$R/roms/DOS/IOCHECK/IOCHECK.EXE"; : > "$W/clock.calls"
fc=$(POCKETTE_DOSBOX="$W/dosbox.clock" PK_DOS_COOL=2 PK_DOS_COOL_STEP=1 dc --out "$W/outc" --driver panfrost --mhz tops 2>"$W/dcc.log")
chk "--mhz tops: a run at 1296, 1416 and 1512, lowest first, under performance" "[ \"\$(cut -d' ' -f1 $W/clock.calls | tr '\n' ' ')\" = '1296000 1416000 1512000 ' ] && ! grep -qv ' performance\$' $W/clock.calls"
chk "boost on only for the boost clocks" "[ \"\$(cut -d' ' -f2 $W/clock.calls | tr '\n' ' ')\" = '0 1 1 ' ]"
chk "each run labelled with its clock, and passed" "grep -q '^panfrost@1296	run	PASS' $fc && grep -q '^panfrost@1416	run	PASS' $fc && grep -q '^panfrost@1512	run	PASS' $fc"
chk "the wide table has a column a run" "grep -q '^load  *panfrost@1296  *panfrost@1416  *panfrost@1512' $fc && grep -q '^US 32 + FM 18 + PCM .*93% .*LATE .*97% .*kept .*99% .*kept' $fc"
chk "the narrow table: clocks, % with late marked, kept counts, lowest clock, peak heat" "grep -q '^MHz  *1296  *1416  *1512\$' $fc && grep -q '^US 32 + FM 18 + P  *93\\*  *97  *99 \$' $fc && grep -q '^kept up  *1/2  *2/2  *2/2\$' $fc && grep -E -q '^lowest MHz( +[0-9]+){3}\$' $fc && grep -E -q '^peak C( +[0-9]+){3}\$' $fc && grep -E -q '^watts( +1.90){3}\$' $fc"
chk "it waited to cool between clocks, and said so" "grep -q '^panfrost@1416	cooled	INFO	waited 2 s, 60 C to 60 C (first run started at 50 C)' $fc && [ \$(grep -c '	cooled	' $fc) -eq 2 ]"
chk "steps on the card as they happen: each clock set, each run's end, the cooling, done" "S=$W/outc/dos-check-1/steps.txt; grep -q 'panfrost@1512: setting 1512 MHz' \$S && grep -q 'panfrost@1416: IO Checker ended (0)' \$S && grep -q 'cooling before panfrost@1512' \$S && grep -q ': done; schedutil, 1296 MHz at most, boost off' \$S"
chk "each run's samples and the results so far kept beside them" "[ -s $W/outc/dos-check-1/panfrost@1416-samples.txt ] && grep -q '^panfrost@1512	run	PASS' $W/outc/dos-check-1/results.txt"
chk "the governor, boost and cap put back" "[ \"\$(cat $C/scaling_governor)\" = schedutil ] && [ \"\$(cat $BST)\" = 0 ] && [ \"\$(cat $C/scaling_max_freq)\" = 1296000 ] && grep -q '^cpu: governor performance for the runs (schedutil before and after), at 1296, 1416, 1512 MHz' $fc"
: > "$W/clock.calls"; echo 50000 > "$TZ"
# --mhz untested (the menu's Clock check): combinations that finished before are not run again
pl() { dc --out "$W/outc" --driver panfrost --mhz untested --plan 2>/dev/null; }
chk "after a full run, the plan: nothing to test, all three proven at the loader's DDR" "pl | grep -q '^to test: none' && pl | grep -q '^proven: 1296 1416 1512 ' && pl | grep -q '^ddr: loader'"
chk "the plan writes nothing" "[ ! -e $W/outc/dos-check-2.txt ] && [ ! -d $W/outc/dos-check-2 ]"
chk "nothing to test: the check says so and stops (exit 3) before any run" ": > $W/clock.calls; ! POCKETTE_DOSBOX=$W/dosbox.clock dc --out $W/outc --driver panfrost --mhz untested 2>$W/e4; [ \$? -eq 0 ] || grep -q 'already proven' $W/e4 && [ ! -s $W/clock.calls ]"
mkdir -p "$R/sys/class/devfreq/dmc"; echo 528000000 > "$R/sys/class/devfreq/dmc/cur_freq"
chk "the DDR at 528 MHz: every combination is new again" "pl | grep -q '^to test: 1296 1416 1512' && pl | grep -q '^ddr: 528'"
rm -rf "$R/sys/class/devfreq/dmc"
grep -v '^panfrost@1512	' "$W/outc/dos-check-1/results.txt" | grep -v '	ddr	' > "$W/outc/dos-check-1/results.n"; mv "$W/outc/dos-check-1/results.n" "$W/outc/dos-check-1/results.txt"
chk "results from before the ddr line count as the loader's DDR; only 1512 left" "pl | grep -q '^to test: 1512\$' && pl | grep -q '^proven: 1296 1416 '"
: > "$W/clock.calls"; echo 50000 > "$TZ"
fu=$(POCKETTE_DOSBOX="$W/dosbox.clock" PK_DOS_COOL=0 dc --out "$W/outc" --driver panfrost --mhz untested 2>/dev/null)
chk "one untested clock: only it runs, labelled with its clock, the proven ones named" "[ \"\$(cut -d' ' -f1 $W/clock.calls)\" = 1512000 ] && grep -q '^panfrost@1512	run	PASS' $fu && grep -q '^panfrost@1512	ddr	INFO	loader' $fu && grep -q '^proven before, not run again: 1296 1416 MHz (DDR loader)' $fu"
chk "and once it passed, nothing is left" "pl | grep -q '^to test: none'"
rm -f "$R/boot/pockette/cpu-overvolt.txt"; : > "$W/clock.calls"
fo=$(POCKETTE_DOSBOX="$W/dosbox.clock" PK_DOS_COOL=0 dc --out "$W/outc" --driver panfrost --mhz tops 2>/dev/null)
chk "without the over-volt opt-in, tops is 1296 and 1416 only" "[ \"\$(cut -d' ' -f1 $W/clock.calls | tr '\n' ' ')\" = '1296000 1416000 ' ]"
chk "and --mhz 1512 is refused before any run" "! POCKETTE_DOSBOX=$W/dosbox.clock dc --out $W/outc --driver panfrost --mhz 1512 2>$W/e3 && grep -q '1512 MHz is over-volted' $W/e3"
: > "$W/clock.calls"
chk "--mhz with a clock the kernel does not offer is refused before any run" "! POCKETTE_DOSBOX=$W/dosbox.clock dc --out $W/outc --driver panfrost --mhz '1296 1600' 2>$W/e2 && grep -q '1600 MHz is not in this kernel' $W/e2 && [ ! -s $W/clock.calls ]"
echo 1416 > "$R/boot/pockette/game-mhz.txt"
fg=$(POCKETTE_DOSBOX="$W/dosbox.clock" dc --out "$W/outc" --driver panfrost 2>/dev/null)
chk "no --mhz: the game clock (game-mhz.txt) for its one run, labelled by driver alone" "[ \"\$(cat $W/clock.calls)\" = '1416000 1 performance' ] && grep -q '^panfrost	run	PASS' $fg && [ \"\$(cat $BST)\" = 0 ]"
rm -f "$R/boot/pockette/game-mhz.txt" "$C/scaling_boost_frequencies" "$BST"; : > "$W/clock.calls"
fk=$(POCKETTE_DOSBOX="$W/dosbox.clock" dc --out "$W/outc" --driver panfrost --mhz tops 2>/dev/null)
chk "a kernel without boost clocks: tops is 1296 alone, one run, labelled with its clock" "[ \"\$(cat $W/clock.calls)\" = '1296000  performance' ] && grep -q '^panfrost@1296	run	PASS' $fk && grep -q 'boost: not offered' $fk"

# the menu's DOS prompt (pockette-run-dos --shell): the same runtime settings as the check, C: and D: mounted, AUTOEXEC.BAT called, no EXIT
cat > "$W/dosbox.shell" <<EOF
#!/bin/sh
[ "\$1" = --version ] && { echo v; exit 0; }
for a; do case \$a in *.conf) cat "\$a" >> "$W/shell.confs";; esac; done
echo "keymaps: \${R3I6NOS_KEYMAPS:-none} pad: \${R3I6NOS_PAD:-}" >> "$W/shell.env"
EOF
chmod +x "$W/dosbox.shell"; mkdir -p "$W/C" "$W/D"; : > "$W/shell.confs"
POCKETTE_DOSBOX="$W/dosbox.shell" bash "$OV/usr/bin/pockette-run-dos" --shell "$W/C" "$W/D" > "$W/shell.out" 2>&1
chk "DOS prompt: C: and D: mounted, C:\\AUTOEXEC.BAT called, no exit" "grep -q 'mount c \"$W/C\"' $W/shell.confs && grep -q 'mount d \"$W/D\"' $W/shell.confs && grep -q 'call c:.autoexec.bat' $W/shell.confs && ! grep -q '^exit' $W/shell.confs"
chk "DOS prompt: the person's keymaps are D:\\KEYMAPS (made), handed to DOSBox as R3I6NOS_KEYMAPS" "[ -d $W/D/KEYMAPS ] && grep -q 'keymaps: $W/D/KEYMAPS pad: 1' $W/shell.env"
mkdir -p "$W/G"; printf 'GAME.EXE\n' > "$W/G/r3i6nos-run.txt"; : > "$W/G/GAME.EXE"; : > "$W/shell.env"
POCKETTE_DOS_KEYMAPS="$W/KM" POCKETTE_DOSBOX="$W/dosbox.shell" bash "$OV/usr/bin/pockette-run-dos" "$W/G" > /dev/null 2>&1
chk "a DOS program: its keymaps folder comes from pockette-run-game (POCKETTE_DOS_KEYMAPS), made if missing" "[ -d $W/KM ] && grep -q 'keymaps: $W/KM pad: 1' $W/shell.env"
chk "DOS prompt: the DOS check's runtime settings (S3, 16 MB, dynamic, 8000 cycles, SB16 fast OPL, GUS, covox, LFN, partial upload)" "grep -q 'machine = svga_s3' $W/shell.confs && grep -q 'memsize = 16' $W/shell.confs && grep -q 'core = dynamic' $W/shell.confs && grep -q 'cycles = 8000' $W/shell.confs && grep -q 'r3_fast_opl = true' $W/shell.confs && grep -q 'gus = true' $W/shell.confs && grep -q 'lpt_dac = covox' $W/shell.confs && grep -q 'r3_lfn = true' $W/shell.confs && grep -q 'r3_partial_upload = true' $W/shell.confs"
printf '[cpu]\ncycles = 12000\n' > "$W/C/r3i6nos-dos.conf"; : > "$W/shell.confs"
POCKETTE_DOSBOX="$W/dosbox.shell" bash "$OV/usr/bin/pockette-run-dos" --shell "$W/C" "$W/D" > /dev/null 2>&1
chk "DOS prompt: DOSBOOT's r3i6nos-dos.conf is read after the runtime's" "grep -q 'cycles = 12000' $W/shell.confs"
chk "DOS prompt: a missing D: folder is refused" "! POCKETTE_DOSBOX=$W/dosbox.shell bash $OV/usr/bin/pockette-run-dos --shell $W/C $W/nope 2>/dev/null"

# DOSBox runs flat out (2026-12-10): Panfrost, the performance governor at the top CPU clock, the DDR at the top of its table; all put back after
echo "1296000 1416000" > "$C/scaling_boost_frequencies"; echo "600000 816000 1008000 1200000 1296000" > "$C/scaling_available_frequencies"
echo 0 > "$BST"; echo schedutil > "$C/scaling_governor"; echo 1296000 > "$C/scaling_max_freq"
DM=$R/sys/class/devfreq/dmc; mkdir -p "$DM"; echo "332000000 528000000" > "$DM/available_frequencies"; echo 528000000 > "$DM/max_freq"
echo 332000000 > "$DM/min_freq"; echo 528000000 > "$DM/cur_freq"; echo performance > "$DM/governor"
cat > "$W/dosbox.perf" <<EOF
#!/bin/sh
[ "\$1" = --version ] && { echo v; exit 0; }
echo "\$(cat $C/scaling_governor) \$(cat $C/scaling_max_freq) \$(cat $BST) \$(cat $DM/min_freq 2>/dev/null)" > "$W/perf.during"
$SH "$OV/usr/bin/pockette-gpu" status 2>/dev/null | sed -n 's/^driver: //p' >> "$W/perf.during"
EOF
chmod +x "$W/dosbox.perf"
: > "$LM/SOURCE.txt"; $SH "$OV/usr/bin/pockette-gpu" use mali >/dev/null 2>&1
POCKETTE_DOSBOX="$W/dosbox.perf" bash "$OV/usr/bin/pockette-run-dos" --shell "$W/C" "$W/D" > "$W/perf.out" 2>&1
chk "DOS runs at the top: performance governor, 1416 MHz with boost on, DDR min raised to 528, on Panfrost" "[ \"\$(head -n 1 $W/perf.during)\" = 'performance 1416000 1 528000000' ] && [ \"\$(tail -n 1 $W/perf.during)\" = panfrost ]"
chk "and afterwards: governor, cap, boost, DDR min and the Mali driver are back" "[ \"\$(cat $C/scaling_governor)\" = schedutil ] && [ \"\$(cat $C/scaling_max_freq)\" = 1296000 ] && [ \"\$(cat $BST)\" = 0 ] && [ \"\$(cat $DM/min_freq)\" = 332000000 ] && [ \"\$(drv)\" = mali ]"
chk "it says what it set" "grep -q 'switched to Panfrost' $W/perf.out && grep -q 'memory clock 528 MHz' $W/perf.out && grep -q '1416 MHz at most' $W/perf.out"
POCKETTE_DOS_PERF=keep POCKETTE_DOSBOX="$W/dosbox.perf" bash "$OV/usr/bin/pockette-run-dos" --shell "$W/C" "$W/D" > /dev/null 2>&1
chk "POCKETTE_DOS_PERF=keep (the DOS check's own runs) leaves governor, clock and driver alone" "[ \"\$(head -n 1 $W/perf.during | cut -d' ' -f1-3)\" = 'schedutil 1296000 0' ] && [ \"\$(tail -n 1 $W/perf.during)\" = mali ]"
rm -rf "$DM"
POCKETTE_DOSBOX="$W/dosbox.perf" bash "$OV/usr/bin/pockette-run-dos" --shell "$W/C" "$W/D" > "$W/perf.out" 2>&1
chk "no DDR clock driver: it says so and carries on" "grep -q 'no memory clock driver' $W/perf.out && [ \"\$(head -n 1 $W/perf.during | cut -d' ' -f1-2)\" = 'performance 1416000' ]"
$SH "$OV/usr/bin/pockette-gpu" use panfrost >/dev/null 2>&1

# cores to try (pockette/dos-pin-cores on BOOT): the emulator through taskset, interrupts on core 0, put back after
mkdir -p "$R/proc/irq/30" "$R/proc/irq/31" "$R/boot/pockette"; echo f > "$R/proc/irq/30/smp_affinity"; echo f > "$R/proc/irq/31/smp_affinity"
cat > "$B/taskset" <<EOF
#!/bin/sh
echo "taskset \$1" >> "$W/taskset.log"; shift; exec "\$@"
EOF
chmod +x "$B/taskset"; rm -f "$W/taskset.log"
cat > "$W/dosbox.pin" <<EOF
#!/bin/sh
[ "\$1" = --version ] && { echo v; exit 0; }
cat "$R/proc/irq/30/smp_affinity" > "$W/irq.during"
EOF
chmod +x "$W/dosbox.pin"
POCKETTE_DOSBOX="$W/dosbox.pin" bash "$OV/usr/bin/pockette-run-dos" --shell "$W/C" "$W/D" > /dev/null 2>&1
chk "without the file nothing is pinned" "[ ! -e $W/taskset.log ] && [ \"\$(cat $W/irq.during)\" = f ]"
: > "$R/boot/pockette/dos-pin-cores"
POCKETTE_DOSBOX="$W/dosbox.pin" bash "$OV/usr/bin/pockette-run-dos" --shell "$W/C" "$W/D" > "$W/pin.out" 2>&1
chk "with it: the emulator on cores 1-3, the interrupts on core 0" "grep -q 'taskset 0xe' $W/taskset.log && [ \"\$(cat $W/irq.during)\" = 1 ] && grep -q '2 interrupts moved' $W/pin.out"
chk "and the interrupts are put back" "[ \"\$(cat $R/proc/irq/30/smp_affinity)\" = f ] && [ \"\$(cat $R/proc/irq/31/smp_affinity)\" = f ]"
rm -f "$R/boot/pockette/dos-pin-cores" "$B/taskset"

# mididos beside DOSBox Staging (--engine): its fake keeps up on every load, Staging's does not, so the two columns differ
cat > "$W/mididos" <<'EOF'
#!/bin/sh
[ "$1" = --version ] && { echo "mididos 0.1.0 (fake)"; exit 0; }
[ $# -eq 1 ] || { echo "mididos takes one conf file" >&2; exit 2; }
cp "$1" "$FAKE/mididos.conf.seen"; echo mididos >> "$FAKE/engine.calls"
c=$(sed -n 's/^mount c "\(.*\)"$/\1/p' "$1")
echo "mididos: renderer opengles2 (SDL video driver kmsdrm)" >&2
echo "mididos: sound underrun 1" >&2; echo "mididos: sound underrun 2" >&2
echo "mididos: ended after 1 s: 70 frames (70.0 a second), 70 shown, 480 rows uploaded, ${FAKE_UNDERRUNS:-772} sound underruns, 0 samples dropped" >&2
cat > "$c/IOCHECK.TXT" <<T
level                    voices timbres card_Hz moving clock frames  verdict
UltraSound 14                14      14   44100  14/14  100%     70  kept up
US 32 + FM 18 + PCM          51      51   19293  32/32   99%     55  kept up
T
EOF
cat > "$W/dosbox.eng" <<'EOF'
#!/bin/sh
[ "$1" = --version ] && { echo "dosbox-staging 0.81.2 (fake)"; exit 0; }
echo staging >> "$FAKE/engine.calls"
for a; do case $a in */runtime.conf) cp "$a" "$FAKE/staging.conf.seen";; */start.conf) c=$(sed -n 's/^mount c "\(.*\)"$/\1/p' "$a");; esac; done
cat > "$c/IOCHECK.TXT" <<T
level                    voices timbres card_Hz moving clock frames  verdict
UltraSound 14                14      14   44100  14/14  100%     70  kept up
US 32 + FM 18 + PCM          51      51   19293  32/32   91%     55  too slow
T
EOF
chmod +x "$W/mididos" "$W/dosbox.eng"; mkdir -p "$R/roms/DOS/IOCHECK"; printf x > "$R/roms/DOS/IOCHECK/IOCHECK.EXE"; : > "$W/engine.calls"
export FAKE="$W"
fe=$(POCKETTE_MIDIDOS="$W/mididos" POCKETTE_DOSBOX="$W/dosbox.eng" PK_DOS_COOL=0 dc --out "$W/oute" --driver panfrost 2>"$W/eng.log")
chk "with mididos in the image the check runs both, Staging first" "[ \"\$(tr '\n' ' ' < $W/engine.calls)\" = 'staging mididos ' ]"
chk "each engine's run passed, with its own IOCHECK.TXT" "grep -q '^staging	run	PASS' $fe && grep -q '^mididos	run	PASS' $fe && [ -r $W/oute/dos-check-1/staging-IOCHECK.TXT ] && [ -r $W/oute/dos-check-1/mididos-IOCHECK.TXT ]"
chk "the table puts them side by side" "grep -q '^load  *staging  *mididos' $fe && grep -q '^US 32 + FM 18 + PCM .*91% .*LATE .*99% .*kept' $fe && grep -q '^staging: 1 of 2 loads kept up' $fe && grep -q '^mididos: 2 of 2 loads kept up' $fe"
chk "the narrow table for the menu" "grep -q '^== compare' $fe && grep -q '^run  *staging  *mididos\$' $fe && grep -q '^US 32 + FM 18 + P  *91\*  *99 \$' $fe && grep -q '^kept up  *1/2  *2/2\$' $fe"
chk "the narrow table fits the menu's 48 columns" "[ \$(sed -n '/^== compare/,/^(\*/p' $fe | sed '1d' | awk '{ if (length > m) m = length } END { print m }') -le 48 ]"
chk "mididos's underruns come from its last line (it logs only the first 200)" "grep -q '^mididos	underruns	INFO	772\$' $fe"
chk "both versions named, and what is and is not the same" "grep -q '^mididos: mididos 0.1.0' $fe && grep -q '^dosbox: dosbox-staging' $fe && grep -q '^the same for both: ' $fe && grep -q '^not the same: ' $fe"
val() { sed -n "s/^$2 *= *//p" "$1" | head -n 1; }
same=1; for k in machine memsize core sbtype sbbase irq dma hdma oplmode gus gusbase gusirq gusdma ultradir; do
  if [ -z "$(val "$W/staging.conf.seen" $k)" ] || [ "$(val "$W/staging.conf.seen" $k)" != "$(val "$W/mididos.conf.seen" $k)" ]; then same=0; echo "     differs: $k"; fi
done
chk "both engines are given the same emulated machine" "[ $same = 1 ]"
chk "8000 cycles each, DBOPL and the printer-port DAC in each one's words" "grep -q '^cycles = 8000\$' $W/staging.conf.seen && grep -q '^cycles = fixed 8000\$' $W/mididos.conf.seen && grep -q '^r3_fast_opl = true' $W/staging.conf.seen && grep -q '^oplemu = default' $W/mididos.conf.seen && grep -q '^disney = true' $W/mididos.conf.seen"
chk "mididos gets one file ending in the self-run and exit" "grep -q '^IOCHECK /A\$' $W/mididos.conf.seen && grep -q '^exit\$' $W/mididos.conf.seen"
# the sampler against a /proc as the kernel writes it: a stat line (user 400 and system 100 ticks gained over a 10 s run, and a large
# child time that must not count) and a status with a tab after VmHWM:
mkdir -p "$R/proc/4242/task/4242"; echo mididos > "$R/proc/4242/comm"; printf 'Name:\tmididos\nVmHWM:\t   54321 kB\n' > "$R/proc/4242/status"
cat > "$W/mididos.busy" <<'EOF'
#!/bin/sh
[ "$1" = --version ] && { echo v; exit 0; }
st() { echo "4242 (mididos) S 1 1 1 0 -1 4194304 10 0 0 0 $1 $2 9999 9999 20 0 1 0 100 0 0" > "$PK_ROOT/proc/4242/task/4242/stat"; }
echo "100.00 50.00" > "$PK_ROOT/proc/uptime"; st 1000 200; sleep 1.5; st 1400 300; sleep 1.5; echo "110.00 50.00" > "$PK_ROOT/proc/uptime"
EOF
chmod +x "$W/mididos.busy"; st0="4242 (mididos) S 1 1 1 0 -1 4194304 10 0 0 0 1000 200 9999 9999 20 0 1 0 100 0 0"; echo "$st0" > "$R/proc/4242/task/4242/stat"
fb=$(POCKETTE_MIDIDOS="$W/mididos.busy" dc --out "$W/outb" --driver panfrost --engine mididos 2>/dev/null)
chk "CPU is user plus system time: 500 ticks in 10 s is 50 % of one core" "grep -q '^mididos	cpu total	INFO	50% of one core, all threads' $fb && grep -q '^mididos	cpu	INFO	mididos 50%' $fb"
chk "peak memory is read past the tab" "grep -q '^mididos	memory peak	INFO	54321 kB' $fb"
rm -rf "$R/proc/4242"; echo "100.00 50.00" > "$R/proc/uptime"
: > "$W/engine.calls"; fm=$(POCKETTE_MIDIDOS="$W/mididos" PK_DOS_COOL=0 dc --out "$W/oute" --driver panfrost --engine mididos 2>/dev/null)
chk "--engine mididos runs it alone" "[ \"\$(cat $W/engine.calls)\" = mididos ] && grep -q '^mididos	run	PASS' $fm"
chk "--engine mididos without it in the image is refused" "! dc --out $W/oute --engine mididos 2>$W/e5 && grep -q 'mididos is not in this image' $W/e5"
chk "--mhz untested stays DOSBox Staging's" "! POCKETTE_MIDIDOS=$W/mididos dc --out $W/oute --mhz untested --engine both 2>$W/e6 && grep -q 'for DOSBox Staging only' $W/e6"
# which engine a program gets when nobody names one
printf '#!/bin/sh\necho staging-engine\n' > "$W/which.dosbox"; printf '#!/bin/sh\necho mididos-engine\n' > "$W/which.mididos"
chmod +x "$W/which.dosbox" "$W/which.mididos"; mkdir -p "$W/P" "$W/Q"; : > "$W/P/RUN.BAT"; : > "$W/Q/RUN.BAT"; printf 'Staging\r\n' > "$W/Q/pockette-engine.txt"
which_engine() { env -u POCKETTE_DOS_ENGINE POCKETTE_DOSBOX="$W/which.dosbox" POCKETTE_MIDIDOS="${2:-$W/which.mididos}" POCKETTE_DOS_PERF=keep bash "$OV/usr/bin/pockette-run-dos" "$1" 2>/dev/null | grep -- '-engine$'; }
chk "mididos is the default when the image has it" "[ \"\$(which_engine $W/P)\" = mididos-engine ]"
chk "a folder's pockette-engine.txt asks for Staging (DOS line ends, any case)" "[ \"\$(which_engine $W/Q)\" = staging-engine ]"
chk "an image without mididos runs Staging" "[ \"\$(which_engine $W/P $W/no-mididos)\" = staging-engine ]"

[ $fail = 0 ] && echo "all passed ($SH)" || echo "SOME FAILED ($SH)"
exit $fail
