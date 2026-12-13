# The spike: boot ROCKNIX and TreeOS on the unit (started 2026-12-06)

Goal: find out, on the maintainer's one R36S (Panel 4), what works on a **mainline** kernel today, and take baseline
figures for the README's Performance section. **Nothing here has been run.** The images are not downloaded into this
repository and never will be. Use a **spare card**, not the original stock card (keep that untouched).

## Images (from the releases' own pages, read 2026-12-06)

| Image | Size | SHA-256 (from its `.sha256` file) |
|---|---|---|
| ROCKNIX `ROCKNIX-RK3326.aarch64-20261201-a.img.gz` | 1.36 GB | `7da1c6719bac1e5441cc9c4530852266b379bb3238d2ac599829e72944ebe30c` |
| ROCKNIX `ROCKNIX-RK3326.aarch64-20261201-b.img.gz` | 1.36 GB | `9193c4f70806aafbb3d45e4904f4fc2bd6cc01bb7c51427eb58da877efa77892` |
| TreeOS `treeos-preview-0.1.3-r36s-20261121.img.gz` | 1.71 GB | `e50a144844ca21f9d8cc40a2bcdc196c0df14660de7a8e03f183d80dd9a40945` |

URLs: `https://github.com/ROCKNIX/distribution/releases/tag/20261202` and `https://github.com/metahubaifeel/treeos/releases/tag/v0.1.3`.
**`-a` or `-b`:** ROCKNIX's build files have an `a_boot.ini` (its comment says "legacy U-Boot") and a `b_boot.ini` beside an
`extlinux.conf`; I have since read them (2026-12-06): **`-a` has the old U-Boot 2017.09, `-b` has mainline U-Boot 2025.10**, the loader Pockette will build.
Try **`-b` first**; `-a` stayed black on the maintainer's unit.
TreeOS is a **pre-release**; its SSH is on with user `tree`, password `tree`: change the password at once, trusted network only.

