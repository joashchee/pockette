# Roadmap

**Focus** (2026-12-17): audio and music apps, and MIDIDOS, as performant as the R36S allows; games are an opt-in bonus. Plan, blockers and assessments: `docs/PLAN.md`. Research: `docs/FIRMWARE-RESEARCH.md`. Order is the order to do them in. Ratings: S an hour or
less, M a few hours to a day, L several days, XL a week or more.
**Where it stands (refreshed 2027-01-01):** our own 6.12 kernel runs on two units: the maintainer's first (1 GB, `u-a1a10604`) and a 2 GB one with built-in Wi-Fi
(`u-2c9ef08c`). Both start through Pockette's own loader, with published source (section 4). No release is published.
**Last run on a unit:** `pockette-next-23` (2026-12-24, 2 GB unit): the menu with its new battery and volume, NTT-Files with the Voices panel and a SoundFont of one's own, USB headphones at once in
9 of 10 plugs from an empty port, but never when they were in from power on.
**Then `pockette-next-26`** (2026-12-31, the 2 GB unit): slept by itself twice and woke; a headset in from power on came by itself, but was lost at the first wake; mididos's own engine through its 49 starts of programs with issues.
**Still to try of `pockette-next-26`** (built 2026-12-31 from `13f69c1`, 311.4 MB, image tests pass). New in it: automatic sleep, and kernel messages in the log that survives a reset;
from `next-25`, mididos 0.7.0, nttplay 0.2.5, NTT-Files 1.5, PlayFont 0.4.6 and LAUNCHER of 2026-12-29; from `next-24`, the port's 5 V switched off for a moment for headphones in from power on.
**Figures to beat** (`next-14`, 2026-12-17): 10.65 s to the menu (`S04data` 7.3 s of it, one boot of 19), idle load 0.93, 119 MB, 1.64 W.
Not yet tried on a unit: LAUNCHER's idle use, what is new in mididos's DOSBox engine since 0.4.0 (the starts of 2026-12-31 were its own engine, in a test package).

## The first public release: what blocks it (2026-12-31; easiest first)

A **pre-release** of the card image on GitHub, **without the installer**, its unmeasured Performance rows marked *not measured* (both decided by the maintainer, 2026-12-31).
The items and their state are in the sections named; this is only the order.

