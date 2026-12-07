#!/bin/sh
# Tests pockette-gpu (the GPU switch, docs/GPU-SWITCH.md) against a fake root: fake modprobe, rmmod and kmscube, a small fake "Arm driver"
# with its pin overridden. Checks the switch both ways, the refusals (no driver on the card, incomplete, wrong hash, GPU in use, kbase that
# does not bind), the boot choice and its fallback toast, the env a GL program gets, compare's file, S05modules skipping [gpu] lines, and that
# the image's pin equals the installer's. Says nothing about a real R36S: kbase and libmali have never run on one.
# usage: sh tests/test_gpu.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); OV="$REPO/image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-gpu.XXXXXX") || exit 1; trap 'kill $RDR 2>/dev/null; rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
R=$W/root; B=$W/bin; mkdir -p "$R/boot" "$R/run" "$R/proc" "$R/dev" "$R/etc" "$R/usr/lib" "$B" "$W/out"
: > "$R/proc/modules"; : > "$R/usr/lib/libEGL.so.1"; echo 0.0.0-test > "$R/etc/pockette-version"
printf 'cpu  100 0 100 800 0 0 0 0 0 0\n' > "$R/proc/stat"
mkdir -p "$R/sys/class/power_supply/rk817-battery"; echo Battery > "$R/sys/class/power_supply/rk817-battery/type"; echo Discharging > "$R/sys/class/power_supply/rk817-battery/status"
echo -1000000 > "$R/sys/class/power_supply/rk817-battery/current_avg"; echo 3700000 > "$R/sys/class/power_supply/rk817-battery/voltage_avg"

