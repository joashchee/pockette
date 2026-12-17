# The games on the games card and the pad for SDL (docs/RUNTIMES.md). Sourced after common.sh, never run (busybox ash, dash, bash).
# The folders and what counts as a game in each are r3i6nos's (menu/scan.lua), so a card made for r3i6nos works here unchanged.
# PK_ROMS: the games card's mount (default /roms); PK_ROMS2 the data card's, the second slot (default /roms2, docs/DATA-CARD.md); tests point
# them and PK_ROOT at fakes.
ROMS=${PK_ROMS:-$R/roms}
ROMS2=${PK_ROMS2:-$R/roms2}
# pk_card_open DIR: a card is open there (a mount point with something mounted; an empty folder on the root is not a card)
pk_card_open() { grep -q " ${1%/} " "$R/proc/mounts" 2>/dev/null || [ -n "${PK_CARDS_FAKE:-}" ] && [ -d "$1" ] && [ -n "$(ls -A "$1" 2>/dev/null)" ]; }
# pk_card_of PATH: the card a path is on (its mount point), or the games card for anything else (the built-in games)
pk_card_of() { case $1 in "$ROMS2"/*) echo "$ROMS2" ;; *) echo "$ROMS" ;; esac; }
# pk_card_pref: where new things go: the data card when it is open and writable, else the games card (r3i6nos: the data card for day-to-day)
pk_card_pref() { if pk_card_open "$ROMS2" && pk_writable "$ROMS2"; then echo "$ROMS2"; else echo "$ROMS"; fi; }
# the games built into the graphics image: the benchmark games and r3i6nos's samples (docs/RUNTIMES.md), in the same folders. A game of the
# same folder and name on the card replaces the built-in one, as r3i6nos's built-in LÖVE folders work.
BUILTIN_GAMES=${PK_BUILTIN_GAMES:-$R/usr/share/pockette/games}

# folder|type, in r3i6nos's order
PK_GAME_ROOTS='Love 11.5|love115
Love 12.0|love120
Pyxel|pyxel
Renpy|renpy
Solarus|solarus
AGS|ags
DOS|dos
Godot|godot'

# a file or folder of that name, in any case, is in the folder: pk_has DIR GLOB...
pk_has() {
  _d=$1; shift
  for _p in "$@"; do
    for _f in "$_d"/$_p; do [ -e "$_f" ] && return 0; done
  done
  return 1
}
# the same, case ignored for extensions: pk_has_ext DIR ext...
pk_has_ext() {
  _d=$1; shift
  for _f in "$_d"/* "$_d"/.[!.]*; do
    [ -f "$_f" ] || continue
    _l=$(printf '%s' "${_f##*/}" | tr '[:upper:]' '[:lower:]')
    for _e in "$@"; do case $_l in *."$_e") return 0;; esac; done
  done
  return 1
}

# pk_game_valid TYPE PATH: is PATH a game for that runtime (r3i6nos's rules)
pk_game_valid() {
  _t=$1; _p=$2
  _n=$(printf '%s' "${_p##*/}" | tr '[:upper:]' '[:lower:]')
  case $_t in
    love115|love120) { [ -d "$_p" ] && [ -f "$_p/main.lua" ]; } || { [ -f "$_p" ] && case $_n in *.love) true;; *) false;; esac; } ;;
    pyxel) { [ -d "$_p" ] && [ -f "$_p/main.py" ]; } || { [ -f "$_p" ] && case $_n in *.pyxapp) true;; *) false;; esac; } ;;
    renpy) [ -d "$_p/game" ] && [ -n "$(ls -A "$_p/game" 2>/dev/null)" ] ;;
    solarus) [ -d "$_p" ] && { [ -f "$_p/data/quest.dat" ] || [ -f "$_p/data.solarus" ] || [ -f "$_p/data.solarus.zip" ]; } ;;
    ags) [ -d "$_p" ] && { [ -f "$_p/ac2game.dat" ] || pk_has_ext "$_p" ags exe; } ;;
    dos) if [ -d "$_p" ]; then [ -f "$_p/r3i6nos-run.txt" ] || pk_has_ext "$_p" exe com bat
         else case $_n in *.exe|*.com|*.bat) true;; *) false;; esac; fi ;;
    godot) if [ -d "$_p" ]; then pk_has_ext "$_p" pck; else case $_n in *.pck) true;; *) false;; esac; fi ;;
    *) false ;;
  esac
}

