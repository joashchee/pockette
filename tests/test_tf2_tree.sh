#!/bin/sh
# Tests image/br2-external/board/r36s/tf2-in-tree.awk on a small decompiled tree: the second slot enabled, SD only, without vqmmc-supply or the
# late-make mark; nothing else touched; a tree without the node is reported as not changed. Says nothing about whether such a tree boots.
HERE=$(cd "$(dirname "$0")" && pwd); A=$HERE/../image/br2-external/board/r36s/tf2-in-tree.awk
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-tf2.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
cat > "$W/a.dts" <<'D'
/ {
	mmc@ff370000 {
		vqmmc-supply = <0x3e>;
		status = "okay";
	};

	mmc@ff380000 {
		bus-width = <0x04>;
		cd-gpios = <0x41 0x0e 0x01>;
		status = "disabled";
		vmmc-supply = <0x40>;
		vqmmc-supply = <0x3f>;
		pockette,attach-late;
	};
};
D
awk -f "$A" "$W/a.dts" > "$W/b.dts" 2> "$W/log"
chk "the awk says it changed the node" "grep -q 'tf2-in-tree: done' $W/log"
chk "TF2 enabled, SD only" "sed -n '/mmc@ff380000/,/};/p' $W/b.dts | grep -q 'status = \"okay\"' && sed -n '/mmc@ff380000/,/};/p' $W/b.dts | grep -q 'no-mmc;' && sed -n '/mmc@ff380000/,/};/p' $W/b.dts | grep -q 'no-sdio;'"
chk "TF2 has no vqmmc-supply and no late-make mark" "! sed -n '/mmc@ff380000/,/};/p' $W/b.dts | grep -q 'vqmmc-supply\|attach-late'"
chk "TF1 untouched (keeps its vqmmc-supply)" "sed -n '/mmc@ff370000/,/};/p' $W/b.dts | grep -q 'vqmmc-supply = <0x3e>'"
chk "the card-detect, bus width and card supply stay" "grep -q 'cd-gpios' $W/b.dts && grep -q 'bus-width' $W/b.dts && grep -q 'vmmc-supply = <0x40>' $W/b.dts"
sed '/mmc@ff380000/,/};/d' "$W/a.dts" | awk -f "$A" > /dev/null 2> "$W/log2"
chk "a tree without the node: not reported as done" "! grep -q done $W/log2"
[ $fail = 0 ] && echo "all passed" || echo "SOME FAILED"
exit $fail
