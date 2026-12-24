# The memory clock: the DDR from 332 to 528 MHz

The R36S's DDR3 runs at whatever clock the loader trained it at, **332 MHz**, for the life of the system: mainline has no PX30 memory
controller (DMC) driver, so nothing ever moves it. IO Checker for DOS measures 32 MB/s for memory copy inside DOSBox on our unit, and the
heaviest DOS sound loads still fall behind at 1416 MHz (`CLOCK.md`). The stock firmware and Arch R run the DDR faster.

*R36S knowledge: the DDR clock, the patches' effects and the BL31 and `vdd_logic` conditions are kept in `ansiapps-apps/r36s/HARDWARE.md`; this file keeps the checks and what is not done yet.*

## What the image does (kernel patches 0008 to 0013; written 2026-12-08)

The DDR's clock can only be changed by Rockchip's BL31 (the ARM trusted firmware the loader starts): the kernel asks for a rate through SIP
calls and pages it shares with BL31, and BL31 retrains the DDR. Arch R wrote a driver for that (`drivers/devfreq/px30_dmc.c`, from the vendor
kernel's protocol and ROCKNIX's driver structure); Pockette takes it unchanged:

| Patch | From | What |
|---|---|---|
| 0008 | Pockette, with Arch R's node and values (its 000 and 052) | the memory controller in the R36S tree: the completion interrupt, `vdd_logic` as its supply, one entry at **528 MHz, 1.1 V**, and the vendor DDR settings (drive strength, ODT, de-skew, the same in every stock R36S tree by Arch R's reading); the GPU's 200-400 MHz entries raised to 1.1 V (Arch R's 035) |
| 0009 | Arch R 050 | the SIP call numbers for the PX30's DDR interface |
| 0010 | Arch R 051 | the driver: asks BL31's interface version, shares the pages, sets the rate from the table, checks BL31 confirms it; any failure leaves the DDR as the loader set it |
| 0011 | Arch R 054 | the switch in the display's vertical blank (a switch mid-frame starved the display and crashed an R36S at 528 MHz) |
| 0012 | Arch R 067 | 666 MHz added behind a cap userspace has to lift (`px30_dmc.max_mhz=666`); held at 528 otherwise |
| 0013 | Pockette | the driver's PX30S refusal reads the chip's own bits instead of the vendor cpuinfo driver 6.12 lacks |

The GPU's floor: the GPU and the memory controller share the `vdd_logic` rail. The driver holds it at 1.1 V or more; Panfrost asking for
0.95 V at idle would clash with that, and Arch R found that below 1.1 V the rail does not hold a faster DDR (memory corruption under Panfrost).
The cost is a little idle power while the GPU is quiet: to measure.

Arch R's figures (its patches' own text, R36S "V22" and Soy Sauce boards, not ours): 528 MHz copies about a third faster than 332 (294 to 391
MB/s); 666 MHz about 15 % more again (memcpy 1153 to 1398 MB/s, latency 194 to 174 ns, glmark2 325 to 373), and passed memtester; 666 hung
boards without the DDR settings, so it is behind the cap.

## What it depends on

- **The loader's BL31** must have the DDR interface. Arch R uses rkbin's BL31 v1.37, which is what our own loader (stage 2b) is built with.
  TreeOS's loader, which the units boot through today, has BL31 v1.34, and it has the interface (`BL31 DDR interface 0x106` in a unit's kernel log). Without the interface the driver logs it and the DDR stays at
  332 MHz: no harm, no gain. The device report's `ddr clock` line and the Memory check say which happened.
- A **genuine RK3326**: the driver refuses a PX30S (RK3326S), whose BL31 needs a setup only the vendor kernel does.

## Checking it on a unit

1. Device report: `ddr clock: 528 MHz` (or `no DDR clock driver`, or a lower clock: then the kernel log says why).
2. *Checks and reports > Memory check* (`pockette-mem-check`): the DDR clock and the driver's kernel lines, a rough copy speed (1 GB through
   `dd`), and **memtester** over 128 MB (about 5 minutes): `mem-check-N.txt` in the unit's folder. A faster DDR clock that corrupts memory does
   it silently, so this, not a game, is the proof.
3. The Clock check (`CLOCK.md`) at the same CPU clocks as before: IO Checker's memory copy and the heavy sound loads against `dos-check-4`.
4. Panfrost under load (the Runtime check), since the GPU's voltage floor changed.

**Nothing here has run on a unit.** The patches apply to 6.12.121 with no fuzz and the driver compiles with warnings on (`W=1`); the
Memory check is tested against a fake memtester (`tests/test_mem_check.sh`).

## Not done yet

- 666 MHz: only after 528 is proven on the unit, and with Arch R's cap.
- `ramoops` (Arch R's 047), so a crash leaves its log (`ROADMAP.md`).

## Turning it off

The build also writes `rk3326-r36s-dos-nodmc.dtb` beside the usual dtb: the same tree with the `dmc` node's status set to `fail`, so the driver never probes and the DDR stays at the loader's 333 MHz. `image/reflash.sh /dev/diskN --dos --no-dmc` puts that one on BOOT; or copy the file over `rk3326-r36s-treeos.dtb` on BOOT by hand (only the dtb changes, no reflash of the root file system). Untested: the build step (the dtc round trip) and the unit.
