#!/bin/sh
# Tests S30firstrun (when the full report runs at boot) with a stand-in pockette-spike-report. Says nothing about a real R36S.
# usage: sh tests/test_boot_report.sh   (SH=dash for dash)
HERE=$(cd "$(dirname "$0")" && pwd); OV=$HERE/../image/br2-external/board/r36s/overlay; SH=${SH:-sh}
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-boot.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; chk() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
R=$W/root; B=$W/bin; mkdir -p "$R/run/pockette" "$R/boot" "$B"
echo u-test > "$R/run/pockette/unit-id"
cat > "$B/pockette-spike-report" <<EOT
#!/bin/sh
[ "\$1" = --version ] && { cat "$W/version"; exit 0; }
echo run >> "$W/runs"; [ -e "$W/crash" ] && exit 1
n=\$(wc -l < "$W/runs" | tr -d ' '); echo "step 1 of 2: boot" > "\$2/progress.txt"; sleep 1
echo "tool: pockette-spike-report \$(cat "$W/version")" > "\$2/report-boot\$n.txt"
EOT
printf '#!/bin/sh\necho "$1" >> "%s/cues"\n' "$W" > "$B/pockette-cue"; chmod +x "$B"/*
export PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette PK_TTY=$W/tty PK_FIRST_FOREGROUND=1 PK_ERROR_HOLD=0 PATH="$B:$PATH"
D=$R/boot/pockette-units/u-test
boot() { rm -f "$R/run/pockette-report-"*; : > "$W/runs.before"; [ -e "$W/runs" ] && cp "$W/runs" "$W/runs.before"; $SH "$OV/etc/init.d/S30firstrun" start; }
ran() { [ "$(cat "$W/runs" 2>/dev/null | wc -l)" -gt "$(wc -l < "$W/runs.before")" ]; }
echo 0.2.0 > "$W/version"
boot; chk "a unit's first boot runs the report with no flag file" 'ran && [ -e "$R/run/pockette-report-done" ]'
chk "with the step on the screen, the ping and the done cue" 'grep -q "step 1 of 2: boot" "$W/tty" && grep -q working "$W/cues" && grep -q done "$W/cues"'
boot; chk "the next boot does not, and leaves nothing for the menu to wait on" '! ran && [ ! -e "$R/run/pockette-report-running" ]'
echo 0.3.0 > "$W/version"; boot; chk "a newer report runs once more" 'ran'
: > "$R/boot/report-on-boot"; boot; chk "report-on-boot runs it every time" 'ran'; rm "$R/boot/report-on-boot"
echo 0.4.0 > "$W/version"; : > "$W/crash"
boot; chk "a failed report says so" 'ran && grep -q "REPORT FAILED" "$W/tty" && grep -q error "$W/cues"'
boot; chk "and is tried once more" 'ran'
boot; chk "then left alone" '! ran'
exit $fail
