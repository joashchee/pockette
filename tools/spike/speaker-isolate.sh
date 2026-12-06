#!/bin/bash
# Second live experiment (after speaker-experiment.sh found that turning on the headphone stage makes the speaker sound): start from the mainline register values and
# change ONE thing at a time to find the bit that matters. Registers (RK817 codec): 0x3d AHP_CFG0 (bit 5 = headphone pre-amp, bit 6 = output stage, both ON when the bit is 0),
# 0x3f AHP_CP (bit 4 = charge pump ON when 1, bit 3 = discharge LDO). Values are RAM only; a reboot restores the codec.
# usage: PK_PASS=pockette tools/spike/speaker-isolate.sh <ip> [user]    (run in a real Terminal and listen)
set -u
IP=${1:?usage: speaker-isolate.sh <ip> [user]}; U=${2:-root}
HERE=$(cd "$(dirname "$0")" && pwd)
exec "$HERE/unit-run.sh" "$IP" "$U" '
R() { i2cset -f -y 0 0x20 "$1" "$2" || echo "i2cset $1 failed"; }
amixer cset name="Playback Mux" SPK >/dev/null; amixer cset name="Master Playback Volume" 215,215 >/dev/null
printf "\000\040\000\040\000\040\000\040\000\340\000\340\000\340\000\340" > /tmp/pk-p
i=0; while [ $i -lt 14 ]; do cat /tmp/pk-p /tmp/pk-p > /tmp/pk-q; mv /tmp/pk-q /tmp/pk-p; i=$((i+1)); done
tone() { head -c 80000 /tmp/pk-p | aplay -q -t raw -f S16_LE -r 8000 -c 1; sleep 2; }
echo "start values (as left by the first experiment): 2f=$(i2cget -f -y 0 0x20 0x2f) 38=$(i2cget -f -y 0 0x20 0x38) 3d=$(i2cget -f -y 0 0x20 0x3d) 3f=$(i2cget -f -y 0 0x20 0x3f) 40=$(i2cget -f -y 0 0x20 0x40) 41=$(i2cget -f -y 0 0x20 0x41)"
# back to what mainline writes (from the mainline capture), nothing else changed
R 0x2f 0x03; R 0x38 0xb0; R 0x3d 0xe0; R 0x3f 0x09; R 0x40 0xa9; R 0x41 0x7f; R 0x31 0x00; R 0x32 0x00; R 0x39 0x00; R 0x3a 0x00
echo "ISOLATE 0: mainline values again (should be silent), tone follows"; tone
echo "ISOLATE 1: ONLY reg 0x3d = 0x80 (headphone pre-amp ON and output stage ON)"; R 0x3d 0x80; tone
R 0x3d 0xe0
echo "ISOLATE 2: ONLY reg 0x3d = 0xc0 (headphone pre-amp ON, output stage off)"; R 0x3d 0xc0; tone
R 0x3d 0xe0
echo "ISOLATE 3: ONLY reg 0x3d = 0xa0 (output stage ON, pre-amp off)"; R 0x3d 0xa0; tone
R 0x3d 0xe0
echo "ISOLATE 4: ONLY reg 0x3f = 0x11 (headphone charge pump ON, discharge LDO as stock)"; R 0x3f 0x11; tone
R 0x3f 0x09
echo "ISOLATE 5: 0x3d = 0x80 and 0x3f = 0x09 (stages ON, charge pump as mainline)"; R 0x3d 0x80; tone
R 0x3d 0xe0
echo "ISOLATE 6: both, 0x3d = 0x80 and 0x3f = 0x11 (as trial 4)"; R 0x3d 0x80; R 0x3f 0x11; tone
echo "finished: reboot the unit to restore the codec"'
