# The console UI of the menu and the sound check: keys from the pad, a scroll region under a top bar, and the TOAST over that bar.
# Sourced after common.sh. Tests set PK_KEYFILE (one key a line; "t+N" moves the clock N hundredths; the file's end is "eof") and FAKE_NOW.
ROWS=30; COLS=80
# never "set --" here: a sourced file's top level would replace the script's own arguments (--prepare, --item), as it did on the unit (2026-12-13)
_sz=$(stty size 2>/dev/null); case $_sz in [0-9]*" "[0-9]*) ROWS=${_sz% *}; COLS=${_sz#* };; esac
EV=$RUN/events
FAKE_NOW=${FAKE_NOW:-1000}
EOF_SEEN=0
KEY=
VOLP=
now_cs() { if [ -n "${PK_KEYFILE:-}" ]; then echo "$FAKE_NOW"; else pk_cs; fi; }
nap() { sleep "${PK_NAP:-$1}"; }

# ---- keys ------------------------------------------------------------------------------------------------------------------------
keys_start() {
  if [ -n "${PK_KEYFILE:-}" ]; then exec 4< "$PK_KEYFILE"; return; fi
  mkfifo "$RUN/keys.$$" && exec 4<>"$RUN/keys.$$" && rm -f "$RUN/keys.$$"
  dev=$(pk_input_by_name 'Gamepad|joypad')
  [ -n "$dev" ] && have evtest || return 0
  ( evtest "$R/dev/input/$dev" 2>/dev/null | while read -r l; do
      case $l in *"value 1") ;; *) continue ;; esac
      case $l in
        *BTN_DPAD_UP*) k=up ;; *BTN_DPAD_DOWN*) k=down ;; *BTN_DPAD_LEFT*) k=left ;; *BTN_DPAD_RIGHT*) k=right ;;
        *BTN_EAST*) k=a ;; *BTN_SOUTH*) k=b ;; *BTN_NORTH*) k=x ;; *BTN_WEST*) k=y ;;
        *BTN_TRIGGER_HAPPY2\)*) k=start ;; *BTN_TRIGGER_HAPPY1\)*) k=select ;; *BTN_TL\)*) k=l1 ;; *BTN_TR\)*) k=r1 ;;
        *) continue ;;
      esac
      printf '%s\n' "$k" >&4
    done ) &
  KEYPID=$!
}
keys_stop() { [ -n "${KEYPID:-}" ] && kill "$KEYPID" 2>/dev/null; return 0; }
getkey() {   # waits up to $1 seconds: KEY is the key name, or empty when the time was up
  KEY=
  if [ -n "${PK_KEYFILE:-}" ]; then
    read -r KEY <&4 || KEY=eof
    case $KEY in t+*) FAKE_NOW=$(( FAKE_NOW + ${KEY#t+} )); KEY= ;; "!"*) eval "${KEY#!}"; KEY= ;; esac   # tests only: "!cmd" changes the fake world between presses
  else read -t "${1:-1}" -r KEY <&4 || KEY=; fi
  [ "$KEY" = eof ] && EOF_SEEN=1
  return 0
}

# ---- the toast (feature parity with r3i6nos's r3i6nos_toast: 3 s for a change, an error stays until a key and that key is used up) ----
T_SHOW=0; T_ERR=0; T_TEXT=; T_UNTIL=0; T_DIRTY=1; QI=; QE=; QIN=0; SEEN=0
toast_init() {
  SEEN=0
  [ -r "$EV" ] && while IFS="$TAB" read -r ns _ _; do SEEN=$ns; done < "$EV"     # the file's history is not news
  T_SHOW=0; QI=; QE=; QIN=0; T_DIRTY=1
}
toast_poll() {
  _cv=; [ -r "$RUN/connected" ] && read -r _cv < "$RUN/connected"; [ "$_cv" = "${MARKS_SEEN:-}" ] || { MARKS_SEEN=$_cv; T_DIRTY=1; }
  [ -r "$EV" ] && while IFS="$TAB" read -r ns lv tx; do
    [ "$ns" -gt "$SEEN" ] 2>/dev/null || continue
    SEEN=$ns
    case $tx in "Volume "*"%"*) VOLP=${tx#Volume }; VOLP=${VOLP%%%*}; T_DIRTY=1 ;; esac
    if [ "$lv" = error ]; then QE="$QE$tx$NL"
    else
      QI="$QI$tx$NL"; QIN=$((QIN+1))
      if [ "$QIN" -gt 8 ]; then QI=${QI#*"$NL"}; QIN=$((QIN-1)); fi      # a full queue drops the oldest change, never an error
    fi
  done < "$EV"
  n=$(now_cs)
  if [ "$T_SHOW" = 1 ] && [ "$T_ERR" = 0 ] && [ "$n" -ge "$T_UNTIL" ]; then T_SHOW=0; T_DIRTY=1; fi
  if [ "$T_SHOW" = 0 ] || { [ "$T_ERR" = 0 ] && [ -n "$QE" ]; }; then toast_next "$n"; fi
}
toast_next() {
  if [ -n "$QE" ]; then T_TEXT=${QE%%"$NL"*}; QE=${QE#*"$NL"}; T_ERR=1; T_SHOW=1; T_DIRTY=1
  elif [ -n "$QI" ]; then T_TEXT=${QI%%"$NL"*}; QI=${QI#*"$NL"}; QIN=$((QIN-1)); T_ERR=0; T_SHOW=1; T_UNTIL=$(( $1 + 300 )); T_DIRTY=1
  fi
}
toast_key() { [ "$T_SHOW" = 1 ] && [ "$T_ERR" = 1 ] && { T_SHOW=0; T_DIRTY=1; return 0; }; return 1; }   # true: the key cleared an error and is used up

# The marks of what is connected (connected.sh, written by pockette-hotplug), one console glyph each (CP437):
# \342\210\251 headphone jack, \342\231\253 USB sound, \342\231\252 MIDI, \342\211\241 keyboard or pad, \342\206\225 network, \342\226\240 storage, \342\227\231 another USB device
bar_marks() {
  [ -r "$RUN/connected" ] || return 0
  read -r _bm < "$RUN/connected" || return 0
  for _m in $_bm; do
    case $_m in jack) printf '\342\210\251' ;; usbaudio) printf '\342\231\253' ;; midi) printf '\342\231\252' ;; keys) printf '\342\211\241' ;;
      net) printf '\342\206\225' ;; storage) printf '\342\226\240' ;; usb) printf '\342\227\231' ;; esac
  done
}
# marks_draw: at the right end of the bar, placed by count (printf pads by bytes, so they cannot be part of the padded text)
marks_draw() {
  [ -r "$RUN/connected" ] && read -r _bm < "$RUN/connected" || return 0
  _bn=0; for _m in $_bm; do _bn=$((_bn+1)); done
  [ "$_bn" -gt 0 ] || return 0
  printf '\033[1;%sH\033[97;44m%s\033[0m' "$((COLS-1-_bn))" "$(bar_marks)"
}
top_text() {   # what the bar says when there is no toast: the unit's output and levels, always in view because they are the audio clues
  rt='?'; jk='?'
  [ -r "$RUN/sound-state" ] && while IFS='=' read -r k v; do case $k in route) rt=$v;; jack) jk=$v;; esac; done < "$RUN/sound-state"
  case $rt in HP) rt=headphones;; SPK) rt=speaker;; esac
  bt=; ch=
  for p in "$R"/sys/class/power_supply/*; do t=; read -r t < "$p/type" 2>/dev/null; [ "$t" = Battery ] && { read -r bt < "$p/capacity" 2>/dev/null; bs=; read -r bs < "$p/status" 2>/dev/null; [ "$bs" = Charging ] && ch=+; break; }; done   # a + after the percent: charging
  sw=; [ -e "$R/boot/ssh-on" ] && sw='   SSH on'   # the development switch is on: say so (BARE-BONES.md)
  if [ -n "$(bar_marks)" ]; then   # shorter, to leave the right end of the bar to the marks
    printf '%s  out: %s  vol: %s%%  bat: %s%%%s%s' "$(pk_unit_id)" "$rt" "${VOLP:-?}" "${bt:-?}" "$ch" "$sw"
  else printf 'POCKETTE %s   out: %s   vol: %s%%   bat: %s%%%s%s' "$(pk_unit_id)" "$rt" "${VOLP:-?}" "${bt:-?}" "$ch" "$sw"; fi
}
toast_draw() {
  [ "$T_DIRTY" = 1 ] || return 0
  T_DIRTY=0
  w=$((COLS-1))
  printf '\0337\033[1;1H'
  if [ "$T_SHOW" = 1 ] && [ "$T_ERR" = 1 ]; then printf "\\033[97;41m %-$((w-14)).$((w-14))s%12s \\033[0m" "$T_TEXT" "Press a key"
  elif [ "$T_SHOW" = 1 ]; then printf "\\033[30;102m %-$((w-2)).$((w-2))s \\033[0m" "$T_TEXT"
  else printf "\\033[97;44m %-$((w-2)).$((w-2))s \\033[0m" "$(top_text)"; marks_draw; fi
  printf '\0338'
  DOT_ON=0; dot_draw
}

# ---- the low-battery dot (asked by the maintainer 2026-12-12): under 20 % a small red dot blinks slowly at the top left, on any menu screen.
# One cell, drawn over the bar's first space: on for a second and a half, off for a second and a half. The bullet is in the console font (CP437 7).
DOT_LOW=${PK_LOW_PCT:-20}; DOT_ON=0
dot_low() {   # true when the battery is under DOT_LOW percent
  for _dp in "$R"/sys/class/power_supply/*; do
    _dt=; [ -r "$_dp/type" ] && read -r _dt < "$_dp/type"
    [ "$_dt" = Battery ] || continue
    _dc=; [ -r "$_dp/capacity" ] && read -r _dc < "$_dp/capacity"
    case $_dc in ''|*[!0-9]*) return 1 ;; esac
    [ "$_dc" -lt "$DOT_LOW" ]; return
  done
  return 1
}
dot_draw() {   # the dot as it should be now: printed only when it changes, and again after the bar is redrawn (which sets DOT_ON=0)
  _dw=0; dot_low && [ $(( $(now_cs) / 150 % 2 )) = 0 ] && _dw=1
  [ "$_dw" = "$DOT_ON" ] && return 0
  if [ "$_dw" = 1 ]; then printf '\0337\033[1;1H\033[91;40m\342\200\242\033[0m\0338'
  else printf '\0337\033[1;1H\033[97;44m \033[0m\0338'; fi
  DOT_ON=$_dw
}

# wait_key [seconds]: until a key (in KEY) or the time is up (KEY empty), serving the toast meanwhile; a key that clears an error toast is used up
wait_key() {
  _end=$(( $(now_cs) + ${1:-0} * 100 ))
  while :; do
    toast_poll; toast_draw; dot_draw
    getkey 1
    [ "$EOF_SEEN" = 1 ] && { KEY=; return 0; }
    if [ -n "$KEY" ]; then toast_key && continue; return 0; fi
    [ "${1:-0}" -gt 0 ] && [ "$(now_cs)" -ge "$_end" ] && return 0
  done
}

# ---- the screen ------------------------------------------------------------------------------------------------------------------
ui_start() { printf '\033[2J\033[?25l\033[3;%sr\033[3;1H' "$ROWS"; T_DIRTY=1; }
ui_stop()  { printf '\033[r\033[?25h\033[2J\033[H'; }
cls()      { printf '\033[3;1H\033[J'; }
at()       { printf '\033[%s;%sH' "$1" "$2"; }
progress_bar() {   # progress_bar ROW DONE TOTAL TEXT: a bar across the screen with its percent, the text on the line under it
  _t=$3; [ "$_t" -gt 0 ] 2>/dev/null || _t=1; _d=$2; [ "$_d" -ge 0 ] 2>/dev/null || _d=0; [ "$_d" -gt "$_t" ] && _d=$_t
  _w=$((COLS-8)); _f=$((_w * _d / _t))
  at "$1" 1; printf '[%s%s] %3d%%\033[K' "$(printf "%${_f}s" '' | tr ' ' '#')" "$(printf "%$((_w-_f))s" '' | tr ' ' '-')" "$((100 * _d / _t))"
  at $(($1 + 1)) 1; printf '%s\033[K' "$(printf '%s' "$4" | cut -c1-$((COLS-1)))"
}
footer()   { at "$ROWS" 1; printf "\\033[7m %-$((COLS-3)).$((COLS-3))s\\033[0m" "$1"; }
pager() {   # pager FILE: Up/Down scroll, L1/R1 page, B leaves
  [ -n "${PK_VIEW:-}" ] && { cp "$1" "$PK_VIEW"; return 0; }   # the graphical menu shows it (pockette-session)
  total=$(wc -l < "$1"); h=$((ROWS-4)); top=1
  while :; do
    cls; sed -n "${top},$((top+h-1))p" "$1" | cut -c1-"$((COLS-1))"
    footer "Up/Down scroll   L1/R1 page   B back   line $top of $total"
    wait_key
    [ "$EOF_SEEN" = 1 ] && return 0
    case $KEY in
      up) [ "$top" -gt 1 ] && top=$((top-1)) ;;
      down) [ $((top+h)) -le "$total" ] && top=$((top+1)) ;;
      l1) top=$((top-h)); [ "$top" -lt 1 ] && top=1 ;;
      r1) [ $((top+2*h)) -le "$total" ] && top=$((top+h)) || { top=$((total-h+1)); [ "$top" -lt 1 ] && top=1; } ;;
      b|start) return 0 ;;
    esac
  done
}
