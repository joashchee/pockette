# First run: audible cues and the panel carousel (design, 2026-12-06)

Asked by the maintainer for the first slice. **Design only: nothing here has run on a unit.** The speaker is the only
output that works when the panel is wrong or dark, so first boot talks through it, and the same cues serve every later
long job (setup, updates).

## Audible cues

One small cue set, played by one tool (`pockette-cue <name>`) through ALSA straight to the RK817 codec, so it works before
the menu, before a panel is known and with no desktop sound server. Tones are synthesised, not shipped files, and are the
same on every unit. Levels and pitch (2026-12-07): 0.35 of full scale (error 0.40), every note at 880 Hz or above, because soft tones at
0.10 to 0.12 were inaudible on the unit's small speaker and 440 Hz gave nothing; `tests/test_cues.py` checks them offline.

| Cue | Sound (a starting point, tuned by ear on the unit) | When |
|---|---|---|
| `working` | one short sine ping (1320 Hz, 150 ms, slow fade), repeating every 4 s | all the while a job runs; stops when it ends. Silent for a job under 4 s |
| `done` | rising two notes (C6, G6) | a routine ended well, and first-run finished |
| `attention` | two even mid notes | the user is needed (press a button) |
| `error` | falling two notes (D6, A5), repeated three times, a little louder than the rest but not shrill | a step failed |
| `carousel-failed` | the `error` cue, then a longer low tone | the panel carousel ended with no confirmation |

Rules: **volume capped low and ramped in** (an amp can be over-driven, and some clones' speakers have been; never full
gain, no click at start or stop); a cue never blocks the job it reports on; an error cue means the log on BOOT has the reason
(a sound is never the only report: the screen and the log say it too once there is a screen); cues obey the headphone jack
and a mute setting; the `working` ping costs almost nothing on the battery (rule 14), measured at the spike. A test renders
each cue to a file and checks length, peak level and no clipping, **on the Mac, with no unit**; how they sound is judged by ear.

## Panel carousel

For a card whose panel is not known (no board file on BOOT: the installer's board question was skipped, or the card was
written by hand). It steps through the panel table and asks the user to confirm which one shows a picture.

1. **Start:** first boot finds no board file. The buttons and the backlight do not depend on the panel, so they work now.
   `attention` cue; panels are tried **Panel 4 first** (the one known to work), then the rest in table order.
2. **Each candidate:** show its name large, with "Press any face button if you can see this", for about 5 s, with a `working`
   ping. Any face button = confirmed. The choice is written to BOOT as the board file, a `done` cue plays, boot continues.
3. **End of the table with no press:** `carousel-failed` cue, and the carousel starts again at most twice; the log on BOOT
   says every panel tried. Never loops forever (battery) and never guesses a panel.
4. **Safety:** a candidate only changes which panel timing and init sequence is used; the carousel is for genuine RK3326
   R36S boards only (gate in CLAUDE.md). Untested on any unit; a new panel is marked untested until an owner confirms it.

How a candidate is shown, two routes, **decided at the spike and in the first slice**:
- **Reboot per candidate** (works with any driver): the bootloader picks overlay `n` from a counter stored on BOOT, boots,
  waits 5 s for a press, writes `n+1` and resets. Slower (each try is a boot) but needs nothing special in the kernel.
- **Reprobe in the running kernel** (fast): load each panel's description at run time (device-tree overlay through configfs, or one DSI panel
  driver with a table of init sequences chosen by a sysfs file). Needs `CONFIG_OF_OVERLAY` and a driver that can be re-bound;
  not known to work on mainline for these panels.

Start with reboot-per-candidate; move to reprobe only if the figures say the wait is a problem.

## What it asks of the rest

- **Installer:** still asks the board name when it can (printed under the back cover) and writes the board file, so most
  users never see the carousel; the carousel is the fallback and the way to find out for the unlabelled.
- **Board-file format:** one line of panel name plus a `confirmed-by: carousel|installer` field.
- **Kernel/audio:** the cue tool needs the RK817 codec's mainline controls and the speaker amplifier GPIO, so it depends on the
  audio item; a first version can use only the speaker path and test with the jack out.

## The first-run report (2026-12-11, `S95report`)

The first boot of each image version on each unit writes `pockette-units/<id>/first-boot.txt` on BOOT, 30 s after the boot scripts, behind
the menu: each boot script's time, the data partition's log, the sound setup's log, the kernel's error lines and the device report. A tester
sends that one file. `tests/test_first_report.sh`; **not run on a unit**.

## What is built (2026-12-11)

The menu runs the carousel (`usr/lib/pockette/panel.sh`) at start when no good board file is on BOOT: "Can you see this?", the screen's
name, the `attention` cue then the `working` ping; A, B, X or Y writes the board file and plays `done`; three rounds with no press play
`carousel-failed`, write why to `pockette/carousel.log`, and the menu opens (asked again at the next start). With Panel 4 alone there is
nothing to switch to; showing another candidate (reboot per candidate) comes with more panels. `tests/test_carousel.sh`; **not run on a
unit**.
