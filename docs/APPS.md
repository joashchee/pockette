# Apps added from a card

As r3i6nos installs its `.deb` apps: copy a package into **`pockette/install/`** on the games card (EASYROMS) or on the data card, and the menu
unpacks it the next time it starts (or from *Settings > Install apps from card*), with a bar and the ping. The folders are made on the cards at
the first start. **Not run on a unit.**

- A package: a `.deb` for `arm64` or `all`. The app's name is the package name without a leading `r36s-`; its program is `usr/games/<name>` or
  `usr/bin/<name>`, built for this image's libraries.
  No maintainer script is run and nothing is put outside its own folder, `/data/apps/<name>/` (the data partition: without it, nothing
  installs and the menu says so).
- **The highest version wins** across both cards (`sort -V`, so `~` pre-release versions do not sort as `dpkg` sorts them); a tie goes to the
  data card. NTT-Files and PlayFont built into the image are replaced only by a later version, and an image that catches up runs its own again.
- **Removed** only when the folder it came from is there and its `.deb` is not: a card that is out removes nothing.
- **An added app's printed name:** the one line of `usr/share/pockette/name` in its package (letters, digits, spaces, `+`, `-` and `.`, 24 at most); without it an `ntt` package is
  `NTT-` and its word (`nttpiano`: NTT-Piano), any other its package name. Its package, program and data folder keep their own names (`names.sh`).
- An added app appears in the menu under that name. Its files go in a folder of that name on the data card, else the games card.
- **Trust:** a package from the card runs as root, unsigned, as r3i6nos's do (there as an ordinary user). Whoever can write the card can already
  replace the kernel on it.

## Holding the CPU clock while playing

The clock follows the load, and a decoder busy in short bursts may not raise it. An app that needs a steady clock **while it plays**
writes a file named by its own process ID, `/run/pockette/cpu-hold/<pid>`, holding the clock in MHz (empty: 1296, the most a hold gets),
and removes it when it pauses or stops. Within a second the lowest clock is raised to the highest asked; it goes back when no file is
left, and a file whose process has ended is dropped, so a crash holds nothing. Where the folder does not exist (another system), do
nothing. It costs battery: hold only while sound plays, and ask no more than is needed. USB earphones already hold the clock by
themselves. Not run on a unit (`tests/test_cpu_hold.sh`, a fake `/sys`).

## Automatic sleep

The unit goes to sleep after a while with no button, no sound and a still screen (`STANDBY.md`). Two files, each named by the app's own process ID;
where the folder does not exist, do nothing. **Not run on a unit.**

- **Staying awake:** make `/run/pockette/stay-awake/<pid>` for work that must not be interrupted and that nobody could see from outside (a long
  computation on one core, a slow download), and remove it after. One whose process has ended is dropped. A copy, a conversion on several cores
  or a playing sound needs none.
- **Saying that you are silent:** an app that keeps its sound device open when nothing sounds looks as if it played, and the unit never sleeps by
  itself. Make `/run/pockette/silent/<pid>` once all you play has been silence for a few seconds, and **remove it before the next sound**.
  Closing or pausing the device does as well and saves more.

## Command-line tools

A package that holds the file `usr/share/pockette/tool` (r3i6nos's `usr/share/r3i6nos/tool` counts too) is a tool package: it gets no menu item,
and every program in its `usr/bin` and `usr/games` is linked into `/data/apps/.bin`, the last folder on `PATH`, so a command of the image with the
same name wins. A tool finds its own files from where it is, following the link (`readlink -f "$0"`). **Not run on a unit.**

`pockette-apps` (`pending`, `install`, `list`, `bin NAME`), `pockette-run-app NAME`; `tests/test_apps.sh`.

The data card (the second slot) is off in the kernel until it boots on a unit (`DATA-CARD.md`); the games card's folder works without it.
