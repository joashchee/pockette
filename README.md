# Pockette

ansiapps' own CFW for the **R36S** handheld (RK3326), made for **audio and music**: the aim is the most performant audio and music apps console
the R36S's hardware allows, with **MIDIDOS** as its DOS environment optimised for audio and music. Gaming is not its focus (many other
firmwares do that well): the game runtimes are an opt-in bonus. Built from the
ground up for the original R36S hardware, tuned for speed, and installed **without the original stock card** by its own
installer. Public and **pre-release**: nothing has been published to download yet.

Our own Linux 6.12 kernel and Buildroot userland boot to the menu on both of the maintainer's units. They start through
Pockette's own boot loader, built from published source (`docs/CARD-IMAGE.md`). What a first release waits on is at the top of `ROADMAP.md`. The plan and blockers are in `docs/PLAN.md`, the order of work in `ROADMAP.md`, what changed in `CHANGELOG.md`,
and the units it has run on in `docs/UNITS-TESTED.md`.

**Genuine RK3326 R36S boards only.** A wrong image can damage some clones' speakers.

Pockette is separate from **r3i6nos**, which is installed from an original card by its own installer. Pockette runs the same runtimes (most as opt-in
packages), with r3i6nos's input mapping and theme (`docs/RUNTIMES.md`, `docs/R3I6NOS-CARRYOVER.md`).

## What is in it

- **Kernel:** mainline 6.12 LTS with the R36S's device tree, panel, pad and sound (from TreeOS and Arch R), Panfrost for the GPU, and
  patches for the speaker route, the panel's ID, the CPU's top clocks (`docs/CLOCK.md`), the memory clock (`docs/MEMORY-CLOCK.md`) and the
  second card slot (`docs/DATA-CARD.md`). It is cut to this board (21 MB, from 41). Every patch is pinned by hash in `NOTICE`.
- **The graphics image:** Mesa, SDL2 and SDL3, and the runtimes, all built from source. In the image: LÖVE 11.5 and 12.0, and DOS. As opt-in packages: Solarus, AGS, Godot 3,
  Ren'Py, Pyxel and DOS (MIDIDOS). Nothing goes in unless the menu, a game or the boot needs it (`docs/BARE-BONES.md`,
  `docs/PACKAGES.md`). A small image without them (menu, sound and checks) also builds.
- **The menu** (`docs/UI.md`, `docs/MENU.md`): a text-mode menu with icons and gradients in the Nord theme: Games, DOS, Files,
  File transfer, Apps, Settings, Tools, Power. The tools it opens still use the console's plain text screens. An older text menu is the fallback.
- **NTT-Files** (`docs/NTTFILES.md`), a two-panel file manager, viewer and music player; **DOS**, a prompt (`docs/DOS-RUNTIME.md`) or LAUNCHER, a program launcher
  (`docs/DOS-LAUNCHER.md`). LAUNCHER is closed source: it is put in at build time as a binary and is never in this repository. **PlayFont** and **Hydrolik** are not in the first
  release; the menu shows them once their packages are added from a card.
- **Apps from a card** (`docs/APPS.md`): a `.deb` copied to `pockette/install/` on a card is unpacked by the menu.
- **The handheld's basics:** sleep on a short press of the power key, date and time, battery history and capacity, hot-plug toasts, USB
  headphones, keyboard and Ethernet (SSH behind a development switch).
- **Two cards** (`docs/DATA-CARD.md`): a card in the second slot is the data card: games from both cards, app data moved or merged to it, saved
  settings kept on it. The kernel makes the slot just after boot (enabled at boot it stops the unit).
- **Checks that write their figures to the boot drive**, in a folder per unit: the device report, the Runtime check, the DOS IO Check, the
  Memory check, the MIDI and LED checks, the pad test.
- **Arm's Mali driver, optional:** the installer may fetch it to the user's card (opt-in, its licence shown); the image never ships it
  (`docs/GPU-SWITCH.md`).
- **The installer** (`installer/`): a macOS app (Tauri) that finds the newest release, checks its signature, backs up a card that holds
  stock firmware, and writes a card the user chose and confirmed. Tested on a Mac without a real card.

## Releases

Releases will be published on this repository's GitHub Releases page; **none has been yet**. The first is the card image alone, written to a card by hand
(`docs/INSTALL.md`); the installer follows later. Every release is a pre-release until the first beta. Each carries `SHA256SUMS`, its minisign signature (`SHA256SUMS.minisig`, Ed25519) and the GPL source offer; the installer
checks the signature before it writes anything.

## Licence

Own code MIT (`LICENSE`); kernel patches and drivers GPL-2.0; every vendored piece and its source in `NOTICE`. The name "Pockette" and its
art are not licensed.

## Performance

Each row says *used* or *not used* (why), with the figures that decided it, or *not measured* where there are none yet, weighed against battery use. Figures are from one unit
(`u-a1a10604`, Panel 4) unless a second (`u-2c9ef08c`, 2 GB) is named.

