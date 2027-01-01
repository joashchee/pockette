# The menu launcher, the toast and the sound check (written 2026-12-07)

Pockette's first launcher is `pockette-menu`, a shell script on the console. It exists to carry what r3i6nos learned about sound on the R36S: **the speaker and
headphones trouble showed first in r3i6nos's device report and sound checks, and the fix was a follower that re-sets the route on every jack event, told to the person by a toast.**
Pockette had none of the three (only a route set once at boot), so this is the part of r3i6nos that matters most for the silent speaker.
**Nothing here has run on a unit.** Tested on a computer against a fake codec, jack, pad and sysfs (`tests/test_menu_sound.sh`, run with dash and bash; BusyBox ash was not available to test with).

## The layout (nested since 2026-12-08)

At the maintainer's word ("allow nesting if it helps reduce mistakes with positioning, and making things neat") the menu is a short top list
with groups under it, and **every item is chosen by its name, never its position** (`do_item` in `pockette-menu`), so adding one cannot
shift what another does. B goes back up a level; the top level has no B.

| Top | Under it |
|---|---|
| **Games** | every game on both cards and the built-in ones (`RUNTIMES.md`): r3i6nos's list rule, R1 held to page; a data card's games marked `D` (`DATA-CARD.md`) |
| **NTT-Files** | ansiapps' two-panel file manager (`NTTFILES.md`; a graphics image built with it) |
| **DOS** | LAUNCHER, a pad-driven list of your DOS programs, when the image has it (`DOS-LAUNCHER.md`); else a DOS prompt with the DOS IO Check's settings, C: `DOS/DOSBOOT`, D: `DOS/DOSDATA`, on the data card if one is in (`DOS-RUNTIME.md`) |
| **Sound >** | Sound check, Speaker loud test, Headphone test (forced), Jack watch, Jack pin scan, Speaker lab, Right earphone lab, Output: mono/stereo, Sound status |
| **Checks and reports >** | Runtime check (`RUNTIMES.md`), Pad test (Pong), Device report, Full report (2 min), Kernel log, DOS IO Check (IO Checker's self-run with mididos, and its figures for tuning), MIDI check (a USB MIDI device both ways, step by step with a stop for each check, `MIDI-CHECK.md`), LED check (each LED off, on and blinking, `LED-CHECK.md`) |
| **Graphics >** | Graphics driver, Graphics compare |
| **Settings >** | CPU speed for games (`CLOCK.md`), **Data card >**: Data card status, Eject data card, Format as exFAT, Format as ext4 (`DATA-CARD.md`); **File transfer** (`FILE-TRANSFER.md`; a top item in the graphical menu), **Screen mirror** (`SCREEN-MIRROR.md`); **Packages >**: Check for updates, Get from the network (`PACKAGES-OTA.md`); **Boot card >**: Grow EASYROMS to fill card (`BOOT-CARD.md`) |
| **Power off** | |

The selected row is black on cyan, as r3i6nos's theme draws it. `tests/test_menu_sound.sh` walks the groups.

## What r3i6nos found, and what Pockette does about each (read from r3i6nos `CHANGELOG.md`, `docs/SOUND.md`, `docs/HOTPLUG.md`)

| r3i6nos found | Where | Pockette |
|---|---|---|
| Sound was silent until a program set the output (`Playback Path`); nothing in the image did | 2026-11-09 | `pockette-sound` sets `Playback Mux` and the volume at boot (`S10sound`) |
| **Headphones in at a cold boot gave no sound until the mixer played one** (2026-11-10): the route was right for the jack at boot and wrong after, or the other way | 2026-11-10 | **the route is set again on every jack change** (`pockette-hotplug` calls `pockette-sound apply`). Before this, Pockette set it once |
| The jack's switch is what moves the output; r3i6nos's helper reads `SW_HEADPHONE_INSERT` and re-applies on **every** event, which also undoes a path chosen by hand | `r3i6nos-sound` `handle` | the same event, through `evtest`; two looks 0.25 s apart must agree (r3i6nos's debounce) |
| Speaker silent after toggling | mainline | on mainline the driver switches the **charge pump** (`AHP_CP 0x3f`) off when the route goes to the speaker; `apply` waits 0.2 s for the driver to settle, then sets bit 4 and clears bit 3, **reads it back and says so if it did not stick** (an error toast) |
| A volume with no control: the codec has no mixer volume on stock; r3i6nos's keys step it | `docs/SOUND.md` | the volume keys (`gpio-keys-vol`, `KEY_VOLUMEUP` 115 and `DOWN` 114) step `Master Playback Volume` by 10 (3.75 dB, 5 percent), **capped at 200 of 255** (215 was "very loud" on this unit's speaker); the level is saved on the boot drive once the keys rest |
| A held key must not be a queue of toasts | `HOTPLUG.md` | one `Volume NN%` toast once the keys rest for 1 s |
| **The device report names the sound route** (jack, path, headphones) after the headphones-at-boot trouble | 2026-11-10 | `pockette-report`'s sound section: **PASS/FAIL "route follows the jack"**, **"speaker charge pump"**, **"jack readings agree"** (the sound card's control and the input device), "volume", "hotplug daemon", the last toasts |
| The toast: info for 3 s black on light green, an error white on red that stays until a key, and the key is used up; history is not news; a failure goes first; a queue of 8 | `r3i6nos_toast` | `ui.sh` `toast_*`, same rules, tested (`tests/test_menu_sound.sh`) |
| Event file: one line per change, rising numbers, last 40, written whole | `HOTPLUG.md` | `/run/pockette/events`, the single writer is `pockette-hotplug` |
| Idle cost: r3i6nos's first power report showed its hot-plug daemon at 1.6 percent of a core | 2026-11-12 | events from the kernel where there are some (jack, volume keys: `evtest` blocks), a 4 s sleep loop only for the power ports and the battery; the menu sleeps in `read` |

