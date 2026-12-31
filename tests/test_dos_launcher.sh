#!/bin/sh
# Tests pockette-dos-launcher (docs/DOS-LAUNCHER.md) against a fake root, with the real pockette-run-game and pockette-run-dos and a fake
# mididos that plays LAUNCHER's part: it leaves the requests the test queues, and keeps the configuration and pad file of every start.
# Checks the drives LAUNCHER gets, a program's settings and buttons reaching the engine, the loop back to LAUNCHER, the prompt, a batch
# file, errors told to LAUNCHER, a request that tries to leave the card, and leaving. Says nothing about a real R36S.
# usage: sh tests/test_dos_launcher.sh   (SH=bash sh tests/test_dos_launcher.sh)
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
SH=${SH:-sh}
OV=$REPO/image/br2-external/board/r36s/overlay
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-la.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
R=$W/root; mkdir -p "$R/run/pockette" "$R/proc" "$R/boot" "$R/roms/DOS/Commander Keen" "$R/roms2" "$R/etc" "$R/tmp" "$W/q" "$W/runs"
echo "123.45 100.00" > "$R/proc/uptime"; echo u-test > "$R/run/pockette/unit-id"
: > "$R/roms/DOS/Commander Keen/KEEN1.EXE"; : > "$R/roms/DOS/Commander Keen/GO.BAT"
printf 'x = space\n' > "$R/roms/DOS/Commander Keen/r3i6nos-pad.txt"
LA=$R/usr/share/pockette/dos/LAUNCHER; mkdir -p "$LA"; : > "$LA/LAUNCHER.EXE"
B=$W/bin; mkdir -p "$B"
for f in pockette-dos-launcher pockette-run-game pockette-run-dos pockette-dos-shell; do cp "$OV/usr/bin/$f" "$B/"; done
printf '#!/bin/sh\nexit 0\n' > "$B/pockette-quit"
command -v setsid >/dev/null 2>&1 || printf '#!/bin/sh\nexec perl -MPOSIX -e "POSIX::setsid(); exec @ARGV or die" -- "$@"\n' > "$B/setsid"
# the fake engine: start N's configuration in runs/N.conf, its pad file in runs/N.pad; the K-th start of LAUNCHER leaves q/K as its request
cat > "$B/mididos" <<EOF
#!/bin/sh
[ "\$1" = --version ] && { echo "mididos (fake)"; exit 0; }
# FAKE_PICTURE=S: the first picture is logged after S seconds, as mididos's "picture WxH" line, and the program runs a moment more
[ -n "\${FAKE_PICTURE:-}" ] && { sleep "\$FAKE_PICTURE"; echo "mididos: picture 640x480" >&2; sleep 1.2; }
for a; do cf=\$a; done
n=1; while [ -e "$W/runs/\$n.conf" ]; do n=\$((n+1)); done
cp "\$cf" "$W/runs/\$n.conf"; echo "\$*" | sed "s|\$cf||" > "$W/runs/\$n.args"; echo "\$MIDIDOS_STATS_DIR" > "$W/runs/\$n.stats"
if [ -n "\${MIDIDOS_PAD_MAP:-}" ]; then cp "\$MIDIDOS_PAD_MAP" "$W/runs/\$n.pad"; fi
if grep -q '^LAUNCHER\$' "\$cf"; then
  d=\$(sed -n 's/^mount d "\\(.*\\)"\$/\\1/p' "\$cf")
  k=1; while [ -e "$W/runs/launcher.\$k" ]; do k=\$((k+1)); done; : > "$W/runs/launcher.\$k"
  [ -f "\$d/LAUNCHER/ERROR.TXT" ] && mv "\$d/LAUNCHER/ERROR.TXT" "$W/runs/error.\$k"
  [ -f "$W/q/\$k" ] && cp "$W/q/\$k" "\$d/LAUNCHER/RUN.REQ"
  exit 0
