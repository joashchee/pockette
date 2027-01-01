#!/bin/sh
# Buildroot post-build: $1 is the target root. Adds the cue sounds, the report tool, the kernel modules (if given) and removes what a bare image does not need.
set -eu
T=$1
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../../../.." && pwd)
python3 "$HERE/gen-cues.py" "$T/usr/share/pockette/cues"
# the console's font: ANSIapps Mono 10x20 (MIT, the theme's copy), so the shell tools draw 64x24 cells (docs/UI.md); S01base loads it
mkdir -p "$T/usr/share/pockette"
python3 "$HERE/gen-console-font.py" "$REPO/image/br2-external/package/pockette-theme/theme/font/ansiapps-mono/ansiapps_cp437.lua" "$T/usr/share/pockette/console.psf"
install -m 0644 "$HERE/modules.allow" "$T/etc/pockette-modules"
# the image's version, for the reports (it was never written before 0.0.7: their "image:" lines were empty)
printf '%s (%s)\n' "$(cat "$REPO/VERSION")" "${PK_CONFIG:-$(basename "$BASE_DIR" 2>/dev/null)}" > "$T/etc/pockette-version"
install -m 0755 "$REPO/tools/spike/pockette-spike-report" "$T/usr/bin/pockette-spike-report"
# no login prompts: the image has no getty (a development SSH switch is the only way in)
sed -i '/getty/d' "$T/etc/inittab" 2>/dev/null || true
# the modules of the kernel on the card, taken from a unit that boots it (PK_MODULES_TAR, never committed: they are the kernel's, GPL, local test only)
if [ -n "${PK_MODULES_TAR:-}" ] && [ -f "$PK_MODULES_TAR" ]; then
  tar xzf "$PK_MODULES_TAR" -C "$T"
