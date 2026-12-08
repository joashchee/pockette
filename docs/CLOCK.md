# The CPU's clock: 1296, 1416 and (opt-in) 1512 MHz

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
| **Pockette (kernel patch 0007)** | mainline's table, plus **1416 at 1.35 V** and **1512 at 1.40 V** (opt-in, below) as boost entries (`turbo-mode`) | this repository |

Why 1.35 V: it is the voltage mainline already uses for 1296 MHz, the ceiling of the `vdd_arm` regulator in the board's tree
(`regulator-max-microvolt = <1350000>`), and the voltage Rockchip's own kernel gives 1416 MHz on its slowest-graded chips. The vendor kernel
chose lower voltages for better-graded chips (from the OTP's leakage and the chip's own oscillator); mainline does not, so every chip gets
the most voltage: some heat and battery, never too little.

**1512 MHz is an over-volt opt-in, at 1.40 V.** The vendor's table has it at 1.35 V, and the first build of patch 0007 offered it there, but
switching to it froze the unit at once, twice (below). Arch R runs it at **1.40 V** (`vdd_arm` allowed to 1.45 V); patch 0007 now does the same,
with the ceiling raised to 1.40 V and no further. That is above any voltage Rockchip's own kernel gives this chip, so `clock.sh` refuses it
unless the user opted in: *Settings > CPU speed for games* shows a warning (hotter, faster drain, possible freezes, unknown wear), then asks
again, and writes `pockette/cpu-overvolt.txt` with what was accepted; any lower speed removes it. The Clock check includes 1512 only with the
opt-in. Decided by the maintainer 2026-12-08: test it, and if it holds, keep it as that opt-in. **Not yet run at 1.40 V.** The stock kernel's 1512 may rely on what mainline does not do (its own clock and voltage driver, the
PVTM selection), so it is not offered until there is a reason to try again.

**The boost entry is off until asked for.** `turbo-mode` keeps 1416 out of use while `/sys/devices/system/cpu/cpufreq/boost` is 0, which it
is at boot. The menu, the boot and idle stay on the plain table (1296 MHz at most). The thermal trips apply at every clock: the SoC zone
starts limiting at 70 C and cools the CPU from 85 C (critical 115 C, `px30.dtsi`).

## How a game or a check asks for a clock

`/usr/lib/pockette/clock.sh` (sourced by `pockette-run-game`, `pockette-dos-check`, the menu and the report):

- `pk_clock_set GOVERNOR MHZ` switches boost on only for a clock above the plain table, caps the policy at the clock asked, and refuses
  (saying why, changing nothing but the governor) a clock the kernel does not offer, or boost that cannot be switched on. `pk_clock_restore`
  puts the governor, boost and cap back as they were.
- **The game clock:** `POCKETTE_GAME_MHZ`, else the first line of `pockette/game-mhz.txt` on the boot drive (`1416`), else none: the plain
  table. Every game started from the menu, the Runtime check's games and the DOS IO Check run at it, under the performance governor, and
  everything is put back when the game ends. The game's log says `clock: performance, 1416 MHz at most, boost on (1416 MHz asked)`.
- The device report has a `cpu clocks` line: the clocks offered, the boost entries, the state now and the game clock.

## The Clock check

*Checks and reports > Clock check* in the menu (`pockette-dos-check --driver panfrost --mhz untested`) runs IO Checker for DOS's self-run
(`DOS-RUNTIME.md`) on Panfrost at **each CPU speed not yet proven on this unit at the memory clock it runs at now**, lowest first (asked by the
maintainer 2026-12-08: test only what has not worked yet). A combination of driver, CPU clock and DDR clock is proven by any earlier run of it
that finished (`run PASS` in a `dos-check-N/results.txt` in the unit's folder; runs from before the DDR clock driver count as the loader's
DDR clock), so a new memory clock makes every CPU clock new again. When nothing is left the menu says so; 1512 MHz counts only after the
opt-in. `--mhz tops` runs them all regardless; `--plan` prints what would run. Before each higher clock it waits until the SoC is back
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

**1512 MHz froze the unit at once, both times**: the last line in `steps.txt` is `setting 1512 MHz`, at 50 C, after 3 minutes of near idle at
1416; the line written right after the switch never came, and the kernel logged nothing. 1416 MHz ran two DOS checks and 3 minutes idle each
time without fault.

r3i6nos's baseline on the stock kernel at 1512 MHz kept seven of nine; at 1416 we keep five, and the four heaviest loads (82-88 %, 75-78 %) are
what is left, for the memory clock and the DOSBox build (roadmap).

## What is not known yet

- **The default:** 1416 MHz for games is what these figures point to (+4 loads for +4 % draw, no throttling); it is the maintainer's to decide,
  after a longer run: the Runtime check with `game-mhz.txt` at 1416, then a game for 30 minutes.
- Stability at 1416 over hours, and on other units (each chip is graded differently; ours: `cpu-leakage` 0x15, `performance` 0x00).
- Better-graded chips could run 1416 at a lower voltage (the vendor's L2 and L3 tables); mainline has no way to pick a table from the OTP.
