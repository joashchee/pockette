# The USB-C port on boards whose built-in Wi-Fi radio shares it (docs/USB-PORT-CHECK.md). Sourced after common.sh, never run. busybox ash, dash, bash.
# A device plugged into the USB-C port takes the bus from the radio, but on the Wi-Fi unit it then failed to come up (-71) until the USB
# controller was restarted with the power chip's OTG switch on and usbcore's older enumeration scheme (on a unit, 2026-12-15, u-2c9ef08c:
# a USB-C headset then played). Which of the two the restart needs is not known yet, so both are set, as the stock firmware's Wi-Fi switch does.
PK_USBC_DEV=${PK_USBC_DEV:-ff300000.usb}
PK_USBC_DWC2=$R/sys/bus/platform/drivers/dwc2
PK_USBC_SCHEME=$R/sys/module/usbcore/parameters/old_scheme_first
# RK817 POWER_EN_REG(3) 0xb4: OTG_SWITCH is bit 2, its write enable bit 6, so 0x44 switches it on and touches nothing else
# A radio once seen is remembered on BOOT, by unit ID (a card moves between units): with a device in the USB-C port from power-on the radio never
# comes onto the bus, and the board looks like one without it (u-2c9ef08c, 2026-12-18).
PK_RADIO_SEEN=$R/boot/pockette/wifi-radio
pk_radio_remembered() { [ -r "$PK_RADIO_SEEN" ] && grep -q -x "$(pk_unit_id)" "$PK_RADIO_SEEN"; }
pk_radio_remember() {
  pk_radio_remembered && return 0
  mkdir -p "${PK_RADIO_SEEN%/*}" 2>/dev/null && { pk_unit_id >> "$PK_RADIO_SEEN"; } 2>/dev/null
  return 0
}
# pk_radio_detach DEVICE (1-1): tells the radio to switch its USB part off, so the port's data lines are free (pockette-radio-detach;
# docs/USB-DETECT.md). 0 when it left the bus: it stays off until the unit is turned off or restarted. Not with pockette/keep-radio on BOOT, and
# given up after three failures since boot. Prints what it did.
PK_RADIO_OFF=$RUN/radio-detached
pk_radio_detach() {
  [ -e "$R/boot/pockette/keep-radio" ] && return 1
  have python3 || return 1
  _rf=0; [ -r "$RUN/radio-detach-failed" ] && read -r _rf < "$RUN/radio-detach-failed"; [ "${_rf:-0}" -lt 3 ] || return 1
  if "${PK_RADIO_TOOL:-pockette-radio-detach}" "$R/sys/bus/usb/devices/$1"; then : > "$PK_RADIO_OFF"; return 0; fi
  echo $((_rf + 1)) > "$RUN/radio-detach-failed"; return 1
}
_usbc_wait() { _uw=0; while [ "$_uw" -le "${PK_USBC_TRIES:-10}" ]; do if [ "$2" = gone ]; then [ -e "$1" ] || return 0; else [ -e "$1" ] && return 0; fi; sleep 0.5; _uw=$((_uw + 1)); done; return 1; }
# pk_usbc_restart: the OTG switch on, the old scheme, the controller unbound and bound again. Every USB device drops off for a moment.
# With PK_USBC_PLAIN set, only the unbind and bind (a board without the radio: nothing written to the power chip).
# 0 when the controller came back; prints what it did, one line each.
pk_usbc_restart() {
  [ -e "$PK_USBC_DWC2/$PK_USBC_DEV" ] && [ -w "$PK_USBC_DWC2/unbind" ] || { echo "usbc: no $PK_USBC_DEV on dwc2: nothing restarted"; return 1; }
  # On a radio board the restarts take turns, plain first: neither way is sure. On u-2c9ef08c (2026-12-18) plain restarts found the headset twice in
  # three searches, and 34 with the OTG switch and the old scheme never did; those had found it on 2026-12-15.
  _full=
  if [ -z "${PK_USBC_PLAIN:-}" ]; then
    _k=0; [ -r "$RUN/usbc-turn" ] && read -r _k < "$RUN/usbc-turn"; echo $((_k + 1)) > "$RUN/usbc-turn"
    if [ $((_k % 2)) = 1 ]; then _full=1; else
      [ -w "$PK_USBC_SCHEME" ] && printf 0 > "$PK_USBC_SCHEME" 2>/dev/null && echo "usbc: plain restart (old_scheme_first off)"
    fi
  fi
  if [ -n "$_full" ] && command -v "${PK_I2CSET:-i2cset}" >/dev/null 2>&1; then
    "${PK_I2CSET:-i2cset}" -f -y "$I2C_BUS" "$I2C_ADDR" 0xb4 0x44 2>/dev/null && echo "usbc: OTG switch on" || echo "usbc: OTG switch: the write failed"
  fi
  [ -n "$_full" ] && [ -w "$PK_USBC_SCHEME" ] && printf 1 > "$PK_USBC_SCHEME" 2>/dev/null && echo "usbc: old_scheme_first on"
  printf '%s' "$PK_USBC_DEV" > "$PK_USBC_DWC2/unbind" 2>/dev/null
  _usbc_wait "$PK_USBC_DWC2/$PK_USBC_DEV" gone || echo "usbc: still bound after unbind"
  sleep "${PK_USBC_PAUSE:-1}"
  printf '%s' "$PK_USBC_DEV" > "$PK_USBC_DWC2/bind" 2>/dev/null
  if _usbc_wait "$PK_USBC_DWC2/$PK_USBC_DEV" there; then echo "usbc: controller bound again"; return 0; fi
  echo "usbc: the controller did not bind again"; return 1
}
