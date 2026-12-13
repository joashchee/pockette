# Pad test (Pong) and its performance log (written 2026-12-07)

`pockette-pong` is a small Pong in the menu (**Pad test (Pong)**). It does two jobs: it tests every control of the pad, and it
measures how the image draws and answers input, so the figures for the README's Performance section start coming from the unit.
**Not run on a unit yet.** Tested in the build container against a fake framebuffer and recorded input (`tests/test_pong.sh`).

## What it is

- One C file (`image/br2-external/package/pockette-pong/src/pong.c`, MIT), built by Buildroot for the Cortex-A35 (the toolchain's
  `-mcpu=cortex-a35`; never `-march=native`). No library but libc and libm: it draws on `/dev/fb0` (the kernel's DRM fbdev
  emulation) and reads the pad from evdev. In the stage 1 and stage 2 images (`docs/PACKAGES.md`).
- The pad (the input device named like `Gamepad` or `joypad`) is **grabbed** while the game runs, so the menu's own reader gets
  nothing and no key queues up behind the game. The volume keys are only watched (pockette-hotplug still owns them).
- The console is put in graphics mode (`KD_GRAPHICS`) so its text and cursor do not draw over the game, and given back on every way
  out (the end, a signal, a crash).

## Playing it

| Control | Does |
|---|---|
| D-pad up/down or the left stick | the left paddle |
| X and B or the right stick | the right paddle; after 5 s with no input the unit plays it (drawn grey) |
| Start and Select together, held half a second | quit |
| every other control | nothing in the game; it lights in the diagram |

Under the court is a diagram of the pad, seen from the front: shoulders and triggers on top, the D-pad, the left stick, Select, F,
Start, the volume keys, the right stick and the face buttons. **Each control is cyan while held, green once it has been seen, grey if
never pressed.** A stick's frame lights on a click (L3, R3) and its dot follows the stick (white once it has moved a quarter of its
range). So a run with every control pressed once is the pad test.

## The result file

`BOOT/pockette-units/<unit>/pong-N.txt`, in the device-report grammar (`INFO`/`PASS`/`WARN`/`FAIL key: value`, ends with `end`). The
menu shows the summary afterwards.

- **Header:** the framebuffer (driver name, size, bits per pixel, line length, virtual size), each input device (grabbed or not, and
  whether its event times are on the monotonic clock: needed for latency), the stick ranges the driver states, the battery found,
  and the pacing (see below).
- **One row a second** (tab-separated, written and flushed each second, synced to the card every ten):

| Column | Meaning |
|---|---|
| `frames`, `late` | frames shown that second; frames whose gap from the last was over 1.5 periods |
| `work_ms`, `work_max` | mean and worst time to read input, move the game, draw and copy to the framebuffer |
| `blit_ms` | mean time of the copy to the framebuffer alone (a whole frame, 1.2 MB at 640x480x32) |
| `gap_max` | the longest gap between two frames |
| `events`, `presses` | input events that second; key presses timed |
| `lat_ms`, `lat_max` | mean and worst time from a press (the kernel's event time) to the end of the copy of the frame that shows it |
| `cpu_pct`, `sys_pct` | this process's share of one core; the whole system's busy share (`/proc/stat`) |
| `mhz`, `temp_c`, `mw` | cpu0's clock, thermal zone 0, the battery's draw (voltage times current) |

- **Summary:** frames and the rate against the target, late frames, frame work and frame gap at p50, p99 and max, press-to-framebuffer
  latency at p50, p99 and max, mean battery draw, peak memory, the score, **the controls pressed (with counts) and never pressed**,
  each stick axis's seen range against the stated one (`PASS` at 90 percent), and any key or axis code the table does not know (`WARN`:
  that is how a surprise mapping, like the X button once recorded as `BTN_TL`, shows).

The latency stops at the framebuffer: the panel's scan-out (up to one refresh) and its own response come after and are not measured.

## Pacing

At start it waits for one vertical blank (`FBIO_WAITFORVSYNC`) to line up, then takes the median of the next nine. If that is 8 to 34 ms, the game
paces itself to it and uses that period (the R36S panel is stated to refresh at 77.378 Hz, which this would confirm or not); otherwise
it sleeps to a 60 Hz timer. The header says which, with the measured period. Whether the R36S's DRM fbdev emulation gives a real vblank,
and whether it shows writes at once or through a deferred copy (which would show as a steady added latency), is **the first thing to
read in the first unit run**.

## Performance: considered for this program

| Consider | Answer |
|---|---|
| Real-time priority | not used: a 60 Hz game that sleeps between frames gains little; to try only if `late` frames show up with the system busy |
| More cores | not used: one thread; the frame work is expected well under a millisecond (to measure) |
| The CPU's own instructions | used: Buildroot builds it with `-mcpu=cortex-a35` |
| GPU | not used: this is a framebuffer test with no Mesa; the GPU is measured by the graphics items once the image has Panfrost |
| 2D engine | not used: mainline has no RGA node (README) |
| Memory | one back buffer the size of the screen; peak memory in the summary |
| Power | the battery draw each second; the game does not run when the menu is idle |

## Untested

Everything on a unit: the framebuffer's format and whether writes show, the vblank, the grab, the event clock, the paths of the
battery, clock and thermal readings on our kernel, and every figure. The test checks the program's logic and its file, not the R36S.