# fakes: modprobe and rmmod keep $R/proc/modules and make the device each driver gives; FAKE_BUSY makes rmmod refuse, FAKE_NODEV a driver that binds nothing
cat > "$B/modprobe" <<EOF
#!/bin/sh
echo "\$*" >> "$W/modprobe.log"
m=\$1; [ "\$m" = -b ] && m=\$2
grep -q "^\$m " "$R/proc/modules" || echo "\$m 100 0 - Live 0x0" >> "$R/proc/modules"
[ "\${FAKE_NODEV:-}" = "\$m" ] && exit 0
case \$m in panfrost) mkdir -p "$R/sys/bus/platform/drivers/panfrost" && : > "$R/sys/bus/platform/drivers/panfrost/ff400000.gpu";; mali_kbase) : > "$R/dev/mali0";; esac
exit 0
EOF
cat > "$B/rmmod" <<EOF
#!/bin/sh
[ "\${FAKE_BUSY:-}" = "\$1" ] && { echo "rmmod: \$1 is in use" >&2; exit 1; }
grep -v "^\$1 " "$R/proc/modules" > "$R/proc/modules.n"; mv "$R/proc/modules.n" "$R/proc/modules"
case \$1 in panfrost) rm -f "$R/sys/bus/platform/drivers/panfrost/ff400000.gpu";; mali_kbase) rm -f "$R/dev/mali0";; esac
exit 0
EOF
# kmscube: 150 fps on Mesa, 200 fps when LD_LIBRARY_PATH points at the switch's libmali folder (and that folder's libEGL is a link to the driver)
cat > "$B/kmscube" <<EOF
#!/bin/sh
c=0; off=0; v=; d=; while [ \$# -gt 0 ]; do case \$1 in -c) c=\$2;; -O) off=1;; -v) v=\$2;; -D) d=\$2;; esac; shift; done
# as the real one: off screen needs a size; standard input that is readable (like /dev/null) stops it at once
[ \$off = 1 ] && [ -z "\$v" ] && { echo "failed to initialize offscreen DRM"; exit 255; }
[ \$off = 1 ] && [ "\$d" != /dev/dri/card0 ] && { echo "no drm device found!"; exit 255; }
if read -t 0 _x 2>/dev/null || [ ! -p /dev/stdin ]; then echo "user interrupted!"; exit 0; fi
echo '  renderer: "fake-'\${LD_LIBRARY_PATH:+mali}'"'
case \${LD_LIBRARY_PATH:-} in *run/pockette/gpu/lib*) [ -n "\${FAKE_MALI_GBM_FAIL:-}" ] && { echo "failed to initialize GBM"; exit 255; }; [ -L "\${LD_LIBRARY_PATH%%:*}/libEGL.so.1" ] || { echo "no libEGL" >&2; exit 1; }; f=200;; *) f=150;; esac
echo "Using display 0x1 with EGL version 1.4"
echo "Rendered \$c frames in 1.000000 sec (\$f.000000 fps)"
EOF
printf '#!/bin/sh\nshift; exec "$@"\n' > "$B/timeout"
# strace: writes its -o file and runs the program
cat > "$B/strace" <<'EOF2'
#!/bin/sh
o=; while [ $# -gt 0 ]; do case $1 in -o) o=$2; shift 2;; -s) shift 2;; -*) shift;; *) break;; esac; done
echo "openat(AT_FDCWD, \"/dev/mali0\", O_RDWR) = 3" > "$o"; exec "$@"
EOF2
command -v sha256sum >/dev/null 2>&1 || printf '#!/bin/sh\nshasum -a 256 "$@"\n' > "$B/sha256sum"
chmod +x "$B"/*
export PATH="$B:$PATH" PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" PK_GPU_NAP=0.01 PK_GPU_SAMPLE=0.2 PK_GPU_QWAIT=20
g() { $SH "$OV/usr/bin/pockette-gpu" "$@"; }
drv() { g status 2>/dev/null | sed -n 's/^driver: //p'; }

# a fake Arm driver on BOOT, pinned by its own size and hash for this test
LM=$R/boot/pockette/libmali; mkdir -p "$LM"; printf 'not really libmali\n' > "$LM/libmali-bifrost-g31-g29p1.so"
FS=$(wc -c < "$LM/libmali-bifrost-g31-g29p1.so" | tr -d ' '); FH=$( (sha256sum "$LM/libmali-bifrost-g31-g29p1.so" 2>/dev/null || shasum -a 256 "$LM/libmali-bifrost-g31-g29p1.so") | cut -d' ' -f1)
export PK_GPU_PIN="$FS $FH"

chk "status with no driver loaded: none, Panfrost at boot by default" "g status | grep -q '^driver: none' && g status | grep -q '^at boot: panfrost (no pockette/gpu.txt'"
chk "status: Arm's driver incomplete without SOURCE.txt" "g status | grep -q '^arm driver: incomplete'"
g boot > "$W/boot1.out" 2>&1
chk "boot with no choice loads Panfrost" "[ \"\$(drv)\" = panfrost ] && grep -q 'gpu: panfrost' $W/boot1.out && [ ! -e $R/run/pockette/gpu-note ]"
chk "use mali refuses an incomplete driver and keeps Panfrost" "! g use mali 2>$W/e1 && grep -q incomplete $W/e1 && [ \"\$(drv)\" = panfrost ]"
: > "$LM/SOURCE.txt"
chk "use mali switches: kbase in, Panfrost out" "g use mali >/dev/null && [ \"\$(drv)\" = mali ] && ! grep -q '^panfrost ' $R/proc/modules && [ -e $R/dev/mali0 ]"
chk "libmali is linked under the GL names" "[ \"\$(readlink $R/run/pockette/gpu/lib/libEGL.so.1)\" = $LM/libmali-bifrost-g31-g29p1.so ] && [ -L $R/run/pockette/gpu/lib/libgbm.so.1 ] && [ -L $R/run/pockette/gpu/lib/libGLESv2.so.2 ]"
chk "env points GL programs at libmali" "g env | grep -q '^export LD_LIBRARY_PATH=$R/run/pockette/gpu/lib' && g env | grep -q 'POCKETTE_GPU=mali'"
chk "with no heaps, env names none" "! g env | grep -q MALI_WSIALLOC"
mkdir -p "$R/dev/dma_heap"; : > "$R/dev/dma_heap/system"; : > "$R/dev/dma_heap/reserved"
chk "with mainline's heaps only, libmali is pointed at the system heap, by path (it opens the value as a file)" "g env | grep -q '^export MALI_WSIALLOC_MEMORY_HEAP_NAME=/dev/dma_heap/system$'"
chk "a heap name already set wins" "! MALI_WSIALLOC_MEMORY_HEAP_NAME=reserved $SH $OV/usr/bin/pockette-gpu env | grep -q MALI_WSIALLOC"
: > "$R/dev/dma_heap/system-uncached"
chk "with Rockchip's system-uncached heap, libmali keeps its default" "! g env | grep -q MALI_WSIALLOC"
rm -f "$R/dev/dma_heap/system-uncached"
chk "status lists the heaps" "g status | grep -q '^dma heaps: reserved system'"
chk "run starts a program on libmali" "sleep 1 | g run kmscube -c 10 | grep -q '(200.000000 fps)'"
chk "use mali without --save writes no boot choice" "[ ! -e $R/boot/pockette/gpu.txt ]"
chk "use panfrost --save switches back and saves it" "g use panfrost --save >/dev/null && [ \"\$(drv)\" = panfrost ] && grep -q '^driver: panfrost$' $R/boot/pockette/gpu.txt && [ ! -e $R/boot/pockette/gpu.txt.tmp ]"
chk "under Panfrost, env sets no library path and the libmali folder is gone" "! g env | grep -q LD_LIBRARY_PATH && [ ! -d $R/run/pockette/gpu/lib ]"
chk "use panfrost when it already runs is a no-op that succeeds" "g use panfrost >/dev/null && [ \"\$(drv)\" = panfrost ]"
(FAKE_NODEV=mali_kbase; export FAKE_NODEV; g use mali 2>"$W/e2"); r=$?
chk "a kbase that does not bind is unloaded and Panfrost comes back" "[ $r -ne 0 ] && grep -q 'mali_kbase did not start the GPU' $W/e2 && [ \"\$(drv)\" = panfrost ] && ! grep -q '^mali_kbase ' $R/proc/modules"
chk "use mali --save saves mali" "g use mali --save >/dev/null && grep -q '^driver: mali$' $R/boot/pockette/gpu.txt"
(FAKE_BUSY=mali_kbase; export FAKE_BUSY; g use panfrost 2>"$W/e3"); r=$?
chk "a GPU in use is not pulled away" "[ $r -ne 0 ] && grep -q 'in use' $W/e3 && [ \"\$(drv)\" = mali ]"
chk "a stale lock is reported, not ignored" "mkdir $R/run/pockette/gpu/lock && ! g use panfrost 2>$W/e4 && grep -q 'another switch' $W/e4; rmdir $R/run/pockette/gpu/lock"
chk "use with a wrong name is refused" "! g use vulkan 2>/dev/null"

# compare: both drivers, every test, the summary, and the driver that ran before is put back
f=$(g compare --quick --out "$W/out" 2>"$W/cmp.log")
chk "compare writes gpu-compare-1.txt" "[ \"$f\" = $W/out/gpu-compare-1.txt ] && [ -r \"$f\" ]"
chk "compare ran 5 tests on each driver" "[ \$(grep -c '^panfrost	' $f) -eq 5 ] && [ \$(grep -c '^mali	' $f) -eq 5 ]"
chk "compare's summary has Arm's driver 33 % ahead" "grep -q '^smooth .*+33 %' $f && grep -q '^shader .*+33 %' $f"
chk "compare keeps each run's output and the kernel's GPU lines" "[ -r $W/out/gpu-compare-1/mali-shader.txt ] && [ -e $W/out/gpu-compare-1/kernel-gpu.txt ] && [ -e $W/out/gpu-compare-1/kernel.txt ] && grep -q -- '-D /dev/dri/card0 -v 640x480' $W/out/gpu-compare-1/panfrost-smooth.txt"
chk "compare does not strace when Arm's driver works" "[ ! -e $W/out/gpu-compare-1/mali-strace.txt ]"
FAKE_MALI_GBM_FAIL=1; export FAKE_MALI_GBM_FAIL
f5=$(g compare --quick --out "$W/out5" 2>/dev/null); unset FAKE_MALI_GBM_FAIL
chk "a failing Arm's driver is traced once, its env kept" "grep -q '/dev/mali0' $W/out5/gpu-compare-1/mali-strace.txt && grep -q '^LD_LIBRARY_PATH=' $W/out5/gpu-compare-1/mali-strace-run.txt && grep -q 'mali-strace.txt' \$f5"
chk "compare lists the DMA-BUF heaps" "grep -q '^dma heaps: reserved system' $f"
chk "compare names the renderer under each driver" "grep -q '^renderer under mali: fake-mali' $f && grep -q '^renderer under panfrost: fake-' $f"
chk "compare reads the battery whatever its name (rk817-battery, averages only)" "grep -q '^battery: rk817-battery' $f && grep -q '^panfrost	smooth	150.000000	300	1.000000	3.70	' $f"
chk "compare used a tenth of the frames with --quick" "grep -q '^panfrost	smooth	150.000000	300	' $f"
chk "compare puts back the driver that ran before (mali)" "[ \"\$(drv)\" = mali ]"
f2=$(g compare --quick --out "$W/out" 2>/dev/null)
chk "a second compare is gpu-compare-2.txt" "[ \"$f2\" = $W/out/gpu-compare-2.txt ]"

# a wrong driver on the card: refused, and at boot the card's choice falls back to Panfrost with an error toast
g use panfrost >/dev/null; printf 'tampered\n' >> "$LM/libmali-bifrost-g31-g29p1.so"
chk "a driver of the wrong size is refused" "! g use mali 2>$W/e5 && grep -q 'wrong-size' $W/e5"
export PK_GPU_PIN="$(wc -c < "$LM/libmali-bifrost-g31-g29p1.so" | tr -d ' ') $FH"
rm -f "$R/run/pockette/gpu/mali-checked"
chk "a driver with the wrong hash is refused" "! g use mali 2>$W/e6 && grep -q 'wrong-hash' $W/e6"
mkfifo "$R/run/pockette/q"; cat "$R/run/pockette/q" > "$W/toast" & RDR=$!
rmmod panfrost; g boot > "$W/boot2.out" 2>&1
chk "boot asked for mali with a bad driver: Panfrost runs" "[ \"\$(drv)\" = panfrost ] && grep -q 'gpu: panfrost' $W/boot2.out"
chk "boot leaves a note that says why" "grep -q \"The card asks for Arm's Mali driver, so Panfrost runs instead: Arm's driver on this card is not the one\" $R/run/pockette/gpu-note"
i=0; while kill -0 $RDR 2>/dev/null && [ $i -lt 20 ]; do sleep 0.1; i=$((i+1)); done; kill $RDR 2>/dev/null; RDR=
chk "and sends an error toast to the menu" "grep -q '^error|The card asks for Arm' $W/toast"
chk "status shows the note" "g status | grep -q '^note: The card asks'"
chk "compare with a bad driver runs Panfrost only and says why" "f3=\$(g compare --quick --out $W/out 2>/dev/null) && ! grep -q '^mali	' \$f3 && grep -q '^arm driver: wrong-hash' \$f3"

# S05modules skips the [gpu] lines of the module list
printf '# a comment\nr8152\npanfrost   # [gpu]\nsnd_usb_audio\n' > "$W/mods"; : > "$W/modprobe.log"
sed "s#/etc/pockette-modules#$W/mods#" "$OV/etc/init.d/S05modules" > "$W/S05"; $SH "$W/S05"
chk "S05modules loads the list but not the [gpu] lines" "grep -q 'r8152' $W/modprobe.log && grep -q 'snd_usb_audio' $W/modprobe.log && ! grep -q panfrost $W/modprobe.log"
chk "the image's list keeps panfrost tagged [gpu]" "grep -q '^panfrost .*\[gpu\]' $REPO/image/br2-external/board/r36s/modules.allow"

# the image's pin is the installer's
RS=$REPO/installer/fetch/src/libmali.rs
isz=$(grep -A6 'pub const BLOB' "$RS" | sed -n 's/.*size: \([0-9_]*\).*/\1/p' | tr -d _); ish=$(grep -A6 'pub const BLOB' "$RS" | sed -n 's/.*sha256: "\([0-9a-f]*\)".*/\1/p')
gsz=$(sed -n 's/^LM_SIZE=//p' "$OV/usr/bin/pockette-gpu"); gsh=$(sed -n 's/^LM_SHA256=//p' "$OV/usr/bin/pockette-gpu")
gnm=$(sed -n 's/^LM_NAME=//p' "$OV/usr/bin/pockette-gpu")
chk "the image's libmali pin equals the installer's (size $gsz)" "[ -n \"$isz\" ] && [ \"$isz\" = \"$gsz\" ] && [ \"$ish\" = \"$gsh\" ] && grep -q \"name: \\\"$gnm\\\"\" $RS"
chk "the image looks in the installer's folder" "grep -q 'CARD_DIR: &str = \"pockette/libmali\"' $RS && grep -q 'LM_DIR=\$R/boot/pockette/libmali' $OV/usr/bin/pockette-gpu"

[ $fail = 0 ] && echo "all passed ($SH)" || echo "SOME FAILED ($SH)"
exit $fail
