# Device Calibration

*Device calibration* (in Settings on the text menu; its own window on the graphical one; `pockette-calibrate`, 2026-12-19; **not run on a unit**) stresses what a unit has,
finds its lowest and highest useful CPU clocks and what each costs, and records its battery's discharge curve. Every R36S differs: the
chip's grade, the panel, the age of the cell.

Both runs ask how to start: **A** with sounds (the soft ping while it works, the done or error tone), **X** silently, so as not to disturb
anyone: no sound at all, progress and errors on the screen only. The sound stage plays silence either way, so its figures are the same.

## Full calibration (about 25 minutes, charger out, no USB headphones)

| Stage | What it does | What it gives |
|---|---|---|
| Idle | each governor (schedutil, performance, powersave where offered) | idle watts |
| Screen | backlight at 100, 50 and 20 % | watts a step |
| CPU | each clock up to 1416 MHz, one core and four, hashing with every result checked | MB/s, watts, heat, wrong results |
| Sustained | four cores for 5 minutes at the highest clock that computed right | the clock the unit holds under its thermal governor |
| Sound | each clock: 256-frame periods while three cores are busy | underruns; the lowest clock from which sound stays clean |
| GPU | kmscube off screen at each GPU clock | frames a second, watts |
| Memory | the Memory check (copy speed, memtester) | errors |
| Storage | raw read of both cards; a write on the data card only | MB/s |
| USB | lists what is plugged in | (not stressed) |

The report is `calibration-N.txt` in the unit's folder (the data card when one is open); the figures the system reads back are
`calibration.conf`, on BOOT. B stops a run; clocks, governor and brightness are put back, also after an error.

**Safety.** No over-volted clock (nothing above 1416 MHz, whatever the opt-in says). A stage stops at 95 C. The speaker is sent silence only,
so its draw at volume is not measured (loud test tones can over-drive some clones' speakers). Refused under 25 % charge on battery. Each step
is written to `calibration-steps.txt` and flushed first, so a freeze shows where it happened.

## Use the results

Nothing changes until you choose *Use the results*. It raises the CPU's lowest clock to the lowest one with clean sound (more idle draw if
that is above 600 MHz: see the report's figures), and games stay at 1296 MHz if 1416 did not compute right (unless you set *CPU speed for
games* yourself). It applies at every start, on that unit only. *Stop using the results* puts it back.

## Battery run-down

Charge full, unplug, choose it. It runs one busy core with the sound device open and the screen on, records voltage, current, charge and heat
every 30 s, stops at 3.45 V and powers off (hours). `battery-curve.tsv` then holds the voltage at every 5 % of the charge that really came
out, and the capacity in mAh. *Settings > Battery > Status* shows the charge by that curve beside the gauge's. A run that ends with the battery
dying is still analysed when you open *Calibration results*, and is marked partial (not used) unless it reached 3.45 V from 4.05 V or more.
Voltage sags with load, so the curve is closest for loads like a playing music app. A charger plugged in voids the run.

The idea of a curve from a full discharge is also
[djparentx's R36S Battery Calibration Tool](https://github.com/djparentx/R36S-Battery-Calibration-Tool) (MIT), for ArkOS; no code of it is used.
Beside it, the running [capacity calibration](CLOCK-AND-BATTERY.md) keeps measuring in ordinary use.

## Not covered

Sleep draw, speaker and headphone draw at volume, sticks and buttons (*Button check*), Wi-Fi (no driver), USB devices' draw.

`tests/test_calibrate.sh` (fake parts).
