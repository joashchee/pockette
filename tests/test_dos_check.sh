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

[ $fail = 0 ] && echo "all passed ($SH)" || echo "SOME FAILED ($SH)"
exit $fail
