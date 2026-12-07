# Panels: where the table comes from, and what may ship (assessed 2026-12-07)

**An assessment, not legal advice, and a decision for the maintainer.** Nothing here has run on a unit beyond Panel 4 (TreeOS's
driver, the maintainer's unit, `SPIKE-RESULTS.md`).

## What a panel entry is

Timings (640x480, porches, clock), the DSI lane count and flags, reset and power-up delays, and an **init sequence**: a list of DCS
register writes the panel needs before it shows a picture. The R36S's stock firmware keeps these in one DTB per panel revision
(`compatible = "simple-panel-dsi"` plus `panel-init-sequence`), which mainline does not understand.

## Where each candidate source stands

| Source | What it has | Licence | Fit |
|---|---|---|---|
| TreeOS `dts/panel-r36s.c` + `rk3326-r36s.dts` (commit `326a977`) | Panel 4 only, values read from the stock Panel 4 DTB | GPL-2.0+ (file header; `THIRD_PARTY_NOTICES.md`) | **Works on the unit** (TreeOS lit the panel). Ship it, with its header |
| Mainline `panel-newvision-nv3051d.c` (v6.12) | RG351V, RG353P, RK2023 panels; no R36S entry | GPL-2.0 | A home for an NV3051D-type R36S panel as a new table entry, upstreamable |
| ROCKNIX `generic-dsi` driver and `importpanel.py` (`stolen/overlay_server` commit `04e5e55`) | A driver that takes the init sequence from the device tree, and a tool that converts a stock DTB into an overlay | GPL-2.0 | ROCKNIX **generates overlays from the user's own stock DTB**; it does not ship a table of them |
| The stock firmware's DTBs | Every panel revision's sequence | No licence stated (vendor firmware) | Read facts from; do not copy the files |

## The question, assessed

- **The files** (the vendor's DTBs) carry no licence, so Pockette never ships them or a copy of them.
- **The values** in an init sequence are register addresses and the values the panel's controller needs: functional facts
  required for the panel to work, the same kind that fills every mainline panel driver (each one built from a vendor's
  sequence and accepted into the GPL kernel). Restated as a GPL driver entry with its provenance ("values read from the
  stock DTB for panel revision N"), the usual practice in the kernel is that this may ship. TreeOS does exactly that for
  Panel 4. Low risk, not no risk; a lawyer's look before the public beta stays optional insurance (as for `rkbin`).
- **Generating on the user's machine** from the user's own stock card avoids the question entirely, and the installer
  already plans to recognise a stock card and back it up (`ROADMAP.md`, section 6).

## Recommendation

1. **First slice:** Panel 4 from TreeOS's GPL driver, recorded in `NOTICE` with its commit and hash when vendored.
2. **Other panels, two routes, both GPL code only:**
   - **Import at install time:** when the user's stock card is in the reader (the backup step), the installer reads the panel
     DTB from it and writes the converted entry to the new card's BOOT (ROCKNIX's way). No vendor value is shipped.
   - **Shipped table:** an entry is added to the GPL driver only when an owner confirms it on their unit, with its provenance
     line; each stays "untested" until then (`FIRST-RUN.md`, the carousel).
3. Record the panel driver's licence and every entry's source in `NOTICE`.

**Decided (maintainer, 2026-12-07): Panel 4 only for now.** Routes for other panels are not chosen yet; this assessment stands for when they are.
