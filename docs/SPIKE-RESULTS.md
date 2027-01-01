# Spike results (started 2026-12-06)

Facts only, each with where it came from. Anything not listed was not tried. One unit (the maintainer's, Panel 4), one card.

## ROCKNIX RK3326 `-a` (20261201), first boot, no stock card inserted

Reported by the maintainer: after 5 minutes the **screen stays black with the backlight on, no logo, no sound**.

Read from the card's FAT partition afterwards (the partition is the only part a Mac can read; the system's own logs are on its ext4 storage partition):
- **The system did start Linux and its user space.** `fs-resize.log` exists: the first-boot service grew partition 2 (`/storage`, ext4)
  to the card's full size, ran `e2fsck`, `resize2fs` and `tune2fs`, and the filesystem is now 30,765,056 4 KiB blocks. The
  log's date is 2026-12-06T10:00, the unit's clock being unset. So loader, kernel and systemd ran with no stock card: **only the display is dark**.
- `overlays/` holds **only `README.txt`: there is no `mipi-panel.dtbo`.** ROCKNIX's own README says R36S boards with the "new displays
  (2024)" need a proper `mipi-panel.dtbo` before the display works. This is the panel problem `PLAN.md` blocker 14 expected, found on the first try.
- `extlinux/extlinux.conf` lets `boot.scr` pick the dtb from the board's ADC value; the folder also has `extlinux.conf.r36s`, which names
  `rk3326-gameconsole-r36s.dtb` directly. Which dtb the unit really used is **not known** (the system's log was not readable).
- Kernel args include `quiet console=ttyS2,1500000 console=tty0`: a serial console at 1.5 Mbaud exists on the board (not tried).
- `-b` and TreeOS: not tried.

## What it means

- The loader, kernel and early user space of a mainline image start on this unit without the stock card: good for the first slice's base case.
- **Panels are the first real blocker, as expected**: an R36S with no matching overlay boots to a dark panel. Pockette must ship its panel data
  and not depend on the stock DTB at run time. For this spike the official route is to **generate the overlay from the original card's DTB**
  (`importpanel.py`, read-only on the original card).
- A dark screen with a working system is exactly the case the audible cues are for: here nothing told the user whether it had booted.

## Panel overlay generated from the stock card's backup (2026-12-06)

The maintainer's original card was captured earlier into r3i6nos's `local_hardware_assets/` (read only here, never committed). Its
`ScreenFiles/` holds **six panel variants** (Panel 0 original, 1, 2, 3, 4, 5 "Soy Sauce Console"), each with its own
`rk3326-r35s-linux.dtb`; the top-level dtb is **identical to Panel 4's** (same SHA-256 prefix `ac546dd7ca90`), the maintainer's unit.
- ROCKNIX's `importpanel.py` (GPL, commit `04e5e55`) turned **all six** dtbs into panel descriptions, so the tool works on every variant.
  Each is 640x480, 4 lanes, with its own init sequence (lines: Panel 0 24, 1 25, 2 187, 3 188, 4 155, 5 19). Panels 2 and 3 are not the same
  sequence (different hashes), so the stock card's own numbering is a usable panel table for the carousel (`FIRST-RUN.md`).
- Panel 4's description has 12 timing modes (default clock 23,040 kHz) and compatible `rocknix,generic-dsi` at `/dsi@ff450000/panel@0`.
- The generated `mipi-panel.dtbo` (2,781 bytes, SHA-256 `1d3a0b63...3930`) is **made from the vendor's panel data, so it is not committed**;
  whether panel init data taken from a stock firmware may be shipped in Pockette's public image is an open question (roadmap).
- Not yet tried on the unit.

## Second try on `-a`: r36s device tree and generated panel overlay (2026-12-06)

Applied and checked from the Mac: `overlays/mipi-panel.dtbo` is the generated file (SHA-256 `1d3a0b63...3930`), and `extlinux/extlinux.conf`
is now identical to `extlinux.conf.r36s` (forces `rk3326-gameconsole-r36s.dtb`; the original is kept as `extlinux.conf.orig`). Reported by the
maintainer: **same as before, black screen with backlight**. `fs-resize.log` is unchanged (it is written on the first boot only), so no new
log reached the readable partition.

**What `-a` and `-b` are (read from the first 20 MiB of each downloaded image, 2026-12-06):**
- **`-a` carries U-Boot 2017.09**, the old vendor-style loader (built 2026-12-01), at the loader's usual place; it has some overlay support
  strings (`fdtoverlay_addr_r`), but whether it applies `FDTOVERLAYS` correctly on this unit is not known.
- **`-b` carries U-Boot 2025.10**, the **mainline** loader ROCKNIX builds from `rk3326-handheld_defconfig` (the one with display init that Pockette will build),
  with the same partition layout (FAT at sector 32768, 2 GiB; storage at 4227072).
- So **`-b` is the loader route Pockette is built on**, and the next test is `-b` with the same overlay and device tree.
- Why `-a` stays dark is **not known**: possible reasons are the old loader not applying the overlay, the panel's DSI driver failing, or the wrong device tree. No log was readable.

## ROCKNIX RK3326 `-b` (mainline U-Boot 2025.10) with the r36s device tree and the generated overlay (2026-12-06)

Applied as for `-a` (overlay SHA-256 `1d3a0b63...3930`, `extlinux.conf` identical to `extlinux.conf.r36s`; both checked from the Mac).
Reported by the maintainer: **black screen again**. Read from the card: `fs-resize.log` is new (unit clock 11:26, the first log was 10:00),
with the same successful resize, so **the mainline-loader image also boots Linux and its user space with no stock card, and again only the display is dark**.
Both loaders, same kernel, same result: the fault is in the display path (panel overlay not applied, panel driver or device tree), not in the loader.
Next: a USB Ethernet adapter (works on r3i6nos's card) in the OTG port, then SSH for the kernel log and the report tool.

## Network access to ROCKNIX `-b` (2026-12-06)

With the USB Ethernet adapter in the OTG port the unit **answered on the network** (192.168.50.52: the connection to port 22 was refused, not timed out), so
the adapter, the OTG host mode and DHCP work on the mainline kernel. **Ports 22, 80, 139, 445, 8080, 5900 and 2222 were all closed**: ROCKNIX starts
`sshd` only when its `ssh.enabled` setting is on (read in its `daemons/001-ssh`), and the setting can be turned on only from its menu, which needs the display.
So no SSH, no file share and no log from ROCKNIX with a dark panel. Next: TreeOS 0.1.3, whose panel data was measured on this panel (its Panel 4) and
which has SSH on by default.

## TreeOS 0.1.3 (Debian 13, mainline 6.15.6), first boot, no stock card (2026-12-06)

Reported by the maintainer: **boots; boot messages appear almost immediately, then the logo, then a launcher.** So on the maintainer's
unit (Panel 4) the display works under TreeOS's own device tree and panel driver, where both ROCKNIX images stayed dark. This confirms
mainline Linux can drive this panel on this unit without the stock card, and gives Pockette a working reference for the panel path
(`dts/rk3326-r36s.dts`, `dts/panel-r36s.c` in TreeOS; GPL-2.0+).
Not yet measured: seconds to the picture and to the launcher, sound, buttons, battery, network, GPU driver, CPU and GPU frequencies (the report tool's job).

## TreeOS 0.1.3 measured by `pockette-spike-report` (2026-12-06, over SSH from the Mac, one run, boot 1)

Source: the report and the kernel log pulled with `tools/spike/collect-over-ssh.sh` (the raw files stay on the maintainer's Mac: they carry the unit's
network details). The report started 359 s after boot, run by hand over SSH, with the launcher open. Kernel `6.15.6 #4 PREEMPT`, Debian 13, the unit's own
device tree `rockchip,rk3326-r36s`. **Nobody pressed a button or listened during the run, so input and sound are not tested; cues were off.**

| Item | Result |
|---|---|
| Boot | `systemd-analyze`: **1.9 s kernel + 12.3 s user space = 14.2 s**. In the kernel log: the panel driver probes at 1.19 s, the framebuffer exists at **1.5 s**, systemd starts at 2.2 s. The loader time before the kernel is not in the log. |
| Panel | connected, 640x480, the DSI panel driver `panel-r36s` (4 lanes), backlight 105 of 160 |
| CPU | 4 x Cortex-A35 (r0p2), `cpufreq-dt`, **600 to 1296 MHz** (600, 816, 1008, 1200, 1296), governors schedutil/ondemand/performance/userspace; no 1416 or 1512 |
| CPU, sustained load | four busy loops for 15 s: temperature **84 to 85 C** and the clock **fell to 816 to 1008 MHz**. Idle was already 74 to 76 C at a load of 2.3 (the launcher and this report running), so this is a hot start, not a clean figure; thermal trip points were not read. |
| GPU | Mali-G31 under **Panfrost** (id 0x7093), EGL 1.5, OpenGL core renderer "Mali-G31 (Panfrost)"; devfreq 200, 300, 400, **480 MHz**, at 480 MHz when read |
| Decoder, 2D | **Hantro VPU registers an encoder and a decoder** (`rockchip,px30-vpu-enc`, `-dec`, `/dev/video0` and `/dev/video1`). **No RGA lines** in the log. |
| Memory | 978,624 kB total, 761,544 kB available, zram 501 MB (swap 489 MB) |
| Sound | one card, `rockchip,rk817-codec`; the mixer shows only **Master, Mic Capture Gain, Playback Mux** (no `Playback Path` as on the stock kernel); a headphone jack input device exists. Whether sound plays: not tested. |
| Input | devices: `r36s_Gamepad` (one device for pad and sticks), `gpio-keys-vol`, the headphone jack, `rk805 pwrkey`. Buttons: not tested. |
| Battery | `rk817-battery` 87 percent, status Discharging; `rk817-charger` offline (cable out). Voltage and current were not captured (the tool looked for a device named `battery`; **fixed since**). |
| Network | USB Ethernet adapter works (`r8153_ecm`, `cdc_ether`), `eth0` up: the OTG port is in host mode on this kernel. |
| Storage | `/boot` is vfat on `mmcblk0p1`, 258 MB; `/roms` is exFAT on `mmcblk0p3`. A 32 MB write with fsync to `/boot` took 1.55 s (**about 21 MB/s**). |
| Kernel log | 426 lines; the only errors are the missing `regulatory.db` firmware (Wi-Fi regulatory data) |

What it settles, and what it does not:
- Mainline 6.15.6 with Panfrost, the VPU, USB host, the RK817 codec and charger works on this unit with no stock card. The first picture is **1.5 s into the kernel**, after the loader.
- **A sustained 4-core load heats the SoC to 85 C and the clock falls well below 1296 MHz**, so speed work needs temperature in every figure.
- Mainline's top clock here is **1296 MHz**, as `px30.dtsi` said: the 1416 MHz ROCKNIX entry and the vendor 1512 are not present in TreeOS's tree.
- The RGA is absent in the log, as expected: any port using `librga` stays broken.
- Still to measure by hand: boot to the launcher by stopwatch, buttons, sound and pops, warm and cold reboot, power off, battery drain, idle power on a cool unit.

## TreeOS second run, boot 2 (2026-12-06, same method)

The unit had restarted since boot 1 (uptime 82 s at the start of the report, against 359 s). Nothing else was done by hand.
- **Idle was still hot:** the SoC read **76.5 C at the start** and **73 to 77 C through the 30 s idle window**, with a load average of 2.2 and the clock swinging between 1008 and 1296 MHz, a few minutes after boot.
  So the heat is not the unit sitting warm: **something in the TreeOS launcher keeps about two cores busy while idle** (the process list was not captured; the tool now captures it).
- Four busy loops: **83 to 88 C**, clock 816 to 1200 MHz (boot 1: 84 to 85 C, 816 to 1008 MHz).
- Battery: 87 percent in boot 1 and **78 percent in boot 2**, nine points over the session (the interval was not timed). Battery voltage and current were empty again:
  `rk817-battery` does not expose `voltage_now` and `current_now` under those names, so the tool now lists every attribute of each power supply.
- Write to `/boot`: 1.57 s for 32 MB (boot 1: 1.55 s), so about 20 MB/s is steady.
Fixed in the tool: all power supply attributes are listed, and an `== idle processes ==` section (top, one snapshot) is added before the busy window.

## TreeOS third run, boot 3 (2026-12-06): the idle drain

Report 3, 1054 s after boot, with the idle-process list and every battery attribute:
- **Battery:** `rk817-battery` 70 percent, **`current_avg` -1,038,708 uA (about 1.04 A out)** at **`voltage_avg` 3,625,160 uV**, so **about 3.8 W at idle**;
  `charge_now` 2.37 Ah of `charge_full` 3.38 Ah (design 4.0 Ah: the cell holds 85 percent of its design). At that draw a full charge lasts roughly **3 hours doing nothing**.
  The same battery read 87 percent in boot 1 and 78 in boot 2.
  (The mainline driver names these `voltage_avg` and `current_avg`; the tool now uses them when `_now` is absent.)
- **Who is using the CPU at idle** (`top`, one snapshot, load average 2.47, 68.5 percent idle): `emulationstation` **50 percent of a core**, the
  cpufreq governor thread `sugov:0` **21 percent** (the clock keeps swinging between 600 and 1296 MHz), then `top` itself and a few kernel workers. So the launcher's
  idle cost is the first thing to fix, and the governor's own churn is the second.
- **Heat:** 76.5 to 80.8 C at idle; four busy loops reach **83 to 87 C and the clock falls as low as 600 MHz**.
- The unit had the USB Ethernet adapter (an extra bus-powered device) and the screen on at 105 of 160 backlight; neither was separated out.
Takeaway for Pockette: the base image to beat is **about 1 A and 76 C at idle**; a quiet menu, a governor that does not churn, and no always-on adapter are all roadmap items under power.

## TreeOS menu language (2026-12-06)

TreeOS's launcher is EmulationStation (service `treeos-emulationstation.service`, wrapper `treeos-es.sh`), and its language is the `Language` entry in
`/home/tree/.emulationstation/es_settings.cfg` (`zh-CN` as shipped; the unit's own locales are C, en_US.utf8 and zh_CN.utf8). The `Language` line was removed
with ES stopped, and ES restarted (backup kept as `es_settings.cfg.zh-backup`). Whether the menu now shows English: see the next entry.
Note for Pockette: `pgrep -x emulationstation` finds nothing because the kernel cuts process names to 15 characters; match `emulationstatio` or use `-f`.
Result: with the `Language` line removed and ES restarted, **the menu is English** (maintainer, 2026-12-06).

## TreeOS guided checks, first run (2026-12-06, `tools/spike/guided-checks.py`)

The maintainer reports **every button worked**. The tool recorded these codes from `r36s_Gamepad` (event1) and `gpio-keys-vol` (event0):

| Control | Code |
|---|---|
| A | BTN_EAST 305 |
| B | BTN_SOUTH 304 |
| Y | BTN_WEST 308 |
| X | recorded BTN_TL 310, the same as L1: **a mis-timed press, not trusted** (expect BTN_NORTH 307; re-test) |
| L1, R1 | BTN_TL 310, BTN_TR 311 |
| L2, R2 | BTN_TL2 312, BTN_TR2 313 (buttons, not axes) |
| Start, Select | BTN_START 315, BTN_SELECT 314 |
| D-pad | BTN_DPAD_UP/DOWN/LEFT/RIGHT 544 to 547 (keys, not a hat axis) |
| L3, R3 | BTN_THUMBL 317, BTN_THUMBR 318 |
| Volume up, down | KEY_VOLUMEUP 115, KEY_VOLUMEDOWN 114 (`gpio-keys-vol`) |
| Sticks | axes `ABS_X`, `ABS_Y`, range seen **-1800 to 1800**; **the per-direction results are not trusted**: the tool had not read the axis ranges and accepted any movement (fixed in the tool since). The right stick's own axes were not told apart. |

Sound: **the three cue tones through the speaker were not heard** (`FAIL speaker cues heard`, level "too quiet", no click). The tool did not record `aplay`'s exit status, so it is unknown
whether the tones played to a silent route (the mainline codec's `Playback Mux` / volume) or `aplay` failed; the tool now records the status and error. Headphones, timing and restart were skipped.
The cue tool needs this answered before the first slice's audio can work (roadmap).

## TreeOS guided checks, second run (2026-12-06): not trusted

The file `guided-20261206-211059.txt` has **every answer one control off** (the first control got no press, then each name received the previous control's code) because that run asked for
an Enter before each control and the presses fell out of step. It still taught three things: **`BTN_NORTH` 307 exists (X)**, **`BTN_MODE` 316 exists (the F button)**, and **the right stick's axes include `ABS_RY`**
(so `ABS_RX`/`ABS_RY`, left stick `ABS_X`/`ABS_Y`, each -1800 to 1800). The sound result was the same as the first run (not heard). The tool now counts 3, 2, 1 and says NOW
instead of waiting for Enter, and waits for the key to come up. The first run's table stands for the face buttons, shoulders, triggers, D-pad, clicks and volume; X and the sticks need one clean re-test.

## Why the speaker was silent, and TreeOS's own boot stamps (2026-12-06)

From `aplay -l`, `amixer contents` and `/dev/shm/treeos-boot-timing.log` on the unit:
- **One playback device**, card 0 `rockchip,rk817-codec` (`ff070000.i2s-rk817-hifi`), controls: `Headphones Jack` (off), `Master Playback Volume` (0 to 255 over -95 dB to 0 dB), `Master Capture Volume`, `Mic Capture Gain`, **`Playback Mux` with items `HP` and `SPK`**.
- **The cause of the silence is the mixer:** `Playback Mux` was **0 = HP** (the headphone path) while the jack was empty, and `Master Playback Volume` was **125 of 255, about -48 dB**. So the tones went to the headphone output, very quietly. Nothing was wrong with the tones, `aplay` or the codec.
  On mainline the speaker/headphone choice is this one switch (the stock kernel's `Playback Path` is gone), so **the cue tool and the image's sound setup must set `Playback Mux` from the jack state and the volume deliberately**.
- **TreeOS's boot stamps (uptime clock, which starts at the kernel):** the launcher wrapper starts at **11.70 s**, the splash has gone at 12.34 s and the launcher is exec'd at **12.35 s**. The loader's time before the kernel is not counted. (The second pair, 103 s, is the restart of ES by hand.)

## TreeOS holds the sound card exclusively (2026-12-06)

On the unit: `/proc/asound/card0/pcm0p/sub0/status` says **`state: RUNNING`, `owner_pid: 609`** (EmulationStation) with the hardware pointer moving since 106 s after boot, and
`speaker-test` (device `default`) fails with **`Playback open error: -16, Device or resource busy`**. So:
- **The default ALSA device here is the raw hardware device: only one program can play at a time.** The earlier silent cues were partly this (the mixer was also on HP at -48 dB).
- **EmulationStation keeps the playback stream open and running while idle** (it is feeding the card silence): a power and CPU cost to add to the idle figures, and a sign the menu's audio must not do this.
- For Pockette: the image needs **a shared output** (ALSA `dmix` and a `softvol`, or a small sound server) so the menu, the cue tool and a running port can each make sound, and the menu must close or pause its stream when it has nothing to play.

## Stage 1 image flashed (2026-12-06)

`build-out/rootfs.ext4` (167,772,160 bytes, SHA-256 `b652234a...a5ff`) written to partition 2 of the spare card (`/dev/disk4s2`) with `image/reflash.sh`; the **read-back hash matches**;
`ssh-on` written to BOOT; loader, kernel, device tree and `boot.ini` untouched (TreeOS's). Not yet booted. (Two bugs in the script were found and fixed on the way: the plist read under Python 3.9 and the read-back
aborting on SIGPIPE; neither wrote anything wrong.)

## Stage 1 image booted (2026-12-06): the first bare-bones figures

Read from the boot drive afterwards (`BOOT/pockette-spike/report-boot4.txt`, written by the image's own first run; the network was not used). The maintainer's account: boot messages as normal, then
the banner text `POCKETTE`; **nothing heard**. Kernel 6.15.6 (TreeOS's), Buildroot 2026.02.3 userland, USB Ethernet adapter attached, backlight **51 of 160** (TreeOS's runs were at 105: not the same, see below).

| Item | TreeOS 0.1.3 | Pockette stage 1 | Target |
|---|---|---|---|
| Idle current / power | 1.04 A, about 3.8 W (backlight 105) | **0.64 A at 3.84 V, about 2.4 W** (backlight 51) | at or below r3i6nos's 1.3 W: **met, but at half the backlight** |
| Idle load average | 2.3 to 2.5 | **0.32, falling to 0.03** (97 percent idle) | below 0.1: met |
| Idle SoC temperature | 76 to 80 C | **43 to 45 C** (a cool unit; TreeOS's was warm) | under 50 C: met |
| Memory in use | about 216 MB | **61 MB** | under 100 MB: met |
| Four busy loops, 15 s | 83 to 88 C, clock down to 600 to 1200 MHz | 66 to 77 C, clock **held at 1296 MHz**, 1.12 to 1.16 A | not a clean comparison (cool start) |
| Kernel start to the first-run script | ES at 11.7 s | **12.6 s** | under 5 s: **not met** (module loading and the Ethernet link wait; see below) |
| Storage write, 32 MB fsync to `/boot` | about 20 MB/s | about 19 MB/s (1.67 s) | |
| Loaded modules | 23 | **3** | |

What the kernel log shows: `init` starts at 1.66 s; the sound card registers at 2.78 s (so it existed when the sound script ran); the power key at 3.7 s; the USB Ethernet driver at 6.2 to 6.7 s; the Ethernet link at 12.2 s.
My module loop (a pass over every device alias) cost about 5 s, and the first-run script started at 12.6 s: both are to fix (the image now loads its six modules by name and logs how long each boot script takes).
**Why nothing was heard is not yet known:** the report did not record the mixer state or whether `aplay` failed. The image now logs both (`/run/pockette-sound.log`, `/run/pockette-cue.log`, the mixer in the report).
The backlight comparison: the next image sets 105 of 160 so the power figures compare with TreeOS.

## Stage 1 image, second build, booted and collected over SSH (2026-12-06, `report-boot6.txt`)

SSH worked (root, password `pockette`, USB Ethernet, the `ssh-on` switch). Kernel 6.15.6 (TreeOS's) with the Buildroot userland, backlight **105 of 160, the same as the TreeOS runs**, so the power figures compare.

**Boot, from the image's own timing log (uptime seconds since the kernel started):** `S01base` starts at 1.92 s; `S05modules` 1.94 to 2.59 s (the six modules by name: 0.65 s, against about 5 s for the alias loop); `S10sound` 2.60 to 2.72;
`S20devnet` 2.73 to 2.89; **`S30firstrun` starts at 2.90 s**; `S90power` ends at 2.97 s. The first text was on screen at 1.5 s (the framebuffer). So **the image reaches its first-run screen 2.9 s after the kernel starts: the "under 5 s" target is met**
(TreeOS: 11.7 s to its launcher). The loader's time before the kernel is still not counted.

| | TreeOS 0.1.3 (backlight 105) | Pockette stage 1 (backlight 105) |
|---|---|---|
| Idle current | 1.04 A at 3.63 V (about 3.8 W) | **0.70 to 0.73 A at 3.77 V (about 2.7 W)**, 30 percent less |
| Idle load average | 2.2 to 2.5 | **0.20** (95 percent idle) |
| Idle SoC temperature | 76 to 80 C | **48 to 50 C** |
| Memory in use | about 216 MB | **67 MB** |
| Four busy loops, 15 s | 83 to 88 C, clock down to 600 to 1200 MHz | 70 to 81 C, **clock held at 1296 MHz**, 1.21 to 1.25 A |

**Sound, still silent for the maintainer's ears, but the logs say the set-up is right:** `pockette-sound` logged `SPK at 170`, the mixer reads `Playback Mux` = 1 (SPK), and **`/run/pockette-cue.log` is empty, so `aplay` reported no error** for the pings.
So the route, the volume and the player all look correct and nothing was heard: the cause is below the mixer settings (a very low level at -32 dB through a quiet amp, the speaker amplifier not enabled, or the pings not running).
The next test plays the cue directly at a higher level over SSH while the maintainer listens.

Sound test over SSH (2026-12-06): `aplay` of `error.wav` three times at **volume 215 of 255 (about -17 dB), route SPK**: all three exited 0 with no error, the PCM state was `closed` afterwards. **Whether it was heard: pending the maintainer's answer.**
Bug found: `amixer cget name="Headphones Jack"` fails ("Cannot find the given element"), because it is a CARD control: the right form is `amixer cget iface=CARD,name='Headphones Jack'` (fixed in `pockette-sound`; until then the image always chose the speaker).
The device tree's audio card (TreeOS's `rk3326-r36s.dts`): the codec's own speaker output `SPKO`, a headphone-detect GPIO (GPIO2_C6), no separate amplifier GPIO: so the `SPK` route should be enough.

## The silent speaker, investigated (2026-12-06; `audio-debug-nohp.txt`, kept on the maintainer's Mac)

**Headphones (3.5 mm) play** the cue tones (maintainer); **the speaker does not**, at `Playback Mux` = SPK and volume up to 215 of 255 (about -17 dB), with `aplay` exiting 0 and no errors.
With the speaker route live, read from the kernel while a tone played:
- DAPM: `Playback`, `Playback Mux`, `SPK DAC`, `SPKO` and `Speaker` are **On**; every class-D stage is On (`Enable Class D`, `Class D Mode`, mute-ramp, OCP bits, `High Pass Filter`, `DAC Mute Off`, `DAC Bias`, `DAC Clock`, `PLL Power`, `IBIAS`, `LDO`); every headphone stage is Off.
- Registers: the DAC volume registers read `0x28` = 255 - 215, as set. The PCM state is RUNNING.
- GPIO 86 `Headphone detection` reads high with nothing plugged in (`ACTIVE_LOW`, logical 0), matching the stock firmware's polarity; `Headphones Jack` reads off.
- Regulators: the boost rail `usb_midu` is enabled at 5.0 V (the same setup as ROCKNIX's tree); no other regulator is involved.
- The stock device tree (Panel 4) has **no GPIO-driven amplifier regulator or hog**: its only fixed regulator is `vcc3v8_sys`; its codec node sets `spk-volume = 3` and `hp-volume = 20`, which are the vendor driver's gains, with no mainline equivalent.
Conclusion so far: **the software and the codec are set up correctly for the speaker, and the output stays silent.** Not yet known: whether this unit's speaker produces sound under the original or r3i6nos firmware (the decisive next test).

## The same unit's speaker works on r3i6nos: the register comparison (2026-12-06; `codec-stock.txt` against `codec-mainline.txt`, `tools/spike/regdiff.py`)

The maintainer heard the 1 kHz tone loudly on the r3i6nos card (stock 4.4 kernel, `Playback Path` = SPK), so that capture is of a working speaker; the mainline capture (same tone, `Playback Mux` = SPK, volume 255) was silent.
The codec registers (0x12 to 0x4f) that differ, stock against mainline: `0x41 ACLASSD_CFG2` 0x4c / 0x7f (**the four class-D over-current protection bits are set on mainline, clear on stock**); `0x40 ACLASSD_CFG1` 0xa5 / 0xa9 (mute-ramp rate bits);
`0x2f ADAC_CFG1` 0x00 / 0x03 (stock powers all DACs, mainline only the speaker DAC); `0x3d AHP_CFG0` 0x80 / 0xe0 and `0x3f AHP_CP` 0x11 / 0x09 (stock also has the headphone stage on in speaker mode);
`0x38 DDAC_MUTE_MIXCTL` 0x10 / 0xb0; the DAC volume registers 0x0a / 0x00 (mainline is the louder). Next: set the stock values live with `i2cset` on the mainline image, one group at a time (`tools/spike/speaker-experiment.sh`),
to find which makes the speaker sound. This is the cause of the silent speaker to be fixed in Pockette's kernel or device tree.

**Live experiment on the mainline image (`speaker-experiment.sh`, cumulative register changes to the stock values, a tone after each): the speaker is first heard at trial 4**, which added the headphone stage (`0x3d AHP_CFG0` = 0x80 and `0x3f AHP_CP` = 0x11) after
the class-D over-current bits (0x41), the mute-ramp bits (0x40) and the DAC power register (0x2f) had made no difference. So **on this board the speaker needs the headphone amplifier stage powered** (the mainline driver says the speaker output and the
left headphone pin are internally the same); the stock kernel powers it in speaker mode, mainline does not. `speaker-isolate.sh` narrows it to pre-amp, output stage or charge pump.

## Stage 2a booted: our own kernel (2026-12-07, `report-boot15.txt`, `sound-check-14.txt`)

Linux **6.12.121-pockette** (our build: kernel.org 6.12.121, TreeOS's R36S patches, dts and panel driver, our HPOL speaker route) on TreeOS's
loader, with the stage 1 userland. The maintainer: the **screen lights**, boot messages scroll and the menu comes up very fast; **D-pad and A/B
work**; the Sound check's **left and both tones are heard on the speaker**; the cues (`working` ping, `done` tone) were **not heard**.

| | Stage 1 (TreeOS's 6.15.6 kernel, adapter in) | Stage 2a (our 6.12.121) |
|---|---|---|
| Kernel start to the first-run script | 2.90 s | **2.69 s** |
| Idle draw on battery | 0.70 to 0.73 A at 3.77 V (about 2.7 W) | **0.29 to 0.32 A at 4.03 V (about 1.19 W)**; whether the USB Ethernet adapter was in is not recorded, and the report was running |
| Memory in use | 67 MB | 83 MB |
| Idle temperature | 48 to 50 C | 34.5 to 35.5 C (battery full, a cool unit) |
| Four busy loops, 15 s | 70 to 81 C at 1296 MHz | 55 to 65 C at 1296 MHz, 0.70 to 0.73 A |
| Kernel log errors | | 2 (`regulatory.db` not found: no Wi-Fi in the image) |

Sound: card `rockchip,rk817-codec`, route HP, volume 190 (the saved level, at the cap), `0x2f` = 0x0f, `0x3d` = 0xe0. The detect pin read `in hi`
with nothing plugged in (not scanned with earphones in). **Why the cues were silent:** every `pockette-cue` failed in `aplay` with
`snd_pcm_hw_param_get_min: Assertion '!snd_interval_empty(i)'`: the cues were mono files played through the default device (a `route` mixer
with a two-channel table), while the sound check plays stereo files straight to `plughw:0`. Fixed the same day: the cues are stereo and
played straight to the card like the sound check; the default device now converts to two channels before the mixer (suspected cause; ALSA's
null device in a container took both the old and the new config, so it is not proven). Not yet heard on the unit.

### Stage 2a, second boot with the cue fix (2026-12-07, `report-boot16.txt`, `pin-scan-3.txt`)

- **The cues are heard:** the maintainer heard the `working` ping and the `done` tone in Full report; `pockette-cue`'s log is empty (stereo cues
  played straight to the card).
- **Jack pin scan:** no GPIO line changed with earphones in (29 lines read; gpio 86 stays `in hi`), as in every earlier scan. So the R36S has
  no software-visible jack detect on this tree; the jack only cuts the speaker in hardware.
- **Idle draw: 1.26 W** (0.31 to 0.34 A at 4.04 V on battery, backlight 105 of 160, no USB device attached, measured while the report ran):
  within the 1.3 W target. Menu at 2.65 s after the kernel starts; 79 MB in use.
- **USB host not yet tried on our kernel:** no USB device was connected on this boot (the maintainer), so no device line is expected; the
  dwc2 controller registers bus 1. Whether the first stage 2a boot had the USB Ethernet adapter in is not recorded. Still to try with the
  adapter in (stage 1 on TreeOS's 6.15.6 enumerated it at about 1.2 s); the tree sets `dr_mode = "otg"`.

## The trimmed kernel on the unit (2026-12-12)

Unit `u-a1a10604`, stage 2 image 0.0.15 built with `--trim` (`Image` 21.3 MB; the card's read-back hash matched `rootfs-stage2-trim.ext4`), TreeOS's loader.
From `first-boot.txt`, `device-report-11.txt`, `sound-check-3/4.txt`, `pong-1/2.txt` and `sleep.txt`.

- **Boot:** our boot scripts end 4.17 s after the kernel starts; the only kernel-log lines the report picks as errors are ramoops' own start messages.
- **Board:** panel, pad (19 of 19 controls, both sticks to 100 percent), speaker (heard), DDR 528 MHz, the CPU clock table up to 1416, 44 to 51 C.
- **Sleep:** suspend and resume work; the sound check and Pong run afterwards were normal.
- **USB host:** a card reader, a USB-C adapter's "billboard" device and an FM-1 (USB audio, rightly passed over) enumerated. A keyboard and a USB Ethernet adapter are not shown in any report.
- **Sound check:** 7 PASS, 2 SKIP, and `volume keys` FAIL both times (as with the full kernel since 0.0.8), though Pong saw both keys and the menu said `Volume 94%`.
- **Pong:** 77.7 frames a second (37 s), press to framebuffer p50 18 ms; the second run's vblank probe read 95 Hz and so called 19 percent of normal frames late.
- **Not tried by this image:** a GPU driver (stage 2 has no GL), the data card slot (off), idle power.

## The graphics image with the trimmed kernel (2026-12-13)

Unit `u-a1a10604`, image 0.0.15 `--trim`. From `runtime-check-8.txt`, `dos-check-12.txt`, `device-report-12.txt` and the app logs.

- **Runtime check:** every runtime passes on Panfrost (loaded as a module) at the frame rates of `runtime-check-7` (full kernel, image 0.0.13); Solarus
  still exits 139 after its benchmark. Ren'Py's first frame took 49.7 s (24 s in check 7) and its log has `Read-only file system` for the engine's own
  `.rpyc` files; the check also saw no GPU device open for it, though its rates are the GPU's. Not known to be the kernel's doing.
- **DOS:** 9 of 9 loads kept up, 800 underruns (922 in `dos-check-11`, full kernel and the earlier mididos `f5dde1c`; this image has `16e0f6f`, so the two do not compare the kernels alone); LAUNCHER and the prompt ran.
- **Apps:** NTT-Files and PlayFont started and left cleanly.
- **Keyboard:** typing on the USB keyboard worked (the maintainer).
- **USB:** a keyboard, a card reader and a Belkin USB-C Ethernet adapter enumerated. **No SSH**: the adapter was plugged in long after boot, and
  `S20devnet` asked for an address only at boot (fixed, not yet run on a unit). The kernel also asked for `rtl_nic/rtl8153a-3.fw`, a Realtek patch
  file the image does not carry.
- **SSH, later the same day:** with the fixed `S20devnet`, the adapter plugged in after boot got an address, answered a ping and took an SSH login
  (`uname -r`: `6.12.121-pockette`), without the Realtek firmware file it asks for. `--trim` became the default.