**Card size** (read from the images' gzip trailers, 2026-12-06): the ROCKNIX images unpack to **2.2 GB**, so a 4 GB card is the
bare minimum and leaves almost nothing for the report files; use **8 GB or more**. TreeOS unpacks to exactly **16 GiB**, so it needs a
**16 GB card or larger** (a "16 GB" card is often a little under 16 GiB: use 32 GB). Pockette's own minimum is not set yet.

## Flash (macOS, in your own Terminal: this erases the card you name)

```
shasum -a 256 ~/Downloads/<image>.img.gz        # must equal the table
diskutil list                                    # find the SPARE card, e.g. /dev/disk4; check the size
diskutil unmountDisk /dev/disk4
gunzip -c ~/Downloads/<image>.img.gz | sudo dd of=/dev/rdisk4 bs=4m status=progress
diskutil eject /dev/disk4
```

Check the disk number twice; a wrong one erases that disk. Put the card in **TF1** (the slot next to the screen side the original
boots from). First boot may take minutes while the system sets itself up: wait for a picture or 5 minutes before giving up.

## The automatic report (`tools/spike/`)

`pockette-spike-report` writes everything the program can measure to **one text file per boot** on the card's FAT boot
partition, which a Mac can read: `pockette-spike/report-boot1.txt`, `report-boot2.txt` and so on (none replaces another), plus
`dmesg-bootN.txt` (the whole kernel log), `running-fdt-bootN.dtb` (the running device tree with serial numbers and addresses zeroed, if `python3` is there),
`buttons-bootN.txt`, `progress.txt` (`step n of 14`, so a hung run shows where) and `notes.txt` (a template for what only a
person can say). It is the ansiapps device-report grammar (`STATUS key: value`, `== section ==`, `end` last; a run that dies
leaves `report-bootN.txt.partial` with no `end` and plays the error tone). It takes about 90 seconds and sends nothing anywhere: no Wi-Fi names, addresses or MAC
addresses are read. Sections: boot (uptime at start, first kernel lines for display, sound, storage, kernel errors), system,
cpu (frequencies, governors), gpu display video (devfreq, DRM, decoder and 2D lines, backlight), sound, input (devices; a 25 s
button capture if `evtest` is there), battery, thermal, a 30 s idle window and a 15 s busy window (battery voltage and current, temperature
and CPU frequency every few seconds), storage (mounts, a 32 MB write and read), USB and network (names and state only).
Soft cues (a working ping, a done tone, an error tone) play through `aplay` if `python3` and `aplay` exist; this is also the first
try of the cue design in `FIRST-RUN.md`: **say in notes.txt whether you heard them and whether they were too loud**
(`--no-cue` turns them off). It must be run as root.

Install, **after the first boot of each image** (the system sets itself up first; both have SSH):

- **ROCKNIX** (`root`, password `rocknix`; trusted network only): from this repository's folder on the Mac,
  `scp tools/spike/pockette-spike-report root@<ip>:/storage/` and `scp tools/spike/900-pockette-spike root@<ip>:/storage/.config/autostart/`,
  then `ssh root@<ip> 'chmod +x /storage/pockette-spike-report /storage/.config/autostart/900-pockette-spike'`, then reboot: from then on every boot writes a report.
- **TreeOS** (`tree`, then `sudo`): copy `pockette-spike-report` to `/usr/local/bin/` and `pockette-spike.service` to
  `/etc/systemd/system/`, `chmod +x`, `systemctl enable pockette-spike`, reboot.
- Either way you can also run it by hand: `pockette-spike-report` (the report's folder is printed).
- Test run on a Mac and in `dash`, against a fake `/proc` and `/sys` copy: `sh tests/test_spike_report.sh`. **That proves the
  file format and the no-personal-data rule, not that any measurement is right on a unit.**

**SSH host keys:** the spike tools do not remember host keys (`UserKnownHostsFile=/dev/null`), because the unit is reflashed often and gets a new key each time. Trusted network only.

**Guided checks without the unit's menu** (TreeOS's menu is in Chinese): `tools/spike/guided-checks.py`, run in a real Terminal
(it asks questions): `PK_PASS=tree python3 tools/spike/guided-checks.py <ip> tree`. It names each button, stick, shoulder and volume key and records the
code the pad sends, plays the three soft cues through the speaker and then the headphones and asks what you heard (level, clicks), takes your stopwatch
times, and can restart the unit and time the way back. Output: `~/pk-spike-<ip>/guided-<time>.txt`. `tools/spike/unit-run.sh` runs one command on the unit.
Parsers tested on a Mac (`python3 tests/test_guided_checks.py`); never run on a unit.

After the spike, Pockette's own image runs this tool on first boot (a roadmap item), so every beta tester's card brings the same
report back.

## What only a person can write down (in `notes.txt`; "no" and "didn't try" are results)

1. **Boots?** Which image (`a`, `b`, TreeOS), how many seconds to a picture, is the picture correct (colours, orientation, tearing)?
   Does it work **with no stock card ever inserted** (this is Pockette's case)? Which **panel** does it say it chose, and is it right for Panel 4?
2. **Buttons:** every face button, D-pad, shoulders, both sticks, Start/Select, volume keys.
3. **Sound:** speaker, headphone jack, volume keys, and any pop or click at start and stop. Play a soft tone (ROCKNIX has a sound test; or `speaker-test -t sine -f 660 -l 1`
   over SSH). For the cue design: is it **audible while the screen is still dark** during boot, and how many seconds are dark?
4. **Battery:** percentage shown, charging detected, and the sysfs names (`ls /sys/class/power_supply`).
5. **GPU:** which driver (`Panfrost` or `libmali`), a GLES test running, FPS shown by the menu or a test.
6. **Wi-Fi, USB, reboot and power off:** warm reboot returns to the system? power off really powers off? sleep and wake?
7. **SSH baselines** (once in, `ssh root@<ip>`; ROCKNIX's root password is `rocknix`: trusted network only):
   - Kernel and loader: `uname -a`; `cat /proc/cmdline`.
   - CPU: `cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_available_frequencies`; governors; top frequency under `stress`-style load.
   - GPU: `cat /sys/class/devfreq/*/available_frequencies`.
   - Memory: `free -m`; zram yes or no.
   - Temperature idle and after 5 minutes busy: `cat /sys/class/thermal/thermal_zone*/temp`.
   - Boot time: `systemd-analyze` if present, else a stopwatch from power button to picture.
   - Idle power: battery percentage fall over 30 minutes with the screen at a fixed brightness, Wi-Fi off, or a USB power meter reading at the charge port.
   - Storage: `dd if=/dev/zero of=/storage/t bs=1M count=256 conv=fsync` and a read-back, to compare cards.
   - Video: `ls /dev/video* /dev/dri` (is there a decoder node? a 2D engine node?), `dmesg | grep -i "rga\|hantro\|vpu"`.
8. **Photos** of the back label (board name and panel number) and of anything odd on screen.

The report files come off the card's boot partition; save them and the notes outside this repository (they are the maintainer's own card's data); give them to Claude, who writes the results table into
`docs/SPIKE-RESULTS.md`.

## What the results decide

- Whether ROCKNIX's mainline path works with no stock card on Panel 4 (the first slice's base case), and which of `a` and `b` it needs.
- The real CPU and GPU top frequencies, and the dark time before a picture (sets how early the audible cues must start).
- Kernel 6.12 or 6.18 (does ROCKNIX's 7.x kernel behave; how many of its patches would be needed), and Buildroot or Debian (what TreeOS's
  Debian 13 costs in boot time and memory against ROCKNIX's small image).
- Whether the carousel can reprobe a panel in the running kernel (does ROCKNIX's generic DSI driver load descriptions at run time).

## Results template (`docs/SPIKE-RESULTS.md`)

| Item | ROCKNIX -a | ROCKNIX -b | TreeOS 0.1.3 |
|---|---|---|---|
| Boots, seconds to a picture | | | |
| Picture correct on Panel 4 | | | |
| Works with no stock card | | | |
| Buttons and sticks | | | |
| Speaker, jack, pops | | | |
| Dark seconds before a picture | | | |
| Battery and charging | | | |
| GPU driver and a GLES frame rate | | | |
| Warm reboot, power off, sleep | | | |
| CPU top frequency, governor | | | |
| GPU top frequency | | | |
| Idle RAM, zram | | | |
| Temperature idle and busy | | | |
| Boot time (stopwatch) | | | |
| Idle power (30 min or meter) | | | |
| Storage write and read (MB/s) | | | |
| Decoder and 2D nodes | | | |
