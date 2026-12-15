#!/bin/sh
# Tests the CPU clock helper (overlay/usr/lib/pockette/clock.sh, docs/CLOCK.md) against a fake cpufreq in a fake root: the clocks offered,
# boost switched on only above the plain table, the cap, the refusals, and everything put back as it was. Says nothing about a real R36S
# (whether the kernel offers the boost clocks, or the unit runs stable at them).
# usage: sh tests/test_clock.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd); LIB="$REPO/image/br2-external/board/r36s/overlay/usr/lib/pockette"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-clock.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
R=$W/root; C=$R/sys/devices/system/cpu/cpu0/cpufreq; mkdir -p "$C" "$R/boot/pockette" "$R/proc"; echo "1.00 1.00" > "$R/proc/uptime"
fresh() {
  echo 600000 816000 1008000 1200000 1296000 > "$C/scaling_available_frequencies"; echo 1416000 1512000 > "$C/scaling_boost_frequencies"
  echo schedutil > "$C/scaling_governor"; echo 1296000 > "$C/scaling_max_freq"; echo 0 > "$R/sys/devices/system/cpu/cpufreq/boost"
}
mkdir -p "$R/sys/devices/system/cpu/cpufreq"; fresh
run() { PK_ROOT="$R" PK_LIB="$LIB" $SH -c ". \"$LIB/common.sh\"; . \"$LIB/clock.sh\"; $1" 2>"$W/err"; }
B=$R/sys/devices/system/cpu/cpufreq/boost

chk "the clocks offered: the plain table and the boost ones" "[ \"\$(run 'pk_clock_list | tr \"\\n\" \" \"')\" = '600 816 1008 1200 1296 1416 1512 ' ]"
chk "the top clocks to compare: 1296 and 1416; 1512 (over-volted) not without the opt-in" "[ \"\$(run 'pk_clock_tops | tr \"\\n\" \" \"')\" = '1296 1416 ' ]"
run 'pk_clock_set performance 1512'; rc=$?
chk "1512 without the opt-in is refused, saying so, and nothing but the governor changes" "[ $rc -ne 0 ] && grep -q 'over-volted and needs the opt-in' $W/err && [ \"\$(cat $B)\" = 0 ] && [ \"\$(cat $C/scaling_max_freq)\" = 1296000 ]"
fresh; run 'pk_clock_optin_write'
chk "the opt-in is written with what was accepted" "grep -q '1512 MHz at 1.40 V, above the 1.35 V' $R/boot/pockette/cpu-overvolt.txt"
chk "with the opt-in: 1512 is in the tops and can be set" "[ \"\$(run 'pk_clock_tops | tr \"\\n\" \" \"')\" = '1296 1416 1512 ' ] && run 'pk_clock_set performance 1512' && [ \"\$(cat $C/scaling_max_freq)\" = 1512000 ] && [ \"\$(cat $B)\" = 1 ]"
fresh; run 'pk_clock_optin_remove'
chk "the opt-in taken back: 1512 refused again" "[ ! -e $R/boot/pockette/cpu-overvolt.txt ] && ! run 'pk_clock_set performance 1512'"
run 'pk_clock_set performance 1416; pk_clock_now' > "$W/now"
chk "1416 MHz: performance, boost on, capped at 1416" "[ \"\$(cat $C/scaling_governor)\" = performance ] && [ \"\$(cat $B)\" = 1 ] && [ \"\$(cat $C/scaling_max_freq)\" = 1416000 ] && [ \"\$(cat $W/now)\" = 'performance, 1416 MHz at most, boost on' ]"
fresh; run 'pk_clock_set performance 1416; pk_clock_set "" 1296; pk_clock_now' > "$W/now"
chk "1296 after 1416: boost off again, capped at 1296" "[ \"\$(cat $B)\" = 0 ] && [ \"\$(cat $C/scaling_max_freq)\" = 1296000 ]"
fresh; run 'pk_clock_set performance 1416; pk_clock_set "" 1296; pk_clock_restore'
chk "restore: schedutil, boost off, 1296 MHz cap, as before the first set" "[ \"\$(cat $C/scaling_governor)\" = schedutil ] && [ \"\$(cat $B)\" = 0 ] && [ \"\$(cat $C/scaling_max_freq)\" = 1296000 ]"
fresh; echo 1 > "$B"; echo 1512000 > "$C/scaling_max_freq"; run 'pk_clock_set keep 1296; pk_clock_restore'
chk "restore puts back a boost that was on before, and its cap" "[ \"\$(cat $B)\" = 1 ] && [ \"\$(cat $C/scaling_max_freq)\" = 1512000 ] && [ \"\$(cat $C/scaling_governor)\" = schedutil ]"
fresh; run 'pk_clock_set performance 1600'; rc=$?
chk "a clock the kernel does not offer is refused, and nothing but the governor changes" "[ $rc -ne 0 ] && grep -q '1600 MHz is not in this kernel' $W/err && [ \"\$(cat $B)\" = 0 ] && [ \"\$(cat $C/scaling_max_freq)\" = 1296000 ]"
fresh; rm -f "$B" "$C/scaling_boost_frequencies"; run 'pk_clock_set performance 1416'; rc=$?
chk "a kernel without the boost entries (TreeOS's, stage 1): 1416 refused" "[ $rc -ne 0 ] && grep -q 'not in this kernel' $W/err && [ \"\$(cat $C/scaling_max_freq)\" = 1296000 ]"
chk "and its tops are 1296 alone; pk_clock_now says boost is not offered" "[ \"\$(run 'pk_clock_tops')\" = 1296 ] && run 'pk_clock_now' | grep -q 'boost not offered'"
fresh; chmod 444 "$B"; run 'pk_clock_set performance 1416'; rc=$?; chmod 644 "$B"
chk "boost that cannot be switched on: refused, the cap left alone" "[ $rc -ne 0 ] && grep -q 'boost could not be switched on' $W/err && [ \"\$(cat $C/scaling_max_freq)\" = 1296000 ]"
fresh
chk "no game clock asked: the default, 1416 (offered here)" "[ \"\$(run pk_game_mhz)\" = 1416 ]"
chk "a kernel that does not offer 1416 (stage 1): none" "rm -f $C/scaling_boost_frequencies; [ -z \"\$(run pk_game_mhz)\" ]"
fresh
printf 'keep\n' > "$R/boot/pockette/game-mhz.txt"
chk "game-mhz.txt keep (the menu's standard speed): none, the plain table" "[ -z \"\$(run pk_game_mhz)\" ]"
rm -f "$R/boot/pockette/game-mhz.txt"
printf '1416\r\n' > "$R/boot/pockette/game-mhz.txt"
chk "pockette/game-mhz.txt names the game clock (DOS line ends too)" "[ \"\$(run pk_game_mhz)\" = 1416 ]"
chk "POCKETTE_GAME_MHZ wins over the file; keep means none" "[ \"\$(POCKETTE_GAME_MHZ=1512 run pk_game_mhz)\" = 1512 ] && [ -z \"\$(POCKETTE_GAME_MHZ=keep run pk_game_mhz)\" ]"

