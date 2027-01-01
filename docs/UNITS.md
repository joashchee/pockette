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

## On the card

**The data card first** (2026-12-17): with a data card open, every report, log, benchmark and check result goes to `pockette-units/<id>/` on it,
so a unit's results are harvested from one place. With none, the same folder on BOOT. `unit.txt`, `index.tsv`, `card-id` and the battery's
history and measurements stay on BOOT, where the system reads them back. What is in BOOT's folder (early boot files, a session without the data
card, those state files) is copied to the data card when it opens and at shutdown; a file of another run with the same name is kept beside it
(`.before-<time>`). Each shutdown adds `kernel-<time>.txt` (the last ten). Apps' own reports stay in their folders on the data card.
`tests/test_report_place.sh`; not in an image yet.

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

## Keeping what comes back

Each time a card returns: `tools/keep-reports.sh` (every mounted card with results) copies every unit's folder to `units/<id>/`, the data card's apps' reports to `units/apps/<card id>/` (ignored by git; nothing kept is overwritten or removed),
and a unit that is new, or ran something new, gets its row in `UNITS-TESTED.md`, so a later test can be aimed at a variant.

## Where it runs

`S06unit` at boot (right after BOOT is mounted and the modules load) runs `pockette-unit register`: the ID, `unit.txt`, `index.tsv`.
The menu's bar shows the unit ID; the device report and the measuring report print it. Every tool that saves a result writes to the
unit's folder (`pockette-unit dir`). Results from before 2026-12-07 stay in `pockette-spike/`.

**Its hash changed with the loader** (seen on `u-a1a10604`, 2027-01-01: `fp-5658fa6b` to `fp-45dde16c`): it takes in the memory Linux has, 8 MB more with Pockette's loader, and the GPIO line count. Compare only hashes from
the same release.

## The fingerprint (step 3, 2026-12-07; tested against fakes, not run on a unit)

The measuring report's `fingerprint` step, before any load:
- **Genuine RK3326 first:** four Cortex-A35 (part 0xd04), about 1 or 2 GB (2 GB added 2026-12-13), a readable OTP. `S06unit` runs the same check at boot and leaves
  `/run/pockette/clone-suspect` when it fails; the menu then refuses the four labs that write codec registers or play loud tones.
- **Panel ID:** our panel driver reads DCS 0xda, 0xdb, 0xdc and the power mode 0x0a once after the display is on and logs
  `r36s: panel id: ...` (kernel patch 0006); the report takes it from the kernel log. Other panels' drivers log nothing yet.
- **Display:** the DSI connector, its status and first mode.
- **RK817:** chip name and version (0xed, 0xee) and the codec's registers 0x12 to 0x4f at boot (`codec-bootN.txt`), from regmap debugfs.
- **GPIO:** the whole table (`gpio-bootN.txt`), lines and claimed lines.
- **SDIO:** vendor and device of anything there (Wi-Fi), or none.
- **Pad:** input device names, and each stick axis at rest with its range (evtest's header, one second).
- **Battery:** design and learned capacity.
- **Model hash** `fp-...`: one hash of what should be equal on two units of the same model and revision (CPU, memory to 10 MB, panel ID,
  RK817 ID, SDIO, input names, GPIO line count). Written with the panel ID and the genuine result to `fingerprint.txt`; `S06unit` copies
  them into `unit.txt` and `index.tsv` at the next boot.

## The tester sheet (step 4)

`docs/TESTERS.md`: one page for anyone given a test card: genuine boards only, the board label, what to do on the console (a dark
screen is a result too), the questions in `notes.txt`, what to send back and what the folder does and does not hold.

**Safety:** genuine RK3326 R36S only. On a unit whose panel is not Panel 4 the screen stays dark, but the boot, the cues and the report on
BOOT still work; that is how other panels' units report back.