fi
exit \${FAKE_RC:-0}
EOF
chmod +x "$B"/*
export PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" PK_ROMS="$R/roms" PK_ROMS2="$R/roms2" PATH="$B:$PATH" TMPDIR="$R/tmp"
export POCKETTE_MIDIDOS="$B/mididos" POCKETTE_DOS_PERF=keep POCKETTE_SAMPLE_EVERY=0.1 POCKETTE_DOS_CONFIG="$R/tmp/cfg" XDG_CACHE_HOME="$R/tmp/cache"
go() { rm -rf "$W/runs" "$W/q"; mkdir -p "$W/runs" "$W/q"; }
run() { $SH "$B/pockette-dos-launcher" > "$W/log" 2>&1; }
req() { _n=$1; shift; printf '%s\r\n' "$@" > "$W/q/$_n"; }
c() { echo "$W/runs/$1.conf"; }

chk "--have: yes with LAUNCHER, no without" "$SH $B/pockette-dos-launcher --have && ! PK_LAUNCHER_DIR=$W/none $SH $B/pockette-dos-launcher --have"
go; run; rc=$?
chk "no request: LAUNCHER runs once and DOS is left" "[ $rc -eq 0 ] && [ -f $(c 1) ] && [ ! -f $(c 2) ]"
chk "LAUNCHER's drives: D: DOSDATA, E: the games card, no F: without a data card" "grep -q '^mount d \"$R/roms/DOS/DOSDATA\"$' $(c 1) && grep -q '^mount e \"$R/roms\"$' $(c 1) && ! grep -q '^mount f ' $(c 1)"
chk "in LAUNCHER, Start is its menu" "grep -q '^start = f10$' $W/runs/1.pad"

go; req 1 what=program card=games 'folder=DOS/Commander Keen' program=KEEN1.EXE 'args=/k 1' speed=12000 memory=32 video=cga key=a=lctrl 'key=b=bad value' key=r1=a
run
chk "a program: started with its words, from its folder as C:" "grep -q '^KEEN1.EXE /k 1$' $(c 2) && grep -q '^mount c \"$R/roms/DOS/Commander Keen\"$' $(c 2)"
chk "its speed, memory and video card win over the runtime's" "[ \"\$(grep '^cycles' $(c 2) | tail -n 1)\" = 'cycles = fixed 12000' ] && [ \"\$(grep '^memsize' $(c 2) | tail -n 1)\" = 'memsize = 32' ] && [ \"\$(grep '^machine' $(c 2) | tail -n 1)\" = 'machine = cga' ]"
chk "its buttons follow the folder's own; bad ones are dropped" "grep -q '^x = space$' $W/runs/2.pad && grep -q '^a = lctrl$' $W/runs/2.pad && ! grep -q 'bad\\|^r1' $W/runs/2.pad"
chk "it has D: DOSDATA too, once, and LAUNCHER mounts it once" "[ \$(grep -c '^mount d ' $(c 2)) -eq 1 ] && grep -q '^mount d \"$R/roms/DOS/DOSDATA\"$' $(c 2) && [ \$(grep -c '^mount d ' $(c 1)) -eq 1 ]"
chk "then LAUNCHER again, with its own settings, and no error" "grep -q '^LAUNCHER$' $(c 3) && ! grep -q 'fixed 12000' $(c 3) && [ ! -f $W/runs/error.2 ]"

go; req 1 what=program card=games 'folder=DOS/Commander Keen' program=go.bat speed=max
run
chk "a batch file is CALLed, so DOS ends after it; max speed" "grep -q '^call go.bat$' $(c 2) && [ \"\$(grep '^cycles' $(c 2) | tail -n 1)\" = 'cycles = max' ]"

go; req 1 what=prompt
run
chk "the DOS prompt, then LAUNCHER again" "grep -q '^if exist c:' $(c 2) && grep -q '^LAUNCHER$' $(c 3)"

go; req 1 what=program card=games folder=DOS/Gone program=KEEN1.EXE; req 2 what=program card=data folder=DOS program=A.EXE
req 3 what=program card=games 'folder=../etc' program=KEEN1.EXE
run
chk "a program that is gone is told to LAUNCHER, not started" "grep -q 'KEEN1.EXE is not there any more' $W/runs/error.2"
chk "a program on a data card that is not in: told" "grep -q 'Put the data card in' $W/runs/error.3"
chk "a folder that leaves the card is refused" "grep -q 'cannot be used' $W/runs/error.4"
chk "none of the three started anything but LAUNCHER" "[ \$(grep -l '^LAUNCHER$' $W/runs/*.conf | wc -l) -eq 4 ] && [ \$(ls $W/runs/*.conf | wc -l) -eq 4 ]"

go; req 1 what=program card=games 'folder=DOS/Commander Keen' program=KEEN1.EXE
FAKE_RC=3 run
chk "a program that fails is told to LAUNCHER" "grep -q 'KEEN1.EXE stopped with an error (3)' $W/runs/error.2"

listed() { $SH "$B/pockette-run-game" dos "$1" > "$W/log" 2>&1; }   # a start from the Games list, without LAUNCHER
G="$R/roms/DOS/Commander Keen"
rm -rf "$R/roms/DOS/DOSDATA"; go; listed "$G"
chk "from the Games list: D: is DOSDATA, made if missing" "grep -q '^mount d \"$R/roms/DOS/DOSDATA\"$' $(c 1) && [ -d $R/roms/DOS/DOSDATA ]"
go; listed "$G/KEEN1.EXE"
chk "a program file started from the list has D: too" "grep -q '^mount d \"$R/roms/DOS/DOSDATA\"$' $(c 1)"
CD="$R/roms/DOS/CD Game"; mkdir -p "$CD"; printf '@echo off\r\nIMGMOUNT D game.iso -t iso\r\n' > "$CD/GO.BAT"
go; listed "$CD"
chk "a folder whose batch file mounts its own D: keeps the letter" "[ -f $(c 1) ] && ! grep -q '^mount d ' $(c 1)"
printf '@echo off\r\nmount dd somewhere\r\nrem mount d\r\n' > "$CD/GO.BAT"
go; listed "$CD"
chk "another drive, or a remark about D:, does not count" "grep -q '^mount d ' $(c 1)"

# figures for tuning: a folder for the start under the unit's folder, told to the engine; off on request; the sound delay passed on
st1() { cat "$W/runs/1.stats" 2>/dev/null; }
rm -rf "$R/boot/pockette-units"; go; listed "$G"
chk "a start gets a folder for the engine's figures and launcher.txt in it" '[ -f "$(st1)/launcher.txt" ] && grep -q "^program: " "$(st1)/launcher.txt" && case "$(st1)" in */dos-runs/*) true;; *) false;; esac'
old() { rm -rf "$1/dos-runs"; i=1; while [ $i -le 210 ]; do mkdir -p "$1/dos-runs/20200101-000$(printf %03d $i)-OLD"; i=$((i+1)); done; }
runs() { ls "$1/dos-runs" | wc -l | tr -d ' '; }
UB=$(st1); UB=${UB%/dos-runs/*}; old "$UB"; go; listed "$G"
chk "the newest 30 runs are kept on BOOT" '[ "$(runs "$UB")" = 30 ] && [ -d "$UB/dos-runs/20200101-000210-OLD" ]'
go; (POCKETTE_DOS_STATS=off; export POCKETTE_DOS_STATS; listed "$G")
chk "POCKETTE_DOS_STATS=off gives the engine no folder" '[ -z "$(st1)" ]'
go; (POCKETTE_DOS_SOUND_QUEUE=90 POCKETTE_DOS_SOUND_BUFFER=2048; export POCKETTE_DOS_SOUND_QUEUE POCKETTE_DOS_SOUND_BUFFER; listed "$G")
chk "the sound queue and buffer asked for reach the engine" "grep -q -- '--sound-queue 90 --sound-buffer 2048' $W/runs/1.args"
go; listed "$G"
chk "nothing asked: no sound options are passed" "! grep -q -- '--sound' $W/runs/1.args"

echo x > "$R/roms2/x"; printf 'DATA_AT=/roms2\nDATA_STATE=open\n' > "$R/run/pockette/cards"; go; PK_CARDS_FAKE=1 run
chk "with a data card: the runs are kept there" 'case "$(st1)" in "$R"/roms2/*/dos-runs/*) true;; *) false;; esac'
UD=$(st1); UD=${UD%/dos-runs/*}; old "$UD"; go; PK_CARDS_FAKE=1 run
chk "and the newest 200 of them" '[ "$(runs "$UD")" = 200 ] && [ ! -e "$UD/dos-runs/20200101-000011-OLD" ]'
chk "with a data card: it is F:, and DOSDATA is on it" "grep -q '^mount f \"$R/roms2\"$' $(c 1) && grep -q '^mount d \"$R/roms2/DOS/DOSDATA\"$' $(c 1)"
go; PK_CARDS_FAKE=1 listed "$G"
chk "from the Games list with a data card: D: is on it" "grep -q '^mount d \"$R/roms2/DOS/DOSDATA\"$' $(c 1)"
# the screen while DOS starts (stage.sh), drawn on the console until the engine's first picture; its time in launcher.txt
go; : > "$W/tty"; (PK_TTY="$W/tty" FAKE_PICTURE=1.5; export PK_TTY FAKE_PICTURE; listed "$G")
chk "starting: a big screen with the program's name and the sweep, until the first picture" "grep -q 'STARTING ' $W/tty && grep -q 'PLEASE WAIT' $W/tty && grep -q 'starting DOS' $W/tty"
chk "starting: how long the first picture took is in launcher.txt" "grep -q '^first picture: [0-9]* s after mididos started' \"\$(st1)/launcher.txt\""
chk "starting: the console's size when the screen was drawn is in launcher.txt" "grep -q '^console: ' \"\$(st1)/launcher.txt\""
go; : > "$W/tty"; (PK_TTY="$W/tty" POCKETTE_DOS_SPLASH=0 FAKE_PICTURE=0.5; export PK_TTY POCKETTE_DOS_SPLASH FAKE_PICTURE; listed "$G")
chk "POCKETTE_DOS_SPLASH=0 (the DOS IO Check's) draws nothing" "[ ! -s $W/tty ]"
[ $fail -eq 0 ] && echo "ALL PASSED" || { echo "SOME FAILED"; cat "$W/log"; exit 1; }
