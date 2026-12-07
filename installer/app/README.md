# Pockette Installer

Puts Pockette on a microSD card for a genuine R36S (RK3326). Tauri 2 (Rust) with a React page. MIT. macOS first; Windows and Linux later.
Publisher ANSI Apps, `com.ansiapps.pockette-installer`. It lives in the Pockette repository until the first beta, then moves to its own public repository.

## What works (0.1.0, scaffold)
- Splash at once (static in `index.html`, then `StartupScreen` over the launch steps), errors that float until acknowledged, progress for every
  wait, the modern and ANSIapps themes with the colour themes, About with credits: the shared UI kit's `errors`, `progress`, `startup`, `theme`
  (synced copies in `src/ui/`, never edited; `node src/ui/check.mjs` checks them).
- **Faster graphics (optional):** shows Arm's licence, then downloads Arm's Mali-G31 driver with a determinate bar and a Stop button, pinned and
  checked (`../libmali-fetch`). Kept in the app's cache folder; writing it to the card comes with the card steps.
- Not yet: choosing the card, the image, writing (they show "Coming in a later build").

## Build
    npm install
    npm run check          # TypeScript and the UI kit copies
    npm run tauri dev      # the app, against Vite on port 1470
    npm run icons          # redraw the icon (scripts/build-icons.mjs) and make the platform set

The macOS release (`scripts/build-release.sh`, signed and notarized on the maintainer's Mac) is not written yet.

## Licences
Own code MIT. ANSIapps Mono (`public/fonts/ansiapps/`) SIL OFL 1.1, unmodified, with `OFL.txt` and `NOTICE`. The icon and mark are original.
Arm's driver is never in this repository or the app: it is downloaded at the user's request, under Arm's licence, which the app shows first.
