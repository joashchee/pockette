#!/bin/sh
# image/builder.sh   prints the Docker image the root file system, kernel and loader are built in, making it first if it is missing.
# It is r3i6nos's shared Buildroot host image when an r3i6nos checkout is beside this one (R36S_IMAGE_SH names its script elsewhere, or
# empty to leave it out): one image for every R36S build, so the Debian packages are downloaded once. Without it, image/docker/ is built here.
# Only the tag goes to stdout. --tag-only prints what would be used without building (empty if it is missing and would have to be built).
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
SH=${R36S_IMAGE_SH-$HERE/../../r3i6nos/scripts/r36s-image.sh}
if [ "${1:-}" = --tag-only ]; then
  t=""; [ -n "$SH" ] && [ -f "$SH" ] && t=$(bash "$SH" --tag buildroot 2>/dev/null) || t=""
  [ -n "$t" ] && docker image inspect "$t" >/dev/null 2>&1 && { echo "$t"; exit 0; }
  docker image inspect pockette-br >/dev/null 2>&1 && echo pockette-br
  exit 0
fi
if [ -n "$SH" ] && [ -f "$SH" ]; then
  if t=$(bash "$SH" buildroot) && [ -n "$t" ]; then echo "$t"; exit 0; fi
  echo "builder: the shared image could not be built; building image/docker/ instead" >&2
fi
docker build -q -t pockette-br "$HERE/docker" >/dev/null
echo pockette-br