elif [ ! -d "$T/lib/modules" ]; then echo "post-build: no PK_MODULES_TAR and no kernel of our own, so no kernel modules (no USB Ethernet)"; fi
# keep only the listed modules (and what they need), whichever kernel they came from (TreeOS's for stage 1, ours for stage 2)
for d in "$T"/lib/modules/*/; do
  [ -f "${d}modules.dep" ] || continue
  python3 "$HERE/select-modules.py" "${d%/}" "$HERE/modules.allow"
  # and the index again, for what is left: it listed all 600 (0.8 MB) after a clean kernel build (2026-12-13)
  DM=$(ls "${HOST_DIR:-}"/sbin/depmod 2>/dev/null || command -v depmod || true)
  [ -n "$DM" ] && "$DM" -b "$T" "$(basename "$d")"
done
# Buildroot's own boot scripts are not ours: the image starts only the S* scripts of this overlay (S01base, S04data, S05clock, S05modules, S06unit, S07gpu, S08persist, S10sound, S12hotplug, S13standby, S20devnet, S30firstrun, S90power, S95report).
# Dropbear in particular must NOT start by itself: SSH is the development switch (S20devnet), off unless /boot/ssh-on exists.
for f in "$T"/etc/init.d/S*; do
  case $(basename "$f") in S01base|S04data|S05clock|S05modules|S06unit|S07gpu|S08persist|S10sound|S12hotplug|S13standby|S20devnet|S30firstrun|S31music|S90power|S95report) ;; *) rm -f "$f";; esac
done
mkdir -p "$T/boot" "$T/data" "$T/roms" "$T/roms2"   # /data: the data partition's mount point (docs/DATA-PARTITION.md); /roms and /roms2 the
# games partition and the data card (docs/DATA-CARD.md); the root is read-only at run time
# the graphics image (it has the runtimes): the benchmark games and r3i6nos's samples, built in so the Runtime check needs nothing on the card (docs/RUNTIMES.md)
if [ -d "$T/usr/lib/pockette-runtimes" ]; then
  rm -rf "$T/usr/share/pockette/games"; mkdir -p "$T/usr/share/pockette"
  cp -R "$REPO/tools/runtimes/games" "$T/usr/share/pockette/games"
  find "$T/usr/share/pockette/games" -name .DS_Store -exec rm -f {} +   # macOS's own, left by Finder in a working copy
  # Ren'Py's scripts, compiled now: the engine's own common ones and the built-in games'. The unit's root is read-only, so without this Ren'Py
  # compiled them again at every start and could not keep them (2026-12-13; about 0.8 MB). The build host is arm64, as the unit is.
  RP=$T/usr/lib/pockette-runtimes/renpy
  if [ -x "$RP/startRENPY" ] && [ "$(uname -m)" = aarch64 ]; then
    RH=$(mktemp -d)
    for g in "$T/usr/share/pockette/games/Renpy"/*; do
      [ -d "$g/game" ] || continue
      # Buildroot has rewritten the launcher's library path to the unit's, so the build host is told where the library is
      LD_LIBRARY_PATH="$RP/lib/py3-linux-aarch64" HOME=$RH RENPY_LOG_BASE=$RH SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout 600 "$RP/startRENPY" "$g" compile > "$RH/compile.log" 2>&1 \
        || { echo "post-build: Ren'Py could not compile $g:"; tail -n 20 "$RH/compile.log"; exit 1; }
      # game/cache (about 0.5 MB a game) is left out: the game runs from a writable copy, where the first start makes it and keeps it
      rm -rf "$g/game/cache" "$g/game/saves" "$g/log.txt" "$g/errors.txt" "$g/traceback.txt"
    done
    rm -rf "$RH"
  fi
else rm -rf "$T/usr/bin/pockette-runtime-check" "$T/usr/share/pockette/music" "$T/etc/init.d/S31music"; fi   # nothing plays music there
# bare bones: no docs, man pages, info, locales
rm -rf "$T/usr/share/man" "$T/usr/share/doc" "$T/usr/share/info" "$T/usr/share/locale" "$T/usr/share/bash-completion" 2>/dev/null || true
# nttplay and nttview (ansiapps' own, proprietary, shipped under an R36S-only grant; decided 2026-12-06): only as binaries built by ansiapps'
# shared packages, their single home (2026-12-15), never in this repository. PK_NTTPLAY_DIR (image/build.sh --nttplay DIR) holds nttplay, NOTICE
# and SOURCE as their own R36S build makes it, and wins; PK_NTT_DIR (--ntt DIR) holds nttplay/ and nttview/ subfolders (each with its binary,
# NOTICE and SOURCE; nttview's samples), as r3i6nos's build folder has them. The graphics image only: NTT-Files plays MIDI and tracker music through nttplay (docs/NTTFILES.md).
if [ -d "$T/usr/lib/pockette-runtimes" ]; then
  L=$T/usr/share/pockette/licences
  if { [ -n "${PK_NTT_DIR:-}" ] && [ -d "$PK_NTT_DIR" ]; } || { [ -n "${PK_NTTPLAY_DIR:-}" ] && [ -d "$PK_NTTPLAY_DIR" ]; }; then
    for t in nttplay nttview; do
      D=${PK_NTT_DIR:-/nonexistent}/$t; [ "$t" = nttplay ] && [ -n "${PK_NTTPLAY_DIR:-}" ] && [ -f "$PK_NTTPLAY_DIR/nttplay" ] && D=$PK_NTTPLAY_DIR
      b=$D/$t
      if [ -f "$b" ] && od -A n -t x1 -j 18 -N 2 "$b" | grep -q 'b7 00'; then   # ELF machine 0xb7: aarch64
        install -m 0755 "$b" "$T/usr/bin/$t"; mkdir -p "$L/$t"
        for n in NOTICE NOTICE-font; do [ -f "$D/$n" ] && install -m 0644 "$D/$n" "$L/$t/$n"; done
        # SOURCE: the tool, its commit and date only (the build folder's line may name where it was built, which is not public)
        awk -v t="$t" 'NF >= 2 { print t, $(NF-1), $NF; exit }' "$D/SOURCE" > "$L/$t/SOURCE" 2>/dev/null
        echo "post-build: $t from $( [ "$D" = "${PK_NTTPLAY_DIR:-}" ] && echo "the shared packages' build" || echo "the --ntt folder") ($(cat "$L/$t/SOURCE"))"
      else echo "post-build: no arm64 $t in $D: the image has no $t"; fi
    done
    [ -d "${PK_NTT_DIR:-/nonexistent}/nttview/samples" ] && { mkdir -p "$T/usr/share/nttview"; cp -R "$PK_NTT_DIR/nttview/samples" "$T/usr/share/nttview/"; }
  else echo "post-build: no PK_NTT_DIR or PK_NTTPLAY_DIR: no nttplay or nttview (NTT-Files's Info says playing needs nttplay)"; fi
fi
# NTT-Files (ansiapps' two-panel file manager, MIT; once r3i6nos's Commander): from the NTTFiles.deb its own build makes.
# PK_NTTFILES_DIR (image/build.sh --nttfiles DIR) holds NTTFiles.deb; its program and its notices are unpacked into the graphics
# image (docs/NTTFILES.md). An output folder from an older build still has Commander's files: they are removed.
if [ -d "$T/usr/lib/pockette-runtimes" ]; then
  rm -f "$T/usr/bin/commander" "$T/usr/bin/pockette-run-commander" "$T/usr/bin/nttfiles"
  rm -rf "$T/usr/share/commander" "$T/usr/share/pockette/licences/commander" "$T/usr/share/pockette/licences/nttfiles"
  NFD=${PK_NTTFILES_DIR:-}
  if [ -n "$NFD" ] && [ -f "$NFD/NTTFiles.deb" ]; then
    W=$(mktemp -d); ( cd "$W" && ar x "$NFD/NTTFiles.deb" && tar xf data.tar.* ) || { echo "post-build: NTTFiles.deb cannot be unpacked" >&2; exit 1; }
    b=$W/usr/games/nttfiles
    if [ -f "$b" ] && od -A n -t x1 -j 18 -N 2 "$b" | grep -q 'b7 00'; then   # ELF machine 0xb7: aarch64
      install -m 0755 "$b" "$T/usr/bin/nttfiles"
      mkdir -p "$T/usr/share/pockette/licences/nttfiles"
      for n in copyright NOTICE README.txt; do
        [ -f "$W/usr/share/doc/nttfiles/$n" ] || { echo "post-build: NTTFiles.deb lacks its notice $n" >&2; exit 1; }
        install -m 0644 "$W/usr/share/doc/nttfiles/$n" "$T/usr/share/pockette/licences/nttfiles/$n"
      done
      # the font's licence: LICENSE-MIT, or OFL.txt in a package built before the font's licence file was renamed
      n=LICENSE-MIT; [ -f "$W/usr/share/doc/nttfiles/$n" ] || n=OFL.txt
      [ -f "$W/usr/share/doc/nttfiles/$n" ] || { echo "post-build: NTTFiles.deb lacks the font's licence (LICENSE-MIT)" >&2; exit 1; }
      install -m 0644 "$W/usr/share/doc/nttfiles/$n" "$T/usr/share/pockette/licences/nttfiles/$n"
      echo "post-build: NTT-Files $(tar xOf "$W"/control.tar.* ./control 2>/dev/null | sed -n 's/^Version: //p') from NTTFiles.deb"
    else echo "post-build: NTTFiles.deb has no arm64 nttfiles: the image has no NTT-Files"; fi
    rm -rf "$W"
  else echo "post-build: no PK_NTTFILES_DIR with NTTFiles.deb: no NTT-Files (the menu says so)"; fi
fi
# PlayFont (ansiapps' SoundFont and synth host; closed source and sold): only as the PlayFont.deb its own build makes, never in this
# repository. PK_PLAYFONT_DIR (image/build.sh --playfont DIR) holds PlayFont.deb; its program, its screen code and its notices are unpacked
# into the graphics image (docs/PLAYFONT.md). It needs SDL2, libm and libgcc, which the image has.
if [ -d "$T/usr/lib/pockette-runtimes" ]; then
  rm -f "$T/usr/bin/playfont"; rm -rf "$T/usr/share/playfont" "$T/usr/share/pockette/licences/playfont"
  PFD=${PK_PLAYFONT_DIR:-}
  if [ -n "$PFD" ] && [ -f "$PFD/PlayFont.deb" ]; then
    W=$(mktemp -d); ( cd "$W" && ar x "$PFD/PlayFont.deb" && tar xf data.tar.* ) || { echo "post-build: PlayFont.deb cannot be unpacked" >&2; exit 1; }
    b=$W/usr/games/playfont
    if [ -f "$b" ] && [ -f "$W/usr/share/playfont/app.js" ] && od -A n -t x1 -j 18 -N 2 "$b" | grep -q 'b7 00'; then   # ELF machine 0xb7: aarch64
      install -m 0755 "$b" "$T/usr/bin/playfont"   # app.js is found at ../share/playfont/app.js from the program
      mkdir -p "$T/usr/share/playfont" "$T/usr/share/pockette/licences/playfont"
      install -m 0644 "$W/usr/share/playfont/app.js" "$T/usr/share/playfont/app.js"
      for n in NOTICE copyright LICENSE-MIT ANSIapps-Mono-LICENSE-MIT ANSIapps-Mono-OFL.txt; do [ -f "$W/usr/share/doc/playfont/$n" ] && install -m 0644 "$W/usr/share/doc/playfont/$n" "$T/usr/share/pockette/licences/playfont/$n"; done
      echo "post-build: PlayFont $(tar xOf "$W"/control.tar.* ./control 2>/dev/null | sed -n 's/^Version: //p') from PlayFont.deb"
    else echo "post-build: PlayFont.deb has no arm64 playfont or no app.js: the image has no PlayFont"; fi
    rm -rf "$W"
  else echo "post-build: no PK_PLAYFONT_DIR with PlayFont.deb: no PlayFont (the menu says so)"; fi
fi
# Hydrolik (ansiapps' music player; proprietary, free for the R36S): only as the Hydrolik.deb its own build makes, never in this repository.
# PK_HYDROLIK_DIR (image/build.sh --hydrolik DIR) holds Hydrolik.deb; its program and its notices are unpacked into the graphics image
# (docs/HYDROLIK.md). It needs SDL2, libc, libm and libgcc_s, which the image has, and nttplay (--ntt) to decode; without nttplay it says so.
if [ -d "$T/usr/lib/pockette-runtimes" ]; then
  rm -f "$T/usr/bin/hydrolik"; rm -rf "$T/usr/share/pockette/licences/hydrolik"
  HYD=${PK_HYDROLIK_DIR:-}
  # its build's file is Hydrolik.deb or r36s-Hydrolik.deb; a folder was named and holds neither: stop, never an image quietly without it
  HDEB=; for d in "$HYD/r36s-Hydrolik.deb" "$HYD/Hydrolik.deb"; do [ -z "$HYD" ] || [ ! -f "$d" ] || { HDEB=$d; break; }; done
  [ -z "$HYD" ] || [ -n "$HDEB" ] || { echo "post-build: no Hydrolik.deb or r36s-Hydrolik.deb in the --hydrolik folder" >&2; exit 1; }
  if [ -n "$HDEB" ]; then
    W=$(mktemp -d); ( cd "$W" && ar x "$HDEB" && tar xf data.tar.* ) || { echo "post-build: Hydrolik.deb cannot be unpacked" >&2; exit 1; }
    b=$W/usr/games/hydrolik
    if [ -f "$b" ] && od -A n -t x1 -j 18 -N 2 "$b" | grep -q 'b7 00'; then   # ELF machine 0xb7: aarch64
      install -m 0755 "$b" "$T/usr/bin/hydrolik"
      mkdir -p "$T/usr/share/pockette/licences/hydrolik"
      for n in NOTICE copyright ANSIapps-Mono-LICENSE-MIT; do
        [ -f "$W/usr/share/doc/hydrolik/$n" ] || { echo "post-build: Hydrolik.deb lacks its notice $n" >&2; exit 1; }
        install -m 0644 "$W/usr/share/doc/hydrolik/$n" "$T/usr/share/pockette/licences/hydrolik/$n"
      done
      echo "post-build: Hydrolik $(tar xOf "$W"/control.tar.* ./control 2>/dev/null | sed -n 's/^Version: //p') from Hydrolik.deb"
      [ -x "$T/usr/bin/nttplay" ] || echo "post-build: Hydrolik is in but nttplay is not (image/build.sh --ntt): it will say it cannot play"
    else echo "post-build: Hydrolik.deb has no arm64 hydrolik: the image has no Hydrolik"; fi
    rm -rf "$W"
  else echo "post-build: no PK_HYDROLIK_DIR with Hydrolik.deb: no Hydrolik (the menu says so)"; fi
fi
HDEB=${HDEB:-}
# the versions of the apps built in, so pockette-apps only takes a newer one from a card (docs/APPS.md)
rm -rf "$T/usr/share/pockette/builtin"; mkdir -p "$T/usr/share/pockette/builtin"
for app in nttfiles:${PK_NTTFILES_DIR:-}/NTTFiles.deb playfont:${PK_PLAYFONT_DIR:-}/PlayFont.deb "hydrolik:${HDEB:-}"; do
  n=${app%%:*}; f=${app#*:}
  [ -x "$T/usr/bin/$n" ] && [ -f "$f" ] || continue
  W=$(mktemp -d); ( cd "$W" && ar x "$f" && tar xf control.tar.* ) && sed -n 's/^Version:[ ]*//p' "$W/control" > "$T/usr/share/pockette/builtin/$n.version"; rm -rf "$W"
