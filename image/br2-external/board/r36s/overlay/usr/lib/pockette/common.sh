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
# command-line tools installed from a card or the network (pockette-apps), after the image's own commands
case ":$PATH:" in *":$R/data/apps/.bin:"*) ;; *) PATH="$PATH:$R/data/apps/.bin"; export PATH ;; esac
have() { command -v "$1" >/dev/null 2>&1; }
# the time zone a person chose (pockette-clock), as TZ for every script and what it starts: whole hours from UTC; POSIX writes it backwards
if [ -r "$R/boot/pockette/timezone" ] && read -r _tz < "$R/boot/pockette/timezone"; then
  case $_tz in   # the name in <> must be at least three characters (glibc ignores the whole TZ otherwise)
    -[1-9]) export TZ="<-0${_tz#-}>${_tz#-}" ;;
    -1[0-2]) export TZ="<$_tz>${_tz#-}" ;;
    [1-9]) export TZ="<+0$_tz>-$_tz" ;;
    1[0-4]) export TZ="<+$_tz>-$_tz" ;;
    0|-0) export TZ=UTC0 ;;
  esac
fi
# USB headphones and sound cards (2026-12-09, docs/R36S-AUDIO.md, "USB audio"): the first USB sound card that can play. pk_usb_scan sets PK_USB to
# "<index> <id> <device>" (or nothing) without a process, so a watcher can call it every second; pk_usb_card prints it (status 1 when none).
# The kernel makes /proc/asound/cardN/usbid only for a USB card and pcmDp only for a playback device (a microphone alone has none).
# POCKETTE_USB_AUDIO or a one-line file pockette-usb-audio on the boot drive: auto (the default: headphones and sound cards, not instruments), any (a USB card
# with a MIDI port too) or off (sound stays on the board's own output).
pk_usb_scan() {
  PK_USB=
  _ua=${POCKETTE_USB_AUDIO:-}; [ -z "$_ua" ] && [ -r "$R/boot/pockette-usb-audio" ] && read -r _ua < "$R/boot/pockette-usb-audio"
  [ "$_ua" = off ] && return 1
  for _ud in "$R"/proc/asound/card[0-9]*; do
    [ -e "$_ud/usbid" ] || continue
    # a USB card with a MIDI port is an instrument (a synth, a keyboard), not headphones: sound is not sent to it on its own (the FM-1's USB audio
    # distorted, 2026-12-12; docs/MIDI-CHECK.md). POCKETTE_USB_AUDIO=any (or the file) takes it anyway.
    [ "$_ua" = any ] || [ -z "$(ls "$_ud"/midi[0-9]* 2>/dev/null)" ] || continue
    _up=; for _ux in "$_ud"/pcm[0-9]*p; do [ -e "$_ux" ] && { _up=${_ux##*/pcm}; _up=${_up%p}; break; }; done
    [ -n "$_up" ] || continue
    _ui=; read -r _ui < "$_ud/id" 2>/dev/null
    PK_USB="${_ud##*card} ${_ui:-usb} $_up"; return 0
  done
  return 1
}
pk_usb_card() { pk_usb_scan; [ -n "$PK_USB" ] && echo "$PK_USB"; }
pk_usb_policy() { _up=${POCKETTE_USB_AUDIO:-}; [ -z "$_up" ] && [ -r "$R/boot/pockette-usb-audio" ] && read -r _up < "$R/boot/pockette-usb-audio"; case $_up in off) echo off;; any) echo any;; *) echo auto;; esac; }
# pk_writable DIR: can a file be made in DIR. Not "test -w": busybox's says yes to root even on a read-only mount (the built-in games, 0.0.8)
pk_writable() { _wt=$1/.pockette-w.$$; ( : > "$_wt" ) 2>/dev/null && rm -f "$_wt"; }
mkdir -p "$RUN" 2>/dev/null

# A wait outside the menu (the boot's scripts; inside it watch_job does this): after DELAY seconds, the text and a count of seconds on the
# screen and the soft ping every 4 s, then the done or error cue. Nothing at all when the work ends before DELAY.
PK_WAIT_PID=
pk_wait_start() {   # pk_wait_start TEXT [DELAY_S]
  rm -f "$RUN/wait-shown"
  ( sleep "${2:-0}"; _tty=${PK_TTY:-/dev/tty0}; : > "$RUN/wait-shown"
    printf '%s\n' "$1" >> "$_tty"
    have pockette-sound && pockette-sound >/dev/null 2>&1   # the boot's sound script has not run yet
    _t=0
    while :; do
      printf '\r  %s s ' "$_t" >> "$_tty"
      [ $((_t % 4)) -eq 0 ] && have pockette-cue && pockette-cue working
      sleep 1; _t=$((_t+1))
    done ) > /dev/null 2>&1 &
  PK_WAIT_PID=$!
}
pk_wait_stop() {   # pk_wait_stop [EXIT_STATUS]
  [ -n "$PK_WAIT_PID" ] || return 0
  kill "$PK_WAIT_PID" 2>/dev/null; wait "$PK_WAIT_PID" 2>/dev/null; PK_WAIT_PID=
  [ -e "$RUN/wait-shown" ] || return 0
  rm -f "$RUN/wait-shown"; { printf '\033[r\n' >> "${PK_TTY:-/dev/tty0}"; } 2>/dev/null   # a stage screen's scroll region ends with it
  have pockette-cue || return 0
  if [ "${1:-0}" -eq 0 ]; then pockette-cue 'done'; else pockette-cue error; fi
}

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
