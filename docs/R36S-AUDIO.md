# R36S audio: what is known, for any custom firmware (written 2026-12-06)

*Copied from the ansiapps R36S notes, 2026-12-07; corrections go there first. The newest findings (HP route plays the speaker, the speaker is left-only,
the jack cuts the speaker, the SPK route needs `0x3d` and `0x2f`) are in the sections dated 2026-12-07 below.*

**Read this first if you are building firmware for the R36S (RK3326, genuine boards) and sound does not come out of the speaker.** Everything below was measured on **one unit** (Panel 4, the maintainer's)
or read from a named source; each fact says which. **Untested** says what has not been tried. The stock-kernel side is also in r3i6nos's `docs/SOUND.md` and `hardware-findings.md`; this page adds the mainline side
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
- **Correction (2026-12-07, the menu image's first runs):** with `AHP_CP` = 0x11 set from a COLD boot (route SPK, Master up to 215, a half-scale 1 kHz sine) the speaker was **silent**, while the forced headphone route played (heard at Master 145) and the 3.5 mm detect pin (`gpio-86`) never changed in the Jack watch. So "the pump alone is enough" is **not confirmed**: it was read from a codec already warmed by the earlier live writes (`speaker-isolate.sh`). The stock capture of a working speaker also has `0x3d` = 0x80 (headphone stages on) and `0x2f` = 0x00, `0x38` = 0x10, `0x40` = 0xa5; the menu's **Speaker lab** writes those in steps while a tone plays to find which are needed (`docs/MENU.md`).
- **Result (2026-12-07, the maintainer, on the unit): with `Playback Mux` forced to HP the tone was heard from the SPEAKER**, at Master 145 (130 was not heard; 0x3d reads 0x80 on that route, the stock value). So on this board the **HP route drives the speaker too**, as r3i6nos found on the stock kernel (`HP` always, the speaker played and the jack was said to cut it off). Pockette's default is now **HP always** (`POCKETTE_ROUTE`, or a one-line file `pockette-route` on the boot drive: `HP`, `SPK` or `jack`), with no charge-pump write. Whether the speaker goes quiet when headphones are plugged in is **not yet tested** (the 3.5 mm detect pin never moved in the Jack watch); the sound check's "speaker silent with headphones" step tests it.
- **Speaker lab (2026-12-07, run twice on the unit, same result):** on the SPK route, with the pump on, the speaker stays silent after writing `0x3d` = 0x80 alone, and **sounds once `0x2f` = 0x00 is also written** (all DACs powered, as on the stock kernel). So the SPK route needs `0x3d` = 0x80 **and** `0x2f` = 0x00 (the pump was already on); the HP route has both set by the driver (`0x2f` = 0x04, `0x3d` = 0x80), which is why HP plays through the speaker. Pockette stays on HP. Heard at Master 130 on HP.
- **The sound check was inaudible for a different reason:** it ran at the saved Master 120 with a tone of 0.10 full scale, about 20 dB below what was heard. The check now raises Master to 150 for itself and uses a 0.35 tone.
- **Channels (2026-12-07, the maintainer, on the HP route):** the **speaker plays only the LEFT channel** (mono, as r3i6nos found); with 3.5 mm earphones in, **only the left earphone sounded and the speaker went silent** (so the jack DOES cut the speaker in hardware, even though the detect pin never moves); taken out, the speaker played again (left only). On HP the driver leaves `0x2f` = 0x04 where stock has 0x00; the menu's **Right earphone lab** writes 0x2f = 0x00 (then 0x38, 0x40, 0x41 as stock) while a right-only tone plays, to find the fix. Meanwhile the image's ALSA default device **mixes both channels into one** (`/etc/asound.conf`, `pockette_mono`), so a program's right channel is not lost on the speaker; `pockette-sound mode stereo` (the menu's Output item) turns it off.
- **Persistence:** once the pump is on it stayed on through later streams and route re-selects in the tests (DAPM only writes when a widget changes state). A route change to HP and back may switch it off again: **untested**; the image's `pockette-sound` re-applies it after every route choice.
- **Levels:** `Master Playback Volume` 215 (about -17 dB) with a half-scale square wave was **very loud** on the speaker; 190 on headphones was clear. For soft cues (sine notes at 0.12 of full scale) **170 (about -32 dB)** is the starting value (not yet listened to on the speaker: pending).
- **No amplifier switch anywhere (read 2026-12-07, sources only, no unit):** TreeOS's `rk3326-r36s.dts` (commit `326a977`) and the stock Panel 4 tree have no
  amp-enable GPIO, regulator, hog or `use-ext-amplifier`, and mainline `rk817_codec.c` (v6.12.60) reads no amplifier property; `SPKO` and `HPOL` both hang off
  `Playback Mux`. With the speaker left-only, playing on HP and cut by the jack in hardware, the likeliest wiring is the speaker fed from HPL behind the socket's
  switch (through an always-powered amp, if any). **So Pockette's kernel describes it rather than patches it:** the HP route for the speaker, and the sound
  card's routing says `"Speaker", "HPOL"`; a driver patch for the SPK route is needed only if a board turns up where HP does not reach the speaker.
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
2. Use `Playback Mux` = HP for the speaker (it plays there, and the jack cuts the speaker by itself); describe it in the dts (`"Speaker", "HPOL"`). The SPK route needs `AHP_CP` (`0x3f`) = `0x11`, `0x3d` = `0x80` and `0x2f` = `0x00` written by hand; a codec driver patch for it is needed only if a board turns up where HP does not reach the speaker (2026-12-07).
3. Share the output (dmix or a server) so a menu and a port can both play; close idle streams.
4. Check the headphone-detect polarity with headphones in (`amixer cget iface=CARD,name='Headphones Jack'` should read `on`).

## What r3i6nos learned that applies here (read 2026-12-07; the full table is in `MENU.md`)
- A route set **once at boot** is wrong after the next jack change. r3i6nos's own first image gave no sound with headphones in at boot until something set the path again, so its sound helper re-sets it on every `SW_HEADPHONE_INSERT` event. Pockette's `pockette-sound` used to run only at boot: **`pockette-hotplug` now runs it on every jack change**, and `apply` re-takes the charge pump after the driver has settled.
- On the stock kernel `HP` was the one path that always played (the jack cut the speaker off by itself); the mainline Playback Mux is a real switch, so the follower is not optional.
- Check the jack **two ways** (the ALSA control and the input switch) and say when they differ: the detect polarity is the first thing that changes between device trees (stock active low, ROCKNIX active high).
- A sound check that only asks "did you hear it" cannot tell a wrong route from a missing pump from a muted level; the menu's sound check logs the route, the pump and the codec registers at every step.

## How this was found (so it can be repeated on another unit or board)
1. Boot a card whose speaker works (here r3i6nos's stock kernel) and the mainline system; on each, set the speaker route, play a steady tone (`tools/spike/codec-dump.sh`) and dump the codec's registers from regmap debugfs (`/sys/kernel/debug/regmap/0-0020*/registers`).
2. Compare them register by register, named from the kernel's `include/linux/mfd/rk808.h` (`tools/spike/regdiff.py`): seven codec registers differed.
3. On the mainline system set the stock values live with `i2cset`, cumulatively then one at a time (`tools/spike/speaker-experiment.sh`, `speaker-isolate.sh`), listening after each: the speaker started at `0x3f` = `0x11`.
4. DAPM and PCM state: `mount -t debugfs none /sys/kernel/debug`, then `find /sys/kernel/debug/asoc -path '*dapm*' -type f` (`tools/spike/audio-debug.sh`).

**Limits:** one unit, one panel revision, one kernel (6.15.6) and one device tree (TreeOS's); the stock capture is the 4.4.189 BSP driver. Other R36S revisions or clones may differ (clones are out of scope).
