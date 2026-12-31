#!/bin/sh
# Tests automatic sleep (docs/STANDBY.md): pockette-standby, compiled with -Wall -Werror in the build container and run on a fake root with short
# times (the 10 minutes are 0.8 s), then the menu's Auto sleep page and the boot scripts on this computer. The stick and held-key readings need a real
# input device and are not tried here. Says nothing about a unit.
# usage: sh tests/test_standby.sh   (the first part needs Docker and the build image from image/build.sh; it is skipped without them)
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); SH=${SH:-sh}
OV=$REPO/image/br2-external/board/r36s/overlay; SRC=$REPO/image/br2-external/package/pockette-standby/src
mkdir -p "$REPO/build-out"; W=$(mktemp -d "$REPO/build-out/test-standby.XXXXXX") || exit 1; chmod 777 "$W"; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

# ---- the menu's page
R=$W/root; B=$W/bin; mkdir -p "$R/run/pockette" "$R/etc" "$R/boot/pockette" "$R/proc" "$B"
echo u-test > "$R/run/pockette/unit-id"; echo "100.00 50.00" > "$R/proc/uptime"; : > "$R/boot/pockette/developer"
for c in pockette-cue pockette-sound pockette-standby; do printf '#!/bin/sh\necho "%s $*" >> "$PK_ROOT/calls"\n' "$c" > "$B/$c"; chmod +x "$B/$c"; done
page() { printf '%s\n' "$@" eof > "$W/keys"; PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette PK_NAP=0.01 PK_KEYFILE=$W/keys PATH="$B:$PATH" $SH "$OV/usr/bin/pockette-menu" --item "Auto sleep" > "$W/screen" 2>&1 < /dev/null; }
F=$R/boot/pockette/standby-minutes
page b; chk "the page says 10 minutes when nothing was chosen, and B writes nothing" "grep -q 'now 10 minutes' $W/screen && [ ! -e $F ]"
printf 'minutes=10\nstill=3\nlast=sound\n' > "$R/run/pockette/standby"
page down down a; chk "a choice is kept on BOOT, and the page says what kept it awake" "[ \"\$(cat $F)\" = 5 ] && grep -q 'awake by: sound' $W/screen"
page a; chk "Never is 0" "[ \"\$(cat $F)\" = 0 ]"
page b; chk "and is shown as off" "grep -q 'now off' $W/screen"
rm "$B/pockette-standby"; page a; chk "an image without it says so" "grep -q 'not in this image' $W/screen"

# ---- kernel messages: off the screen, still in the log that survives a reset
line=$(grep 'setlogcons 12' "$OV/etc/init.d/S01base" | grep -v '^#' | sed "s#/boot/#$W/b/#; s#/dev/tty12#$W/tty12#")
mkdir -p "$W/b/pockette"
con() { : > "$W/con"; $SH -c "setlogcons() { echo \"setlogcons \$1\" >> $W/con; return $1; }; dmesg() { echo \"dmesg \$*\" >> $W/con; }; $line"; tr '\n' ' ' < "$W/con"; }
chk "kernel messages go to console 12, and their level is left alone" "[ \"\$(con 0)\" = 'setlogcons 12 ' ]"
chk "where that cannot be done, they are kept off by level" "[ \"\$(con 1)\" = 'setlogcons 12 dmesg -n 1 ' ]"
: > "$W/b/pockette/console-messages"; chk "console-messages on BOOT leaves them on the screen" "[ -z \"\$(con 0)\" ]"

