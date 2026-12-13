# The MIDI check

**Status (2026-12-12): first run on a unit with an M-VAVE FM-1 (below): MIDI works both ways through Linux and through mididos; two bugs in the check and a sound-routing problem found and fixed, not yet run again.**

*Checks and reports > MIDI check* (`pockette-midi-check`) tests a class-compliant USB MIDI device, in and out, through everything the image
does with MIDI. It is for a person at the unit with the device plugged in (a hub if a USB keyboard is in too).

**It goes step by step (asked by the maintainer 2026-12-12).** In the menu it stops before every check and after it, and the screen says what is needed in capitals: LISTEN, WATCH ITS SCREEN,
PLAY THE DEVICE. Before a check: **A** starts it, **B** skips it. After it the screen shows its result (and, for what only you can judge, asks "did you hear...?": **A** yes, **B** no,
**X** not sure); your answers are result lines (`linux-heard`, `linux-fm1-saw`, `dos-heard`), not notes to write down. **B at the first stop cancels the whole check.** The stops are:
start, device found (check 1), Linux out + heard (2), Linux in + result (3), FM-1 voice + what you saw (3b), mididos + result + heard (4). The script does it with files
(`pockette-midi-check --steps`: it writes `$RUN/midi-check.ask` and waits for `$RUN/midi-check.answer`); without `--steps` it runs straight through and leaves ASK lines. About 3 minutes.
It writes `midi-check-N.txt` and a folder `midi-check-N/` in the unit's folder. Its exit status is the number of FAIL lines.

| Part | What it does | Passes when |
|---|---|---|
| Kernel | `snd_usb_audio` and `snd_rawmidi` loaded (the image loads the first at every boot), the card, its rawmidi node, the USB name, the menu's toast for it, the kernel's lines | the modules are there and a USB card has a `/dev/snd/midiC<n>D<m>` |
| Routing | whether Pockette's USB sound routing took the device for headphones. A card with a MIDI port is an instrument and is not taken (since 2026-12-12; `POCKETTE_USB_AUDIO=any` takes it) | INFO only |
| Linux out | a General MIDI reset, a C major chord, a kick on channel 10 and all notes off (35 bytes) written to the node | the write works; **you** say whether you heard it (an ASK line) |
| Linux in | `--listen` seconds (10) of what the device sends, active sensing (FEh) counted apart | something other than FEh arrived (play the device, or link its MIDI out to its MIDI in) |
| mididos | `MIDICHK.COM`, a DOS program, as a game does it: reset (FFh) and UART mode (3Fh) answered, the same 35 bytes to port 330h, then input by IRQ 9 and by polling | mididos found the device at start (its host report says `midi`), both answers came, and input arrived **by IRQ 9** (data without the interrupt is a FAIL) |
| Programs | nttplay's format list (MIDI files play to the board's sound); with `--playfont`, PlayFont's own report (about 2 minutes; it listens for 15 s near the end, so play the device) | INFO only |

mididos is the only DOS engine, so there is no other to test. Step by step there is one more: the device unplugged, the DOS program started, then plugged in (`dos-hot`). A second MIDI port is named
(`devices`); the checks use one. Not covered: a device pulled out while a DOS program runs, and sound from the board's own speaker through a software synth (mididos has none yet, `config/r36s.conf` has `mididevice = none`).

Options: `--listen SECONDS`, `--device CARD,DEV` (when more than one), `--no-in`, `--no-dos`, `--no-apps`, `--playfont`, `--out DIR`.

`MIDICHK.COM` is original (public domain), built from `tools/midi-check/midichk.asm` by `tools/midi-check/build.sh` (nasm) into the image's
overlay; `tests/test_midi_check.sh` checks the committed one is the build of its source. Run under DOSBox-X with an MPU-401 and no device it
answers reset and UART mode and sends its 35 bytes; its input path (IRQ 9 and polling) has not seen a byte yet.

## First run on a unit (2026-12-12, image 0.0.15, kernel 6.12.121, mididos 0.2.1, the maintainer's FM-1 behind a hub, `midi-check-1.txt`)

- **Linux in and out work:** the card appeared as `FM1` with `midiC1D0`; 54 bytes of notes came in over 10 s while keys were played; the 35 output bytes were written.
- **mididos works both ways:** the MPU-401 answered reset and UART mode, and **114 bytes came in by IRQ 9** (38 interrupts, none by polling); the log says "MIDI in and out on hw:1,0,0".
- **USB audio to the FM-1 is bad:** Pockette took the FM-1 for headphones (it has a playback side), so PlayFont's sound went to the FM-1's speaker **with heavy distortion and noise** (the
  maintainer). Not diagnosed. Pockette now passes over a USB card that has a MIDI port, so nothing is sent to it on its own.
- **Two faults in the check, fixed:** `mididos-found` read the wrong key of mididos's host report (it says `sound=`, not `AH_SOUND=`), and the FM-1 part's write failed (appending to a raw MIDI
  node; it now writes like the first test and keeps the error). Not yet run again; **by ear** the maintainer reported only the distortion above.
- Not looked at yet: the two ASK lines (chord and drum; the FM-1's screen), the toast (none was recorded: the device was plugged in before the watcher's last 40 events), PlayFont's own MIDI
  input (its report listened for 15 s with nobody playing).

## The M-VAVE FM-1 as the test device

*Copied from the ansiapps FM-1 notes, 2026-12-12; corrections go there first.* Mostly from M-VAVE's own MIDI table and manual, and community reverse engineering; the unit facts are
from the run above.

- **USB:** one composite device, "FM-1 Midi" (class-compliant USB MIDI) and "FM-1 Audio" (UAC1, with **a playback side**, seen on the unit), VID:PID `4c4a:c755`, full speed.
  The 3.5 mm jack is MIDI in only, so USB is the only way to hear *from* it.
- **What it sends:** Note On and Off with velocity from its keys, arpeggiator and sequencer (no active sensing was seen). **What it answers:** the note channel defaults to ALL (omni);
  Program Change 0 to 127 is voice 001 to 128; the DX7's single-parameter SysEx `F0 43 10 pp qq vv F7` works (number `pp x 128 + qq`; 144 is the transpose, 24 the centre, 36 an octave up).
  A General MIDI reset is not one of its messages and is taken to be ignored (not tried).
- **The check's FM-1 part** (the `linux-fm1` lines, when the USB id starts `4c4a` or `3654` or the name has "FM-1"): Program Change to voice 006 (HonkyTonk1), a C, transpose +12, the C
  again, transpose back to 0, voice 001: the screen shows 006 then 001 PIANO 3 and the second C sounds an octave above the first.
- **Never sent:** the vendor SysEx that carries updates (`F0 35 59 F7`) or the bootloader's (`F0 22 24 35 7F F7` starts an install; its `...7D` and `...7E` ask for download mode and a
  restart). The check writes only the bytes above.
