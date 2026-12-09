#!/bin/bash
# Makes a small test corpus for Commander on the unit: one file of each kind its viewer and players handle (pictures, ANSI art, MIDI, a
# tracker module, sound, video, archives, text). Every file is drawn or composed here, so the corpus can be shared; nothing is copied.
# usage: tools/make-commander-corpus.sh OUTDIR     (then copy OUTDIR to the games card as pockette/testcorpus)
# needs: ffmpeg (with libx264, libmp3lame, libopus), bsdtar, python3
set -euo pipefail
OUT=${1:?usage: make-commander-corpus.sh OUTDIR}
for t in ffmpeg bsdtar python3; do command -v "$t" >/dev/null || { echo "needs $t"; exit 1; }; done
mkdir -p "$OUT"/{pictures,music,sound,video,archives,text}
cd "$OUT"
ff() { ffmpeg -hide_banner -loglevel error -y "$@"; }

# pictures: ffmpeg's own test patterns, 320x240
ff -f lavfi -i testsrc2=size=320x240 -frames:v 1 pictures/testsrc.png
ff -f lavfi -i smptebars=size=320x240 -frames:v 1 pictures/bars.bmp
ff -f lavfi -i mandelbrot=size=320x240 -frames:v 1 pictures/mandelbrot.jpg
ff -f lavfi -i mandelbrot=size=640x480 -frames:v 1 -flags +ilme+ildct pictures/mandelbrot-640.tif
ff -f lavfi -i testsrc=size=160x120:rate=10 -t 2 pictures/animated.gif
ff -f lavfi -i testsrc2=size=1920x1080 -frames:v 1 pictures/large-1080p.png

# sound: tones and a short melody (sine), in the formats Commander plays itself or through ffmpeg
ff -f lavfi -i "sine=frequency=440:duration=3" -ac 2 sound/tone-440.wav
ff -f lavfi -i "sine=frequency=660:duration=3" -c:a libmp3lame -b:a 128k sound/tone-660.mp3
ff -f lavfi -i "sine=frequency=550:duration=3" -c:a flac sound/tone-550.flac
ff -f lavfi -i "sine=frequency=330:duration=3" -c:a libopus sound/tone-330.opus
ff -f lavfi -i "sine=frequency=880:duration=3" -c:a aac sound/tone-880.m4a

# video: 10 s with a moving pattern and a tone, at the screen's size and at 720p
ff -f lavfi -i testsrc2=size=640x480:rate=30 -f lavfi -i "sine=frequency=440" -t 10 -c:v libx264 -pix_fmt yuv420p -c:a aac -shortest video/test-640x480.mp4
ff -f lavfi -i testsrc2=size=1280x720:rate=30 -f lavfi -i "sine=frequency=523" -t 10 -c:v libx264 -pix_fmt yuv420p -c:a aac -shortest video/test-720p.mp4
ff -f lavfi -i testsrc=size=320x240:rate=25 -f lavfi -i "sine=frequency=392" -t 5 -c:v mpeg4 -c:a mp2 -shortest video/test-mpeg4.avi

# MIDI, a tracker module and ANSI art, written byte by byte
python3 -I - <<'EOF'
import struct, math
# MIDI type 0: a C major scale up and down, piano, then a chord
ev = bytearray(b'\x00\xc0\x00')
notes = [60,62,64,65,67,69,71,72,71,69,67,65,64,62,60]
for n in notes: ev += bytes([0, 0x90, n, 96, 0x60, 0x80, n, 0])
for n in (60,64,67): ev += bytes([0, 0x90, n, 90])
ev += bytes([0x83, 0x00, 0x80, 60, 0, 0, 0x80, 64, 0, 0, 0x80, 67, 0, 0, 0xff, 0x2f, 0])
open('music/scale.mid','wb').write(b'MThd' + struct.pack('>IHHH', 6, 0, 1, 96) + b'MTrk' + struct.pack('>I', len(ev)) + ev)
# ProTracker M.K. module: one square-wave sample, one pattern playing an arpeggio on four channels
name = b'pockette test'.ljust(20, b'\0')
slen = 64  # words
smp = b'square'.ljust(22, b'\0') + struct.pack('>HBBHH', slen, 0, 64, 0, slen)
smps = smp + (b'\0'*22 + struct.pack('>HBBHH', 0, 0, 0, 0, 1)) * 30
order = bytes([0]) + bytes(127)
head = name + smps + bytes([1, 127]) + order + b'M.K.'
periods = [428, 381, 339, 320, 285, 254, 226, 214]  # C-2 .. C-3
pat = bytearray()
for row in range(64):
    for ch in range(4):
        if row % 4 == 0 and ch == (row // 4) % 4:
            p = periods[(row // 4) % 8]; pat += bytes([(p >> 8) & 0x0f, p & 0xff, 0x10, 0x00])
        else: pat += bytes(4)
sample = bytes((0x40 if i < slen else 0xc0) for i in range(slen * 2))
open('music/arpeggio.mod','wb').write(head + pat + sample)
# ANSI art: a framed title in CP437 box characters and colours
E = b'\x1b['
art = E + b'0m' + E + b'2J'
art += E + b'1;36m' + b'\xc9' + b'\xcd' * 30 + b'\xbb\r\n'
art += b'\xba' + E + b'1;33m' + b'   POCKETTE TEST CORPUS       '.ljust(30) + E + b'1;36m\xba\r\n'
for c in range(31, 38):
    art += b'\xba' + E + b'%dm' % c + (b'\xdb' * 10 + b'\xb2' * 10 + b'\xb1' * 10) + E + b'1;36m\xba\r\n'
art += b'\xc8' + b'\xcd' * 30 + b'\xbc\r\n' + E + b'0m'
open('pictures/title.ans','wb').write(art)
EOF

# text
{ echo "Pockette test corpus for Commander."; echo; echo "Every file here was made by tools/make-commander-corpus.sh; nothing was copied."
  echo; for i in $(seq 1 200); do echo "line $i: the quick brown fox jumps over the lazy dog"; done; } > text/readme.txt

# archives: the same few files in the formats Commander lists itself and through bsdtar
mkdir -p "$TMPDIR/pk-corpus-src" && cp text/readme.txt pictures/testsrc.png music/scale.mid "$TMPDIR/pk-corpus-src/"
( cd "$TMPDIR/pk-corpus-src" && bsdtar -cf "$OUT/archives/sample.zip" --format zip readme.txt testsrc.png scale.mid \
  && bsdtar -cf "$OUT/archives/sample.7z" --format 7zip readme.txt testsrc.png scale.mid \
  && bsdtar -cjf "$OUT/archives/sample.tar.bz2" readme.txt testsrc.png scale.mid \
  && bsdtar -cJf "$OUT/archives/sample.tar.xz" readme.txt testsrc.png scale.mid \
  && bsdtar -cf "$OUT/archives/sample.iso" --format iso9660 readme.txt testsrc.png scale.mid )
rm -rf "$TMPDIR/pk-corpus-src"
find . -type f | sort | while read -r f; do printf '%8d  %s\n' "$(stat -f %z "$f" 2>/dev/null || stat -c %s "$f")" "$f"; done
