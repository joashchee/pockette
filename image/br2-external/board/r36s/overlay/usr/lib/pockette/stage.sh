# The first start's big screens (docs/FIRST-RUN.md, "What the screen shows"): what is happening, what comes next and whether to leave the unit
# alone, in colour and ANSI art that can be read from arm's length, on the Linux console (64x24 cells of ANSIapps Mono 10x20, code page 437's
# glyphs, 16 colours). Sourced after common.sh, never run. Writes to stdout: a boot script sends it to the console ({ ...; } >> /dev/tty0).
#
#   stage_screen MODE STEP TITLE LINE1 LINE2 BAND NEXT   the whole screen. MODE: work, done or error (the bars' and band's colours).
#                                                        STEP: cards, check, games, turnon or data (the first start's steps), or - for none.
#   stage_bar DONE TOTAL SECONDS TEXT                    the bar and the line under it; TOTAL 0: no total known (a sweep and the seconds)
#   stage_ask NAME TRY TRIES TONE                        "CAN YOU SEE THIS?" filling the screen under the menu's top bar (panel.sh); TONE 0 or 1:
#                                                        its two sets of colours, changed at each ping so that it moves
#   stage_palette                                        the console's 16 colours as Nord (S01base sets them at every boot)
#   stage_first                                          true while the card's first start is not over (EASYROMS not yet grown)
#   pk_stage_wait STEP TITLE LINE1 LINE2 NEXT [DELAY]    a boot script's wait as a stage screen: after DELAY s the screen, then the sweep
#                                                        and the seconds each second and the soft ping every 4 s; pk_wait_stop ends it
#
# pockette-theme on a console: every bar and band is a gradient (shade glyphs ░▒▓ between two colours), the box's drop shadow is one grey.
# A Linux console has 8 background colours (0-7) and 16 foreground ones: the palette puts what a background needs in 0-7.

STAGE_W=64; STAGE_H=24
stage_palette() {   # Nord (nord0 background, nord4 text, the frost blues, aurora red, green, yellow, orange, purple)
  printf '\033]P02E3440\033]P1BF616A\033]P2A3BE8C\033]P3EBCB8B\033]P45E81AC\033]P5B48EAD\033]P688C0D0\033]P7D8DEE9'
  printf '\033]P84C566A\033]P9D08770\033]PAB8D4A0\033]PBF0D9A8\033]PC81A1C1\033]PDC9A8C3\033]PE8FBCBB\033]PFECEFF4'
}
_st_rep() { _si=0; while [ "$_si" -lt "$2" ]; do printf '%s' "$1"; _si=$((_si + 1)); done; }
_st_at() { printf '\033[%s;%sH' "$(( $1 + STAGE_Y0 ))" "$(( $2 + STAGE_X0 ))"; }
_st_origin() {   # centres the 64x24 screen on a bigger console (the kernel's own font, 80x30, when ours did not load)
  # the size of the console drawn on: STAGE_TTY when the script's own input is not it (a boot script, the DOS start)
  STAGE_X0=0; STAGE_Y0=0
  if [ -n "${STAGE_TTY:-}" ]; then _ss=$(stty size < "$STAGE_TTY" 2>/dev/null); else _ss=$(stty size 2>/dev/null); fi
  case $_ss in [0-9]*" "[0-9]*) [ "${_ss#* }" -gt "$STAGE_W" ] && STAGE_X0=$(( (${_ss#* } - STAGE_W) / 2 )); [ "${_ss% *}" -gt "$STAGE_H" ] && STAGE_Y0=$(( (${_ss% *} - STAGE_H) / 2 ));; esac
  return 0
}
_st_center() { printf '%s' "$(( (STAGE_W - ${#1}) / 2 + 1 ))"; }   # the column that centres an ASCII text

# the two colours of the mode's gradients: FG (a bright one) over BG (0-7)
_st_colours() {
  case $1 in done) ST_A=10; ST_B=2; ST_BAND=2; ST_INK=30; ST_TITLE=0;; error) ST_A=9; ST_B=1; ST_BAND=1; ST_INK=97; ST_TITLE=15;; *) ST_A=6; ST_B=4; ST_BAND=3; ST_INK=30; ST_TITLE=15;; esac
}
# colours are printed by functions, never through $(...): a bar is drawn every second on a small processor, so it forks nothing
_st_fg() { if [ "$1" -ge 8 ]; then printf '\033[%sm' "$(( $1 + 82 ))"; else printf '\033[%sm' "$(( $1 + 30 ))"; fi; }   # 0-7: 30-37, 8-15: 90-97
_st_bg() { printf '\033[%sm' "$(( $1 + 40 ))"; }
_st_gradient() {   # _st_gradient ROW left|right: a full-width band from ST_A to ST_B through ▓▒░
  _st_at "$1" 1
  if [ "$2" = left ]; then
    _st_fg "$ST_A"; _st_rep '█' 12; _st_bg "$ST_B"; _st_rep '▓' 12; _st_rep '▒' 12; _st_rep '░' 12
    printf '\033[0m'; _st_fg "$ST_B"; _st_rep '█' 16
  else
    _st_fg "$ST_B"; _st_rep '█' 16; _st_fg "$ST_A"; _st_bg "$ST_B"; _st_rep '░' 12; _st_rep '▒' 12; _st_rep '▓' 12
    printf '\033[0m'; _st_fg "$ST_A"; _st_rep '█' 12
  fi
  printf '\033[0m'
}