What Pockette adds, because the mainline audio bug is not understood yet: **every step of the sound check records the codec's registers** (`0x2f 0x31 0x32 0x38 0x39 0x3a 0x3d 0x3f 0x40 0x41`), while a tone plays and just after, so a
failed run tells which register the driver changed on which jack change; it **reads the jack two ways** (ALSA control and `evtest --query`) and fails when they differ (the stock device tree has the detect pin active low, ROCKNIX's
writes active high); and it **tries a hand-run `apply` when the daemon did not follow**, so the report says whether the follower or the route itself is at fault.

## The parts (all in `image/br2-external/board/r36s/overlay/`)

| Part | What |
|---|---|
| `usr/bin/pockette-sound` | route from the jack, volume, the charge pump; `apply`, `pump`, `volume up/down/get/save`, `status` |
| `usr/bin/pockette-hotplug` + `etc/init.d/S12hotplug` | the follower: jack, volume keys, power ports, battery, the second card slot; writes the events file; **calls `apply` on a jack change** |
| `usr/bin/pockette-cards` | the two card slots by role, eject, format, tidy (`DATA-CARD.md`) |
| `usr/bin/pockette-run-nttfiles`, `pockette-dos-shell` | NTT-Files and the DOS prompt (`NTTFILES.md`, `DOS-RUNTIME.md`) |
| `usr/bin/pockette-menu` (started by init on tty1, `respawn`) | the launcher: Sound check, the sound labs, Pad test (Pong), Device report, Sound status, Kernel log, Full report, Graphics driver, Graphics compare (`GPU-SWITCH.md`), DOS IO Check (`DOS-RUNTIME.md`), Clock check (the DOS check at each CPU top clock, `CLOCK.md`), Restart, Power off |
| `usr/bin/pockette-pong` (its own package, C) | the pad test and performance log (`docs/PONG.md`) |
| `usr/bin/pockette-gpu` + `etc/init.d/S07gpu` | the GPU switch, Panfrost or Arm's Mali driver, and its compare (`docs/GPU-SWITCH.md`); a failed boot choice is an error toast through the hot-plug queue |
| `usr/lib/pockette/ui.sh` | keys from the pad, the scroll region under the bar, the toast |
| `usr/lib/pockette/soundcheck.sh`, `usr/bin/pockette-sound-check` | the guided check, in the menu or alone |
| `usr/bin/pockette-report` | the quick device report (`--save`: also on the boot drive as `pockette-spike/device-report-N.txt`) |
| `usr/bin/pockette-cue` | now takes the charge pump back before it plays |
| `gen-cues.py` | also makes `tone-left`, `tone-right`, `tone-both` (1 kHz, 0.9 s, soft) |

