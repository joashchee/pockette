# The board file (format 1, proposed 2026-12-07)

The one file that tells a Pockette card which panel it has. Written by the installer (board name step) or by the first-run
carousel (`FIRST-RUN.md`); read at boot to pick the panel. **Proposed by Claude; the format number makes a later change safe.**
The menu reads it at start and runs the carousel without it (`FIRST-RUN.md`); the first slice has Panel 4 only, so it picks nothing yet.

## Where

`pockette/board.txt` on the BOOT partition (FAT), next to `pockette/libmali/`. Plain ASCII, LF line ends, at most 4 KB.
A file that is missing, unreadable or of an unknown format means "unknown": the carousel runs.

## Format

```
format: 1
panel: panel4
confirmed-by: installer
board-name: R36S-V20 2023-12-23
written: 2026-12-07T10:15:00Z
by: pockette-installer 0.1.0
```

One `key: value` per line; keys in lower case; unknown keys are kept and ignored (a newer writer may add some); a `#` line is
a comment. Required: `format`, `panel`, `confirmed-by`.

| Key | Values | Meaning |
|---|---|---|
| `format` | `1` | this layout; a reader refuses a higher number and runs the carousel |
| `panel` | an id from the panel table: `panel4` today (`[a-z0-9-]`, at most 32) | which timings and init sequence to use |
| `confirmed-by` | `installer`, `carousel`, `user` | who chose: the board name typed in the installer, a face-button press on the carousel, or a person editing the file |
| `board-name` | free text, at most 64 printable ASCII characters | what the user typed from the back of the console; for reports only, never parsed |
| `written` | UTC time, ISO 8601 | when |
| `by` | program and version | what wrote it |

## Rules

- Written whole to `board.txt.tmp`, read back, then renamed over `board.txt`, so a pulled card leaves the old file or none.
- `confirmed-by: installer` does not stop the carousel from running if that panel shows nothing: a wrong board name is
  possible. The carousel then writes `confirmed-by: carousel`.
- The setup log on BOOT records each write.
