#!/bin/bash
# Runs INSIDE a Debian 12 container (tests/test_alsa_default.sh starts it; /a is tests/alsa, /conf/asound.conf the image's, both read only).
# Builds the image's alsa-lib (1.2.15.3, pinned by hash), the stand-in card (rkhw.c) and an SDL2 opener, then opens the image's default device
# in each output mode (stereo, mono, no mode file) with aplay (mono and stereo, three rates) and SDL2. Prints "ALSA <case> PASS|FAIL ...".
# A control first: the old stereo chain (a plug in a plug in a plug), which aborted every runtime on the unit, must abort here too.
set -u
V=1.2.15.3 SUM=7b079d614d582cade7ab8db2364e65271d0877a37df8757ac4ac0c8970be861e
apt-get update -qq >/dev/null 2>&1
apt-get install -y -qq --no-install-recommends ca-certificates curl bzip2 build-essential pkg-config libsdl2-dev alsa-utils >/dev/null 2>&1 \
  || { echo "ALSA setup FAIL apt"; exit 1; }
T=alsa-lib-$V.tar.bz2
[ -f "/cache/$T" ] || curl -fsSL -o "/cache/$T" "https://www.alsa-project.org/files/pub/lib/$T" || { echo "ALSA fetch FAIL $T"; exit 1; }
echo "$SUM  /cache/$T" | sha256sum -c - >/dev/null || { echo "ALSA hash FAIL $T"; exit 1; }
mkdir -p /w && cd /w && tar xjf "/cache/$T" && cd "alsa-lib-$V" || exit 1
P=/opt/alsa
{ ./configure --prefix=$P --disable-python --with-plugindir=$P/lib/alsa-lib && make -j"$(nproc)" && make install; } >/w/build.log 2>&1 \
  || { echo "ALSA build FAIL"; tail -n 20 /w/build.log; exit 1; }
mkdir -p $P/lib/alsa-lib
gcc -DPIC -shared -fPIC -o $P/lib/alsa-lib/libasound_module_pcm_rkhw.so /a/rkhw.c -I$P/include -L$P/lib -lasound || { echo "ALSA rkhw FAIL"; exit 1; }
gcc -o /w/sdl-open /a/sdl-open.c $(sdl2-config --cflags --libs) || { echo "ALSA sdl-open FAIL"; exit 1; }
export LD_LIBRARY_PATH=$P/lib ALSA_CONFIG_PATH=$P/share/alsa/alsa.conf
head -c 88200 /dev/urandom > /w/noise.raw
stand_in() {   # the image's file with the card replaced by the stand-in: hw:0 and plughw:0 (the sound check's) both name it
  { echo 'pcm.rkhw0 { type rkhw }'; echo 'pcm.rkplug { type plug slave.pcm "rkhw0" }'; sed 's/"plughw:0"/"rkplug"/g; s/"hw:0"/"rkhw0"/g' "$1"; } > /etc/asound.conf
}
mode() { mkdir -p /run/pockette; if [ "$1" = none ]; then rm -f /run/pockette/asound-out.conf; else echo "pcm.!pockette_out \"pockette_$1\"" > /run/pockette/asound-out.conf; fi; }
aplay_case() {   # aplay_case LABEL CHANNELS RATE
  out=$(timeout -s KILL 10 aplay -D default -c "$2" -r "$3" -f S16_LE -t raw /w/noise.raw 2>&1); rc=$?
  if [ $rc = 0 ] && echo "$out" | grep -q '^rkhw: hw_params'; then echo "ALSA $1 aplay ${2}ch ${3}Hz PASS $(echo "$out" | grep '^rkhw:' | cut -d' ' -f3-)"
  else echo "ALSA $1 aplay ${2}ch ${3}Hz FAIL exit $rc: $(echo "$out" | grep -v '^Playing' | head -n 2 | tr '\n' ' ')"; fi
}
sdl_case() {
  out=$(SDL_AUDIODRIVER=alsa timeout -s KILL 10 /w/sdl-open 2>&1); rc=$?
  if [ $rc = 0 ] && echo "$out" | grep -q '^SDL opened'; then echo "ALSA $1 sdl PASS $(echo "$out" | grep '^SDL opened')"
  else echo "ALSA $1 sdl FAIL exit $rc: $(echo "$out" | head -n 2 | tr '\n' ' ')"; fi
}
# the control: the stereo chain before the fix
cat > /w/old.conf <<'OLD'
pcm.pockette_stereo { type plug slave.pcm "plughw:0" }
pcm.!default { type plug slave { pcm "pockette_stereo" channels 2 } }
OLD
stand_in /w/old.conf; mode none
out=$(timeout -s KILL 10 aplay -D default -c 2 -r 44100 -f S16_LE -t raw /w/noise.raw 2>&1)
if echo "$out" | grep -q 'snd_interval_empty'; then echo "ALSA control PASS the old stereo chain aborts, as on the unit"
else echo "ALSA control FAIL the old stereo chain did not abort: the stand-in no longer shows the unit's failure"; fi
stand_in /conf/asound.conf
for m in stereo mono none; do
  mode "$m"
  for cr in "1 44100" "2 44100" "2 48000" "2 22050"; do set -- $cr; aplay_case "$m" "$1" "$2"; done
  sdl_case "$m"
done
