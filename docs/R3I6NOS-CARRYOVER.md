# What Pockette took from r3i6nos (audited 2026-12-08 against r3i6nos `1f2651c`)

Every finding, patch and optimisation of r3i6nos that bears on Pockette, and what Pockette does with it: **carried** (the same thing),
**adapted** (the same aim, changed for the mainline kernel or Buildroot), **not applicable** (true only of r3i6nos's stock 4.4 kernel or
its Debian system), or **open** (a roadmap item). Runtimes are parity by decision (`RUNTIMES.md`); the rest of r3i6nos is reused piece by
piece as the maintainer decides (`CLAUDE.md`).

## The DOS runtime (r3i6nos `tools/dos-runtime/`, `docs/DOS-APPS.md`)

| r3i6nos | Pockette | State |
|---|---|---|
| DOSBox Staging 0.81.2 at commit `10de1425` | was carried (`package/dosbox-staging-pockette`); **removed 2026-12-12**: mididos is the only DOS engine (`DOS-RUNTIME.md`) | dropped |
| `r3i6nos.patch`: `r3_linecache`, `r3_partial_upload` (changed rows only: the change that made IO Checker keep real time on the unit) | `0001-r3i6nos.patch`, byte for byte | carried |
| `import-dbopl.py`: classic DBOPL as `r3_fast_opl` (FM about 250 ms of a core lighter at 18 channels) | the same script, DOSBox 0.74-3's source pinned | carried |
| `lfn.patch`, `r3_lfn.*`: long file names (45 calls as DOSBox-X answers them) | byte for byte | carried |
| `pad.patch`, `r3_pad.*`: the pad as keys and mouse, Select+Start to leave | the same; `translate()` for the old mainline numbers is unused since our pad took the stock codes (2026-12-09) | carried |
| meson options: no OpenGL, FluidSynth, MT-32, slirp, SDL_net, ALSA, zlib-ng; `-mcpu=cortex-a35`, never native | the same options; the Cortex-A35 flags from Buildroot's toolchain (`BR2_cortex_a35`) | carried |
| The runtime's settings (svga_s3, 16 MB, dynamic core, 8000 cycles, texturenb with opengles2, partial upload, LFN, SB16 with fast OPL, GUS, `lpt_dac = covox`) | `pockette-run-dos`, identical (`diff`, 2026-12-08), including r3i6nos's last change (covox, `f3c83d3`) | carried |
| `r3i6nos-dos.conf` and `r3i6nos-pad.txt` in a program's folder; `--noprimaryconf --nolocalconf`; started from a work folder | the same | carried |
| `SCHED_FIFO` 10 for DOSBox's `SDLAudio` thread | the same (`chrt`; Pockette runs as root, so no `LimitRTPRIO` is needed) | carried |
| Measured with the stock kernel's performance governor at 1512 MHz: IO Checker kept real time on seven of nine loads | mainline tops at 1296 MHz; the unit's DOS checks 1 and 2 (schedutil) kept none, 62 to 96 %. **Games and the DOS check now run under the performance governor** (`pockette-run-game`, `pockette-dos-check`; schedutil put back after): measured, no change (69-96 %, check 3). 1512 MHz itself is in our kernel as a boost entry, used when asked (`CLOCK.md`) | adapted; the governor measured on a unit, the clock not yet |
| The program writes in its own folder | a read-only built-in folder runs from a copy in `/tmp` (`pk_writable`: busybox's `test -w` says yes to root on a read-only mount) | adapted |

## Sound (r3i6nos `docs/SOUND.md`, `docs/HOTPLUG.md`; Pockette `MENU.md`, `R36S-AUDIO.md`)

| r3i6nos | Pockette | State |
|---|---|---|
| Nothing set the output until a program did (`Playback Path`) | `pockette-sound` sets `Playback Mux` and the level at boot | adapted (mainline's control) |
| `HP` plays the speaker; the jack cuts it in hardware | the same route on mainline, described in the dts (`"Speaker", "HPOL"`) | adapted |
| Re-set the route on every jack event (headphones at a cold boot were silent) | `pockette-hotplug` runs `pockette-sound apply` on every jack change, debounced as r3i6nos does; the charge pump re-taken after | adapted |
| The speaker plays the left channel only | the default device mixes to mono unless stereo is chosen | adapted |
| Volume and Boost as softvols (no codec volume on stock), with alsa-lib's rules (negative `min_dB`, step 0 is silence) | mainline has a real `Master Playback Volume`: the keys step it, capped at 200 of 255; no softvol is needed | not applicable (the rules are kept in mind) |
| One `plug` in front of the output; no `dmix` | one plug only (alsa-lib 1.2.15.3 aborts on a plug in a plug in a plug: found on the unit 2026-12-07) | adapted |
| Levels saved at shutdown | saved on the boot drive once the keys rest | adapted |
| Volume keys step the volume | the same keys; **they do nothing on our kernel yet** (roadmap, 5c) | open |
| `LimitRTPRIO=20` for sound threads of every app | not needed (root); DOS asks for it; the other runtimes' sound threads | open (roadmap, 5c) |
| USB headphones and sound cards follow plug and unplug | `pockette-hotplug` and `pockette-sound` (`R36S-AUDIO.md`, "USB audio"); written 2026-12-09, not run on a unit | adapted |
| A mixer screen with test sounds above 340 Hz | the sound check, with codec registers at every step; cues at 880 Hz and above | adapted |
| The device report names the route | `pockette-report`: route follows the jack, charge pump, jack readings agree | adapted |

## The runtimes (`RUNTIMES.md`)

Every runtime r3i6nos ships is in the graphics image, with r3i6nos's pins where taken prebuilt (Godot FRT, Ren'Py, Pyxel) and LÖVE at
r3i6nos's versions; AGS built from source (r3i6nos's pin refuses AGS 3.6.3 games). r3i6nos's folders, list rules, launch commands,
Select+Start exit, LÖVE theme and samples are carried; the pad mapping is adapted to mainline. Found here and offered back to r3i6nos:
PortMaster's AGS refuses 3.6.3 games; PortMaster's Ren'Py draws in software only (GL off in its config). Open: the theme's raw button
numbers on mainline (blocked on r3i6nos).

