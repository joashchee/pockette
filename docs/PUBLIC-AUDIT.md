# Public-readiness audit (2026-12-07)

The repository went public on 2026-12-07, before the first beta (`ROADMAP.md`, section 5b). This is the check of every tracked
file against the shipping rules (`CLAUDE.md`) before the first release is published. Re-run it before each release:
`git ls-files`, the binary files among them, and a search for private names.

## Result

**Run again 2026-12-31** over the tracked files: no file over 1 MB, now or in any commit; the only binaries new since are our own test programs and samples, ANSIapps' MIDI
piece and AGS's fonts, all in `NOTICE` or made here. Fixed: `docs/MEMORY-CLOCK.md` named a private repository; `NOTICE` had no hash for six of our kernel patches (0005, 0006, 0017
to 0019, 0021). Not checked: a release's own files, as none is made yet. Run it once more on the commit that is released.

| Check | Result |
|---|---|
| Binary files tracked | only the installer's icons (original art from `scripts/build-icons.mjs`) and ANSIapps Mono's `.woff`/`.woff2` (MIT, licence beside them). No kernel, module, firmware, `rkbin`, Mali, ROM, BIOS, nttplay or nttview file |
| File over 1 MB ever committed | none (checked 2026-12-07) |
| Build output | `build-out/` ignored; nothing from it tracked |
| Vendored code, each in `NOTICE` with licence and commit | mididos (GPL-2.0-or-later, built from its own repository), `pockette-run-dos` (MIT), the card code (MIT), the UI kit (MIT), ANSIapps Mono (MIT), the icons (MIT). Downloaded at build time, pinned by hash: Buildroot, the kernel, U-Boot, `rkbin`, DOSBox Pure and the runtimes |
| GPL source with every release | `image/release.sh` refuses a release without `legal-info.tgz`; `docs/SOURCE-OFFER.md` |
| Stage 1 root file system | holds six **TreeOS kernel modules** (GPL binaries): not releasable until TreeOS's kernel source and config go in the release as an extra archive (`SOURCE-OFFER.md`). Stage 2 builds its own kernel, so this ends there |
| Panel data | Panel 4 only, from TreeOS's GPL driver once vendored; the rest waits on the maintainer (`PANELS.md`) |
| `rkbin` | fetched at build time, pinned, never committed; `make-card.sh` puts its `LICENSE` on BOOT with our loader |
| Old commits with the maintainer's folder names (`562a580`, `d3ade5c`) | accepted by the maintainer (no history rewrite) |

## Open (each also a roadmap item)

1. ~~The vendored card code names a private repository~~: fixed in the shared package (`dbde78d`) and synced, 2026-12-07.
2. ~~ANSIapps Mono's licence linked a private repository~~: the font's repository is public and the font is MIT (2026-12-07); a
   fresh copy (fonts, `LICENSE-MIT`, `NOTICE`) is here. The UI kit's copy says MIT too (kit `d954189`, synced).
3. **The lock files' names** (`ansiapps-packages.lock.json`) are the sync tool's own; they name the shared-package collection, not a
   path. Kept.
