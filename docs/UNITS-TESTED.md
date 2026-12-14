# Units Pockette has run on

One row a unit, by the ID Pockette gives it (`UNITS.md`). Only what was seen on that unit is said; a blank is not known. The full reports are kept
by the maintainer (`tools/keep-reports.sh`), not in this repository.

| Unit | Board label | Memory (kB) | Grading (leakage, performance) | Panel (IDs da db dc, power) | Fingerprint | Last kernel | Run on it |
|---|---|---|---|---|---|---|---|
| `u-a1a10604` | not read yet | 995856 | 0x15, 0x00 | Panel 4 (30 52 02, 9c) | `fp-5658fa6b` | 6.12.121-pockette | menu, sound, pad, sleep, every runtime on Panfrost, DOS, NTTFiles, PlayFont, USB keyboard, SSH over USB Ethernet; the graphical menu (2026-12-13) |
| `u-2c9ef08c` | not read yet | 2023424 | 0x22, 0x00 | Panel 4 (30 52 02, 9c) | `fp-5fe3956a` | 6.12.121-pockette | first start from the whole-card image (TreeOS's loader): menu, the automatic report, EASYROMS grown to 121 GB, button check 26 of 26, device and full reports, the pings and tones heard (2026-12-13). The restart after growing hung on a black screen. Built-in Wi-Fi (RTL8188EU) seen on USB, no driver; it holds the only USB port, so USB headphones played nothing (2026-12-14). Second card slot mounted at `/roms2` (2026-12-13) |
