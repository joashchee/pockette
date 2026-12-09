# The DOS runtime on Pockette (started 2026-12-06)

**Status: built 2026-12-07 (`image/build.sh --config dos --jobs 2`: `rootfs-dos.ext4`, `e2fsck` clean, about 305 MB used, of which about 157 MB is Mesa's LLVM and clang; DOSBox configured with the ARM64 recompiler); never run on a unit.** It reuses r3i6nos's DOS runtime
(r3i6nos's `docs/DOS-APPS.md`, checkpoint 0.3.0, which ran on an R36S through temporary menu entries). Pockette's rule: the DOS runtime is reused with its GPL notice and source (`ROADMAP.md`, section 1).

## What it is
DOSBox Staging **0.81.2** (commit `10de14255b48900d631985d7ffaf33ad7a9f707b`, GPL-2.0-or-later) with **r3i6nos's changes** (`image/br2-external/package/dosbox-staging-pockette/`):
- built for the Cortex-A35 (Buildroot's `cortex-a35` flags; **never `-march=native`**, which killed the first trial with SIGILL on the unit), with the ARM64 recompiler (`core = dynamic`), **8000 cycles**;
- UltraSound, Sound Blaster 16, OPL3 (classic DOSBox's lighter DBOPL via `r3_fast_opl`), and an 8-bit DAC on the printer port (`lpt_dac = covox`);
- only the rows of the picture that changed are uploaded (`r3_partial_upload`), through SDL2's OpenGL ES renderer on KMS;
- long file names (INT 21h AH=71h) and the pad as keys and a mouse.
Nothing from r3i6nos's repository is edited: the patch files are **copies** (`r3/`, `0001-r3i6nos.patch`), recorded in `NOTICE`. Pockette's one change: `r3_pad.cpp` can translate the mainline gamepad's button numbers (below; unused since 2026-12-09).

## The pad on Pockette's kernel
**Since 2026-12-09 our pad has the stock kernel's codes (`RUNTIMES.md`, "The pad"), so the stock numbers apply, `pockette-run-dos` no longer sets `R3I6NOS_PAD_LAYOUT` and the translation below is unused.** What follows is the layout before that.
r3i6nos's patch reads the pad by SDL's raw button numbers measured on the stock 4.4 kernel. The mainline `r36s_Gamepad` driver numbered buttons by ascending evdev code instead. From the codes measured on this unit
(`SPIKE-RESULTS.md`), SDL's indexes are: 0 B (`BTN_SOUTH`), 1 A (`BTN_EAST`), 2 X (`BTN_NORTH`), 3 Y (`BTN_WEST`), 4 L1, 5 R1, 6 L2, 7 R2, 8 Select, 9 Start, 10 Fn (`BTN_MODE`), 11 L3, 12 R3, 13 to 16 D-pad up, down, left, right
(the D-pad is four buttons there too). `R3I6NOS_PAD_LAYOUT=mainline` (set by `pockette-run-dos`) selects this; without it the stock numbers are used. **Both the codes and this arithmetic are untested on a running DOSBox**
(SDL's numbering rule is read from its source, not observed); the sticks are assumed to be axes 0 to 3 as on the stock kernel.

## Cross-build changes (r3i6nos built DOSBox natively on arm64; Pockette cross-compiles)
- `-Dpagesize=4096`: DOSBox's Meson file runs a program to read the page size, which a cross build cannot; 4 KB is the arm64 kernels' page size.
- `0002-pockette-cross-speexdsp.patch`: DOSBox trusts the system speexdsp only after running a test; in a cross build it trusts Buildroot's
  (1.2.1, a floating-point build, which is what the test checks) instead of falling back to its own copy, which would need a download.
- iir1 1.9.3 builds with `-DCMAKE_POLICY_VERSION_MINIMUM=3.5` (its CMake minimum is older than CMake 4 accepts).

## Running it
`pockette-run-dos <folder or program>` is r3i6nos's launcher with Pockette's paths (a bash script; the image has carried `bash` since 2026-12-07, before which the launcher could not start). The folder is the program's `C:`; `r3i6nos-run.txt`, `r3i6nos-dos.conf` and `r3i6nos-pad.txt` in it work as in r3i6nos. DOS programs live on the games card, which the image mounts at `/roms`
(exFAT, partition 3), in `/roms/DOS/`. Select and Start held for two seconds leave.

**IO Checker for DOS** (ansiapps-dos, closed source and free; the released `IOCHECK-0.4.1-dosbox.zip`, or the local 0.6.0 build with the software MIDI mixer) is **not in the image**: copy its folder to `EASYROMS/DOS/IOCHECK/` on the games card from a Mac.
Its sound loads (UltraSound 14, 24 and 32 voices, FM 9 and 18, 32 + 18 together, plus PCM: 51 voices at most) report "kept up" or not; r3i6nos's figures on the unit are the baseline below.

## The DOS check: IO Checker's self-run on each GPU driver (written 2026-12-07)

`pockette-dos-check` (the menu's *DOS IO Check*) runs IO Checker for DOS by itself (`IOCHECK /A`, its self-run: graphics, timing and the seven
sound loads, no input needed) through `pockette-run-dos`, once on Panfrost and once on Arm's Mali driver when it is on the card
(`GPU-SWITCH.md`), then puts back the driver that ran before. Figures go to `dos-check-N.txt` in the unit's folder, with each run's
`IOCHECK.TXT` and DOSBox log in `dos-check-N/`:

- for each driver: finished or not and how long (each run stopped at 600 s), the busiest threads' share of a core, peak memory, the battery's
  mean draw, the GPU clock, the CPU clock (mean and lowest: lower than asked means it throttled), the heat at the start and its peak, sound
  underruns in DOSBox's log, the renderer line;
- for each sound load: IO Checker's clock against real time and its frames a second, **kept** at 97 % or more (r3i6nos's reading), and how
  many loads kept up on each driver.

IO Checker is not in the image: copy the `IOCHECK` folder of `IOCHECK-0.4.1-dosbox.zip` to `DOS/` on the games card (or to `pockette/dos/` on
BOOT). It plays its sound loads aloud. The DOSBox thread does the emulation on one core whichever driver runs; what the driver changes is the
picture's upload and present, and with it the time left for the emulation. `tests/test_dos_check.sh` (18 checks, dash and bash) runs the real
launcher and switch with a fake DOSBox (28 checks since the Clock check); the check itself has run on the unit three times (`dos-check-1` to `-3`,
figures below).

**At each CPU top clock** (2026-12-08, `CLOCK.md`): `--mhz "1296 1416 1512"` (or `--mhz tops`, every clock from 1296 up that the kernel offers)
runs it once a clock, lowest first, cooling down between them, each run labelled `panfrost@1416` and so on, with a narrow table for the menu's
*Clock check*. Without `--mhz` it runs at the game clock (`pockette/game-mhz.txt`), as games do. Not yet run on a unit.

## The DOS item: a DOS prompt (written 2026-12-09, asked by the maintainer)

The menu's **DOS** opens a DOS prompt with **every setting the DOS IO Check runs with**, by the same path: `pockette-dos-shell` runs
`pockette-run-game dosshell C D`, which runs `pockette-run-dos --shell C D`. So it gets the runtime's DOSBox settings above (S3 SVGA, 16 MB, the
dynamic core at 8000 cycles, SB16 with the fast OPL, UltraSound, the printer-port DAC, long file names, changed rows only uploaded, the pad as keys
and mouse, the sound thread at real-time priority) and the run's (the performance governor at the game clock, `pockette/game-mhz.txt`, put back
after; the GPU driver chosen; Select and Start held 2 s to leave; a log, `runtime-dosshell.log`, in the unit's folder).

- **C:** is `DOS/DOSBOOT` and **D:** is `DOS/DOSDATA`, on the **data card** when one is open and writable (`DATA-CARD.md`), else on the games card.
  Both are made if missing. The menu says which card before it starts.
- `C:\AUTOEXEC.BAT` is run if there, so DOSBOOT behaves like a boot drive; a `r3i6nos-dos.conf` there replaces runtime settings (`[cpu] cycles`)
  and a `r3i6nos-pad.txt` remaps the pad, as in a program's folder. `EXIT` at the prompt leaves.
- Typing needs a **USB keyboard** on the OTG port; the pad's buttons are keys (Enter, Esc, arrows, ...) and its left stick the mouse. An
  on-screen keyboard for the prompt is a roadmap item.

`tests/test_dos_check.sh` checks the configuration DOSBox is given (C: and D:, AUTOEXEC.BAT, no `exit`, the runtime's settings, DOSBOOT's own
conf after them) with a fake DOSBox; `tests/test_cards.sh` checks which card the folders go on. **Not run on a unit.**

## Baseline (r3i6nos, one unit, 2026-12-06; Pockette has none yet)
Up to 50 voices kept up (97 percent), 91 percent with PCM added, 84 and 80 percent with the speaker and the printer-port DAC; one thread at 82 to 99 percent of a core; peak memory about 190 MB; power 1.7 to 1.8 W while a program runs (stock kernel, the Mali blob).
Pockette uses Panfrost, not the blob, so the picture path and these figures can differ: **to measure**.

## Costs and caveats
- **Graphics stack:** SDL2 on KMS needs Mesa. Buildroot 2026.02.3's Mesa requires LLVM for Panfrost (a long host build and a large LLVM on the target), which is against the bare-bones rule; a Mesa without target LLVM is a follow-up (roadmap).
- **Sound:** the speaker on this board needs the headphone charge pump (`R36S-AUDIO.md`); **the speaker was still silent for short sounds in the latest tests, so use headphones for the IO Check until that is solved.**
- Licences: DOSBox Staging and DBOPL GPL-2.0-or-later; iir1 MIT; r3i6nos's launcher MIT; the libraries from Buildroot keep theirs (`make legal-info`).