# POCKETTE in block letters (5 rows), drawn with a vertical gradient and a grey drop shadow one cell right and one row down
ST_LOGO1='####   ###   #### #   # ##### ##### ##### #####'
ST_LOGO2='#   # #   # #     #  #  #       #     #   #    '
ST_LOGO3='####  #   # #     ###   ####    #     #   #### '
ST_LOGO4='#     #   # #     #  #  #       #     #   #    '
ST_LOGO5='#      ###   #### #   # #####   #     #   #####'
_st_logo_row() {   # _st_logo_row ROW THIS ABOVE COLOUR [COLUMN]: one screen row of the logo (THIS) over the shadow of the row above
  _st_at "$1" "${5:-9}"
  _t=$2; _a=" $3"; _cur=
  while [ -n "$_t$_a" ]; do
    _c=${_t%"${_t#?}"}; _t=${_t#?}; _s=${_a%"${_a#?}"}; _a=${_a#?}
    if [ "$_c" = '#' ]; then [ "$_cur" = l ] || { _st_fg "$4"; _cur=l; }; printf '█'
    elif [ "$_s" = '#' ]; then [ "$_cur" = s ] || { _st_fg 8; _cur=s; }; printf '▓'
    else printf ' '; fi
  done
  printf '\033[0m'
}
_st_logo() {
  _st_logo_row 3 "$ST_LOGO1" '' 15; _st_logo_row 4 "$ST_LOGO2" "$ST_LOGO1" 14; _st_logo_row 5 "$ST_LOGO3" "$ST_LOGO2" 6
  _st_logo_row 6 "$ST_LOGO4" "$ST_LOGO3" 12; _st_logo_row 7 "$ST_LOGO5" "$ST_LOGO4" 4; _st_logo_row 8 '' "$ST_LOGO5" 4
}

# the first start's steps: ■ done, ► now, ○ to come
ST_STEPS='cards:Cards check:Check games:Games turnon:Turn_on data:Data'
_st_steps() {   # _st_steps ROW KEY
  _st_at "$1" 7; _seen=0; _first=1
  for _p in $ST_STEPS; do
    _k=${_p%%:*}; _l=${_p#*:}; case $_l in *_*) _l="${_l%%_*} ${_l#*_}";; esac
    [ "$_first" = 1 ] || { _st_fg 8; printf ' ── '; }; _first=0
    if [ "$_k" = "$2" ]; then _st_fg 11; printf '►\033[0m \033[1m'; _st_fg 15; printf '%s\033[0m' "$_l"; _seen=1
    elif [ "$_seen" = 0 ]; then _st_fg 2; printf '■ '; _st_fg 7; printf '%s\033[0m' "$_l"
    else _st_fg 8; printf '○ %s\033[0m' "$_l"; fi
  done
}

_st_band() {   # _st_band TEXT NEXT: what to do now, on the mode's colour, its ends a gradient into the background; under it what comes next
  _bt=$(printf '%.58s' "$1"); _nx=$(printf '%.64s' "$2")
  _st_at 22 1; _bl=$(( (STAGE_W - 6 - ${#_bt}) / 2 )); _br=$(( STAGE_W - 6 - ${#_bt} - _bl ))
  _st_fg "$ST_BAND"; printf '░▒▓'; _st_bg "$ST_BAND"; printf '\033[%sm' "$ST_INK"; _st_rep ' ' "$_bl"; printf '%s' "$_bt"; _st_rep ' ' "$_br"
  printf '\033[0m'; _st_fg "$ST_BAND"; printf '▓▒░\033[0m'
  _st_at 23 "$(_st_center "$_nx")"; _st_fg 7; printf '%s\033[0m' "$_nx"
}

stage_screen() {   # stage_screen MODE STEP TITLE LINE1 LINE2 BAND NEXT
  _st_origin; _st_colours "$1"
  printf '\033[0m\033[?25l\033[2J'
  _st_gradient 1 left
  _st_logo
  if [ "$2" = - ]; then _sub="P O C K E T T E"; else _sub="F I R S T   S T A R T"; fi
  _st_at 10 "$(_st_center "$_sub")"; _st_fg 13; printf '%s\033[0m' "$_sub"
  [ "$2" = - ] || _st_steps 11 "$2"
  # the box: a double frame, its title on a gradient band, a grey shadow two cells right and one row down
  _st_at 13 3; _st_fg 6; printf '╔'; _st_rep '═' 58; printf '╗'
  _st_at 14 3; printf '║'; _st_bg "$ST_B"; _st_fg "$ST_TITLE"; printf ' %-50.50s\033[0m' "$3"; _st_fg "$ST_B"; _st_bg 0; printf '▓▒░\033[0m'; _st_fg 6; printf '    ║'
  _st_at 15 3; printf '║\033[0m'; _st_fg 15; printf ' %-56.56s ' "$4"; _st_fg 6; printf '║'
  _st_at 16 3; printf '║\033[0m'; _st_fg 7; printf ' %-56.56s ' "$5"; _st_fg 6; printf '║'
  _st_at 17 3; printf '╚'; _st_rep '═' 58; printf '╝\033[0m'
  for _r in 14 15 16 17; do _st_at "$_r" 63; _st_fg 8; printf '▓▓\033[0m'; done
  _st_at 18 5; _st_fg 8; _st_rep '▓' 60; printf '\033[0m'
  _st_band "$6" "$7"
  _st_gradient 24 right
  # anything else printed meanwhile (a boot script's line, a kernel message) scrolls the bottom row only, never the screen: the bar is
  # redrawn at fixed rows, so a scrolled screen put it in the wrong place (seen on a unit, 2026-12-14). pk_wait_stop and ui_start reset it.
  printf '\033[%s;%sr' "$(( STAGE_H + STAGE_Y0 ))" "$(( STAGE_H + STAGE_Y0 ))"
  _st_at 24 1
}

# the question about the screen, in the logo's block letters
ST_ASK1=' ####  ###  #   #   #   #  ###  #   #'; ST_ASK6=' #### ##### #####   ##### #   # ###  #### #### '
ST_ASK2='#     #   # ##  #    # #  #   # #   #'; ST_ASK7='#     #     #         #   #   #  #  #         #'
ST_ASK3='#     ##### # # #     #   #   # #   #'; ST_ASK8=' ###  ####  ####      #   #####  #   ###    ## '
ST_ASK4='#     #   # #  ##     #   #   # #   #'; ST_ASK9='    # #     #         #   #   #  #      #      '
ST_ASK5=' #### #   # #   #     #    ###   ### '; ST_ASK10='####  ##### #####     #   #   # ### ####    #  '
_st_eye() { _st_at "$1" 44; _st_fg "$2"; printf '%s\033[0m' "$3"; }   # _st_eye ROW COLOUR TEXT
_st_button() {   # _st_button COLUMN COLOUR LETTER: a key of three rows
  _st_fg "$2"; _st_at 16 "$1"; printf '▄▄▄▄▄▄▄▄▄'; _st_at 18 "$1"; printf '▀▀▀▀▀▀▀▀▀'
  _st_at 17 "$1"; _st_bg "$2"; printf '\033[30m    %s    \033[0m' "$3"
}
stage_ask() {   # stage_ask NAME TRY TRIES TONE: rows 3 to 24, drawn over what was there, so a change of tone does not flicker
  _st_origin
  if [ "$4" = 1 ]; then _q1=15; _q2=11; _q3=3; _q4=9; _q5=9; ST_A=3; ST_B=1; ST_BAND=6; else _q1=15; _q2=14; _q3=6; _q4=12; _q5=4; ST_A=6; ST_B=4; ST_BAND=3; fi; ST_INK=30
  printf '\033[0m\033[?25l'
  _st_logo_row 3 "$ST_ASK1" '' $_q1 4; _st_logo_row 4 "$ST_ASK2" "$ST_ASK1" $_q2 4; _st_logo_row 5 "$ST_ASK3" "$ST_ASK2" $_q3 4
  _st_logo_row 6 "$ST_ASK4" "$ST_ASK3" $_q4 4; _st_logo_row 7 "$ST_ASK5" "$ST_ASK4" $_q5 4; _st_logo_row 8 '' "$ST_ASK5" 4 4
  _st_eye 3 $_q1 '    ▄▄██████▄▄    '; _st_eye 4 $_q2 '  ▄█▀▀ ▄██▄ ▀▀█▄  '; _st_eye 5 $_q3 ' ██    ████    ██ '
  _st_eye 6 $_q4 '  ▀█▄▄ ▀██▀ ▄▄█▀  '; _st_eye 7 $_q5 '    ▀▀██████▀▀    '
  _st_logo_row 9 "$ST_ASK6" '' $_q1 9; _st_logo_row 10 "$ST_ASK7" "$ST_ASK6" $_q2 9; _st_logo_row 11 "$ST_ASK8" "$ST_ASK7" $_q3 9
  _st_logo_row 12 "$ST_ASK9" "$ST_ASK8" $_q4 9; _st_logo_row 13 "$ST_ASK10" "$ST_ASK9" $_q5 9; _st_logo_row 14 '' "$ST_ASK10" 4 9
  _st_button 10 1 A; _st_button 22 3 B; _st_button 34 4 X; _st_button 46 2 Y
  _qt="Screen: $1   Try $2 of $3"; _st_at 20 "$(_st_center "$_qt")"; _st_fg 15; printf '%s\033[0m' "$_qt"
  _st_band "CAN YOU SEE THIS?  PRESS A, B, X OR Y" "No button pressed: the menu opens by itself."
  _st_gradient 24 right
}

stage_bar() {   # stage_bar DONE TOTAL SECONDS TEXT: row 19 the bar (56 cells) and its percent, row 20 the text and the time
  _st_origin; _bw=56; _d=$1; _t=$2; _secs=${3:-0}
  case "$_d$_t$_secs" in *[!0-9]*) _d=0; _t=0;; esac
  _st_at 19 3
  if [ "${_t:-0}" -gt 0 ]; then
    [ "$_d" -gt "$_t" ] && _d=$_t
    _f=$(( _bw * _d / _t )); _i=0; _cur=
    while [ "$_i" -lt "$_bw" ]; do
      if [ "$_i" -lt "$_f" ]; then
        if [ "$_i" -lt $(( _bw / 3 )) ]; then _c=14; elif [ "$_i" -lt $(( 2 * _bw / 3 )) ]; then _c=6; else _c=12; fi; _g='█'
      elif [ "$_i" = "$_f" ]; then _c=12; _g='▓'
      elif [ "$_i" = $(( _f + 1 )) ]; then _c=4; _g='▒'
      else _c=8; _g='░'; fi
      [ "$_c" = "$_cur" ] || { _st_fg "$_c"; _cur=$_c; }; printf '%s' "$_g"
      _i=$((_i + 1))
    done
    printf '\033[0m '; _st_fg 15; printf '%3d%%\033[0m' "$(( 100 * _d / _t ))"
  else
    # no total: a sweep that moves every second, and the seconds in place of the percent
    _p=$(( (_secs * 4) % (_bw + 8) - 8 )); _i=0; _cur=
    while [ "$_i" -lt "$_bw" ]; do
      case $(( _i - _p )) in 0|7) _c=6; _g='░';; 1|6) _c=6; _g='▒';; 2|5) _c=14; _g='▓';; 3|4) _c=15; _g='█';; *) _c=8; _g='░';; esac
      [ "$_c" = "$_cur" ] || { _st_fg "$_c"; _cur=$_c; }; printf '%s' "$_g"
      _i=$((_i + 1))
    done
    printf '\033[0m '; _st_fg 15; printf '%3ss \033[0m' "$_secs"
  fi
  _m=$(( _secs / 60 )); _s2=$(( _secs % 60 )); [ "$_s2" -lt 10 ] && _s2=0$_s2
  _st_at 20 3; _st_fg 7; printf '%-50.50s' "$4"; _st_fg 8; printf '%10s\033[0m' "$_m:$_s2"
  _st_at 24 1
}

stage_first() { [ ! -e "${R:-}/boot/pockette/grow-first-boot-done" ] && [ ! -e "${R:-}/boot/pockette/no-grow" ]; }

pk_stage_wait() {   # pk_stage_wait STEP TITLE LINE1 LINE2 NEXT [DELAY_S]: as pk_wait_start (common.sh), on a stage screen
  rm -f "$RUN/wait-shown"
  ( sleep "${6:-0}"; _tty=${PK_TTY:-/dev/tty0}; STAGE_TTY=$_tty; : > "$RUN/wait-shown"
    stage_screen work "$1" "$2" "$3" "$4" "LEAVE IT ON  -  DO NOT TAKE OUT THE CARD" "$5" >> "$_tty"
    have pockette-sound && pockette-sound >/dev/null 2>&1   # the boot's sound script has not run yet
    _t0=$(date +%s); _n=0
    while :; do
      stage_bar 0 0 "$(( $(date +%s) - _t0 ))" "working" >> "$_tty"
      [ $((_n % 4)) -eq 0 ] && have pockette-cue && pockette-cue working
      sleep 1; _n=$((_n+1))
    done ) > /dev/null 2>&1 &
  PK_WAIT_PID=$!
}
