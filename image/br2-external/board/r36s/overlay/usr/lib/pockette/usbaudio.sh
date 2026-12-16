# While sound plays on USB headphones: the USB controller's interrupt off CPU0 and the CPU clock held up (docs/R36S-AUDIO.md, "USB audio").
# Sourced after common.sh, never run. busybox ash, dash, bash.
# WHY (on a unit, 2026-12-15, a high-speed USB-C headset on the OTG port, Hydrolik's playback report): USB earphones stuttered where the speaker
# and the 3.5 mm jack played clean, and every buffer above ALSA was on time. Below it the dwc2 host took about 10000 interrupts a second, all on
# CPU0 (in host mode it handles each 125 us microframe itself), while schedutil moved the clock between 600 and 1296 MHz about 100 times a second.
# So while a USB card is the output: the interrupt goes to CPU3 (PK_USBA_CPUMASK) and the policy's lowest clock is raised to its top plain
# clock, so it no longer switches; both go back when the USB card goes. Costs battery while USB sound is routed (to be measured).
# pockette/usb-audio-hold.txt on the boot drive, first line: "off" (neither, to compare), "irq" (the interrupt only), "clock" (the clock only),
# or a clock in MHz (both, held at least there). Nothing there: both, at the top plain clock. Heard on two units (2026-12-15): the stutter gone.
# A light crackle stayed (2026-12-16, u-a1a10604): at 48000 Hz too (not the rate converter), not in silence (not power noise), not with the same
# headset on a computer, nor on r3i6nos's stock kernel (its own USB driver). The cores' deep sleep (PSCI cpu-sleep) takes 250 us to wake from,
# two microframes: so the interrupt's core is also kept out of every idle state but the first (WFI) while held, put back with the rest.
# "sleep" in the file: both as above but that core may sleep (the 1d27040 hold, to compare). Not run on a unit.
PK_USBA_DEV=${PK_USBA_DEV:-ff300000.usb}
PK_USBA_CPUMASK=${PK_USBA_CPUMASK:-8}
PK_USBA_CONF=$R/boot/pockette/usb-audio-hold.txt
PK_USBA_STATE=$RUN/usb-audio-hold
PK_USBA_CPUF=$R/sys/devices/system/cpu/cpu0/cpufreq

_usba_rd() { _ubv=; [ -r "$1" ] && read -r _ubv < "$1"; printf '%s' "$_ubv"; }
# the controller's interrupt number, from /proc/interrupts (its line names the device); empty when it is not there (unbound, or another board)
pk_usba_irq() { sed -n "s/^ *\([0-9][0-9]*\):.*$PK_USBA_DEV.*/\1/p" "$R/proc/interrupts" 2>/dev/null | head -n 1; }
pk_usba_mode() { _m=$(sed -n '1{s/[[:space:]]//g;p;}' "$PK_USBA_CONF" 2>/dev/null); case $_m in off|irq|clock|sleep|[0-9]*) echo "$_m" ;; *) echo both ;; esac; }
PK_USBA_CPUS=$R/sys/devices/system/cpu
# the idle states past the first on each core of the mask: their "disable" files
_usba_idle_files() { _c=0; while [ "$_c" -lt 8 ]; do [ $(( 0x$PK_USBA_CPUMASK >> _c & 1 )) = 1 ] && for _f in "$PK_USBA_CPUS/cpu$_c"/cpuidle/state[1-9]/disable; do [ -e "$_f" ] && echo "$_f"; done; _c=$((_c + 1)); done; }
_usba_top() { tr ' ' '\n' < "$PK_USBA_CPUF/scaling_available_frequencies" 2>/dev/null | grep -E '^[0-9]+$' | sort -n | tail -n 1; }

