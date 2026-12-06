# R36S audio: what is known, for any custom firmware (written 2026-12-06)

**Read this first if you are building firmware for the R36S (RK3326, genuine boards) and sound does not come out of the speaker.** Everything below was measured on **one unit** (Panel 4, the maintainer's)
or read from a named source; each fact says which. **Untested** says what has not been tried. The stock-kernel side is also in `../r3i6nos/docs/SOUND.md` and `hardware-findings.md`; this page adds the mainline side
and the cause of the silent speaker. Raw captures are kept on the maintainer's machine (they carry network details); the method is in the last section.

## The hardware
- **Codec:** the RK817 PMIC's built-in codec, on **I2C bus 0, address 0x20** (kernel name `0-0020`; its audio registers are **0x12 to 0x4f**), fed by **I2S1** (`ff070000.i2s`, 2 channels, `mclk-fs` 256). One ALSA card (`card0`).
- **Outputs:** `SPKO` (the class-D speaker driver, which the board's speaker is wired to), `HPOL`/`HPOR` (the 3.5 mm jack). Mic: `MICL`. The headphone-detect pin is **GPIO2_C6** (global GPIO 86).
- **Detect polarity:** the stock device tree sets it **active low** (`hp-det-gpio = <&gpio2 22 GPIO_ACTIVE_LOW>`, measured with the Panel 4 stock dtb) and so does TreeOS's; ROCKNIX's R36S tree writes `GPIO_ACTIVE_HIGH`.
  On the unit with nothing plugged in the pin read **high**, which is "not inserted" under active low. Plugged-in behaviour: **untested** (the jack switched nothing during these tests: the route was forced).
- **No separate amplifier pin:** the stock tree has no GPIO-driven regulator, hog or `spk-ctl` property for audio (only `vcc3v8_sys` as a fixed regulator). Its codec node carries `hp-volume = 20` and `spk-volume = 3`, which are the vendor driver's gains.
- The boost rail `usb_midu` (5.0 V, RK817 `BOOST`) is on in the mainline trees and on the unit; the speaker did not need anything more from regulators.

## Stock kernel (4.4.189, Rockchip BSP driver)
The only output control is **`Playback Path`** (`OFF`, `SPK`, `HP`, `SPK_HP`, ...); it starts at `OFF`, so nothing plays until something sets it. The DAC level comes from the device tree, with no mixer volume.
This unit's speaker is **loud** on it (a 1 kHz tone through `Playback Path` = SPK, heard by the maintainer). See r3i6nos `docs/SOUND.md` for the rest (softvol, `Boost`, USB headphones).

## Mainline kernel (6.15.6, TreeOS's device tree; the mainline `rk817_codec.c` driver)
Controls: `Headphones Jack` (a **CARD**-level boolean, read with `amixer cget iface=CARD,name='Headphones Jack'`; a plain `name=` lookup fails), `Master Playback Volume` (0 to 255, **-95 dB to 0 dB**, 0.375 dB a step),
`Master Capture Volume`, `Mic Capture Gain`, and **`Playback Mux` (`HP` or `SPK`)**.
- **Defaults at boot are silent for the speaker:** `Playback Mux` = **HP** and `Master Playback Volume` = **125 (about -48 dB)**. Set both on purpose. (Found with a tone that was routed to the empty headphone output.)
- **DAPM is correct for the speaker** (verified through `/sys/kernel/debug/asoc/.../dapm`): with `Playback Mux` = SPK, `Playback`, `SPK DAC`, `SPKO`, `Speaker` and every class-D stage show **On**, the headphone stages **Off**, `DAC Mute Off` On, `Enable Class D` On.
  **The speaker is still silent**, so look below DAPM.
- **The cause: the headphone charge pump.** On this board the speaker is silent unless the **headphone charge pump** is running. The mainline driver powers it only on the headphone route. The stock kernel has it on in speaker mode.
  Register **`0x3f AHP_CP`**: stock **`0x11`**, mainline **`0x09`**. Setting **bit 4 (pump on) and clearing bit 3 (the pump's discharge LDO)** makes the speaker play. The driver itself says the speaker output and the left headphone pin are internally the same.
  Writing it live: `i2cset -f -y 0 0x20 0x3f 0x11` (the kernel owns the device, hence `-f`). Verified by listening, on one unit, after the route was set. The headphone pre-amp and output-stage bits in `0x3d` are **not** needed by themselves
  (written alone, silent), and neither are the class-D over-current bits (`0x41`), the mute-ramp bits (`0x40`), the DAC power bits (`0x2f`), the mute/mixer register (`0x38`) or the volume registers (`0x31`, `0x32`, `0x39`, `0x3a`).
- **Persistence:** once the pump is on it stayed on through later streams and route re-selects in the tests (DAPM only writes when a widget changes state). A route change to HP and back may switch it off again: **untested**; the image's `pockette-sound` re-applies it after every route choice.
- **Levels:** `Master Playback Volume` 215 (about -17 dB) with a half-scale square wave was **very loud** on the speaker; 190 on headphones was clear. For soft cues (sine notes at 0.12 of full scale) **170 (about -32 dB)** is the starting value (not yet listened to on the speaker: pending).
- **Cost:** the pump is a little extra idle current on the speaker route: **not yet measured**.

## Things that cost time (all hit on this board)
1. **Nothing plays after boot** until the route and volume are set (see the defaults above).
2. **The card is exclusive in TreeOS:** its EmulationStation holds the PCM open and running while idle, and the default ALSA device is the raw hardware, so a second program gets `Device or resource busy` (-16). Use dmix, or close the stream when idle.
3. The sound card appears about **2.8 s** into the kernel (6.15.6), via the `snd_soc_rockchip_i2s` **module** in TreeOS's build; the power key is a module too (`rk805_pwrkey`, 3.7 s). A first-boot script must wait for `/proc/asound/card0`.
4. **`pgrep -x emulationstation` finds nothing:** the kernel truncates process names to 15 characters.
5. `aplay` exiting 0 and DAPM showing the speaker On does **not** mean sound is coming out; only a listener or the register comparison below shows it.
6. The card's name differs by tree: `rockchip,rk817-codec` (stock, TreeOS) against `rk817_int` (ROCKNIX): do not hard-code it.

## What to do in a new firmware (checklist)
1. Wait for `card0`; set `Playback Mux` from the jack (`HP` when plugged, `SPK` otherwise) and a deliberate volume (soft cues: about 170; the speaker is loud above about 200).
2. On the speaker route set `AHP_CP` (`0x3f`) to stock's `0x11` (read it, set bit 4, clear bit 3) until the kernel does it. **The proper fix is a small patch to the mainline codec driver** (power the charge pump on the speaker route); it would help every R36S on mainline (roadmap item; not yet written).
3. Share the output (dmix or a server) so a menu and a port can both play; close idle streams.
4. Check the headphone-detect polarity with headphones in (`amixer cget iface=CARD,name='Headphones Jack'` should read `on`).

## How this was found (so it can be repeated on another unit or board)
1. Boot a card whose speaker works (here r3i6nos's stock kernel) and the mainline system; on each, set the speaker route, play a steady tone (`tools/spike/codec-dump.sh`) and dump the codec's registers from regmap debugfs (`/sys/kernel/debug/regmap/0-0020*/registers`).
2. Compare them register by register, named from the kernel's `include/linux/mfd/rk808.h` (`tools/spike/regdiff.py`): seven codec registers differed.
3. On the mainline system set the stock values live with `i2cset`, cumulatively then one at a time (`tools/spike/speaker-experiment.sh`, `speaker-isolate.sh`), listening after each: the speaker started at `0x3f` = `0x11`.
4. DAPM and PCM state: `mount -t debugfs none /sys/kernel/debug`, then `find /sys/kernel/debug/asoc -path '*dapm*' -type f` (`tools/spike/audio-debug.sh`).

**Limits:** one unit, one panel revision, one kernel (6.15.6) and one device tree (TreeOS's); the stock capture is the 4.4.189 BSP driver. Other R36S revisions or clones may differ (clones are out of scope).
