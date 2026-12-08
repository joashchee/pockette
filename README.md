# Pockette

ansiapps' own optimised CFW for the **R36S** handheld (RK3326): pocket computing on a handheld console. Built from the
ground up for the original R36S hardware, tuned for speed, and installed **without the original stock card** by its own
installer. Public and **pre-release**: the stage 1 image (our userland on another firmware's kernel) boots to a text menu on one unit; our own
kernel has not run on a unit yet. The plan and the blockers are in `docs/PLAN.md`, the order of work in `ROADMAP.md`.

It is separate from **r3i6nos**, which is installed from an original card by its own installer.

## Releases

Releases are published on this repository's GitHub Releases page. **Every release is a pre-release until the first beta**
(the first build that boots to the menu on an R36S with sound, input and the panel working); none has been published yet.
Each release carries `SHA256SUMS` and its minisign signature (`SHA256SUMS.minisig`, Ed25519); the installer checks them
against the public key in `installer/fetch` before it writes anything. The GPL source offer comes with every release.

## Licence

Own code MIT (`LICENSE`); kernel patches and drivers GPL-2.0; every vendored piece and its source in `NOTICE`. The name "Pockette" and its art are not licensed.

## Performance

R36S rule 19 (r3i6nos's `docs/PERFORMANCE.md`): each row says *used*, *not used* (why) or *to try*, with the figures that
decided it. **No row is *used* yet:** only the stage 1 image has run on a unit (figures below). Each *to try* is a
roadmap item (section 5). Weighed against battery use in every row.

| Consider | Answer | Why, and what decides it |
|---|---|---|
| Real-time priority | used (DOS); to try (the other runtimes) | `SCHED_FIFO` 10 for DOSBox's sound thread, as r3i6nos does (granted on its stock-kernel unit, 94a345a); Pockette runs as root, so no limit to set; only threads that block between buffers. The other runtimes: decided by underruns at 128 and 256 frames |
| More cores | to try | four Cortex-A35; measure per thread first, since synchronising can cost more than it gains. Mainline's table tops at 1296 MHz (vendor 1512); ROCKNIX adds a 1416 MHz turbo entry: to measure whether that is stable and worth the heat. **Games and the DOS check run under the performance governor** (schedutil otherwise), as r3i6nos's DOS figures were taken: under schedutil the unit's DOS check kept real time on none of nine sound loads (62-96 %), and **under the performance governor it changed nothing** (69-96 %; every game within a frame a second, 2026-12-08): schedutil already holds 1296 MHz under load, so the top clock is the lever left. **The top clock: to try.** Our kernel adds 1416 and 1512 MHz at 1.35 V (the stock kernel's own voltage for them) as boost entries, off unless asked; `pockette/game-mhz.txt` on BOOT picks the clock games run at, and the menu's *Clock check* runs the DOS check at each clock with heat, throttling and draw side by side (`docs/CLOCK.md`). Not yet run on a unit; no default above 1296 until it has |
| The CPU's own instructions | to try | `-mcpu=cortex-a35` for SDL2, Mesa, LuaJIT, ffmpeg, DOSBox, and for the kernel if it measures better; **never `-march=native`** (SIGILL on the unit, 2026-12-05); third-party builds tested on `qemu-aarch64 -cpu cortex-a53` |
| GPU (Mali-G31) | to try | Panfrost under SDL KMSDRM (GLES 3.1 reported by ROCKNIX and TreeOS); no Mali blob in the image. Arm's driver can be switched in for comparison when the installer put it on the card (`docs/GPU-SWITCH.md`; `pockette-gpu compare` logs frames a second, watts and GPU clock on both). First figures, Panfrost on the unit (2026-12-07): 78.2 fps flipping to the panel, about 1,250 fps off screen, msaa4 141, a heavy fragment shader 7.3; 1.3 to 2.8 W. Arm's driver (one run): about twice Panfrost's speed on a heavy shader and 4x MSAA, about a third of it on tiny off-screen frames. **In real games (third and fourth Runtime checks, 2026-12-08) Arm's driver is no faster and slower at the heaviest loads** (LÖVE -14 to -21 %, Godot -12 to -17 %; AGS's OpenGL ES +5 to +11 %, still below its software renderer): Panfrost stays the default. The GPU's clock stayed at 200 MHz in those games (to look into), the same 78.2 fps on the panel with about 0.4 W more; real programs decide the default |
| Video decoder and 2D engine | to try | the VPU registers an encoder and a decoder on the unit under TreeOS; mainline's Hantro has a PX30 variant (JPEG, MPEG2, VP8, H.264 decode; not read in detail); mainline's `px30.dtsi` has a VPU node and **no RGA node**, so the 2D engine is not used. Anything linking `librga.so.2` black-screens on mainline |
| Runtime | to try | every runtime r3i6nos ships is in the graphics image (`docs/RUNTIMES.md`): LÖVE 11.5 and 12.0, Solarus, SDL3, LuaJIT and AGS 3.6.3.17 (OpenGL ES 2, link-time optimised) built here for the Cortex-A35; Godot (FRT), Ren'Py and Pyxel are PortMaster's generic arm64 builds (to rebuild for the A35: roadmap). Each has a benchmark game (AGS also its own test game; AGS stays on its software renderer: 60/60/34/14 fps at 0-3000 sprites against OpenGL ES's 60/51/15/6 on the unit), and the menu's *Runtime check* writes frames a second, frame times, first-frame time, memory, CPU and battery draw per runtime (`runtime-check-N.txt`): its first unit run gives the figures. LÖVE 12.0 (LuaJIT, JIT on) against 11.5 (JIT off, about 10 times slower on pure Lua) is one of them; DOS cycles and frame skip per game |
| Memory | to try | 1 GB RAM: zram, `vm.*`, tmpfs sizes; idle RAM; memory-speed scaling (DMC devfreq, in ROCKNIX's patches) |
| Storage | to try | ext4 mount options and read-ahead on SD; boot time (`systemd-analyze`) |
| Display | to try | the panel's refresh is stated as 77.378 FPS: pace frames to it, scan out through KMS with no extra copy, integer scaling of DOS modes. The menu's Pad test (`docs/PONG.md`) logs the framebuffer's vblank period, frame time, the copy's cost and press latency: its first unit run gives the first figures |
| Power | to try | the other side of every row: idle draw, Wi-Fi off, deep idle; battery log from the benchmark harness |

**Baseline figures so far** (TreeOS 0.1.3 on the maintainer's unit, one run, 2026-12-06; Pockette itself has no figures): CPU 600 to 1296 MHz, GPU up to 480 MHz under Panfrost, a Hantro VPU decoder and encoder present, no RGA, 978 MB RAM with 501 MB zram, 14.2 s boot (1.9 s kernel), about 21 MB/s fsync writes on the boot partition, at idle with the launcher open it drew about 1.04 A (3.8 W) at 3.63 V and sat at 76 to 80 C, and under four busy cores the SoC reached 85 to 87 C and the clock fell as low as 600 MHz. Details: `docs/SPIKE-RESULTS.md`.

Required before any release: the *to try* rows replaced with figures. The programme is in `docs/PLAN.md`.

**Stage 1 figures** (Pockette's Buildroot userland on TreeOS's 6.15.6 kernel, one unit, 2026-12-06, backlight 105 as for TreeOS): 2.9 s from
kernel start to the first-run script, idle 0.70 to 0.73 A at 3.77 V (about 2.7 W, with the USB Ethernet adapter in), load 0.20, 67 MB in use, 48 to
50 C, clock held at 1296 MHz under four busy loops (70 to 81 C). Details: `docs/SPIKE-RESULTS.md`; budgets: `docs/PACKAGES.md`.

## Status of what has run

On one R36S (Panel 4), the maintainer's: the stage 1 image boots to the menu; the menu's sound tools found the speaker on the HP route
(`docs/R36S-AUDIO.md`). Our own kernel (stage 2a) booted on the unit on 2026-12-07: panel, pad and speaker work, menu 2.69 s after the kernel, about 1.19 W idle
(`docs/SPIKE-RESULTS.md`). Not run on a unit: our own loader (stage 2b), the DOS runtime image, the installer (never
opened, never written a real card). Not run on Windows or Linux at all.
