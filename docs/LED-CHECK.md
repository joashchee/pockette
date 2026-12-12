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
- *Checks and reports > LED check* (`pockette-led-check`) goes **step by step** (asked by the maintainer 2026-12-12). It names the LEDs, then for each one stops before it (A starts, B skips that LED) and puts it
  **OFF, then ON (its maximum), then BLINKING (the `timer` trigger)**, each state **held until you have looked and answered**: the screen says LOOK AT THE WHOLE BOARD and asks "did a LED go off / come on / blink?"
  (A yes, B no, X not sure). Each write is read back (a refusal or a level that does not read back is a FAIL); your answers are result lines (`seen:` PASS, or INFO when no LED showed it: the LED in
  `/sys/class/leds` may not be one you can see). B at the first stop cancels. Every LED is put back as it was. It writes `led-check-N.txt` in the unit's folder. Without `--steps` each state is held
  3 s and an ASK line is left instead.
- A LED wired straight to the power or charge circuit is not in `/sys/class/leds`, so it is not touched; the check says so when there are none.

## Next

If a LED changes: say which, then decide whether Pockette switches it off at sleep and back at wake (`pockette-sleep`), or sets it to a slow blink while awake as a status. If none: the lit LED is
hardware and only a hardware change (or none) helps. `tests/test_led_check.sh`.
