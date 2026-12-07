# The image (stage 1, 2026-12-06)

A bare-bones root file system (`docs/BARE-BONES.md`) built by Buildroot in Docker, flashed over **partition 2 of a card that already boots TreeOS**.
The loader, the kernel, the device tree and `boot.ini` stay as they are: they are TreeOS's and are known to light this unit's panel. **Stage 2** (later) builds our own kernel and loader.
**Nothing here has been built or run on a unit.** The config was checked against Buildroot 2026.02.3's own option names (every symbol applies); that is all.

## What stage 1 contains
Buildroot 2026.02.3 (LTS), glibc, BusyBox init, `alsa-utils` (`aplay`, `amixer`), `evtest`, `kmod`, Dropbear, and ours: `pockette-sound` (sets the speaker or headphone route and a moderate volume),
`pockette-cue` (the three soft cues), `pockette-spike-report` (the report, written to the boot drive on every boot), a power-key watcher, and, since 2026-12-07, the menu launcher on tty1 with its toast, device report and sound check, and the jack and volume-key follower (`docs/MENU.md`; the boot-time measuring report now runs only when the boot drive has a file `report-on-boot`).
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
