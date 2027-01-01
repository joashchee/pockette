# The board file and the panel carousel (docs/BOARD-FILE.md, docs/FIRST-RUN.md). Sourced by the menu with common.sh, ui.sh and stage.sh (which draws the question).
# The first slice has one panel (Panel 4), so the carousel asks about that one and writes the board file; showing another panel needs the
# loader to pick a device tree, which comes with more panels (docs/FIRST-RUN.md, "reboot per candidate").
PK_PANELS="panel4:Panel 4"   # id:name, in the order tried
BOARD=$R/boot/pockette/board.txt

pk_board_panel() {   # the panel a good board file names, or nothing (missing, unreadable, a newer format, or not a panel id: unknown)
  [ -r "$BOARD" ] || return 0
  _bf=$(tr -d '\r' < "$BOARD" 2>/dev/null | head -c 4096)
  [ "$(printf '%s\n' "$_bf" | sed -n 's/^format: *//p' | head -n 1)" = 1 ] || return 0
  [ -n "$(printf '%s\n' "$_bf" | sed -n 's/^confirmed-by: *//p' | head -n 1)" ] || return 0
  _bp=$(printf '%s\n' "$_bf" | sed -n 's/^panel: *//p' | head -n 1)
  case $_bp in ''|*[!a-z0-9-]*) return 0 ;; esac
  [ ${#_bp} -le 32 ] && echo "$_bp"
}
pk_board_write() {   # pk_board_write PANEL_ID: whole to .tmp, read back, renamed over
  mkdir -p "$R/boot/pockette" 2>/dev/null
  _bn="format: 1
panel: $1
confirmed-by: carousel
written: $(date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null)
by: pockette $(cut -d' ' -f1 "$R/etc/pockette-version" 2>/dev/null)"
  { printf '%s\n' "$_bn" > "$BOARD.tmp"; } 2>/dev/null || return 1
  sync
  [ "$(cat "$BOARD.tmp")" = "$_bn" ] || return 1
  mv "$BOARD.tmp" "$BOARD" && sync
}
panel_carousel() {   # when no board file names the panel: each panel is shown until a face button says it can be seen; three rounds at most
  [ -z "$(pk_board_panel)" ] || return 0
  # a BOOT drive that cannot be written would ask at every start for nothing
  mkdir -p "$R/boot/pockette" 2>/dev/null && pk_writable "$R/boot/pockette" || return 0
  _log=$R/boot/pockette/carousel.log
  pockette-cue attention
  _round=1
  while [ "$_round" -le 3 ] && [ "$EOF_SEEN" = 0 ]; do
    _rest="$PK_PANELS|"
    while [ -n "$_rest" ] && [ "$EOF_SEEN" = 0 ]; do
      _c=${_rest%%|*}; _rest=${_rest#*|}; _id=${_c%%:*}; _name=${_c#*:}
      cls
      echo "round $_round: showed $_id" >> "$_log" 2>/dev/null
      _w=0
      while [ "$_w" -lt 2 ] && [ "$EOF_SEEN" = 0 ]; do
        stage_ask "$_name" "$_round" 3 "$_w"   # before the ping, so the colours change with it
        pockette-cue working
        wait_key 4
        case $KEY in
          a|b|x|y)
            if pk_board_write "$_id"; then echo "confirmed $_id" >> "$_log" 2>/dev/null; pockette-cue 'done'
            else echo "confirmed $_id, but the board file could not be written" >> "$_log" 2>/dev/null; pockette-cue error; fi
            return 0 ;;
        esac
        _w=$((_w+1))
      done
    done
    _round=$((_round+1))
  done
  echo "no button was pressed: no board file written; asked again at the next start" >> "$_log" 2>/dev/null
  pockette-cue carousel-failed
  return 0
}
