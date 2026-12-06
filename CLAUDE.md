# pockette

ansiapps' own R36S CFW (RK3326 only) and its installer. Private. Plan, blockers and order: `docs/PLAN.md`;
research on what other firmwares do: `docs/FIRMWARE-RESEARCH.md`. **Nothing is built and nothing has run on a unit.**

- **Hub:** this app's entry is `~/Coding/ansiapps-apps/apps/pockette.md`; run `./check.py pockette` there. It depends on
  r3i6nos, r3i6nos-installer and ansiapps-packages; read their state from their hub entries, never copy it here.
- **Separate from r3i6nos.** `../r3i6nos` (menu, ports, runtimes, docs) is read only from here until the maintainer decides
  what Pockette reuses, piece by piece; change nothing there. r3i6nos's installer keeps the original-card plans; Pockette
  ships its own installer.
- **Pockette's own shipping rules are not set yet** (a decision in `ROADMAP.md`). Until then, as defaults only: record the
  licence and source of every vendored component; a kernel is built from its GPL source with the source offer; no ROMs, BIOS
  files or proprietary emulator assets; Rockchip boot binaries only after the maintainer accepts their terms
  (`docs/PLAN.md`, blocker 3). r3i6nos's rule 2 binds r3i6nos, not Pockette.
- **Only genuine RK3326 R36S boards.** A wrong image can damage some clones (speaker over-drive reported by other firmwares).
- **The user's data is theirs:** an installer erases only the card the user chose and confirmed, after saying what is erased.
- **Performance:** every port and the image consider the hardware for speed and write it down (README, Performance
  section; checklist in `../r3i6nos/docs/PERFORMANCE.md`). Measure on the unit; say untested what was not.
- **Shared UI rules** for the installer app: `~/Coding/ansiapps-packages/ui/kit/docs/ui-rules.md` (errors float and stay
  until acknowledged, progress for every wait, a splash at once, nothing a user sees mentions development docs). The
  installer app syncs the UI kit (`errors`, `progress`, `startup`, `theme`) in its first commit, when it is scaffolded.
- **macOS installer builds** are signed and notarized on the maintainer's Mac (global instructions), never on CI.
- **Shared code:** card safety, disk listing and raw writing are shared with r3i6nos-installer as a package in
  `ansiapps-packages` (a roadmap item); take it by path, never copy it.
- `ROADMAP.md` ticked in the same commit as the work; every open item rated S, M, L or XL.
- Say what was not run on a real R36S, on Windows or on Linux.