| # | Blocker | Effort | Who | Where |
|---|---|---|---|---|
| 1 | The release's own image, 0.0.19 (no PlayFont or Hydrolik, NTT-Files with its printed name), built from a clean commit with `--legal`; then a first start and a short session on both units, following `docs/INSTALL.md` | S | Claude, then maintainer | 6 |
| 2 | After it: the tag, `image/release.sh`, then `--publish` | S | maintainer (the key's password) | 6 |

Done: our loader started the 1 GB unit from a whole card and is the default (2027-01-01, section 4). **Not blockers:** USB headphones not always found (the maintainer, 2027-01-01; users are told), the installer, panels beyond Panel 4, Windows and Linux, Wi-Fi, the package catalog, system updates, mididos's own engine.

## A. Audio and music first (the maintainer, 2026-12-17; before everything below)

**Clean sound on every output (a click or a gap is a bug)**

- [ ] [S] Startup: `S04data` (the check and mount of Pockette's own data partition, not the data card) took 7.3 s of the 10.65 s to the menu on
  `u-2c9ef08c` on 2026-12-17; goal 5 s. In the kernel logs kept since (read 2026-12-24) that is **one boot of 19**: the others took 0.4-1.0 s. Likely
  `e2fsck -p` doing a full check after an unclean power-off (`S04data` runs it before the mount; not proven): keep its log line with the time it took,
  then decide whether a full check may wait until after the menu.
- [ ] [S] The start-up cue found no sound card (`pockette-cue`: "Cannot get card index for 0", `cue done failed`, next-14): wait for the card or retry.
- [ ] [S] Idle use on next-14: load 0.93 (goal 0.1), 119 MB (goal 100), 1.64 W (goal 1.3); PlayFont idle 21.7 % of a core and 1032 wake-ups/s (asked of PlayFont, worse than the 12.9 % of the earlier image).
- [ ] [S] A USB device failed to enumerate at about 806 s of next-14's boot (`usb 1-1: device descriptor read/64, error -71`, dwc2 NYET/NAK lines): say which device and whether it came up on a retry.
- [x] **PlayFont through a USB headset** (2026-12-18, `u-2c9ef08c`, PlayFont 0.4.1's report): no late buffers at 128, 256 or 512 frames (was: late
  at 128 and 256 with 0.3.6).
- [x] **Endings on the unit** (2026-12-18, the maintainer): `STRIVING.MID` (NTT-Files) and `lyric mood.it` end with no click or cut-off.
- [ ] [S] nttplay, heard on the unit (2026-12-18): `lyric mood.it` may clip or distort in places. Fixed in nttplay 0.2.2, so in every image since 0.0.17: hear it again
  on the unit. (`STRIVING.MID`'s missing hits are closed, below.)
- [x] **nttplay 0.2.5, NTT-Files 1.5, PlayFont 0.4.6 and LAUNCHER of 2026-12-29 are in the image** (next-25, 2026-12-30), all built by their own repositories. Not run on a unit.
- [x] nttplay 0.2.4 is in the image built 2026-12-24 (seeking in a module is exact); not heard on a unit.
- [x] nttplay 0.2.3 (both fixes above, `NTTPLAY_VOICES`) is in the 0.0.17 image; not heard on a unit.
- [x] **`STRIVING.MID`'s orchestra hits: no note is swallowed at 256 voices** (2026-12-24, counted by nttplay itself with FluidR3_GM on a Mac): 3,657 notes cut short at 64 voices, 1,245 at 128,
  none at 256 (peak 224); Citadel 1,671, 930, none. The hits play at 0:05, 0:42, 1:59 and 4:15 on channel 6. What is left is the sound itself, which FluidSynth has the same
  with that SoundFont. **Against the maintainer's Gravis set** (2026-12-24: Gravis's own `PLAYMIDI` 5.12 in DOSBox 0.74
  with GUS on, each part recorded alone and lined up, as DOSBox's clock drifts): at 0:05 the hits stand 3.4 dB further out of the band than with FluidR3 (+2.2 against -1.2 dB), at 0:42 no
  further (-8.6 against -8.5). 1:59 and 4:15 were not recorded.
  **Closed** (2026-12-24): the hits missed at 1:14 and 2:47 are not in the file; the maintainer heard the same in DOSBox. Looking for them found the converter cutting 67 patches short
  when a key was let go early (pianos, guitars, Ice Rain), fixed (make the `.sf2` again).
- [x] **NTT-Files shows the Voices panel while a MIDI song plays** (2026-12-24, in next-19; ran on the unit in next-23): the voices, the limit, the notes cut short.
- [x] **The maintainer's own Gravis patches on the handheld** (2026-12-24): `nttplay soundfont ULTRASND OUT.sf2` on a computer, and NTT-Files plays MIDI through a `.sf2` in its data folder. Within
  about 1 dB of Gravis's own player on the piano, bass, drums and hits of the first minute of `STRIVING.MID`. The patches are others' copyright: never in the image, a release or this repository.
- [ ] [S] On the unit: `STRIVING.MID` through the converted set in the `NTTFiles` folder (the set itself played Citadel there, next-23, below).
- [x] **MIDI voices: 256** (2026-12-24, `appdata.sh`, so NTT-Files, Hydrolik and added apps). The proof is NTT-Tracker's, on `u-2c9ef08c` with the same engine and SoundFont: 252
  voices in its Voices panel demo, none taken (2026-12-18), and 240 at 2.19x real time on four cores with the finer interpolation (2026-12-19). nttplay mixes on three.
- [x] `citadel_at_dawn_256.mid` to its end on the unit in NTT-Files with the Voices panel (next-23, 2026-12-24): peak 125, no note cut. That is the maintainer's own Gravis SoundFont, all mono; the
  image's FluidR3 plays most notes as a stereo pair, so the same song needs 252 there (both counted with nttplay on a Mac: 125 and 252). 256 voices at once is thus not yet run on the unit in NTT-Files.
- [ ] [S] On the unit, next image: `STRIVING.MID` to its last chord (4:15), `citadel_at_dawn_256.mid` (the image puts it in `Music/` on the games card) and `voices-256.mid` in NTT-Files: no dropouts.
- [ ] [M] Why USB audio to the FM-1 distorts (full-speed isochronous behind a hub on dwc2, its 44118 Hz clock, 24-bit samples): try it plugged straight into the OTG port, read `/proc/asound/card1/stream0`, `aplay` a tone at 44100 and 48000. Only if someone wants sound out of the FM-1's USB.
- [ ] [S] On `u-2c9ef08c` with the 4 s retries: plug the headset three times: how long until it plays each time (the report's `usbc` lines
  count the retries). On `u-a1a10604` (no radio): a USB keyboard, the USB Ethernet adapter and USB headphones still work with 0019.
- [x] **Tools > USB devices and top bar marks** (2026-12-18, `docs/USB-DETECT.md`): the list, the search with port restarts and why, and a mark per
  kind connected on both top bars. Fake-bus tests; not run on a unit.
- [x] **USB devices and top bar marks on the Wi-Fi unit** (2026-12-18, `u-2c9ef08c`): searches found nothing after 10 restarts, then the headset
  after 4; once found it stayed, sound was clean, and the marks looked right.
- [x] **The radio is remembered** (2026-12-18, `docs/USB-DETECT.md`): the search on the Wi-Fi unit took it for a board without one (`radio board: 0`),
  because the radio had not appeared since boot, and restarted the port without the OTG switch and the old scheme. A radio once seen is now kept on the
  boot drive by unit ID; the search and the USB port check use it. In `pockette-next-16` the headset was then hardly found (below).
- [x] **Restarts take turns** (2026-12-18): in `next-16` five searches (34 restarts) with the OTG switch and old scheme never found the headset, the
  search with plain ones had after 1. The restarts now alternate, plain first; the USB port check, which did not load the radio memory, now does.
  Fake-bus tests; not run on a unit.
- [ ] [S] On `u-2c9ef08c` with the next image: boot once with the USB-C port empty (so the radio is seen), then search with the headset and count the
  restarts.
- [ ] [S] On `u-a1a10604`: the search, sound and the marks.
- [ ] [S] The rest of NTT-Tracker's headset asks (2026-12-18): keep retrying when the radio comes back with the headset still plugged in; try removing
  the radio's device before the restart; have the search go on until a sound card appears (it stops at the first device now).
- [ ] [S] Toasts show during an app's device report: in PlayFont's (2026-12-18, the maintainer) plugging the headset in and out showed nothing
  until the power steps, then the messages flashed late. Its long steps redraw only the progress bar, which never reads the events (read from its
  code; no timestamps yet). Fixed in the UI kit's report bar (2026-12-19); PlayFont 0.4.6 is built with it and is in next-25; left: a run on the unit.
- [x] **The radio is told to let go of the port's data lines** (2026-12-24, `docs/USB-DETECT.md`, "The radio lets go"; Gizlet OS's finding, `1249f6f`, own code): by
  `pockette-hotplug` at the start and whenever the radio shows up, and by the search. A unit with the radio and nothing on the bus since power on gets up to 10 port restarts first. Fake-bus
  tests; ran on the unit (next-23, the next line).
- [x] On `u-2c9ef08c`, next-23 (2026-12-24): from an empty port the headset came at once in 9 of 10 plugs (fast and reliable, the maintainer); in the port from the start it never came by itself.
- [x] **A device in the port from power on** (2026-12-24, kernel patch 0021, `pk_usbc_clear_radio`): the port's 5 V goes off for a moment, the radio comes and is told, the 5 V comes back. Fake-bus
  tests; **not run on a unit**, and it rests on GPIO0_B7 being the port's 5 V there.
- [x] **A USB headset lost at a wake** (`u-2c9ef08c`, next-26, 2026-12-31: one wake of five; `docs/USB-DETECT.md`): the headset was in from power on, so the radio had not been told and spoiled the bus again. It let go when
  the search told it, unseen, as the headset held the lines; the headset came at once after that and at the next four wakes. Now that is noticed and the port restarted at once. Fake-bus tests; not run on a unit.
- [ ] [S] On `u-2c9ef08c`, next image: start with the headset in, sleep and wake five times: is it back each time, and after how long? The radio must still win one try before it can be told, so the first wake may take a while.
- [ ] [M] **The headset is still not reliable** (`u-2c9ef08c`, 0.0.18, 2027-01-01, in from power on, six sleeps in 3 minutes): the kernel log is full of `-71` and the port was restarted 62 times in under 7 minutes, so the port restart after a
  wake is not the cure. The first release goes without one and says so (`docs/INSTALL.md`). Next: what a search costs in battery and when it should give up, then the lighter retry below.
- [ ] [S] The port's 5 V switch (patch 0021) did not let go of the headset on `u-2c9ef08c` (2026-12-31): measure the port's 5 V with it off; if it stays, take the switch and its 7 s out of the start and the search.
- [ ] [S] **On `u-2c9ef08c`, next-26** (one start of 2026-12-31: by itself, 17.8 s after the kernel began): start with the headset already in, a few times more: does it come within about 15 s? `usbc.log` and the kernel log say how far it got. If so, the restart items
  below and the search's other asks can go.
- [ ] [M] If it still takes long: a lighter retry than a controller restart (the hub port's `disable` toggled, or `usbcore.use_both_schemes`),
  or a quirk for the port's timing; and read why the radio's lines spoil the first tries.
- [ ] [S] On the unit **without built-in Wi-Fi** (`u-a1a10604`): USB headphones (`aplay -l` lists the card; a game's sound and the menu's cues play there after plugging in, the speaker is back after unplugging; the volume keys and their cap; a hub with a keyboard
  on the OTG port; a pair with no volume control; the rate and format through `hw:CARD=...`).
- [ ] [S] A click or noise at power-off: listen for it when powering off within 5 s of a sound. The amplifier is still up then (PaperPlane's patch 1021
  powers the card down first; read 2026-12-24). If heard, close the card and wait, or our own shutdown step in the kernel.
- [ ] [S] The sound check's volume-key step FAILs though the keys work (`sound-check-3/4.txt`, 2026-12-12). The window opened only after the tone
  the prompt says to press during; fixed 2026-12-13 (the tone repeats for the 8 s, the file counts the Volume events). On the unit: run it again.

**MIDIDOS**

- [x] **mididos v0.4.0 pinned** (2026-12-18, `d4f780f`): a splash until the first picture, Pockette's toasts over DOS, load times in `engine.log`, the
  Sound Blaster's MIDI UART mode and SysEx in. In `pockette-next-16`, whose image tests passed; not run on a unit.
- [x] **mididos v0.7.0 pinned** (2026-12-30, `ddb277e`: 0.7.0 and one fix after it; was v0.4.0): old sequencers (Cakewalk 3.0) record, no false MIDI Stop, big chords keep their notes, the
  synth is about 2 dB louder and a limiter replaces clipping (all sound 2 ms later with the synth on), a file keeps the date a program sets, the keyboard, menu and notices in ANSIapps Mono
  Small. In next-25: the image's own mididos ran the DOS benchmark to its end and LAUNCHER for 25 s in a container with no screen or sound. Not run on a unit.
- [ ] [S] On the unit: LAUNCHER's idle use, power and CPU. Its DOS kit now rests while nothing happens (in the container it drew 6 pictures in 25 s).
- [ ] [S] On the unit: a General MIDI song with loud digital sound in DOS: is the louder synth clean, and what does `engine.log`'s new `limiter:` line say?
- [x] **The speed of mididos's own engine on a unit** (2026-12-30, `u-2c9ef08c`, `mididos-speed-1.txt`, a test package): **45 million instructions a second** (8 are a 386, 25 a 486), the same after 12 s. Fast enough
  for music programs: a module player at a 486's speed took 23 % of its core. Doom 51 pictures a second at 81 C; Quake 3.5. First picture after 1 to 2 s. DOSBox Pure was not run beside it.
- [ ] [M] mididos's own engine in place of DOSBox Pure: fast enough (above). Left: the players it is too slow for (below), and its licence: it is not under the GPL,
  so it would come as a binary with its notices and a pinned hash. Not a blocker of the first release.
- [ ] [M] **Distorted DOS players: the engine is too slow for them, not the sound output** (heard by the maintainer, 2026-12-31, `u-2c9ef08c`, MIDIDOS Test 1.1~test4: WOW, Visual Player, TU Player, Scream Tracker 2.2's player,
  Optical Player, Modplay Pro; Open Cubic Player lagged). No gap is counted in any, but while they play the engine's core is 97 to 99 % full and does 6 to 13 of the 30 million instructions a second asked for. Asked of mididos.
  Dark-Tracker (a little distorted) used half a core, so that one has another cause (its own fault, mididos says).
  **Much better for some** (the maintainer, listening, 2027-01-01, same unit, 1.1~test6, its 36 programs with issues; which ones is not written down yet). No gap, no reset. Players are now asked for 8 or 12 million, not 30, and a quick timer
  keeps its time on a full core. Modplay Pro, OmniPlayer and Visual Player no longer fill the core (79 to 88 %, 97 before, equally hot). Left: TU Player still gets 6.4 of its 8; Scream Tracker 2.2's player and Optical Player nearly all they ask for, on a full
  core; AdPlay 1.6 and Impulse Tracker 2.04 fill it at 11 to 12 of 30, so only listening can judge them; WOW was all but silent in the run; eleven starts were silent as before.
- [ ] [M] **Heat takes a third of the speed in DOS** (the same day): in 1077 s at 80 C or more the clock was at 1416 MHz for 345, at 1008 or less for 504. `power_allocator` holds the unit near 83 C. To measure, one heavy player from cool and
  from hot: how much is heard; then what can cool it (the pictures' thread and the GPU use the same budget), or a higher target, with the case's own warmth in mind.
  With less speed asked for (1.1~test6, 2027-01-01) the mean clock was 12 to 24 % higher in six players than in test3, both at 81 to 83 C.
- [x] The newest 200 `dos-runs/` are kept on a data card, 30 on BOOT (2026-12-31: the logs of that day's first 24 DOS starts were gone, those of most programs heard as distorted among them). In the next image.
- [x] **Sound gaps with mididos's own engine keeping up** (mended by mididos, 2026-12-31: none in the 49 starts of the auto-test nor in the last 30 by hand on the unit. Before: 2026-12-30: 1 to 2 in five runs of twelve, one in 15 to 100 s of those; asked of mididos): the 40 ms queue falls to about 12 ms before each refill, and
  one 19 to 24 ms turn of the host empties it. On the unit, once mididos has changed it: the same programs, no gap counted or heard. Also 55 gaps in TOPBENCH's first 2.5 s, cause not known.
- [ ] [S] On the unit: the splash, a toast over DOS (plug the headset), an error notice put away with a button, `engine.log`'s load times (where LAUNCHER's 8 s go; asked by mididos).
- [ ] [S] On the unit: a real DOS game for 30 minutes under mididos: sound, heat.
- [ ] [S] On the unit with the image built without Staging: a DOS game, the DOS prompt, LAUNCHER, DOS IO Check (`dos-check-N/<run>-stats/run.txt`).
- [ ] [S] On the unit, after it: engine.log's `sound bank` and `built-in synthesizer:` lines, and `mididos-level` playing a General MIDI song
  for the synth's cost (1.89 % of a Mac core); is 152 MB a DOS start too much beside the menu on a 1 GB unit?
- [ ] [S] On the unit: *DOS IO Check* (mididos) with and without `pockette/dos-pin-cores`; keep it only if more loads are kept or fewer underruns.
- [ ] [M] mididos's core with link-time optimisation (mididos's own build; asked for there if the DOS check shows it is short of CPU on the unit).
- [ ] [S] On the unit: a USB MIDI device plugged in before a DOS program starts under mididos plays on it.
- [ ] [S] On the unit: run the MIDI check again with the fixes: the FM-1 part (`linux-fm1`), `mididos-found`, and the two ASK lines (chord and drum; the FM-1's screen); play a key during `--playfont`'s 15 s.
- [ ] [S] On the unit: the MIDI check's plug-in step, and two devices behind a hub.
- [ ] [S] On the unit: *DOS IO Check* chosen on 2026-12-17 came back after 18 s and left no report: find out whether it was quit or failed.

**Music apps on the unit**

- [ ] [S] On the unit: PlayFont starts, draws, takes the pad, plays a SoundFont through the speaker and the jack; `playfont.log`; its report.
- [ ] [S] On the unit: Hydrolik through the speaker and the jack, Select+Start quit keeps the resume point, its report.
- [ ] [S] The clock hold while a song plays on the speaker or jack: the program that runs nttplay asks for it, not nttplay (settled 2026-12-19); asked of
  NTT-Files and Hydrolik. Then on the unit: 1296 MHz while it plays, the clock drops after, the battery cost. **First ask whether it is needed:** 256-frame
  periods had no underrun at 600 MHz with three busy cores (2026-12-19, silence).
- [ ] [S] PlayFont 0.4 on the unit: 0.4.1 (its `.deb` in `pockette/install/`, newer than the image's 0.4.0) ran on 2026-12-18: idle 10.2 % of a core
  and 387 wake-ups/s (was 21.7 % and 1032; goals 2 % and 25), ready in 3.8 s (goal 3 s), no late buffers. Asked of PlayFont.
  0.4.5 ran on 2026-12-19 (speaker or headphones, no keyboard): no late buffers at 128, 256 and 512 frames with 64 voices; idle 16.7 % of a
  core and 390 wake-ups/s, ready 3.8 s (a 127 MB saved SoundFont). Its run with a USB sound card and a keyboard is left.
- [ ] [S] Idle use in the music apps: Hydrolik about 527 wake-ups/s (2026-12-17) and its benchmark opens read -1 ms; PlayFont above. Asked of them;
  check their next packages on the unit. A lead for all: SDL's `SDLHotplugALSA` thread wakes 10 times a second while its audio subsystem is up; closing the
  subsystem while nothing sounds ends it (NTT-Tracker, 2026-12-23, in a container).
- [ ] [S] In PlayFont 0.4.5's report `sugov` took 19 % of a core while it idled (the clock moving between 600 and 1296 MHz): measure it in our
  own idle, and whether a slower governor rate limit helps without costing latency or sound.
- [ ] [S] A clock hold above 1296 MHz (1416), asked by FM1-NTT for running firmware, "if wanted": a hold gets 1296 at most today (`docs/APPS.md`).
  Weigh the heat and battery cost first.

**Battery while sound plays**

- [ ] [M] **Screen off, music on** (asked 2026-12-24; seen in DavOS's music player): while sound plays, a short press of the power key turns the screen off and locks the buttons, and
  the next one brings both back; with nothing playing it sleeps, as now, and held 2 s it powers off. In Pockette, not in each app, so Hydrolik, NTT-Files, PlayFont and DOS all have
  it. Volume keys keep working. Settle first: how it knows sound plays (the PCM's own state, not only an app's clock hold), how the buttons are held back from the program, and whether
  its drawing can stop too. The screen at 100 % drew 0.48 W more than at 20 % (1.92 against 1.44 W idle, `u-2c9ef08c`, 2026-12-19); off is not measured.
- [x] **Automatic sleep** (asked 2026-12-31, `docs/STANDBY.md`): after 10 minutes (*Settings > Auto sleep*: 2 to 60, or never) with no button, no sound, no MIDI, a still screen and no
  work under way, a message for 15 s, then sleep. `tests/test_standby.sh`; the sticks tried on a virtual pad. In next-26. On `u-2c9ef08c` (2026-12-31, set to 2 minutes): slept in the menu and at MIDIDOS Test's last screen, woke both times, and the menu's
  buttons worked after it; it stayed awake through 20 minutes of DOS programs with nobody touching it.
- [ ] [S] On the unit, the rest of it: Auto sleep at 2 minutes: it sleeps in NTT-Files and in a game's still menu; it stays awake while music plays with nobody touching it, and during a copy; the
  power key wakes it with sound and pad working; the page's "Last kept awake by" when it does not sleep.
- [ ] [S] DOS and PlayFont never sleep by themselves, as their sound stream always runs: mididos and PlayFont were asked on 2026-12-31 to say
  when they are silent (`docs/APPS.md`, "Automatic sleep"); waits on them, then on the unit.
- [x] **No overcharging** (`u-2c9ef08c`, 2026-12-30 to 31, 21.7 h on the charger and switched on): once full, about 5 mA goes into the battery at 4.14 V, steady for 13 hours (`docs/STANDBY.md`).
  The same run: 669 DOS program starts and ends in a row, no freeze and no restart. Its reports are on the data card, not read yet.
- [x] **Battery run-down** (2026-12-19, `docs/CALIBRATION.md`): the discharge curve, shown in *Battery status*. Fake-part tests; not run on a unit.
  The rest of Device Calibration was taken out the same day: on the unit sound was clean from 600 MHz and the CPU right to 1416 MHz, so there was
  nothing to change, and it froze in its GPU stage.
- [ ] [S] **The freeze in the calibration's GPU stage** (2026-12-19, `u-2c9ef08c`: the 200 MHz step failed, then a blank screen and the speaker stuck sounding) is
  unexplained, and games change the same GPU clocks. Leads (read 2026-12-24): PaperPlane's 7.2 patch 1011 (the GPU's power domain not coming back leaves it
  dead) and andr36oid's `53b5722` (the GPU kept powered while a job timeout is handled). First: set each clock by hand over SSH and read `dmesg`.
- [ ] [S] On the unit: one battery run-down (hours): where the board really stops, and the curve against the gauge.

- [ ] [S] The battery cost of the USB hold (the clock at 1296 MHz and CPU3 awake while USB sound plays): a song on USB earphones held and with
  `off`, the device report's power lines; then whether a lower clock floor (`1008` in `pockette/usb-audio-hold.txt`) stays clean.
- [ ] [S] Which half of the hold ended the stutter: `irq`, `clock` and `off` in `pockette/usb-audio-hold.txt` on the same song; then the battery
  cost with it held.
- [ ] [M] On the unit: a USB sound card and idle power on our kernel. (USB MIDI is answered: an FM-1 works both ways, `midi-check-1`, 2026-12-12.)

## 0. Setup

- [x] Repository scaffolded (2026-12-06): CLAUDE.md, README, ROADMAP, docs. Moved here from r3i6nos's installer repository
  after the maintainer split Pockette from r3i6nos (2026-12-06): Pockette ships its own installer.
- [x] Files moved to the repository root (2026-12-06), from the scaffold's inner `pockette/` folder (commit `562a580`).
- [x] Repo layout fixed and pushed to `joashchee/pockette`, then private (2026-12-06).
- [x] First checkpoint v0.0.1 (2026-12-06): `VERSION`, tag; nothing to build.
- [x] The maintainer's local tool settings and notes (`.claude/settings.local.json`, `CLAUDE.local.md`) are ignored by git.

## 1. Decisions (maintainer)

- [x] **Kernel route: mainline 6.12 LTS + Panfrost** (decided by the maintainer, 2026-12-06; `docs/PLAN.md`, blocker 1). The stock 4.4 stays only for r3i6nos's original-card plans.
- [x] **Pockette's shipping rules** (decided 2026-12-06): the image holds a kernel built from GPL source (licence, source and
  pinned hash recorded; GPL source offer with every release; patches pinned by hash); no ROMs, BIOS files, proprietary
  emulator assets or Mali blob; Rockchip boot binaries on the terms below. r3i6nos's rule 2 binds r3i6nos only.
- [x] **rkbin terms accepted; DDR v2.12 first** (decided 2026-12-06): fetched at build time from `rockchip-linux/rkbin`, pinned by
  commit and SHA-256, never committed to git, shipped inside the image with their `LICENSE` and notices; try v2.08 only if the
  unit is unstable. A lawyer's look is optional insurance before the public beta (the reading is not legal advice).
- [x] **Reuse from r3i6nos** (decided 2026-12-06): first slice, the menu and theme (MIT) only, ported to mainline; after it, the
  nine ports and LÖVE one at a time as each is re-tested (anything linking `librga.so.2` fixed or dropped); the DOS runtime with
  its GPL notice and source; nttplay and nttview (proprietary, R36S-only grant) only as binaries from r3i6nos's releases, never in this repo.
- [x] **Licences** (decided 2026-12-06): installer MIT; image repo's own code MIT (`LICENSE`, `NOTICE`); kernel patches, dts
  and drivers GPL-2.0; third-party code keeps its own licence; the name "Pockette" and its art are reserved.
- [x] **Beta trigger** (decided 2026-12-06): the first beta is when the first slice boots to the menu on the maintainer's
  unit with working sound, input and Panel 4.
- [x] **Public early; releases on GitHub** (decided by the maintainer, 2026-12-07): the repository goes public before the beta
  (was: at the beta), so the installer can fetch releases with no token. Releases are GitHub Releases on this repository, every
  one marked **pre-release** until the first beta, each with `SHA256SUMS`, its minisign signature and the GPL source offer. The
  installer trusts the release key, not the host. Old commits keep the folder names of the maintainer's machine; accepted.
- [x] **Panels: Panel 4 only for now** (decided by the maintainer, 2026-12-07): the image ships Panel 4 from TreeOS's GPL driver; the
  import-from-stock-card and shipped-table routes (`docs/PANELS.md`) wait until a later decision.
- [x] **Runtime parity with r3i6nos** (decided by the maintainer, 2026-12-08): Pockette ships every runtime r3i6nos ships; parity is
  non-negotiable and the space it needs is allowed past bare bones (section 5c, `docs/RUNTIMES.md`). The menu may nest (same day).
- [x] **The second card slot, Commander, the DOS item** (decided by the maintainer, 2026-12-09): parity with r3i6nos on everything that touches
  the second slot (the data card); Commander ported with nttplay, nttview and what else it runs; a menu item **DOS** opening a DOS prompt with the
  DOS IO Check's settings, C: `DOS/DOSBOOT` and D: `DOS/DOSDATA` on the data card (the games card without one).
- [x] **Kernel line: stay on 6.12 LTS** (decided by the maintainer, 2026-12-07): the first slice stays on 6.12 (TreeOS's patches apply to
  6.12.121, and its 6.12 kernel booted the R36S); 6.18 is reconsidered only if ROCKNIX's patches are wanted.
- [x] **The first pre-release is the card image alone, no installer yet; Performance rows may say *not measured*** (decided by the maintainer, 2026-12-31). **Without PlayFont and Hydrolik** (2027-01-01).

## 2. Research (Claude, no unit)

- [x] Asked r3i6nos for the shared R36S build image (2026-12-06), with the extra packages a
  kernel, U-Boot and root file system build needs. Until r3i6nos's entry says it is delivered, builds stay as they are.
- [x] The image is built in r3i6nos's shared Buildroot image (2026-12-11, `image/builder.sh`), when an r3i6nos checkout is beside this one;
  `image/docker/` stays for a build without it. Pong's and the pad-keys tests ran in it.
- [x] The shared R36S build images are Pockette's (moved from r3i6nos 2026-12-16): `tools/r36s-image.sh`, `tools/build-image/`,
  `docs/BUILD-IMAGE.md`. `image/docker/` is no longer used. The `build` and `clean` images have run a real app's package build and
  install; the `buildroot` image has not built the firmware since the move.
- [x] Read 2026-12-06 (`docs/FIRMWARE-RESEARCH.md`): `px30.dtsi`, U-Boot display init, ROCKNIX, TreeOS and dArkOS build
  files. Result: CPU 1296 MHz mainline (1416 turbo in ROCKNIX), no RGA node, the bootloader is built by us from U-Boot v2025.10.
- [x] Licences read (2026-12-06): ROCKNIX software GPL-2.0 (its licences folder lists the non-commercial licences for
  branding and some bundled emulators, not used), generic DSI driver and `importpanel.py` GPL, TreeOS's repo under the kernel's
  GPL-2.0 text, rkbin `nonfree` (Rockchip's own licence; shipped as binaries, as decided).
- [x] Pins and the keep/drop list for ROCKNIX's patches written: `docs/PINS.md` (proposed; the patches are not read in full or applied).
- [x] **Kernel: stay on 6.12 LTS for the first slice, re-decide at the spike's report** (decided 2026-12-06; `docs/PINS.md`).
- [x] **Userland base: Buildroot** (decided 2026-12-06): Buildroot builds the whole image from source (kernel, U-Boot, root file system, menu,
  cue tool), `make legal-info` supplies the licence and source list; Debian 13 stays an optional layer for ports that need it (section 5).
  Its first items are in section 4.
- [x] **No amplifier switch in any tree** (read 2026-12-07): neither the stock Panel 4 tree nor TreeOS's has an amp GPIO, regulator
  or `use-ext-amplifier`, and mainline `rk817_codec.c` reads none; so the speaker is described on HPOL in our dts (stage 2a patch
  0005) instead of a codec driver patch (`docs/R36S-AUDIO.md`). The plug's effect on gpio 86 is still to see (section 3).
- [x] **Panel licence assessed** (2026-12-07, `docs/PANELS.md`): init sequences restated in a GPL driver with provenance, as mainline
  does, or imported from the user's own stock card; the vendor DTB files themselves never shipped. Decision in section 1.
- [x] **TreeOS's kernel path read** (2026-12-07): its 6.12 kernel (TreeOS dts, its own panel driver, patches 0001, 0004, 0005) booted
  with panel, pad and sound before 6.15.6 replaced it; all three patches and the dts and panel driver apply to 6.12.121.

- [x] **Read 2026-12-09: Gizlet OS and the r36s-dtb-board-revision write-up** (`docs/FIRMWARE-RESEARCH.md`): TF2 is the SDIO controller, off in
  TreeOS's tree (taken: patch 0014); `vcc_sd` must stay on or an empty TF2 cancels suspend (taken); suspend to RAM works on mainline; a board-revision
  ADC; OTG host settings; U-Boot's log on BOOT; panel timings per DTB. Facts written to the ansiapps R36S notes.

## 3. On the unit (the maintainer; Claude reads the results)

- [x] `tools/spike/pockette-spike-report` written (2026-12-06): one report per boot on the FAT partition, tested on a Mac and in dash against a fake /proc and /sys; **not run on a unit**.
- [x] TreeOS 0.1.3 booted, measured by the report tool over SSH (results in `docs/SPIKE-RESULTS.md`).
- [x] Guided checks run once on TreeOS (buttons all work, pad codes recorded; the speaker cues were **not heard**, `docs/SPIKE-RESULTS.md`).
- [x] Why the cue tones were silent: the mixer sent them to HP at -48 dB (`Playback Mux` = HP, Master 125 of 255), see `docs/SPIKE-RESULTS.md`.
- [x] **Menu launcher with the toast, the device report and the sound check** (2026-12-07, `docs/MENU.md`): `pockette-menu`, `pockette-hotplug` (follows the jack and **re-applies the route and the speaker's charge pump on every change**, the volume keys, power and battery), `pockette-report`, `pockette-sound-check`; feature parity with r3i6nos's hot-plug toast. Tested against fakes with dash and bash only; **never run on a unit**, not tested with BusyBox ash.
- [x] First unit run of the menu (2026-12-07): route, pump, volume keys and toasts work; nothing heard (the check tone may be inaudible), no jack change seen, USB audio impossible (no `snd-usb-audio` in TreeOS's kernel). Added the loud and forced output tests, Jack watch and Kernel log (`docs/MENU.md`).
- [x] **The speaker plays on the HP route** (2026-12-07, the maintainer): default route is now HP always, volume default 150, cap 190 (`pockette-sound`, `docs/R36S-AUDIO.md`). The `AHP_CP` pump write stays only for the SPK and `jack` policies.
- [x] Speaker lab on the unit (2026-12-07, twice): SPK route needs `0x3d` = 0x80 and `0x2f` = 0x00 besides the pump; HP route plays through the speaker at Master 130. Sound check made audible and independent of the jack detect (A = "I plugged it in").
- [x] Channels found on the unit (2026-12-07): speaker is left-only; earphones only left; the jack cuts the speaker in hardware. Default ALSA device mixes to mono (`/etc/asound.conf`, checked to parse with the image's alsa-lib; not heard on a unit); Right earphone lab added.
- [x] (done) Spike: flash TreeOS 0.1.3 on the spike card, boot with the USB Ethernet adapter, run `tools/spike/collect-over-ssh.sh <ip> tree` (docs/SPIKE.md). ROCKNIX `-a` and `-b` booted to user space with a dark panel and no way in; first-slice item: Pockette's image must never be silent when the screen fails (cues, a network or serial route on by default, the report on the boot drive).
- [x] Report tool installed and run on TreeOS (3 runs over SSH); ROCKNIX could not be reached (no open ports with a dark panel).
- [x] Benchmark baselines taken from TreeOS (boot, CPU, GPU, memory, idle power, heat, storage): `docs/SPIKE-RESULTS.md`, README Performance. Still to repeat on a cool unit with the adapter out.
- [x] ROCKNIX RK3326 `-a` and `-b` booted to user space on the unit; panel dark with the generated overlay (`docs/SPIKE-RESULTS.md`).
- [x] TreeOS 0.1.3 booted with a working panel; report collected (`docs/SPIKE-RESULTS.md`).
- [x] **Stage 1 booted** (2026-12-06, twice): kernel start to the first-run script 2.9 s, idle 0.70 A at backlight 105 (30 percent
  below TreeOS), load 0.20, 67 MB in use, 48 to 50 C (`docs/SPIKE-RESULTS.md`). Was the item "Finish stage 1".
- [x] **The sound sitting is retired** (2026-12-07, `docs/UNIT-SESSION.md`): the R36S audio notes already answer the right channel
  (earphones play both), the route (HP always; the jack cuts the speaker in hardware) and the levels; the cues were raised to 0.35 and moved
  to 880 Hz and above (`tests/test_cues.py`). Four short checks moved into the stage 2a boot below.
- [x] **Stage 2a booted on the unit** (2026-12-07, `docs/SPIKE-RESULTS.md`): our 6.12.121-pockette kernel on TreeOS's loader; the panel
  lights, the pad works, the speaker plays the sound check; menu 2.69 s after the kernel starts, about 1.19 W idle (adapter state not
  recorded), 83 MB in use. The cues failed in `aplay` (mono through the default device); fixed, rebuilt, not yet heard.
- [x] **Stage 2a, second boot** (2026-12-07): the cues are heard; the jack pin scan finds no line that moves (no software jack detect: the
  jack only cuts the speaker in hardware); idle 1.26 W with no USB device attached (within 1.3 W; the maintainer confirmed nothing was plugged in).
- [x] **Units: one card, many R36S, steps 1 and 2** (2026-12-07, `docs/UNITS.md`): the unit ID from the RK3326's OTP `cpu_id` (hashed, never
  the raw serial; a card-bound ID when the OTP cannot be read), the chip's grading cells, the SD card's hash; `S06unit` writes
  `pockette-units/<id>/unit.txt` and `index.tsv` on BOOT; every result goes to the unit's folder; the ID is on the menu bar and in both
  reports. `tests/test_units.sh` (dash, bash), the menu and report tests updated; **not run on a unit**.
- [x] **The OTP is readable on the unit** (2026-12-07): the bar shows `u-a1a10604`, the report says `PASS unit id from OTP` (from
  `rockchip-otp0`) with the same ID, and BOOT has `pockette-units/u-a1a10604/` with `unit.txt` and `index.tsv`; grading cells
  `cpu-leakage` 0x15, `performance` 0x00.
- [x] **Units step 3, the fingerprint** (2026-12-07, `docs/UNITS.md`): a `fingerprint` step in the measuring report (genuine RK3326 check
  first, panel ID from the kernel log, display, RK817 ID and codec registers, GPIO table, SDIO, pad names and stick ranges, battery
  capacity, a model hash `fp-...`), kernel patch 0006 (the panel driver logs DCS 0xda/0xdb/0xdc and 0x0a once), the genuine check at boot
  with the menu refusing the four sound labs on a suspected clone, the fingerprint in `unit.txt` and `index.tsv`. Tested against fakes
  (report 44 checks, units in dash and bash); the menu's refusal itself has no test; **not run on a unit** (whether the panel answers
  DCS reads is the first thing to see).
- [x] **Units step 4, the tester sheet** (2026-12-07, `docs/TESTERS.md`) and the matching `notes.txt` questions the report writes.
- [x] **Pad test (Pong) with a performance log** (2026-12-07, `docs/PONG.md`): `pockette-pong` (C, framebuffer and evdev, no library; its own
  package in stage 1 and 2), a pad diagram that lights every control, a row of figures a second and a summary in `pong-N.txt` in the unit's
  folder; a menu item. `tests/test_pong.sh` (17 checks, built and run in the build container with recorded input) and two menu checks;
  **not run on a unit**.
- [ ] [S] On the unit: Pad test (Pong). Done 2026-12-12: every control and both sticks, 77.7 frames a second, press latency p50 18 ms, no unknown key.
  Left: two minutes of play, the copy's cost and the battery draw (the log's `mw` column was empty). Figures to the README Performance section.
- [ ] [S] On the unit: rebuilt stage 2a with patch 0006: Full report: is there a `fp panel id` line, are the RK817 ID, GPIO and pad axes read,
  what is the model hash.
- [x] **Probing other units** (2026-12-13): 2 GB accepted by both genuine checks; the full report at a unit's first boot; USB IDs and the running
  device tree in the report; Button check; the original card's screen files in `docs/TESTERS.md`. Tests with fakes; **not run on a unit**. A card for testers is the whole-card image (below).
- [x] **The probing image on a unit** (2026-12-13, `u-2c9ef08c`): the first-start report ran by itself and not again; `running-fdt-bootN.dtb` saved with
  no serial number; USB lines; Button check 26 of 26.
- [x] **The 2 GB Wi-Fi unit's report** (2026-12-13): 2023424 kB with our kernel and TreeOS's loader, accepted as genuine; the RTL8188EU (`0bda:8179`)
  appears on USB with no change to the device tree.
- [x] **Backup of the Wi-Fi unit's stock card, without games** (2026-12-14, `tools/backup-stock-card.py`): BOOT, EASYROMS without games or
  artwork (4286 files, 551 MB, checksums verified), a list of every file that was there, and the layout (p1 FAT 112 MB, p2 ext4 10.9 GB, p3 exFAT).
  Kept by the maintainer, never in this repository.
- [x] **The same card's head image** (2026-12-14): MBR, loader, BOOT and root, 11010031104 bytes, 2.3 GB compressed; its root read in Docker:
  ArkOS for R3XS clones on Ubuntu 19.10, kernel 4.4.189, Realtek's vendor `8188eu.ko` among three drivers for the radio.
- [x] Which Wi-Fi driver the stock card loads at boot (2026-12-15, `docs/USB-PORT-CHECK.md`): none is named; udev loads by alias, and Realtek's
  vendor `8188eu` binds (its `p2p0`), staging `r8188eu` matching too; `rtl8xxxu` and `rtlwifi` blacklisted. `importwifi.sh` only imports a network.
- [x] Facts in the R36S notes say which units they were seen on (2026-12-13: a table of the two units, ID, memory, panel). Neither board name read yet.
- [x] Pong's vblank probe (2026-12-13): it timed a partial first frame (81 and 95 Hz for the 77.4 Hz panel, 2026-12-12); now it syncs first and takes
  the median of nine. **Not run on a unit**: the next Pong run's `INFO pacing` line should read about 77 Hz.
- [x] **USB host on our kernel** (2026-12-13): a keyboard, a card reader, an FM-1 and a USB-C Ethernet adapter work; SSH over the adapter.
- [ ] [M] Idle power (rule 14): measure Pockette's menu with the USB Ethernet adapter out and the backlight fixed (stage 1 measured
  2.7 W with the adapter in; target 1.3 W). The first figure comes from the stage 2a boot's checks.
- [ ] [S] Thermal: the trip points are read from the tree (2026-12-08, `docs/CLOCK.md`: passive 70 and 85 C, critical 115 C, the CPU cooled from
  85 C); left: the cooling behaviour on our kernel, which the Clock check's lowest clock and peak heat show (4 busy cores reached 85 C and 816 MHz on
  TreeOS). Decide the sustained-clock policy from it before any speed claim.
- [x] Thermal governor (2026-12-15, `docs/CLOCK.md`): `S01base` puts the `soc-thermal` zone under `power_allocator` (our kernel defaults to
  `step_wise`, which let four cores reach the 115 C power-off on a Soy Sauce in Arch R's test); `pockette/thermal-step-wise` on BOOT keeps the old
  one; the report lists each zone's policy. `tests/test_clock.sh`. Not run on a unit.
- [ ] [S] On the unit, with that image: the Clock check's busy-cores step: peak heat and lowest clock under `power_allocator` (85 C and 816 MHz on
  TreeOS under `step_wise`). The report's `thermal` line reads `soc-thermal power_allocator; gpu-thermal step_wise` (2026-12-15, `u-2c9ef08c`).
- [x] Sound pitch, the measurement (2026-12-15, `docs/R36S-AUDIO.md`): the sound check first plays 4 s of silence at 16, 44.1 and 48 kHz to `hw:`,
  times it and logs the rate it really played at and `clk_i2s1_src`'s rate; over 3 % off fails (Gizlet OS saw 48 kHz play at 20-41 kHz on
  mainline). `tests/test_sound_rate.sh`. Not run on a unit.
- [x] On the unit (2026-12-15, `u-2c9ef08c`, `sound-check-1.txt`): **the pitch is off on our kernel**: 16 kHz played at about 15421 Hz (-3.6 %,
  `clk_i2s1_src` 100 MHz), 44.1 kHz at 43771 (-0.7 %), 48 kHz at 46153 (-3.8 %), the source then at **1200 MHz**, twice the dividers' rating, as
  Gizlet OS found (smaller errors than its 20-58 %, the same cause).
- [x] Cap the fractional dividers' input at 600 MHz (2026-12-15, kernel patch 0018, our own code): `rockchip_fractional_approximation()` took the
  1200 MHz GPLL whole; a ceiling the SoC sets, 600 MHz on the PX30, makes it take the largest whole fraction under it (I2S, PDM, UART). Not built yet.
- [x] On the unit with 0018 (2026-12-15, `u-2c9ef08c`): `clk_i2s1_src` now stays at **600 MHz** (it went to 1200 before). The rate lines still
  said 16 and 48 kHz 3.6 % slow, but the numbers did not move with the clock (15421 Hz at 16 kHz both times): each play spent about 0.15 s
  starting at those rates (0.03 s at 44.1 kHz), which the one-play timing counted as slowness. **The measurement was wrong, not the pitch.**
- [x] The sound check's timing fixed (2026-12-15): 1 s and 5 s at each rate, divided by the difference, so the start-up cancels out; over 2 % fails.
  `tests/test_sound_rate.sh` (a fake 0.15 s start-up passes). Not run on a unit.
- [x] On the unit (2026-12-15, `u-2c9ef08c`, the next-7 card with 0018): **the pitch is right**: 16 kHz at 16000 Hz (source 100 MHz), 44.1 kHz
  at 44100, 48 kHz at 48120 (+0.2 %), the source at 600 MHz; start-up 0.15 s at 16 and 48 kHz, 0.03 s at 44.1. Whether it was off at 1200 MHz
  (before 0018) is not known: the timing then was the wrong one.
- [ ] [S] ROCKNIX's dark panel (`-a` and `-b`) is left unsolved on purpose (TreeOS's panel path works). Retry only if serial or a
  way into ROCKNIX appears.
- [ ] [S] Spike leftovers on TreeOS, only if still wanted: stopwatch to the launcher, warm and cold reboot, power off, 30 minutes of
  idle battery fall, a report on a cool unit. Stage 1 and 2a measure our own image; these only matter as the comparison.

## 4. First slice: our image to the menu on one unit (about 20-30 working days by r3i6nos's estimate)

Section 1's decisions are made; stage 1 runs. What is left is our own kernel and loader, then the parts the beta needs.

- [x] **Bare-bones budget** (2026-12-07, `docs/PACKAGES.md`): the package allow-list (one reason a line), the size budgets (stage1 40 MB,
  stage2 40 MB, dos 340 MB, then 231 MB without LLVM, 2026-12-09), and the on-unit budget with stage 1's figures.
- [x] **Build checks** (2026-12-07): `tools/check-image-budget.py` runs in every build (before compiling: the allow-list; after: the size
  budget); `tests/test_image_budget.sh` (7 checks) on a Mac. Not yet run inside a full Docker build.
- [x] **The report prints the on-unit budget** (2026-12-07): a `budget` section with PASS, FAIL or SKIP for kernel start to the menu
  (under 5 s), idle load (under 0.1), memory in use (under 100 MB) and idle draw (1.3 W, the mean of the idle samples); the process
  list is pointed to. `tests/test_spike_report.sh` checks it against fakes; **not run on a unit**. A release is blocked on a FAIL.
- [x] Development switch: a file `ssh-on` on BOOT starts SSH and DHCP for the USB Ethernet adapter (stage 1, used on the unit
  2026-12-06); since 2026-12-07 the menu's bar says `SSH on` while it is (tested in dash and bash against fakes).
- [x] Stage 1 image written (`image/`, 2026-12-06): Buildroot 2026.02.3 external tree, defconfig checked against its option names, Docker build, reflash script, boot screen, cues, report and dev SSH switch. **Never built or run.**
- [x] Stage 1 rootfs **built** in Colima (2026-12-06, about 25 min first time, 2 min after): 160 MB ext4, 22 MB used, `e2fsck` clean, only our six init scripts, the cues, the report tool and the dev SSH switch checked by listing the image. Bugs found by reading it and fixed before any flash: Buildroot's own dropbear, syslogd and crond scripts would have started; no /boot directory.
- [x] TreeOS modules saved (75 MB, 1,281 modules), cut to the 6 the image uses (`modules.allow`, 284 MB to 3.6 MB), image rebuilt with them: `e2fsck` clean, 27 MB used.
- [x] **Stage 2a written** (2026-12-07): `pockette_r36s_stage2_defconfig`, kernel 6.12.121 from kernel.org pinned by SHA-256, TreeOS's
  patches 0001, 0004, 0005 and its dts, dtsi and panel driver as kernel patches (all apply to 6.12.121), our patch putting the speaker
  on HPOL, TreeOS's 6.12 config plus `pockette.fragment` (no debug info, `snd-usb-audio`), modules cut to `modules.allow`;
  `reflash.sh --stage2` puts `Image` and the dtb on BOOT under the names TreeOS's `boot.ini` loads and keeps TreeOS's for
  `--restore-kernel`. Recorded in `NOTICE`. **Built 2026-12-07** (`Image` 41 MB, dtb 50 KB, root file system 11 MB used, `e2fsck` clean,
  11 modules kept; the config has the panel, pad, codec and Panfrost built in; the dtb routes the speaker from HPOL). The first build
  stopped on patch 0001 (GNU `patch` needed fuzz; regenerated). **Booted on the unit 2026-12-07** (section 3, "Stage 2a booted").
- [x] **Kernel config trimmed to this board, opt-in** (2026-12-12, `docs/PACKAGES.md`, "The trimmed kernel"): `image/build.sh --trim`, `trim.fragment`;
  `Image` 41.0 to 21.3 MB, `tools/check-kernel-trim.py` passes. Stage 2 built both ways; the graphics image not built with it. **Not run on a unit.**
- [x] On the unit (2026-12-12, `docs/SPIKE-RESULTS.md`): the trimmed kernel's stage 2 image boots to the menu; screen, pad, speaker, clocks, sleep and
  USB devices work.
- [x] **The trimmed kernel is the default** (2026-12-13, `docs/PACKAGES.md`, `docs/SPIKE-RESULTS.md`): on the unit the graphics image with it works,
  SSH over the adapter included; `Image` budget 23 MB enforced; `--full-kernel` builds the untrimmed one.
- [x] Ren'Py's scripts are compiled at build time (2026-12-13, `post-build.sh`): the engine's 91 common scripts shipped uncompiled, so every start
  compiled them and the read-only root kept none. Compiled in a container; budget 246 MB. No image built. (The GPU device item ended with the
  source-built Ren'Py.)
- [ ] [S] On the unit: Ren'Py's first frame with the next image (49.7 s before).
- [x] The USB Ethernet adapter works without the `rtl_nic/rtl8153a-3.fw` it asks for (2026-12-13): no firmware binary is added.
- [ ] [M] Trim further towards 16 MB (from 21.3), `PREEMPT` level, cpufreq governor, zram; a `-mcpu=cortex-a35` kernel build is to try, never
  `-march=native`. After the trimmed kernel has run on a unit.
- [x] **Stage 2b's loader built** (2026-12-07, `docs/PINS.md`): U-Boot 2026.01 `odroid-go2_defconfig` with rkbin's DDR v2.12 and BL31
  v1.37 from our pinned `pockette-rkbin` package, as `u-boot-rockchip.bin` (9.5 MB, for sector 64). Built only; never written to a card.
- [x] **The bootloader decided** (maintainer, 2026-12-13): TreeOS's vendor-style loader (`docs/CARD-IMAGE.md`); `image/make-card.sh` writes it by default,
  `image/release.sh` refuses an image with it. `tests/test_card_image.sh`, `tests/test_release.sh`.
- [x] **The whole-card image booted** (2026-12-13, unit `u-2c9ef08c`): menu, the automatic report, EASYROMS grown from 64 MB to 121 GB; no `logo.bmp`
  was needed.
- [x] **Room kept for `/data` when growing** (2026-12-13; a card from the image had 64 MB), and the grow powers off instead of restarting (the hang
  seen on `u-2c9ef08c` too). `tests/test_bootcard.sh`, `tests/test_power.sh`.
- [x] **On a unit, from a fresh whole card** (2026-12-13, `u-2c9ef08c`): `/data` 2048 MB after the grow, the unit turned off, stayed off and started again.
- [ ] [S] The same power off with the charger plugged in: does it stay off? (Plugged in after power off it does, with our loader, 2026-12-24.)
- [x] No data partition on a first start that is about to grow EASYROMS (2026-12-13, `pockette-bootcard auto`, `tests/test_bootcard.sh`; not run on a unit).
- [x] The boot log's first line has its start time (2026-12-13: `rcS` mounts `/proc`; not run on a unit).
- [ ] [S] Unit `u-2c9ef08c` ran hotter and drew more than the first: 84 C busy against 74 C, 1.6 W idle against 1.4 W (one report each, different charge).
  Measure both again alike; the Wi-Fi chip is powered with no driver (and Pockette cannot switch it off yet: the Wi-Fi item).
- [x] **A loader a release can carry, built** (2026-12-24, `docs/CARD-IMAGE.md`): mainline U-Boot 2026.01, unpatched, in the vendor slot behind the same DDR
  code, miniloader and BL31 v1.34 the units start with, without OP-TEE. `image/loader/build-loader.sh`, `image/write-loader.sh`, `make-card.sh --loader pockette`,
  and the release script asks for its source. Same bytes in two builds; its boot commands started a card image in QEMU (`tests/test_loader.sh`).
- [x] **It starts a unit** (`u-2c9ef08c`, 2026-12-24, the maintainer): written with `image/write-loader.sh` on a card in use: normal picture, NTT-Files played
  `STRIVING.MID`, Restart came back, power off with the LED out, the charger plugged in while off left it off with the red LED on. Its kernel log names the loader and has 8 MB more memory; Linux itself is no faster (init at 1.20 s, 1.18 to 1.25 before).
- [x] It has run `next-23` and `next-26` on `u-2c9ef08c` since (2026-12-24 to 31, named in the kernel logs): five sleeps and wakes in one run of 4 h 47 min, the time asleep included.
- [x] **The same loader on `u-a1a10604`, from a whole card** (2027-01-01, `next-26`, written by `image/write-card.sh`): first start, EASYROMS grown, four starts, sleep and wake, Restart, Power off, no kernel error, sound and buttons right after the wake;
  the menu about 5 s after the kernel starts, 3 to 5 s from power on by the maintainer's feel (`docs/CARD-IMAGE.md`). `image/write-card.sh` writes the partition table last, as macOS adds files to a card it can mount.
- [x] **Pockette's loader is the default** (2027-01-01: `make-card.sh`, `CLAUDE.md`, `docs/`); TreeOS's is `--loader treeos`.
- [ ] [S] A card with `--bl31 1.37` (it fixes kernel panics when the memory clock changes): both units, once.
- [x] Not needed, as ours starts both units (2027-01-01); kept as reading: the other ways to a loader with source. The same chain rebuilt from published source (Hardkernel's `odroidgoa-v2017.09` U-Boot
  with rkbin's DDR and BL31, pinned), or TreeOS publishing its source, or stage 2b.
  **Two leads with published source (read 2026-12-15, neither run by us):** andr36oid's mainline U-Boot v2026.10 for the R36S family
  (github.com/andr36oid/uboot-mainline, branch `andr36oid`: board `gameconsole/r36s`, panel and boot logo from the BOOT DTB, RK817 gauge and
  charge screen, `boot.ini`; rkbin DDR v2.12 and BL31 v1.34 fetched by commit and SHA-256) and Andre Renaud's U-Boot v2026.10
  (github.com/AndreRenaud/u-boot-r36s, branch `r36s-v2026.10`, built by his Buildroot `r36s-2026.08`; 1.0 s from reset to the kernel). Either may
  be closer than rebuilding Hardkernel's 2017.09 or making stage 2b's `odroid-go2` config work. How they differ (their commit lists): Andre
  Renaud's is a clean upstream-style series for one panel (an NV3051D driver, PX30 VOP and DSI, UHS DDR50 reads, caches on before relocation,
  the RK817 boost, DWC2 host VBUS), so Panel 4 only; andr36oid's reads the panel from the DTB on BOOT (any panel), keeps `boot.ini` (our cards'
  format), adds the charge screen and the low-battery stop, and its SPL tries the SD card before eMMC. BL31 v1.37 fixes a DDR
  frequency-change panic our DMC driver can hit (Arch R `dd31fcb`).
  **A third lead, the closest to our card (read 2026-12-24, not run by us):** PaperPlane OS (github.com/PaperPlaneOS/paperplane `4c6443b`,
  `chips/rk3326/loader-mainline/`, GPL) ships mainline U-Boot 2026.01 from published source in the vendor U-Boot slot (sector 16384), behind the same
  DDR v2.12, miniloader and BL31 v1.34 places as the loader we use, on its R36S V30; its image for our boards (Panel 4 V21, V22) is not confirmed yet. Only the
  slot would change, so a bad build is undone by writing that slot back. It boots `extlinux.conf`, not `boot.ini`, and turns off when a charger starts it.
  Our own loader above is built this way; its "R36S universal" image on a spare card is a cross-check if ours fails there.
- [ ] [M] **Our own loader on a card (stage 2b, `--own-loader`)**: the card image is made (2026-12-11): our U-Boot at sector
  64, BOOT with `extlinux.conf`, the system, EASYROMS; `tests/test_card_image.sh`. Left: write it to a spare card and see whether `odroid-go2`'s
  U-Boot brings the R36S up (power hold, SD, DRAM); if not, an R36S U-Boot device tree; then U-Boot's log saved on BOOT. **Blocked: the unit.**
- [x] **Graphics in the menu image** (ticked 2026-12-11; done by section 5c's work): the graphics image has Mesa Panfrost, SDL2 on KMS/DRM, the
  menu and the runtimes, and boots to the menu on the unit.
- [x] Mesa for Panfrost without LLVM on the target (2026-12-09): `image/br2-external/buildroot-patches/0001-mesa3d-panfrost-without-target-llvm.patch` (applied to Buildroot's `mesa3d`
  by `inside-build.sh` from pristine copies each run) adds `BR2_PACKAGE_MESA3D_HOST_LLVM_ONLY`: `mesa_clc` and `panfrost_compile` are still built on the host, the target Mesa is
  `-Dllvm=disabled`, and the image has no LLVM, clang, libclc or SPIRV translator. **Built 2026-12-09** (graphics image `rootfs-dos.ext4`): `libgallium` needs no libLLVM, nothing in the
  target does, the target tree is 231 MB (478.7 MB before), the `dos` budget is 260 MB, `tests/test_runtimes_image.sh` and the budget tests pass. **Not run on a unit: Panfrost with
  no LLVM must still draw (the GPU check and a GL game), and `libSPIRV-Tools` (12 MB) is still linked by `libgallium`, so it stays.** Reflash the unit and run `pockette-gpu compare` before trusting it.
- [ ] [L] The menu and theme from r3i6nos, ported to the image (first-slice reuse decision). The image has Pockette's own menu (`docs/MENU.md`) and
  r3i6nos's LÖVE theme; r3i6nos's menu is not ported. Whether it still should be is the maintainer's call.
- [x] **Audio on our kernel** (ticked 2026-12-11): the HP route set at boot, mono for the speaker, the volume keys and USB headphones are in and
  heard on the unit (the speaker; USB untested). The shared mixing output (dmix) is left out on purpose, as r3i6nos does: one program plays at a
  time and benchmarks stay clean (`docs/MENU.md`). No jack toast: gpio 86 never moves. The volume keys on our kernel are their own item (section 5c).
- [x] Input (ticked 2026-12-11): the joypad driver is in our kernel with the stock codes, SDL's mapping is made from its key list, and the pad
  works on the unit. It does not depend on the panel, so the carousel can use it.
- [x] First-run report (2026-12-11, `S95report`, `docs/FIRST-RUN.md`): the first boot of each image version on each unit writes
  `pockette-units/<id>/first-boot.txt` (boot times, data partition and sound logs, kernel errors, the device report). `tests/test_first_report.sh`;
  not run on a unit.
- [x] **Audible cues written** (2026-12-09, `docs/FIRST-RUN.md`): `working`, `done`, `error`, `attention` (two even notes) and `carousel-failed` (the error cue,
  then a 0.7 s low tone); 0.35 to 0.40 of full scale, 880 Hz and above; `tests/test_cues.py` checks length, peak, clipping and clicks offline (passes).
- [ ] [S] On the unit: hear `attention` and `carousel-failed` (`pockette-cue attention`), and every cue at the stage 2a boot.
- [x] **First-run and the panel carousel** (2026-12-11, `docs/FIRST-RUN.md`): without a board file on BOOT the menu asks whether the screen can be
  seen, with the cues; a face button writes the board file. Panel 4 only; switching between panels comes with them (section 5). `tests/test_carousel.sh`.
- [x] On the unit (2026-12-12, the maintainer): the carousel asked, the tones played over the speaker, a face button wrote `board.txt`
  (`confirmed-by: carousel`), and the date dialog set UTC+8 (`clock.txt`, `timezone`, `clock-asked` on BOOT). `first-boot.txt` was written 30 s after the boot.
- [ ] [S] On the unit: the power figures (idle, a game, asleep). The battery and charger readings, the low and critical battery warnings, power
  plugged in and out, the power key (a clean power off) and Sleep are in the image.
- [x] Self-contained image (2026-12-11): `image/make-card.sh` makes it with its SHA-256 and `.xz`; signing and the release folder are
  `image/release.sh` (section 5b), the first-boot log is `S95report`. Whether it boots is the stage 2b item.

## 4b. Before release: a menu that is easy to use, apps from the card (asked 2026-12-13, `docs/UI.md`, `docs/APPS.md`)

- [x] **Apps from the card:** `pockette/install/` on either card, newest version unpacked to `/data/apps`, listed in the menu; NTT-Files and
  PlayFont replaced only by a later one (`tests/test_apps.sh`). **Not run on a unit.**
- [ ] [S] On the unit: the folder appears on EASYROMS; drop a newer NTT-Files or PlayFont `.deb` in it, restart, open it; delete it, restart.
- [x] **The menu in text mode**, built 2026-12-13 (`docs/UI.md`): LOVE on pockette-theme (Nord, gradients, monochrome drop shadow), the text menu
  as fallback. **Appears on the unit** (2026-12-13), after the lost-arguments fix; to check there: the first screen without a
  press (black until one, fix not yet run), and each group, tool and the way back.
- [ ] [S] On the unit: the menu appears (how long from power on), pad, windows, each item runs and comes back, the volume and battery figures,
  a toast, idle power against the text menu. `menu.log` if the text menu shows instead.
- [x] The games list in the menu (2026-12-13, `docs/UI.md`): windows by runtime, Y for more; reports in a scrolling window; Power off and Clear
  battery history ask in a window; a toast icon. Model tests; **not run in LOVE or on a unit**.
- [x] The date dialog, Format's questions and Eject in the menu (2026-12-13; model tests only).
- [x] **The first start's big screens** (2026-12-14, asked by the maintainer, `docs/FIRST-RUN.md`, "What the screen shows"): `stage.sh` draws each
  phase (cards, unit check, games, turn on, data) in colour and ANSI art: block-letter logo, the steps, a framed box, a bar with the time, and a
  band saying what to do; the console's palette is Nord. `tests/test_stage.sh` checks every screen's glyphs and size through
  `tools/console-preview.py`. Seen as previews only.
- [ ] [S] On the unit, with a fresh card of the next image: the first start's screens from arm's length (readable? the bar moving? the done
  screen up until the unit is off?), and the Nord console in the console tools.
- [x] **The screen question made obvious** (asked by the maintainer, 2027-01-01): CAN YOU SEE THIS? in big letters with an eye and the buttons, its colours changing at each ping. In the next image; seen as previews only.
- [ ] [S] Grow EASYROMS and the data-moving questions in the menu, if wanted: rare screens, the console's now in the same font.
- [x] A hidden Developer menu (2026-12-13): the file `pockette/developer` on BOOT shows it; the text menu hides the same items.
- [ ] [S] The maintainer tunes which items are Developer items and their order. **On a unit session, put `pockette/developer` on BOOT first.**
- [x] The console in ANSIapps Mono 10x20 (2026-12-13): the font made at build time, loaded at boot; long lines wrapped to 64. No image built.
- [ ] [S] On the unit: the console font loads (64x24), nothing is cut off on the console's screens.
- [x] Screens audited against the rule, graphics grants proposed (2026-12-13, `docs/UI.md`; the grants are the maintainer's to give).
- [x] `pockette/install` and apps' files prefer the data card (the data card wins a tie; app data: `pockette-appdata`, 2026-12-13). Untested on a unit.
- [x] Built at checkpoint 0.0.16: the graphics image with today's fixes except Pong's (the graphics image has no `pockette-pong`: stage 1 and 2 only), NTT-Files 1.3 (the image has 1.2) and PlayFont.deb 0.3.6 (has 0.3.5), and check it against its
  245 MB budget. It is the image for the next unit session.

- [x] *Pad test (Pong)* is listed only where `pockette-pong` is (2026-12-13; the graphics image has none).

## 5. Beyond the first slice

Moved here 2026-12-07 because the beta (menu, sound, input, Panel 4) does not need them:

- [x] **Figures for tuning DOS sound and MIDI** (2026-12-12, `docs/DOS-TUNING.md`): `pockette-run-dos` makes a `dos-runs/` folder per start for mididos's
  `--stats` figures and adds `launcher.txt`; the DOS IO Check lists the key lines; `POCKETTE_DOS_SOUND_QUEUE` and `POCKETTE_DOS_SOUND_BUFFER`. Fake-engine
  tests pass. Needs a new image with mididos's `--stats` build, then [S] a unit session to see whether the figures answer the questions.
- [x] **The DOS check** (2026-12-07, `docs/DOS-RUNTIME.md`): `pockette-dos-check` and the menu's *DOS IO Check* run IO Checker for DOS's self-run
  (`IOCHECK /A`) through the DOS launcher on Panfrost and on Arm's driver, and log per driver the kept-up sound loads, clock and frames, run time,
  thread CPU, memory, draw and underruns; `pockette-run-dos` takes a program line with arguments. `tests/test_dos_check.sh` (18 checks, fake DOSBox).
- [x] **DOSBox runs flat out** (decided 2026-12-10, `docs/DOS-RUNTIME.md`): Panfrost, performance governor at the top CPU clock (1416 MHz) and the DDR floor at
  the top of its table (528 MHz), put back afterwards. Tests with fakes pass.
- [x] **One IO check in the menu** (asked 2026-12-10): *DOS IO Check*, DOSBox Staging against mididos; *IO Checker (manual)* and *Clock check* taken out. Not run on a unit.
- [x] **1416 MHz did not take effect** (found in `dos-check-7/`, fixed 2026-12-10, `docs/CLOCK.md`): the first request after a boot left the CPU at 1296.
- [x] On the unit (`dos-check-8/`, 2026-12-10): the clock fix works, 1416 MHz in every sample. First DOSBox Staging against mididos: **4 of 9** loads
  kept up against **9 of 9**; mididos drew 2.48 W against 2.34, peaked at 70 C against 60, and had 772 sound underruns (the report says 200: the log stops there).
- [x] By ear on the unit (maintainer, 2026-12-10, `dos-check-8`'s run): mididos sounded great, much better than DOSBox Staging at first impression.
- [x] **mididos is the default DOS engine** (maintainer, 2026-12-10), with the on-screen keyboard, menu and keymaps ported to it; `pockette-engine.txt`
  in a folder asks for Staging (`docs/DOS-RUNTIME.md`).
- [x] **LAUNCHER** (asked 2026-12-10, `docs/DOS-LAUNCHER.md`): the DOS item opens a pad-driven program launcher (groups, file browser, launch
  settings, buttons per program). `pockette-dos-launcher`, `image/build.sh --launcher DIR`, `tests/test_dos_launcher.sh`; ran end to end under
  mididos in a container. **No image built with it; not run on a unit.**
- [x] Build the graphics image with `--launcher` and `--mididos` (2026-12-11; built again the same day with mididos `92c3de1`: 0.2.1's copy fix
  and USB MIDI used by itself; 262.2 MB). `snd_usb_audio` is loaded at every boot (`modules.allow`), its MIDI modules in the image. Not run on a unit.
- [x] **DOSBox Staging removed** (decided by the maintainer 2026-12-12): everything that touches DOS is mididos. Gone: the `dosbox-staging-pockette` and `iir1` packages (and opusfile, speexdsp from the config),
  `pockette-engine.txt`, `POCKETTE_DOS_ENGINE`, the DOS IO Check's Staging column and `--engine` (it stays as a mididos-only check, `dos-check-N/<run>-stats/run.txt` first), the Staging on-screen keyboard test; `image/build.sh --config dos` needs `--mididos`.
  `tests/test_dos_check.sh` and the others pass. **Image rebuilt with every input: 243.9 MB (was 262.2), no Staging file in it (the build script now makes the target again when it finds one); budget lowered to 245 MB. Not run on a unit.**
- [x] LAUNCHER still offers an engine setting, which is ignored now (`pockette-dos-launcher` takes no `engine=` line): its project is told (2026-12-12).
  Dropped there (2026-12-14, LAUNCHER 0.8.0, not released); the 0.0.16 image still has the old build.
- [x] The graphics image built with LAUNCHER 0.8.0 (2026-12-14; no engine setting; every DOS program's About page, with a mididos badge):
  `tests/test_dos_launcher.sh` passes; the image's `LAUNCHER.EXE` is the 0.8.0 build's, byte for byte. Not run on a unit.
- [x] **A LED probe** (asked by the maintainer 2026-12-12, `docs/LED-CHECK.md`): the device report lists `/sys/class/leds`, and *Checks and reports > LED check* takes each LED off, on and blinking and reads it back.
  `tests/test_led_check.sh`. Not run on a unit.
- [x] On the unit (2026-12-12, `led-check-1`): three LEDs in sysfs (`red:charging`, `blue:status`, `led`); the maintainer saw a blue LED blink and the red LED stay on (charging); no steady state of any was seen.
- [ ] [S] (run 2026-12-17: `led` seen lit at 0 and dark at 1, so probably active low; which LED is the blue one is still unclear) On the unit: run the LED check again (it now has a baseline, tests one LED at a time and asks "is any LED lit?"), **charger out**: which sysfs LED is the blue one, is `led` active low? Then decide: off at sleep, a status blink, or leave it
  (a pulse while the board sleeps is not possible without a PWM LED or a wake-up timer).
- [x] **A MIDI check** (asked by the maintainer 2026-12-12, `docs/MIDI-CHECK.md`): *Checks and reports > MIDI check* tests a USB MIDI device both ways: the
  kernel side, notes written from Linux and what the device sends, then `MIDICHK.COM` (original, nasm) talking to mididos's MPU-401 as a game does
  (reset, UART, 35 bytes out, input by IRQ 9 and by polling). `tests/test_midi_check.sh` (fake root and fake mididos); the COM ran under DOSBox-X
  with an MPU-401 and no device. Not run on a unit or with a real device.
- [x] On the unit with the maintainer's FM-1 (2026-12-12, `midi-check-1`, `docs/MIDI-CHECK.md`): **MIDI works both ways**, through Linux (54 bytes in) and through mididos (114 bytes by IRQ 9). Found: Pockette
  routed the unit's sound to the FM-1's USB audio, which played PlayFont with heavy distortion and noise (the maintainer); `pk_usb_scan` now passes over a USB card with a MIDI port.
  Two faults in the check fixed (the host-report key, the FM-1 write). Facts went to the FM-1 and R36S notes.
- [x] The MIDI check tries a device plugged in while a DOS program runs and names a second port (2026-12-13; fakes only).
- [x] **A screen while DOS starts** (2026-12-14, asked by the maintainer: LAUNCHER took about 15 s, black): `pockette-run-dos` draws a stage screen
  (`STARTING <PROGRAM>`, the sweep, the time, the ping) on the console until mididos logs its first picture, and writes how long that took to
  `launcher.txt` ("first picture: N s"); the DOS IO Check leaves it out. `tests/test_dos_launcher.sh`. Not run on a unit. On `u-2c9ef08c`
  mididos's own figures began 18.7 s after it started, before DOS's first text screen: most of the wait is inside mididos (asked of it).
- [x] The DOS start screen on the unit (2026-12-14): seen briefly, top-left (sized from the wrong place: fixed), then black until
  `first picture: 19 s`: the wait is in mididos's window (asked of it again).
- [x] The big screens kept in place (2026-12-14): bars stood in the wrong place on the unit; stray console lines now scroll only the bottom
  row, and kernel messages are kept off the console. `tests/test_stage.sh`.
- [ ] [S] On the unit: the DOS start screen centred, the first start's bars in place; compare `first picture` for LAUNCHER (E: the whole games card and F: the data card mounted) with a
  program from the Games list (neither): if the drives cost the time, mount them only when LAUNCHER's file browser needs them.
- [ ] [S] On the unit: DOS opens LAUNCHER; add a real game, change its speed and a button, run it, come back with Select + Start. Time both
  switches; if they leave a black screen for more than a moment, give them progress. Blocked: the image above, the maintainer.
- [x] A release image carries LAUNCHER, as a binary only (decided by the maintainer 2026-12-10). So release images are built with `--launcher`.
- [ ] [S] On the unit: in mididos, type at the DOS prompt with R3's keyboard; in a game, change a button on the Keymap page, leave, start it again.
- [x] Long file names in mididos (2026-12-10), as DOSBox Staging has them. Tested in a container, not on a unit.
- [x] The DOS check's mididos underrun count (2026-12-11): taken from mididos's last line; without it (the engine was killed) the lines are counted and
  200 reads "200 or more". `tests/test_dos_check.sh`.
- [ ] [S] On the unit: mididos at 1416 MHz and 528 MHz, on Panfrost, in the DOS prompt and a game: the log lines say what was set and what was put back
  (the Clock check and `mem-check` prove the clocks; this proves the launcher).
- [x] **Sound-load page** (asked 2026-12-10, built in IO Checker by ansiapps-dos, committed there, not released): checkboxes for UltraSound 14/24/32, FM 9/18, PCM, speaker, LPT 8/16,
  Start by hand, bouncing bars and clock %. From the DOS prompt: `IOCHECK /S`.
- [ ] [S] Put the new IOCHECK build (its folder) on the games card and try the page on the unit; older builds ignore `/S` and open at the start.
- [x] **On the unit: *DOS IO Check*** (`dos-check-1` to `-3`, 2026-12-08): DOSBox runs on our kernel on both drivers, the pad and Select+Start work;
  none of nine loads kept up at 1296 MHz (62-96 %) against r3i6nos's seven at 1512 on the stock kernel (`docs/DOS-RUNTIME.md`). Was "never yet".
- [x] **`mali_kbase` for our kernel, built** (2026-12-07, `docs/GPU-SWITCH.md`): ROCKNIX's `mali_kbase` at `39da994b` (r54p2-02eac0) as our package
  `mali-kbase-pockette`, the devicetree platform as ROCKNIX builds it; it builds against 6.12.121 (`vermagic 6.12.121-pockette`, one warning in Arm's
  code: an unchecked `regulator_enable`), 1 MB in `updates/`. Our config already had what its Kbuild needs (`GPU_TRACEPOINTS` is not needed). Panfrost
  is now a module so one or the other is loaded. **Never loaded on a unit.**
- [x] **The GPU switch, image side** (2026-12-07, `docs/GPU-SWITCH.md`): `pockette-gpu` (status, use, boot, env, run, compare) and `S07gpu`; Arm's
  driver used from `pockette/libmali/` on BOOT only after the installer's pin (size, SHA-256, `SOURCE.txt`) checks; a switch without a reboot that
  puts the old driver back on failure; `pockette/gpu.txt` for the boot choice, Panfrost and an error toast when it cannot be honoured; menu items
  *Graphics driver* and *Graphics compare*; the device report's `gpu` section; the DOS launcher takes the chosen driver. The graphics image now
  builds our kernel too (`reflash.sh --dos`). `tests/test_gpu.sh` (32 checks, dash and bash, fake root). Built in the graphics image (300 MB, within
  340). **Never run on a unit.**
- [x] **The GPU switch's first unit runs** (2026-12-07, `docs/GPU-SWITCH.md`): kbase binds the GPU on our kernel, at boot and live, and the round
  trip to Panfrost works. Panfrost's first figures: 78.2 fps flipping to the panel, 1242 to 1293 fps off screen, msaa4 141, the plasma shader 7.3,
  1.3 to 2.8 W. Two compare bugs found and fixed (kmscube's standard input; off screen it needs a size and a device). **Arm's driver drew nothing:**
  libmali's GBM device fails to start.
- [x] **DMA-BUF heaps in our kernel** (2026-12-07): system and CMA, as ROCKNIX's RK3326 config has; on the unit `/dev/dma_heap/` has `system` and
  `reserved`, and libmali is pointed at `system`. **libmali's GBM still does not start**, with nothing in the kernel log. The build now rebuilds
  `mali_kbase` whenever the kernel's config changes (it had stayed built against the old kernel).
- [x] **Arm's driver draws** (2026-12-07, compare 7): strace (added to the graphics image, the maintainer's decision) showed libmali opening
  `MALI_WSIALLOC_MEMORY_HEAP_NAME` as a path; with `/dev/dma_heap/system` all five runs finish (`Mali-G31`, GLES 3.2). First comparison: Arm's
  driver about twice as fast on GPU-heavy work (shader +101 %, msaa4 +123 % at 0.9 W less), Panfrost ahead on tiny frames (smooth -72 %,
  textured -50 %; kbase stayed at 200 MHz), both 78.2 fps on the panel (Arm +0.4 W). No hook needed. `docs/GPU-SWITCH.md`.
- [x] (dropped: the Arm comparison is no longer wanted, the maintainer 2026-12-12) Repeat the compare (three runs, cool unit, charger out) for a spread.
- [x] Take strace out of the graphics image (2026-12-09: out of the defconfig and `docs/PACKAGES.md`; `pockette-gpu` runs its trace only when strace is there). Untested: an image build.
- [x] kbase's power bug fixed in our package (2026-12-11, patch 0001, `docs/GPU-SWITCH.md`): the supply and clocks are enabled at init and never
  disabled twice. Built into the image.
- [ ] [S] On the unit under Arm's driver: no `unbalanced disables for vdd_logic` and no `_regulator_put` warning in `dmesg` after a game, idle and
  a switch back. Needed before Arm's driver is offered to anyone.
- [x] **`bash` in the graphics image** (decided by the maintainer, 2026-12-07): `pockette-run-dos` is a bash script and the image had none, so the DOS
  runtime could not start there. `BR2_PACKAGE_BASH` (with `BUSYBOX_SHOW_OTHERS`, which Buildroot needs to offer it); `/bin/sh` stays BusyBox; root
  298 MB of 340. Built; the launcher not yet started on a unit.
- [x] **Stage 2 rebuilt with Panfrost as a module** (v0.0.6, 2026-12-07): the build now reconfigures the kernel when its config or fragment
  changes (Buildroot does not). With no GL library in stage 2, no GPU driver loads there at all; not yet booted that way on a unit.
- [x] (dropped: the Arm comparison is no longer wanted, the maintainer 2026-12-12; Panfrost stays the default) Measure Panfrost against libmali on
  the same ports. `pockette-gpu compare` and the Runtime check's `--drivers both` stay for when they are asked for.
- [x] **USB headphones** (2026-12-09, `docs/R36S-AUDIO.md`, "USB audio"): a plugged-in USB sound card takes the default device (stereo, straight to `hw:`) and the volume keys (its own playback
  volume, capped at 75 percent of its range, its level kept apart on the boot drive); `pockette-hotplug` follows plug and unplug with a toast; `pockette-sound usb off` is the off switch. Tests with a fake USB card pass
  in sh, dash and bash; **not run on a unit** (needs the new image: `pockette-sound` and `pockette-hotplug` are in the overlay).
- [x] **USB earphones stutter: the interrupt off CPU0 and the clock held up** (2026-12-15, `docs/R36S-AUDIO.md`, "USB audio"; Hydrolik's playback
  report found its own side clean, the USB controller's ~10000 interrupts a second on CPU0 and schedutil's clock changes below it): while a USB
  card is the output, `pockette-sound apply` moves the dwc2 interrupt to CPU3 and holds the clock at the top plain clock, and puts both back
  when the card goes; `pockette/usb-audio-hold.txt` (`off`, `irq`, `clock`, a MHz) to compare. `tests/test_menu_sound.sh` (sh, dash, bash).
  Not run on a unit.
- [x] **The hold heard on both units** (2026-12-15, the maintainer, the 1d27040 image, Hydrolik 0.0.8 and 0.0.9 at 44100 Hz, a USB-C headset
  that takes only 48000 Hz S32): on `u-2c9ef08c` (Wi-Fi) "much better, a little crackling on occasion"; on `u-a1a10604` (no radio) **no more
  stutter, smooth, but a light background crackle "like a fireplace"** on a song; tracker and MIDI music sounded cleaner than recordings.
  The reports show the interrupt on CPU3 (about 2.9 million there, 16583 on CPU0) and the clock held at 1296 MHz; Hydrolik found no gap on its side.
- [x] **At 48000 Hz the crackle stays** (2026-12-16, `u-a1a10604`, the maintainer; `hydrolik.log`: opened at 48000 Hz, 4096 frames, no late
  callback; the hold on): so it is not alsa-lib's rate converter but below ALSA, or not in the data at all.
- [x] **The crackle is in the data, on our kernel** (2026-12-16, the maintainer): none in silence (not power noise); the same headset and song
  clean on a Mac; music played clean on this R36S under r3i6nos (its stock kernel, Rockchip's own USB driver).
- [x] **The hold keeps CPU3 out of deep sleep** (2026-12-16, `usbaudio.sh`): our tree's PSCI `cpu-sleep` takes 120 us to enter and 250 us to
  leave, two microframes, so a USB interrupt that finds CPU3 asleep can miss one; while held, CPU3's idle states past WFI are off, put back with
  the rest. `sleep` in `pockette/usb-audio-hold.txt` leaves them on, to compare. The status line counts each deep state's entries.
  `tests/test_menu_sound.sh` (sh, dash, bash). Not run on a unit.
- [x] **USB earphones play clean** (2026-12-16, `u-a1a10604`, the maintainer, the 5989f73 system): with CPU3 kept out of deep sleep the same
  song plays clean at 44100 and at 48000 Hz; the crackle was the idle state. Written into the R36S notes as the rule for USB sound.
- [ ] [M] If it still stutters: the port errors (`-71`, `disabled by hub (EMI?)`) — the port's signal and power, another headset, the dwc2
  host's DMA and FIFO settings, and on a board with the radio, the radio on the same lines (Pockette's kernel has no Wi-Fi code, so its
  firmware never runs; the chip stays powered from the 3.3 V supply).
- [x] Apps built on r3i6nos's theme show the toast (2026-12-14, `docs/MENU.md`): NTT-Files, PlayFont and LÖVE apps with r3i6nos's toast read
  `/run/r3i6nos-hotplug/events`, the same line format as ours; `S12hotplug` links it to `/run/pockette`. `tests/test_toast_bridge.sh`. Not run on a unit.
- [ ] [S] On the unit: plug headphones in while NTT-Files is open, then while PlayFont is: the toast over their top row.
- [ ] [S] On the unit: DOS shows the toast (mididos 0.4.0 draws it; in `pockette-next-16`).
- [x] The toast's status glyph in the menu (2026-12-13; the console has no such glyphs).
- [ ] [S] A Wi-Fi toast once the image has Wi-Fi.
- [ ] [M] Built-in Wi-Fi, for boards that have it: a 2 GB unit carries a Realtek RTL8188EU on USB (`0bda:8179`, on the OTG port's controller; read on the unit under stock ArkOS, 2026-12-13). Our trimmed kernel has `CONFIG_WLAN` off. Needs the driver (mainline `rtl8xxxu`, to be confirmed on 6.12), its firmware file (licence and pinned hash in `NOTICE`), any power supply in the device tree, a way to join a network from the menu, and Wi-Fi off unless wanted (idle power). **Wi-Fi or USB-C is chosen at boot, and switching needs a restart** (the maintainer, 2026-12-18, andr36oid's way): the radio's driver is a module, never built in (TreeOS's config has `CONFIG_RTL8XXXU=y`), and with Wi-Fi off neither it nor its firmware is loaded. **On `u-2c9ef08c` the radio and the USB-C port share the only USB port** (2026-12-14, the card's reports; a device plugged into the USB-C port takes the bus from the radio, seen the same day, though headphones there did not play): the OTG controller's root hub has one port and the radio is on it directly (`1-1`, no hub), powered from boot, so no outer device enumerates; USB headphones played nothing there (all sound on the speaker). Its supply is not in TreeOS's device tree (RK817 LDO1 and LDO9 are not described, so the loader's state stands; LDO9 `vcc_wifi` on V30 boards), so Pockette cannot switch it off yet. The fix: the radio off unless Wi-Fi is wanted, and a USB device usable then, if the board's wiring allows it (next two items).
- [x] **USB port check** (2026-12-14, `docs/USB-PORT-CHECK.md`, Developer > USB port check): on a board with the radio, switches RK817 LDO9 off for a moment (a write the PMIC reads back) and looks whether the radio leaves the bus and a USB-C device comes; A leaves it off until restart, B puts it back. Nothing switched where there is no radio. Fake-chip tests pass in sh, dash and bash; **not run on a unit**.
- [x] On `u-2c9ef08c` (2026-12-14, the maintainer): plugging USB headphones into the USB-C port **took the radio off the bus by itself** (toast "USB
  removed: 802.11n WLAN NIC"), but they did not play; the check, run with them in, saw no radio and wrongly said the board has none.
- [x] The USB port check fixed for that (2026-12-14, `docs/USB-PORT-CHECK.md`): with no radio it asks for the USB-C port to be emptied and looks again;
  it watches what plugging in does before switching anything; the report ends with the kernel's USB lines. `tests/test_usb_port_check.sh` (cases 8, 9). Not run on a unit.
- [x] The card's reports kept (2026-12-14): both check runs read RK817 `0xb4 = 0x02` (LDO9 off, the boost on, **the OTG switch off**) with no
  radio on the bus; no kernel log of the plug-in was kept (only the first boot's). With the OTG switch off the USB-C port likely has no 5 V,
  which would explain silent headphones once the radio has let go of the bus (read from mainline's RK817 bits; not proven).
- [x] The USB port check names the boost and OTG switch, and when the radio lets go of the bus but no device comes, offers to switch the OTG
  switch on (`0xb4 <- 0x44`, read back; off again with `0x40` unless kept until restart) and watches for the device (2026-12-14,
  `tests/test_usb_port_check.sh` cases 9 and 10, fakes only).
- [x] On `u-2c9ef08c` (2026-12-14, the changed check): the headphones are seen by the kernel once the radio lets go, but fail to enumerate
  (`error -71`, taken for high-speed); they were powered with the OTG switch off; switching it on changed nothing (the kernel had given up).
  The check now asks for a replug after its step (`tests/test_usb_port_check.sh` case 11). Toasts name the radio ("Wi-Fi radio off: a USB-C
  device has the USB bus") instead of its chip.
- [ ] [S] On `u-2c9ef08c` under stock ArkOS: do the same USB headphones play from the USB-C port (Wi-Fi on, then off)? If not there either, the
  board shares the radio's data lines with the port and only cutting the radio's power can free it; then find that supply (a GPIO or a PMIC
  rail; the vendor's tree names none).
- [x] On `u-2c9ef08c` under andr36oid's Android (release 2026-12-15, 5.10 BSP kernel) with radios off at boot (2026-12-18, the maintainer): the
  USB headphones were **never detected**. Pockette, which gets them by chance or after its port restarts, does better; nothing of andr36oid's
  port setup is worth copying for this board.
- [ ] [S] On `u-2c9ef08c` under stock ArkOS: Wi-Fi toggled off, plug in USB headphones and a keyboard (do they work?); then toggle it on with them plugged in.
- [x] **The Wi-Fi unit's own stock card read** (2026-12-14, `docs/USB-PORT-CHECK.md`, "What the unit's own stock card does"): its Wi-Fi Toggle
  v3.4 unloads and blacklists the radio's driver, removes the radio's USB device, sets usbcore `old_scheme_first` and **unbinds and binds the
  USB controller again**; its tree keeps the PHY's OTG port disabled and has the RK817 OTG switch on from boot. It never cuts the radio's power.
- [x] **The stock card's step in the USB port check** (2026-12-14, `docs/USB-PORT-CHECK.md`): when the device still has not come after the OTG
  step, it offers `old_scheme_first` on and `ff300000.usb` unbound and bound on `dwc2`, then watches and asks for a replug; step by step only.
  `tests/test_usb_port_check.sh` case 12 (a fake kernel), passes in sh, dash and bash; **not run on a unit**.
- [x] On `u-2c9ef08c` (2026-12-14, third run, the card with the stock card's step): the headphones went in before the check started, the kernel
  gave up on the port (`error -71`, `unable to enumerate USB device`), and with the port emptied the radio did not come back, so the check
  said "no radio" again and never reached the controller restart. Headphones silent.
- [x] The USB port check fixed for that (2026-12-15, `docs/USB-PORT-CHECK.md`): with no radio even with the port empty, it offers a controller
  restart (no old scheme) and looks again before deciding; the flow then goes on. `tests/test_usb_port_check.sh` cases 13 and 14 (a fake
  kernel); **not run on a unit**.
- [x] **On `u-2c9ef08c` (2026-12-15, the maintainer, `usb-port-check-1.txt`): the USB-C port works on the Wi-Fi unit.** Port empty at the start
  (radio at `1-1`); plugging the headset in took the radio off the bus at once, the headset did not come (`-71`); the OTG switch on (`0xb4` 0x06) and
  a replug: still nothing; then usbcore's `old_scheme_first` = 1 and `dwc2` unbound and bound: the headset (`3302:3bc2` "USB-C Digital Audio") came
  on the second try (one `-71` first) and **played in NTT-Files and Hydrolik**. Which of the two (the OTG switch, the old scheme) the restart
  needs is not known yet. Run once (the "twice" with the switch off is left to the item below).
- [x] **The USB-C port on boards with the radio, without the check** (2026-12-15, `docs/USB-PORT-CHECK.md`): 3 s after the radio leaves the bus
  with nothing in its place, `pockette-hotplug` toasts "Starting the USB-C device: the USB port restarts" and runs `usbc.sh`'s restart once (OTG
  switch on, `old_scheme_first`, `dwc2` unbound and bound); again only after the radio is back. `tests/test_menu_sound.sh`. Not run on a unit.
- [x] On `u-2c9ef08c` (2026-12-15, the next-6 card, the maintainer): the automatic restart ran (toasts "Wi-Fi radio off" then "Starting the
  USB-C device") but **the headset did not come up and sound stayed on the speaker**; unplugged, no "Wi-Fi radio back" (the kernel had given up on
  the port, so nothing was seen until a controller restart); the USB port check then brought the radio back, but its own steps did not bring
  the headset either (`device not accepting address`, `-71` on every try, the OTG switch already on). So the first success was not repeatable:
  the port works only sometimes once the radio has left. Kept reports: `usb-port-check-1.txt` of both cards.
- [x] **A test tree for the USB-C port, host only** (2026-12-15, `board/r36s/usbhost-in-tree.awk`, `tests/test_usbhost_tree.sh`): the build also
  writes `rk3326-r36s-dos-usbhost.dtb`, the controller's `dr_mode` set to host, which in 6.12's PHY driver skips the OTG port's charger detection
  and OTG state machine (no bvalid or ID interrupts) but keeps the PHY powering the port. Safer than switching the PHY's port off, which could
  leave the controller with no PHY. The card carries it as `rk3326-r36s-treeos-usbhost.dtb`; `reflash.sh --usbhost`. Checked against the built
  tree (compiles). Not run on a unit.
- [x] On `u-2c9ef08c` with the `-usbhost` tree (2026-12-15, the maintainer): the toasts follow every plug and unplug, but the sound always stayed
  on the speaker; with the normal tree "Wi-Fi radio back" came after unplugging (the quiet restarts work). No report was taken, so whether the
  headset came up at all under the host-only tree is not known.
- [x] On `u-2c9ef08c` with the `-usbhost` tree (2026-12-15, the maintainer, `device-report-1.txt`, `usb-port-check-1.txt`): **the headset came
  up and played.** The automatic restart, then quiet retries at 106 s and 127 s: after the second the headset came up (128.8 s; the report taken
  earlier, with the bus empty, said "usb audio: none"). In the port check, unplugged, the radio came back at once; plugged in again, the headset
  came up at once ("no switching needed") and sound moved to it. With `dr_mode = "otg"` it had come up once in several tries. One session.
- [x] **The USB-C port as a host only, by default** (2026-12-15, kernel patch 0019; the `-usbhost` test tree is gone): Pockette never uses the
  port as a USB device. Applied after 0017 and compiled. Not built into an image yet.
- [x] On `u-2c9ef08c` with 0019 (2026-12-15, the next-8 card, the maintainer, `device-report-1.txt`): plugged three times, the radio left and
  the automatic restart ran each time; the headset came once (on a 20 s retry, 27 s after the restart) and never in about 50 and 70 s the other
  two times; the radio came back after each unplug. In the port check it came at once: the log shows the kernel's first try fail (`-71`) and its
  next succeed, half a second later. **So each try is a gamble on this board** (the radio stays powered on the same data lines; its supply is the
  3.3 V rail, not LDO9), and the kernel gives up after a few until the port restarts.
- [x] More tries (2026-12-15): while nothing is on the bus, `pockette-hotplug` restarts the port every 4 s (was 20 s), for 3 minutes (was 5 at
  20 s). Not run on a unit.
- [x] After a USB-C device that never came is unplugged, the radio stayed off the bus (2026-12-15): `pockette-hotplug` now restarts the controller
  again, quietly, every 20 s while nothing at all is on the bus, for 5 minutes at most; the radio or the device then brings its own toast. Each
  restart's lines go to the device report (`usbc`). Not run on a unit.
- [ ] [M] Radio off unless Wi-Fi is wanted: find a software switch for its supply, if there is one. LDO9 is not it (off while the radio ran), and TreeOS's board notes give the radio the 3.3 V DCDC rail through a 0-ohm resistor (read, untested by us), which software cannot switch: then only removing that resistor or the radio frees the port for good. Saves the idle draw too.
- [ ] [M] Userland layer: Debian 13 on the mainline kernel (an optional layer for ports that need it; Buildroot is the base, decided 2026-12-06).
- [x] Benchmark harness (2026-12-13, `docs/BENCHMARK.md`, `pockette-bench`, Developer > Benchmark): the full report, the Memory check and the
  Runtime check in one `bench-N.txt`. Fake-part tests.
- [x] On the unit: Benchmark charger out (2026-12-17, `u-2c9ef08c`, `bench-1.txt`): every runtime passed, the memory check passed; figures in the
  README's Performance section.
- [ ] [XL] Panels beyond Panel 4: a panel table for the carousel, a board-name question, a boot-time picker, one owner per revision; each panel untested until an owner confirms it.
- [ ] [XL] Ports re-tested on the new image; anything linking `librga.so.2` fixed or replaced (the runtimes: section 5c).
- [ ] [XL] The tuning programme from the benchmarks (display load in the DOS runtime, CPU, GPU, memory, storage, power); ongoing.
- [x] README Performance section written with every row as used, not used or to try (2026-12-06; all untested).
- [ ] [M] README Performance section: replace each *not measured* with the figures that decided it (needs the benchmark harness and the unit). Not required for a pre-release (the maintainer, 2026-12-31).

## 5a. Taken over from r3i6nos, which is retiring (asked 2026-12-16)

- [x] **Command-line tool packages** (`docs/APPS.md`): `pockette-apps` links a tool's commands onto `PATH` (`tests/test_apps.sh`). Not run on a unit.
- [x] **The port template** (`ports/_template/`, `tools/build-port.sh`, `tests/test_build_port.sh`). The offline checks pass; no port was built with it here.

- [ ] [M] **Stream tools** (`docs/STREAM-TOOLS.md`): ported to tool packages for Python 3.14, locks re-pinned; all three
      built 2026-12-16 and install with `pockette-apps` on a computer; each gives its version under Python 3.14 in Docker
      (arm64, Debian 12; not the image's Python). The graphics image with TLS is built (406.1 MB, the budget raised to 410 MB).
      Left: a test that installs and runs each in the image, then a unit run.

- [x] **Network updates for apps and tools** (`docs/PACKAGES-OTA.md`): `pockette-pkg`, the signed catalog, Settings > Packages
      (`tests/test_pkg.py`). Not run on a unit.
- [ ] [S] Publish the first catalog (`tools/publish-packages.sh`, the release key), once the stream tools are built.
- [ ] [S] Try Packages on a unit with a USB Ethernet adapter (needs a card image of the 2026-12-16 19:56 graphics image, or a newer one).
- [ ] [L] System updates with rollback (r3i6nos had them): the image is one read-only filesystem, so this needs a design first.

**Files without taking the card out** (the maintainer, 2026-12-24, to spare the card slots)

- [x] **File transfer** (2026-12-24, `docs/FILE-TRANSFER.md`): the cards' files in any browser over a USB Ethernet adapter, behind a PIN, while its
  screen is open. Tests on a computer, the page used in Chrome on a Mac. No image built with it; not run on a unit.
- [ ] [S] On the unit: File transfer over the USB Ethernet adapter from a Mac, a Windows PC and a phone: a 1 GB file (time, heat), a folder of many small
  files, the cable pulled half way, the data card taken out, B while files move; does the done tone come once.
- [ ] [S] `tools/keep-reports.sh` over the network (the SSH switch): a unit's reports without its card. After it, a report no longer needs a card out.
- [ ] [M] A QR code of the address on File transfer's screen, for phones, and a name (`pockette.local`) beside the address.
- [ ] [L] **One cable to a computer:** the same page over the USB-C port. In this order: the port's 5 V (`vcc_host`, GPIO0_B7, always on in our tree)
  made switchable and **off first**, since a computer brings its own; the port made a device by hand (it cannot sense a computer); on radio boards
  the radio told to let go of the data lines (section A); a network link the computer knows (CDC-NCM; Windows 10 has no driver); addresses. A USB-A to
  USB-C cable only. Not possible on boards with a USB hub inside. No headset or adapter in the port meanwhile. Waits on the radio item's unit run.
- The biggest saver of card swaps is *System updates with rollback* (above): an image without a reflash.

- [x] **Screen mirror** (`docs/SCREEN-MIRROR.md`): `pockette-mirror`, the viewer page, Settings > Screen mirror (`tests/test_mirror.py`).
- [ ] [S] Try the mirror on a unit with a theme app and a USB Ethernet adapter.
- [ ] [S] Screen mirror and Packages are only in the text menu (seen 2026-12-24): give them a place in the graphical one.
- [ ] [M] Mirror Pockette's own menu too (it draws on the console, not through the theme).

- [ ] [S] **The LÖVE theme from the UI kit** in place of `tools/sync-r3i6nos-theme.sh`: the kit has every Lua file of r3i6nos's theme, and newer (compared 2026-12-28: five of our six are the same;
  the kit's `r3i6nos_ansiapps.lua` is newer and adds the true colour themes, with a file of their own, `r3i6nos_themes.lua`). One of the last ties to r3i6nos.
- [x] **An added app's printed name** (asked by NTT-Piano, 2026-12-25; done 2027-01-01, `names.sh`, `docs/APPS.md`): a package says it in `usr/share/pockette/name`; without it the NTT rule (NTT-Piano). Folder and data unchanged. Not run on a unit.

- [x] **IO Checker** (`apps/io-checker/`, `docs/IO-CHECKER.md`): ported, both versions' tests pass on a computer.
- [ ] [S] Build it (`apps/io-checker/build-deb.sh --clean-room`, Docker) and try it on a unit.

## 5c. Runtimes (`docs/RUNTIMES.md`)

- [x] Only LÖVE 11.5, 12.0 and DOS in the image (the maintainer, 2026-12-17, replacing parity of 2026-12-08): Solarus, AGS, Godot, Ren'Py and
  Pyxel are `r36s-runtime-*.deb` packages made by the build (`split-runtimes.sh`, `tests/test_split_runtimes.sh`). Not run on a unit.
- [ ] [S] On the unit: install each runtime package from a card; its benchmark and a game run.
- [ ] [S] Offer the runtime packages in the network catalog (`docs/PACKAGES-OTA.md`) and attach them to releases, with their source.
- [x] **Every runtime r3i6nos ships is in the graphics image** (2026-12-08): LÖVE 11.5 and 12.0, Solarus 1.6.5, SDL 3.4.20 and LuaJIT built from
  source (our packages; Buildroot's LuaJIT refuses an arm64 build machine); the AGS 3.6 engine, the Godot 3.6 player (FRT), Ren'Py 8.3.4 and
  Pyxel 2.2.8's wheel (on Buildroot's Python 3.14) from the PortMaster files and hashes r3i6nos pins; DOS as before. r3i6nos's LÖVE theme at
  `/opt/loveos/theme` (`tools/sync-r3i6nos-theme.sh`). The `dos` budget raised from 340 to 480 MB (`docs/PACKAGES.md`); built at 453.1 MB. In the built root every runtime's libraries resolve and
  each engine starts and says its version; Ren'Py compiles the benchmark game (`tests/test_runtimes_image.sh`). **Never run on a unit.**
- [x] **Games, the launcher and the way out** (2026-12-08): `pockette-games` (r3i6nos's folders and rules), `pockette-run-game` (SDL on KMS,
  the GPU switch, saves on the card, `runtime-<type>.log`), a command per runtime, `pockette-quit` (Select+Start held 2 s, the third-party
  exit of r3i6nos's mapping), the pad's SDL mapping worked out from the mainline pad's own key list (r3i6nos's roles). The menu's **Games**
  follows r3i6nos's list rule. `tests/test_runtimes.sh` (28 checks, dash and bash) and the menu test.
- [x] **The menu nested and chosen by name** (2026-12-08, `docs/MENU.md`): Games, Sound, Checks and reports, Graphics, Restart, Power off.
- [x] **Benchmark games and the Runtime check** (2026-12-08): `Pockette_Bench` for every runtime but AGS (CC0; LÖVE, Pyxel, Ren'Py, Solarus
  and Godot scripts, a NASM DOS program), with r3i6nos's `Hello_*` samples and DOS `Pad_Test`, built into the image. Each writes a
  "pockette runtime bench 1" log (frames a second and frame-time percentiles per load, first frame, memory, CPU, renderer, OS, model);
  the launcher appends battery draw, clocks and heat; *Runtime check* runs them all. **Ran on real engines in Docker** (LÖVE 11.4, Pyxel,
  Ren'Py, Godot, DOSBox 0.74; `tests/test_runtime_games.sh`); Solarus skipped there (PortMaster's old LuaJIT), LÖVE 12 not run (no SDL3).
- [x] **The default sound device fixed** (2026-12-08): the unit's first Runtime check (`runtime-check-1.txt`, 0.0.8) had every runtime abort on
  its first sound in alsa-lib (`snd_interval_empty`), on Panfrost and on Arm's driver alike. The cause: in stereo mode (the unit's setting) the
  default device was a plug in a plug in a plug, which alsa-lib 1.2.15.3 cannot open. Now one plug over `hw:0` in both modes.
  `tests/test_alsa_default.sh` reproduces the old abort against a stand-in for the card and passes the new file (aplay and SDL2, every mode).
  The Docker runtime test had missed it (SDL's dummy sound driver). **Not yet heard on a unit.**
- [x] **The Runtime check on both GPU drivers** (2026-12-08, `docs/RUNTIMES.md`): Panfrost, then Arm's driver when it is on the card and
  checked, then the old driver back; every phase a tab-separated row (fps, frame time p50 to max, late frames, watts, heat), Arm's driver
  against Panfrost side by side. Every bench log says which driver really drew (`gpu_used`, from the GPU device and GL library the game's
  processes hold; `MISMATCH` if not the loaded one), and Solarus's engine-logged renderer (its bench game could not read one). Tested against
  fakes (`tests/test_runtimes.sh`, dash and bash); **not run on a unit.**
- [x] **The unit's second Runtime check** (`runtime-check-2.txt`, 0.0.8 with the sound fix, Panfrost only, read 2026-12-08): six of seven
  runtimes ran their benchmark to the end with sound (`docs/RUNTIMES.md`, "On the unit"); DOS failed (below, fixed); AGS had no game yet.
- [x] **DOS's benchmark could not write its results** (found in that run): the built-in game's folder is read only, and the launcher did not
  copy it to `/tmp` because busybox's `test -w` says yes to root even on a read-only mount. `pk_writable` now makes a file to find out (the
  DOS copy, the saves folder, the unit's folder). Not yet run on a unit.
- [x] **The unit's third Runtime check** (`runtime-check-3.txt`, 0.0.9's code labelled 0.0.8, both drivers, read 2026-12-08; `docs/RUNTIMES.md`,
  "On the unit"): every runtime ran on both drivers and `gpu_used` matched the driver every time; DOS ran (the read-only fix works);
  Arm's driver is no faster on real programs and slower at the heaviest loads (LÖVE -18 to -21 %, Godot -14 to -17 % at 1000-3000 squares);
  AGS's auto-test passed 2245 of 2245 on software and OpenGL ES on Panfrost and on software under Arm's driver, about 6 minutes each.
- [x] **The unit's fourth Runtime check and third DOS check** (`runtime-check-4.txt`, `dos-check-3.txt`, 0.0.10's code labelled 0.0.9, read
  2026-12-08; `docs/RUNTIMES.md`): the performance governor changed nothing (DOS 0 of 9 loads, 69-96 %; games within a frame); AGS's GL
  test 2245/2245 under Arm's driver; Godot's first frame 1.94 s / 1.20 s; DOS 150 MB, 19 s CPU in 23 s. Figures in the README's Performance section.
- [x] **On the unit: the long checks' ping and progress bar** (the fourth Runtime check and third DOS check, 2026-12-08): the maintainer heard the ping
  and saw the bar.
- [x] **Long checks ping and show a bar** (2026-12-08, asked after a Runtime check was stopped as hung during AGS's 6-minute test;
  `docs/MENU.md`): every 4 s a soft ping (paused while a game holds the sound: no mixing in the image) and a progress bar from each check's
  progress file; AGS's test game on the dummy sound driver. `tests/test_heartbeat.sh`. Heard and seen on the unit (item below).
- [ ] [S] On the unit: the GPU clock stayed at 200 MHz in most games on both drivers (the fourth check: 400-480 MHz only in AGS GL and Solarus on
  Panfrost). Run Godot and LÖVE at 3000 squares with and without `pockette/gpu-performance` (built 2026-12-11, `docs/CLOCK.md`).
- [x] **The CPU's top clock, image side** (2026-12-08, `docs/CLOCK.md`): kernel patch 0007 adds 1416 and 1512 MHz at 1.35 V as boost entries (the
  stock kernel's own voltage for them on its slowest chips, `vdd_arm`'s maximum; ROCKNIX adds 1416 the same way), off until asked; `clock.sh`
  (`pk_clock_set`/`pk_clock_restore`: boost only above the plain table, the cap, everything put back); `pockette/game-mhz.txt` on BOOT is the
  clock games and the DOS check run at; the menu's *Clock check* (`pockette-dos-check --mhz tops`) runs the DOS check at each clock, cooling between,
  with kept loads, lowest clock, peak heat and draw side by side; the report's `cpu clocks` line. `tests/test_clock.sh` (13), `test_dos_check.sh`
  (28), `test_runtimes.sh` and `test_menu_sound.sh` (dash and bash; not BusyBox ash). The build now cleans the kernel when a patch changes (it had
  skipped new patches). **Built 2026-12-08** (graphics image; the dtb has 1416 and 1512 at 1.35 V, `turbo-mode`). On the unit: item below.
- [x] **On the unit: the first Clock check** (`dos-check-4/`, 2026-12-08, `docs/CLOCK.md`): the kernel offers 1416 and 1512; at 1416 MHz **5 of 9**
  loads kept up against 1 of 9 at 1296 (every single UltraSound and FM load 99-100 %). **The unit froze after the 1416 run** (bar at 2 of 3: the
  cool-down or the switch to 1512); heat, draw and the kernel log were lost with it.
- [x] **The DOS check leaves a trace of a freeze** (2026-12-08): each step (clock set, run ended, every 5 s of cooling, done) goes to
  `dos-check-N/steps.txt` on BOOT, flushed, with the time, clock and heat; the kernel log's last 40 lines in `kernel-tail.txt`; each run's samples and the
  results so far beside them. `tests/test_dos_check.sh` (30 checks).
- [x] **On the unit: the second Clock check** (`dos-check-4/`, 2026-12-08, `docs/CLOCK.md`): **switching to 1512 MHz froze the unit at once**
  (`steps.txt` ends at `setting 1512 MHz`, 50 C, near idle; nothing in the kernel log), as in the first; 1416 MHz again **5 of 9** loads (0 of 9 at
  1296), 2.22 W against 2.13, 67 C peak from a 48 C start, no throttling.
- [x] **1512 MHz taken out of patch 0007** (2026-12-08), put back at 1.40 V as an opt-in, and out again after it froze at 1.40 V too (next items).
- [ ] [S] On the unit: the device report's `cpu clocks` lists `1416000` alone; then the Runtime check with `game-mhz.txt` at 1416 (the games and
  20 minutes of heat), and a DOS game for 30 minutes at 1416. (2026-12-17: the report shows `1416000` alone and every runtime ran at 1416, peak
  85 C over about 20 s each; the 20 and 30 minute runs are left.)
- [x] **Default game clock 1416** (decided by the maintainer, 2026-12-09; `docs/CLOCK.md`, README Performance row): no `game-mhz.txt` means 1416 where the kernel offers it; the menu writes `keep` for 1296. `tests/test_clock.sh` covers it.
- [x] The DOS check's per-thread CPU (2026-12-09): the sampler falls back to reading `/proc/*/comm` for a name starting `dosbox` when `pgrep -x` finds nothing. Whether that
  fixes it is for the next DOS check on a unit (the real process name is still unknown: the report should name it if it fails again).
- [x] **The DOS check's CPU and memory figures were wrong, fixed** (2026-12-10): the sampler read system time without user time, and never found
  peak memory (a tab after `VmHWM:`). `tests/test_dos_check.sh` now feeds it a `/proc` as the kernel writes it. No published figure used them.
- [x] **The DOS IO Check runs DOSBox Staging and mididos side by side** (2026-12-10, `docs/DOS-RUNTIME.md`, "Two engines"): mididos (DOSBox Pure,
  its own repository) as a second engine, given the same emulated machine; `pockette-dos-check --engine`, cooling between; package
  `mididos-pockette`, in the image with `image/build.sh --mididos DIR`. Tests pass with fakes; both real engines ran through the check in a
  Debian container (9 of 9 loads each: a Mac's CPU, no guide to the unit); the package cross-builds. **No image built with it, nothing on a unit.**
- [x] On the unit (`dos-check-9`, 2026-12-12, mididos at its 2026-12-11 commit): **DOSBox Staging kept up 5 of 9 loads, mididos 9 of 9**; the maintainer
  heard stutter in the first half (Staging) and a completely clean second half (mididos), whose 923 underruns (the real count now) were not
  audible. mididos used 2.54 W against 2.34, 77 C against 68, 112 % of a core against 93 %.
- [x] **mididos built from a pinned commit** (2026-12-12): the host is downloaded at a pinned commit (`f5dde1c`, since moved to `16e0f6f`) and checked by hash, as DOSBox Pure is; both
  sources are in `legal-info.tgz`; `--mididos DIR` stays for work in progress and the release script
  refuses such a build. Its `LICENCES.txt` is in the image's licences folder. Not run on a unit.
- [x] mididos `16e0f6f` (its cell screen), pinned 2026-12-12: in the graphics image, host tests and `tests/test_runtimes_image.sh` passed, and on the
  unit (2026-12-13, with the trimmed kernel) DOS IO Check kept 9 of 9 loads and LAUNCHER and the prompt ran. No DOS program uses the cell screen
  until ansiapps' DOS kit calls it.
- [x] **mididos 0.3.0 with its built-in General MIDI synthesizer** (2026-12-14, asked by mididos on the maintainer's decisions there,
  `docs/DOS-RUNTIME.md`): pinned at `564608c` (tag v0.3.0), built with `SYNTH=1` (Buildroot's Rust 1.88, offline); Fluid (R3) GM
  (`FluidR3_GM.sf2`, 148,398,306 bytes, MIT) from Debian's source package at mididos's pinned hash, in `/usr/share/mididos/`, its licence in the
  licences folder and `NOTICE`; the graphics image's budget raised to 400 MB (built 397.1 MB). `tests/test_runtimes_image.sh` checks the synth
  and the bank's hash. Not run on a unit.
- [x] **`legal-info.tgz` for the graphics image** (2026-12-12): `image/build.sh --config dos --legal` makes it from the target sources (about 835 MB) with
  Pyxel's Rust crates added, and leaves Buildroot's tarball beside it; `image/release.sh` requires both, and the stage 2 archive with a card image.
- [x] **The `legal-info` manifest read** (2026-12-12): every target package has a licence and saved source; nothing proprietary in it; Ren'Py's own source
  archives fetched. One gap, below.
- [x] **Source for the Python packages inside Ren'Py** (2026-12-12): the 13 that renpy-build installs with pip and the image ships are in
  `tools/fetch-renpy-source.sh`, pinned by SHA-256 (`certifi` 2026.11.20, read from the built files). A rebuilt Ren'Py may take a newer `certifi`: check then.
- [ ] [S] A further DOS program of the maintainer's on the unit, from `DOS/<name>/` on the games card with its own `r3i6nos-pad.txt` (no image change
  needed: the folder rules are the Games list's). Blocked: that program's keymap, then a unit session.
- [x] **1512 MHz at 1.40 V, opt-in, image side** (decided by the maintainer 2026-12-08: test it, and if it works a user opt-in with the warnings):
  patch 0007 has 1512 at 1.40 V with `vdd_arm`'s ceiling at 1.40 V (Arch R allows 1.45); `clock.sh` refuses clocks above 1416 without
  `pockette/cpu-overvolt.txt`; *Settings > CPU speed for games* (1296, 1416, 1512) writes the game clock and, for 1512, the opt-in after a warning
  screen and a second yes; a lower speed removes it. `tests/test_clock.sh` (18), `test_dos_check.sh` (32). Built (test image without the DDR clock).
- [x] **The Clock check tests only what has not passed yet** (asked by the maintainer 2026-12-08, `docs/CLOCK.md`): `--mhz untested` skips every
  (driver, CPU clock, DDR clock) combination an earlier run in the unit's folder finished; each run now records its DDR clock; `--plan` for the
  menu, which says when nothing is left. `tests/test_dos_check.sh` (39).
- [x] **On the unit: 1512 MHz at 1.40 V** (2026-12-08, the opt-in written 13:44, `dos-check-4/steps.txt`): **froze at the moment of the switch**, as at
  1.35 V; 1416 passed a third time (2.23 W, 68 C peak, no throttling). 1512 taken out of patch 0007 again; the opt-in machinery stays, unused.
  The check's folder was reused after the freeze (numbered by the file alone): fixed.
- [x] **The memory clock, image side** (2026-12-08, `docs/MEMORY-CLOCK.md`): Arch R's PX30 DMC driver (its 050, 051, 054, 067 as our 0009-0012,
  unchanged, GPL-2.0, pinned in `NOTICE`) on 6.12.121 with no fuzz; 0008 our R36S tree's memory controller (528 MHz at 1.1 V, the vendor DDR settings,
  the GPU's low entries at 1.1 V); 0013 the PX30S refusal without the vendor cpuinfo driver. `ARM_PX30_DMC_DEVFREQ=y`; compiles with `W=1`, the dtb
  builds. memtester in the graphics image; *Memory check* (`pockette-mem-check`: the DDR clock, a copy speed, memtester 128 MB) and the report's
  `ddr clock` line. `tests/test_mem_check.sh` (9, dash and bash). **Not built into an image yet** (after the 1512 test image), **not run on a unit.**
- [x] **On the unit: the memory clock** (2026-12-09, boot 8 and before): TreeOS's loader's BL31 answers (`BL31 DDR interface 0x106`), the DDR goes
  from 332 to **528 MHz**, Device report `ddr clock: 528 MHz`, *Memory check* PASS (the maintainer; its file was not on BOOT). The dark boot that
  day was not the memory clock (below, the second slot): with it off the kernel still stopped, with it on and the second slot off it booted.
- [ ] [S] On the unit: `pockette-dos-check --mhz tops` against `dos-check-4` and the Runtime check at 528 MHz; idle power against 1.26 W (the report said 2.60 W
  with a USB hub, keyboard and stick in: measure with the adapter out).
- [x] A way to turn the DDR clock off without reflashing (2026-12-09): the build writes a second dtb with `dmc` set to `fail` (`rk3326-r36s-dos-nodmc.dtb`),
  `reflash.sh --no-dmc` puts it on BOOT (`docs/MEMORY-CLOCK.md`). Untested: the dtc step in the build and the unit (the hand edit worked on the unit, 2026-12-09).
- [ ] [S] 666 MHz (Arch R's cap, `px30_dmc.max_mhz=666`): only after 528 passes memtester and the long runs on the unit.
- [ ] [S] 1512 MHz again, with vdd_logic raised: stock ArkOS runs 1512 at 1.35 V but also lifts vdd_logic to 1.00 V whenever the CPU's PLL is
  at 1512 (its `bus-apll` node; its floor is 1.00 V), which mainline never does (ours: 0.95 V, nothing raises it). Both our 1512 tries froze at
  the switch. Test: vdd_logic's minimum 1.00 V in the dtb, then the 1512 opt-in at 1.35 V; idle power against the 0.95 V figure.
- [x] **A data partition for the unit's own state, image side** (2026-12-08, `docs/DATA-PARTITION.md`): `S04data` makes it at the first boot in the boot
  card's largest free region only (table saved to BOOT first; `sfdisk --append`, `partx`, `mkfs.ext4`; up to 2 GB, none under 256 MB; nothing if a
  fourth partition that is not ours exists; finishes a partition made but not formatted), checks and mounts it at `/data` on every boot;
  `pockette/no-data-partition` on BOOT stops it. Mesa's shader cache on it; `rcK` saves each boot's kernel log there (last ten) and unmounts it.
  util-linux (basic set, partx) and e2fsprogs in the graphics image. `tests/test_data_partition.sh` (14, real sfdisk on MBR and GPT images, in the
  build container), `test_runtimes.sh` (the cache). **Built 2026-12-08** (graphics image 474 MB of its 480 MB budget: the budget is close; kept in
  `build-out/test-data/`). **Not run on a unit.**
- [x] **On the unit: the data partition** (2026-12-09): made on the first boot (2 GB, `/dev/mmcblk0p4`, 8 s, the log on BOOT; on TreeOS's kernel,
  since ours had not booted), found and checked clean on every boot since, `S04data` 0.4 s, 117 files after a few games (Mesa's cache). macOS's
  `diskutil list` showed the new partition as free space until the card was put in again; `fdisk -d` showed it.
- [ ] [S] On the unit: a restart leaves `/data/log/dmesg-*.txt` (a restart comes back since 0017, below).
- [x] **Restart hung on a black screen with the power LED on** (2026-12-09, 2026-12-13 on a second unit): fixed by kernel patch 0017 (below), seen on the unit
  2026-12-15. `pockette/restart-by-alarm` (`docs/MENU.md`) is only a fallback now.
- [x] Restart through the RK817 (2026-12-15, kernel patch 0017): neither our tree nor mainline's `rk3326-odroid-go.dtsi` (6.12) marks the RK817
  `system-power-controller`, so 6.12's rk8xx driver registered no restart or power-off handler and a restart went through PSCI, which resets only
  the SoC (Andre Renaud's finding, github.com/AndreRenaud/linux-r36s `b8b0aba`: the card's supplies stay as Linux left them and the boot ROM
  cannot read it). 0017 adds it: a restart now sets the RK817's DEV_RST, a power-off its DEV_OFF. Applied on 0001-0016 and the tree compiled
  (the property is on `pmic@20`); no image built.
- [x] **A Restart item in the Power group** (2026-12-15, both menus): the menu had none (its restarts after a change are a power-off, since warm
  restarts hung before 0017), so 0017 could not be tried on 2026-12-15. `reboot` after a confirm; it says to hold the power key if the screen stays
  dark. `tests/test_menu_ui.lua`, `test_menu_sound.sh` (their steps now find groups by name where they can). Not run on a unit.
- [x] On the unit with 0017 (2026-12-15, `u-2c9ef08c`, the maintainer): **Restart from the menu comes back** (the kept console ends in "reboot:
  Restarting system", and the unit started again by itself).
- [ ] [S] On the unit with 0017: power off still stays off (LED off), with the charger out and in; `restart-by-alarm` still wakes it; then the
  menu's own restarts (after a change) can use `reboot` instead of a power-off.
- [x] **The kept log was empty after 1.4 s** (found 2026-12-31 in the four `pstore-N/` of `u-2c9ef08c`): `dmesg -n 1` in `S01base`, there since 2026-12-14 to keep messages off the screen, kept
  them out of the kept log too, so a freeze left nothing. They now go to console 12 (`setlogcons`). `tests/test_standby.sh`. In next-26; not run on a unit.
- [x] The start of 2026-12-30 that ended with no shutdown (`u-2c9ef08c`, 06:55, in the fourth LAUNCHER of the MIDIDOS Test) was the reset button, pressed by accident (the maintainer, 2026-12-31): no freeze.
- [ ] [M] **The cards stay marked "not properly unmounted"** (`u-2c9ef08c`): BOOT in all 12 kernel logs kept since the start that ended abruptly on 2026-12-19, though every start but one
  since then shut down cleanly; since 2026-12-30 EASYROMS and the data card too. Linux never takes the mark off a card that was mounted with it; only a check does, and nothing on the unit checks one. Harmless in itself, but real damage would go unseen.
  Check BOOT at the start when it is marked (`fsck.fat`, dosfstools: a new package), and offer it for the big cards (`fsck.exfat` is in the image) from *Data card status*.
- [ ] [S] On the unit: `echo c > /proc/sysrq-trigger` over SSH (or the next freeze, then a reset) leaves a new `pstore-N/` in the unit's
  folder. `pstore-1/` is there from 2026-12-15, `u-2c9ef08c`: the log of a menu restart, not a crash, so the memory does survive a warm restart.
- [x] DOSBox pinned to cores 1-3, interrupts on core 0, as an opt-in (2026-12-11: `pockette/dos-pin-cores` on BOOT; `docs/DOS-RUNTIME.md`).
- [x] A setting in the menu for the game clock: *Settings > CPU speed for games* (2026-12-08, default 1416 since 2026-12-09). The menu itself stays on the
  standard clock.
- [x] **Commander** (2026-12-09, `docs/COMMANDER.md`): r3i6nos's file manager built from r3i6nos's source at a pinned commit (never copied), with
  (Pockette's pad patch dropped 2026-12-09, when the pad took the stock codes); what it runs: nttplay and nttview as r3i6nos's
  binaries put in at build time (`image/build.sh --ntt`), r3i6nos's ffmpeg-min cross-built, bsdtar; its data on the data card. The menu's
  *Commander*. Budget raised to 510 MB. **Built 2026-12-09** (graphics image 478.7 MB; in the built root Commander's Info reads a MIDI file, nttplay
  reads it, ffmpeg has its h264 decoder and libx264, bsdtar runs; its `--selftest` needs SDL's dummy driver, not in the image). **Not run on a unit.**
- [x] **On the unit: Commander** (2026-12-09): starts, finds nttplay, ffmpeg and bsdtar (`commander.log`), opens the test corpus's files without
  errors, its device report runs (the maintainer). The corpus: `tools/make-commander-corpus.sh` makes 23 original files (pictures, ANSI art, MIDI,
  a ProTracker module, five sound formats, three videos, five archive formats, text); copied to `pockette/testcorpus` on the games card.
- [x] **Grow EASYROMS to fill the boot card** (asked 2026-12-10, `docs/BOOT-CARD.md`): Settings > Boot card; `pockette-bootcard`,
  `tests/test_bootcard.sh` (loop device, in Docker). **Not run on a unit.** Runs by itself on the first boot when EASYROMS is nearly empty.
- [ ] [S] On the unit, after the next graphics image: grow the 128 GB card's EASYROMS (copy off anything precious first), time it, restart,
  check the games, `/data`, and that a Mac still mounts EASYROMS. Blocked: the image, the maintainer.
- [x] **NTT-Files replaces Commander** (asked 2026-12-10, `docs/NTTFILES.md`): Commander's package is gone; NTT-Files goes in from its `.deb`
  (`image/build.sh --nttfiles DIR`), the menu's *NTT-Files* item, `pockette-run-nttfiles`. **Not run on a unit.**
- [x] Rebuild the graphics image with `--nttfiles` and run the in-image checks (2026-12-10: all pass; with the Play tab's video stutter fix).
- [ ] [S] On the unit: NTT-Files's pad with the stock codes (every button), each corpus file played or viewed to the end (MIDI, the module, the
  720p video's speed, whether the video stutter is gone). Blocked: the maintainer.
- [x] **PlayFont** (2026-12-10, `docs/PLAYFONT.md`): ansiapps' SoundFont and synth host (proprietary, sold) as the `PlayFont.deb` its own build makes,
  put in at build time with `image/build.sh --playfont DIR`, never in this repository; the menu's *PlayFont* item, `pockette-run-playfont` (data on the
  data card or the games card), `tests/test_playfont.sh`. The post-build unpack was checked against the real 0.3.5 package; **the image has not been
  rebuilt with it, and it has never run on our kernel.**
- [x] The graphics image rebuilt with `--playfont` (2026-12-11, v0.0.13: 262.0 MB, within budget). PlayFont's libraries resolve there; its `--selftest`
  cannot run (the image's SDL2 has no dummy video driver; PlayFont's own build runs it), which `tests/test_runtimes_image.sh` now says.
- [x] A release image carries PlayFont, as a binary only (decided by the maintainer 2026-12-12). So release images are built with `--playfont`.
- [x] **Shared items come from ansiapps' shared packages** (the maintainer, 2026-12-15; `CLAUDE.md`, `NOTICE`): nttplay from their own R36S build
  (`image/build.sh --nttplay DIR`, which wins over `--ntt`'s), nttplay 0.2.0 (faster start, the tracker mixer 19 to 42 % faster) in the next card.
- [x] nttview from the shared packages too (2026-12-16): their own R36S build (`image/build.sh --ntt` on their `c/nttview/build/r36s`); the 19:56
  graphics image's `nttview` is it, byte for byte. Not run on a unit.
- [x] NTT-Files 1.4 in the image, with the shared packages' nttplay `ff9f2ce` (MIDI through a SoundFont; asked by NTT-Files, 2026-12-16): built,
  409.3 of 410 MB, `tests/test_runtimes_image.sh` passes. Card image made (`pockette-next-13`); not run on a unit.
- [x] A playing app holds the CPU clock (`/run/pockette/cpu-hold/<pid>`, `docs/APPS.md`; asked by the shared packages for nttplay, 2026-12-16):
  `cpuhold.sh`, shared cleanly with the USB earphone hold; `tests/test_cpu_hold.sh`. Not run on a unit.
- [x] Images do not carry NTT-Piano (decided by the maintainer 2026-12-16): it is added from `pockette/install/` on a card.
- [x] **Hydrolik built into the image** (2026-12-15, `docs/HYDROLIK.md`; decided by the maintainer 2026-12-14): `image/build.sh --hydrolik DIR`
  unpacks `Hydrolik.deb`'s arm64 program and its notices (a missing one stops the build); the menus' *Hydrolik* item and `pockette-run-hydrolik`
  (`--data`, `R3I6NOS_APP_DATA`, `R3I6NOS_ROMS`, `R3I6NOS_DATA_CARD`, `hydrolik.log`, `pockette-quit`; a newer card copy wins); NOTICE, CLAUDE.md.
  `tests/test_hydrolik.sh`, the menu tests. No image built with it yet.
- [x] On the unit (2026-12-15, `u-2c9ef08c`, the maintainer): Hydrolik starts from the menu, its files on the data card, and played through USB
  headphones (after the USB port check); exit 0.
- [x] **The DOS item** (2026-12-09, `docs/DOS-RUNTIME.md`): a DOS prompt with the DOS IO Check's settings (the same launcher, governor, game clock,
  GPU driver and Select+Start), C: `DOS/DOSBOOT` and D: `DOS/DOSDATA` on the data card or the games card, `C:\AUTOEXEC.BAT` run, `EXIT` leaves.
  `tests/test_dos_check.sh` checks DOSBox's configuration. **Not run on a unit.**
- [x] **A USB keyboard reached no SDL program** (the DOS prompt on the unit, 2026-12-09: the kernel saw it, DOSBox did not): SDL2 built without
  libudev never looks for keyboards or mice on KMSDRM. Pockette's SDL2 patch (`board/r36s/patches/sdl2/0001`, zlib) scans `/dev/input` at start
  and follows it with inotify; no udev added. `inside-build.sh` cleans a package whose global patches changed. **Built 2026-12-09** (graphics image `875b17dd…`, kernel `42a76fd7…`, dtb `b8688da0…`); **not run on a unit.**
- [x] **On the unit: a USB keyboard types in the DOS prompt** (2026-12-09, the maintainer, after the SDL2 patch): the fix works.
- [x] **On the unit: the DOS prompt** (2026-12-09, the maintainer): the USB keyboard types when plugged in before and during the session, C: and D:
  are mounted, a program from Z: ran, `EXIT` leaves cleanly, Select+Start ends it.
- [ ] [S] The DOS prompt: a program from DOSBOOT on C: (Z: is DOSBox's own drive) and a file written to D:.
- [x] **Every DOS program has `D:`** (2026-12-11, asked by NTT-Tracker): `DOS/DOSDATA` from the Games list and LAUNCHER too, left to a CD game that
  mounts its own (`docs/DOS-RUNTIME.md`; `tests/test_dos_launcher.sh`). Not in a built image yet.
- [ ] [S] On the unit: a program started from the Games list, then from LAUNCHER, writes a file to D: that the DOS prompt shows.
- [x] **An on-screen keyboard for the DOS prompt** (2026-12-09, `docs/DOS-RUNTIME.md`, "The pad and the on-screen keyboard"): R3 toggles it, drawn over the picture; the
  pad needs no USB device. `r3_osk.h` logic passes `tests/test_dos_osk.sh`; both files compile with the image's cross compiler. **Not in an image yet (needs
  `image/build.sh --config dos`); not run in DOSBox or on a unit.**
- [x] **Menu and keymaps for DOS** (2026-12-09, `docs/DOS-RUNTIME.md`, "The menu and the keymaps"): L1 + R1 opens a menu with Keymap, Send F10, On-screen keyboard, Resume;
  the Keymap page remaps ten buttons for the running program, choosing keys with the on-screen keyboard, and keeps them in `DOS/DOSDATA/KEYMAPS/`, one file for each program, which
  names the program by the host path of its executable (`program = ...`, so 8-character names cannot collide), read when the program starts; the built-in map is r3i6nos's mapping. Tests pass, both compile; **not in an image, not run on a unit.**
- [ ] [S] On the unit: the menu and the Keymap page (L1 + R1; a button remapped for KEEN1 and for Doom stays after a restart and does not touch the prompt; X and Y reset; a
  read-only card says NOT SAVED; the program path DOSBox gives for a game started from the Games list, from a batch file and at the prompt; two programs with one name get two files).
- [ ] [S] On the unit: the on-screen keyboard (R3 opens and closes; D-pad and stick move, A types, X, Y, Start, Select, B; it shows over the prompt, a game and a
  mode change; L2 + a letter types a capital; the legibility of the 8x8 font at 640x480; Ctl/Alt/Sft for the next key only; C:\KEEN1 typed with the pad alone).
- [x] Sleep, image side (2026-12-11, `docs/MENU.md`): *Settings > Sleep*, the sound set up again on waking, the waking press not a power off.
- [x] A short press of the power key sleeps, held 2 s it powers off (decided by the maintainer 2026-12-12; `docs/MENU.md`, `tests/test_power.sh`).
- [x] On the unit (`sleep.txt`, 2026-12-12): **suspend to RAM works on our kernel**: `PM: suspend entry (deep)` and `PM: suspend exit`, 12 s of wall clock asleep,
  woken by the next power press. The power LED stays lit in sleep (the board's own behaviour). Not yet looked at: the pad and sound after waking,
  and the draw while asleep (the battery log has the `sleep` and `wake` lines for it).
- [x] The draw asleep (`u-2c9ef08c`, 2026-12-30): 97 to 93 % in 2 h 42 min, in the middle of LAUNCHER, nothing plugged in: about 1.5 % an hour, 50 mA, some 65 hours from full (whole percents, so
  1.1 to 1.8). It woke in the same program, and the radio was told again to let go of the port.
- [ ] [S] On the unit: held 2 s the power key powers off.
- [x] The fingerprint report reads the board-revision ADC (2026-12-09: SARADC channel 0 through iio, `fp board-revision adc`, not in the model hash; the tester sheet
  already asks for the PCB label); tested against a fake iio device in dash and bash.
- [ ] [S] On the unit: does `fp board-revision adc` show a value, and does it differ between a V21 and a V30 once a second board reports?
- [x] USB sound cards follow plug and unplug (2026-12-09): written for Pockette (`pockette-hotplug`'s `usb_watch`), after r3i6nos's behaviour, nothing of its code taken. See above.
- [x] The date and time, as r3i6nos does (decided by the maintainer 2026-12-12, `docs/CLOCK-AND-BATTERY.md`): asked once a card, a time zone, kept
  across restarts, the RK817's RTC set. `tests/test_clock_battery.sh`.
- [ ] [S] On the unit: set the date, power off for an hour, boot: does the Device report say the RTC kept it?
- [x] Battery history, as r3i6nos's (decided by the maintainer 2026-12-12, `docs/CLOCK-AND-BATTERY.md`): *Settings > Battery* with status, use by
  app (and asleep), history, clear. `tests/test_clock_battery.sh`.
- [x] Battery calibration (asked by the maintainer 2026-12-12, `docs/CLOCK-AND-BATTERY.md`): the discharge current is added up over each unbroken
  10 % fall to measure the real capacity off the charger; Status shows it beside the gauge's, the draw and the time left; *Capacity measurements* and
  *Gauge readings* pages; the gauge's attributes in the device report. `tests/test_battery_calibration.sh`.
- [ ] [S] On the unit: *Gauge readings* (2026-12-12: the maintainer says `current_now` or `current_avg` reads; the history showed voltage, `charge_full` 3380000 of
  4000000 design (84 % health), and no temperature or cycle count). The history now keeps the current as a 14th field. Then run off the charger through
  20 %: do measurements appear (they need 10 % unbroken on `Discharging`; the gauge also says `Not charging` now and then, which restarts one), and is
  the middle one near the gauge's 3380 mAh? If not, what is its sign and unit?
- [x] **The charger is seen, and "Charging" is said** (2026-12-24, kernel patch 0020): the detect pin GPIO0_B3 as `dc-charger`, and the battery says `Charging` when current goes in while it
  is online, so the menu, the low-battery warnings, the capacity measurement and every app are right at once. "DC power connected" shows as a message. **Not run on a unit.**
- [x] The "DC power connected" message on the unit (2026-12-24, the maintainer). The one-cell battery mark was too small to tell charging by.
- [x] **A battery one can read** (2026-12-24, the graphical menu's top bar): five cells and a tip; green while the charger is in, with a bolt and the empty part lit every other second while it
  charges; yellow under 20 %, red from 8 %. The text screens put a `+` after the percent. Not run on a unit.
- [x] **The volume beside it** (2026-12-24, asked by the maintainer): the speaker, five rising steps (20 % each, half lit in between) and the percent, moved next to the battery.
  next-22 stopped the graphical menu on the unit (the steps were not given as `T.cell`; the text menu came up in its place, as meant): fixed, and the menu's test now draws every screen through
  the theme's own drawing on a stand-in for LÖVE. Runs on the unit (next-23).
- [x] **The font's left eighth blocks were reversed** (U+2589 to U+258F, found 2026-12-24 while drawing the battery): fixed in ansiapps-mono-font, taken into the theme, the screen mirror's
  page and NTT-Files (the small level bars of its voices).
- [ ] [S] IO Checker's own copy of the UI kit still has the reversed blocks (its glyph page shows them); sync it, which also brings the kit's newer report and toasts, and the light magenta
  that reads on the page in Nord and Solarized Dark (the kit's, 2026-12-28), and build it.
- [ ] [S] **The installer's copies are older too** (compared 2026-12-28): its UI kit has the old light magenta in Nord and Solarized Dark, and its web font is from before the eighth
  blocks were turned round. Sync the kit, take the font from ansiapps-mono-font 0.4.0, run `tsc` and the kit check.
- [x] The menu comes up, and the volume and battery are easy to read, on the charger and off (next-23, 2026-12-24, the maintainer).
- [ ] [S] On the unit: the charger in with a game running, and at power on.
- [ ] [M] **The percent jumps at a start after 30 minutes or more off** (kept samples from two units: at such starts it moves by up to 29 points; within a run it moves smoothly). Mainline's gauge then drops its count and guesses from the battery's voltage, which reads high with the charger in. MustardOS's port also found the chip's off-time stale after
  a warm restart, which makes it guess again (read, not checked here). Compare the count with the guess at a start and keep the count when it is believable; clear the off-time once read.
- [x] **How fast a unit that is on charges:** 400 to 600 mA going in, 1 % each 3 to 5 minutes, by the gauge's own count. The maintainer saw a rise on the charger; that unit's
  history has 89 to 92 % in 9 minutes at 560 mA (2026-12-24), the usual rate.
- [ ] [S] **After it: 100 % only when full.** The gauge said 98 % at a start on the charger, and 100 % within the half hour, while about 1 Ah more (of its 3.2) went in over the next 8 hours
  (`u-2c9ef08c`, 2026-12-30, summed from the kept samples, rough). Full on the charger is over 4.1 V with under about 50 mA going in; ZyperOS's 500 mA would be hours too early here. No word to charge it
  switched off is needed: once full, nothing more goes in (above).
- [ ] [S] Say it when a card goes into TF2 while the unit is on: the slots share their supply, so the system card is reset and tuned again (ZyperOS saw it at 5 of 5 inserts under a
  read, recovered each time). Look for it in our own kernel logs first.
- [x] The low-battery dot (asked 2026-12-12): under 20 % a small red dot blinks slowly at the top left of every menu screen.
- [ ] [M] The low-battery dot inside programs that own the screen (games, DOS, NTT-Files, PlayFont), which the menu cannot draw over: each needs its own few lines
  (mididos and DOSBox have an on-screen layer; the LÖVE and SDL runtimes could take it from a shared overlay file), or a hardware cursor plane if one
  can be had alongside SDL's. Pick one, then do each runtime.
- [x] On the unit: what the fuel gauge reports (2026-12-17): capacity, status, `voltage_avg`, `current_avg`, `charge_now` and `charge_full`; no
  temperature, health or cycles; no `current_now`. About 1.8 W in the menu with a USB headset (its hold on), 2.7-3.1 W in the runtime check.
- [x] **The second card slot, the data card, parity with r3i6nos** (2026-12-09, `docs/DATA-CARD.md` with its parity table): kernel patch 0014 turns on
  the SDIO controller as TF2 (TreeOS's tree left it off: no card in TF2 was ever seen), `mmc1` so the boot card stays `mmcblk0`, `vcc_sd` kept on;
  `pockette-cards` mounts by role (partition 3 at `/roms`, the data card at `/roms2`, or `/roms` without a partition 3), a card put in while on
  is opened (r3i6nos asks for a restart) and one pulled out while open is an error toast; Settings > Data card (status, eject, format as exFAT or
  ext4, the boot card never a target); games listed from both cards (`D`), saves on the game's card; the device report lists both slots.
  `tests/test_cards.sh` (32 checks, sh, dash, bash). Built 2026-12-09 (the dtb has `mmc1` at ff380000). **Not run on a unit.**
- [x] **Second-slot parity, the rest** (2026-12-13, `docs/DATA-CARD.md`): app data moved or merged between cards (`pockette-appdata`, r3i6nos's
  engine), saved settings on the data card (`pockette-persist`), the report copied there; 0014 gives TF2 the fixed `vcc_3v3` and is enabled. Tests
  on a Mac, the dtb compiled; no image built, **nothing run on a unit**.
- [x] **The second slot works when made after boot** (2026-12-13, unit `u-2c9ef08c`, `docs/DATA-CARD.md`): enabled in the tree it stops the boot
  every way tried (supplies, no pins, no power domain, probe returning at once); made 30 s after boot by a debug kernel, a data card opened at
  `/roms2`. Kernel patch 0016 makes it when `S01base` asks.
- [x] On the unit (2026-12-15, `u-2c9ef08c`): the slot made from `S01base` comes up 1.5 s into the boot (`pockette: /mmc@ff380000 made after boot`),
  the data card (122 GB) opens at `/roms2` by itself, and NTT-Files and Hydrolik keep their files there (13 MB/s write, 18 MB/s read).
- [ ] [S] On the unit: a data card put in and taken out while on, Eject, Format on a spare card, moving NTT-Files's data, settings kept across a reflash.
- [x] TF2 enabled in the tree, Andre Renaud's way, as a test tree (2026-12-15, `docs/DATA-CARD.md`): the build writes `rk3326-r36s-dos-tf2.dtb`
  (the slot enabled, `no-mmc`, `no-sdio`, no `vqmmc-supply`, no late-make mark; github.com/AndreRenaud/linux-r36s `da47402`), the card carries it,
  `reflash.sh --tf2` writes it. `tests/test_tf2_tree.sh`; checked against the last built tree (compiles). No image built with it yet.
- [ ] [S] On a test card on the unit: the `-tf2` tree over the normal one: does it boot, is a card in TF2 `mmcblk1` at boot. If it boots, 0016's
  late make can go.
- [ ] [M] Why enabling the slot in the tree stops the boot (a serial console would show it; the R36S has pads inside). Only if wanted: the
  late make works.
- [ ] [M] UHS on TF2: stock and ROCKNIX run both slots on `vccio_sd` held at 1.8 V. Try it with the late make, both cards in, then speeds.
- [ ] [S] On the unit, once the slot boots: a card in TF2: is it `mmcblk1`, open at `/roms2` at boot or a few seconds later (the
  toast), its speed; put in and taken out while on (toasts); Eject; Format as exFAT on a spare card (time, does the kernel re-read the table).
- [x] Tidy at boot (2026-12-09, `S01base`, `nice 19`, untested on a unit): run `pockette-cards tidy` beside the menu at idle priority, as r3i6nos's `r3i6nos-tidy` does (the code and its test are in).
- [x] The data card's id and moving an app's data between cards (2026-12-13).
- [ ] [S] On the unit: move and merge NTT-Files's and PlayFont's data with B pressed once (time for 1 GB); settings back after a reflash.
- [x] Card speeds in the device report (2026-12-09, `pockette-report`; fake-root test only, no unit) (16 MB written and read on each card, as r3i6nos's report does).
- [ ] [S] Solarus exits 139 (a crash) after its benchmark has finished and written its file (`runtime-check-2.txt`; in the fourth check on
  Panfrost only, exit 0 under Arm's driver, so likely Mesa's teardown): find where (its log, a
  core or `strace` on the unit), likely on quitting.
- [x] Reports to the data card (asked 2026-12-17, `docs/UNITS.md`): `pk_unit_dir` is the data card's folder when one is open, BOOT's files are
  copied across, `tools/keep-reports.sh` takes a data card and the apps' reports on it. `tests/test_report_place.sh`. Not in an image yet.
- [ ] [S] On the unit: with the next image, a session's reports are all on the data card, and on BOOT when there is none.
- [ ] [S] The Runtime check counts a run as PASS when the engine exits 139 (Solarus, again 2026-12-17): say so in the summary.
- [x] (done by the cached copy and `pockette-renpy-prepare` above, which compile before the game starts so the in-game first-frame time no longer includes it; to see on the unit) Ren'Py's benchmark game ships its compiled scripts (`.rpyc`): the image is read only, so Ren'Py compiles them again on every start
  (29.7 s to the first frame in `runtime-check-2.txt`, `Read-only file system`) and the first-frame figure measures the compile.
- [x] Ren'Py 8.3.4 built from source **did not start on the unit** (`runtime-check-6`, 2026-12-12, both drivers: `kmsdrm not available`): renpy-build builds
  its static SDL2 without KMS/DRM. Fixed 2026-12-11 in `tools/renpy-build/run.sh` (SDL with KMS/DRM, the DRM and GBM headers in the build root, two DRM
  constants its old libdrm lacks); rebuilt, in the image, and `tests/test_runtimes_image.sh` checks the driver is in `librenpython.so`. Not yet run.
- [x] On the unit (`runtime-check-7`, 2026-12-12, the shorter check): **every runtime passes on Panfrost, Ren'Py included, now with OpenGL ES** (`renderer=gles2`): 77 / 25 /
  6 / 2 frames a second (software was 96 / 5 / 1 / 1), first frame 24 s (the first compile), 101 MB. The rest as before: LÖVE 78 throughout, Pyxel 60,
  Solarus 78 / 78 / 78 / 35, AGS 60 / 60 / 41 / 16, Godot 78 / 78 / 72 / 28, DOS 250 / 234 / 196 / 119. Its version string said 8.4.0.0+unofficial (no
  git checkout to read it from): `vc_version.py` now says 8.3.4.24120703.
- [ ] [S] On the unit: Ren'Py's pad (is `pockette-padkeys` still needed, or does its own controller module double input?), Select+Start, and the second
  start's time (the compiled scripts are cached).
- [x] The Runtime check is Panfrost only and each runtime's own benchmark (asked by the maintainer 2026-12-12: the Arm comparison is no longer wanted and the
  check was too long): about five minutes. `--drivers both` and the AGS tests stay for when they are named (`docs/RUNTIMES.md`). The DOS row's
  `drew:MISMATCH` under Arm's driver no longer comes up in a default run.
- [x] Ren'Py drew in software only (PortMaster's build, `runtime-check-2.txt`): fixed by Ren'Py built from source, which draws with OpenGL ES
  (`runtime-check-7`, above). Its pad is still to check (the item above).
- [x] (merged into the sound check item in section 3: the keys work) The volume keys did nothing during the 0.0.8 sound check (`sound-check-1.txt`).
- [x] **Godot ran the pad unmapped** (on the unit, 2026-12-09: Start moved down, Select up, A quit): FRT takes SDL 2.32's GUID string, which
  carries a CRC of the pad's name, and looks it up in `SDL_GAMECONTROLLERCONFIG` exactly; ours had the CRC zeroed (SDL falls back to that,
  Godot does not). `pk_pad_sdl_mapping` now gives both GUIDs (`pk_crc16`, checked against the stock pad's known GUID). LÖVE and Pyxel were
  right already (the maintainer). Tests in `test_runtimes.sh`. **Built 2026-12-09 (graphics image `c52a79a7…`); not run on a unit.**
- [x] `Hello_Solarus` (2026-12-11): r3i6nos's fixed sample copied (Start, raw button 13, quits; the D-pad's buttons 8-11 move). Not run on a unit. It also
  "closed with an error" there: the known exit 139 (above) or new, from `runtime-solarus.log`.
- [x] **Ren'Py ignores the pad** (unit, 2026-12-09; both pad mappings right, Godot, LÖVE and Pyxel work): PortMaster's Ren'Py build has its
  controller module stubbed, so only keys reach it. Fixed with `pockette-padkeys` (`package/pockette-padkeys`, MIT, 130 lines): the pad as a
  virtual keyboard through uinput, started by `pockette-run-game` for Ren'Py (A Enter, B Escape, D-pad and stick arrows, ...: `docs/RUNTIMES.md`
  "Ren'Py and the pad"); PortMaster's gptokeyb is GPL-2.0 binary and was not taken. `tests/test_padkeys.sh` passes. **Built 2026-12-09 (graphics image `9a7da78e…`, the helper 10 kB); not run on a unit.**
- [x] **A bar and the ping while Ren'Py compiles** (2026-12-09, maintainer's rule: whenever the user waits, audio and visual progress; now in
  `CLAUDE.md`): `pockette-renpy-prepare` (the cache copy and `compile`, a progress file) run by the menu before the game, then the done cue.
  Tests in `test_runtimes.sh`. **Built 2026-12-09 (graphics image `bb40698c…`); not seen or heard on a unit.**
- [x] Format and Eject of the data card show a count of seconds and ping every 4 s (2026-12-09, `watch_job` in `pockette-menu`; not seen on a unit).
- [x] The remaining waits have a bar or count and the ping (2026-12-11): the first boot's data partition (the sound is set up early for it) and a boot
  card that takes more than 3 s to open (`pk_wait_start`); the Device report and the graphics driver switch (the menu's `busy`). Games other than
  Ren'Py start in a moment behind their splash. `tests/test_heartbeat.sh`, `test_data_partition.sh`. Not heard or seen on a unit.
- [ ] [S] On the unit: Hello_Renpy advances with A, B opens the menu and goes back, the D-pad chooses in a menu; the first start compiles (about 25 s), the second is quick; Select+Start leaves with no exception.
- [x] **Ren'Py's quit and start** (2026-12-09): Select+Start ended it with SIGTERM, which opens Ren'Py's quit-confirm screen, missing from the
  stripped PortMaster build (`AttributeError: 'Layout' object has no attribute 'yesno_prompt'`): `pockette-quit` takes `POCKETTE_QUIT_SIGNAL`,
  and Ren'Py gets SIGKILL first (its saves are written when it saves, not at quit). The 25 s start was a recompile of `script.rpy` at every start
  (the built-in game's folder is read only, so the `.rpyc` could not be kept): a read-only game now runs from a copy in the cache (the data
  partition's `cache/renpy-games/`, made once per image version), so only the first start compiles. Card games already kept theirs beside them.
  Tests in `test_runtimes.sh`. **Built 2026-12-09 (graphics image `6a076fb8…`); not run on a unit.**
- [x] Solarus sees the D-pad (2026-12-11, `docs/RUNTIMES.md`): our patch 0003 reports its four buttons as hat 0 too. Built into the image;
  `tests/test_solarus_dpad.sh`.
- [ ] [S] On the unit: Hello_Solarus and a real quest move with the D-pad.
- [ ] [S] On the unit: each `Hello_*` sample from Games with the pad: A and B, the D-pad (up is up, not Start), sound, Select+Start back to the
  menu, the saves; the menu's own keys and Pong (every button) with the new codes.
- [x] **The pad has the stock kernel's codes** (2026-12-09, maintainer's choice, `docs/RUNTIMES.md` "The pad"): on the unit `Hello_Love` saw D-pad
  up as Start, because TreeOS's dts gave Select, Start, L3, R3 and Fn `BTN_SELECT`..`BTN_THUMBR` (314-318), sorting them before the D-pad. The
  stock dtb gives them `BTN_TRIGGER_HAPPY1`-`5` (704-708); our 0004 now does too, so every r3i6nos app and game gets the stock numbers unchanged.
  The menu's keys, the quit chord, Pong and the SDL mapping follow; `R3I6NOS_PAD_LAYOUT` is no longer set and Commander's pad patch is gone; the
  ask to r3i6nos is dropped. Tests updated (`test_runtimes.sh` expects r3i6nos's own mapping). **Built 2026-12-09** (graphics image `875b17dd…`, kernel `42a76fd7…`, dtb `b8688da0…`); **not run on a unit.**
- [x] The maintainer's shared test corpus has one working game a runtime (delivered, read 2026-12-16: the benchmark games, r3i6nos's samples and
  AGS's auto-test game are listed in it).
- [x] **An AGS test game: AGS's own `auto-test`** (2026-12-08, `docs/RUNTIMES.md`): the 3.6.3 edition (`ags3-auto-test.zip`, v0.5.15, MIT,
  pinned by hash) is in the image beside the engine, with its `acsetup.cfg`; the Runtime check runs it on the software renderer and on
  OpenGL ES under each driver (`AGS test`, `AGS test GL`: tests passed of those planned, wall time, failures by name, the TAP kept). On a
  real AGS 3.6.3.17 engine in Docker it runs to the end, 2245 of 2245, on both renderers (`tests/test_ags_games.sh`). Its MIT notice in `NOTICE`.
- [x] **An AGS benchmark game** (2026-12-08, `Pockette_Bench`, MIT): the auto-test project cut down to one room and our script (overlays as
  the squares, millisecond frame times from `DateTime`), built without Windows by `tools/runtimes/ags-bench/build.sh` in Docker (AGS
  3.6.3.17's tools and `agsbuild` from AGS's master, pinned), byte for byte the same each build; `tests/test_ags_games.sh` checks the
  committed game is what it makes, and runs it on the software renderer and on OpenGL ES. AGS cannot read the environment or `/proc`: the
  launcher writes its settings file and takes its bench file from its save folder, and every runtime's bench file now has the game's memory
  and CPU from the launcher (`game_rss_kb_max`, `game_cpu_s`). Busybox's `date` gets nanoseconds (`CONFIG_FEATURE_DATE_NANO`) for its
  first-frame time. The Runtime check runs it as `AGS` and `AGS GL`. Graphics image 452.3 MB; `tests/test_runtimes_image.sh` finds both
  games in it and `date` giving nanoseconds. **Not run on a unit.**
- [x] Ren'Py's source archives fetched, pinned by SHA-256 (2026-12-09; for the image's own build since 2026-12-11, below).
- [ ] [S] Real-time priority for the runtimes' sound threads, as the DOS launcher does; underruns measured first.
- [x] **AGS 3.6.3.17 built from source** (2026-12-08, `docs/RUNTIMES.md`): AGS's release source tarball, Buildroot's compiler for the
  Cortex-A35 with `-O2` and LTO, the image's SDL2, Ogg, Vorbis and Theora, SDL_sound pinned, AGS's bundled libraries linked in, OpenGL ES 2
  through our patch `0001-opengl-es2-on-linux.patch`. PortMaster's "3.6.3.0" refused games made with AGS 3.6.3's released Editor (format
  3060316), and so does r3i6nos's (the same file). The same source in Debian plays AGS's auto-test to the end (1093 of 1098, software and
  OpenGL ES); in the image it resolves its libraries and says its version (`tests/test_runtimes_image.sh`). Image 451.0 MB. **Not run on a
  unit**: the image's SDL2 has only KMS, so nothing draws in a container.
  A patcher that downgrades games to the old format was looked at and rejected (2026-12-08): 3060300 to 3060316 changes the main game file,
  GUI, inventory and room layouts, about 15 engine behaviours switch on the version, scripts may import functions the old engine lacks, and
  every AGS release would need it again. The engine reads every older format, so building it fixes old and new games alike.
- [x] **AGS on the unit and its default renderer** (`runtime-check-3.txt`): **software stays the default.** AGS's benchmark at 0, 200, 1000
  and 3000 overlays: software 60/60/34/14 against OpenGL ES 60/51/15/6 on Panfrost (Arm's driver alike); each overlay is a draw call on GL.
  The auto-test passes 2245 of 2245 on both renderers.
- [x] **Pyxel 2.2.8 and the Godot 3.6.3 player (FRT) built from source** (2026-12-10): Pyxel with Rust and maturin (crates pinned by `Cargo.lock`, vendored in the build;
  bindgen on the image's SDL2), Godot from efornara's Godot 3 and FRT 3.6.3-1 with SCons and `-mcpu=cortex-a35`. Graphics image built (245.5 of 260 MB);
  `tests/test_runtimes_image.sh` passes (Pyxel 2.2.8 on Python 3.14.5, Godot 3.6.3). **Not run on a unit**; the benchmark games ran only against the old binaries (Docker).
- [ ] [S] On the unit: the Runtime check with the new Godot and Pyxel (frame rates against the PortMaster builds' 73/78/60/25 and 60); the FRT commit was taken as the head of
  efornara's `frt` branch, not proven to be what 3.6.3-1 shipped with.
- [x] **Ren'Py 8.3.4 built from source** (2026-12-10): `tools/renpy-build` (Dockerfile, `build.sh`, `run.sh`, `assemble.sh`) runs Ren'Py's own renpy-build (tag `renpy-8.3.4.24120703`) in a
  privileged Ubuntu 22.04 container on the arm64 build host, for linux aarch64 with its Python 3.9.10, patched in `run.sh` for an arm64 build machine (two x86_64 paths), pygame_sdl2's headers,
  and without Live2D and Steamworks (proprietary SDKs); `assemble.sh` lays out the folder (the unused `libGL.so.1` entry removed, the engine compiled) the `renpy-pockette` package copies.
  Graphics image built (237.3 of 260 MB, PortMaster's 61 MB runtime gone), `tests/test_runtimes_image.sh` passes (every library resolves, the benchmark game compiles). **Not run on a unit**;
  the old Docker benchmark (`tests/test_runtime_games.sh`) still runs PortMaster's binary, so no frame rate of the new build is known.
- [x] Ren'Py's new build on the unit (`runtime-check-7`, 2026-12-12): starts, OpenGL ES, 77 / 25 / 6 / 2 frames a second, first compile 24 s. The pad,
  Select+Start, sound and the second start are the two Ren'Py items above; `tests/test_runtime_games.sh` still runs PortMaster's binary (item below).
- [x] `tests/test_runtime_games.sh` runs the source-built Ren'Py (2026-12-13; it passes).
- [x] The sources of Ren'Py's build are fetched for the source offer (2026-12-11, `tools/fetch-renpy-source.sh`): Ren'Py, renpy-build (it carries the
  tarballs of Python, SDL2, FFmpeg and the rest), pygame_sdl2, and aom, libavif and libyuv at the commits its tasks name. The Debian packages of its
  build root are not archived.

## 5b. Going public (early, decided 2026-12-07) and the beta

- [x] Private paths and names out of the tracked files (2026-12-07): the private rules moved from `CLAUDE.md` to `CLAUDE.local.md`
  (ignored); sibling-repo paths in README and docs became plain references to r3i6nos's docs. Checked: no file over 1 MB ever
  committed, `build-out/` ignored, no `rkbin`, Mali, nttplay or nttview binary tracked. Two old commits (`562a580`, `d3ade5c`)
  still show folder names of the maintainer's machine; the maintainer accepted that rather than rewrite history.
- [x] Repository made public on GitHub by the maintainer (2026-12-07, `gh repo edit --visibility public`); the page loads signed out.
- [x] **Rest of the public-readiness audit** (2026-12-07, `docs/PUBLIC-AUDIT.md`): every tracked file checked; `NOTICE` completed (UI kit,
  font, icons, kernel patches and config); the GPL source offer (`docs/SOURCE-OFFER.md`) enforced by the release script. Two upstream
  fixes left, below. Stage 1's root file system holds TreeOS kernel modules, so it is not released without TreeOS's kernel source.
- [x] **The vendored card code no longer names a private repository** (2026-12-07): public wording committed in the shared package
  (`dbde78d`), the copy synced again, the copy check passes.
- [x] **ANSIapps Mono is public and MIT** (the maintainer, 2026-12-07): fresh copy of the font files (v0.2.1, commit `18e6f8d`),
  `LICENSE-MIT` and `NOTICE` in the installer, `OFL.txt` removed, About and `NOTICE` updated.
- [x] The font's licence is MIT everywhere Pockette copies it (2026-12-11, asked by r3i6nos): the theme synced again at r3i6nos `1dd9a6c` with
  `LICENSE-MIT`; the image takes a package's `LICENSE-MIT` (or its old `OFL` name); `NOTICE` says MIT. One comment in the synced theme file still names
  the old licence, r3i6nos's to change.
- [x] **The UI kit says MIT too** (2026-12-07): kit fix committed (`d954189`) and synced; the copy check passes.
- [ ] [S] **Development parts, for the beta** (asked 2027-01-01; looked at, nothing stripped for the first pre-release): the kernel already has no debug information, tracer or lock checks, and the development tools are in a hidden
  menu and run only when chosen. Left to weigh: the unit check at a new unit's first start (70 s, once) only when asked for; the DOS runs' figures off by default; the kernel's audit, task statistics and profiling
  options out, if a measurement shows they cost anything. Debugfs stays: the sound route uses it. Reports stay until then, as they are how a stranger's unit tells us what went wrong.
- [ ] [S] Release the beta (the first release not marked pre-release): say plainly what is untested (panels beyond Panel 4,
  every port) and where reports go. Its trigger (section 1: the menu on the maintainer's unit with sound, input and Panel 4) looks met since 2026-12-13 (the maintainer's call); better after a
  first pre-release that others have started.
- [x] **A page for the person who downloads a release** (2026-12-31, `docs/INSTALL.md`): which console, checking the signature, writing the card without the installer, the first start, where reports go.
  The release's notes link to it. Written from the code and earlier unit runs; nobody has followed it yet: the release image's first start is the try.

## 6. The Pockette installer (macOS first; no original card)

- [x] Scaffolded (2026-12-07): `installer/app`, Tauri 2 + React, `com.ansiapps.pockette-installer`, MIT. A folder of this repo until the
  beta, then split into its own public repo (`git subtree split`; the maintainer, 2026-12-07). UI kit `errors`, `progress`, `startup`, `theme`
  synced (kit `c4b1354`), ANSIapps Mono with its licence, splash at once, gear menu (ANSIapps theme, colour themes, About), the Faster graphics step
  wired to the fetch crate. `tsc`, the kit check, `vite build`, `cargo build` and clippy pass; **the window was not opened** (the sandbox cannot
  launch apps). No web build, so the PWA rule does not apply.
- [ ] [S] Open the app (`npm run tauri dev`) and look at both themes: splash, the licence dialog, the download bar and Stop, an error toast
  (pull the network), About.
- [x] Shared card code delivered and granted to this installer (2026-12-07): `ansiapps-card` (MIT), shared with r3i6nos's
  installer: card-safety rules, macOS disk listing, raw read and write (authopen fallback), MBR tables, a write that survives a
  pulled card (empty table first, read-back, real table last); 24 tests where it lives, never written to a real card. It comes
  in as committed copies in `installer/app/src-tauri/vendor/card`.
- [x] Granted copy taken (2026-12-07): `installer/app/src-tauri/vendor/card` at commit `456c0b9`, its files and hashes in
  `ansiapps-packages.lock.json` (the copy check passes), recorded in `NOTICE`. The app depends on it and has a `list_cards` command
  (macOS: only cards the safety rules allow, each with why it cannot be written, if so; other systems say it is macOS only).
  `cargo build`, clippy and the crate's 24 tests pass through the app's lock on a Mac. **Not yet called from the frontend; never
  run against a real card from the app.**
- [x] **Board-file format** (2026-12-07, `docs/BOARD-FILE.md`, format 1, proposed): `pockette/board.txt` on BOOT, `key: value` lines
  (`format`, `panel`, `confirmed-by`, `board-name`, `written`, `by`), written through a `.tmp` that is read back and renamed.
- [x] Release fetch and verify, the library (2026-12-07): `installer/fetch` `release`: `SHA256SUMS` and `SHA256SUMS.minisig` (minisign, Ed25519) fetched fresh, checked against the built-in key, unsafe or duplicate names refused, each file checked against the signed list; with no key set it refuses releases. 14 tests (signed, tampered, wrong key, garbage and missing signature) on a Mac.
- [x] **The release key** (2026-12-07): Ed25519, made by the maintainer with `minisign -G -E`, public key in `RELEASE_PUBLIC_KEY`; the secret key stays on the maintainer's Mac. A first key made with minisign 2's default (SLH-DSA) was replaced: no Rust verifier reads that format yet.
- [x] A real signature from the key checked (2026-12-07): minisign 2 with the Ed25519 key writes `SHA256SUMS.minisig` (prehashed, `RU`), the crate verifies it and reads the signed comment; a tampered list is refused. Reusable: `POCKETTE_RELEASE_DIR=<folder> cargo test real_release_signature -- --ignored` in `installer/fetch`.
- [x] Where releases are hosted (decided 2026-12-07): GitHub Releases on this repository, marked pre-release until the first beta (section 1).
- [x] **Image release script** (2026-12-07, `image/release.sh`): a release folder with the files, `NOTICE`, `LICENSE` and `SOURCE-OFFER.txt`
  (refused without `legal-info.tgz`), `SHA256SUMS` signed with `minisign -S` on the maintainer's Mac (the version as the trusted
  comment), checked with the installer's key and its own verifier, then `gh release create --prerelease` only with `--publish` (a
  tag and a clean tree required). `tests/test_release.sh` (8 checks, a throwaway key). Never run with the real key.
- [ ] [S] First real pre-release (the card image with our loader, the graphics system). Left: `image/build.sh --config dos --legal` on the commit released, as `legal-info.tgz` is removed by every later build
  (none is there now; 835 MB in all on 2026-12-12); `loader-source.tgz` is there, and the script now looks for the key under its own name (2027-01-01).
  Then `image/release.sh`. Waits on a session with the release's own image. The script's tests pass (2026-12-31).
- [ ] [S] **The installer will take the package catalog for the newest release:** it reads the first tag in the releases feed, and `tools/publish-packages.sh` publishes the catalog as a release
  called `packages`, which has no signed list (read 2026-12-31, not tried). Take the newest tag that starts with `v`, with a test, before the catalog is published.
- [x] **Release fetch in the app** (2026-12-07): "Find the newest Pockette" reads this repository's releases feed (pre-releases included),
  fetches and checks the signed list, shows the signed version with "pre-release, not yet tested on an R36S", and downloads the
  `.img` only when the user presses Download, with progress and Stop, into the release's own folder beside its list (so the image
  step shows it as signed). `fetch_newest` has 2 new tests against a local server (found and checked, no release, wrong key);
  **never run against GitHub** (no release exists yet) and the window not opened.
- [x] Card flow, first part (2026-12-07): choose the card (only what the card-safety rules allow; a locked card shown but not chosen),
  choose a `.img` file (a card image with a partition table; when `SHA256SUMS` and its signature sit beside it, checked against the
  release key and the file's hash, and the signed version shown; a list that does not check is an error, never "unsigned"), a
  confirm that names the card, its size and id, then a recheck of the card, unmount, raw open (the password through authopen),
  the write in the shared order (empty table, image, full read-back, real table last) with a determinate bar per phase and Stop,
  then eject. `installer/app/src-tauri/src/flow.rs`: 10 tests on memory and temporary files (written whole and its table last,
  a too-small card refused before a byte, Stop leaves an empty table, not-an-image, unsigned, signed, mismatched and wrong-key
  lists). `cargo test`, clippy, `npm run check` and `vite build` pass. **Never run on a real card; the window not opened.**
- [ ] [S] Try the card flow on a spare card on the maintainer's Mac (`npm run tauri dev`): the password prompt, the bar through
  the three phases, Stop (then write again), the BOOT step (`pockette/board.txt` and `setup-log.txt` on the card; if BOOT does not
  mount after the raw write, the Finish path), eject, the card compared with the image (`cmp` on the raw disk), and closing the
  window mid-write (the question).
- [x] **Ask before quitting while a card is being written** (2026-12-07): closing the window or Cmd-Q mid-write asks ("Keep writing"
  or "Stop and quit"; the card is left with an empty table, said plainly). Never tried in the window.
- [x] **BOOT files after the write** (2026-12-07, `installer/app/src-tauri/src/boot.rs`): after the image is written and read back, BOOT
  is mounted and the board file, Arm's driver with its licence (when chosen) and the setup log (image, release, every region's and
  the table's SHA-256) are written, each read back, then the card is ejected; a failure keeps the card's state and offers Finish
  to try again. 7 tests on temporary folders; **never run on a real card** (whether macOS mounts BOOT right after a raw write is the
  first thing the card test shows).
- [x] **Board name step** (2026-12-07): the screen (Panel 4, the only one offered) and the board name from the back of the console,
  checked to plain ASCII, 64 characters at most.
- [x] **Installer side of Arm's driver** (2026-12-07): a checkbox once it is downloaded and checked; written with its licence by the BOOT step.
- [x] A card that holds a stock R36S layout (2026-12-11): the installer looks at the chosen card's first drive (`boot.ini` beside a kernel), says so,
  warns again at the erase if it is not backed up, and "Back up this card" saves it to the end of its last partition, read twice and compared with
  the file (`stock.rs`, 5 tests on files). **Never run on a real card; the window not opened.** The panel import from it waits (`docs/PANELS.md`).
- [ ] [S] On the Mac with a stock card: it is recognised, the backup runs (time it), and the saved image compares with the card.
- [x] Compressed images (2026-12-09): the release script names `.img.xz`, so the installer takes both: it downloads the `.xz`, checks it against the signed list, unpacks it beside
  with one bar for both steps (`flow::unpack_xz`, `xz2` with liblzma built in), then writes the image. Test passes with a real xz round trip, a stop and a corrupt file (`cargo test`, 18 pass);
  the page and a real download not tried. A picked local `.xz` is still refused with a plain message.
- [x] macOS release script written (2026-12-07): `installer/app/scripts/build-release.sh`, from Coupler's; `sh -n` passes, **never run**.
- [ ] [S] Run it on the maintainer's Mac (`--bundles app`; needs `rustup target add x86_64-apple-darwin` if missing) and fix what it
  shows: universal, Developer ID, hardened runtime, notarized with the shared `scorelessmusic` profile, `spctl` check, stapled zip;
  never on CI; `<APP>_UNSIGNED=1` for local trying. The `.app` only unless a DMG is asked for.
- [ ] [L] Windows: raw disk with administrator rights and volume locking; tested on a real machine.
- [ ] [L] Linux: raw disk through `pkexec`; tested on a real machine.
