# While sound plays on USB headphones: the USB controller's interrupt off CPU0 and the CPU clock held up (docs/R36S-AUDIO.md, "USB audio").
# Sourced after common.sh, never run. busybox ash, dash, bash.
# WHY (on a unit, 2026-12-15, a high-speed USB-C headset on the OTG port, Hydrolik's playback report): USB earphones stuttered where the speaker
# and the 3.5 mm jack played clean, and every buffer above ALSA was on time. Below it the dwc2 host took about 10000 interrupts a second, all on
# CPU0 (in host mode it handles each 125 us microframe itself), while schedutil moved the clock between 600 and 1296 MHz about 100 times a second.
# So while a USB card is the output: the interrupt goes to CPU3 (PK_USBA_CPUMASK) and the policy's lowest clock is raised to its top plain
# clock, so it no longer switches; both go back when the USB card goes. Costs battery while USB sound is routed (to be measured).
# pockette/usb-audio-hold.txt on the boot drive, first line: "off" (neither, to compare), "irq" (the interrupt only), "clock" (the clock only),
# or a clock in MHz (both, held at least there). Nothing there: both, at the top plain clock. Not run on a unit yet.
PK_USBA_DEV=${PK_USBA_DEV:-ff300000.usb}
PK_USBA_CPUMASK=${PK_USBA_CPUMASK:-8}
PK_USBA_CONF=$R/boot/pockette/usb-audio-hold.txt
PK_USBA_STATE=$RUN/usb-audio-hold
PK_USBA_CPUF=$R/sys/devices/system/cpu/cpu0/cpufreq

_usba_rd() { _ubv=; [ -r "$1" ] && read -r _ubv < "$1"; printf '%s' "$_ubv"; }
# the controller's interrupt number, from /proc/interrupts (its line names the device); empty when it is not there (unbound, or another board)
pk_usba_irq() { sed -n "s/^ *\([0-9][0-9]*\):.*$PK_USBA_DEV.*/\1/p" "$R/proc/interrupts" 2>/dev/null | head -n 1; }
pk_usba_mode() { _m=$(sed -n '1{s/[[:space:]]//g;p;}' "$PK_USBA_CONF" 2>/dev/null); case $_m in off|irq|clock|[0-9]*) echo "$_m" ;; *) echo both ;; esac; }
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
  if [ "$_m" != irq ] && [ -w "$PK_USBA_CPUF/scaling_min_freq" ]; then
    case $_m in [0-9]*) _k=$((_m * 1000)) ;; *) _k=$(_usba_top) ;; esac
    _mx=$(_usba_rd "$PK_USBA_CPUF/scaling_max_freq"); [ -n "$_mx" ] && [ -n "$_k" ] && [ "$_k" -gt "$_mx" ] && _k=$_mx
    [ -n "$_min0" ] || _min0=$(_usba_rd "$PK_USBA_CPUF/scaling_min_freq")
    if [ -n "$_k" ] && { echo "$_k" > "$PK_USBA_CPUF/scaling_min_freq"; } 2>/dev/null; then _say="${_say:+$_say, }clock at least $((_k / 1000)) MHz"; else _say="${_say:+$_say, }the clock refused"; fi
  fi
  echo "${_irq:--} ${_aff0:--} ${_min0:--}" > "$PK_USBA_STATE"
  echo "usb audio hold: ${_say:-nothing to do}"
}
# pk_usba_release: put back what pk_usba_hold changed; nothing when nothing is held
pk_usba_release() {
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
  echo "usb audio hold: $_h (mode $(pk_usba_mode)), interrupt ${_i:--} on mask ${_a:--}, clock min $(( $(_usba_rd "$PK_USBA_CPUF/scaling_min_freq" | grep . || echo 0) / 1000 )) MHz, now $(( $(_usba_rd "$PK_USBA_CPUF/scaling_cur_freq" | grep . || echo 0) / 1000 )) MHz"
}
