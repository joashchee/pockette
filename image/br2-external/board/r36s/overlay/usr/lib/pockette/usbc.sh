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
# given up after three failures since boot. With a device in the port that holds the lines, the port is restarted here. Prints what it did.
PK_RADIO_OFF=$RUN/radio-detached
pk_radio_detach() {
  [ -e "$R/boot/pockette/keep-radio" ] && return 1
  have python3 || return 1
  _rf=0; [ -r "$RUN/radio-detach-failed" ] && read -r _rf < "$RUN/radio-detach-failed"; [ "${_rf:-0}" -lt 3 ] || return 1
  "${PK_RADIO_TOOL:-pockette-radio-detach}" "$R/sys/bus/usb/devices/$1"; _rc3=$?
  [ "$_rc3" = 0 ] && { : > "$PK_RADIO_OFF"; return 0; }
  # 3: it let go, but a device in the port holds the lines, so the kernel still lists the radio: a restart brings the device. With the OTG switch
  # and the old scheme, as on u-2c9ef08c (2026-12-31), where the headset then came at the first try
  if [ "$_rc3" = 3 ]; then : > "$PK_RADIO_OFF"; echo 1 > "$RUN/usbc-turn"; PK_USBC_PLAIN= pk_usbc_restart; return 0; fi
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
# The port's 5 V (kernel patch 0021; absent on another kernel). It is only ever off inside pk_usbc_clear_radio.
PK_USBC_POWER=$R/sys/devices/platform/usb-c-power/state
pk_usbc_power() { [ -w "$PK_USBC_POWER" ] && printf '%s' "$1" > "$PK_USBC_POWER" 2>/dev/null; }
# the port was left without power (the program that switched it was killed): on again
pk_usbc_power_check() { _pw=; [ -r "$PK_USBC_POWER" ] && read -r _pw < "$PK_USBC_POWER"; [ "$_pw" != disabled ] || pk_usbc_power enabled; }
# can the radio be cleared off the port with a device in it? Not with pockette/keep-radio, and once it is off there is nothing to clear
pk_usbc_can_clear() { [ -w "$PK_USBC_POWER" ] && [ ! -e "$PK_RADIO_OFF" ] && [ ! -e "$R/boot/pockette/keep-radio" ]; }
# pk_usbc_clear_radio: a device in the port from power on and the radio spoil each other's packets, and neither comes up (u-2c9ef08c, 2026-12-24:
# 8 restarts in 40 s did not help, unplugging did). So the port's 5 V goes off, which is an unplug to a device that lives on it; the radio, with a
# supply of its own, comes onto the bus and is told to let go; the 5 V comes back and the device starts as if just plugged in.
# 0 when the radio let go. The 5 V is on again either way. Prints what it did.
pk_usbc_clear_radio() {
  pk_usbc_can_clear || return 1
  pk_usbc_power disabled || { echo "usbc: the port's 5 V: the write failed"; pk_usbc_power enabled; return 1; }
  echo "usbc: the port's 5 V off"
  sleep "${PK_USBC_OFF:-1}"
  PK_USBC_PLAIN=1 pk_usbc_restart
  _cr=1; _cw=0
  while [ "$_cw" -lt "${PK_USBC_CLEAR_TRIES:-12}" ]; do   # 6 s
    for _cd in "$R"/sys/bus/usb/devices/[0-9]*-*; do
      [ -e "$_cd/idVendor" ] || continue
      _cv=; _cp=; read -r _cv < "$_cd/idVendor"; read -r _cp < "$_cd/idProduct"
      case "$_cv:$_cp" in 0bda:8179|0bda:0179) pk_radio_remember; pk_radio_detach "${_cd##*/}" && _cr=0; break 2 ;; esac
    done
    sleep "${PK_USBC_CLEAR_NAP:-0.5}"; _cw=$((_cw + 1))
  done
  [ "$_cw" -lt "${PK_USBC_CLEAR_TRIES:-12}" ] || echo "usbc: the radio did not show up"
  pk_usbc_power enabled && echo "usbc: the port's 5 V on again" || echo "usbc: the port's 5 V: could not be switched on again"
  return $_cr
}
