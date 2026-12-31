# USB devices: what is connected, and a search for what is not

**Status (2026-12-18): built and tested against a fake USB bus on a computer (`tests/test_usb_detect.sh`); not run on a unit.**

*Tools > USB devices* (graphical menu), *Checks and reports > USB devices* (text menu). Not a developer item.

## The list

Every device on the USB port, with its ID and speed, and what it is wired to: a sound card (plays, records; whether Pockette's sound goes
there), a MIDI port, keys or a pointer, a network interface and its address, USB storage (seen, not opened), or no use. The built-in Wi-Fi radio is
named apart and not counted. The list follows what is plugged in every 3 s. **Y** plays the done tone on the current output.

## The search (A)

It looks for 4 s; with nothing there it restarts the USB controller and looks again, up to 10 times, with a progress bar and the working ping.
**B** stops it. It stops at the first device, routes sound, and saves `usb-detect-N.txt` in the unit's folder.

**Why it is needed** (the dialog says this): on R36S boards with built-in Wi-Fi, the radio shares the USB-C port's data lines and stays powered
even though Pockette does not use it. A device plugged in can fail detection (`error -71`), and after a few tries the
kernel gives up until the port restarts. Each restart is a new try (`docs/USB-PORT-CHECK.md`). It is luck, not a fix; the next section may be one.

A board counts as a radio board when the radio is on the bus, the kernel has seen it since boot, or it was seen on this unit before (its unit ID in
`pockette/wifi-radio` on the boot drive). With a device in the port from power-on the radio never appears, so a unit that has not been booted once with
the port empty is still taken for a board without it.

On a radio board the restarts take turns (`usbc.sh`), for the search and for `pockette-hotplug` alike: first plain (`dwc2` unbound and bound, the old
enumeration scheme off), then with the OTG switch on and the old scheme, and so on. Neither is sure (on `u-2c9ef08c`, 2026-12-18, plain found the
headset twice in three searches, 34 full restarts never; full found it on 2026-12-15). On a board without the radio only
`dwc2` is unbound and bound: nothing is written to the power chip. While it runs, `pockette-hotplug`'s own restarts stand back.

## The radio lets go (2026-12-24)

The radio is wired straight onto the port's two data lines, with no switch between them. Gizlet OS found (github.com/gizlet/os `1249f6f`, on an R36S V30) that one byte written
to it over USB, 0x03 to its register `REG_SYS_FUNC`, switches its USB part off while it stays powered, and the lines are free. Cutting its power
instead does not free them. Pockette has no use for the radio yet, so it does this by itself:

- **At the start, and whenever the radio shows up on the bus,** `pockette-hotplug` runs `pockette-radio-detach`. Nothing is said on the screen; `usbc.log` in
  `/run/pockette` has it, and the list says *told to let go of the port (until a restart)*. The radio stays off until the unit is restarted or turned off.
- **With a device in the port from power on** the radio is not on the bus to be told, and the device may not have come up. On a unit known to have the radio, the port is
  then restarted up to 10 times, from 6 s after the start: either the device comes, or the radio, which is told, and the device can come after it.
  **On the unit that did not help** (`next-23`, 2026-12-24: 8 restarts in 40 s, every packet spoiled, until the headset was unplugged). So, where the port's 5 V has a switch (kernel patch
  0021, `/sys/devices/platform/usb-c-power/state`), it goes off for a few seconds from about 10 s after power on: to a device that lives on it that is an unplug. The radio has a supply of its
  own, comes, and is told; the 5 V comes back and the device starts as if just plugged in. Five restarts follow if it still does not come, ten if no radio showed up. **On the unit the switch
  did not let go of the headset** (2026-12-31, below). A device with its own power supply is not let go of this way.
- **The radio told with a device in the port** (since 2026-12-31): the device holds the data lines, so the kernel sees nobody leave and still lists the radio. When the radio answered once, was
  sent the byte and then answers nothing for the rest of 3 s, it has let go: the port is restarted at once, with the OTG switch and the old scheme. Until then this counted as "still on the bus" and was left to luck.
- **The search** (above) tells a radio it finds, too, and clears the port the same way on its first restart.
- If the radio does not leave, everything is as it was before: restarts, and luck.
- An empty file `pockette/keep-radio` on the boot drive leaves the radio alone (for the USB port check, or to compare).

A plug-in USB Wi-Fi adapter with the same chip (`0bda:8179`, `0bda:0179`) is told as well; unplugging it brings it back. Pockette has no driver for either.

`tests/test_radio_detach.sh` checks the exact USB request (caught, not sent) and each case on a fake bus.

**On the unit (`u-2c9ef08c`), 2026-12-24, `next-23`:** from an empty port the radio let go at the start, and the headset then came at once in 9 of 10 plugs, within 0.3 s; one failed with -71
and came at the next plug. With the headset in from the start it did not come (above).

**On the unit, 2026-12-31, `next-26`,** the headset in from power on: it came by itself 17.8 s after the kernel began, but the radio had not been told. At the first wake from sleep neither came up, in nine restarts and
the search's clearing. Then the radio came, was told (the byte's answer was lost), and answered no more; the next restart had the headset at the first try, and so had each of the four wakes after it. **The
5 V switch does not free the port there:** with it off the headset came up all the same at the start, and the packets were as spoiled as before during the search. So either GPIO0_B7 is not the port's 5 V on that
board or the headset is fed another way. That the radio let go is read from the kernel log, not seen directly.

**To run again, `next-25`** (`next-24`, the first with this, was not run): 1. Start with the port empty; *Tools > USB devices* should say the radio was told to let go. 2. Plug the headset in and out 10 times: does it come at
once each time? 3. Start with the headset already in. 4. The same with `keep-radio`, to compare. Then the report (*Full report*) or `usb-detect-N.txt`.

## Top bar marks

`pockette-hotplug` writes what is connected to `/run/pockette/connected` (`connected.sh`); both top bars draw it.

| Text screens | Graphical menu icon | Means |
|---|---|---|
| ∩ | headphones | headphones in the 3.5 mm jack |
| ♫ | sound | a USB sound card |
| ♪ | MIDI | a USB MIDI port |
| ≡ | keyboard | a USB keyboard, mouse or pad |
| ↕ | network | a USB network adapter |
| ■ | card | an open data card, or USB storage |
| ◙ | USB | any other USB device |

On text screens the unit's bar drops the word POCKETTE while marks are shown, to make room.
