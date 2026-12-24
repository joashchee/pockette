# Battery run-down

*Settings > Battery > Battery run-down* (`pockette-calibrate`, 2026-12-19; **not run on a unit**) records a unit's discharge curve: every cell is a
different age. It asks how to start: **A** with sounds or **X** silently. B stops it.

## How it runs

Charge full, unplug, choose it. It runs one busy core with the sound device open and the screen on, records voltage, current, charge and heat
every 30 s, stops at 3.45 V and powers off (hours). `battery-curve.tsv` then holds the voltage at every 5 % of the charge that really came
out, and the capacity in mAh. *Settings > Battery > Status* shows the charge by that curve beside the gauge's. A run that ends with the battery
dying is still analysed when you open *Run-down results*, and is marked partial (not used) unless it reached 3.45 V from 4.05 V or more.
Voltage sags with load, so the curve is closest for loads like a playing music app. A charger plugged in voids the run.

The idea of a curve from a full discharge is also
[djparentx's R36S Battery Calibration Tool](https://github.com/djparentx/R36S-Battery-Calibration-Tool) (MIT), for ArkOS; no code of it is used.
Beside it, the running [capacity calibration](CLOCK-AND-BATTERY.md) keeps measuring in ordinary use.

A fuller "Device calibration" (stress tests of clocks, GPU, sound and cards) was in 0.0.17 and was taken out on 2026-12-19: on the unit it
found no clock worth changing and froze in its GPU stage.

`tests/test_calibrate.sh` (fake parts).
