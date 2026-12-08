# Shared by the pockette-* scripts (busybox ash, dash, bash). Sourced, never run.
# PK_ROOT = a copy of / (tests); PK_CARD = the ALSA card (0); PK_I2C_BUS / PK_I2C_ADDR = where the RK817 codec sits (bus 0, 0x20).
R=${PK_ROOT:-}
RUN=$R/run/pockette
CARD=${PK_CARD:-0}
I2C_BUS=${PK_I2C_BUS:-0}
I2C_ADDR=${PK_I2C_ADDR:-0x20}
TAB=$(printf '\t')
NL='
'
# The output policy (2026-12-07, from the unit): the HP route plays through the speaker on this board, as r3i6nos found on the stock kernel, and the SPK route stayed
# silent. So the default is HP always. POCKETTE_ROUTE or a one-line file pockette-route on the boot drive picks: HP (default), SPK, or jack (SPK with nothing plugged in, else HP).
[ -z "${POCKETTE_ROUTE:-}" ] && [ -r "$R/boot/pockette-route" ] && read -r POCKETTE_ROUTE < "$R/boot/pockette-route"
pk_want_route() {   # pk_want_route [jack-reading]: the route the policy asks for
  case ${POCKETTE_ROUTE:-HP} in
    jack) _j=${1:-$(pk_jack)}; [ "$_j" = in ] && echo HP || echo SPK ;;
    SPK) echo SPK ;;
    *) echo HP ;;
  esac
}
have() { command -v "$1" >/dev/null 2>&1; }
# pk_writable DIR: can a file be made in DIR. Not "test -w": busybox's says yes to root even on a read-only mount (the built-in games, 0.0.8)
pk_writable() { _wt=$1/.pockette-w.$$; ( : > "$_wt" ) 2>/dev/null && rm -f "$_wt"; }
mkdir -p "$RUN" 2>/dev/null

# uptime in hundredths of a second, no leading zeros: the clock of the events file (it only rises)
pk_cs() {
  read -r _u _ < "$R/proc/uptime" 2>/dev/null || { echo 0; return; }
  _n=${_u%.*}${_u#*.}
  while [ "${_n#0}" != "$_n" ]; do _n=${_n#0}; done
  echo "${_n:-0}"
}

# the event node ("event3") of the input device whose name matches an awk regular expression
pk_input_by_name() {
  awk -v pat="$1" '/^N: /{f = ($0 ~ pat)} /^H: Handlers=/{ if (f) for (i = 1; i <= NF; i++) { x = $i; sub(/^Handlers=/, "", x); if (x ~ /^event[0-9]+$/) { print x; exit } } }' "$R/proc/bus/input/devices" 2>/dev/null
}
# the event node of the headphone jack: an input device that reports SW_HEADPHONE_INSERT (bit 2 of its SW bitmap)
pk_jack_device() {
  awk '/^I: /{ev=""} /^H: Handlers=/{for (i = 1; i <= NF; i++) { x = $i; sub(/^Handlers=/, "", x); if (x ~ /^event[0-9]+$/) ev = x } }
       /^B: SW=/{v=$2; sub(/^SW=/, "", v); c=substr(v, length(v)); if (ev != "" && index("4567cdefCDEF", c)) { print ev; exit } }' "$R/proc/bus/input/devices" 2>/dev/null
}

# an ALSA control's ": values=" payload (first line), e.g. pk_val 'name=Master Playback Volume'
pk_val() { amixer -c "$CARD" cget "$@" 2>/dev/null | sed -n 's/^ *: values=//p' | head -n 1; }
# the jack as the sound card says it (the kernel has applied the device tree's polarity): in | out | unknown
pk_jack() {
  for _n in 'Headphones Jack' 'Headphone Jack'; do
    _v=$(pk_val "iface=CARD,name=$_n")
    case $_v in on) echo in; return;; off) echo out; return;; esac
  done
  echo unknown
}
# the jack as the input device says it (evtest --query exits 10 when the switch is set): in | out | unknown
pk_jack_input() {
  _d=$(pk_jack_device); [ -n "$_d" ] && have evtest || { echo unknown; return; }
  evtest --query "$R/dev/input/$_d" EV_SW SW_HEADPHONE_INSERT >/dev/null 2>&1
  case $? in 10) echo in;; 0) echo out;; *) echo unknown;; esac
}
# the output the codec's Playback Mux is set to: HP | SPK | ""
pk_mux() {
  amixer -c "$CARD" cget name='Playback Mux' 2>/dev/null | awk -F"'" '/Item #/{n=$1; sub(/.*#/, "", n); sub(/ .*/, "", n); it[n]=$2} /: values=/{c=$0; sub(/.*values=/, "", c)} END{print it[c]}'
}
# a codec register, as the I2C tool prints it ("0x11"), or nothing
pk_reg() { i2cget -f -y "$I2C_BUS" "$I2C_ADDR" "$1" 2>/dev/null; }

# bit 4 of AHP_CP (0x3f) is the speaker's headphone charge pump, bit 3 its discharge LDO: on means bit 4 set and bit 3 clear (docs/R36S-AUDIO.md)
pk_pump_on() { [ -n "$1" ] && [ $(( $1 & 0x10 )) -ne 0 ] && [ $(( $1 & 0x08 )) -eq 0 ]; }

# the events file (docs/MENU.md): the one writer is pockette-hotplug, which calls this
pk_append_event() {
  _f=$RUN/events
  printf '%s\t%s\t%s\n' "$(pk_cs)" "$1" "$2" >> "$_f"
  _c=$(wc -l < "$_f")
  if [ "${_c:-0}" -gt 60 ]; then tail -n 40 "$_f" > "$_f.tmp" && mv "$_f.tmp" "$_f"; fi
}
# which R36S this is, and its results folder on BOOT (docs/UNITS.md)
. "${PK_LIB:-/usr/lib/pockette}/unit.sh"
