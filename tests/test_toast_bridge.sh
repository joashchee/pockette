#!/bin/sh
# Pockette's toast events reach apps built on r3i6nos's theme (NTTFiles, PlayFont, LÖVE apps with its toast): the boot script points
# /run/r3i6nos-hotplug at /run/pockette, and r3i6nos's own toast reader (the copy in pockette-theme) reads lines that Pockette's
# writer (pk_append_event) made: the lines already there are history, a new info line shows, a new error stays until a key.
# Needs luajit (skips without it). The C reader in the apps parses the same way (a number, a tab, info or error, a tab, the text).
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$HERE/..
B=$REPO/image/br2-external/board/r36s; THEME=$REPO/image/br2-external/package/pockette-theme/theme
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }

grep -qx 'ln -sfn /run/pockette /run/r3i6nos-hotplug' "$B/overlay/etc/init.d/S12hotplug" \
  && ok "S12hotplug links /run/r3i6nos-hotplug to /run/pockette" || bad "S12hotplug does not link /run/r3i6nos-hotplug"

command -v luajit >/dev/null 2>&1 || { echo "skip luajit not found: the reader is not tried"; exit $fail; }
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-toast.XXXXXX") && [ -d "$W" ] || { echo "FAIL no temp folder"; exit 1; }; trap 'rm -rf "$W"' EXIT
mkdir -p "$W/run/pockette" "$W/proc"
ln -s pockette "$W/run/r3i6nos-hotplug"
# ev.sh SECONDS LEVEL TEXT: one event through Pockette's own writer, at that uptime
{
  echo 'echo "$1 0.00" > "$PK_ROOT/proc/uptime"'
  echo '. "$PK_LIB/common.sh"; pk_append_event "$2" "$3"'
} > "$W/ev.sh"
export PK_ROOT="$W" PK_LIB="$B/overlay/usr/lib/pockette"
sh "$W/ev.sh" 1200.50 info "Headphones connected"   # from before the app opened

cat > "$W/t.lua" <<'LUA'
package.path = arg[1] .. "/?.lua;" .. package.path
local toast = require("r3i6nos_toast")
local t = toast.new(arg[2])
local function ev(s, level, text) os.execute("sh " .. arg[3] .. " " .. s .. " " .. level .. " '" .. text .. "'") end
toast.poll(t, 100)
if t.showing then print("history shown: " .. t.text) os.exit(1) end
ev("1201.00", "info", "Data card in")
toast.poll(t, 101)
if not (t.showing and not t.error and t.text == "Data card in") then print("info not shown: " .. tostring(t.text)) os.exit(1) end
toast.poll(t, 101 + toast.SECONDS + 0.5)
if t.showing then print("info still shown after " .. toast.SECONDS .. " s") os.exit(1) end
ev("1202.00", "error", "Data card taken out while open")
toast.poll(t, 200)
if not (t.showing and t.error) then print("error not shown") os.exit(1) end
toast.poll(t, 300)
if not t.showing then print("error did not stay") os.exit(1) end
if not toast.key(t) or t.showing then print("a key did not clear the error") os.exit(1) end
print("fine")
LUA
r=$(cd "$W" && luajit t.lua "$THEME" "$W/run/r3i6nos-hotplug" "$W/ev.sh" 2>&1)
[ "$r" = fine ] && ok "r3i6nos's toast reader: Pockette's history skipped, info for 3 s, an error until a key" || bad "toast reader: $r"
exit $fail
