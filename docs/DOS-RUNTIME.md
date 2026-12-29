# The DOS runtime on Pockette (started 2026-12-06)

**Status: built 2026-12-07 (`image/build.sh --config dos --jobs 2`: `rootfs-dos.ext4`, `e2fsck` clean, about 305 MB used, of which about 157 MB is Mesa's LLVM and clang; DOSBox configured with the ARM64 recompiler); never run on a unit.** It reuses r3i6nos's DOS runtime
(r3i6nos's `docs/DOS-APPS.md`, checkpoint 0.3.0, which ran on an R36S through temporary menu entries). Pockette's rule: the DOS runtime is reused with its GPL notice and source (`ROADMAP.md`, section 1).

## What it is
**mididos is the only DOS engine (decided by the maintainer 2026-12-12; DOSBox Staging, which came from r3i6nos's runtime, was taken out of the image, the build and the checks).**
mididos is the [DOSBox Pure](https://codeberg.org/schelling/dosbox-pure) core under a small host of its own (GPL-2.0-or-later, its own repository, package
`mididos-pockette`, about 3 MB); `image/build.sh --config dos` builds it from its pinned commit (`--mididos DIR`: a local checkout instead, not for a release) and puts its `LICENCES.txt` in `/usr/share/pockette/licences/mididos/`. It gives the programs the
emulated machine below, with the pad as keys and a mouse, an on-screen keyboard (R3), a menu (L1 + R1), keymaps, long file names, and USB MIDI in and out (`MIDI-CHECK.md`).
Before 2026-12-12 DOSBox Staging 0.81.2 (r3i6nos's patches) was the default's alternative; sections below that describe its code (`r3_pad.cpp`, `r3_osk.h`) say how the
behaviour was first made; mididos reads the same keymap files.

- the machine: S3 SVGA, 16 MB, the ARM64 recompiler (`core = dynamic`), **8000 cycles fixed**, Sound Blaster 16, OPL3 by DBOPL, UltraSound, an 8-bit DAC on the printer port, 48 kHz;
- built for the Cortex-A35 (**never `-march=native`**, which killed the first trial with SIGILL on the unit); only the changed rows of the picture are uploaded, through SDL2's OpenGL ES renderer on KMS.

## The pad and the on-screen keyboard (written 2026-12-09, asked by the maintainer: everything works with no USB device)

The pad follows the r3i6nos input mapping where a DOS program allows (`r3_pad.cpp`; r3i6nos's `DOS-APPS.md` has the table). What is different on Pockette: **R3 toggles
the on-screen keyboard**, as the mapping says (it was Space), and it is drawn **over the DOS picture** at the bottom (Select: the top), so it works in
the prompt, in a game and in a program's own screens alike.

| While the keyboard shows | Does |
|---|---|
| D-pad, right stick | move over the keys (they wrap); with **R1** held: Up and Down the first and last row, Left and Right the first and last key of the row |
| **A** | types the key under the cursor |
| **X** | Backspace |
| **Y** | next layer: `abc`, `ABC`, `#+=`, `fn` (F1 to F12, Insert, Delete, Home, End, Page up and down, the arrows) |
| **Start** | Enter |
| **Select** | moves the keyboard to the top or the bottom of the screen (so the prompt's cursor is not under it) |
| **B**, **R3** | close it |
| L1, L2, R2, R1 | still Alt, Shift, Ctrl and "increase", so L2 held types a capital; **L1 + R1** closes it (and opens the menu when nothing shows, below) |
| left stick | paused (the pointer stays where it was) |

The last row is the same in every layer: Esc, Tab, Ctl, Alt, Sft, Space, Space, Bks, Ent, Ent (**B closes the keyboard, so Esc is a key on it**). Ctl, Alt and Sft
are pressed with A and stay down **for the next key only** (shown green); pressing one again lets it go. `\`, `:` and the other DOS path characters are on the
`abc` layer. Select and Start held 2 s still end the session, as before.

Differences from r3i6nos's mapping: B closes the keyboard rather than being Esc; Start is Enter and Select moves the keyboard (the mapping's Wi-Fi password
entry uses Select to show the text and Start to accept, which a DOS program has no use for); L3 is still the left mouse button (the mouse is always on).
`r3i6nos-pad.txt` can name `osk` for any button. **L1 + R1 is no longer F10** (see the next section: the menu has "Send F10 to the program"). The keyboard's logic is `r3_osk.h` (no SDL; `tests/test_dos_osk.sh`, 43 checks, passes on the host); the drawing
uses DOSBox's own 8x8 font and sits in `r3_pad.cpp`, called just before each frame is shown and, when only the keyboard changed, by `r3_repaint` in `sdlmain.cpp`
(`pad.patch`). **Compiled 2026-12-09 with the image's cross compiler (both files, no warnings); not run in DOSBox or on a unit, so how it looks on the 640x480
panel and how it feels are untested.**

## The menu and the keymaps (written 2026-12-09, asked by the maintainer)

**L1 + R1 opens a menu over the picture**, in any program and at the prompt (r3i6nos's mapping: the main menu; here a short one, since a DOS program is not an
r3i6nos app and has no About, theme or reports): **Keymap**, **Send F10 to the program** (what L1 + R1 used to send, for ansiapps' programs whose menu is F10),
**On-screen keyboard**, **Resume**. D-pad or right stick and A choose, B or L1 + R1 close. Select + Start held 2 s still leave.

**The Keymap page** lists the ten remappable buttons (Up, Down, Left, Right, A, B, X, Y, Select, Start) and what each sends **for the program that is running**.
A on a row opens the on-screen keyboard to **choose its key** (A picks the cell, B cancels; the `fn` layer also has the mouse's three buttons and "Nothing"). **X** puts
the row back, **Y twice** (asked first) puts every row back, **B** goes back to the menu. A row you changed has a `*`. The system's buttons (L1, R1, L2, R2, L3, R3, Fn) are
not listed: they are the mapping's modifiers, toggles and chords. A key chosen with Shift on the keyboard (`:`) binds the key only (`;`), as a button sends one key.

**Where it is kept, and how a program is told from another.** `DOS/DOSDATA/KEYMAPS/` (D:\KEYMAPS from the prompt) on the data card when one is open, else the games card;
made by Format, by the DOS item and by the launchers. DOS's 8-character names collide (two games with a `START.EXE`; two long names with one short name), so **a keymap is
tied to the host path of the program, not its name**: DOSBox gives the path of the file it really runs (`DOS_Execute`, through the drive's own mapping, long names included), with the
card's mount point taken off so the program is the same on either card (`/DOS/GAMES/DOOM/START.EXE`; a drive that is not a folder, such as Z:, keeps its DOS path; the prompt itself is
`shell`). Each file holds **one program and says which in a line `program = <that path>`**:

```
# Pockette keymap: ... for the one program named here.
program = /DOS/GAMES/DOOM/START.EXE
a = lctrl
select = mouse-middle
```

- **Found by what it says, never by its name.** DOSBox reads the `program =` lines of the folder's `.TXT` files (case of the path ignored, as the cards do) when a program starts, and
  takes the one that names it. A file with **no `program` line belongs to no program** and is never loaded or written over; a file for another program is never touched.
- **Its name is only for people:** up to 8 letters of the program's name and 8 hex digits of its path's hash, `START-3F9A2C1B.TXT`; if that name is taken by a file for another
  program (or none), the next free one is used (`START-3F9A2C1B-2.TXT`). You may rename a file or write one by hand from a Mac: only the `program =` line counts.
- **Only what you changed** is in it (`button = key`, the words of `r3i6nos-pad.txt`: `a-z 0-9 f1-f12 esc enter space tab backspace up down left right home end pgup pgdn insert
  delete lshift lctrl lalt minus equals comma period slash backslash semicolon quote lbracket rbracket grave`, `mouse-left`, `mouse-right`, `mouse-middle`, `none`; `#` starts a comment),
  so a later release's better defaults reach the rest. Put every row back and the file is deleted (it was found by its own program line, so it is this program's).
- **Started and ended, in order.** The program in front is the last one started and not ended, so a game started by a batch file, or from another program, has its own keymap and the
  one that started it has its own again when it ends. Read when the program starts, written at once with each change.
- **Three layers, the last winning:** the built-in map (r3i6nos's mapping, the table above), **a program folder's `r3i6nos-pad.txt`** (its author's request) and **your file**. If the
  folder cannot be written (no card open, read-only), the page says **NOT SAVED** rather than keeping the change silently. The Keymap page names the program's path.
- **What would still mix two programs:** the same file at the same path, replaced by a different program (a game updated in place keeps its keymap, which is usually what you want), and
  a program that DOSBox runs from a folder through two different mounts (the host path is the same, so it is one program).

Code: `r3_keymap.h` (the buttons, the files, the layers), `r3_osk.h` (the grid and pick mode) and `r3_pad.cpp` (the menu, the page, the drawing), `pad.patch` (the
program's path from `DOS_Execute` and its end from `DOS_Terminate` in `dos_execute.cpp`; the frame hook in `sdlmain.cpp`); the launchers pass `R3I6NOS_KEYMAPS`. `tests/test_dos_osk.sh` (98 checks: the keymap layers, saving and reading
back, reset, names, which file belongs to which program, collisions of names and of paths, the keyboard's pick mode) and `tests/test_dos_check.sh` and `tests/test_cards.sh` (the folder) pass. **Compiled 2026-12-09 with the image's cross compiler, no warnings;
not run in DOSBox or on a unit: the drawing, the menu's feel, that `DOS_Execute`'s path is the host path described above for a game started from the Games list, from a batch file and at the prompt (and that no
started program is left without its end), and that the card takes the writes are all untested.**

## Running it
`pockette-run-dos <folder or program>` is r3i6nos's launcher with Pockette's paths (a bash script; the image has carried `bash` since 2026-12-07, before which the launcher could not start). The folder is the program's `C:`; `r3i6nos-run.txt`, `r3i6nos-dos.conf` and `r3i6nos-pad.txt` in it work as in r3i6nos. DOS programs live on the games card, which the image mounts at `/roms`
(exFAT, partition 3), in `/roms/DOS/`. Select and Start held for two seconds leave.

**IO Checker for DOS** (ansiapps-dos, closed source and free; **0.6.0 or later**, see below) is **not in the image**: copy its folder to `EASYROMS/DOS/IOCHECK/` on the games card from a Mac.
Its sound loads (UltraSound 14, 24 and 32 voices, FM 9 and 18, 32 + 18 together, plus PCM: 51 voices at most) report "kept up" or not; r3i6nos's figures on the unit are the baseline below.

## The DOS check: IO Checker's self-run on each GPU driver (written 2026-12-07)

`pockette-dos-check` (the menu's *DOS IO Check*) runs IO Checker for DOS by itself (`IOCHECK /A`, its self-run: graphics, timing and the seven
sound loads, no input needed) through `pockette-run-dos`, once on Panfrost and once on Arm's Mali driver when it is on the card
(`GPU-SWITCH.md`), then puts back the driver that ran before. Figures go to `dos-check-N.txt` in the unit's folder, with each run's
`IOCHECK.TXT` and DOSBox log in `dos-check-N/`:

- for each driver: finished or not and how long (each run stopped at 600 s), the busiest threads' share of a core and the whole process's, peak memory (both wrong in every report before 2026-12-10: system time only, and "not seen"), the battery's
  mean draw, the GPU clock, the CPU clock (mean and lowest: lower than asked means it throttled), the heat at the start and its peak, sound
  underruns in DOSBox's log, the renderer line;
- for each sound load: IO Checker's clock against real time and its frames a second, **kept** at 97 % or more (r3i6nos's reading), and how
  many loads kept up on each driver.

**Use IO Checker 0.6.0 or later.** Its sound loads play one chord (A major, whole multiples of 110 Hz), so a fault can be heard against a clean
sound; the released 0.4.1 plays every semitone at once, which sounds like noise by itself and hides crackles (the maintainer's ear on the unit,
2026-12-06). 0.7.0 ran its self-run under mididos in a container (2026-12-10), same report format; the chord loads have been heard on an iPad,
not yet on an R36S.

IO Checker is not in the image: copy the `IOCHECK` folder of its `-dosbox.zip` to `DOS/` on the games card (or to `pockette/dos/` on
BOOT). It plays its sound loads aloud. The DOSBox thread does the emulation on one core whichever driver runs; what the driver changes is the
picture's upload and present, and with it the time left for the emulation. `tests/test_dos_check.sh` (18 checks, dash and bash) runs the real
launcher and switch with a fake DOSBox (28 checks since the Clock check); the check itself has run on the unit three times (`dos-check-1` to `-3`,
figures below).

**At each CPU top clock** (2026-12-08, `CLOCK.md`): `--mhz "1296 1416 1512"` (or `--mhz tops`, every clock from 1296 up that the kernel offers)
runs it once a clock, lowest first, cooling down between them, each run labelled `panfrost@1416` and so on, with a narrow table for the menu's
*Clock check*. Without `--mhz` it runs at the game clock (`pockette/game-mhz.txt`), as games do. Not yet run on a unit.

## mididos, the only engine (written 2026-12-10, the only one since 2026-12-12)

On the unit mididos kept 9 of 9 sound loads against Staging's 4 and sounded much better (`dos-check-8`, `dos-check-9`: 5 of 9 against 9 of 9, 2.54 W against 2.34, 77 C against 68);
that is why it became the default on 2026-12-10 and then the only engine. `pockette-dos-check` runs IO Checker's self-run with it and keeps its own figures for tuning
(`dos-check-N/<run>-stats/run.txt`, `DOS-TUNING.md`). `pockette-run-dos <folder>` runs any program; there is no other engine to ask for (the folder file `pockette-engine.txt` and
`POCKETTE_DOS_ENGINE` are gone).

**While DOS starts** (2026-12-14): on a unit LAUNCHER took about 15 s to show, black meanwhile (mididos's figures began 18.7 s after it
started). `pockette-run-dos` now draws a big screen (`stage.sh`: STARTING and the program's name, the sweep, the time, the ping) on the console
until mididos logs its first picture, then writes `first picture: N s after mididos started` in `launcher.txt`. mididos takes the display when
its window opens, so whatever is still black after that is mididos's (asked of it). `POCKETTE_DOS_SPLASH=0` leaves the screen out (the DOS IO
Check does). **On a unit (2026-12-14):** the screen showed only briefly, in the top-left corner (it took the size of its own input, not of
the console it draws on: fixed, and `launcher.txt` now says the console's size), then black until LAUNCHER: `first picture: 19 s after mididos
started`. So mididos's window opens at once and stays black for most of the wait: mididos's to fill (asked of it).

**Its built-in General MIDI synthesizer** (mididos 0.3.0, in the image since 2026-12-14, asked by mididos on the maintainer's decisions there):
what a DOS program sends to MIDI plays with nothing plugged in, through Neumetik MIDI and the one sound bank mididos ships, Fluid (R3) GM
(`/usr/share/mididos/FluidR3_GM.sf2`, 148 MB, MIT; its licence with mididos's in the licences folder). A USB MIDI device plugged in takes
over. The package builds it with `SYNTH=1` (Rust from Buildroot's host toolchain, offline) and takes the bank from Debian's source package at
the hash mididos pins; the graphics image's budget went up 154 MB for it (`PACKAGES.md`). At each DOS start the bank is read on a
low-priority thread: 152 MB of RAM and about 2.3 s of card reading (mididos's estimates). **Not run on a unit:** the first session reads
`engine.log`'s `sound bank` and `built-in synthesizer:` lines, and times `mididos-level` on a General MIDI song for the synth's cost.
Since mididos 0.7.0 (in the image 2026-12-30) the synth is about 2 dB louder and a limiter takes the place of clipping, with all sound 2 ms later; `engine.log` ends with a `limiter:` line.

**Not run on a unit since the removal.**

## The engine runs flat out (decided by the maintainer 2026-12-10)

`pockette-run-dos` (so the DOS prompt, every program from the DOS list and the manual IO Checker) does three things before DOSBox starts and
undoes them when it ends: **Panfrost** (`pockette-gpu use panfrost` if Arm's driver ran; the caller's libmali library path is dropped); the **performance
governor at the top CPU clock** the kernel offers and allows (`pk_clock_top`: 1416 MHz with boost; the *CPU speed for games* setting does not
apply to DOS, `POCKETTE_DOS_MHZ` names another); and the **DDR at the top of its table** within the driver's cap (`pk_ddr_top`: 528 MHz; the
governor is already performance, `min_freq` is raised too; 666 MHz stays behind the cap until 528 is proven on a unit, `MEMORY-CLOCK.md`). Without a
memory clock driver it says so and the DDR stays as the loader set it. `POCKETTE_DOS_PERF=keep` leaves all three: `pockette-dos-check` sets
the clock and the driver for each of its runs itself. `tests/test_dos_check.sh` covers it with a fake cpufreq, devfreq and driver. **Not run on a unit.**

Nothing here starts a test: the menu's checks start on A. To use IO Checker by hand, run it from the DOS prompt.

## The DOS item: a DOS prompt (written 2026-12-09, asked by the maintainer)

**Since 2026-12-10 an image with LAUNCHER opens that instead, and the prompt is inside it (`DOS-LAUNCHER.md`).**

The menu's **DOS** opens a DOS prompt with **every setting the DOS IO Check runs with**, by the same path: `pockette-dos-shell` runs
`pockette-run-game dosshell C D`, which runs `pockette-run-dos --shell C D`. So it gets the runtime's DOSBox settings above (S3 SVGA, 16 MB, the
dynamic core at 8000 cycles, SB16 with the fast OPL, UltraSound, the printer-port DAC, long file names, changed rows only uploaded, the pad as keys
and mouse, the sound thread at real-time priority) and the run's (the performance governor at the game clock, `pockette/game-mhz.txt`, put back
after; the GPU driver chosen; Select and Start held 2 s to leave; a log, `runtime-dosshell.log`, in the unit's folder).

- **C:** is `DOS/DOSBOOT` and **D:** is `DOS/DOSDATA`, on the **data card** when one is open and writable (`DATA-CARD.md`), else on the games card.
  Both are made if missing. The menu says which card before it starts.
- **A program started from the Games list or LAUNCHER has the same `D:`** (since 2026-12-11), so what it keeps there is in one place however
  it is started. Not when a batch file or `r3i6nos-dos.conf` in its folder has `mount d` or `imgmount d` (a CD game): the letter is left to it.
- `C:\AUTOEXEC.BAT` is run if there, so DOSBOOT behaves like a boot drive; a `r3i6nos-dos.conf` there replaces runtime settings (`[cpu] cycles`)
  and a `r3i6nos-pad.txt` remaps the pad, as in a program's folder. `EXIT` at the prompt leaves.
- **No USB keyboard is needed:** the pad's buttons are keys (Enter, Esc, arrows, ...), its left stick the mouse, and **R3** (the right stick's press)
  opens the on-screen keyboard (next section). A USB keyboard on the OTG port still types.

`tests/test_dos_check.sh` checks the configuration DOSBox is given (C: and D:, AUTOEXEC.BAT, no `exit`, the runtime's settings, DOSBOOT's own
conf after them) with a fake DOSBox; `tests/test_cards.sh` checks which card the folders go on. **Not run on a unit.**

## Baseline (r3i6nos, one unit, 2026-12-06; Pockette has none yet)
Up to 50 voices kept up (97 percent), 91 percent with PCM added, 84 and 80 percent with the speaker and the printer-port DAC; one thread at 82 to 99 percent of a core; peak memory about 190 MB; power 1.7 to 1.8 W while a program runs (stock kernel, the Mali blob).
Pockette uses Panfrost, not the blob, so the picture path and these figures can differ: **to measure**.

## Costs and caveats
- **Graphics stack:** SDL2 on KMS needs Mesa. Buildroot 2026.02.3's Mesa requires LLVM for Panfrost (a long host build and a large LLVM on the target), which is against the bare-bones rule; a Mesa without target LLVM is a follow-up (roadmap).
- **Sound:** the speaker on this board needs the headphone charge pump (`R36S-AUDIO.md`); **the speaker was still silent for short sounds in the latest tests, so use headphones for the IO Check until that is solved.**
- Licences: mididos and DOSBox Pure GPL-2.0-or-later; r3i6nos's launcher MIT; the libraries from Buildroot keep theirs (`make legal-info`).

## Cores, to try (2026-12-11)

With an empty file `pockette/dos-pin-cores` on BOOT, the emulator runs on cores 1 to 3 (`taskset`) and every interrupt that can move goes to
core 0, put back when it ends. **Whether it helps has not been measured**: run *DOS IO Check* with and without the file and compare the
loads kept up and the underruns. Off unless the file is there.