# pk_usba_hold: hold both (as pockette/usb-audio-hold.txt says). Once: a second call while held moves the interrupt again (a USB port restart
# frees and asks for it again, so its setting is lost) but keeps what to put back. Prints one line of what it did.
pk_usba_hold() {
  _m=$(pk_usba_mode); [ "$_m" = off ] && { pk_usba_release; echo "usb audio hold: off (pockette/usb-audio-hold.txt)"; return 0; }
  _irq=; _aff0=; _min0=
  [ -r "$PK_USBA_STATE" ] && read -r _irq _aff0 _min0 < "$PK_USBA_STATE"
  [ "$_irq" = - ] && _irq=; [ "$_aff0" = - ] && _aff0=; [ "$_min0" = - ] && _min0=
  _say=
  if [ "$_m" != clock ]; then
    _i=$(pk_usba_irq)
    if [ -n "$_i" ] && [ -w "$R/proc/irq/$_i/smp_affinity" ]; then
      [ "$_i" = "$_irq" ] || { _irq=$_i; _aff0=$(_usba_rd "$R/proc/irq/$_i/smp_affinity"); }
      if { echo "$PK_USBA_CPUMASK" > "$R/proc/irq/$_i/smp_affinity"; } 2>/dev/null; then _say="interrupt $_i on cpu mask $PK_USBA_CPUMASK"; else _say="interrupt $_i refused the move"; fi
    else _say="no $PK_USBA_DEV interrupt to move"; fi
  fi
  if [ "$_m" != clock ] && [ "$_m" != sleep ]; then   # the interrupt's core kept awake enough: no idle state past WFI
    _n=0; for _f in $(_usba_idle_files); do
      [ "$(_usba_rd "$_f")" = 1 ] && continue                     # already off (by us before, or by someone else): not ours to put back
      { echo 1 > "$_f"; } 2>/dev/null && { echo "$_f" >> "$PK_USBA_STATE.idle"; _n=$((_n + 1)); }
    done
    _t=$(grep -c . "$PK_USBA_STATE.idle" 2>/dev/null); [ "${_t:-0}" -gt 0 ] && _say="${_say:+$_say, }${_t} deep idle state(s) off"
  else pk_usba_wake; fi
  if [ "$_m" != irq ] && [ -w "$PK_USBA_CPUF/scaling_min_freq" ]; then
    case $_m in [0-9]*) _k=$((_m * 1000)) ;; *) _k=$(_usba_top) ;; esac
    _mx=$(_usba_rd "$PK_USBA_CPUF/scaling_max_freq"); [ -n "$_mx" ] && [ -n "$_k" ] && [ "$_k" -gt "$_mx" ] && _k=$_mx
    [ -n "$_min0" ] || { [ -r "$RUN/cpu-hold.state" ] && read -r _min0 < "$RUN/cpu-hold.state"; }   # an app holds it (cpuhold.sh): take its "before"
    [ -n "$_min0" ] || _min0=$(_usba_rd "$PK_USBA_CPUF/scaling_min_freq")
    if [ -n "$_k" ] && { echo "$_k" > "$PK_USBA_CPUF/scaling_min_freq"; } 2>/dev/null; then _say="${_say:+$_say, }clock at least $((_k / 1000)) MHz"; else _say="${_say:+$_say, }the clock refused"; fi
  fi
  echo "${_irq:--} ${_aff0:--} ${_min0:--}" > "$PK_USBA_STATE"
  echo "usb audio hold: ${_say:-nothing to do}"
}
# pk_usba_wake: the idle states it switched off, on again
pk_usba_wake() { [ -r "$PK_USBA_STATE.idle" ] || return 0; while read -r _f; do [ -n "$_f" ] && { echo 0 > "$_f"; } 2>/dev/null; done < "$PK_USBA_STATE.idle"; rm -f "$PK_USBA_STATE.idle"; }
# pk_usba_release: put back what pk_usba_hold changed; nothing when nothing is held
pk_usba_release() {
  pk_usba_wake
  [ -r "$PK_USBA_STATE" ] || return 0
  _irq=; _aff0=; _min0=; read -r _irq _aff0 _min0 < "$PK_USBA_STATE"
  [ "${_irq:--}" != - ] && [ "${_aff0:--}" != - ] && { echo "$_aff0" > "$R/proc/irq/$_irq/smp_affinity"; } 2>/dev/null
  [ "${_min0:--}" != - ] && { echo "$_min0" > "$PK_USBA_CPUF/scaling_min_freq"; } 2>/dev/null
  rm -f "$PK_USBA_STATE"
}
# pk_usba_status: one line for the sound status and the device report
pk_usba_status() {
  _i=$(pk_usba_irq); _a=-; [ -n "$_i" ] && _a=$(_usba_rd "$R/proc/irq/$_i/smp_affinity")
  _h=no; [ -r "$PK_USBA_STATE" ] && _h=yes
  _u=; for _f in $(_usba_idle_files); do _u="$_u ${_f%/disable}"; done
  _sl=; for _d in $_u; do _sl="$_sl ${_d#$PK_USBA_CPUS/}:$(_usba_rd "$_d/usage")"; done   # times each deep state was entered since boot
  echo "usb audio hold: $_h (mode $(pk_usba_mode)), interrupt ${_i:--} on mask ${_a:--}, deep idle off $(grep -c . "$PK_USBA_STATE.idle" 2>/dev/null || echo 0), clock min $(( $(_usba_rd "$PK_USBA_CPUF/scaling_min_freq" | grep . || echo 0) / 1000 )) MHz, now $(( $(_usba_rd "$PK_USBA_CPUF/scaling_cur_freq" | grep . || echo 0) / 1000 )) MHz; deep sleeps${_sl:- -}"
}
