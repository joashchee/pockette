# The CPU's governor and top clock for a game or a check (docs/CLOCK.md). Sourced after common.sh, never run. busybox ash, dash, bash.
# One cluster, one clock, one policy (cpu0). Our kernel's table stops at 1296 MHz; 1416 (1.35 V) is a boost entry (kernel patch 0007; 1512
# froze the unit at 1.35 and 1.40 V and is not offered), used only while /sys/devices/system/cpu/cpufreq/boost is 1. pk_clock_set switches boost on only for a clock
# above the plain table, caps the policy at the clock asked, and pk_clock_restore puts back the governor, boost and cap that were there before.
#
# Over-volted clocks (above PK_CLOCK_SAFE, 1416 MHz: the most the stock kernel's voltage runs) are refused unless the user opted in:
# pockette/cpu-overvolt.txt on the boot drive, written by the menu's CPU speed item after its warnings (pk_clock_optin_write).
#
# The clock a game runs at: POCKETTE_GAME_MHZ, else the first line of pockette/game-mhz.txt on the boot drive, else PK_GAME_DEFAULT (1416 MHz,
# decided by the maintainer 2026-12-09) when the kernel offers it, else none (the plain table, 1296 MHz at most). "keep" (or empty in the
# environment) leaves the clock alone: the plain table, 1296 MHz at most. The menu writes "keep" for the standard speed.
PK_CPUF=$R/sys/devices/system/cpu/cpu0/cpufreq
PK_BOOST=$R/sys/devices/system/cpu/cpufreq/boost
PK_CLOCK_SAFE=${PK_CLOCK_SAFE:-1416}
PK_GAME_DEFAULT=${PK_GAME_DEFAULT:-1416}
PK_OVERVOLT=$R/boot/pockette/cpu-overvolt.txt

_ck_rd() { _cv=; [ -r "$1" ] && read -r _cv < "$1"; printf '%s' "$_cv"; }
_ck_mhz() { tr ' ' '\n' < "$1" 2>/dev/null | grep -E '^[0-9]+$' | awk '{ print $1 / 1000 }'; }

# the plain table's top and every top clock offered (plain and boost), in MHz, lowest first
pk_clock_plain_max() { _ck_mhz "$PK_CPUF/scaling_available_frequencies" | sort -n | tail -n 1; }
pk_clock_list() { { _ck_mhz "$PK_CPUF/scaling_available_frequencies"; _ck_mhz "$PK_CPUF/scaling_boost_frequencies"; } | sort -n -u; }
# the over-volt opt-in, and whether a clock may be used: up to PK_CLOCK_SAFE always, above it only with the opt-in
pk_clock_optin() { [ -s "$PK_OVERVOLT" ]; }
pk_clock_allowed() { [ "$1" -le "$PK_CLOCK_SAFE" ] || pk_clock_optin; }
# the clocks worth comparing: the plain top and every boost clock above it that is allowed
pk_clock_tops() { _pm=$(pk_clock_plain_max); pk_clock_list | awk -v p="${_pm:-0}" '$1 >= p' | while read -r _c; do pk_clock_allowed "$_c" && echo "$_c"; done; }
# the over-volted clocks the kernel offers (for the menu's warning), and the opt-in written with what was accepted, or taken back
pk_clock_overvolted() { pk_clock_list | awk -v s="$PK_CLOCK_SAFE" '$1 > s'; }
pk_clock_optin_write() {
  mkdir -p "${PK_OVERVOLT%/*}" 2>/dev/null
  { echo "The user opted in to over-volted CPU clocks ($(pk_clock_overvolted | tr '\n' ' ')MHz at 1.40 V, above the 1.35 V the stock firmware uses)"
    echo "on $(date '+%Y-%m-%d %H:%M' 2>/dev/null), unit $(pk_unit_id 2>/dev/null), after the warnings: more heat, faster battery drain, possible freezes,"
    echo "and unknown long-term wear of the chip. Delete this file, or choose a lower CPU speed in the menu, to take it back."; } > "$PK_OVERVOLT" && sync
}
pk_clock_optin_remove() { rm -f "$PK_OVERVOLT"; sync; }

pk_game_mhz() {
  _gm=${POCKETTE_GAME_MHZ:-}
  [ -z "$_gm" ] && [ -r "$R/boot/pockette/game-mhz.txt" ] && _gm=$(head -n 1 "$R/boot/pockette/game-mhz.txt" | tr -d '\r ')
  if [ -z "$_gm" ] && [ -z "${POCKETTE_GAME_MHZ+x}" ] && [ ! -s "$R/boot/pockette/game-mhz.txt" ] && pk_clock_list | grep -qx "$PK_GAME_DEFAULT"; then _gm=$PK_GAME_DEFAULT; fi
  # an applied Device Calibration whose unit could not compute right above the plain table: no boost unless a person asked
  if [ -z "${POCKETTE_GAME_MHZ+x}" ] && [ ! -s "$R/boot/pockette/game-mhz.txt" ] && [ -r "$R/boot/pockette/calibration.conf" ] &&
     grep -qx "unit=$(pk_unit_id)" "$R/boot/pockette/calibration.conf"; then
    _cm=$(sed -n 's/^max_mhz=//p' "$R/boot/pockette/calibration.conf")
    case $_cm in ''|*[!0-9]*) ;; *) [ "$_cm" -lt "$PK_GAME_DEFAULT" ] && _gm= ;; esac
  fi
  [ "$_gm" = keep ] && _gm=
  printf '%s' "$_gm"
}

