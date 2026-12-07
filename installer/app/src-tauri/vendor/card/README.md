# ansiapps-card

The card code of the ansiapps R36S card installers, in one copy: r3i6nos-installer takes it by path, Pockette's public
installer by a granted copy (`grants.toml`, recipe `pockette-installer-card`). MIT.

| Module | What |
|---|---|
| `card` | What may be listed, read and written: whole, removable, external, not the system disk, has a size; writing also needs the lock switch up; the write-time recheck against the id and size the user confirmed; the backed-up card is a target only after a verified backup |
| `macos` | The disk listing from `diskutil` plists (system disk found through APFS stores), unmount without eject |
| `rawdev` | Raw `/dev/rdiskN` opens, read-only or read and write, with `authopen` as the fallback; free space |
| `mbr` | The four primary entries of sector 0; building a table; the empty table |
| `write` | A write in an order that survives a pulled card (empty table first, regions, read-back of all of them, real table last), with progress, cancel, and every region's SHA-256 for the setup log |

The rules decide on values; the platform code only feeds them, so the rules are tested without a disk. Windows and
Linux listing and raw access are still to come.

## Tested, and not

- `cargo test`: 24 tests (2026-12-07). The write is tested on memory: a card pulled at six points always holds the
  empty table, a cancel leaves it too, a fake-capacity card (writes wrap) is caught by the read-back and never gets
  the real table, plans that would overwrite the table, run past the card or overlap are refused before a byte is
  written, and a source shorter or longer than it says is an error.
- On the maintainer's Mac (2026-12-06, from r3i6nos-installer, before the move): `list_cards` on a 62.7 GB card in a
  USB reader, the read-only raw open both directly and through `authopen`.
- **Never run:** `open_write` (direct or through `authopen`), `write` on a real card, the lock-switch key on a locked
  card. Nothing on Windows or Linux.