# the title shown for a game: its name without the runtime's extension, underscores as spaces (r3i6nos's title())
pk_game_title() {
  printf '%s' "${1##*/}" | sed -e 's/\.[Ll][Oo][Vv][Ee]$//' -e 's/\.[Pp][Yy][Xx][Aa][Pp][Pp]$//' -e 's/\.[Pp][Cc][Kk]$//' -e 's/\.[Ii][Dd][Oo][Ss]$//' \
    -e 's/\.[Ee][Xx][Ee]$//' -e 's/\.[Cc][Oo][Mm]$//' -e 's/\.[Bb][Aa][Tt]$//' -e 's/_\{1,\}/ /g'
}

# every game on both cards, then the built-in ones, one a line: TYPE<TAB>TITLE<TAB>PATH<TAB>CARD, sorted by title (case ignored). CARD is S
# (the games card, partition 3 of the boot card), D (the data card) or B (built in). As r3i6nos lists them: a game of the same folder and
# name on both cards is listed twice, never merged; a built-in game is replaced by one of the same folder and name on either card.
pk_games_list() {
  # the last: the games that came with installed runtime packages, built in like the image's own
  for _base in "$ROMS|S" "$ROMS2|D" "$BUILTIN_GAMES|B" "${POCKETTE_APPS:-$R/data/apps}"/runtime-*/usr/share/pockette/games; do
    case $_base in *'|'*) _tag=${_base##*|}; _base=${_base%|*} ;; *) _tag=B ;; esac
    [ "$_tag" = D ] && ! pk_card_open "$_base" && continue
    printf '%s\n' "$PK_GAME_ROOTS" | while IFS='|' read -r _dir _type; do
      [ -d "$_base/$_dir" ] || continue
      for _g in "$_base/$_dir"/*; do
        [ -e "$_g" ] || continue
        pk_game_valid "$_type" "$_g" && printf '%s\t%s\t%s\t%s\t%s\n' "$_type" "$(pk_game_title "$_g")" "$_g" "$_dir/${_g##*/}" "$_tag"
      done
    done
  done | awk -F'\t' '$5 != "B" { seen[$4] = 1; print; next } !seen[$4]++ { print }' | awk -F'\t' '{ print $1 "\t" $2 "\t" $3 "\t" $5 }' \
    | LC_ALL=C sort -t "$TAB" -k2,2f -k4,4r -k1,1
}

# the runtime's name as people know it
pk_runtime_name() {
  case $1 in love115) echo "LÖVE 11.5";; love120) echo "LÖVE 12.0";; pyxel) echo Pyxel;; renpy) echo "Ren'Py";; solarus) echo Solarus;;
    ags) echo AGS;; ags-gl) echo "AGS GL";; ags-test) echo "AGS test";; ags-test-gl) echo "AGS test GL";; dos) echo DOS;; dosshell) echo "DOS prompt";; godot) echo Godot;; *) echo "$1";; esac
}
# the command that runs a game of that type
pk_runtime_cmd() {
  case $1 in love115|love120) echo pockette-run-love;; pyxel|renpy|solarus|ags|godot|dos) echo "pockette-run-$1";; dosshell) echo pockette-run-dos;; esac
}

