# A playing app's hold on the CPU clock (docs/APPS.md, "Holding the CPU clock while playing"). Sourced after common.sh, never run.
# busybox ash, dash, bash. WHY: under schedutil a decoder busy in short bursts may not raise the clock (nttplay sat at 600 MHz, 2026-12-14).
# An app asks with a file /run/pockette/cpu-hold/<its pid> holding a clock in MHz (empty: 1296); it removes the file when it stops playing.
# pockette-hotplug calls pk_cpu_hold_tick every second: the policy's lowest clock is raised to the highest asked (never above the plain
# top or the current cap) while such a process lives, and put back after. Globs and reads only, no process. The USB earphone hold
# (usbaudio.sh) uses the same setting: it reads PK_CPUH_STATE so that neither puts back the other's clock.
PK_CPUH_DIR=$RUN/cpu-hold
PK_CPUH_STATE=$RUN/cpu-hold.state           # the lowest clock from before the first hold
PK_CPUH_DEFAULT=${PK_CPUH_DEFAULT:-1296}    # the plain top: never a boost clock for a hold

_cpuh_rd() { _chv=; [ -r "$1" ] && read -r _chv < "$1"; }

pk_cpu_hold_tick() {
  _cf=$R/sys/devices/system/cpu/cpu0/cpufreq
  _want=0
  for _h in "$PK_CPUH_DIR"/*; do
    [ -e "$_h" ] || continue
    case ${_h##*/} in *[!0-9]*) rm -f "$_h"; continue ;; esac
    [ -d "$R/proc/${_h##*/}" ] || { rm -f "$_h"; continue; }   # the app ended without removing it
    _cpuh_rd "$_h"; case $_chv in ''|*[!0-9]*) _chv=$PK_CPUH_DEFAULT ;; esac
    [ "${#_chv}" -le 4 ] && [ "$_chv" -le "$PK_CPUH_DEFAULT" ] || _chv=$PK_CPUH_DEFAULT
    [ "$_chv" -gt "$_want" ] && _want=$_chv
  done
  [ "$_want" -gt 0 ] || [ -e "$PK_CPUH_STATE" ] || return 0
  if [ "$_want" -gt 0 ]; then
    if [ ! -e "$PK_CPUH_STATE" ]; then
      _b=
      [ -r "$RUN/usb-audio-hold" ] && read -r _ _ _b < "$RUN/usb-audio-hold"   # USB holds now: its saved clock is the one from before
      case $_b in ''|-) _cpuh_rd "$_cf/scaling_min_freq"; _b=$_chv ;; esac
      echo "$_b" > "$PK_CPUH_STATE"
    fi
    _k=$((_want * 1000)); _cpuh_rd "$_cf/scaling_max_freq"; [ -n "$_chv" ] && [ "$_k" -gt "$_chv" ] && _k=$_chv
    _cpuh_rd "$_cf/scaling_min_freq"
    [ -n "$_chv" ] && [ "$_chv" -lt "$_k" ] && { echo "$_k" > "$_cf/scaling_min_freq"; } 2>/dev/null
  else
    # nobody asks any more: put back, unless the USB hold is on (it puts the same value back itself)
    if [ ! -e "$RUN/usb-audio-hold" ]; then _b=; read -r _b < "$PK_CPUH_STATE"; [ -n "$_b" ] && { echo "$_b" > "$_cf/scaling_min_freq"; } 2>/dev/null; fi
    rm -f "$PK_CPUH_STATE"
  fi
  return 0
}
