# The runtimes: parity with r3i6nos (written 2026-12-08)

**Decided by the maintainer, 2026-12-08: Pockette ships every runtime r3i6nos ships, and parity is non-negotiable; where that costs more
space than bare bones allows, the space is allowed** (`PACKAGES.md`, the graphics image's budget). Read from r3i6nos's `docs/RUNTIMES.md`,
`docs/DOS-APPS.md`, `scripts/build_love.sh`, `tools/runtimes/*/runtime.conf`, `menu/scan.lua` and `overlay/usr/local/bin/run_app.sh`.

**Status (2026-12-08): built into the graphics image (`image/build.sh --config dos`, 451.0 MB of its 480 MB budget). In the built root
(`tests/test_runtimes_image.sh`, a chroot in the build container): every runtime's programs and libraries resolve, LÖVE 11.5 and 12.0,
Solarus, AGS (engine 3.6.3.17, built from source), Godot (3.6.stable.frt), Pyxel 2.2.8 on Python 3.14.5 and DOSBox Staging 0.81.2 start and say their version,
and Ren'Py compiles the benchmark game's script. The benchmark games ran on real engines in Docker (below). Nothing here has run on a unit.**

## What is in the image

| Runtime | Version | How Pockette gets it | Where | Licence | Card folder |
|---|---|---|---|---|---|
| LÖVE | 11.5 | **built from source** (the release tarball r3i6nos pins, same hash), LuaJIT | `/usr/lib/love-11.5/` | Zlib | `Love 11.5/` |
| LÖVE | 12.0 | **built from source** (love2d/love `def2451`, the commit r3i6nos pins), LuaJIT, SDL 3.4.20 | `/usr/lib/love-12.0/` | Zlib | `Love 12.0/` |
| Solarus | 1.6.5 | **built from source** (Buildroot's package, copied to use our LuaJIT), OpenGL ES | `/usr/bin/solarus-run` | GPL-3.0 | `Solarus/` |
| DOS (DOSBox Staging) | 0.81.2 + r3i6nos's changes | **built from source** (`DOS-RUNTIME.md`) | `/usr/bin/dosbox` | GPL-2.0+ | `DOS/` |
| AGS engine | 3.6.3.17 | **built from source** (AGS's release source, OpenGL ES 2, our patch; below) | `/usr/lib/pockette-runtimes/ags/` | Artistic-2.0 | `AGS/` |
| Godot player (FRT) | 3.6 | PortMaster's aarch64 build, as r3i6nos | `/usr/lib/pockette-runtimes/godot/` | MIT | `Godot/` |
| Ren'Py | 8.3.4 | PortMaster's aarch64 build (its own Python inside), as r3i6nos; `lib/python3.9` dropped as r3i6nos does | `/usr/lib/pockette-runtimes/renpy/` | MIT, LGPL-2.1+ and Zlib parts | `Renpy/` |
| Pyxel | 2.2.8 | the wheel from PortMaster's runtime, as r3i6nos; runs on the image's Python 3.14 (Buildroot, compiled files only) | `/usr/lib/pockette-runtimes/pyxel/` | MIT | `Pyxel/` |

Beside them: **r3i6nos's LÖVE theme** (its Lua files and ANSIapps Mono's tables, MIT) in `/usr/share/pockette/theme`, with
`/opt/loveos/theme` pointing there, so a LÖVE app made for r3i6nos finds it (copied by `tools/sync-r3i6nos-theme.sh`, never edited here;
`SOURCE.txt` has the commit and each file's hash, and `tests/test_runtimes.sh` checks them).

**Built from source, or taken as r3i6nos takes it.** Pockette's rule is that Buildroot builds the image from source. LÖVE, Solarus, SDL3 and
LuaJIT are, and AGS since 2026-12-08 (below); Godot (FRT), Ren'Py and Pyxel are PortMaster's pinned binaries, exactly the files r3i6nos
runs, because building them is days each (Ren'Py's own build system builds its Python and libraries; FRT is a Godot 3 platform built with
SCons; Pyxel is Rust through maturin). Each is a roadmap item.

**AGS 3.6.3.17 from source (2026-12-08).** PortMaster's engine (r3i6nos's pin, "Engine version 3.6.3.0") is a pre-release that loads game
data up to format 3060300 and refuses 3060316, which the released AGS 3.6.3 Editor and tools write: every game made with current AGS failed
on it. An AGS engine loads every older format, so ours runs old and new games. `ags-pockette` builds AGS's release source tarball
(`ags_3.6.3.17_source.tar.xz`, SHA-256 `03d8b0d2...`) with Buildroot's compiler for the Cortex-A35, `-O2` and link-time optimisation; on
the image's SDL2, Ogg, Vorbis and Theora; SDL_sound at the commit AGS's CMake pins (a pinned extra download, since Buildroot builds
offline); AGS's own bundled libraries linked in. **OpenGL ES 2:** AGS's Linux build asks for desktop OpenGL 2.1, which the image does not
have; AGS already has an ES 2 path for Android and the web, and `0001-opengl-es2-on-linux.patch` lets a Linux build choose it (the
`AGS_OPENGL_ES2` switch, and an ES context asked of SDL). Checked: the same source and patch built in Debian 12 arm64 play AGS's
`auto-test` game (below) to the end, 1093 of 1098 tests passing (PortMaster's engine: 1084) on the software renderer and on OpenGL ES 3.2
(Mesa's llvmpipe); in the built image the engine resolves its libraries and says `Engine version 3.6.3.17, 64-bit LE`. The image's SDL2 has
only the KMS display driver, so the image's own binary cannot draw in a container: **not yet run on a unit.** `pockette-run-ags` still
starts games on the software renderer (OpenGL ES with `--gfxdriver ogl`, untried on the unit). Like PortMaster's, it exits 0 when it
cannot load a game or start SDL. Their source and licence are in `NOTICE` and in each
runtime's `NOTICE.pockette`; the LGPL parts of Ren'Py need their source with a release (`SOURCE-OFFER.md`).

**Why our own LuaJIT and Solarus packages:** Buildroot's `luajit` refuses an arm64 build machine (its `Config.in` wants x86, for `-m32`
on 32-bit targets), and our builds run in Colima on Apple silicon. For an arm64 target the host compiler already has the right bitness, so
`luajit-pockette` builds Buildroot's own pinned commit the way Buildroot does. Buildroot's `solarus` then falls back to the `lua` package,
so `solarus-pockette` is its copy, tied to our LuaJIT. LuaJIT's GC64 mode (the arm64 default) has 64-bit light userdata, so the "bad
light userdata pointer" panic r3i6nos saw with PortMaster's older LuaJIT does not apply to ours.

## Running a game

- **The games** are found where r3i6nos looks, by r3i6nos's rules (`menu/scan.lua`): `Love 11.5/` and `Love 12.0/` (a `.love` file or a
  folder with `main.lua`), `Pyxel/` (a folder with `main.py` or a `.pyxapp`), `Renpy/` (a folder with a non-empty `game/`), `Solarus/`
  (`data/quest.dat`, `data.solarus` or `data.solarus.zip`), `AGS/` (`ac2game.dat`, `.ags` or `.exe`), `DOS/` (a program or a folder with one,
  or `r3i6nos-run.txt`), `Godot/` (a `.pck` or a folder with one), on the games card (`/roms`), then in the image's built-in games
  (`/usr/share/pockette/games`). A card game of the same folder and name replaces a built-in one. `pockette-games` lists them.
- **The menu's Games** lists them by title with the runtime beside each, following r3i6nos's list rule (`R3I6NOS-ANSIAPPS-THEME.md`,
  "List dialogs"): Up and Down select and wrap, **R1 held** with Up or Down turns a page and with Left or Right goes to the first or last,
  A starts, B goes back, Y says more (runtime, path, saves, the last run's log). `Page x/y` shows when there is more than a page. A splash
  ("Starting ... with ...") shows at once; an error stays on screen until a button, with the log's last lines.
- **`pockette-run-game TYPE PATH`** (r3i6nos's `run_app.sh` for Pockette) gives every runtime: SDL on KMS/DRM and ALSA, the pad mapped for
  SDL, the GPU driver chosen with `pockette-gpu` (`GPU-SWITCH.md`), the theme, saves in `pockette/saves/<type>/` on the games card (the root
  is read-only), Mesa's cache in `/tmp`. The game runs in its own process group; its output and its state every 5 s for two minutes
  (`R` running, `S` waiting, `D` stuck in the kernel) go to `runtime-<type>.log` in the unit's folder on BOOT, as r3i6nos logs them.
- **Leaving a game: Select and Start held together for 2 seconds** (`pockette-quit`, r3i6nos's `r3i6nos-portquit` in shell with `evtest`):
  SIGTERM to the group, SIGKILL 2 s later. r3i6nos's input mapping (`r3i6nos-mapping.md`) keeps this as the exit of third-party games,
  which never see its map. The menu then drops the presses the game queued.
- **Each runtime's own command** is r3i6nos's with Pockette's paths: `pockette-run-love 115|120`, `pockette-run-pyxel`, `-renpy`,
  `-solarus`, `-ags` (software renderer unless `--gfxdriver` is given), `-godot` (`--video-driver GLES2` unless given), `-dos`.

## The pad (r3i6nos's input mapping on the mainline kernel)

r3i6nos's mapping gives the roles: **A accepts, B goes back**, X and Y, L1 R1 L2 R2, Select, Start, Fn (SDL's `guide`), L3 and R3, the D-pad
as four buttons, the left stick and the right stick. r3i6nos hands SDL a mapping measured on the stock 4.4 kernel; **the mainline driver
numbers the buttons differently** (by evdev code: B 0, A 1, X 2, Y 3, L1 to R2 4 to 7, Select 8, Start 9, Fn 10, L3 11, R3 12, D-pad 13 to
16), so `pockette-games --pad` works SDL's numbers out from the pad's own capability bitmaps in sysfs, the way SDL counts them, and
`pockette-run-game` gives the result as `SDL_GAMECONTROLLERCONFIG` (GUID with a zero CRC, which SDL 2 and 3 fall back to). Games that use
SDL's gamepad API (most LÖVE, Godot, Ren'Py and Pyxel games) get the right buttons. Tested against a fake mainline pad; **not yet seen
in a running game on a unit.**

**Gap: r3i6nos's own LÖVE apps read raw button numbers** (the theme's `T.PAD` and `r3i6nos_input.lua`: D-pad 9 to 12, Select 13, Start 14,
the stock numbering), so on Pockette their D-pad, Select, Start, Fn, L3 and R3 are wrong (buttons 1 to 8 match). The fix belongs in the
theme, which Pockette never edits: read `R3I6NOS_PAD_LAYOUT=mainline` (already set by `pockette-run-game`, as r3i6nos's DOSBox pad code
does) and use the mainline numbers. Asked of r3i6nos; a roadmap blocker.

## The benchmark games

Every runtime has a test game that runs by itself and writes a benchmark log: **`Pockette_Bench`**, in `tools/runtimes/games/` laid out as
on the card (`Love 11.5/`, `Love 12.0/`, `Pyxel/`, `Renpy/`, `Solarus/`, `Godot/Pockette_Bench.pck`, `DOS/`). Original, public domain
(CC0). They are built into the graphics image (about 110 KB) with r3i6nos's own samples beside them (`Hello_*`, CC0, same maintainer, and
r3i6nos's DOS `Pad_Test`), so they need nothing on the card.

- **What a game does:** four phases of moving squares, 0, 200, 1000 and 3000 (DOS: boxes in mode 13h, 0, 50, 200 and 800, and a 1 s CPU
  loop), `POCKETTE_BENCH_SECONDS` each (default 5), then it quits by itself (Escape, or Select and Start held, ends it early; what was
  measured is still written).
- **What it writes** ("pockette runtime bench 1"): the runtime and engine version, the OS and kernel, the device model, the renderer
  the engine reports, the screen, the time from the process's start to its first frame, then for each phase the frames, seconds, frames a
  second, frame time p50, p95, p99 and max, and late frames (over 1.5 sixtieths), then resident memory and CPU seconds. Where it goes:
  `POCKETTE_BENCH_OUT` when set; else the engine's save folder (or beside the game), and always standard output, so a run on r3i6nos or a
  desktop logs too. The DOS program cannot see the environment: it writes `BENCH.TXT` in its folder and the launcher takes it.
- **What the launcher adds:** `pockette-run-game` names `bench-<type>-N.txt` in the unit's folder for every run, samples the battery's
  current and voltage, cpu0's clock, zone 0's temperature and the GPU's clock every second while the game runs, and appends a
  `== system` section: image, kernel, unit, GPU driver, governor, exit, mean battery watts (meaningless with the charger in), the clock
  range, the hottest reading, and **`gpu_used`: the driver the game really drew with**, from what the game's processes hold in the first
  seconds (until a GPU device is open, then no more): `/dev/mali0` and libmali are Arm's driver, Panfrost's render node and Mesa's
  `libgallium` are Panfrost (the image's Mesa has no other Gallium driver). `mali` or `panfrost` with what was seen; `none` when no GPU device
  was opened (software drawing: AGS, or a game that never made a GL context); `MISMATCH` when it is not the driver that was loaded, or both.
  This is what makes a figure trustworthy as "Mali" or "Panfrost": a game that silently fell back to Mesa under Arm's driver says so. Where
  the engine logs its GL renderer (Solarus: its Lua side cannot read it), that line is copied in as `engine_renderer`.
- **The Runtime check** (menu: *Checks and reports*, or `pockette-runtime-check [--seconds N] [--drivers both|current|panfrost|mali]
  [TYPE...]`) runs the benchmark game of every runtime in turn, unattended, **on Panfrost and then on Arm's driver** when it is on the card and
  checked (`--drivers both`, the default; Panfrost only otherwise, and the file says why), then puts back the driver that ran before (about
  four minutes a driver). It writes `runtime-check-N.txt` in the unit's folder (format "pockette runtime check 2"): each runtime under each
  driver PASS (it finished its four phases), FAIL (with the log's tail; the run's log kept as `runtime-<type>-check-N-<driver>.log`) or SKIP
  (no benchmark game: AGS), its phases, `gpu_used` and power; a switch that fails is said and the other driver's runs still go. Then **every
  phase as a tab-separated row** (driver, runtime, objects, fps, frame time p50 p95 p99 max, late frames, battery W, hottest, what drew) for
  comparisons and tuning, a summary per driver, and **Arm's driver against Panfrost** side by side (fps per phase and the difference in
  percent, then watts and heat per runtime). Each game's own file is `bench-<type>-check-N-<driver>.txt`.
- **AGS has no benchmark game yet** (looked into 2026-12-08). AGS's own **`auto-test`** game (github.com/adventuregamestudio/ags-test-games,
  MIT, its assets CC0 by the repository's rule; built releases, e.g. v0.5.15 `ags3-auto-test-3.6.1.zip`, SHA-256
  `cf34239de2761f0fb5d0d86160f2727f210039ad0d969b9ef11bc4beab2e8543`) runs on the image's engine (PortMaster's, "Engine version 3.6.3.0")
  in Docker arm64: it plays by itself, writes `agstest.tap` and quits; 1084 of 1098 tests pass on the software renderer and on OpenGL ES
  (Mesa's llvmpipe), about 14 s each, and 1093 on our 3.6.3.17 build (about 20 s); under OpenGL the engine logs the GL renderer. It is a
  correctness test, not a frame-rate one.
  **A benchmark game of our own** can start from that project (MIT) and be built without Windows: AGS's command-line tools (`agsbuild` on
  master, the compiler and packers in v3.6.3.17) build in Docker and pack a game that our 3.6.3.17 engine loads and starts. Two things
  found on the way: `agsbuild` looks for fonts as `agsfnt0.wfn` (lower case; a project made on Windows has `AGSFNT0.WFN`), and the
  auto-test project rebuilt this way stops in its character tests (it was made for the 3.6.1 Editor; a project written for 3.6.3 is the
  way). The engine exits 0 when it refuses a game, so only the bench file says whether it ran.
  Other candidates: the AGS wiki's "open source" games state no licence (source "to learn from"), and AGSQuest (the community demo) has
  0BSD scripts but CC BY-NC-ND art: neither is for the image.
