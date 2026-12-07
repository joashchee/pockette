# Next unit session: one sound sitting (written 2026-12-07)

Replaces the separate sound items in `ROADMAP.md`. About 30 minutes, the stage 1 menu image (already on the spare card), 3.5 mm
earphones, the USB Ethernet adapter, the unit charged and cool. Bring every file back from `BOOT/pockette-spike/`.

## Before

- Boot cold (off for a minute). Backlight as set by the image (105). Earphones out. USB Ethernet in only for step 6.

## Steps (menu items; A = yes or "I hear it")

1. **Sound check** (cold boot). Speaker: left tone heard? right? both? Then plug the earphones in when asked: left
   earphone, right earphone, did the speaker go silent, any pop. Unplug: speaker back? Saves `sound-check-N.txt`.
2. **Right earphone lab**, earphones in: does any step make the right earphone sound? Saves its file. If yes, which step
   (`pockette-sound` then writes it on the HP route).
3. **Jack pin scan**: before, earphones in, after. Saves the GPIO diff. This answers whether gpio 86 moves at all, so whether the
   detect is a device-tree polarity fix or a pin that never changes.
4. **Jack watch** with the earphones going in and out three times while it runs. Saves `jack-watch-N.txt`.
5. **Cue levels by ear**: run **Full report (2 min)**, which plays the soft `working` ping every 4 s and then `done`, at the
   default Master 150 on the speaker: heard at arm's length in a quiet room? Too quiet, right, too loud? Any click at start or end?
6. **Idle current on the HP route**: menu showing, nothing playing, 5 minutes, with the USB Ethernet adapter **out**; then
   the same with earphones in. Read the device report's current (or `Full report`). Note the backlight value.
7. Warm reboot (Restart), then repeat step 1 once: does the route follow the jack after a warm boot as well as a cold one?

## What each answer decides

| Answer | Decision |
|---|---|
| Right earphone silent in every lab step | the right channel is not wired or needs the codec's right DAC route; the default stays mono (`/etc/asound.conf`) |
| A lab step makes the right earphone sound | `pockette-sound` writes that step on the HP route; stage 2's kernel does it in the driver or dts |
| gpio 86 changes with the plug | the detect works: fix the polarity in our dts, the route follows by itself |
| gpio 86 never changes | no software detect on this board; the jack cuts the speaker in hardware, so the HP route serves both and the menu needs no follower for output (only for the toast, from another pin if the scan finds one) |
| Cues too quiet at 150 | raise the cue level (0.12 of full scale) before the default volume, capped at 190 |
| Idle current with HP route well above 0.70 A | the pump costs power: measure SPK route with the lab's writes against it |

Everything found goes to the R36S notes and `R36S-AUDIO.md` (dated, "on a unit").
