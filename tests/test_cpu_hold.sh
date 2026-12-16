#!/bin/sh
# cpuhold.sh against a fake /sys and /proc: an app's clock hold, alone and beside the USB earphone hold. Runs in sh, dash and bash.
HERE=$(cd "$(dirname "$0")" && pwd); O=$HERE/../image/br2-external/board/r36s/overlay/usr/lib/pockette
W=$(mktemp -d "${TMPDIR:-/tmp}/cpuh.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT; fail=0
chk() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }
for SH in sh dash bash; do
  command -v $SH >/dev/null 2>&1 || continue
  R=$W/$SH; RUN=$R/run; CF=$R/sys/devices/system/cpu/cpu0/cpufreq
  mkdir -p "$RUN/cpu-hold" "$CF" "$R/proc/100" "$R/proc/200" "$R/boot"
  echo 408000 > "$CF/scaling_min_freq"; echo 1296000 > "$CF/scaling_max_freq"; echo "408000 600000 1008000 1296000" > "$CF/scaling_available_frequencies"
  t() { R=$R RUN=$RUN $SH -c ". '$O/cpuhold.sh'; . '$O/usbaudio.sh'; $1" >/dev/null; }
  min() { cat "$CF/scaling_min_freq"; }
  t pk_cpu_hold_tick;                     chk "$SH nothing asked: untouched" '[ "$(min)" = 408000 ] && [ ! -e "$RUN/cpu-hold.state" ]'
  : > "$RUN/cpu-hold/100"; t pk_cpu_hold_tick; chk "$SH empty file: 1296" '[ "$(min)" = 1296000 ]'
  rm "$RUN/cpu-hold/100"; t pk_cpu_hold_tick;  chk "$SH file removed: put back" '[ "$(min)" = 408000 ] && [ ! -e "$RUN/cpu-hold.state" ]'
  echo 1008 > "$RUN/cpu-hold/100"; echo 600 > "$RUN/cpu-hold/200"; t pk_cpu_hold_tick; chk "$SH the highest asked" '[ "$(min)" = 1008000 ]'
  rm -r "$R/proc/100" "$R/proc/200"; t pk_cpu_hold_tick; chk "$SH dead apps: dropped and put back" '[ "$(min)" = 408000 ] && [ ! -e "$RUN/cpu-hold/100" ]'
  mkdir -p "$R/proc/100"; echo 99999 > "$RUN/cpu-hold/100"; t pk_cpu_hold_tick; chk "$SH never above 1296" '[ "$(min)" = 1296000 ]'
  t pk_usba_hold; rm "$RUN/cpu-hold/100"; t pk_cpu_hold_tick; chk "$SH app stops while USB holds: still held" '[ "$(min)" = 1296000 ]'
  t pk_usba_release;                      chk "$SH then USB goes: the clock from before the app" '[ "$(min)" = 408000 ]'
  t pk_usba_hold; : > "$RUN/cpu-hold/100"; t pk_cpu_hold_tick; t pk_usba_release; t pk_cpu_hold_tick
  chk "$SH USB goes while the app plays: held again" '[ "$(min)" = 1296000 ]'
  rm "$RUN/cpu-hold/100"; t pk_cpu_hold_tick; chk "$SH and put back after" '[ "$(min)" = 408000 ]'
done
exit $fail