# the thermal policy: the SoC zone only, only a policy it offers, the BOOT switch keeps step_wise
T=$R/sys/class/thermal; mkdir -p "$T/thermal_zone0" "$T/thermal_zone1"
tz() { echo soc-thermal > "$T/thermal_zone0/type"; echo gpu-thermal > "$T/thermal_zone1/type"
  for z in 0 1; do echo step_wise > "$T/thermal_zone$z/policy"; echo "$1" > "$T/thermal_zone$z/available_policies"; done; }
tz "step_wise power_allocator"; run pk_thermal_policy; rc=$?
chk "power_allocator set on the SoC zone, the GPU zone left alone" "[ $rc = 0 ] && [ \"\$(cat $T/thermal_zone0/policy)\" = power_allocator ] && [ \"\$(cat $T/thermal_zone1/policy)\" = step_wise ]"
tz "step_wise"; run pk_thermal_policy; rc=$?
chk "a kernel without power_allocator: nothing written, non-zero" "[ $rc != 0 ] && [ \"\$(cat $T/thermal_zone0/policy)\" = step_wise ]"
tz "step_wise power_allocator"; : > "$R/boot/pockette/thermal-step-wise"; run pk_thermal_policy; rc=$?
chk "pockette/thermal-step-wise on BOOT keeps step_wise" "[ $rc != 0 ] && [ \"\$(cat $T/thermal_zone0/policy)\" = step_wise ]"
rm -f "$R/boot/pockette/thermal-step-wise"

[ $fail = 0 ] && echo "all passed ($SH)" || echo "SOME FAILED ($SH)"
exit $fail
