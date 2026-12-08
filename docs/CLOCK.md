# The CPU's clock: 1296, 1416 and 1512 MHz

The R36S's RK3326 has four Cortex-A35 cores in one cluster on one clock (one cpufreq policy). How fast games and DOS run is decided
mostly by that clock: the performance governor changed nothing on the unit because schedutil already held the top clock under load
(`RUNTIMES.md`, fourth Runtime check). What is left is the top clock itself. This page covers what the image offers, how a game or a check
asks for it, and what is still to measure.

## What each kernel offers

| Kernel | Table (MHz) | Source |
|---|---|---|
| Mainline 6.12 `px30.dtsi` | 600, 816, 1008, 1200, **1296** (1.35 V) | kernel.org, read 2026-12-06 (`FIRMWARE-RESEARCH.md`) |
| Rockchip's 4.4 (develop-4.4 `px30.dtsi`, what the R36S shipped with) | 408 to **1512**; 1416 and 1512 at **1.35 V** for the slowest-graded chips (L0, L1), 1.30 V (L2), 1.25 V (L3) | github.com/rockchip-linux/kernel, read 2026-12-08 |
| ROCKNIX (`rk3326.dtsi`, commit `da68568`) | adds **1416** at 1.35 V as `turbo-mode` (and drops 600, 816 and 1200) | read 2026-12-08 |
| **Pockette (kernel patch 0007)** | mainline's table, plus **1416 and 1512 at 1.35 V as boost entries** (`turbo-mode`) | this repository |

Why 1.35 V is safe to ask for: it is the voltage mainline already uses for 1296 MHz, the ceiling of the `vdd_arm` regulator in the board's
tree (`regulator-max-microvolt = <1350000>`), and the voltage Rockchip's own kernel gives 1416 and 1512 MHz on its slowest-graded chips.
The kernel's PLL and CPU clock tables (`clk-px30.c`) have both rates. The vendor kernel also chose lower voltages for better-graded
chips (from the OTP's leakage and the chip's own oscillator); mainline does not do that, so every chip gets the most voltage, which costs
some heat and battery but never stability.

**Boost entries are off until asked for.** `turbo-mode` keeps 1416 and 1512 out of use while `/sys/devices/system/cpu/cpufreq/boost` is 0,
which it is at boot. The menu, the boot and idle stay on the plain table (1296 MHz at most). The thermal trips still apply at every clock:
the SoC zone throttles from 85 C (passive trips at 70 and 85 C, critical 115 C, in `px30.dtsi`; not yet seen on our kernel).

## How a game or a check asks for a clock

`/usr/lib/pockette/clock.sh` (sourced by `pockette-run-game`, `pockette-dos-check`, the menu and the report):

- `pk_clock_set GOVERNOR MHZ` switches boost on only for a clock above the plain table, caps the policy at the clock asked, and refuses
  (saying why, changing nothing but the governor) a clock the kernel does not offer, or boost that cannot be switched on. `pk_clock_restore`
  puts the governor, boost and cap back as they were.
- **The game clock:** `POCKETTE_GAME_MHZ`, else the first line of `pockette/game-mhz.txt` on the boot drive (for example `1416`), else
  none: the plain table. Every game started from the menu, the Runtime check's games and the DOS IO Check run at it, under the performance
  governor, and everything is put back when the game ends. The game's log says `clock: performance, 1416 MHz at most, boost on (1416 MHz asked)`.
- The device report has a `cpu clocks` line: the clocks offered, the boost entries, the state now and the game clock.

**No default above 1296 MHz** until the Clock check's figures on a unit decide it, weighed against heat and battery.

## The Clock check

*Checks and reports > Clock check* in the menu (`pockette-dos-check --driver panfrost --mhz tops`) runs IO Checker for DOS's self-run
(`DOS-RUNTIME.md`) on Panfrost at 1296 MHz and at each boost clock, lowest first. Before each higher clock it waits until the SoC is back
within 3 C of where the first run started (up to 3 minutes), so each clock starts about as warm. It writes `dos-check-N.txt` as usual, with
one column a run, and a narrow table the menu shows:

```
MHz                 1296   1416   1512
US 32 + FM 18 + P    93*    97     99
kept up              1/2    2/2    2/2
lowest MHz          1296   1416   1512
peak C                60     60     60
watts               1.90   1.90   1.90
(* late: under 97 %)
```

(figures from the test's fake DOSBox, not a unit). *lowest MHz* below the clock asked means the thermal trips throttled the run. IO
Checker goes in `DOS/IOCHECK` on the games card. About 3 minutes a clock plus the cool-downs, so 10 to 15 minutes.

`pockette-dos-check --mhz "1296 1512"` picks the clocks; any clock the kernel offers can be named.

## On the unit

**First Clock check** (u-a1a10604, Pockette 0.0.10 plus patch 0007, graphics image, mainline 6.12.121, Panfrost, 2026-12-08, `dos-check-4/`):
the device report lists `1416000 1512000` as boost entries, so the kernel offers them. IO Checker's sound loads, clock % of real time:

| Load | 1296 MHz | 1416 MHz |
|---|---|---|
| UltraSound 14 / 24 / 32 | 93 / 93 / 92 | **100 / 99 / 99** |
| FM 9 / 18 | 97 / 93 | **100 / 100** |
| US 32 + FM 18, + PCM | 83, 81 | 81, 87 |
| all + speaker + LPT 8 / 16 | 69 / 73 | 76 / 78 |
| **kept up (97 % or more)** | **1 of 9** | **5 of 9** |

Frames rose from 32 to 34-35 a second on the single loads. **The unit froze after the 1416 MHz run**: the heartbeat stopped with the bar at
2 of 3 (the cool-down before 1512 MHz, or the switch to it); no 1512 file was started. The heat, draw and kernel log were in memory and
were lost, so it is not known whether 1512 MHz at 1.35 V or something during the cool-down at 1416 froze it. Since then each step of the
check is written to `dos-check-N/steps.txt` on BOOT and flushed (time, clock, heat, what it is about to do), with the kernel log's last
lines in `kernel-tail.txt` and each run's samples beside it, so a second freeze shows where it stopped.

## What is not known yet

- Whether this unit is stable at 1512 MHz under mainline's fixed voltage (the first try froze, above), and at 1416 MHz for long; how much DOS gains (r3i6nos's baseline at 1512 MHz on
  the stock kernel kept seven of nine loads; ours at 1296 kept none, 62 to 96 %), and what it costs in heat and battery.
- Stability beyond IO Checker: a long run (the Runtime check at the chosen clock, then a game for 30 minutes) before any default changes.
- Better-graded chips could run the boost clocks at a lower voltage (the vendor's L2 and L3 tables); mainline has no way to pick a table
  from the OTP. Only worth it if the heat or battery figures ask for it.
