# The image (stage 1, 2026-12-06)

A bare-bones root file system (`docs/BARE-BONES.md`) built by Buildroot in Docker, flashed over **partition 2 of a card that already boots TreeOS**.
The loader, the kernel, the device tree and `boot.ini` stay as they are: they are TreeOS's and are known to light this unit's panel. **Stage 2** (later) builds our own kernel and loader.
**Nothing here has been built or run on a unit.** The config was checked against Buildroot 2026.02.3's own option names (every symbol applies); that is all.

## What stage 1 contains
Buildroot 2026.02.3 (LTS), glibc, BusyBox init, `alsa-utils` (`aplay`, `amixer`), `evtest`, `kmod`, Dropbear, and ours: `pockette-sound` (sets the speaker or headphone route and a moderate volume),
`pockette-cue` (the three soft cues), `pockette-spike-report` (the report, written to the boot drive on every boot), a power-key watcher, and, since 2026-12-07, the menu launcher on tty1 with its toast, device report and sound check, and the jack and volume-key follower (`docs/MENU.md`; the measuring report runs at a unit's first boot, and at every boot with a file `report-on-boot`).
On boot the menu appears (Sound check, Device report, Sound status, Full report, Restart, Power off). With `report-on-boot` on the boot drive the screen first shows `POCKETTE`, a soft ping plays every 4 s while the report runs, then the done tone (or the error tone). No getty, root mounted read-only.
**Development switch (off by default):** an empty file `ssh-on` on the boot drive starts the USB Ethernet adapter and SSH (root, password `pockette`; trusted network only).

## Steps (in a Terminal; `!` cannot answer questions)
1. **Save the modules of the TreeOS kernel**, from the card while it still runs TreeOS (the next step overwrites its root). With the unit on the network:
   `PK_PASS=tree tools/spike/unit-run.sh 192.168.50.52 tree 'tar czf - -C / lib/modules/$(uname -r) lib/firmware/rtl_nic' > ~/pk-treeos-modules.tgz`
   (the kernel's own modules, GPL; they stay on your Mac, never in the repository). Without them the image boots but has no USB Ethernet.
2. **Build:** `colima start --cpu 4 --memory 8 --disk 60` (or start Docker Desktop), then `image/build.sh --modules ~/pk-treeos-modules.tgz`. The first build downloads and compiles
   a toolchain and takes a while (an hour or more); the result is `build-out/rootfs.ext4` (about 160 MB) and `legal-info.tgz`. Send me the last lines if it stops.
3. **Reflash:** card in the Mac, `diskutil list` to find its number, then `image/reflash.sh /dev/diskN --ssh-on`. It refuses an internal disk or a card whose partition 1 is not `BOOT`, makes you type the disk number,
   writes partition 2 with `dd`, reads it back and compares the hash, and writes `ssh-on`. **This erases TreeOS's root on that card**; to go back, flash the TreeOS image again.
4. **Boot it** with the USB Ethernet adapter in. Expect text on the screen within 2 s, `POCKETTE`, the soft pings, then the done tone, `report written to the boot drive`. Then
   `PK_PASS=pockette tools/spike/collect-over-ssh.sh <ip> root` (use `arp -a` for the IP) pulls the logs and reports.

## If it does not boot
Black screen: the kernel started but `init` did not (a wrong path or a missing library): take the card to the Mac and read `BOOT/pockette-spike` (nothing is written if init never ran), then reflash the TreeOS image and tell me what you saw.
Kernel panic text on the screen ("No working init"): photograph it. The kernel's own messages are on the screen until `init` clears it.

## Stage 2a: our own kernel on TreeOS's loader (2026-12-07)

`image/build.sh --config stage2 --jobs 4` builds Linux 6.12.121 with TreeOS's R36S patches, dts and panel driver and our speaker patch
(`br2-external/board/r36s/linux/`), and the stage 1 userland with the kernel's own modules cut to `modules.allow`. **Built 2026-12-07:**
`Image-stage2` 41 MB (SHA-256 `094f52f0...c884`), `rk3326-r36s-stage2.dtb` 50 KB (`9ed34437...c9be`), `rootfs-stage2.ext4` with 11 MB used
(`e2fsck` clean, 11 modules of 1,278 kept), `legal-info-stage2.tgz` with the kernel's source. **Never run on a unit.**

To try it (a spare card that boots TreeOS, as for stage 1): `image/reflash.sh /dev/diskN --stage2 --ssh-on`. It writes partition 2, then on BOOT
keeps TreeOS's `Image` and `rk3326-r36s-treeos.dtb` once as `*.treeos` and puts ours under those names (TreeOS's `boot.ini` loads them), checks
both copies and prints BOOT's free space (BOOT needs about 41 MB free for TreeOS's saved kernel). To go back: `image/reflash.sh /dev/diskN
--restore-kernel` (the stage 1 or 2 root stays; reflash stage 1 for TreeOS's modules to match).

What to look at on the first boot: the panel lights (our build of TreeOS's panel driver), the pad (`evtest`), `uname -r` says
`6.12.121-pockette`, the sound card appears and the menu's Sound check plays on the speaker (the HP route), the power key, the battery
reading, the USB Ethernet adapter (for SSH). The kernel log is in the report on BOOT. If the screen stays dark, SSH in (the switch is on) and
run `dmesg | grep -i -E 'dsi|panel|drm'`; if there is no network either, `--restore-kernel` and send the report folder.

### Sound and power checks at the stage 2a boot (replace the retired sound sitting, `docs/UNIT-SESSION.md`)

About 10 minutes, once the menu shows:
1. **Cues:** run **Full report (2 min)**: is the `working` ping (every 4 s) and the `done` tone heard at arm's length? Too quiet, right, too loud,
   any click?
2. **Mono default:** Sound check's "both" tone on the speaker: heard? (The default ALSA device mixes both channels into the left-only speaker.)
3. **Optional, gpio 86:** **Jack pin scan** with earphones (TRS) in and out: does the pin move?
4. **Idle current:** the menu showing, nothing playing, USB Ethernet adapter **out**, backlight as set, 5 minutes; read the current from
   **Device report** (SSH needs the adapter, so note the figure on screen).
