# pockette

**What Pockette is for** (the maintainer, 2026-12-17): not gaming, which many R36S firmwares already do. It aims to be **the most performant
audio and music apps handheld the R36S hardware allows**, with **MIDIDOS**, its audio/music optimised DOS environment. Games are an opt-in
bonus. When choosing work, space, power or performance trade-offs, audio and music come first.

ansiapps' own R36S CFW (RK3326 only) and its installer. Public, pre-release. Plan, blockers and order: `docs/PLAN.md`; first-run cues and
panel carousel: `docs/FIRST-RUN.md`; research on what other firmwares do: `docs/FIRMWARE-RESEARCH.md`. **Our 6.12 kernel and system boot to the menu on both units, on Pockette's own loader
with published source (`docs/CARD-IMAGE.md`), the default since 2027-01-01.** TreeOS's loader is an option to compare with, never for a release.

- **This repository is public** (decided 2026-12-07, ahead of the first beta). Every tracked file and commit is public: no private
  paths, private repo names or maintainer-only state in it. The maintainer's local notes go in `CLAUDE.local.md` (ignored by git);
  read it when it is there.
- **R36S facts** in Pockette's docs (`docs/R36S-AUDIO.md` and the like) are short copies with their date and source; each says what
  is untested on a unit.
- **r3i6nos is retiring; Pockette replaces it** (the maintainer, 2026-12-16). Brought over: tool packages, the port template, stream tools,
  network updates, the screen mirror and IO Checker (`ROADMAP.md` 5a). Not brought over: its font editor, PortMaster and DOS runtime.
  Names that built apps rely on (`R3I6NOS_*` variables, `r3i6nos_*` theme files, `/run/r3i6nos-hotplug`, `/run/loveos/mirror`) stay.
