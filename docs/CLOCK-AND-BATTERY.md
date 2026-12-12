# The date and time, and the battery's history (2026-12-12)

Decided by the maintainer: kept as r3i6nos keeps them (its `docs/CLOCK.md` and `docs/BATTERY.md`), written in shell for Pockette. **Not run
on a unit**: whether the RK817's clock keeps time while the unit is off, and what its fuel gauge reports, are for a unit to show.

## Date and time (`pockette-clock`)

- **Asked once a card**, at the first start (after the screen question): year, month, day, hour, minute and time zone on one screen.
  Left/Right choose, Up/Down change, L1/R1 by ten, **A sets it**, **B is "not now"**. Either answer is remembered
  (`pockette/clock-asked` on BOOT). **Settings > Date and time** opens it any time.
- The time zone is whole hours from UTC, saved in `pockette/timezone`; every Pockette script, and the games they start, get it as `TZ`.
- Setting it writes the system clock and the RTC (`hwclock -w -u`) and saves the time to `pockette/clock.txt`.
- **At boot** (`S05clock`) the clock is brought forward to the newest of the saved time, the RTC and the image's build; never back. The time
  is saved every hour, before sleep and at shutdown.
- The device report has the time, the saved time, how far the RTC is from the system clock, and what this boot restored.

## Battery history (`pockette-battery`)

One tab-separated line a sample, r3i6nos's format: boot id, uptime, clock, event, what ran, charge, state, mV, full and design capacity,
temperature, cycles. In the unit's folder on BOOT (`battery-history.tsv`, so a computer can read it); the newest 1500 lines.

Sampled at boot, when a game or program starts and ends, every 15 minutes, before sleep and after waking, and at shutdown. Nothing leaves
the unit.

**Settings > Battery:** *Status* (charge, voltage, temperature, health, cycles, average drain, time left, starts that ended without a
shutdown), *Use by app* (time, percent and percent an hour for each game, the menu, and sleep), *History* (the newest 60 samples), *Clear*
(asks first). A rate needs 10 minutes on battery.

`tests/test_clock_battery.sh`.

## Capacity calibration (2026-12-12, asked by the maintainer)

The gauge's idea of the battery's size is a guess that ages with the cell. So while the unit runs on its battery, `pockette-hotplug` adds up the
current at every look (every 4 s, reads only) and sets it against how far the charge falls: **2000 mA for 1000 s over a 10 % fall is a 5555 mAh
battery.** A measurement is one unbroken fall of 10 percentage points, from one change of the reported percent to a change ten later. A charger,
sleep, a stall of 30 s or more, a restart or a missing current reading throws the window away, so only a clean discharge counts. Each is a line
in `battery-calibration.tsv` beside the history (from, to, seconds, microamp-seconds, capacity, mean mA).

**Settings > Battery > Status** shows the middle of the measurements next to what the gauge says, the current draw, and the time left at the
recent draw from the measured capacity. *Capacity measurements* lists them (a heavy game draws more and reads a little lower: the mean draw is
shown); *Gauge readings* lists every figure the board's gauge offers, which is also in the device report (`gauge ...`). The current is read from
`current_now`, else `current_avg`. **Which of these the RK817's driver gives is not known**: without a current, nothing is measured and the page
says so.

## The low-battery dot

Under 20 % a small red dot (a bullet, one cell) blinks slowly at the top left: 1.5 s on, 1.5 s off, whether or not the charger is in. It is on
every screen of the menu and its pages (the bar's first cell). **A game or program that owns the screen does not show it**: nothing can draw
over a program that has the display (`ROADMAP.md` has the way to do it per program).

`tests/test_battery_calibration.sh`.

