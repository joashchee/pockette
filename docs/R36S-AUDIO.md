# R36S audio: what is known, for any custom firmware (written 2026-12-06)

*Copied from the ansiapps R36S notes, 2026-12-07 (refreshed the same day); corrections go there first. The current state is in the next section;
the dated findings below it are how it was found, and an older line there is superseded by "Current state" where they differ.*

## Current state (one unit, Panel 4, mainline 6.15.6 with TreeOS's tree, 2026-12-07)

- **Use `Playback Mux` = HP for everything.** It plays the speaker, and with earphones in it plays the earphones while the jack's own contacts
  cut the speaker (in hardware: the detect pin plays no part). The SPK route is silent unless `0x3d` = 0x80 and `0x2f` = 0x00 are written by hand.
- **The speaker plays the left channel only**; no route or register setting tried makes it play the right. Mix stereo down to mono for it
  (Pockette's default ALSA device does: **not yet heard on a unit**; its first version could not be opened at all, see item 7 below).
- **Earphones play both channels on the HP route** with the driver's own registers (`0x2f` = 0x04, `0x3d` = 0x80): the right-earphone lab passed
  at its first step. An earlier "only the left earphone sounded" was not reproduced (likely a plug not fully in). Use TRS (3-contact) stereo plugs;
  TRRS earbuds are reported one-sided or quiet elsewhere (untested here).
- **The software jack detect never changed** with earphones in (ALSA `Headphones Jack` and the input switch): do not rely on it. Whether gpio 86
  itself moves is still to see (`/sys/kernel/debug/gpio` while plugging).
- **No amplifier switch** in the stock or TreeOS trees or the mainline driver (below); Pockette's kernel routes the speaker from HPOL in its dts.
- **Levels:** boot defaults are silent (Mux HP, Master 125). Heard on the speaker at Master 145 to 190 with a 0.35 to 0.5 tone; 215 with a half-scale
  square was very loud; soft 0.10 to 0.12 tones at 120 to 170 were inaudible. Pockette: default 150, keys capped at 190, cues at 0.35 (error
  0.40) and at 880 Hz or above (the speaker gave nothing at 440 Hz). The cues at this level are **not yet heard on a unit**.

**Read this first if you are building firmware for the R36S (RK3326, genuine boards) and sound does not come out of the speaker.** Everything below was measured on **one unit** (Panel 4, the maintainer's)
or read from a named source; each fact says which. **Untested** says what has not been tried. The stock-kernel side is also in r3i6nos's `docs/SOUND.md` and `hardware-findings.md`; this page adds the mainline side
and the cause of the silent speaker. Raw captures are kept on the maintainer's machine (they carry network details); the method is in the last section.

## The hardware
- **Codec:** the RK817 PMIC's built-in codec, on **I2C bus 0, address 0x20** (kernel name `0-0020`; its audio registers are **0x12 to 0x4f**), fed by **I2S1** (`ff070000.i2s`, 2 channels, `mclk-fs` 256). One ALSA card (`card0`).
- **Outputs:** `SPKO` (the class-D speaker driver; on this board the speaker plays from the HP route instead, see Current state), `HPOL`/`HPOR` (the 3.5 mm jack). Mic: `MICL`. The headphone-detect pin is **GPIO2_C6** (global GPIO 86).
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
- **Channels (2026-12-07, the maintainer, on the HP route):** the **speaker plays only the LEFT channel** (mono, as r3i6nos found); with 3.5 mm earphones in, **only the left earphone sounded (superseded: both channels play, see Current state) and the speaker went silent** (so the jack DOES cut the speaker in hardware, even though the detect pin never moves); taken out, the speaker played again (left only). On HP the driver leaves `0x2f` = 0x04 where stock has 0x00; the menu's **Right earphone lab** writes 0x2f = 0x00 (then 0x38, 0x40, 0x41 as stock) while a right-only tone plays, to find the fix. Meanwhile the image's ALSA default device **mixes both channels into one** (`/etc/asound.conf`, `pockette_mono`), so a program's right channel is not lost on the speaker; `pockette-sound mode stereo` (the menu's Output item) turns it off.
- **Persistence:** once the pump is on it stayed on through later streams and route re-selects in the tests (DAPM only writes when a widget changes state). A route change to HP and back may switch it off again: **untested**; the image's `pockette-sound` re-applies it after every route choice.
- **Levels:** `Master Playback Volume` 215 (about -17 dB) with a half-scale square wave was **very loud** on the speaker; 190 on headphones was clear. Soft cues at 0.12 of full scale turned out inaudible; the cues are now 0.35 (Current state).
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
7. **alsa-lib 1.2.15.3 aborts on a `plug` inside a `plug` inside a `plug`** (`snd_pcm_hw_param_get_min: Assertion '!snd_interval_empty(i)'`):
   the stereo-mode default device was one, and every runtime died at its first sound (mainline 6.12, 2026-12-07). Use one plug at the top,
   straight onto `hw:0` (a `route` mixer between is fine); reproduced and fixed against a stand-in for the card in Docker
   (`tests/test_alsa_default.sh`, 2026-12-08), not yet heard on a unit. ALSA's null device opens the broken chain, so it proves nothing.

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

## The I2S clock and the pitch (written 2026-12-15; **not run on a unit**)

Gizlet OS (github.com/gizlet/os `fc6640f`, Linux 7.1.2, measured on an R36S V30 and a V20) found mainline playing at the wrong rate: the kernel
leaves the I2S clock's source at 100 MHz, and the first playback (44.1 kHz needs more than 225 MHz there) moves it to the 1200 MHz PLL, twice
what the PX30's fractional dividers are rated for; pulses drop, and 48 kHz played at 20 to 41 kHz, 16 kHz at 7.5 to 11 kHz. Capping the
parents at 600 MHz, as Rockchip's own `px30.dtsi` does, fixed it there. Whether our 6.12 kernel does the same is not known: a pitch error of a
few per cent is hard to hear. **The sound check now measures it first:** it plays 4 s of silence at 16, 44.1 and 48 kHz straight to the
hardware (`hw:`, no resampling), times each, and logs the rate it really played at and `clk_i2s1_src`'s rate from debugfs; more than 3 % off
fails (`sc_rate`, `tests/test_sound_rate.sh`). If it fails, the fix is the cap in our tree.

**Measured on a unit (2026-12-15, `u-2c9ef08c`, kernel 6.12.121-pockette; the timing was later found wrong, see below):** 16 kHz played at about 15421 Hz (-3.6 %) with `clk_i2s1_src` at
100 MHz, 44.1 kHz at 43771 Hz (-0.7 %), 48 kHz at 46153 Hz (-3.8 %), the source then at **1200 MHz**. What is certain: the source went to 1200 MHz, as on Gizlet's units. The cap is a kernel patch (6.12 does not export the `*_src` clocks to the tree); the timing itself is good
to about 1 % (44.1 kHz lands within it). **Kernel patch 0018** (2026-12-15) caps what a PX30 fractional divider may take in at 600 MHz, as Rockchip's
own tree pins it. **On the unit with 0018 the source stayed at 600 MHz, but the timings did not change** (16 kHz gave 15421 Hz both times): the
one-play timing counted each play's start-up (about 0.15 s at 16 and 48 kHz, 0.03 s at 44.1 kHz) as slowness. So the "3.6 % slow" above is the
measurement, not the pitch. The check now times 1 s and 5 s and uses the difference. **With it (2026-12-15, on the unit, 0018 in): 16 kHz at 16000 Hz, 44.1 kHz at
44100, 48 kHz at 48120 (+0.2 %)**, the source at 600 MHz. The pitch is right; whether it was off before 0018 was never measured properly.

## USB audio (written 2026-12-09, asked by the maintainer; **not run on a unit**)

USB headphones and sound cards need our 6.12 kernel (`snd-usb-audio`, a module on the load list; TreeOS's kernel has none). With it:

- **A USB card that can play takes the default sound device while it is plugged in.** `pockette-sound` finds it with no tool: `/proc/asound/cardN/usbid` exists only for a USB card and `pcmDp` only
  for a playback device (a microphone alone is not an output). It writes `pcm.pockette_usb "hw:CARD=<id>,DEV=<n>"` and `pcm.!pockette_out "pockette_usb"` into `/run/pockette/asound-out.conf`
  (by card id, so a different card number does not matter), straight to `hw:` under the default plug (alsa-lib aborts on a plug inside a plug inside a plug). It is **stereo**: the mono mix is for the
  board's left-only speaker. A program that already has the sound device open keeps it until it opens it again (a running game stays on the speaker until restarted).
- **`pockette-hotplug` follows plug and unplug** (`usb_watch`: a glob and a few reads every second, no process, announced after two looks agree): it runs `pockette-sound apply` and toasts "USB audio connected (<id>)" or
  "USB audio removed". A card present at boot is routed by the boot's apply, without a toast. Two cards: the first.
- **The volume keys move the USB card's own playback volume**, not the codec's, in steps of 4 percent of its range, **capped at 75 percent of its range** (the speaker's cap is 190 of 255, also 75 percent): earphones
  sit in the ears. A level is shown as a percent of that cap. The first time a USB card is used it starts at about half the cap; the level is kept apart from the speaker's in `pockette-volume-usb` on the boot drive
  and comes back at the next boot. A card with **no volume control** keeps whatever level it has (its own buttons); the keys then toast that, instead of a level.
- The board's own output is set as usual, so it is ready when the USB card is unplugged. **Off switch:** `pockette-sound usb off` (a one-line file `pockette-usb-audio` on the boot drive; `auto` is the default) keeps sound on the board whatever is plugged in.
- `pockette-sound status` and the device report say which output plays and the card, its volume control and its level. `tests/test_menu_sound.sh` (a fake USB card in sh, dash and bash) checks the routing, the levels, the cap, the
  saved level, a microphone-only card, no volume control, the off switch and the toasts.
- **USB earphones stuttered where the speaker and the 3.5 mm jack played clean** (2026-12-15, on a unit, a high-speed USB-C headset on the OTG
  port; the player's own playback report found every buffer on time above ALSA). Below it the USB controller (dwc2, which in host mode
  handles each 125 us microframe itself) took about 10000 interrupts a second, all on CPU0, while schedutil moved the clock between 600 and
  1296 MHz about 100 times a second; the kernel log also showed `error -71` and `port1: disabled by hub (EMI?)` while the headset came up.
  **So while a USB card is the output, `pockette-sound apply` moves the controller's interrupt to CPU3 and raises the clock's floor to the
  top plain clock** (`usr/lib/pockette/usbaudio.sh`), and puts both back when the card goes. `pockette/usb-audio-hold.txt` on the boot
  drive, first line, to compare by ear: `off`, `irq` (the interrupt only), `clock` (the clock only) or a clock in MHz; nothing there means
  both at the top. The sound status and the device report have a `usb audio hold:` line. Tests pass with a fake interrupt table and
  clock; **not run on a unit**: whether it ends the stutter, which of the two does, and what it costs in battery. The port errors are a
  separate question (the port's signal and power; on a board with built-in Wi-Fi, the radio on the same lines).
  **Heard on both units the same day:** the stutter is gone (on the unit without Wi-Fi: smooth), the interrupt on CPU3 and the clock held,
  but a light background crackle is left on recordings played at 44100 Hz; tracker and MIDI music sound cleaner. The headset takes 48000 Hz
  only, so at 44100 ALSA's default plug converts every sample (alsa-lib's linear converter): a player at 48000 tells whether that is it.
  **It stayed at 48000** (2026-12-16), was not there in silence, and the same headset and song played clean on a Mac and on this R36S under
  r3i6nos's stock kernel: so it is in the data on our kernel. **The hold now also keeps CPU3 out of deep sleep** (PSCI `cpu-sleep`, 250 us to
  wake, two microframes); `sleep` in `pockette/usb-audio-hold.txt` leaves it allowed, to compare. Not run on a unit.
- **Untested on a unit:** that the OTG port runs a USB audio device (a USB keyboard enumerates and types there on our kernel, 2026-12-09, so host mode works; power for earphones and a hub with a keyboard are untested), that `hw:CARD=...` opens at the device's own rate and format through the plug, that the cap leaves enough
  level for a given pair, and the first time a card's controls are read (names other than `... Playback Volume`).

## How this was found (so it can be repeated on another unit or board)
1. Boot a card whose speaker works (here r3i6nos's stock kernel) and the mainline system; on each, set the speaker route, play a steady tone (`tools/spike/codec-dump.sh`) and dump the codec's registers from regmap debugfs (`/sys/kernel/debug/regmap/0-0020*/registers`).
2. Compare them register by register, named from the kernel's `include/linux/mfd/rk808.h` (`tools/spike/regdiff.py`): seven codec registers differed.
3. On the mainline system set the stock values live with `i2cset`, cumulatively then one at a time (`tools/spike/speaker-experiment.sh`, `speaker-isolate.sh`), listening after each: the speaker started at `0x3f` = `0x11`.
4. DAPM and PCM state: `mount -t debugfs none /sys/kernel/debug`, then `find /sys/kernel/debug/asoc -path '*dapm*' -type f` (`tools/spike/audio-debug.sh`).

**Limits:** one unit, one panel revision, one kernel (6.15.6) and one device tree (TreeOS's); the stock capture is the 4.4.189 BSP driver. Other R36S revisions or clones may differ (clones are out of scope).