## Using it

Pad: D-pad and A/B (A = `BTN_EAST` 305, B = `BTN_SOUTH` 304 as recorded in `docs/SPIKE-RESULTS.md`). The bar on row 1 always says `out: speaker|headphones   vol: NN%   bat: NN%`; a toast covers it.

**Sound check**, about 3 minutes: it reads the state, then asks you to (1) hear the speaker left, right, both; (2) press the volume keys during a tone; (3) plug headphones in and hear left and right, say if the speaker went silent and
if there was a pop; (4) unplug and hear the speaker again. After each plug it waits 2 s, checks that the route followed **by itself**, that the pump is on, that the toast was written, and logs the registers. B or Start gives a step up.
The result is `/boot/pockette-spike/sound-check-N.txt` (device-report grammar, ends with `end`); bring it back to the Mac.

**The boot report runs once on each unit** (at its first boot with this report version, two tries at most), with the step count and the ping, and the menu waits for it; later boots go straight to the menu (the target is within 5 s). A file `report-on-boot` on the boot drive runs it at every boot (`S30firstrun`, `tests/test_boot_report.sh`).

**USB devices** (Tools, or Checks and reports): what is connected and what it is wired to, a search for what is not, and the top bar's marks (`docs/USB-DETECT.md`).

**Button check** (Checks and reports, or Tools in the graphical menu): names 26 controls in turn, 8 s each, and records the code each sends in `button-check-N.txt`; a silent control does not stop it (`tests/test_button_check.sh`).

## Long checks: the heartbeat and the bar (2026-12-08)

The Runtime check, the DOS IO Check, the Graphics compare and the Full report run in the background while the menu **pings softly every
4 seconds** (`pockette-cue working`) and redraws **a progress bar**: the step, its name, the time it has taken and about how long it takes
(each check writes `STEP OF START_CS EXPECTED_S TEXT` to its progress file; the full report its `step S of N`). A Runtime check was stopped
on the unit because nothing showed it was still alive (the AGS test game, 6 minutes, 2026-12-08).

