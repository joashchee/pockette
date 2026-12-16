#!/bin/sh
# image/builder.sh   prints the Docker image the root file system, kernel and loader are built in, making it first if it is missing.
# It is the shared R36S Buildroot host image, defined here (tools/build-image/, docs/BUILD-IMAGE.md). R36S_IMAGE_SH names another script.
# Only the tag goes to stdout. --tag-only prints the tag only when the image is already there (else nothing).
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
SH=${R36S_IMAGE_SH:-$HERE/../tools/r36s-image.sh}
if [ "${1:-}" = --tag-only ]; then
  t=$(bash "$SH" --tag buildroot)
  docker image inspect "$t" >/dev/null 2>&1 && echo "$t"
  exit 0
fi
bash "$SH" buildroot
