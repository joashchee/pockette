# The CPU's clock: 1296 and 1416 MHz (1512 freezes)

The R36S's RK3326 has four Cortex-A35 cores in one cluster on one clock (one cpufreq policy). How fast games and DOS run is decided
mostly by that clock: the performance governor changed nothing on the unit because schedutil already held the top clock under load
(`RUNTIMES.md`, fourth Runtime check). What is left is the top clock itself. This page covers what the image offers, how a game or a check
asks for it, and what the unit showed.

## What each kernel offers

| Kernel | Table (MHz) | Source |
|---|---|---|
| Mainline 6.12 `px30.dtsi` | 600, 816, 1008, 1200, **1296** (1.35 V) | kernel.org, read 2026-12-06 (`FIRMWARE-RESEARCH.md`) |
| Rockchip's 4.4 (develop-4.4 `px30.dtsi`, what the R36S shipped with) | 408 to **1512**; 1416 and 1512 at **1.35 V** for the slowest-graded chips (L0, L1), 1.30 V (L2), 1.25 V (L3) | github.com/rockchip-linux/kernel, read 2026-12-08 |
| ROCKNIX (`rk3326.dtsi`, commit `da68568`) | adds **1416** at 1.35 V as `turbo-mode` (and drops 600, 816 and 1200) | read 2026-12-08 |
| **Pockette (kernel patch 0007)** | mainline's table, plus **1416 at 1.35 V** as a boost entry (`turbo-mode`) | this repository |

Why 1.35 V: it is the voltage mainline already uses for 1296 MHz, the ceiling of the `vdd_arm` regulator in the board's tree
(`regulator-max-microvolt = <1350000>`), and the voltage Rockchip's own kernel gives 1416 MHz on its slowest-graded chips. The vendor kernel
chose lower voltages for better-graded chips (from the OTP's leakage and the chip's own oscillator); mainline does not, so every chip gets
the most voltage: some heat and battery, never too little.

**1512 MHz is left out: it froze the unit at 1.35 V and at 1.40 V.** The vendor's table has it at 1.35 V; switching to it there froze the unit
at once, twice. Arch R runs it at **1.40 V** (`vdd_arm` allowed to 1.45 V), so it was tried that way as an over-volt opt-in (decided by the
maintainer 2026-12-08: test it, and if it holds, keep it as an opt-in with warnings), and froze the unit the same way, at the moment of the
switch (2026-12-08, `dos-check-4/steps.txt`). Whatever lets the stock kernel run 1512 (its own clock and voltage drivers, the PVTM selection)
mainline does not do; it is not offered. The opt-in machinery stays (`clock.sh` refuses any clock above 1416 without
`pockette/cpu-overvolt.txt`; *Settings > CPU speed for games* warns and asks twice), and shows nothing while the kernel offers no such clock.

**The boost entry is off until asked for.** `turbo-mode` keeps 1416 out of use while `/sys/devices/system/cpu/cpufreq/boost` is 0, which it
is at boot. The menu, the boot and idle stay on the plain table (1296 MHz at most). The thermal trips apply at every clock: the SoC zone
starts limiting at 70 C and cools the CPU from 85 C (critical 115 C, `px30.dtsi`).

## Heat: the thermal governor (2026-12-15)

Our kernel's default thermal governor is `step_wise` (TreeOS's 6.12 config; `power_allocator` is built in but not chosen). Arch R
(github.com/archr-linux/Arch-R `dbe2ff6`, 2026-12-01) saw `step_wise` let four busy cores at 1.3 GHz pass 100 C in 10 s on a Soy Sauce and
reach the 115 C critical trip, which powers the unit off; `power_allocator` held the same load near 82 C. So `S01base` puts the SoC zone
(`soc-thermal`) under `power_allocator` at boot (`pk_thermal_policy` in `clock.sh`); the GPU zone keeps its own. An empty file
`pockette/thermal-step-wise` on BOOT keeps `step_wise`. The device report's `thermal` line lists each zone's policy. **Not run on a unit:** the
Clock check's busy-cores step under it (peak heat, lowest clock) is the test.

## How a game or a check asks for a clock

`/usr/lib/pockette/clock.sh` (sourced by `pockette-run-game`, `pockette-dos-check`, the menu and the report):

- `pk_clock_set GOVERNOR MHZ` switches boost on only for a clock above the plain table, caps the policy at the clock asked, and refuses
  (saying why, changing nothing but the governor) a clock the kernel does not offer, or boost that cannot be switched on. `pk_clock_restore`
  puts the governor, boost and cap back as they were.
- **The game clock:** `POCKETTE_GAME_MHZ`, else the first line of `pockette/game-mhz.txt` on the boot drive (`1416`), else none: the plain
  table. Every game started from the menu, the Runtime check's games and the DOS IO Check run at it, under the performance governor, and
  everything is put back when the game ends. The game's log says `clock: performance, 1416 MHz at most, boost on (1416 MHz asked)`.
- The device report has a `cpu clocks` line: the clocks offered, the boost entries, the state now and the game clock.

