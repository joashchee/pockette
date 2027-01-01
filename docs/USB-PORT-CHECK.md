# The USB port check

**Status (2026-12-15): run three times on `u-2c9ef08c`, changed after each (below); the check as it is now is tested against a fake power
chip, USB bus and kernel, not run on a unit.** It answers one question for boards with built-in Wi-Fi: how does the USB-C port share the bus with the
radio, and does a device there work?

**First run on the unit (2026-12-14, the maintainer, the "next" image):** with NTT-Files open, plugging USB headphones into the USB-C port made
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

**Third run (2026-12-14, the card with the stock card's step; its report of 22:37):** the headphones were plugged in about 25 s before the
check was started (the radio left the bus at 86 s of uptime; `error -71` again, then `unable to enumerate USB device`). Asked to empty the
port, the radio **did not come back**: once the kernel has given up on the port it stops looking, even for the radio. So the check said
"no radio" a second time and never reached the controller restart. Now, with no radio even with the port empty, it offers to restart the USB
controller (no old scheme) and looks again; if the radio comes back, the flow goes on as usual. Still to do on the unit: start the check with
the port empty and go through every step.

**What is known.** On unit `u-2c9ef08c` (2 GB, built-in Wi-Fi; its reports of 2026-12-13) the Realtek RTL8188EU (`0bda:8179`) sits directly on
the only port of the SoC's USB controller (`ff300000.usb`, the DWC2 OTG controller; its root hub has one port, the radio is `1-1`, no hub between).
Nothing in Pockette drives it, but it is powered from boot, so a device in the USB-C port is never seen: USB headphones played nothing there and
the sound stayed on the speaker. The device tree Pockette's kernel is built from (TreeOS's, `patches/0004`) and the vendor's (`rk3326-r35s-linux.dtb`, model "Game Console
R35S/R36S fix by lxc", the one the Wi-Fi unit's stock card carries; read from another unit's copy, 2026-12-14) both leave the power chip's LDO9
undescribed (TreeOS's LDO1 too), so its state is whatever the loader left. V30 boards with the same radio feed
it from LDO9 (`vcc_wifi`, 3.3 V; read in another firmware's device tree, untested by us). ArkOS's own Wi-Fi switches (`rfkill`, NetworkManager's
`nmcli n off`; read on an earlier unit's stock card, backed up 2026-12-06, ArkOS 2.0 09292024) only switch the radio off in software: it would stay powered and on the
bus. The Wi-Fi unit's own tool is read below ("What the unit's own stock card does").

## What the unit's own stock card does (read 2026-12-14)

Read from a backup of the Wi-Fi unit's original card (ArkOS for R3XS clones, kernel 4.4.189, last updated 2025-11-07): its device tree, its
scripts and its services. **Not run on the unit yet**: whether USB headphones play under it is still the open test.

- **The Wi-Fi switch hands the port over in software.** Its *Wi-Fi Toggle* (v3.4, a third-party script) turns Wi-Fi off in this order: rfkill
  and NetworkManager off, the radio's drivers (`8188eu`, `r8188eu`) unloaded and blacklisted, the radio's USB device removed from the kernel
  (`remove` on `1-1`), then usbcore's `old_scheme_first` set to 1 and **the USB controller unbound and bound again** (`ff300000.usb` on
  `dwc2`), after which it says the OTG port is ready. It does not power the radio off. Turning Wi-Fi on undoes the blacklist and runs the same
  controller reset. The card as shipped has Wi-Fi on; the reset is not run at boot.
- **Its device tree keeps the PHY's OTG port disabled** (`u2phy_otg`, so no ID or VBUS detection and no charger detection on that port) while
  the controller runs `dr_mode = "otg"`; EHCI and OHCI off. Pockette's tree (TreeOS's) enables `u2phy_otg`.
- **The USB-C port's 5 V there is the power chip's:** `BOOST` always on and `OTG_SWITCH` on from boot (`regulator-boot-on`); there is no
  GPIO `vcc_host` regulator in that tree. Under Pockette `0xb4` read `0x02` (OTG switch off); switching it on later changed nothing, but that
  was after the kernel had given up.
- **Which driver takes the radio at boot (read 2026-12-15 from the card's root):** nothing names one. No `/etc/modules` or `modules-load.d`
  entry, no modprobe options for it, `importwifi.sh` only imports a network from `wifikeyfile.txt`. The kernel's alias table offers two for
  both `0bda:8179` and `0bda:0179`: Realtek's vendor `8188eu` (`rockchip_wlan/rtl8188eu`) and staging's `r8188eu`; `rtl8xxxu`, `rtlwifi` and
  `rtl8192cu` are blacklisted in `modprobe.d/blacklist.conf`. The `p2p0` interface seen on the unit is the vendor driver's, so `8188eu` is the
  one bound. Firmware `rtlwifi/rtl8188eufw.bin`. For our 6.12 kernel the lead stays mainline `rtl8xxxu` (it gained RTL8188EU support upstream;
  to confirm in 6.12's source), the vendor driver being what the other firmwares on this board use.
- USB audio is built into that kernel; the USB controller driver is a module (which is how the toggle can reload it). The sound is moved to
  the USB card by a script polling once a second, as Pockette's `pockette-hotplug` does.

What this suggests, in order of cost (each **untested**): (1) after the radio has left, unbind and bind `dwc2` again with
`old_scheme_first` set, then plug the headphones in again; (2) the same with the OTG switch on first (both now in the check, below); (3) a tree like stock: `u2phy_otg`
disabled, so the PHY's charger detection cannot touch the data lines while a device enumerates. Pockette's log already shows the kernel's
own fallback to the old scheme failing (`device not accepting address`), so the setting alone is not expected to be enough.

## What it found on the Wi-Fi unit (2026-12-15, `u-2c9ef08c`, `usb-port-check-1.txt`)

**The USB-C port works there once the USB controller is restarted.** With the port empty the radio sat at `1-1`; plugging a USB-C headset in
took the radio off the bus at once, but the headset did not come (`device descriptor read/8, error -71`). The OTG switch on (`0xb4` 0x06) and a
replug changed nothing. Then usbcore's `old_scheme_first` = 1 and `dwc2` unbound and bound again: the headset (`3302:3bc2`, "USB-C Digital
Audio") failed once more and came on the next try, and played in NTT-Files and Hydrolik. Which of the two (the OTG switch, the old scheme) the
restart needs is not known yet; the switch alone was not enough. The radio's supply (LDO9) was off throughout and was never switched.

**Pockette now does this by itself (2026-12-15, not run on a unit):** when the radio leaves the bus and no other device has come up in its
place 3 s later, `pockette-hotplug` says "Starting the USB-C device: the USB port restarts" and runs the same three steps once (`usbc.sh`:
the OTG switch on, `old_scheme_first`, `dwc2` unbound and bound). It does not try again until the radio is back. On a board without the radio
nothing happens. Left to find out on the unit: which of the two settings is needed, and whether the radio comes back when the device is unplugged.

**Not repeatable (2026-12-15, the next card, same unit and headset):** the automatic restart ran, and later the check's own steps, but the
headset never came (`device not accepting address`, then `-71` on every descriptor read, the OTG switch already on); sound stayed on the speaker.
Unplugged, the radio did not come back by itself: the kernel had given up on the port, and only a controller restart (the check's first step)
brought it back. So once the radio has left, the port works only sometimes. Next: a tree like stock's for the port (the PHY's OTG port off).

**With the controller host only it worked (2026-12-15, same unit and headset):** a test tree with `dr_mode = "host"` on the USB-C controller
(which makes the PHY driver skip the port's charger detection and OTG state machine): the headset came up after the second of Pockette's
automatic restarts, and in the port check it came up at once when plugged in again, with sound on it; unplugged, the radio came back at once.
So kernel patch 0019 makes the port host only for every board. One session: to be repeated.

**Repeated with 0019 (2026-12-15):** plugged three times, the headset came once (on a retry) and not in about a minute the other two times; in
the port check it came at once. The check's log shows why: the kernel's first try at the headset failed (`-71`) and its next, half a second
later, succeeded. Each try is a gamble on this board (the radio stays powered on the same data lines; its supply is the 3.3 V rail, not LDO9),
and after a few the kernel gives up until the port restarts. So `pockette-hotplug` now restarts the port every 4 s while nothing is on it,
for 3 minutes: each restart is a fresh round of tries.

## What it does

- *Developer > USB port check* (`pockette-usb-port-check --steps`). With no radio on USB it asks for the USB-C port to be emptied and looks
  again (a device there can take the bus from the radio); with none even then, step by step, it offers to restart the USB controller and look
  once more (a kernel that gave up on the port stops looking, even for the radio; seen 2026-12-14); with none after that it switches nothing
  and says so (there LDO9 may feed something else).
- With the radio there, it asks you to plug USB headphones (or a keyboard) into the USB-C port and watches the bus: if the radio leaves by
  itself, that is the answer (the port takes the bus from the radio): it says whether the device came and plays a tone if a sound card came.
- If the radio left but nothing came, it reads the power chip's OTG switch (`0xb4` bit 2, the USB-C port's 5 V; the boost is bit 1) and, when
  it is off, asks to switch it on (only the headphones or keyboard in the port: no charger, no computer): `0xb4 <- 0x44` (bit 6 is its write
  enable), read back, then it watches for the device and plays the tone. **A** keeps it on until the next restart, **B** switches it off again
  (`0x40`). Where LDO9 is already off while the radio is there, LDO9 is not its supply: nothing is switched.
- If the device still has not come (the OTG switch and a replug changed nothing), it offers **the stock card's step** (2026-12-14, step by step
  only, never unattended: it drops every USB device, an SSH link over a USB adapter too): usbcore's `old_scheme_first` set to 1 (read back),
  then the USB controller `ff300000.usb` unbound from `dwc2` and bound again; it watches for the device, then asks for a replug once more. Both
  last until the next restart. The OTG switch stays as you left it at the step before, so running the check twice tries it with the switch
  on and off. Tested against a fake kernel (`tests/test_usb_port_check.sh` case 12); **not run on a unit**.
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
