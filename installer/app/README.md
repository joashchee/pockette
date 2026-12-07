# Pockette Installer

Puts Pockette on a microSD card for a genuine R36S (RK3326). Tauri 2 (Rust) with a React page. MIT. macOS first; Windows and Linux later.
Publisher ANSI Apps, `com.ansiapps.pockette-installer`. It lives in the Pockette repository until the first beta, then moves to its own public repository.

## What works (0.1.0, scaffold)
- Splash at once (static in `index.html`, then `StartupScreen` over the launch steps), errors that float until acknowledged, progress for every
  wait, the modern and ANSIapps themes with the colour themes, About with credits: the shared UI kit's `errors`, `progress`, `startup`, `theme`
  (synced copies in `src/ui/`, never edited; `node src/ui/check.mjs` checks them).
- **Faster graphics (optional):** shows Arm's licence, then downloads Arm's Mali-G31 driver with a determinate bar and a Stop button, pinned and
  checked (`../fetch`). Kept in the app's cache folder; writing it to the card is not in yet.
- **The card:** lists only removable, external whole disks (never the computer's own), a locked card shown but not chosen.
- **The image:** a `.img` file you pick; when the release's `SHA256SUMS` and `SHA256SUMS.minisig` sit beside it, they are checked against
  the release key and the file's hash, and the signed version is shown. Anything else is said to be not a signed release.
- **Write:** a confirm naming the card, then the card is looked at again, unmounted, opened raw (macOS asks for the password), written
  with the partition table last and a full read-back, and ejected; a bar for each phase and a Stop that leaves an empty table.
  **Never run on a real card yet.**
- Not yet: the board name, Arm's driver and a setup log written to the card, the backup of a stock card, downloading a release.

## Build
    npm install
    npm run check          # TypeScript and the UI kit copies
    npm run tauri dev      # the app, against Vite on port 1470
    npm run icons          # redraw the icon (scripts/build-icons.mjs) and make the platform set

The macOS release: `scripts/build-release.sh` (signed and notarized on the maintainer's Mac); written, never run yet.

## Licences
Own code MIT. ANSIapps Mono (`public/fonts/ansiapps/`) SIL OFL 1.1, unmodified, with `OFL.txt` and `NOTICE`. The icon and mark are original.
Arm's driver is never in this repository or the app: it is downloaded at the user's request, under Arm's licence, which the app shows first.