# ---- the watcher
BUILDER=$(sh "$REPO/image/builder.sh" --tag-only 2>/dev/null || true)
if [ -z "$BUILDER" ] || ! docker image inspect "$BUILDER" >/dev/null 2>&1; then echo "SKIP the watcher: no Docker or no build image (run image/build.sh once)"; exit $fail; fi
cat > "$W/run.sh" <<'I'
cc -O2 -std=gnu11 -Wall -Wextra -Werror -o /tmp/pockette-standby /src/standby.c && echo "ok   compiles with -Wall -Wextra -Werror" || { echo "FAIL compile"; exit 1; }
one() { c=$((c+1)); ( one_ "$@" ) > /tmp/r.$c 2>&1 & }
c=100
one_() {   # one NAME WANT(sleep|awake) SETUP [WHILE]: SETUP once before the start, WHILE every 0.1 s, for 2.4 s; the time is up after 0.8 s and the message 0.3 s
  R=/tmp/$1; mkdir -p $R/bin $R/run/pockette $R/boot/pockette $R/sys/power $R/dev/input $R/proc/4242 $R/proc/asound/card0/pcm0p/sub0 $R/proc/asound/card1 $R/sys/block/mmcblk0
  cd $R; echo "freeze mem" > sys/power/state; : > dev/input/event1; echo closed > proc/asound/card0/pcm0p/sub0/status
  echo "cpu 100 0 100 1000 0 0 0 0" > proc/stat; echo "1 0 1000 0 1 0 1000 0 0 0 0" > sys/block/mmcblk0/stat
  printf '           CPU0       CPU1\n 40:       1000          0  GICv2  78 Level     panfrost-gpu\n 41:       1000        500  GICv2  79 Level     panfrost-job\n' > proc/interrupts
  printf 'Name:\tx\nTgid:\t4242\n' > proc/4242/status
  printf '#!/bin/sh\necho "slept $*" >> %s/calls\nexit ${SLEEP_RC:-0}\n' $R > bin/pockette-sleep; chmod +x bin/pockette-sleep; : > calls; : > run/pockette/q
  jobs=0; n=0; eval "$3"
  PATH=$R/bin:$PATH PK_ROOT=$R PK_STANDBY_LOOK_MS=${LOOK_MS:-100} PK_STANDBY_WARN_MS=300 PK_STANDBY_MINUTE_MS=${MIN_MS:-80} /tmp/pockette-standby > log 2>&1 & p=$!
  while [ $n -lt 24 ]; do n=$((n+1)); eval "${4:-:}"; sleep 0.1; done
  kill $p 2>/dev/null; wait $p 2>/dev/null
  got=awake; grep -q 'slept auto' calls && got=sleep
  if [ $got = $2 ] && eval "${5:-true}"; then echo "ok   $1: $got"; else echo "FAIL $1: $got, wanted $2 ($(tr '\n' ' ' < run/pockette/standby), $(cat run/pockette/q))"; fi
}
ev() { printf '\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\001\000\060\001\001\000\000\000' >> dev/input/event1; }   # a button
gpu() { jobs=$((jobs + $1)); printf ' 40: 9 9 GICv2 78 Level panfrost-gpu\n 41: %s 500 GICv2 79 Level panfrost-job\n' $((1000 + jobs)) > i.tmp; mv i.tmp proc/interrupts; }
run() { printf 'state: RUNNING\nowner_pid   : 4242\ntrigger_time: 1\n' > proc/asound/card0/pcm0p/sub0/status; }
midi() { jobs=$((jobs + $1)); printf 'x\n\nOutput 0\n  Tx bytes     : %s\nInput 0\n  Rx bytes     : 7\n' $jobs > m.tmp; mv m.tmp proc/asound/card1/midi0; }
one nothing-happens sleep : : 'grep -q "^info|Sleeping in" run/pockette/q'
one a-button-now-and-then awake : '[ $((n % 5)) = 0 ] && ev' 'grep -q "last=buttons" run/pockette/standby'
one a-press-while-the-message-is-up awake : 'grep -q Sleeping run/pockette/q && { ev; : > run/pockette/q; }'
one sound-plays awake run : 'grep -q "last=sound" run/pockette/standby'
one sound-its-program-calls-silent sleep 'run; mkdir -p run/pockette/silent; : > run/pockette/silent/4242'
one a-moving-screen awake : 'gpu 6'
one a-blinking-cursor sleep LOOK_MS=400 '[ $((n % 5)) = 0 ] && gpu 2'
one midi-plays awake : 'midi 20'
one a-keyboard-saying-it-is-there sleep LOOK_MS=400 '[ $((n % 5)) = 0 ] && midi 1'
one a-copy awake : 'echo "1 0 $((1000 + n * 400)) 0 1 0 1000 0 0 0 0" > sys/block/mmcblk0/stat'
one a-conversion awake : 'echo "cpu $((100 + n * 20)) 0 100 1000 0 0 0 0" > proc/stat'
one a-job-that-asked awake 'mkdir -p run/pockette/stay-awake; : > run/pockette/stay-awake/4242'
one a-job-that-has-ended sleep 'mkdir -p run/pockette/stay-awake; : > run/pockette/stay-awake/99' : '[ ! -e run/pockette/stay-awake/99 ]'
one the-screen-mirror awake 'mkdir -p run/loveos/mirror; : > run/loveos/mirror/on'
one switched-off awake 'echo 0 > boot/pockette/standby-minutes'
one a-longer-time awake 'echo 60 > boot/pockette/standby-minutes'
one switched-on-while-it-runs sleep 'echo 0 > boot/pockette/standby-minutes' '[ $n = 5 ] && echo 2 > boot/pockette/standby-minutes'
export SLEEP_RC=1; one a-sleep-the-kernel-refuses sleep : : '[ $(grep -c slept calls) = 1 ] && grep -q "^error|" run/pockette/q'; unset SLEEP_RC
wait; cat /tmp/r.*
R=/tmp/none; mkdir -p $R/sys/power; echo freeze > $R/sys/power/state; PK_ROOT=$R /tmp/pockette-standby 2>/dev/null; [ $? = 2 ] && echo "ok   a kernel that cannot sleep: it ends" || echo "FAIL a kernel that cannot sleep"
I
docker run --rm -v "$SRC":/src:ro -v "$W/run.sh":/run.sh:ro "$BUILDER" bash /run.sh > "$W/out" 2>&1; cat "$W/out"
grep -q '^FAIL' "$W/out" && fail=1; [ "$(grep -c '^ok' "$W/out")" -ge 20 ] || { echo "FAIL the watcher's tests did not all run"; fail=1; }
[ $fail = 0 ] && echo "ALL PASSED" || echo "SOME FAILED"; exit $fail
