#!/bin/sh
# Tests pockette-bench (docs/BENCHMARK.md) with stand-in reports and checks. Says nothing about a real R36S. usage: sh tests/test_bench.sh [shell]
SH=${1:-sh}
HERE=$(cd "$(dirname "$0")" && pwd); OV="$HERE/../image/br2-external/board/r36s/overlay"
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-bench.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
B=$W/bin; R=$W/root; mkdir -p "$B" "$R/run" "$R/etc" "$R/proc" "$W/out"; echo "100.00 50.00" > "$R/proc/uptime"
cat > "$B/pockette-spike-report" <<'M'
#!/bin/sh
printf '== boot ==\nINFO menu: 3 s\n== cpu ==\nINFO long list\n== budget ==\nPASS idle: 1.2 W\n== storage ==\nINFO read 60 MB/s\nend\n' > "$2/spike-report-1.txt"
M
printf '#!/bin/sh\nprintf "ddr clock: 528 MHz\\nmemtester: PASS\\nother\\n" > "%s/mem.txt"; echo "%s/mem.txt"\n' "$W" "$W" > "$B/pockette-mem-check"
printf '#!/bin/sh\nprintf "x\\n== summary\\nLOVE PASS fps 60\\nend\\n" > "%s/rt.txt"; echo "%s/rt.txt"\n' "$W" "$W" > "$B/pockette-runtime-check"
chmod +x "$B"/*
run() { PATH="$B:$PATH" PK_ROOT="$R" PK_LIB="$OV/usr/lib/pockette" $SH "$OV/usr/bin/pockette-bench" --out "$W/out"; }
f=$(run); rc=$?
[ $rc = 0 ] && [ "$f" = "$W/out/bench-1.txt" ] && ok "bench-1.txt, exit 0" || bad "run ($rc): $f"
grep -q 'PASS idle: 1.2 W' "$f" && grep -q 'INFO read 60' "$f" && ! grep -q 'long list' "$f" && ok "the report's figures, not all of it" || bad "full report part: $(cat "$f")"
grep -q 'ddr clock: 528' "$f" && grep -q 'LOVE PASS fps 60' "$f" && [ "$(tail -n 1 "$f")" = end ] && ok "memory and runtimes, whole" || bad "checks: $(cat "$f")"
printf '#!/bin/sh\nexit 3\n' > "$B/pockette-mem-check"; rm "$B/pockette-runtime-check"
f=$(run); rc=$?
[ $rc = 1 ] && grep -q 'FAIL pockette-mem-check ended with 3' "$f" && grep -q 'SKIP not in this image' "$f" && ok "a failed part is a FAIL, a missing one a SKIP" || bad "fail/skip ($rc): $(cat "$f")"
exit $fail
