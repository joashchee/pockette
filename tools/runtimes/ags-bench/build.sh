#!/bin/sh
# Builds Pockette_Bench for AGS (docs/RUNTIMES.md, "The benchmark games") from project/ into tools/runtimes/games/AGS/Pockette_Bench/, in Docker,
# without Windows or AGS's Editor: AGS 3.6.3.17's command-line tools and agsbuild from AGS's master, all pinned (Dockerfile here).
# The room (a plain 640x480 background) and the sprite file (one 1x1 sprite) are made here, not committed: only text and fonts are sources.
# usage: sh tools/runtimes/ags-bench/build.sh [OUT_DIR]     (default: the committed game; tests/test_runtimes.sh builds into a temp dir and compares)
#        AGS_TOOLS_IMAGE overrides the image tag. Needs Docker; the first run builds the image (about 10 minutes on Apple silicon).
set -eu
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/../../.." && pwd)
OUT=${1:-$REPO/tools/runtimes/games/AGS/Pockette_Bench}
IMG=${AGS_TOOLS_IMAGE:-pockette-ags-tools:1}
if ! docker image inspect "$IMG" >/dev/null 2>&1; then
  ctx=$(mktemp -d "${TMPDIR:-/tmp}/ags-tools.XXXXXX")
  cp "$HERE/Dockerfile" "$ctx/" && cp "$REPO/image/br2-external/package/ags-pockette/0001-opengl-es2-on-linux.patch" "$ctx/"
  docker build --platform linux/arm64 -t "$IMG" "$ctx"; rm -rf "$ctx"
fi
mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)   # Docker mounts absolute paths (and, with Colima, only under your home folder)
docker run --rm --platform linux/arm64 -v "$HERE/project":/p:ro -v "$OUT":/out "$IMG" sh -euc '
  rm -rf /w && mkdir -p /w/proj /w/out /w/spr /w/tmp && cp -R /p/. /w/proj/ && cd /w
  # BMPs of W x H in one colour: 24-bit (perl is in every Debian), and 8-bit with an all-black palette for the room masks
  bmp() { perl -e '"'"'my ($w,$h,$r,$g,$b,$f)=@ARGV; my $row=(3*$w+3)&~3;
    open(my $o,">",$f) or die; binmode $o; print $o "BM", pack("VvvV",54+$row*$h,0,0,54), pack("VVVvvVVVVVV",40,$w,$h,1,24,0,$row*$h,2835,2835,0,0);
    my $line=(pack("CCC",$b,$g,$r) x $w) . ("\0" x ($row-3*$w)); print $o $line for 1..$h; close $o;'"'"' "$@"; }
  bmp8() { perl -e '"'"'my ($w,$h,$f)=@ARGV; my $row=($w+3)&~3; my $off=54+1024;
    open(my $o,">",$f) or die; binmode $o; print $o "BM", pack("VvvV",$off+$row*$h,0,0,$off), pack("VVVvvVVVVVV",40,$w,$h,1,8,0,$row*$h,2835,2835,256,0);
    print $o "\0" x (1024 + $row*$h); close $o;'"'"' "$@"; }
  # the sprite file carries an ID made from the clock: a fixed clock (2026-12-08) makes the build the same every time
  printf "#include <time.h>\ntime_t time(time_t *t) { if (t) *t = 1765152000; return 1765152000; }\n" > /w/fixtime.c
  gcc -shared -fPIC -o /w/fixtime.so /w/fixtime.c
  bmp 1 1 255 255 255 /w/spr/spr000000.bmp
  LD_PRELOAD=/w/fixtime.so spritepak -c /w/proj/acsprset.spr /w/spr -n /w/proj/sprindex.dat -p "spr%6N%.bmp" >/dev/null
  # the room: AGS'"'"'s minimal room, then every image in it ours (a new room'"'"'s images are not cleared), 640x480
  bmp 640 480 15 18 41 /w/back0.bmp; bmp8 640 480 /w/mask.bmp
  crmpak -c /w/proj/room1.crm >/dev/null
  crmpak -i /w/proj/room1.crm back0 /w/back0.bmp --ibpp 32 >/dev/null
  crmpak -i /w/proj/room1.crm mask-hotspot /w/mask.bmp mask-region /w/mask.bmp mask-walkarea /w/mask.bmp mask-walkbehind /w/mask.bmp > /w/crm.log
  if grep -q Error /w/crm.log; then cat /w/crm.log; exit 1; fi
  LD_PRELOAD=/w/fixtime.so agsbuild /w/proj/Game.agf /w/out -s /ags/bin --api-ash /ags/agsdefns.sh -t /w/tmp -c > /w/build.log 2>&1 || { cat /w/build.log; exit 1; }
  cp /w/out/Pockette_Bench.ags /out/Pockette_Bench.ags
'
cp "$HERE/LICENSE" "$OUT/LICENSE"
echo "built $OUT/Pockette_Bench.ags"
