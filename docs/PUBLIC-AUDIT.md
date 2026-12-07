# Public-readiness audit (2026-12-07)

The repository went public on 2026-12-07, before the first beta (`ROADMAP.md`, section 5b). This is the check of every tracked
file against the shipping rules (`CLAUDE.md`) before the first release is published. Re-run it before each release:
`git ls-files`, the binary files among them, and a search for private names.

## Result

| Check | Result |
|---|---|
| Binary files tracked | only the installer's icons (original art from `scripts/build-icons.mjs`) and ANSIapps Mono's `.woff`/`.woff2` (OFL 1.1, licence beside them). No kernel, module, firmware, `rkbin`, Mali, ROM, BIOS, nttplay or nttview file |
| File over 1 MB ever committed | none (checked 2026-12-07) |
| Build output | `build-out/` ignored; nothing from it tracked |
| Vendored code, each in `NOTICE` with licence and commit | DOSBox Staging patches (GPL-2.0-or-later), `pockette-run-dos` (MIT), the card code (MIT), the UI kit (MIT), ANSIapps Mono (OFL 1.1), the icons (MIT). Downloaded at build time, pinned by hash: Buildroot, DOSBox Staging, DBOPL, iir1, and later the kernel, U-Boot and `rkbin` |
| GPL source with every release | `image/release.sh` refuses a release without `legal-info.tgz`; `docs/SOURCE-OFFER.md` |
| Stage 1 root file system | holds six **TreeOS kernel modules** (GPL binaries): not releasable until TreeOS's kernel source and config go in the release as an extra archive (`SOURCE-OFFER.md`). Stage 2 builds its own kernel, so this ends there |
| Panel data | Panel 4 only, from TreeOS's GPL driver once vendored; the rest waits on the maintainer (`PANELS.md`) |
| `rkbin` | not fetched yet; when it is: at build time, pinned, its `LICENSE` in the image and the release |
| Old commits with the maintainer's folder names (`562a580`, `d3ade5c`) | accepted by the maintainer (no history rewrite) |

## Open (each also a roadmap item)

1. **The vendored card code names a private repository** (`installer/app/src-tauri/vendor/card/README.md`, `src/lib.rs`): fixed
   in the shared package's working tree on 2026-12-07, waiting on its commit there; then the copy is synced again. Copies are never
   edited here.
2. **ANSIapps Mono's `OFL.txt` copyright line links the font's repository, which is not public** (the link answers 404 signed
   out). The fix is in the font's own repository (make it public, or change the line there), then a fresh copy here; a licence
   text is never edited in a copy.
3. **The lock files' names** (`ansiapps-packages.lock.json`) are the sync tool's own; they name the shared-package collection, not a
   path. Kept.