- **Shipping rules (decided 2026-12-06; r3i6nos's rule 2 binds r3i6nos, not Pockette):** the image's kernel is built from GPL
  source, with licence, source and pinned hash recorded in `NOTICE` and the GPL source offer with every release; patches pinned
  by hash; no ROMs, BIOS files, proprietary emulator assets or Mali blob (the installer may fetch Arm's G31 libmali to the user's
  card, opt-in, pinned, EULA shown and written with it; decided 2026-12-07); Rockchip `rkbin` boot binaries are fetched at build
  time pinned by commit and SHA-256, never committed, shipped with their LICENSE (DDR v2.12 first).
- **Releases** (decided 2026-12-07): GitHub Releases on this repository, every one marked **pre-release** until the first beta
  (the first slice boots to the menu on the unit with sound, input and Panel 4). Each carries `SHA256SUMS`, `SHA256SUMS.minisig`
  (the Ed25519 release key) and the GPL source offer; the installer trusts the signature, not the host.
  **The first pre-release is the card image alone, no installer** (2026-12-31; `docs/INSTALL.md`); the README's Performance rows may say *not measured* in it.
  **PlayFont and Hydrolik are not in it** (2027-01-01): build it without `--playfont` and `--hydrolik`.
- **Names** (the maintainer): an NTT program is printed `NTT-` and the word (NTT-Files, NTT-Piano), MIDIDOS in capitals, wherever a person reads it; packages, programs, files and data
  folders keep theirs (`nttfiles`, `NTTFiles/`, `mididos`). `names.sh` gives the menu an added app's printed name.
- **Licences:** own code MIT (`LICENSE`); kernel patches, dts and drivers GPL-2.0; third-party code keeps its own; the name
  and art are reserved. nttplay and nttview (proprietary, R36S-only grant) only as binaries, never in this repo.
- **Every shared ansiapps item comes from ansiapps' shared packages, its single home** (decided by the maintainer 2026-12-15): the binaries their
  own builds make (nttplay's R36S build; nttview's once they build one for the R36S, until then the one built from them for r3i6nos), and code
  only as granted, committed copies. Never a copy kept in, or taken from, another app's tree or build when the shared packages have their own.
- **LAUNCHER** (ansiapps' DOS program launcher, proprietary, free; decided 2026-12-10): releases carry it as a binary only
  (`image/build.sh --launcher DIR`, `docs/DOS-LAUNCHER.md`); its source never comes into this repository.
- **PlayFont** (ansiapps' SoundFont and synth host, proprietary, sold; decided 2026-12-12): releases carry it too, as a binary only
  (`image/build.sh --playfont DIR`, `docs/PLAYFONT.md`); its source never comes into this repository.
- **Hydrolik** (ansiapps' music player, proprietary, free for the R36S; decided 2026-12-14): built into the image and carried by releases as a
  binary only (`image/build.sh --hydrolik DIR`, `docs/HYDROLIK.md`); its source never comes into this repository.
- **Reuse from r3i6nos:** the menu and theme in the first slice; ports one at a time after it. **Runtimes** (the maintainer, 2026-12-17,
  replacing the parity rule of 2026-12-08): the image ships LÖVE 11.5 and 12.0, and DOS; Solarus, AGS, Godot, Ren'Py and Pyxel are opt-in
  packages built beside it (`docs/RUNTIMES.md`); games follow r3i6nos's input mapping and theme. The menu is nested, its items chosen by name.
- **Decided (maintainer, 2026-12-06):** kernel is mainline 6.12 LTS + Panfrost; the macOS installer is a direct download only,
  free and public. Licence and source of every vendored piece recorded; shared ansiapps packages come in only as granted,
  committed copies, never by path and never hand-copied.
- **Text mode** (the maintainer, 2026-12-13, `docs/UI.md`): every app and port, the menu included, draws 64x24 cells of ANSIapps Mono 10x20 (full glyphs,
  256 colours) unless granted graphics mode; third-party games draw their own. The menu is to be easy to use before release.
- **pockette-theme** (the maintainer, 2026-12-13, `docs/UI.md`): **always use gradients**; **the drop shadow of every pop-over window is monochrome**
  (what is under it stays readable in dark grey, never a solid block); Nord by default; the full glyph set. Before release, development and debug
  items move to a hidden Developer menu.
- **Bare bones** (decided 2026-12-06, `docs/BARE-BONES.md`): nothing in the image unless the menu, a port or the boot needs it; nothing uses CPU when idle; the targets to beat are r3i6nos's idle 1.3 W and, against TreeOS's 12.4 s, a menu in under 5 s from the kernel. A package or service is added only with a one-line reason.
- **Whenever the user has to wait, give audio and visual progress** (decided 2026-12-09): a bar or a count on the screen and the soft ping every
  4 s, then the done or error cue, as the long checks do (`docs/MENU.md`); a wait with neither is a bug. Ren'Py's first compile has both.
- **Audio fidelity is a prime priority** (the maintainer, 2026-12-16): sound plays clean on every output (speaker, jack, USB) before anything
  else is tuned; a click, crackle or stutter is a bug. USB sound needs the hold (`docs/R36S-AUDIO.md`, "USB audio").
- **Reports go to the data card** (the maintainer, 2026-12-17, `docs/UNITS.md`): when a data card is open, every report, log, benchmark and check
  result is written to its `pockette-units/<unit>/`, so a unit's results are harvested from one place; BOOT only when there is none, and for
  state the system reads back (copied across). Write through `pk_unit_dir`, never a BOOT path.
- **Sound is a report channel:** a long job pings softly, an error or the end of a routine has its own cue; volume capped and ramped; never the only report (`docs/FIRST-RUN.md`).
- **Only genuine RK3326 R36S boards.** A wrong image can damage some clones (speaker over-drive reported by other firmwares).
- **The user's data is theirs:** an installer erases only the card the user chose and confirmed, after saying what is erased.
- **Performance:** every port and the image consider the hardware for speed and write it down (README, Performance
  section). Measure on the unit; say untested what was not.
- **Installer UI:** errors float and stay until acknowledged, progress for every wait, a splash at once, nothing a user sees
  mentions development docs. The UI kit (`errors`, `progress`, `startup`, `theme`) is vendored and never edited here.
- **macOS installer builds** are signed and notarized on the maintainer's Mac, never on CI; publisher ANSI Apps,
  `com.ansiapps.pockette-installer`; "build the macOS app" means the `.app` only.
- `ROADMAP.md` ticked in the same commit as the work; every open item rated S, M, L or XL.
- Say what was not run on a real R36S, on Windows or on Linux.
