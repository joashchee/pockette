# tf2-in-tree.awk: turns a decompiled R36S tree (dtc -O dts) into the test tree that makes the second card slot (TF2, mmc@ff380000) at boot
# the way Andre Renaud's Linux 7.3 tree does (github.com/AndreRenaud/linux-r36s da47402): enabled, SD only (no-mmc, no-sdio), and with no
# vqmmc-supply at all, so the boot card's signal supply is never asked to change for it. Ours stays disabled and is made after boot (patch
# 0016), since every boot-time try with a vqmmc-supply stopped the boot (docs/DATA-CARD.md). For a test card only: copy the result over the
# tree on BOOT. Prints "tf2-in-tree: done" on stderr only when it found and changed the node.
/^[ \t]*mmc@ff380000 \{/ { inn = 1; depth = 0; print; ind = $0; sub(/[^ \t].*/, "", ind); print ind "\tno-mmc;"; print ind "\tno-sdio;"; depth++; next }
inn {
  if ($0 ~ /\{[ \t]*$/) depth++
  if ($0 ~ /^[ \t]*\};/) { depth--; if (depth == 0) { inn = 0; if (changed) print "tf2-in-tree: done" > "/dev/stderr" } }
  if (depth == 1 && $0 ~ /^[ \t]*vqmmc-supply = /) next
  if (depth == 1 && $0 ~ /^[ \t]*pockette,attach-late;/) next
  if (depth == 1 && $0 ~ /^[ \t]*status = "disabled";/) { sub(/"disabled"/, "\"okay\""); changed = 1 }
}
{ print }
