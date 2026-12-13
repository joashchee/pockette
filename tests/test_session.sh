#!/bin/sh
# pockette-session with a fake LOVE and a fake pockette-menu: a choice is run and the menu returns; a menu that fails or hangs gives way to
# the text menu. Not a unit.
set -u
HERE=$(cd "$(dirname "$0")" && pwd); OV=$HERE/../image/br2-external/board/r36s/overlay
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-session.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
B=$W/bin; R=$W/root; mkdir -p "$B" "$R/boot/pockette" "$R/run/pockette" "$W/app"; : > "$W/app/main.lua"
printf '#!/bin/sh\ncase "${1:-}" in --prepare) echo prepare ;; --item) echo "item $2${PK_VIEW:+ view}${PK_CONFIRMED:+ confirmed}" ;; *) echo text ;; esac >> "%s/calls"\n' "$W" > "$B/pockette-menu"
printf '#!/bin/sh\necho 70\n' > "$B/pockette-sound"
cat > "$B/love" <<EOT
#!/bin/sh
n=\$(cat "$W/n" 2>/dev/null || echo 0); n=\$((n+1)); echo \$n > "$W/n"
case "\$(cat "$W/mode")" in
  choose) : > "$R/run/pockette/menu-up"; [ \$n = 1 ] && cat "$W/choice" > "$R/run/pockette/next"; exit 0 ;;
  crash) exit 1 ;;
  hang) exec sleep 30 ;;
esac
EOT
chmod +x "$B"/*
run() { echo "$1" > "$W/mode"; rm -f "$W/calls" "$W/n"; PATH="$B:$PATH" PK_ROOT=$R PK_LIB=$OV/usr/lib/pockette POCKETTE_LOVE115=$B/love POCKETTE_MENU_APP=$W/app PK_MENU_WAIT=2 sh "$OV/usr/bin/pockette-session" >/dev/null 2>&1; tr '\n' ';' < "$W/calls"; }
echo "Device report" > "$W/choice"
bad=0; check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: '$2', expected '$3'"; bad=1; fi; }
check "a choice runs, the menu returns, two ends with none: the text menu" "$(run choose)" "prepare;item Device report;text;"
check "a menu that fails at once: the text menu" "$(run crash)" "prepare;text;"
check "a menu that hangs with no screen is stopped: the text menu" "$(run hang)" "prepare;text;"
echo "view:Battery status" > "$W/choice"
check "a view runs with its text kept for the menu" "$(run choose)" "prepare;item Battery status view;text;"
echo "yes:Power off" > "$W/choice"
check "a choice the menu asked about runs confirmed" "$(run choose)" "prepare;item Power off confirmed;text;"
: > "$R/boot/pockette/console-menu"
check "pockette/console-menu on BOOT: the text menu" "$(run choose)" "text;"
exit $bad