- **Run on real engines (2026-12-08, `tests/test_runtime_games.sh`):** Debian 12 arm64 in Docker, a virtual X display, Mesa's software GL,
  1 s phases. **Pass:** LÖVE (Debian's 11.4 standing in for 11.5), Pyxel 2.2.8, Ren'Py 8.3.4, Godot 3.6 (FRT), DOS (Debian's DOSBox 0.74
  standing in for DOSBox Staging). **Skip:** Solarus, because PortMaster's build carries the old LuaJIT that panics on Docker's 48-bit
  address space (the image's own Solarus has our LuaJIT). **Not run anywhere:** LÖVE 12 (Debian 12 has no SDL3), AGS (no game). These
  figures are a desktop's software renderer, not the R36S: they prove the games run and log, nothing about speed.

## For the corpus

The maintainer's shared test corpus (local, never published) had no game for any runtime (read 2026-12-08). Another of the maintainer's
projects is the only one that writes it, so these games are offered to it from `tools/runtimes/games/`: one working game a runtime (the
benchmark games and r3i6nos's samples); AGS still needs one.

## Not done, and untested

- Nothing here has run on a unit: no runtime has drawn on the panel, played a sound, read the pad or been timed on an R36S.
- Panfrost under each runtime: LÖVE and Godot ask for OpenGL ES 2 or 3, Ren'Py and Solarus for GLES 2, Pyxel draws with OpenGL ES through
  SDL, DOS through SDL's `opengles2` renderer, AGS in software. Arm's driver through `pockette-gpu` is offered to all of them; the Runtime check
  runs each on both drivers and `gpu_used` says which one drew (tested against fakes only, 2026-12-08); not yet run on a unit with the sound fix.
- No engine of the image has drawn a frame anywhere: the build container has no GL, so the in-image check stops at versions and
  Ren'Py's compile. LÖVE 12's bundled libraries are built into `liblove` (its install step copies only `love` and `liblove`); Solarus 1.6.5
  needs `GLM_ENABLE_EXPERIMENTAL` with Buildroot's GLM 1.0.
- Ren'Py's first start of a game compiles its scripts (25.7 s for one line on r3i6nos's unit).