## The system

| r3i6nos | Pockette | State |
|---|---|---|
| `noatime` on the card partitions | `noatime` on BOOT and the games card; the root read only | carried |
| `-mcpu=cortex-a35`, never `-march=native` | Buildroot's toolchain for the Cortex-A35 | carried |
| Hot-plug toasts, one event file, nothing polling where the kernel sends events | `pockette-hotplug`, `/run/pockette/events`, the same toast rules | adapted |
| Power section in every report, idle goals | `S90power`, the spike report, the Runtime check's watts | adapted |
| Set the date once a card, keep it across restarts (RK817's RTC) | not in the image | open (below) |
| Battery history | not in the image | open (below) |
| Two TF slots, the data card | the second slot in our kernel (patch 0014), cards mounted by role, put in and taken out while on, Settings > Data card (status, eject, format), games and saves on both cards (2026-12-09, `DATA-CARD.md`, its parity table) | carried; tidy at boot, the card id and moving data between cards open |
| Commander (now NTT-Files), with nttplay, ffmpeg-min and bsdtar | NTT-Files from its `.deb`; nttplay and nttview as r3i6nos's binaries at build time (2026-12-10, `NTTFILES.md`) | carried |
| PortMaster and its ports | ports one at a time after the first slice (roadmap 5) | open |
| Stock 4.4 only: `Playback Path` values, the BSP's RGA and VPU services, the 1512 MHz table | | not applicable |

## Open, from this audit (on the roadmap, section 5c)

The CPU's top clock: 1416 and 1512 MHz are in our kernel as boost entries with the menu's Clock check to measure them (`CLOCK.md`), not yet
run on a unit (the performance governor was measured: no change at 1296 MHz); USB sound; the date and the RTC; battery history. The last three wait on the maintainer's choice to reuse them. The second card slot and Commander were
chosen on 2026-12-09.
