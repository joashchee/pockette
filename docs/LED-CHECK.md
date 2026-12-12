# The LED check

**Status (2026-12-12): written and tested against a fake `/sys/class/leds`; never run on a unit.** It exists to answer one question: which LEDs on the R36S can software reach, and
could Pockette switch one off, or pulse it, while the unit sleeps?

**What is known.** The board file Pockette's kernel is built from (TreeOS's, `patches/0004`) declares one `gpio-leds` LED on GPIO2_B5, off at boot; its comment calls it the vendor LED from
the clone boards' own driver and meant it for diagnosis. The kernel has the LED drivers and the `timer`, `heartbeat` and `default-on` triggers built in. On a unit (2026-12-12,
`sleep.txt`) **the power LED stays lit in sleep**, which is the board's own behaviour; since our board file keeps the GPIO LED off, the lit one is probably wired to the power or charge
circuit and out of software's reach. Nobody has looked at `/sys/class/leds` on a unit.

**What it can and cannot do in sleep.** A GPIO LED can be switched off before suspend if its pin keeps its level while suspended (not known). **It cannot pulse while the board sleeps:**
a kernel trigger needs the CPU, the RK817 has no LED output, and a pulse would need a LED on a PWM line that stays powered or a timer that wakes the unit now and then (which costs battery).

## What it does

- The device report has a **leds** section: each LED in `/sys/class/leds` with its level, trigger and device link, or "none". Nothing is written.
- *Checks and reports > LED check* (`pockette-led-check [--hold SECONDS]`) takes each LED through **off, on (its maximum) and blinking** (the `timer` trigger), 3 s a step, says the step on the
  screen, reads each level back, and puts every LED back as it was. It writes `led-check-N.txt` in the unit's folder. A write the kernel refuses, or a level that does not read back, is a FAIL;
  **what changed on the board is for the person to say** (an ASK line per LED: which colour and where).
- A LED wired straight to the power or charge circuit is not in `/sys/class/leds`, so it is not touched; the check says so when there are none.

## Next

If a LED changes: say which, then decide whether Pockette switches it off at sleep and back at wake (`pockette-sleep`), or sets it to a slow blink while awake as a status. If none: the lit LED is
hardware and only a hardware change (or none) helps. `tests/test_led_check.sh`.