done
# LAUNCHER (ansiapps' DOS program launcher; closed source, free): only as the program its own build makes, never in this repository.
# PK_LAUNCHER_DIR (image/build.sh --launcher DIR) holds LAUNCHER.EXE and the notices it must carry (docs/DOS-LAUNCHER.md).
if [ -d "$T/usr/lib/pockette-runtimes" ]; then
  LA=$T/usr/share/pockette/dos/LAUNCHER; LD=${PK_LAUNCHER_DIR:-}
  rm -rf "$LA"
  if [ -n "$LD" ] && [ -f "$LD/LAUNCHER.EXE" ]; then
    mkdir -p "$LA"; install -m 0644 "$LD/LAUNCHER.EXE" "$LA/LAUNCHER.EXE"
    # the font's licence is MIT.TXT, or OFL.TXT in a LAUNCHER built before the font's licence file was renamed
    fl=MIT.TXT; [ -f "$LD/$fl" ] || fl=OFL.TXT
    for n in LICENCES.TXT DOS32A.TXT WATCOM.TXT $fl README.TXT; do
      [ -f "$LD/$n" ] || { echo "post-build: $LD has LAUNCHER.EXE but not its notice $n" >&2; exit 1; }
      install -m 0644 "$LD/$n" "$LA/$n"
    done
    echo "post-build: LAUNCHER installed"
  else echo "post-build: no PK_LAUNCHER_DIR with LAUNCHER.EXE: no LAUNCHER (the menu's DOS item opens a prompt)"; fi
fi
