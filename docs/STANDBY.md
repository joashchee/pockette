# Automatic sleep (2026-12-31, asked by the maintainer)

A unit left alone goes to sleep by itself. **Settings > Auto sleep** (the *Power* group in the graphical menu): never, or after 2, 5, **10 (the
default)**, 15, 30 or 60 minutes. The choice is the number in `pockette/standby-minutes` on BOOT (0 is never; any number up to 240 may be written
there). The power key wakes the unit. On a unit (`u-2c9ef08c`, 2026-12-31, set to 2 minutes) it slept twice, in the menu and at an app's
last screen, and woke; a USB headset was lost at one of that day's five wakes (`ROADMAP.md`). Sleep itself is `pockette-sleep`, which has run on one (`MENU.md`).

`pockette-standby` (our own C, MIT, 18 kB, started by `S13standby`) looks once every 10 seconds. The time starts again whenever it finds:

| What | How it is seen |
|---|---|
| A button, key, mouse or stick | the kernel keeps the presses until the next look. A stick counts when it moved by a tenth of its range, so one that rests off centre does not |
| Sound, playing or recording | a sound stream that runs, unless its program says it is silent (below) |
| MIDI in or out | more than 5 bytes a second; the "I am here" a keyboard sends by itself is less |
| A moving screen | more than 12 jobs a second on the GPU, about 6 pictures. A blinking cursor or the charging battery's pulse is a still screen |
| A card in use | more than 100 kB a second read or written: a copy, an unpacking |
| The processor at work | more than one core busy on average |
| A job or an app that asks | `/run/pockette/stay-awake/<pid>`: the menu's long checks and downloads, the battery run-down, *File transfer* while it is open. An app's hold on the clock (`APPS.md`) and a running screen mirror count too |

When the time is up a message says "Sleeping in 15 seconds. Press any button to stay awake", then it sleeps. `sleep.txt` in the unit's folder marks
such a sleep `(auto)`, and the page in the menu says what kept the unit awake last (`/run/pockette/standby`). A sleep the kernel refuses is an
error message, and it does not try again until a restart.

## What it does not do yet

- **DOS and PlayFont never sleep by themselves:** both keep their sound stream running when nothing sounds, and from outside a silent stream looks like
  a playing one. They can say so (`APPS.md`, "Saying that you are silent"); neither does yet.
- A program that draws the same picture 60 times a second (many games in their pause screen) counts as moving.
- A picture that changes only every few seconds, with no sound and no button, counts as still: a silent slide show would be put to sleep.
- The GPU's count under Arm's own driver is read by its likely name, not tried.

## Charging, and a full battery

**No program can stop the charging, and none needs to:** the DC port charges through a chip of its own with no line to the processor (read from
ZyperOS, 2026-12-24), and it holds the battery at a fixed voltage. On `u-2c9ef08c` (2026-12-30 to 31, 21.7 hours on the charger, switched on and
working in DOS all the while) the current into the battery fell by itself as it filled, and from about 8 hours on it was **about 5 mA at 4.14 V, for the 13 hours
that were left**: a full battery is held, not charged further. The unit then runs from the charger. One unit, one run, by the board's own gauge;
nobody noted how warm it was. Asleep the unit uses about 50 mA (4 % in 2 h 42 min, 2026-12-30), so on the charger there is still less for the chip to do.

`tests/test_standby.sh` (a fake root with short times). The stick and held-button readings were tried on a virtual pad in Linux on a computer (2026-12-31).
