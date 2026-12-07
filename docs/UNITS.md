# Units: one card, many R36S (written 2026-12-07)

So the same test card can bring back results from several units and models, and every finding says which units it was seen on.
**Steps 1 and 2 are built; on the maintainer's unit (2026-12-07, our 6.12.121 kernel) the OTP read works:** the boot script and the
report both give `u-a1a10604` from `rockchip-otp0`, grading cells `cpu-leakage` 0x15 and `performance` 0x00. One unit only so far.

## The unit ID

- **From the SoC:** the RK3326's factory OTP holds a 16-byte `cpu_id` (mainline `px30.dtsi`: `otp: nvmem@ff290000`, cell `id@7`, length 16;
  driver `NVMEM_ROCKCHIP_OTP`, in our kernel config with `NVMEM_SYSFS`). The ID is `u-` and the first 8 hex digits of the SHA-256 of
  `pockette-unit:<cpu_id hex>`. **The raw serial is never written**, so reports can be shared.
- **Fallback, bound to the card:** with no readable OTP (or a blank one), `c-` and 8 hex digits made once and kept on the card
  (`pockette-units/card-id`). It says `id-source: card`, so results moved between units on one card are never mistaken for one unit.
- **The SD card's own ID:** `s-` and 8 hex digits of a hash of the card's CID, in every report, so "same card, other unit" is visible.
- Also read from the OTP: the `cpu-leakage` (0x17) and `performance` (0x1e) cells, the chip's grading, which can explain heat and clock
  differences between units.

## On the card (BOOT)

```
pockette-units/
  index.tsv            one line per unit this card has seen (rebuilt at every boot)
  card-id              only when a unit had no readable OTP
  u-3f9a21c7/
    unit.txt           unit, id-source, boots, kernels, memory, grading cells, sd-card, board-name, panel
    notes.txt          written by the tester on a computer: the board label from the back, anything odd
    report-boot1.txt   the measuring report, and every other result of this unit:
    sound-check-1.txt  device-report-N, pin-scan-N, jack-watch-N, ... (numbered per unit)
```

`index.tsv` columns: unit, id-source, boots, last-kernel, memtotal-kb, cpu-leakage, performance, sd-card, board-name, panel.

## Where it runs

`S06unit` at boot (right after BOOT is mounted and the modules load) runs `pockette-unit register`: the ID, `unit.txt`, `index.tsv`.
The menu's bar shows the unit ID; the device report and the measuring report print it. Every tool that saves a result writes to the
unit's folder (`pockette-unit dir`). Results from before 2026-12-07 stay in `pockette-spike/`.

## Still to do (`ROADMAP.md`, section 3)

3. The fingerprint section in the report (panel ID read over DSI, RK817 and codec registers at boot, GPIO snapshot, Wi-Fi present, pad
   names and stick ranges, battery design and measured capacity, clone markers first).
4. A sheet for testers: the board label, what to write in `notes.txt`, what to send back.

**Safety:** genuine RK3326 R36S only. On a unit whose panel is not Panel 4 the screen stays dark, but the boot, the cues and the report on
BOOT still work; that is how other panels' units report back.
