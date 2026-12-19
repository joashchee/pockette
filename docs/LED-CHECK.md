# The LED check

**Status (2026-12-12): run once on a unit (below); the baseline stop and the one-LED-at-a-time test were added after it and have not run.** It exists to answer one question: which LEDs on the R36S can software reach, and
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

## First run (2026-12-12, `led-check-1`) and what it added

The kernel listed **three** LEDs: `red:charging` (GPIO0_B5, active high), `blue:status` (a PWM LED, `heartbeat` by default) and `led` (GPIO2_B5, ours, off by default); all accepted the writes and
read them back. The maintainer saw: **a blue LED blink**, and **the red LED stay on (the charger was in)**; the check had only asked "did it change?", so it could not say which of the three was which, and
`led`'s steady states were "not seen". So the check now asks differently:

- **A baseline first**, before anything is touched: is a BLUE LED lit or blinking, is a RED one lit? The screen lists what the kernel says each LED is doing (the blue one blinks on its own from boot).
- **One LED at a time:** while a LED is tested every other listed LED is switched off (and all are put back at the end), so a light on the board is that LED's.
- **Absolute questions:** "is any LED lit now, apart from the red charging LED and the power LED?" at OFF and at ON, "is any LED blinking?" at the blink. Lit at OFF with dark at ON is reported as **probably active low**
  (the board file says active high); dark at OFF and lit at ON as the file says.

## Next

Run it again with the charger out (so the red LED is not the charger's), and read the baseline and the polarity lines: which sysfs LED is the blue one, and is `led` inverted? Then decide: off at sleep, a status
blink, or leave it. `tests/test_led_check.sh`.

**From another firmware** (2026-12-19, read, untested by us: [djparentx/But-My-LEDS-Are-Green](https://github.com/djparentx/But-My-LEDS-Are-Green), MIT):
on stock kernels the two-colour status LED is GPIO 77 (GPIO2_B5, our `led`): 1 is red, 0 the other colour (blue in the stock scripts, green by
that author). Look for the colour at both values on the next LED check.
