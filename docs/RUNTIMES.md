# The runtimes (written 2026-12-08)

## In the image, or a package (decided by the maintainer 2026-12-17)

**In the image:** LÖVE 11.5, LÖVE 12.0 and DOS. **Opt-in packages:** Solarus, AGS, Godot, Ren'Py and Pyxel, as `r36s-runtime-<name>.deb`.
To install one, copy it to `pockette/install/` on a card and choose *Settings > Install apps from card* (`APPS.md`; it needs the data
partition). Its built-in benchmark game comes with it. A package is made by the image's own build (`board/r36s/split-runtimes.sh`, from the
same compile, into `build-out/runtimes/`), so use the packages of the image you run. Their libraries stay in the image. This replaces the
parity decision below; what follows about where each runtime sits in "the image" means its package for those five. Not run on a unit.

*Earlier, replaced on 2026-12-17:*

**Decided by the maintainer, 2026-12-08: Pockette ships every runtime r3i6nos ships, and parity is non-negotiable; where that costs more
space than bare bones allows, the space is allowed** (`PACKAGES.md`, the graphics image's budget). Read from r3i6nos's `docs/RUNTIMES.md`,
`docs/DOS-APPS.md`, `scripts/build_love.sh`, `tools/runtimes/*/runtime.conf`, `menu/scan.lua` and `overlay/usr/local/bin/run_app.sh`.

**Status (2026-12-08): built into the graphics image (`image/build.sh --config dos`, 452.3 MB of its 480 MB budget). In the built root
(`tests/test_runtimes_image.sh`, a chroot in the build container): every runtime's programs and libraries resolve, LÖVE 11.5 and 12.0,
Solarus, AGS (engine 3.6.3.17, built from source), Godot (3.6.stable.frt), Pyxel 2.2.8 on Python 3.14.5 and mididos 0.2.1 start and say their version,
and Ren'Py compiles the benchmark game's script. The benchmark games ran on real engines in Docker (below). Nothing here has run on a unit.**

## What is in the image

| Runtime | Version | How Pockette gets it | Where | Licence | Card folder |
|---|---|---|---|---|---|
| LÖVE | 11.5 | **built from source** (the release tarball r3i6nos pins, same hash), LuaJIT | `/usr/lib/love-11.5/` | Zlib | `Love 11.5/` |
| LÖVE | 12.0 | **built from source** (love2d/love `def2451`, the commit r3i6nos pins), LuaJIT, SDL 3.4.20 | `/usr/lib/love-12.0/` | Zlib | `Love 12.0/` |
| Solarus | 1.6.5 | **built from source** (Buildroot's package, copied to use our LuaJIT), OpenGL ES | `/usr/bin/solarus-run` | GPL-3.0 | `Solarus/` |
| DOS (mididos, DOSBox Pure) | 0.2.1 | **built from source**, from the mididos checkout given to the build (`DOS-RUNTIME.md`) | `/usr/bin/mididos` | GPL-2.0+ | `DOS/` |
| AGS engine | 3.6.3.17 | **built from source** (AGS's release source, OpenGL ES 2, our patch; below) | `/usr/lib/pockette-runtimes/ags/` | Artistic-2.0 | `AGS/` |
| Godot player (FRT) | 3.6.3 | built from source (efornara's Godot 3 and FRT, `-mcpu=cortex-a35`) | `/usr/lib/pockette-runtimes/godot/` | MIT | `Godot/` |
| Ren'Py | 8.3.4 | built from source with renpy-build (`tools/renpy-build`): Python 3.9.10, SDL and the libraries inside `librenpython.so`; no Live2D, no Steamworks | `/usr/lib/pockette-runtimes/renpy/` | MIT, LGPL-2.1+ and Zlib parts | `Renpy/` |
| Pyxel | 2.2.8 | built from kitao/pyxel's source (Rust, maturin); runs on the image's Python 3.14 (Buildroot) | `/usr/lib/pockette-runtimes/pyxel/` | MIT | `Pyxel/` |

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
`auto-test` game (below) to the end: the 3.6.1 edition 1093 of 1098 tests passing (PortMaster's engine: 1084), the 3.6.3 edition that the
image carries 2245 of 2245, on the software renderer and on OpenGL ES 3.2 (Mesa's llvmpipe); in the built image the engine resolves its libraries and says `Engine version 3.6.3.17, 64-bit LE`. The image's SDL2 has
only the KMS display driver, so the image's own binary cannot draw in a container: **not yet run on a unit.** `pockette-run-ags` still
starts games on the software renderer (OpenGL ES with `--gfxdriver ogl`, or `POCKETTE_AGS_GFXDRIVER=ogl`; the Runtime check runs both, and
its first unit run decides the default). Like PortMaster's, it exits 0 when it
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

## The pad (the stock kernel's button numbers, since 2026-12-09)

r3i6nos's mapping gives the roles: **A accepts, B goes back**, X and Y, L1 R1 L2 R2, Select, Start, Fn (SDL's `guide`), L3 and R3, the D-pad
as four buttons, the left stick and the right stick. SDL and LÖVE number a pad's buttons by ascending evdev code, and r3i6nos's apps,
samples and `run_app.sh` mapping use the numbers the stock 4.4 kernel gives: B 0, A 1, X 2, Y 3, L1 to R2 4 to 7, D-pad 8 to 11, Select 12,
Start 13, L3 14, R3 15, Fn 16 (SDL's count; LÖVE's is one more). The stock dtb gets that order by giving Select, Start, L3, R3 and Fn the
codes `BTN_TRIGGER_HAPPY1` to `5` (704 to 708). TreeOS's dts, which our kernel started from, gave them `BTN_SELECT` to `BTN_THUMBR` (314
to 318), which sort before the D-pad, so every number after R2 moved and r3i6nos's `Hello_Love` saw D-pad up as Start (on the unit,
2026-12-09). **Our dts (patch 0004) now gives them the stock codes**, so every r3i6nos app and every game with the stock numbers built in
works unchanged; the translation layer Pockette had (`R3I6NOS_PAD_LAYOUT=mainline`, the file manager's pad patch) is gone. `pockette-games --pad`
still works SDL's mapping out from the pad's own capability bitmaps and `pockette-run-game` passes it as `SDL_GAMECONTROLLERCONFIG` (GUID
with a zero CRC, which SDL 2 and 3 fall back to): it now equals r3i6nos's. TreeOS moved away from these codes because RetroArch's and
SDL's automatic mappings do not know them; Pockette ships no RetroArch and always hands SDL its mapping. **Not yet run on a unit.**

### Ren'Py and the pad

PortMaster's Ren'Py build has its controller module switched off (`renpy/display/controller.py` is a set of no-op functions), so no gamepad
event reaches a Ren'Py game whatever SDL's mapping says (seen on the unit, 2026-12-09: the game started, showed "Narrator" and ignored every
press). `pockette-run-game` starts **`pockette-padkeys`** beside a Ren'Py game: a small program of Pockette's own (MIT, `package/pockette-padkeys`,
no library) that reads the pad and makes a virtual keyboard through `/dev/uinput`: A Enter (advance), B Escape (menu, back), X H (hide the
window), Y Tab (skip on and off), L1 Page Up (roll back), R1 Left Ctrl (skip while held), Select Page Down, Start Escape, the D-pad and the left
stick the arrows. SDL finds the new keyboard through the SDL2 patch (no udev). It stops with the game. PortMaster's own `gptokeyb` does the
same job but is GPL-2.0 binary-only here (source and its offer to chase), so it is not used. `tests/test_padkeys.sh` (in the build container,
against a recorded pad). **Not run on a unit.**

**Leaving and starting.** Select+Start ends Ren'Py with SIGKILL straight away (`POCKETTE_QUIT_SIGNAL`): on SIGTERM its stripped build opens a quit-confirm screen it lacks a piece of, and shows an exception. It compiles a game's `.rpy` files into `.rpyc` beside them, which takes 25 s and fails where the folder is read only (the built-in games); `pockette-run-renpy` then runs the game from a copy in the cache (the data partition when mounted, else `/tmp`), made once per image version, so only the first start is slow.

## The benchmark games

Every runtime has a test game that runs by itself and writes a benchmark log: **`Pockette_Bench`**, in `tools/runtimes/games/` laid out as
on the card (`Love 11.5/`, `Love 12.0/`, `Pyxel/`, `Renpy/`, `Solarus/`, `Godot/Pockette_Bench.pck`, `DOS/`, `AGS/`). Original, public domain
(CC0), but AGS's, which is MIT (below). They are built into the graphics image (about 110 KB) with r3i6nos's own samples beside them (`Hello_*`, CC0, same maintainer, and
r3i6nos's DOS `Pad_Test`), so they need nothing on the card.

- **What a game does:** four phases of moving squares, 0, 200, 1000 and 3000 (AGS: overlays; DOS: boxes in mode 13h, 0, 50, 200 and 800,
  and a 1 s CPU loop), `POCKETTE_BENCH_SECONDS` each (default 5), then it quits by itself (Escape, or Select and Start held, ends it early; what was
  measured is still written).
- **What it writes** ("pockette runtime bench 1"): the runtime and engine version, the OS and kernel, the device model, the renderer
  the engine reports, the screen, the time from the process's start to its first frame, then for each phase the frames, seconds, frames a
  second, frame time p50, p95, p99 and max, and late frames (over 1.5 sixtieths), then resident memory and CPU seconds. Where it goes:
  `POCKETTE_BENCH_OUT` when set; else the engine's save folder (or beside the game), and always standard output, so a run on r3i6nos or a
  desktop logs too. The DOS program cannot see the environment: it writes `BENCH.TXT` in its folder and the launcher takes it. Nor can an
  AGS game, which may also write only in its save folder: it reads its settings from `/tmp/pockette-bench.cfg`, which the launcher writes
  (`seconds=`, `os=`, `model=`, and `started=`, the epoch time it started the engine, for the time to the first frame), and writes
  `pockette-bench.txt` in its save folder, which the launcher takes (its DOS line ends removed). AGS's files cannot read `/proc` (they
  read by a file's length, and `/proc`'s files say 0), so its memory and CPU are the launcher's figures.
- **What the launcher adds:** `pockette-run-game` names `bench-<type>-N.txt` in the unit's folder for every run, samples the battery's
  current and voltage, cpu0's clock, zone 0's temperature and the GPU's clock every second while the game runs, and appends a
  `== system` section: image, kernel, unit, GPU driver, governor, exit, mean battery watts (meaningless with the charger in), the clock
  range, the hottest reading, the game's most resident memory and its CPU time (`game_rss_kb_max`, `game_cpu_s`: its first process,
  sampled every second), and **`gpu_used`: the driver the game really drew with**, from what the game's processes hold in the first
  seconds (until a GPU device is open, then no more): `/dev/mali0` and libmali are Arm's driver, Panfrost's render node and Mesa's
  `libgallium` are Panfrost (the image's Mesa has no other Gallium driver). `mali` or `panfrost` with what was seen; `none` when no GPU device
  was opened (software drawing: AGS on its software renderer, or a game that never made a GL context); `MISMATCH` when it is not the driver that was loaded, or both.
  This is what makes a figure trustworthy as "Mali" or "Panfrost": a game that silently fell back to Mesa under Arm's driver says so. Where
  the engine logs its GL renderer (Solarus: its Lua side cannot read it), that line is copied in as `engine_renderer`.
- **The Runtime check** (menu: *Checks and reports*, or `pockette-runtime-check [--seconds N] [--drivers panfrost|both|current|mali] [TYPE...]`)
  runs the benchmark game of every runtime in turn, unattended, **on Panfrost only** (about five minutes). Since 2026-12-12 (the maintainer no longer
  compares Arm's driver, and the check had grown too long) it runs by default LÖVE 11.5 and 12.0, Pyxel, Ren'Py, Solarus, AGS (software), Godot
  and DOS. `--drivers both` brings back Arm's driver after Panfrost (when it is on the card and checked) and the side-by-side table; AGS on OpenGL ES
  and AGS's own auto-test game (6 minutes each) run only when named (`ags-gl`, `ags-test`, `ags-test-gl`). It writes `runtime-check-N.txt` in the
  unit's folder (format "pockette runtime check 2"): each runtime PASS (it finished its four phases), FAIL (with the log's tail; the run's log kept
  as `runtime-<type>-check-N-<driver>.log`) or SKIP (no game in the image), its phases, `gpu_used` and power, then **every phase as a
  tab-separated row** (driver, runtime, objects, fps, frame time p50 p95 p99 max, late frames, battery W, hottest, what drew) and a summary. Each
  game's own file is `bench-<type>-check-N-<driver>.txt`.
  **AGS can run four ways** (the last three only when named): its benchmark game on the software renderer (`AGS`, type `ags`) and on OpenGL ES (`AGS GL`,
  `ags-gl`), and AGS's own auto-test game on each (`AGS test`, `AGS test GL`): PASS when it ran to the end, with the tests passed of those
  planned, its wall time, the failures by name and the renderer it reported; its TAP file is kept as `agstest-check-N-<driver>-<type>.tap`.
  The auto-test plays to SDL's dummy sound driver (a correctness run; the menu's heartbeat ping goes on meanwhile, `MENU.md`), and its
  software run is made on the first driver only (it does not touch the GPU; about 6 minutes on the unit).
- **AGS's two games** (2026-12-08). **`Pockette_Bench` for AGS** (MIT: AGS's `auto-test` project, MIT, cut down to one room, one character
  and our script, `tools/runtimes/ags-bench/project/`) is built without Windows or AGS's Editor by `tools/runtimes/ags-bench/build.sh`, in
  Docker: AGS 3.6.3.17's command-line tools (`agscc`, `agf2dta`, `crmpak`, `spritepak`, `agspak` and the rest) and `agsbuild`, the build
  driver that so far exists only in AGS's master (pinned commit; only it is taken from there), all from pinned source (`Dockerfile` there).
  The room (a plain 640x480 background and empty masks) and the sprite file (one 1x1 sprite) are made by the script, so only text and AGS's
  three small fonts are sources; the build is byte for byte the same each time (the sprite file's clock-made ID is fixed), and
  `tests/test_ags_games.sh` checks the committed game is what it makes. Found on the way: `agsbuild` looks for fonts in lower case
  (`agsfnt0.wfn`), its temporary folder must exist, a new room's images are not cleared (so every one is imported), and the 3.6.3 compiler
  wants `Game.Speed` (not `SetGameSpeed`) and no chained calls on a returned value. The engine exits 0 when it refuses a game, so only the
  bench file says whether it ran.
  **AGS's own `auto-test` game** (github.com/adventuregamestudio/ags-test-games v0.5.15, `ags3-auto-test.zip`, the 3.6.3 edition, MIT, its
  assets CC0 by the repository's rule, SHA-256 `000bd37f...`) is in the image beside the engine (`/usr/lib/pockette-runtimes/ags/auto-test/`,
  with its `acsetup.cfg`: without it one test fails), a pinned download of `ags-pockette`, not a game in the Games list. It plays by itself,
  writes `agstest.tap` in its save folder and quits. A correctness test, not a frame-rate one. Other candidates looked at: the AGS wiki's
  "open source" games state no licence (source "to learn from"), and AGSQuest (the community demo) has 0BSD scripts but CC BY-NC-ND art.
- **Run on real engines (2026-12-08, `tests/test_runtime_games.sh`):** Debian 12 arm64 in Docker, a virtual X display, Mesa's software GL,
  1 s phases. **Pass:** LÖVE (Debian's 11.4 standing in for 11.5), Pyxel 2.2.8, Ren'Py 8.3.4, Godot 3.6 (FRT), DOS (Debian's DOSBox 0.74
  standing in for mididos). **Skip:** Solarus, because PortMaster's build carries the old LuaJIT that panics on Docker's 48-bit
  address space (the image's own Solarus has our LuaJIT). **Not run anywhere:** LÖVE 12 (Debian 12 has no SDL3). These figures are a
  desktop's software renderer, not the R36S: they prove the games run and log, nothing about speed.
- **AGS on a real engine (2026-12-08, `tests/test_ags_games.sh`):** AGS 3.6.3.17 built in Debian 12 arm64 from the image's source and patch,
  a virtual X display, Mesa's llvmpipe, 1 s phases. `Pockette_Bench` finishes and writes a whole file on the software renderer and on
  OpenGL ES (first frame 0.40 s and 0.23 s; 3000 overlays at 60 frames a second on both, the desktop's figures). The auto-test game runs to
  the end on both: 2245 of 2245 tests pass.

## On the unit

**The second Runtime check** (`runtime-check-2.txt`, 0.0.8 with the sound fix, Panfrost only, mainline 6.12.121, 2026-12-08; copied from the
ansiapps R36S notes, 2026-12-08; corrections go there first). Frames a second at 0 / 200 / 1000 / 3000 squares, 5 s each; the panel runs at
78 Hz, which caps them:

| Runtime | fps | First frame | Notes |
|---|---|---|---|
| LÖVE 11.5 | 78 / 78 / 78 / 66 | 2.28 s | OpenGL ES 3.1, Panfrost |
| LÖVE 12.0 | 77 / 78 / 78 / 66 | 2.42 s | the same |
| Pyxel 2.2.8 | 60 throughout | 2.40 s | its fixed rate; 105 late frames at 3000 |
| Ren'Py 8.3.4 | 96 / 5 / 2 / 1 | 29.69 s | **software renderer**: PortMaster's build has GL off; the first frame waits for the compile (read-only folder) |
| Solarus 1.6.5 | 77 / 78 / 70 / 30 | 0.83 s | exits 139 after finishing |
| Godot 3.6 (FRT) | 73 / 78 / 60 / 25 | not known | GLES2, Panfrost |
| DOS | failed | | could not write `BENCH.TXT` (read-only folder; fixed since, `pk_writable`) |
| AGS | not run | | no game in that image |

Battery 1.7 to 2.2 W while running (the charger state was not recorded). Every runtime played its sound: the sound fix works on the unit.

**The third Runtime check** (`runtime-check-3.txt`, 0.0.9's code, both drivers, 2026-12-08; copied from the ansiapps R36S notes, 2026-12-08):
every runtime ran on both drivers, each GL run drew on the driver loaded (`gpu_used`), and DOS ran (the read-only fix).

| Runtime | Panfrost fps (0/200/1000/3000) | Arm's driver | Notes |
|---|---|---|---|
| LÖVE 11.5 / 12.0 | 78/78/78/67, 77/78/78/65 | 78/78/78/53, 78/78/78/54 | Arm's 18-21 % slower at 3000 |
| Pyxel | 60 throughout | the same | |
| Ren'Py | 95/5/2/1 | the same | software renderer (above) |
| Solarus | 77/78/75/30 | 77/78/71/33 | exits 139 after finishing |
| AGS, software | 60/60/34/14 | 58/60/31/13 | **the default stays software** |
| AGS, OpenGL ES | 60/51/15/6 | 60/54/17/6 | each overlay a draw call |
| AGS auto-test | 2245/2245, both renderers, about 6 min each | software 2245/2245; GL stopped by Select+Start at test 859 | |
| Godot | 73/78/62/26 | 72/78/51/22 | Arm's 14-17 % slower at 1000-3000 |
| DOS | 250/245/200/121 | the same | emulated frames against the emulated clock: the PC at 8000 cycles, not the R36S |

The GPU's clock never passed 200 MHz (kmscube on Panfrost reached 387-470), on either driver; whether these games are CPU-bound is a
roadmap item. All runs under schedutil.

**The fourth Runtime check and the third DOS check** (`runtime-check-4.txt`, `dos-check-3.txt`, 0.0.10's code labelled 0.0.9, both drivers,
2026-12-08; copied from the ansiapps R36S notes, 2026-12-08): games and the DOS check ran under the **performance governor**, and it changed
nothing: every figure matches the third check within a frame a second, and DOS kept real time on none of nine sound loads (69-96 %, within two
points of schedutil's run). Schedutil already held 1296 MHz under these loads; the CPU's top clock (1416 or 1512 MHz) is what is left.

| | Panfrost | Arm's driver |
|---|---|---|
| LÖVE 11.5 / 12.0 at 3000 | 67, 66 | 54, 56 (-20 %, -14 %) |
| Godot | 73/78/63/26, first frame 1.94 s | 72/78/52/23, first frame 1.20 s |
| AGS, OpenGL ES | 60/53/15/6 | 60/57/17/6 (+5 to +11 %) |
| AGS auto-test | 2245/2245 software and OpenGL ES | OpenGL ES 2245/2245 (software runs once, on Panfrost) |
| Solarus | 77/78/75/31, **exits 139** | 77/78/69/32, exits 0 |
| DOS (launcher) | 150 MB peak, 19 s CPU in 23 s | 151 MB, 18 s in 22 s |

The GPU's clock reached 400-480 MHz only under AGS's OpenGL ES and Solarus on Panfrost; it stayed at 200 MHz in every other game.

## For the corpus

The maintainer's shared test corpus (local, never published) had no game for any runtime (read 2026-12-08). Another of the maintainer's
projects is the only one that writes it, so these games are offered to it from `tools/runtimes/games/`: one working game a runtime (the
benchmark games and r3i6nos's samples), AGS's included.

## Not done, and untested

- On a unit so far: the second to fourth Runtime checks and the performance governor (above). The long checks' ping and bar were heard and seen. Not yet: the pad in a game.
- Panfrost under each runtime: LÖVE and Godot ask for OpenGL ES 2 or 3, Ren'Py and Solarus for GLES 2, Pyxel draws with OpenGL ES through
  SDL, DOS through SDL's `opengles2` renderer, AGS in software by default and with OpenGL ES 2 in the Runtime check. Arm's driver through `pockette-gpu` is offered to all of them; the Runtime check
  runs each on both drivers and `gpu_used` says which one drew (tested against fakes only, 2026-12-08); not yet run on a unit with the sound fix.
- No engine of the image has drawn a frame anywhere: the build container has no GL, so the in-image check stops at versions and
  Ren'Py's compile. LÖVE 12's bundled libraries are built into `liblove` (its install step copies only `love` and `liblove`); Solarus 1.6.5
  needs `GLM_ENABLE_EXPERIMENTAL` with Buildroot's GLM 1.0.
- Ren'Py's first start of a game compiles its scripts (25.7 s for one line on r3i6nos's unit).

## Solarus and the D-pad (2026-12-11)

Solarus 1.6 reads raw buttons, hats and axes, never SDL's gamepad mapping, and the R36S's D-pad is four buttons, so a quest's own directions
ignored it. Our patch 0003 (with `pockette_dpad.h`) reports those four buttons as hat 0 too, found through the pad's SDL mapping; the button
events stay, so a quest that reads them still gets them. The header is tested with a virtual pad (`tests/test_solarus_dpad.sh`); the patched
engine is built and starts in the image. **Not run on a unit.**
