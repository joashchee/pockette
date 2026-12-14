# The USB port check

**Status (2026-12-14): written and tested against a fake power chip and USB bus; not run on a unit.** It answers one question for boards with
built-in Wi-Fi: can Pockette switch the radio off, and does the USB-C port work then?

**What is known.** On unit `u-2c9ef08c` (2 GB, built-in Wi-Fi; its reports of 2026-12-13) the Realtek RTL8188EU (`0bda:8179`) sits directly on
the only port of the SoC's USB controller (`ff300000.usb`, the DWC2 OTG controller; its root hub has one port, the radio is `1-1`, no hub between).
Nothing in Pockette drives it, but it is powered from boot, so a device in the USB-C port is never seen: USB headphones played nothing there and
the sound stayed on the speaker. The device tree Pockette's kernel is built from (TreeOS's, `patches/0004`) and the vendor's (`rk3326-r35s-linux.dtb`, model "Game Console
R35S/R36S fix by lxc", the one the Wi-Fi unit's stock card carries; read from another unit's copy, 2026-12-14) both leave the power chip's LDO9
undescribed (TreeOS's LDO1 too), so its state is whatever the loader left. V30 boards with the same radio feed
it from LDO9 (`vcc_wifi`, 3.3 V; read in another firmware's device tree, untested by us). ArkOS's own Wi-Fi switches (`rfkill`, NetworkManager's
`nmcli n off`; read on an earlier unit's stock card, backed up 2026-12-06, ArkOS 2.0 09292024) only switch the radio off in software: it would stay powered and on the
bus. The Wi-Fi unit's own tool ("wifi management v3.4") has not been read: its card's backup is not on hand.

## What it does

- *Developer > USB port check* (`pockette-usb-port-check --steps`). On a board without the radio on USB it switches nothing and says so (there
  LDO9 may feed something else). Where LDO9 is already off while the radio is there, LDO9 is not its supply: nothing is switched.
- Otherwise it asks you to plug USB headphones (or a keyboard) into the USB-C port first, lists the USB devices, then **switches LDO9 off**
  (RK817 register `0xb4`, written `0x10`: bit 0 is LDO9's enable, bit 4 its write enable, so the boost and the switches sharing the register are
  not touched), reads it back and watches the bus for 10 s: did the radio leave, and did the USB-C device come on? If a USB sound card came, it
  plays a tone and asks whether you heard it in the headphones.
- Then it asks: **A** leaves the radio off until the next restart (try the device in a game or the menu), **B** switches LDO9 back on (`0x11`)
  and looks whether the radio comes back and the USB-C device stays.
- The report is written to the card before LDO9 is switched, so a freeze still leaves a trace; a restart puts everything back.
- It writes `usb-port-check-N.txt` in the unit's folder. Each write to the power chip is read back; one that does not read back is a FAIL.

## What the answers mean

| Seen | Means | Next |
|---|---|---|
| The radio leaves the bus, the USB-C device comes | LDO9 powers the radio; the port works once it is off | describe LDO9 as `vcc_wifi` in the device tree, off unless Wi-Fi is wanted |
| The radio leaves, nothing comes | LDO9 powers the radio; the outer port is wired elsewhere or needs more | look at the port's other pins (ID, VBUS) |
| The radio stays | LDO9 is not its supply | look for another supply or a GPIO switch |
| With the radio back the device leaves | one or the other, not both, on one port | Wi-Fi and USB devices exclusive, chosen in the menu |
