#!/bin/sh
# split-runtimes.sh against a made-up root: the five runtimes leave, LOVE and DOS stay; an installed package's game is listed. usage: sh tests/test_split_runtimes.sh
HERE=$(cd "$(dirname "$0")" && pwd); O=$HERE/../image/br2-external/board/r36s
W=$(mktemp -d "${TMPDIR:-/tmp}/pk-split.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
T=$W/t; G=$T/usr/share/pockette/games
mkdir -p "$T/usr/bin" "$T/usr/lib/love-11.5" "$T/usr/lib/pockette-runtimes/renpy" "$T/usr/lib/pockette-runtimes/ags" "$G/Godot" "$G/Love 11.5" "$G/DOS"
: > "$T/usr/bin/solarus-run"; : > "$T/usr/lib/libsolarus.so.1"; : > "$T/usr/bin/mididos"
sh "$O/split-runtimes.sh" "$T" || bad "strip"
[ ! -e "$T/usr/bin/solarus-run" ] && [ ! -e "$T/usr/lib/libsolarus.so.1" ] && [ ! -e "$T/usr/lib/pockette-runtimes/renpy" ] && [ ! -e "$T/usr/lib/pockette-runtimes/ags" ] && [ ! -e "$G/Godot" ] && ok "the five runtimes and their games leave" || bad "left behind"
[ -d "$T/usr/lib/love-11.5" ] && [ -d "$G/Love 11.5" ] && [ -d "$G/DOS" ] && [ -e "$T/usr/bin/mididos" ] && ok "LOVE and DOS stay" || bad "took too much"
P=$W/root/data/apps/runtime-pyxel/usr/share/pockette/games/Pyxel/Demo; mkdir -p "$P"; : > "$P/main.py"
L=$(PK_ROOT=$W/root PK_LIB=$O/overlay/usr/lib/pockette sh -c '. "$PK_LIB/common.sh"; . "$PK_LIB/games.sh"; TAB=$(printf "\t"); pk_games_list')
case $L in *Demo*"$P"*B*) ok "a package's game is listed as built in" ;; *) bad "not listed: $L" ;; esac
exit $fail
