# What is connected, for the marks on the top bar (docs/USB-DETECT.md). Sourced after common.sh, never run. busybox ash, dash, bash.
# pk_connected sets PK_CONN to the kinds there now, in this order: jack usbaudio midi keys net storage usb. Globs and reads only, no
# process, so pockette-hotplug can call it every second; it keeps the line in $RUN/connected for the two bars (ui.sh, the graphical menu).
# "usb" is a USB device that is none of the others. The built-in Wi-Fi radio and hubs are not counted.
pk_connected() {
  _cj=; _ca=; _cm=; _ck=; _cn=; _cs=; _co=
  [ -r "$RUN/sound-state" ] && while IFS='=' read -r _k _v; do [ "$_k" = jack ] && [ "$_v" = in ] && _cj=jack; done < "$RUN/sound-state"
  if [ -r "$RUN/cards" ]; then while IFS='=' read -r _k _v; do [ "$_k" = DATA_AT ] && [ -n "$_v" ] && _cs=storage; done < "$RUN/cards"; fi
  for _d in "$R"/sys/bus/usb/devices/[0-9]*-*; do
    case ${_d##*/} in *:*) continue ;; esac
    [ -e "$_d/idVendor" ] || continue
    _v=; _p=; _c=; read -r _v 2>/dev/null < "$_d/idVendor"; read -r _p 2>/dev/null < "$_d/idProduct"; read -r _c 2>/dev/null < "$_d/bDeviceClass"
    case "$_v:$_p" in 0bda:8179|0bda:0179) continue ;; esac
    [ "$_c" = 09 ] && continue
    _n=${_d##*/}; _known=
    for _s in "$_d/$_n":*/sound/card[0-9]*; do
      [ -d "$_s" ] || continue
      _card=$R/proc/asound/card${_s##*card}
      for _x in "$_card"/pcm[0-9]*; do [ -e "$_x" ] && { _ca=usbaudio; _known=1; break; }; done
      for _x in "$_card"/midi[0-9]*; do [ -e "$_x" ] && { _cm=midi; _known=1; break; }; done
    done
    for _x in "$_d/$_n":*/input/input[0-9]* "$_d/$_n":*/*/input/input[0-9]*; do [ -e "$_x" ] && { _ck=keys; _known=1; break; }; done
    for _x in "$_d/$_n":*/net/*; do [ -e "$_x" ] && { _cn=net; _known=1; break; }; done
    for _x in "$_d/$_n":*/host*/target*/*/block/*; do [ -e "$_x" ] && { _cs=storage; _known=1; break; }; done
    [ -n "$_known" ] || _co=usb
  done
  PK_CONN=
  for _x in $_cj $_ca $_cm $_ck $_cn $_cs $_co; do PK_CONN="${PK_CONN:+$PK_CONN }$_x"; done
}
# pk_connected_save: looks, and writes the line only when it changed
pk_connected_save() {
  pk_connected
  _was=; [ -r "$RUN/connected" ] && read -r _was < "$RUN/connected"
  [ -e "$RUN/connected" ] && [ "$_was" = "$PK_CONN" ] && return 0
  printf '%s\n' "$PK_CONN" > "$RUN/connected.tmp" && mv "$RUN/connected.tmp" "$RUN/connected"
}