# pk_clock_save: what to put back (once; a second call keeps the first)
pk_clock_save() {
  [ -n "${CK_SAVED:-}" ] && return 0
  CK_GOV0=$(_ck_rd "$PK_CPUF/scaling_governor"); CK_BOOST0=$(_ck_rd "$PK_BOOST"); CK_MAX0=$(_ck_rd "$PK_CPUF/scaling_max_freq"); CK_SAVED=1
}

# pk_clock_set GOVERNOR MHZ: GOVERNOR "keep" or empty leaves it; MHZ empty leaves the clock. Says why on stderr and returns 1 when the
# clock cannot be had (not in the table, boost refused); the governor is set either way.
pk_clock_set() {
  pk_clock_save
  _g=$1; _m=$2; _rc=0
  [ -n "$_g" ] && [ "$_g" != keep ] && [ -n "$CK_GOV0" ] && [ "$_g" != "$(_ck_rd "$PK_CPUF/scaling_governor")" ] && echo "$_g" > "$PK_CPUF/scaling_governor" 2>/dev/null
  [ -n "$_m" ] || return 0
  if ! pk_clock_list | grep -qx "$_m"; then
    echo "clock: $_m MHz is not in this kernel's table ($(pk_clock_list | tr '\n' ' ')): left as it was" >&2; return 1
  fi
  if ! pk_clock_allowed "$_m"; then
    echo "clock: $_m MHz is over-volted and needs the opt-in (menu: Settings > CPU speed for games): left as it was" >&2; return 1
  fi
  if [ "$_m" -gt "$(pk_clock_plain_max)" ]; then
    { [ -w "$PK_BOOST" ] && echo 1 > "$PK_BOOST" 2>/dev/null; } || { echo "clock: boost could not be switched on for $_m MHz: left as it was" >&2; return 1; }
  elif [ "$(_ck_rd "$PK_BOOST")" = 1 ]; then
    echo 0 > "$PK_BOOST" 2>/dev/null
  fi
  # A boost clock: cap at the plain top first, so that the cap really changes next. The thermal cooling device already holds the limit at the
  # table's top, so on the first request after a boot neither boost nor writing that top changes the kernel's effective limit: it tells the
  # governor nothing and the CPU stays at the plain top while scaling_max_freq reads the boost clock (6.12.121, docs/CLOCK.md).
  [ "$_m" -gt "$(pk_clock_plain_max)" ] && echo "$(($(pk_clock_plain_max) * 1000))" > "$PK_CPUF/scaling_max_freq" 2>/dev/null
  echo "$((_m * 1000))" > "$PK_CPUF/scaling_max_freq" 2>/dev/null || { echo "clock: the cap could not be set to $_m MHz" >&2; _rc=1; }
  return $_rc
}

# pk_clock_restore: the governor, boost and cap from before pk_clock_set (boost first: switching it off lowers the cap)
pk_clock_restore() {
  [ -n "${CK_SAVED:-}" ] || return 0
  [ -n "$CK_BOOST0" ] && [ "$CK_BOOST0" != "$(_ck_rd "$PK_BOOST")" ] && echo "$CK_BOOST0" > "$PK_BOOST" 2>/dev/null
  [ -n "$CK_MAX0" ] && [ "$CK_MAX0" != "$(_ck_rd "$PK_CPUF/scaling_max_freq")" ] && echo "$CK_MAX0" > "$PK_CPUF/scaling_max_freq" 2>/dev/null
  [ -n "$CK_GOV0" ] && [ "$CK_GOV0" != "$(_ck_rd "$PK_CPUF/scaling_governor")" ] && echo "$CK_GOV0" > "$PK_CPUF/scaling_governor" 2>/dev/null
  CK_SAVED=
  return 0
}

# pk_clock_now: one line for a log: the governor, the cap, boost
pk_clock_now() {
  _mx=$(_ck_rd "$PK_CPUF/scaling_max_freq")
  case $(_ck_rd "$PK_BOOST") in 1) _b=on;; 0) _b=off;; *) _b='not offered';; esac
  printf '%s, %s MHz at most, boost %s' "$(_ck_rd "$PK_CPUF/scaling_governor" | grep . || echo ?)" "$([ -n "$_mx" ] && echo $((_mx / 1000)) || echo ?)" "$_b"
}