# ---- the pad, for SDL -------------------------------------------------------------------------------------------------------------
# The pad's event node (event3), its sysfs folder, and SDL's mapping string for it. SDL numbers a Linux pad's buttons by evdev code, those
# from BTN_JOYSTICK (0x120) up first, then the lower ones; its axes by code too, without the hat codes (0x10-0x17). Since 2026-12-09 our
# dts gives the pad the stock kernel's codes (Select, Start, L3, R3, Fn = BTN_TRIGGER_HAPPY1-5), so the numbers match r3i6nos's run_app.sh;
# they are still worked out from the pad's own capability bitmaps, so a different pad or GUID gets a right mapping too. The roles are r3i6nos's (docs/r3i6nos-mapping.md): A accepts (SDL's "a"),
# B goes back ("b"), Select is "back", Start "start", Fn "guide"; the D-pad is four buttons; left stick a0/a1, right stick the next two.
pk_pad_event() { pk_input_by_name 'Gamepad|joypad|GO-Super'; }
# SDL's CRC-16 (CRC-16/ARC) of a pad's name, which SDL 2.26 and later put in bytes 2-3 of the GUID: the stock pad's "GO-Super Gamepad" gives
# 3ebb (its GUID 1900bb3e..., r3i6nos's notes)
pk_crc16() {
  _c=0
  for _b in $(printf '%s' "$1" | od -An -v -tu1); do
    _c=$(( _c ^ _b )); _i=0
    while [ $_i -lt 8 ]; do if [ $(( _c & 1 )) -eq 1 ]; then _c=$(( (_c >> 1) ^ 40961 )); else _c=$(( _c >> 1 )); fi; _i=$(( _i + 1 )); done
  done
  printf '%04x' "$_c"
}
pk_pad_sdl_mapping() {   # [eventN]: prints GUID,name,mapping twice: with the CRC part 0000 (SDL falls back to that) and with SDL's CRC of the
                         # name (Godot's FRT takes SDL's GUID string and looks it up itself, exactly: on the unit, 2026-12-09, it ran unmapped)
  _e=${1:-$(pk_pad_event)}; [ -n "$_e" ] || return 1
  _s=$R/sys/class/input/$_e/device
  [ -r "$_s/capabilities/key" ] || return 1
  _le() { printf '%04x' "0x${1:-0}" | sed 's/\(..\)\(..\)/\2\1/'; }
  _guid=$(_le "$(cat "$_s/id/bustype" 2>/dev/null)")0000$(_le "$(cat "$_s/id/vendor" 2>/dev/null)")0000$(_le "$(cat "$_s/id/product" 2>/dev/null)")0000$(_le "$(cat "$_s/id/version" 2>/dev/null)")0000
  _raw=$(cat "$_s/name" 2>/dev/null); _name=$(printf '%s' "$_raw" | tr -d ',')
  _guid2=$(printf '%s' "$_guid" | cut -c1-4)$(_le "$(pk_crc16 "$_raw")")$(printf '%s' "$_guid" | cut -c9-)
  awk -v keys="$(cat "$_s/capabilities/key")" -v abs="$(cat "$_s/capabilities/abs" 2>/dev/null)" -v guid="$_guid" -v guid2="$_guid2" -v name="${_name:-R36S pad}" '
    function hexval(c) { return index("0123456789abcdef", tolower(c)) - 1 }
    function bits(str, out,   n, w, i, j, k, d, b, word) {   # set out[code]=1 for every bit of a sysfs bitmap (64-bit words, most significant first)
      n = split(str, w, " ")
      for (i = n; i >= 1; i--) {
        word = w[i]; k = (n - i) * 64
        for (j = length(word); j >= 1; j--) {
          d = hexval(substr(word, j, 1))
          for (b = 0; b < 4; b++) { if (d % 2) out[k + b] = 1; d = int(d / 2) }
          k += 4
        }
      }
    }
    BEGIN {
      bits(keys, K); bits(abs, A)
      nb = 0
      for (c = 288; c < 768; c++) if (c in K) idx[c] = nb++
      for (c = 0; c < 288; c++) if (c in K) idx[c] = nb++
      na = 0
      for (c = 0; c < 64; c++) if ((c in A) && !(c >= 16 && c <= 23)) ax[c] = na++
      role[305] = "a"; role[304] = "b"; role[307] = "x"; role[308] = "y"
      role[310] = "leftshoulder"; role[311] = "rightshoulder"; role[312] = "lefttrigger"; role[313] = "righttrigger"
      role[704] = "back"; role[705] = "start"; role[708] = "guide"; role[706] = "leftstick"; role[707] = "rightstick"   # the stock codes (BTN_TRIGGER_HAPPY1-5)
      role[544] = "dpup"; role[545] = "dpdown"; role[546] = "dpleft"; role[547] = "dpright"
      m = ""; no = split("305 304 307 308 310 311 312 313 704 705 708 706 707 544 545 546 547", order, " ")
      for (i = 1; i <= no; i++) { c = order[i] + 0; if (c in idx) m = m role[c] ":b" idx[c] "," }
      if (0 in ax) m = m "leftx:a" ax[0] ","
      if (1 in ax) m = m "lefty:a" ax[1] ","
      if (3 in ax) m = m "rightx:a" ax[3] ","; else if (2 in ax) m = m "rightx:a" ax[2] ","
      if (4 in ax) m = m "righty:a" ax[4] ","; else if (5 in ax) m = m "righty:a" ax[5] ","
      if (nb == 0) exit 1
      printf "%s,%s,%splatform:Linux,\n", guid, name, m
      if (guid2 != guid) printf "%s,%s,%splatform:Linux,\n", guid2, name, m
    }'
}
