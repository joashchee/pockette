#!/bin/sh
# Tests pockette-padkeys (docs/RUNTIMES.md, "Ren'Py and the pad") in the build container: it compiles with -Wall -Werror, then turns a recorded
# pad (the stock kernel's codes) into key events written to a file (--raw) and the keys are checked, in order. Says nothing about a real
# /dev/uinput or about Ren'Py on a unit: untested there.
# usage: sh tests/test_padkeys.sh   (needs Docker and the build image from image/build.sh; skips without them)
HERE=$(cd "$(dirname "$0")" && pwd); SRC="$HERE/../image/br2-external/package/pockette-padkeys/src"
BUILDER=$(sh "$(dirname "$0")/../image/builder.sh" --tag-only 2>/dev/null || true)
[ -n "$BUILDER" ] || { echo "SKIP no Docker or no build image (run image/build.sh once)"; exit 0; }
mkdir -p "$HERE/../build-out"; W=$(mktemp -d "$HERE/../build-out/test-padkeys.XXXXXX") || exit 1; chmod 777 "$W"; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
python3 - "$W" <<'PY'
import struct, sys
W = sys.argv[1]
def ev(typ, code, val): return struct.pack('<qqHHi', 0, 0, typ, code, val)
K, A = 1, 3
seq = []
for code in (305, 304, 307, 308, 310, 311, 704, 705, 544, 545, 546, 547):       # A B X Y L1 R1 Select Start, D-pad up down left right
    seq += [ev(K, code, 1), ev(K, code, 0)]
seq += [ev(K, 999, 1), ev(K, 999, 0), ev(K, 305, 2)]                             # an unknown code, and a repeat (ignored)
seq += [ev(A, 0, 1000), ev(A, 0, 600), ev(A, 0, 100), ev(A, 0, -1200), ev(A, 0, 0)]   # stick X: right on, still held at 600, off, left on, off
seq += [ev(A, 1, -1500), ev(A, 1, 0), ev(A, 4, 1800)]                            # stick Y up on and off; an axis it ignores
seq += [ev(K, 304, 1), ev(K, 705, 1), ev(K, 304, 0), ev(K, 705, 0)]              # B and Start both Escape: one press, one release
seq += [ev(K, 311, 1)]                                                           # R1 held when the pad goes away: released
open(W + '/pad.ev', 'wb').write(b''.join(seq))
PY
docker run --rm -v "$SRC":/src:ro -v "$W":/w "$BUILDER" sh -c '
  set -e
  cc -O2 -std=gnu11 -Wall -Wextra -Werror -o /w/pockette-padkeys /src/padkeys.c
  /w/pockette-padkeys --pad /w/pad.ev --raw /w/out.ev 2> /w/err.txt
' > "$W/docker.log" 2>&1 && ok "compiles with -Wall -Wextra -Werror and runs" || { bad "compile or run: $(tail -5 "$W/docker.log")"; echo "1 or more failed"; exit 1; }
python3 - "$W" <<'PY' && ok "keys: A Enter, B Esc, X H, Y Tab, L1 PgUp, R1 Ctrl, Select PgDn, Start Esc, D-pad and stick arrows; held keys released at the end" || bad "keys (see above)"
import struct, sys
W = sys.argv[1]
d = open(W + '/out.ev', 'rb').read()
got = [struct.unpack('<qqHHi', d[i:i+24]) for i in range(0, len(d), 24)]
keys = [(c, v) for (_, _, t, c, v) in got if t == 1]
KEY = dict(ENTER=28, ESC=1, H=35, TAB=15, PAGEUP=104, LEFTCTRL=29, PAGEDOWN=109, UP=103, DOWN=108, LEFT=105, RIGHT=106)
want = []
for k in ('ENTER', 'ESC', 'H', 'TAB', 'PAGEUP', 'LEFTCTRL', 'PAGEDOWN', 'ESC', 'UP', 'DOWN', 'LEFT', 'RIGHT'):
    want += [(KEY[k], 1), (KEY[k], 0)]
want += [(KEY['RIGHT'], 1), (KEY['RIGHT'], 0), (KEY['LEFT'], 1), (KEY['LEFT'], 0), (KEY['UP'], 1), (KEY['UP'], 0)]
want += [(KEY['ESC'], 1), (KEY['ESC'], 0)]
want += [(KEY['LEFTCTRL'], 1), (KEY['LEFTCTRL'], 0)]
if keys != want:
    print('got ', keys); print('want', want); sys.exit(1)
syn = [1 for (_, _, t, c, v) in got if t == 0]
if len(syn) != len(keys): print('a SYN_REPORT after each key: %d vs %d' % (len(syn), len(keys))); sys.exit(1)
PY
grep -q "as a keyboard" "$W/err.txt" && ok "says which pad it reads" || bad "no start line"
[ $fail = 0 ] && echo "ALL PASSED" || { echo "1 or more failed"; exit 1; }