# ---- the highest clocks, for DOS (decided by the maintainer 2026-12-10: DOSBox runs at the top CPU clock and the top memory clock, on Panfrost)
# pk_clock_top: the highest CPU clock the kernel offers that is allowed (1416 MHz; 1512 only with the over-volt opt-in, and the kernel offers none)
pk_clock_top() { pk_clock_tops | sort -n | tail -n 1; }
# The memory clock: the PX30 DMC driver's devfreq device (kernel patches 0008 to 0013; none when the loader's BL31 lacks the DDR interface).
# pk_ddr_dev prints its folder; pk_ddr_mhz its clock now; pk_ddr_top holds it at the top of its table within max_freq (the driver is on the
# performance governor already; min_freq is raised too so that nothing can pick lower). 666 MHz stays behind the driver's cap (px30_dmc.max_mhz,
# docs/MEMORY-CLOCK.md): this never lifts it. pk_ddr_restore puts min_freq back.
pk_ddr_dev() { for _dd in "$R"/sys/class/devfreq/*; do case ${_dd##*/} in *dmc*) echo "$_dd"; return 0;; esac; done; return 1; }
pk_ddr_mhz() { _dv=$(pk_ddr_dev) || return 1; _df=$(_ck_rd "$_dv/cur_freq"); [ -n "$_df" ] && echo $((_df / 1000000)); }
pk_ddr_top() {
  _dv=$(pk_ddr_dev) || return 1
  DDR_MIN0=$(_ck_rd "$_dv/min_freq"); DDR_GOV0=$(_ck_rd "$_dv/governor")
  _dmax=$(_ck_rd "$_dv/max_freq")
  _dtop=$(tr ' ' '\n' < "$_dv/available_frequencies" 2>/dev/null | grep -E '^[0-9]+$' | awk -v m="${_dmax:-0}" 'm == 0 || $1 <= m' | sort -n | tail -n 1)
  [ -n "$_dtop" ] || return 1
  [ "$DDR_GOV0" = performance ] || echo performance > "$_dv/governor" 2>/dev/null
  echo "$_dtop" > "$_dv/min_freq" 2>/dev/null
  DDR_SET=$_dv
}
pk_ddr_restore() {
  [ -n "${DDR_SET:-}" ] || return 0
  [ -n "$DDR_MIN0" ] && echo "$DDR_MIN0" > "$DDR_SET/min_freq" 2>/dev/null
  [ -n "$DDR_GOV0" ] && [ "$DDR_GOV0" != performance ] && echo "$DDR_GOV0" > "$DDR_SET/governor" 2>/dev/null
  DDR_SET=
  return 0
}

# ---- to try: the GPU's clock held at its top for a game, to tell a GPU-bound game from a CPU-bound one (the GPU stayed at 200 MHz in most
# games on the unit). Only with the file pockette/gpu-performance on the boot drive. pk_gpu_release puts the governor back.
pk_gpu_hold() {
  [ -e "$R/boot/pockette/gpu-performance" ] || return 1
  for _gd in "$R"/sys/class/devfreq/*gpu*; do
    [ -r "$_gd/governor" ] || continue
    GPU_GOV0=$(_ck_rd "$_gd/governor")
    { echo performance > "$_gd/governor"; } 2>/dev/null || return 1
    GPU_HELD=$_gd; return 0
  done
  return 1
}
pk_gpu_release() { [ -n "${GPU_HELD:-}" ] && [ -n "$GPU_GOV0" ] && { echo "$GPU_GOV0" > "$GPU_HELD/governor"; } 2>/dev/null; GPU_HELD=; return 0; }

# The SoC's thermal zone under the power_allocator governor (docs/CLOCK.md): our kernel's default is step_wise, which let four busy cores pass
# 100 C in 10 s and reach the 115 C power-off on a Soy Sauce, where power_allocator held about 82 C (Arch R dbe2ff6, read 2026-12-15; untested
# here). Writes only where the zone offers it; an empty file pockette/thermal-step-wise on the boot drive keeps the kernel's default.
# pk_thermal_policy [POLICY]: 0 when at least one zone took it.
pk_thermal_policy() {
  _tp=${1:-power_allocator}; _tn=0
  [ -e "$R/boot/pockette/thermal-step-wise" ] && [ -z "${1:-}" ] && return 1
  for _tz in "$R"/sys/class/thermal/thermal_zone*; do
    [ "$(_ck_rd "$_tz/type")" = soc-thermal ] || continue
    case " $(_ck_rd "$_tz/available_policies") " in *" $_tp "*) ;; *) continue;; esac
    echo "$_tp" > "$_tz/policy" 2>/dev/null && [ "$(_ck_rd "$_tz/policy")" = "$_tp" ] && _tn=$((_tn + 1))
  done
  [ "$_tn" -gt 0 ]
}