- **No ping while a game holds the sound.** The image has no mixing (r3i6nos's choice; benchmarks stay as they are), so a ping would fail,
  or take the card from a game that is starting. `pockette-run-game` marks the card held for a game's run (`/run/pockette/sound-held`) and
  waits for a ping that is playing; `pockette-cue` skips the working ping while the mark is there or the card says it is in use. The
  DOS IO Check marks it for each DOSBox run. Pings come back between games.
- **AGS's auto-test plays to SDL's dummy sound driver** (a correctness run, 2245 of 2245 either way), so the ping goes on through its
  6 minutes.
- **The bar is drawn on the console**, so it is not seen while a game holds the screen (the benchmark games show their own phase); it
  costs one console write every 4 s. Keys are not read meanwhile and are dropped after (Select+Start is the games' own way out).
- `tests/test_heartbeat.sh`; on the unit (2026-12-08, the Runtime and DOS checks) the ping was heard and the bar seen.
- **A Ren'Py game's first start (2026-12-09)** compiles its scripts (25 s on the unit). The menu runs `pockette-renpy-prepare` before the game:
  it makes the read-only game's cached copy and runs Ren'Py's own `compile` command (no window, no sound; checked on the built root: it exits 0
  and writes the `.rpyc`) while the bar and the ping run, then the done cue; the game starts when it ends. The expected time is the last compile's.
  Nothing to compile: no wait, no bar. Not seen or heard on a unit yet. The rule behind it (`CLAUDE.md`): whenever the user waits, a bar and the ping.
  Formatting and ejecting the data card ping but show no bar (a text line only): to do.

## First unit run (2026-12-07) and what it added

Two sound checks on the unit: nothing heard, the 3.5 mm jack never reported a change, the route, charge pump (`AHP_CP 0x11`), volume keys, toasts, and the daemon all worked (`sound-check-1/2.txt`, `device-report-1.txt`). Findings:
- The Master register `0x31` is the **inverse** of the mixer value (`0x55` at 170, `0x7d` at 130), so the volume path works.
- The check tone (0.10 of full scale at Master 170) is about 29 dB below the one speaker sound ever heard on this board (a half-scale square at Master 215): **it may simply be inaudible**. The pump, route and level checks cannot say.
- The headphone-detect pin read `gpio-86 in hi, active low` with nothing plugged in; no reading with headphones in exists yet.
- TreeOS's kernel has no `snd-usb-audio`, so USB headphones cannot play on a TreeOS kernel. **Our own kernel has it, and `pockette-sound` routes sound and the volume keys to a plugged-in USB card** (`R36S-AUDIO.md`, "USB audio"; not run on a unit).

New menu items for the next run: **Speaker loud test** and **Headphone test (forced)** (a rising 1 kHz tone at a forced route, jack ignored: Master 170 to 215 for the speaker, 130 to 190 for headphones, A when heard; the volume is put back), **Jack watch** (a line for every change of the pin, the card's jack control, the input switch, the route and the pump; X forces headphones, Y speaker, A back to the jack; saved as `jack-watch-N.txt`), **Kernel log**. The sound check now also saves the last 25 audio, jack and USB kernel lines.

## Second unit run (2026-12-07)

`output-test-SPK-1`: silent from Master 170 to 215 with the pump on (`AHP_CP 0x11`), route SPK, a half-scale tone. `output-test-HP-1`: **heard at Master 145 with the route forced to HP while the jack read "out"** (so the headphone output works and the detect does not). `jack-watch-1`: one line, the pin `in hi` throughout. New menu items: **Jack pin scan** (diffs every GPIO line before, with headphones in, and after) and **Speaker lab** (writes the stock kernel's `0x3d`, `0x2f`, `0x38`, `0x40` values in steps while a 6 s tone plays; RAM only, put back at the end). Note: Jack watch needs the headphones plugged in during it, and in the first run it is not known they were.

## Not done, and untested

- Nothing has run on a unit: the pad's evtest lines, `read -t` in BusyBox ash (the fragment now asks for it), the `evtest --query` exit code, whether `Headphones Jack` is the control's name on the unit's tree, whether the menu fits the panel's console, the I2C writes. Tested here only against fakes.
- The route is chosen from the jack alone; there is no manual override or "force speaker" setting.
- The toast has no status glyph (r3i6nos draws ANSIapps Mono glyphs); a USB audio toast since 2026-12-09, a data card toast; no Wi-Fi toast (the image has no Wi-Fi handling yet).
- **Apps built on r3i6nos's theme show the toast** (2026-12-14): NTT-Files, PlayFont and any LÖVE app with r3i6nos's toast read
  `/run/r3i6nos-hotplug/events`, whose lines are ours (a rising number, a tab, `info` or `error`, a tab, the text), so `S12hotplug` links that folder
  to `/run/pockette` (`tests/test_toast_bridge.sh` runs r3i6nos's reader on our writer's lines). Not seen on a unit. DOS programs (mididos draws
  its own layer) and third-party games still show none.
- The proper fix is still the codec driver patch (`docs/R36S-AUDIO.md`); this is the userland workaround plus the instruments to prove or disprove it.

## Sleep, Restart and two files to try (2026-12-11; none run on a unit)

- **The power key** (decided by the maintainer 2026-12-12): **a short press sleeps**, and the next press wakes; **held for 2 seconds it
  powers off** cleanly. Where the kernel cannot suspend, a short press powers off.
- **Settings > Sleep** does the same, after saying how to wake it and what to do if it does not. Sleep is suspend to RAM (`pockette-sleep`:
  `echo mem > /sys/power/state`); on waking the sound is set up again, and the power key's watcher leaves the waking press alone.
- **Settings > Auto sleep** (2026-12-31, `STANDBY.md`): the same by itself, after 10 minutes with no button, no sound and a still screen, or
  another time, or never.
- **Restart** (no menu item since 2026-12-13): a warm reboot hangs on a black screen (two units), so *Grow EASYROMS* powers the unit off. With an empty file `pockette/restart-by-alarm` on BOOT it sets the
  clock chip's alarm 10 s ahead and powers off instead, a full power cycle. Whether the RK817 turns the unit on from its alarm is the thing
  to see.
- **`pockette/gpu-performance`** on BOOT holds the GPU at its top clock while a game runs (`CLOCK.md`).

`tests/test_power.sh`.
