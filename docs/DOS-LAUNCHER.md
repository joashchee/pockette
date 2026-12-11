# LAUNCHER: the DOS item (written 2026-12-10)

**LAUNCHER** is ansiapps' DOS program launcher (closed source, free): a DOS program with a text-mode screen, worked with the pad. When the
image has it, the menu's **DOS** goes straight into it. An image built without it opens the DOS prompt as before (`DOS-RUNTIME.md`).

**Not run on a unit.** The whole loop has run under mididos in a container on a Mac, pressing pad buttons by script: add a program from a
folder with a long name, set its speed, run it, come back, leave. No image has been built with it.

## What it does

| In the list | Button |
|---|---|
| run the program | A |
| its options | Y |
| add a program (a file browser over the games card and the data card) | X |
| the next group of programs | Left, Right |
| menu: groups, DOS prompt, about | Start |
| back to Pockette's menu | B |

- **Groups** (categories) are made, renamed and deleted by the person; a program is in one or none.
- **Options for each program:** speed (cycles), memory, video card, DOS engine, words after its name, and what each pad button types
  (every button but R1 and R3).
- **Text** (names) is typed on an on-screen keyboard worked with the pad; a USB keyboard types too.
- In a program, **Select and Start held 2 s** come back to LAUNCHER.
- The file chosen must have a DOS name (8 characters, no spaces, `.EXE`, `.COM` or `.BAT`); folder names may be long.

## How it works

LAUNCHER cannot give a program its own emulator settings from inside the emulator. So it writes a request and ends, and
`pockette-dos-launcher` starts the program (through `pockette-run-game`, the program's folder as `C:`, as from the Games list), then starts
LAUNCHER again. It leaves when LAUNCHER ends with no request. Each start of a program therefore costs one start of the emulator, and going
back costs another (**how long on a unit: not measured**).

- LAUNCHER's drives: `C:` itself (a copy in `/tmp`), `D:` `DOS/DOSDATA`, `E:` the games card, `F:` the data card when open.
- A program it starts has `C:` (its folder) and `D:` (`DOS/DOSDATA`), unless the folder mounts a `D:` itself (`DOS-RUNTIME.md`).
- Its list: `DOS/DOSDATA/LAUNCHER/LAUNCHER.INI` (data card when one is open, else the games card). A list on one card is not seen when
  DOSDATA moves to the other.
- The request: `RUN.REQ` beside it, `name=value` lines (`what`, `card`, `folder`, `program`, `args`, `speed`, `memory`, `video`, `engine`,
  `key=button=key`). Every value is checked against a list before use. What went wrong goes back as `ERROR.TXT`, which LAUNCHER shows as an
  error that stays until a button is pressed.
- Settings reach the emulator as `POCKETTE_DOS_CYCLES`, `_MEMSIZE`, `_MACHINE`, `_ENGINE` and `_PAD` (`pockette-run-dos`). They win over a
  program folder's `r3i6nos-dos.conf` and `r3i6nos-pad.txt`. A keymap made inside the program (L1 + R1, Keymap) wins over LAUNCHER's buttons.

## Building it in

`image/build.sh --config dos --launcher DIR`, where `DIR` holds `LAUNCHER.EXE` and its notices (`LICENCES.TXT`, `DOS32A.TXT`,
`WATCOM.TXT`, the font's `MIT.TXT` or `OFL.TXT`, `README.TXT`) as its own build makes them. They go to `/usr/share/pockette/dos/LAUNCHER/`. Never committed here.
**Releases carry it, as a binary only** (decided by the maintainer 2026-12-10): build a release image with `--launcher`.

## Tests

`tests/test_dos_launcher.sh` (the real scripts, a fake emulator): drives, settings and buttons reaching the emulator, the loop, the prompt,
batch files, errors, a request that tries to leave the card. LAUNCHER's own tests are in its own repository.
