#!/bin/bash
# Live experiment on the mainline image: copy the register values the WORKING stock kernel had (docs/SPIKE-RESULTS.md) into the codec, a group at a time,
# playing a tone after each, so the maintainer can say after which TRIAL the speaker is first heard. Changes are cumulative, in RAM only (the codec forgets them at reboot).
# Run it in a real Terminal and watch the TRIAL lines. Needs i2cset on the unit (the image has it from build 5).
# usage: PK_PASS=pockette tools/spike/speaker-experiment.sh <ip> [user]
set -u
IP=${1:?usage: speaker-experiment.sh <ip> [user]}; U=${2:-root}
HERE=$(cd "$(dirname "$0")" && pwd)
exec "$HERE/unit-run.sh" "$IP" "$U" '
set -u
R() { i2cset -f -y 0 0x20 "$1" "$2" || echo "i2cset $1 failed"; }
amixer cset name="Playback Mux" SPK >/dev/null; amixer cset name="Master Playback Volume" 215,215 >/dev/null
printf "\000\040\000\040\000\040\000\040\000\340\000\340\000\340\000\340" > /tmp/pk-p
i=0; while [ $i -lt 14 ]; do cat /tmp/pk-p /tmp/pk-p > /tmp/pk-q; mv /tmp/pk-q /tmp/pk-p; i=$((i+1)); done
tone() { head -c 80000 /tmp/pk-p | aplay -q -t raw -f S16_LE -r 8000 -c 1; sleep 2; }
echo "codec before: 2f=$(i2cget -f -y 0 0x20 0x2f) 38=$(i2cget -f -y 0 0x20 0x38) 3d=$(i2cget -f -y 0 0x20 0x3d) 3f=$(i2cget -f -y 0 0x20 0x3f) 40=$(i2cget -f -y 0 0x20 0x40) 41=$(i2cget -f -y 0 0x20 0x41)"
echo "TRIAL 0: as it is (mainline defaults), tone follows"; tone
echo "TRIAL 1: class-D over-current bits as stock (reg 0x41 = 0x4c)"; R 0x41 0x4c; tone
echo "TRIAL 2: plus class-D mute-ramp bits as stock (reg 0x40 = 0xa5)"; R 0x40 0xa5; tone
echo "TRIAL 3: plus all three DACs powered as stock (reg 0x2f = 0x00)"; R 0x2f 0x00; tone
echo "TRIAL 4: plus headphone stage on as stock (reg 0x3d = 0x80, reg 0x3f = 0x11)"; R 0x3d 0x80; R 0x3f 0x11; tone
echo "TRIAL 5: plus DAC mute/mixer control as stock (reg 0x38 = 0x10)"; R 0x38 0x10; tone
echo "TRIAL 6: plus the stock DAC volume (regs 0x31 0x32 0x39 0x3a = 0x0a)"; R 0x31 0x0a; R 0x32 0x0a; R 0x39 0x0a; R 0x3a 0x0a; tone
echo "codec after: 2f=$(i2cget -f -y 0 0x20 0x2f) 38=$(i2cget -f -y 0 0x20 0x38) 3d=$(i2cget -f -y 0 0x20 0x3d) 3f=$(i2cget -f -y 0 0x20 0x3f) 40=$(i2cget -f -y 0 0x20 0x40) 41=$(i2cget -f -y 0 0x20 0x41)"
echo "finished: reboot the unit to restore the codec"'
