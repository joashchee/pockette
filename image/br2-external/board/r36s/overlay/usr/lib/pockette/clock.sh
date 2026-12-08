# The CPU's governor and top clock for a game or a check (docs/CLOCK.md). Sourced after common.sh, never run. busybox ash, dash, bash.
# One cluster, one clock, one policy (cpu0). Our kernel's table stops at 1296 MHz; 1416 and 1512 are boost entries (kernel patch 0007),
# used only while /sys/devices/system/cpu/cpufreq/boost is 1. pk_clock_set switches boost on only for a clock above the plain table, caps
# the policy at the clock asked, and pk_clock_restore puts back the governor, boost and cap that were there before.
#
# The clock a game runs at: POCKETTE_GAME_MHZ, else the first line of pockette/game-mhz.txt on the boot drive, else none (the kernel's
# plain table, 1296 MHz at most). "keep" or empty leaves the clock alone.
PK_CPUF=$R/sys/devices/system/cpu/cpu0/cpufreq
PK_BOOST=$R/sys/devices/system/cpu/cpufreq/boost

_ck_rd() { _cv=; [ -r "$1" ] && read -r _cv < "$1"; printf '%s' "$_cv"; }
_ck_mhz() { tr ' ' '\n' < "$1" 2>/dev/null | grep -E '^[0-9]+$' | awk '{ print $1 / 1000 }'; }

# the plain table's top and every top clock offered (plain and boost), in MHz, lowest first
pk_clock_plain_max() { _ck_mhz "$PK_CPUF/scaling_available_frequencies" | sort -n | tail -n 1; }
pk_clock_list() { { _ck_mhz "$PK_CPUF/scaling_available_frequencies"; _ck_mhz "$PK_CPUF/scaling_boost_frequencies"; } | sort -n -u; }
# the clocks worth comparing: the plain top and every boost clock above it
pk_clock_tops() { _pm=$(pk_clock_plain_max); pk_clock_list | awk -v p="${_pm:-0}" '$1 >= p'; }

pk_game_mhz() {
  _gm=${POCKETTE_GAME_MHZ:-}
  [ -z "$_gm" ] && [ -r "$R/boot/pockette/game-mhz.txt" ] && _gm=$(head -n 1 "$R/boot/pockette/game-mhz.txt" | tr -d '\r ')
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
  if [ "$_m" -gt "$(pk_clock_plain_max)" ]; then
    { [ -w "$PK_BOOST" ] && echo 1 > "$PK_BOOST" 2>/dev/null; } || { echo "clock: boost could not be switched on for $_m MHz: left as it was" >&2; return 1; }
  elif [ "$(_ck_rd "$PK_BOOST")" = 1 ]; then
    echo 0 > "$PK_BOOST" 2>/dev/null
  fi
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
