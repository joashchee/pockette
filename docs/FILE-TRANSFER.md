# File transfer

**File transfer** (a top item of the graphical menu; *Settings > File transfer* in the text menu) puts the open cards' files in a web browser on
the same network, so a card need not come out of its slot. Nothing to install on Windows, macOS, Linux, a phone or a tablet.
**Written 2026-12-24. Tests pass on a computer and the page was used in Chrome on a Mac; not run on a unit, nor with a phone, Safari, Firefox or Windows.**

## Using it

1. Plug a USB Ethernet adapter, with its cable, into the USB-C port. (Pockette has no Wi-Fi yet.)
2. Open **File transfer**. It asks the network for an address and shows it, with a six-digit PIN that is new each time.
3. Open the address on the computer or phone, and type the PIN.
4. Send files or whole folders (buttons, or drop them on the page), download by clicking a name, make folders, delete files and empty folders.

The handheld shows the file on its way, a bar and the count, with the soft ping while files move and the done or error tone. **B** closes the
screen, and the page stops working; with files still moving it asks first.

## What it promises

- **Only while its screen is open.** Never at boot; it ends with the screen, also if the menu itself dies.
- **Only the open cards** (`/roms` and `/roms2`). Every path is walked one name at a time from the card's root without following links. It never
  serves BOOT or the system.
- **No half files.** An upload goes to `.pockette-part/` on the same card and gets its name only when all of it has arrived and is written out. A
  pulled cable leaves nothing, and the old file of that name stays. Leftovers of a power cut are removed at the next start.
- **Nothing is replaced or deleted unasked.** Enter on a question always takes the safe answer. A folder with files in it is not deleted.
- **It says why not** before sending: no room, a name the card cannot hold, a file over 4 GB on a FAT32 card.

## Who can get in

Anyone on the same network who has the PIN. Five wrong PINs make everyone wait 30 s. The connection is plain HTTP, so someone who can listen on
the network could read it: use it on a network you trust. Requests from other web sites are refused. The program runs as root, because the cards'
files belong to root; what it may touch is held by the path rules above and their tests.

## How it is made

`pockette-transfer` (Python's standard library; `serve`, `status`, `list`), its page `usr/share/pockette/transfer/page.html`, and `file_transfer` in
`pockette-menu`, which reads what it is doing from `/run/pockette/transfer/info`. Port 80, or 8080 when that is taken. At rest it waits for a
connection and wakes for nothing but a look every 5 s at whether its screen is still there.

Tests: `tests/test_transfer.py` (the real server), `tests/test_transfer_page.js` (node), `tests/test_transfer_menu.sh`.

## Why this way

Of the other R36S firmwares (read 2026-12-24): ZyperOS, PaperPlane and Zenith have a browser page; ROCKNIX, dArkOSen and andr36oid share a network
folder (SMB); the MustardOS port has MTP, which the Mac's Finder cannot open. A card shown to the computer as a USB drive must leave the handheld
meanwhile and is damaged by a pulled cable. A network folder may be added beside the page later.

**One cable, no adapter**, is planned (`ROADMAP.md`, 5a). **Do not connect a computer to the USB-C port yet:** Pockette's device tree keeps that port's
own 5 V on at all times, against the computer's.
