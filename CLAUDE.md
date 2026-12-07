# pockette

ansiapps' own R36S CFW (RK3326 only) and its installer. Private. Plan, blockers and order: `docs/PLAN.md`; first-run cues and panel carousel: `docs/FIRST-RUN.md`;
research on what other firmwares do: `docs/FIRMWARE-RESEARCH.md`. **Nothing is built and nothing has run on a unit.**

- **R36S knowledge** lives in the hub, `~/Coding/ansiapps-apps/r36s/` (rules in its README): the single source of truth. Read it before R36S work;
  write every new R36S fact there (any app may), not here. Pockette's public docs (`docs/R36S-AUDIO.md` and the like) are short public copies,
  refreshed from it, that never name the hub.
- **Hub:** this app's entry is `~/Coding/ansiapps-apps/apps/pockette.md`; run `./check.py pockette` there. It depends on
  r3i6nos, r3i6nos-installer and ansiapps-packages; read their state from their hub entries, never copy it here.
- **Separate from r3i6nos.** `../r3i6nos` (menu, ports, runtimes, docs) is read only from here until the maintainer decides
  what Pockette reuses, piece by piece; change nothing there. r3i6nos's installer keeps the original-card plans; Pockette
  ships its own installer.
- **Shipping rules (decided 2026-12-06; r3i6nos's rule 2 binds r3i6nos, not Pockette):** the image's kernel is built from GPL
  source, with licence, source and pinned hash recorded in `NOTICE` and the GPL source offer with every release; patches pinned
  by hash; no ROMs, BIOS files, proprietary emulator assets or Mali blob (the installer may fetch Arm's G31 libmali to the user's card, opt-in, pinned, EULA shown and written with it; decided 2026-12-07); Rockchip `rkbin` boot binaries are fetched at build
  time pinned by commit and SHA-256, never committed, shipped with their LICENSE (DDR v2.12 first).
- **Licences:** own code MIT (`LICENSE`); kernel patches, dts and drivers GPL-2.0; third-party code keeps its own; the name
  and art are reserved. nttplay and nttview (proprietary, R36S-only grant) only as binaries from r3i6nos, never in this repo.
- **Reuse from r3i6nos:** the menu and theme in the first slice; ports, LÖVE and the DOS runtime one at a time after it.
- **Decided (maintainer, 2026-12-06):** kernel is mainline 6.12 LTS + Panfrost; the macOS installer is a direct download only, free and public; the image repo is private until the first beta (the first slice boots to the menu on the unit with sound, input and Panel 4), then public. **Write everything as if it will be read by the public:** no private paths, names or hub state in docs; licence and source of every vendored piece recorded; a public app takes shared packages only as `grants.toml` allows, by `tools/sync.mjs` copies.
- **Bare bones** (decided 2026-12-06, `docs/BARE-BONES.md`): nothing in the image unless the menu, a port or the boot needs it; nothing uses CPU when idle; the targets to beat are r3i6nos's idle 1.3 W and, against TreeOS's 12.4 s, a menu in under 5 s from the kernel. A package or service is added only with a one-line reason.
- **Sound is a report channel:** a long job pings softly, an error or the end of a routine has its own cue; volume capped and ramped; never the only report (`docs/FIRST-RUN.md`).
- **Only genuine RK3326 R36S boards.** A wrong image can damage some clones (speaker over-drive reported by other firmwares).
- **The user's data is theirs:** an installer erases only the card the user chose and confirmed, after saying what is erased.
- **Build image:** the shared R36S build image is r3i6nos's and not built yet; when its hub entry says delivered, move
  kernel, U-Boot and image builds to it with r3i6nos's script and keep no copy. Until then builds install their own packages.
- **Performance:** every port and the image consider the hardware for speed and write it down (README, Performance
  section; checklist in `../r3i6nos/docs/PERFORMANCE.md`). Measure on the unit; say untested what was not.
- **Shared UI rules** for the installer app: `~/Coding/ansiapps-packages/ui/kit/docs/ui-rules.md` (errors float and stay
  until acknowledged, progress for every wait, a splash at once, nothing a user sees mentions development docs). The
  installer app syncs the UI kit (`errors`, `progress`, `startup`, `theme`) in its first commit, when it is scaffolded.
- **macOS installer builds** are signed and notarized on the maintainer's Mac (global instructions), never on CI: Coupler's
  `scripts/build-release.sh` is the reference, notarytool profile `scorelessmusic`, signing by Scoreless Music. Publisher
  ANSI Apps and `com.ansiapps.pockette-installer` unless the maintainer says otherwise; "build the macOS app" means the `.app` only.
- **Layout:** the repository root is `~/Coding/pockette`; sibling repos are `../r3i6nos`, `../r3i6nos-installer`,
  `../ansiapps-packages`. Never copy another app's hub state here.
- **Shared code:** card safety, disk listing and raw writing are shared with r3i6nos-installer as a package in
  `ansiapps-packages` (a roadmap item). The installer is public, so it takes it as `tools/sync.mjs` copies under a `grants.toml` entry (asked in the hub), never by path and never hand-copied.
- `ROADMAP.md` ticked in the same commit as the work; every open item rated S, M, L or XL.
- Say what was not run on a real R36S, on Windows or on Linux.
