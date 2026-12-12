# The MIDI check

**Status (2026-12-12): written and tested against a fake root and a fake mididos; never run on a unit or with a real device.**

*Checks and reports > MIDI check* (`pockette-midi-check`) tests a class-compliant USB MIDI device, in and out, through everything the image
does with MIDI. It is for a person at the unit with the device plugged in (a hub if a USB keyboard is in too). It takes about a minute and
writes `midi-check-N.txt` and a folder `midi-check-N/` in the unit's folder. Its exit status is the number of FAIL lines.

| Part | What it does | Passes when |
|---|---|---|
| Kernel | `snd_usb_audio` and `snd_rawmidi` loaded (the image loads the first at every boot), the card, its rawmidi node, the USB name, the menu's toast for it, the kernel's lines | the modules are there and a USB card has a `/dev/snd/midiC<n>D<m>` |
| Routing | whether Pockette's USB sound routing took the device for headphones (only a device with a playback side is) | INFO only |
| Linux out | a General MIDI reset, a C major chord, a kick on channel 10 and all notes off (35 bytes) written to the node | the write works; **you** say whether you heard it (an ASK line) |
| Linux in | `--listen` seconds (10) of what the device sends, active sensing (FEh) counted apart | something other than FEh arrived (play the device, or link its MIDI out to its MIDI in) |
| mididos | `MIDICHK.COM`, a DOS program, as a game does it: reset (FFh) and UART mode (3Fh) answered, the same 35 bytes to port 330h, then input by IRQ 9 and by polling | mididos found the device at start (`AH_SOUND` says `midi`), both answers came, and input arrived **by IRQ 9** (data without the interrupt is a FAIL) |
| Programs | PlayFont's own `--report` and nttplay's `probe`, kept in the folder with their MIDI lines quoted | INFO only |

DOSBox Staging has no MIDI under Pockette (`mididevice = none` in its runtime settings), so a DOS program under it hears no device; the check
says so. Not covered yet: a device plugged in or pulled out while a DOS program runs (mididos serves it; to try by hand), a second MIDI
device, and sound from the board's own speaker through a software synth (mididos has none yet, `config/r36s.conf` has `mididevice = none`).

Options: `--listen SECONDS`, `--device CARD,DEV` (when more than one), `--no-in`, `--no-dos`, `--no-apps`, `--out DIR`.

`MIDICHK.COM` is original (public domain), built from `tools/midi-check/midichk.asm` by `tools/midi-check/build.sh` (nasm) into the image's
overlay; `tests/test_midi_check.sh` checks the committed one is the build of its source. Run under DOSBox-X with an MPU-401 and no device it
answers reset and UART mode and sends its 35 bytes; its input path (IRQ 9 and polling) has not seen a byte yet.
