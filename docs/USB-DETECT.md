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
kernel gives up until the port restarts. Each restart is a new try (`docs/USB-PORT-CHECK.md`). It is luck, not a fix.

A board counts as a radio board when the radio is on the bus, the kernel has seen it since boot, or it was seen on this unit before (its unit ID in
`pockette/wifi-radio` on the boot drive). With a device in the port from power-on the radio never appears, so a unit that has not been booted once with
the port empty is still taken for a board without it.

On a radio board the restarts take turns (`usbc.sh`), for the search and for `pockette-hotplug` alike: first plain (`dwc2` unbound and bound, the old
enumeration scheme off), then with the OTG switch on and the old scheme, and so on. Neither is sure (on `u-2c9ef08c`, 2026-12-18, plain found the
headset twice in three searches, 34 full restarts never; full found it on 2026-12-15). On a board without the radio only
`dwc2` is unbound and bound: nothing is written to the power chip. While it runs, `pockette-hotplug`'s own restarts stand back.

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
