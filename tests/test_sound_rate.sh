#!/bin/sh
# Tests the sound check's rate step (overlay/usr/lib/pockette/soundcheck.sh, sc_rate): a fake aplay that takes as long as the hardware would at a
# given true rate, a fake uptime. Says nothing about a real R36S's I2S clock.
# usage: sh tests/test_sound_rate.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); LIB="$REPO/image/br2-external/board/r36s/overlay/usr/lib/pockette"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-rate.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
R=$W/root; mkdir -p "$R/proc" "$R/sys/kernel/debug/clk/clk_i2s1_src" "$W/run"; echo "100.00 1.00" > "$R/proc/uptime"
echo 600000000 > "$R/sys/kernel/debug/clk/clk_i2s1_src/clk_rate"
# fake aplay: counts the bytes it is given and moves the fake clock on by frames / TRUE_RATE (TRUE_RATE empty: plays at the rate asked)
cat > "$W/aplay" <<'A'
#!/bin/sh
r=; for a in "$@"; do [ "$p" = -r ] && r=$a; p=$a; done
b=$(wc -c | tr -d ' '); t=${TRUE_RATE:-$r}
awk -v b="$b" -v t="$t" -v s="${STARTUP:-0}" '{ printf "%.2f 1.00\n", $1 + s + b / 4 / t }' "$UP" > "$UP.n" && mv "$UP.n" "$UP"
A
chmod +x "$W/aplay"
run() { UP=$R/proc/uptime PK_APLAY=$W/aplay PK_ROOT="$R" PK_LIB="$LIB" RUN=$W/run CARD=0 SC_OUT=$W/out SC_RATES="$1" TRUE_RATE="$2" STARTUP="${3:-0}" $SH -c "
  . \"$LIB/common.sh\"; sc_res() { echo \"\$1 \$2: \$3\" >> \$SC_OUT; }; sc_say() { :; }
  eval \"\$(sed -n '/^sc_now_cs()/,/^sound_check() {/p' \"$LIB/soundcheck.sh\" | sed '\$d')\"; sc_rate" 2>"$W/err"; }
: > "$W/out"; run "48000" ""
chk "a clock that is right passes, with the I2S source's rate" "grep -q '^PASS rate 48000: plays at about 48000 Hz (+0.0 %; start-up 0 cs), clk_i2s1_src 600 MHz' $W/out"
: > "$W/out"; run "16000" "" 0.15
chk "a slow start-up (0.15 s) is not taken for a slow clock (the unit's 2026-12-15 false FAIL)" "grep -q '^PASS rate 16000: plays at about 16000 Hz (+0.0 %; start-up 15 cs)' $W/out"
: > "$W/out"; run "48000" 41000
chk "48 kHz playing at 41 kHz fails and says the pitch is wrong" "grep -q '^FAIL rate 48000: plays at about 410[0-9][0-9] Hz (-14.[0-9] %): wrong pitch' $W/out"
: > "$W/out"; run "44100" 43397
chk "a 1.6 % error passes" "grep -q '^PASS rate 44100: plays at about 43[34][0-9][0-9] Hz (-1.[0-9] %' $W/out"
: > "$W/out"; run "16000 44100 48000" ""
chk "three rates, three lines" "[ \$(grep -c '^PASS rate' $W/out) = 3 ]"
[ -s "$W/err" ] && { echo "stderr:"; cat "$W/err"; }
[ $fail = 0 ] && echo "all passed ($SH)" || echo "SOME FAILED ($SH)"
exit $fail
