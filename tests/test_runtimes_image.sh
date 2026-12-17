#!/bin/sh
# Checks the runtimes in the built graphics image (tests/runtimes/in-image.sh in the build container, on a copy of the image's own files,
# build-out/rootfs-dos.ext4, with the runtime packages of build-out/runtimes unpacked where the unit installs them).
# usage: sh tests/test_runtimes_image.sh     (after image/build.sh --config dos; needs Docker)
HERE=$(cd "$(dirname "$0")" && pwd)
BUILDER=$(sh "$HERE/../image/builder.sh" --tag-only 2>/dev/null || true)
[ -n "$BUILDER" ] || { echo "SKIP no Docker or no build image (run image/build.sh once)"; exit 0; }
out=$(docker run --rm --user root --privileged -v "$HERE/runtimes":/e:ro -v "$HERE/../build-out/runtimes":/debs:ro -v "$HERE/../build-out/rootfs-dos.ext4":/rootfs.ext4:ro "$BUILDER" \
  sh -c 'mkdir /m && mount -o loop,ro /rootfs.ext4 /m && cp -a /m /t && umount /m && sh /e/in-image.sh' 2>&1)
echo "$out"
echo "$out" | grep -q '^IMG .* FAIL' && { echo "SOME FAILED"; exit 1; }
echo "$out" | grep -q '^IMG theme PASS' || { echo "SOME FAILED (no result)"; exit 1; }
echo "ALL PASSED"