**The cap has to change, or the CPU does not move** (found 2026-12-10, `dos-check-7/`: asked 1416, every sample 1296). The kernel's CPU cooling
device holds the frequency limit at the table's top from boot, and the user's own limit starts unlimited. So on the first request after a boot,
switching boost on and writing 1416 leave the effective limit as it was, the governor is never told, and `scaling_max_freq` still reads 1416
(read in 6.12.121's `cpufreq.c`, `cpufreq_cooling.c` and `qos.c`). It worked on 2026-12-08 because the table then topped at 1512, so writing 1416
was a change. `pk_clock_set` now writes 1296 before a boost clock. It works on the unit (`dos-check-8/`, 2026-12-10: 1416 in every sample). Trust `scaling_cur_freq`, not the cap.

## The Clock check

It is no longer in the menu (taken out 2026-12-10, so there is one IO check there). From a shell, `pockette-dos-check --driver panfrost --mhz untested` runs IO Checker for DOS's self-run
(`DOS-RUNTIME.md`) on Panfrost at **each CPU speed not yet proven on this unit at the memory clock it runs at now**, lowest first (asked by the
maintainer 2026-12-08: test only what has not worked yet). A combination of driver, CPU clock and DDR clock is proven by any earlier run of it
that finished (`run PASS` in a `dos-check-N/results.txt` in the unit's folder; runs from before the DDR clock driver count as the loader's
DDR clock), so a new memory clock makes every CPU clock new again. When nothing is left the menu says so; an over-volted clock counts only
after the opt-in. `--mhz tops` runs them all regardless; `--plan` prints what would run. Before each higher clock it waits until the SoC is back
within 3 C of where the first run started (up to 3 minutes). It writes `dos-check-N.txt` with one column a run, and a narrow table the menu
shows (clock % per load, `*` under 97 %; kept up; lowest MHz, which below the clock asked means it throttled; peak heat; watts).

Each step goes to `dos-check-N/steps.txt` on BOOT as it happens, flushed (time, clock, heat, what it is about to do), with the kernel log's last
lines in `kernel-tail.txt`, each run's samples and the results so far: a unit that freezes leaves where it stopped.

`pockette-dos-check --mhz "1296 1416"` names the clocks; any clock the kernel offers can be named.

## On the unit

u-a1a10604, Pockette 0.0.10 with patch 0007's first build (1416 and 1512), graphics image, mainline 6.12.121, Panfrost, battery, 2026-12-08,
`dos-check-4/` (the first run's figures were lost in its freeze; the second kept them). IO Checker's clock % of real time, second run:

| Load | 1296 MHz | 1416 MHz |
|---|---|---|
| UltraSound 14 / 24 / 32 | 93 / 92 / 92 | **100 / 99 / 99** |
| FM 9 / 18 | 95 / 93 | **100 / 99** |
| US 32 + FM 18, + PCM | 82, 81 | 88, 88 |
| all + speaker + LPT 8 / 16 | 69 / 73 | 75 / 78 |
| **kept up (97 % or more)** | **0 of 9** (1 in the first run) | **5 of 9** (5 in the first run too) |
| battery, mean | 2.13 W | 2.22 W (+4 %) |
| heat: start, peak | 40 C, 60 C | 48 C, 67 C |
| clock, lowest seen | 1296 | 1416 (no throttling) |

**1512 MHz froze the unit at once, all three times**: at 1.35 V twice and at 1.40 V once, the last line in `steps.txt` is `setting 1512 MHz`, at
50 C after 3 minutes of near idle at 1416; the line written right after the switch never came, and the kernel logged nothing. 1416 MHz ran
three DOS checks and their cool-downs without fault (the third: 2.23 W against 2.18 at 1296, 68 C peak, no throttling).

r3i6nos's baseline on the stock kernel at 1512 MHz kept seven of nine; at 1416 we keep five, and the four heaviest loads (82-88 %, 75-78 %) are
what is left, for the memory clock and the DOSBox build (roadmap).

## What is not known yet

- **The default (decided by the maintainer, 2026-12-09): 1416 MHz for games and checks** when the kernel offers it (+4 loads for +4 % draw, no
  throttling in three runs). With no `pockette/game-mhz.txt` games run at 1416; the menu's *CPU speed for games* writes `keep` for the standard
  1296 and removes the file for 1416. A kernel without the boost entry (stage 1) stays on the plain table. Still to see on the unit: the long run
  (Runtime check, then a game for 30 minutes at 1416) and the heat.
- Stability at 1416 over hours, and on other units (each chip is graded differently; ours: `cpu-leakage` 0x15, `performance` 0x00).
- Better-graded chips could run 1416 at a lower voltage (the vendor's L2 and L3 tables); mainline has no way to pick a table from the OTP.

## The GPU's clock, to try (2026-12-11)

The GPU stayed at 200 MHz in most games on both drivers. With an empty file `pockette/gpu-performance` on BOOT, a game runs with the GPU's
devfreq governor at `performance`, put back after; the game's log says so. Run Godot and LÖVE at 3000 squares with and without it: a higher
frame rate means they were waiting for the GPU, no change means the CPU. **Not run on a unit.**
