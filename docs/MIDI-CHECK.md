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

## The M-VAVE FM-1 as the test device

What is known of it comes from the FM1-NTT project's notes (`docs/FM-1-MIDI.md` and `docs/HARDWARE.md` there, read 2026-12-12; most of it from M-VAVE's
MIDI table and manual, the rest from community reverse engineering). **None of it has been tried by Pockette on a unit.**

- **USB:** one composite device, "FM-1 Midi" (a class-compliant USB MIDI port, 64-byte bulk) and "FM-1 Audio" (UAC1, 24-bit stereo), strings "Jieli Technology",
  VID:PID `4c4a:4155` in the descriptor template and `4c4a:c755` on a captured unit. It also has BLE MIDI and a 3.5 mm jack that is **MIDI in only** (31250 baud), so USB is
  the only way to hear *from* it.
- **What it sends:** Note On and Off with velocity from its keys, arpeggiator and sequencer; active sensing and clock are not documented. Playing keys is the input test;
  ARP or SEQ gives a stream without hands. **What it answers:** the note channel defaults to ALL (omni), so every channel plays notes; Program Change 0 to 127 is voice 001
  to 128; the DX7's single-parameter SysEx `F0 43 10 pp qq vv F7` works (number `pp x 128 + qq`; 144 is the transpose, 24 the centre, 36 an octave up); a DX7 bank dump is
  accepted. A GM reset (`F0 7E 7F 09 01 F7`) is not one of its messages and is taken to be ignored (not tried). Its effect CCs mostly did nothing in the emulator.
- **The check's FM-1 part** (the `linux-fm1` lines, when the USB id starts `4c4a` or `3654` or the name has "FM-1"): Program Change to voice 006 (HonkyTonk1), a C, transpose +12,
  the C again, transpose back to 0, voice 001: the screen shows 006 then 001 PIANO 3 and the second C sounds an octave above the first. The FM-1 plays through its own speaker or
  headphones; its USB audio goes to the host.
- **Never sent:** the vendor SysEx that carries updates (`F0 35 59 F7`) or the bootloader's (`F0 22 24 35 7F F7` starts an install; its `...7D` and `...7E` ask for download mode and a
  restart). The check writes only the bytes above.
- **To watch for:** "FM-1 Audio" may have a playback side, in which case **Pockette's USB sound routing takes the FM-1 for headphones** and the unit's sound stops coming from the
  speaker while it is plugged in. The check's `routing` line says which happened. The kernel's card id is probably `FM1` (FM1-NTT's notes show it that way, untested here).