| Consider | Answer | Figures and reason |
|---|---|---|
| CPU governor | used | performance for games and checks, schedutil otherwise. It changed nothing measurable on the unit (2026-12-08): schedutil already holds the top clock under load |
| CPU clock | used: 1416 MHz for games and checks, 1296 for the menu and boot | mainline stops at 1296; our kernel adds 1416 at 1.35 V. On DOS it kept up on 5 of 9 sound loads against 0-1 at 1296, for about 4 % more draw (2.22 W against 2.13), 67-68 C, no throttling. **1512 MHz froze the unit** (1.35 and 1.40 V) and is not offered (`docs/CLOCK.md`) |
| Memory clock | used: 528 MHz (the loader leaves 332) | the Memory check passed on the unit (2026-12-09). Its effect on speed and draw: not measured; nor is 666 MHz (`docs/MEMORY-CLOCK.md`) |
| Real-time priority | used (DOS); not measured (the other runtimes) | for DOS's sound thread, which blocks between buffers. The others: decided by underruns |
| USB audio interrupts and idle states | used | USB earphones stuttered on a unit (2026-12-15) with the USB controller's ~10000 interrupts a second all on CPU0 and schedutil switching the clock ~100 times a second, then crackled lightly once those were fixed. While sound plays on USB: the interrupt on CPU3, the clock held at 1296 MHz and CPU3 kept out of deep sleep (250 us to wake, two USB microframes); back when the card goes. **Clean on a unit at 44100 and 48000 Hz** (2026-12-16, `docs/R36S-AUDIO.md`, "USB audio"). Battery cost while held: not measured |
| More cores | not measured | four Cortex-A35 on one clock. MIDIDOS used 112 % of one core in the DOS IO Check (2026-12-12). Measure per thread first. MIDIDOS 0.3.0's built-in MIDI synthesizer (in the next image) reads its 148 MB sound bank on a low-priority thread at each DOS start (152 MB of RAM, about 2.3 s of card reading: MIDIDOS's estimates) and costs 1.89 % of a Mac core; not measured on the unit |
| The CPU's own instructions | used (what we build); not measured (link-time optimisation everywhere) | built for the Cortex-A35, **never `-march=native`** (it crashes on the unit); AGS with link-time optimisation |
| GPU (Mali-G31) | used: Panfrost | Arm's driver is about twice as fast on a heavy shader but no faster in real games, and slower at the heaviest loads (LÖVE 14-21 %, Godot 12-17 %, 2026-12-08). The GPU stays at 200 MHz in most games: whether they are GPU- or CPU-bound is not measured |
| Video decoder and 2D engine | not used | mainline has a Hantro decoder for this chip, but the trimmed kernel leaves it out; not measured. There is no 2D engine (RGA) in mainline |
| Runtimes | used | at 0/200/1000/3000 moving squares on Panfrost (2026-12-08): LÖVE 11.5 and 12.0 78/78/78/66 fps, Solarus 77/78/70/30, Godot 73/78/60/25, Pyxel 60 throughout; AGS (software) 60/60/34/14. Ren'Py with OpenGL ES 77/25/6/2 (2026-12-12). On `u-2c9ef08c` at 1416 MHz (2026-12-17): LÖVE 78/78/78/76-77, Solarus 78/78/68/26, Godot 76/78/68/25, Pyxel 60, AGS 60/60/40/15, Ren'Py 77/25/6/2; peak 85 C |
| Display | not measured | the panel refreshes about 77 times a second (pad test: 77.7 fps, 18 ms press to framebuffer). Pacing frames to it, direct scan-out and integer scaling for DOS |
| Storage | not measured | a data partition (ext4) in the card's free space keeps the shader cache and logs, made on the unit in 8 s. Card speeds and mount options not measured |
| Power | measured in part | **1.26 W idle** in the menu with nothing on USB (target 1.3 W), games 1.7 to 2.2 W, DOS up to 2.54 W. Asleep about 50 mA (4 % in 2 h 42 min, 2026-12-30, by the gauge's whole percents); it sleeps by itself after 10 minutes unused (`docs/STANDBY.md`; on a unit 2026-12-31). On `u-2c9ef08c` on battery with a USB headset (2026-12-17, the gauge's averaged current): menu about 1.8 W, apps 2 to 2.3 W, DOS 3 W, runtime check 2.7 to 3.1 W |

**Boot:** the menu came 2.7 s after the kernel started (target under 5 s; TreeOS takes 12.4 s), measured with the text menu; the new menu is
not timed. Details: `docs/SPIKE-RESULTS.md`.

A pre-release may carry rows that say *not measured* (decided 2026-12-31); the figures replace them as they come (`ROADMAP.md`).

## What has run, and what has not

**Has run on the maintainer's R36S** (2026-12-06 to 2027-01-01): our loader, our kernel and both images; panel, pad, speaker and
earphones; every runtime; DOS, NTT-Files, PlayFont and LAUNCHER; both graphics drivers; sleep; the memory clock; the data partition; a USB
keyboard, card reader, synth (MIDI both ways), Ethernet adapter and headset; the new menu; the second card slot; apps from a card. A second unit (2 GB).

**Known to be unreliable:** USB headphones and headsets in the USB-C port. Sometimes they are not found at start or are lost after sleep, mostly on consoles with built-in Wi-Fi, whose radio
shares the port (`docs/USB-DETECT.md`). The speaker and the headphone jack are not affected.

**Not yet:** any panel but Panel 4. **The installer** has not
written a real card. **Nothing has run on Windows or Linux.**
