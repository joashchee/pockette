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
temperature, cycles. On the data partition (`/data/battery/`, one file a unit), else in the unit's folder on BOOT; the newest 1500 lines.

Sampled at boot, when a game or program starts and ends, every 15 minutes, before sleep and after waking, and at shutdown. Nothing leaves
the unit.

**Settings > Battery:** *Status* (charge, voltage, temperature, health, cycles, average drain, time left, starts that ended without a
shutdown), *Use by app* (time, percent and percent an hour for each game, the menu, and sleep), *History* (the newest 60 samples), *Clear*
(asks first). A rate needs 10 minutes on battery.

`tests/test_clock_battery.sh`.
