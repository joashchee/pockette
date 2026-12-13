#!/bin/sh
# Every boot script of the overlay is one post-build.sh keeps: it deletes the others from the image (S08persist was lost that way, 2026-12-13).
HERE=$(cd "$(dirname "$0")" && pwd); B=$HERE/../image/br2-external/board/r36s
keep=$(grep -E '^ +case \$\(basename "\$f"\) in ' "$B/post-build.sh")
fail=0
for f in "$B"/overlay/etc/init.d/S*; do
  n=${f##*/}
  case $keep in *" in $n|"*|*"|$n|"*|*"|$n)"*) echo "ok   $n" ;; *) echo "FAIL $n is not kept by post-build.sh"; fail=1 ;; esac
done
exit $fail
