# Tuning DOS sound and MIDI on the R36S

Every DOS program started with mididos (the default engine) leaves figures for tuning. Nothing here has been run on a unit yet:
the first session will say whether the figures are the right ones.

## Where they are

`pockette-units/<unit>/dos-runs/<date>-<program>/` on the data card (the newest 200 runs are kept), or on BOOT without one (the newest 30; `POCKETTE_DOS_STATS=off` turns it off).
The DOS IO Check keeps the same in `dos-check-N/<run>-stats/`, and puts the lines that matter beside the sound loads in
`dos-check-N.txt` (underruns by cause, frame time, room left, sound queue, what to try).

| File | What it holds |
|---|---|
| `run.txt` | The report: the run, sound, emulator, machine and MIDI figures, then **WHAT TO TRY** (each a guess from this one run) |
| `timeline.tsv` | A row a second: frames, slow frames, frame time, queue (min, mean, max), underruns, dropped, CPU of the emulating thread and of the process, idle %, wake-up lateness, CPU MHz, temperature, REP elements, MIDI bytes |
| `underruns.tsv` | Each underrun: when, how long since the sound before, and its cause (starting, emulator behind, on time) |
| `launcher.txt` | What Pockette knew: clocks, memory clock, GPU driver, kernel, battery, temperature, the settings, whether the sound thread got real-time priority, kernel messages about sound, USB or heat |
| `engine.log` | mididos's own messages |
| `runtime.conf`, `program-dos.conf` | The DOSBox settings used |

## Changing a setting for one start

`POCKETTE_DOS_SOUND_QUEUE` (ms, 10 to 500; default 40) and `POCKETTE_DOS_SOUND_BUFFER` (frames, a power of two from 128 to 8192;
default 1024) change mididos's sound delay. `POCKETTE_DOS_CYCLES`, `POCKETTE_DOS_MHZ` and `POCKETTE_DOS_PERF=keep` are the older
ones. Change one, run the same thing again, compare `run.txt`.

## Reading the report

- **Underruns with the emulator behind**: a frame took longer than it lasts. The queue cannot fix it; lower the program's cycles or
  raise the clock.
- **Underruns with the emulator on time**: the queue is short for how the device takes samples, or the sound thread woke late
  (`lateness waking`, and whether `launcher.txt` says the real-time priority was granted). Raise the queue.
- **Underruns in the first 5 s**: the program loading or changing mode; usually leave them.
- **Idle %**: the room left. Under 10 % any heavy moment underruns; over 60 % with no underruns means cycles could go up, or the clock
  down to save battery.
- **REP elements a second**: how much the recompiler charged for repeated copies (`core/rep-cycles.patch`). A high figure explains
  a program running slower than under 0.2.0.
- **MIDI**: bytes lost, the slowest write to the device, and how long an incoming byte waited before the emulator took it (that is
  added to the playing delay).

Facts found go to the R36S notes (`r36s/AUDIO.md`, `r36s/PERFORMANCE.md`) with the date, unit and kernel, not into this file.
