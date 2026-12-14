# The USB port check

**Status (2026-12-14): run once on `u-2c9ef08c`, where it was wrong (below), then changed; the changed check is tested against a fake power
chip and USB bus, not run on a unit.** It answers one question for boards with built-in Wi-Fi: how does the USB-C port share the bus with the
radio, and does a device there work?

**First run on the unit (2026-12-14, the maintainer, the "next" image):** with NTTFiles open, plugging USB headphones into the USB-C port made
the radio leave the bus at once, with nothing switched (the toast "USB removed: 802.11n WLAN NIC"). So the port is **not** held by the radio for
good: a device there takes the bus from it. The headphones still did not play (sound stayed on the speaker). The check, run with them still in,
saw no radio and said the board had none: it only looked at the bus. Both runs read the power chip's `0xb4` as `0x02`: LDO9 off, the boost
on and **the OTG switch off** (mainline's RK817 bits: LDO9 bit 0, BOOST bit 1, OTG_SWITCH bit 2), so the USB-C port likely had no 5 V: the
headphones may never have been powered. Not proven: no kernel log of the plug-in was kept.

**Second run (2026-12-14, the changed check):** the radio was on the bus with the port empty, and left it the moment the headphones went in.
**The kernel saw the headphones**, as a new *high-speed* device on the same port (`1-1`), but every descriptor read failed with `error -71`
(a protocol error), it refused an address, and the kernel gave up (`unable to enumerate USB device`). A bus-powered headset that announces
itself has power: the OTG switch (still off then) is **not** what was missing; the port's 5 V comes from elsewhere (the running tree has an
always-on GPIO regulator, `vcc_host`, 5 V). Switching the OTG switch on afterwards changed nothing, but the kernel had already given up, so the
check now asks for the device to be plugged in again after its step. What the errors point at: the radio and the USB-C socket sharing the
same data lines with no proper switch (a full-speed headset taken for high-speed, garbled replies), so the USB-C port may only work with the
radio powered off, whose supply is still not found (LDO9 is off on this board). The test that settles it: the same headphones under stock
ArkOS on this unit. Now it asks for the port to be emptied and looks again first, then watches
what plugging in does by itself, and the report ends with the kernel's USB lines, which say whether the headphones were seen at all.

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

- *Developer > USB port check* (`pockette-usb-port-check --steps`). With no radio on USB it asks for the USB-C port to be emptied and looks
  again (a device there can take the bus from the radio); with none even then it switches nothing and says so (there LDO9 may feed something else).
- With the radio there, it asks you to plug USB headphones (or a keyboard) into the USB-C port and watches the bus: if the radio leaves by
  itself, that is the answer (the port takes the bus from the radio): it says whether the device came and plays a tone if a sound card came.
- If the radio left but nothing came, it reads the power chip's OTG switch (`0xb4` bit 2, the USB-C port's 5 V; the boost is bit 1) and, when
  it is off, asks to switch it on (only the headphones or keyboard in the port: no charger, no computer): `0xb4 <- 0x44` (bit 6 is its write
  enable), read back, then it watches for the device and plays the tone. **A** keeps it on until the next restart, **B** switches it off again
  (`0x40`). Where LDO9 is already off while the radio is there, LDO9 is not its supply: nothing is switched.
- If the radio stays, it lists the USB devices, then **switches LDO9 off**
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
| Plugging in makes the radio leave, the device comes | the port takes the bus from the radio; it works | Wi-Fi and USB devices exclusive by the plug; nothing to switch |
| Plugging in makes the radio leave, the device does not come (seen 2026-12-14) | the bus is handed over, but the device is not powered or not answered | the kernel's USB lines: no `new ... USB device` means no 5 V on the port (the RK817 boost and OTG switch, `0xb4` in the report); a descriptor error means it answered badly |
| The radio leaves the bus, the USB-C device comes | LDO9 powers the radio; the port works once it is off | describe LDO9 as `vcc_wifi` in the device tree, off unless Wi-Fi is wanted |
| The radio leaves, nothing comes | LDO9 powers the radio; the outer port is wired elsewhere or needs more | look at the port's other pins (ID, VBUS) |
| The radio stays | LDO9 is not its supply | look for another supply or a GPIO switch |
| With the radio back the device leaves | one or the other, not both, on one port | Wi-Fi and USB devices exclusive, chosen in the menu |
