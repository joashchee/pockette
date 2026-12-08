#!/bin/sh
# AGS's two games on a real AGS 3.6.3.17 engine in Docker (docs/RUNTIMES.md): the same source and patch as the image's engine, built for
# Debian 12 arm64 in tools/runtimes/ags-bench/Dockerfile, under a virtual X display with Mesa's software GL.
# - Pockette_Bench for AGS: what build.sh makes from project/ is the committed game; it runs by itself on the software renderer and on
#   OpenGL ES (1 s phases) and writes a whole "pockette runtime bench 1" file in its save folder.
# - AGS's auto-test game (the image's pinned ags3-auto-test.zip): runs to the end on both renderers; its pass count is printed.
# Figures here are a desktop's software renderer, not the R36S. The logs go to build-out/ags-games/.
# usage: sh tests/test_ags_games.sh      (needs Docker; builds the tools image the first time, about 10 minutes)
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
IMG=${AGS_TOOLS_IMAGE:-pockette-ags-tools:1}
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-ags.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
rm -rf "$REPO/build-out/ags-games/built"; AGS_TOOLS_IMAGE=$IMG sh "$REPO/tools/runtimes/ags-bench/build.sh" "$REPO/build-out/ags-games/built" > "$W/build.log" 2>&1 || { cat "$W/build.log"; bad "build.sh builds the game"; exit 1; }
if cmp -s "$REPO/build-out/ags-games/built/Pockette_Bench.ags" "$REPO/tools/runtimes/games/AGS/Pockette_Bench/Pockette_Bench.ags"; then ok "Pockette_Bench.ags is what build.sh makes from project/"
else bad "Pockette_Bench.ags is what build.sh makes from project/ (run tools/runtimes/ags-bench/build.sh)"; fi
mkdir -p "$REPO/build-out/ags-games"
ZIP=https://github.com/adventuregamestudio/ags-test-games/releases/download/v0.5.15/ags3-auto-test.zip
ZSHA=$(sed -n 's/^sha256  \([0-9a-f]*\)  ags3-auto-test.zip$/\1/p' "$REPO/image/br2-external/package/ags-pockette/ags-pockette.hash")
out=$(docker run --rm --platform linux/arm64 -v "$REPO/tools/runtimes/games/AGS/Pockette_Bench":/g:ro -v pockette-rt-cache:/cache \
  -v "$REPO/build-out/ags-games":/out -e ZIP="$ZIP" -e ZSHA="$ZSHA" "$IMG" sh -c '
  export SDL_AUDIODRIVER=dummy
  run() {   # run NAME DRIVER GAME-FOLDER: a fresh home each, as pockette-run-game gives one
    rm -rf /h && mkdir -p /h/.local/share && cp -R "$3" /h/game   # pockette-run-game makes the save folder'"'"'s parent too
    printf "seconds=1\nos=%s\nmodel=docker\nstarted=%s\n" "$(head -n 1 /proc/version)" "$(date +%s.%N)" > /tmp/pockette-bench.cfg   # as it writes them
    ( cd /h/game && HOME=/h XDG_DATA_HOME=/h/.local/share timeout 300 xvfb-run -a -s "-screen 0 640x480x24" ags --gfxdriver "$2" --windowed . ) > "/out/$1.out" 2>&1
  }
  for d in software ogl; do
    run bench-$d $d /g; f=$(find /h -name pockette-bench.txt | head -n 1); [ -n "$f" ] && tr -d "\r" < "$f" > /h/bench.txt && f=/h/bench.txt
    if [ -n "$f" ] && head -n 1 "$f" | grep -q "^# pockette runtime bench 1" && [ "$(grep -c "^phase objects=" "$f")" -eq 4 ] && grep -q "^ended: done" "$f" && [ "$(tail -n 1 "$f")" = end ]; then
      cp "$f" "/out/bench-$d.txt"; echo "GAME bench-$d PASS $(grep "^renderer:" "$f") | $(grep "^first_frame_s:" "$f") | $(grep "^phase objects=3000 " "$f" | cut -d" " -f2-5)"
    else echo "GAME bench-$d FAIL"; [ -n "$f" ] && sed "s/^/  log: /" "$f"; tail -n 15 "/out/bench-$d.out" | sed "s/^/  out: /"; fi
  done
  [ -f /cache/ags3-auto-test.zip ] || curl -fsSL -o /cache/ags3-auto-test.zip "$ZIP" || { echo "GAME autotest FAIL fetch"; exit 0; }
  echo "$ZSHA  /cache/ags3-auto-test.zip" | sha256sum -c - >/dev/null || { echo "GAME autotest FAIL hash"; exit 0; }
  rm -rf /at && mkdir /at && (cd /at && cmake -E tar xf /cache/ags3-auto-test.zip)    # the game and its acsetup.cfg, as the image has them
  for d in software ogl; do
    run autotest-$d $d /at; t=$(find /h -name agstest.tap | head -n 1)
    plan=$(sed -n "s/^1\.\.\([0-9][0-9]*\).*/\1/p" "$t" 2>/dev/null | tail -n 1); okn=$(grep -c "^ok " "$t" 2>/dev/null); nok=$(grep -c "^not ok " "$t" 2>/dev/null)
    [ -n "$t" ] && cp "$t" "/out/agstest-$d.tap"
    if [ -n "$plan" ] && [ $((okn + nok)) -eq "$plan" ]; then echo "GAME autotest-$d PASS ran to the end: $okn of $plan passed"; grep "^not ok " "$t" | sed "s/^/  /"
    else echo "GAME autotest-$d FAIL stopped after $((okn + nok)) of ${plan:-?}"; tail -n 15 "/out/autotest-$d.out" | sed "s/^/  out: /"; fi
  done' 2>&1)
echo "$out"
echo "$out" | grep -q '^GAME .* FAIL' && fail=1
echo "$out" | grep -q '^GAME bench-software PASS' || fail=1
[ $fail = 0 ] && echo "ALL PASSED" || echo "SOME FAILED"; exit $fail
