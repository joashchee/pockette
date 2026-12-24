#!/bin/sh
# Tests the loader with published source (image/loader/, docs/CARD-IMAGE.md): the two Rockchip containers, what the built U-Boot has inside, a card made
# with it, changing only the loader of a card (image/write-loader.sh), and the boot commands themselves: the same U-Boot source built for
# QEMU's arm64 machine with our environment starts that card, with a stand-in kernel that prints the command line it was given.
# It cannot say whether the loader starts an R36S: the memory setup, the miniloader and the R36S's card slot are not in QEMU.
# Needs Docker and build-out/loader (image/loader/build-loader.sh); skips without.
# usage: sh tests/test_loader.sh
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/.." && pwd)
docker info >/dev/null 2>&1 || { echo "SKIP Docker is not running"; exit 0; }
[ -s "$REPO/build-out/loader/loader.bin" ] || { echo "SKIP no build-out/loader (image/loader/build-loader.sh)"; exit 0; }
W=$(mktemp -d "$REPO/build-out/.test-loader.XXXXXX") || exit 1; trap 'rm -rf "$W"' EXIT   # under the repo: Docker's VM sees it
fail=0; ok() { echo "ok   $1"; }; bad() { echo "FAIL $1"; fail=1; }
chk() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
mkdir -p "$W/loader" "$W/qemu" "$W/inputs"; cp "$REPO/build-out/loader/"* "$W/loader/"   # its own copy: a build may be running
[ ! -s "$REPO/build-out/inputs/treeos-loader.bin" ] || cp "$REPO/build-out/inputs/treeos-loader.bin" "$W/inputs/"
export POCKETTE_OUT="$W"

# 1. the containers, and the environment inside the built U-Boot
python3 -I - "$REPO" "$W" > "$W/pack" 2>&1 <<'P'
import importlib.util, os, struct, sys
R = sys.argv[1]
s = importlib.util.spec_from_file_location("p", R + "/image/loader/pack-loader.py"); p = importlib.util.module_from_spec(s); s.loader.exec_module(p)
new = open(sys.argv[2] + "/loader/loader.bin", "rb").read()
slot, trust = new[(16384 - 64) * 512:(24576 - 64) * 512], new[(24576 - 64) * 512:]
p.check(slot[:4 << 20]); p.check(trust[:4 << 20]); print("good containers")
names = [n for n, _, _ in p.trust_pieces(trust)]
print("bl31 only" if set(names) == {b"BL31"} else "other pieces in the trust image")
bad = bytearray(slot); bad[5000] ^= 1
try: p.check(bytes(bad)); print("damage missed")
except SystemExit: print("damage seen")
env = {}
at = slot.find(b"pk_boot="); start = slot.rfind(b"\0\0", 0, at) + 2; end = slot.find(b"\0\0", at)
for e in slot[start:end].split(b"\0"):
    k, _, v = e.partition(b"="); env[k.decode("latin1")] = v.decode("latin1")   # the last of a name wins, as in U-Boot
boot = env.get("pk_boot", "")
print("addresses good" if boot.startswith("setenv kernel_addr_r 0x02000000; setenv fdt_addr_r 0x01f00000; ") and env.get("scriptaddr") == "0x00500000" else f"addresses {boot} {env.get('scriptaddr')}")
print("boots at once" if env.get("bootcmd") == "run pk_boot" and env.get("bootdelay") == "-2" else "bootcmd " + str(env.get("bootcmd")) + str(env.get("bootdelay")))
f = sys.argv[2] + "/inputs/treeos-loader.bin"
if os.path.exists(f):
    old = open(f, "rb").read()[64 * 512:]
    u, t = old[(16384 - 64) * 512:(24576 - 64) * 512], old[(24576 - 64) * 512:]
    n, = struct.unpack_from("<I", u, 20)
    print("known slot same" if p.uboot(u[2048:2048 + n]) == u else "known slot differs")
    print("known trust same" if p.trust(p.trust_pieces(t)) == t[:4 << 20] else "known trust differs")
    print("first stage same" if old[:0x83000] == new[:0x83000] else "first stage differs")
else: print("known slot same\nknown trust same\nfirst stage same\n(skipped: no treeos-loader.bin)")
P
has() { grep -q "^$1" "$W/pack"; }
chk "both containers check good, and a changed byte is seen" "has 'good containers' && has 'damage seen'"
chk "the trust image is BL31 alone (OP-TEE would sit in Linux's memory)" "has 'bl31 only'"
chk "the packer makes the known loader's containers again byte for byte" "has 'known slot same' && has 'known trust same'"
chk "the first stage is the one the units start with" "has 'first stage same'"
chk "the built U-Boot has our addresses and starts at once" "has 'addresses good' && has 'boots at once'"

# the starts (4. below) run in a container of their own, whose packages install while the rest goes on; it waits for the card in $W/go
docker run --rm -v "$W":/w debian:12-slim sh -c '
  apt-get update -qq >/dev/null && apt-get install -y -qq --no-install-recommends qemu-system-arm ipxe-qemu mtools >/dev/null 2>&1
  n=0; until [ -s /w/go ]; do n=$((n + 1)); [ $n -lt 600 ] || exit 1; sleep 1; done; C=/w/$(cat /w/go)
  export MTOOLS_SKIP_CHECK=1
  for n in made noconf nokernel; do cp $C /tmp/$n.img; truncate -s 512M /tmp/$n.img; done
  mdel -i /tmp/noconf.img@@16M ::/extlinux/extlinux.conf; mdel -i /tmp/nokernel.img@@16M ::/Image
  for n in made noconf nokernel; do
    timeout 20 qemu-system-aarch64 -M virt -cpu cortex-a53 -m 1G -display none -serial file:/w/qemu/$n.out -monitor none -no-reboot -bios /w/qemu/u-boot.bin \
      -device sdhci-pci -device sd-card,drive=d -drive if=none,id=d,format=raw,file=/tmp/$n.img < /dev/null > /w/qemu/$n.err 2>&1 &
  done; wait
  mtype -i /tmp/nokernel.img@@16M ::/pockette/loader-failed.txt > /w/qemu/failed.txt 2>&1
  mdir -b -i /tmp/made.img@@16M ::/pockette > /w/qemu/made.dir 2>&1' > "$W/qemu/run" 2>&1 & QEMU=$!

# 2. U-Boot for QEMU with our environment and boot options (RAM is 0x40000000 higher there), and the stand-in kernel; both in the build image
cat > "$W/qemu/k.S" <<'K'
	b 1f
	.long 0
	.quad 0, 0x1000, 0xa, 0, 0, 0
	.ascii "ARM\x64"
	.long 0
1:	mov x9, #0x09000000
	mov x10, x0
	ldr w11, [x10, #4]
	rev w11, w11
2:	ldrb w12, [x10], #1
	strb w12, [x9]
	subs w11, w11, #1
	b.ne 2b
	mov w0, #0x0008
	movk w0, #0x8400, lsl #16
	hvc #0
3:	b 3b
K
printf '/dts-v1/;\n/ { #address-cells = <2>; #size-cells = <2>; compatible = "test"; model = "stand-in tree"; memory@40000000 { device_type = "memory"; reg = <0 0x40000000 0 0x20000000>; }; chosen { }; };\n' > "$W/qemu/t.dts"
docker run --rm -v "$REPO":/repo:ro -v pockette-br-dl:/dl:ro -v "$W":/w "$(sh "$REPO/image/builder.sh" 2>/dev/null)" sh -c '
  set -e; cd /tmp; mkdir s; tar xjf /dl/uboot/u-boot-2026.01.tar.bz2 -C s --strip-components=1
  gcc -nostdlib -static -Wl,-Ttext=0,--build-id=none -o k.elf /w/qemu/k.S; objcopy -O binary k.elf /w/Image-dos; dtc -q -o /w/rk3326-r36s-dos.dtb /w/qemu/t.dts
  cd s; { sed "s/_r 0x0\([0-9a-f]\)/_r 0x4\1/" /repo/image/loader/pockette.env; echo scriptaddr=0x40500000; echo pxefile_addr_r=0x40600000; } > board/emulation/qemu-arm/pockette.env
  make -s qemu_arm64_defconfig
  { grep -E "ENV_SOURCE|ENV_IS|BOOTCOMMAND|BOOTSTD|BOOTDELAY|CONFIG_CMD|FAT_WRITE|NO_NET|EFICAPSULE" /repo/image/loader/u-boot.fragment
    echo "CONFIG_USE_BOOTCOMMAND=y"; echo "# CONFIG_EFI_LOADER is not set"; echo "# CONFIG_ENV_IS_IN_FLASH is not set"
    echo CONFIG_MMC=y; echo CONFIG_MMC_PCI=y; echo CONFIG_MMC_SDHCI=y; echo CONFIG_MMC_SDHCI_SDMA=y; } > ../f
  ./scripts/kconfig/merge_config.sh -m .config ../f; make -s olddefconfig; make -s -j"$(nproc)" CONFIG_PYLIBFDT= u-boot.bin; cp u-boot.bin /w/qemu/' > "$W/qemu/log" 2>&1
chk "the same U-Boot source builds for QEMU" "[ -s '$W/qemu/u-boot.bin' ]"

# 3. cards: made by make-card.sh; one more with only its loader changed
head -c 8000000 /dev/urandom > "$W/rootfs-dos.ext4"
chk "a card is made with it" "sh '$REPO/image/make-card.sh' --loader pockette --out '$W' > '$W/log' 2>&1"
C=$W/pockette-$(cat "$REPO/VERSION")-dos-r36s-pocketteloader.img
cp "$C" "$W/c1.img"; cp "$C" "$W/c2.img"
if [ -s "$W/inputs/treeos-loader.bin" ]; then
  chk "write-loader.sh puts TreeOS's loader on a card" "'$REPO/image/write-loader.sh' --file '$W/c1.img' --restore > '$W/log1' 2>&1 && ! cmp -s '$C' '$W/c1.img'"
  chk "and Pockette's back: the card is as it was" "'$REPO/image/write-loader.sh' --file '$W/c1.img' >> '$W/log1' 2>&1 && cmp -s '$C' '$W/c1.img'"
fi
printf x | dd of="$W/c2.img" bs=1 seek=40000 conv=notrunc 2>/dev/null; cp "$W/c2.img" "$W/c3.img"
chk "a card with another first stage is refused and not written" "! '$REPO/image/write-loader.sh' --file '$W/c2.img' > '$W/log2' 2>&1 && grep -q 'nothing was written' '$W/log2' && cmp -s '$W/c2.img' '$W/c3.img'"
rm -f "$W"/c?.img

# 4. three starts in QEMU, side by side (the container of before 2): as made; with no extlinux.conf; with no kernel
echo "$(basename "$C")" > "$W/go"; wait $QEMU
ARGS='root=/dev/mmcblk0p2 rootwait rw fsck.repair=yes net.ifnames=0 console=tty0 loglevel=7 pockette.loader=uboot-2026.01'
chk "the card starts its kernel with its tree and our command line" "grep -aq '$ARGS' '$W/qemu/made.out' && grep -aq 'stand-in tree' '$W/qemu/made.out' && grep -aq 'extlinux.conf' '$W/qemu/made.out'"
chk "a good start writes nothing on BOOT" "! grep -q loader-failed '$W/qemu/made.dir'"
chk "without extlinux.conf it starts the same kernel the same way" "grep -aq '$ARGS' '$W/qemu/noconf.out' && grep -aq 'stand-in tree' '$W/qemu/noconf.out'"
chk "without a kernel it says so in pockette/loader-failed.txt" "grep -q '^pk_step=no-kernel' '$W/qemu/failed.txt'"
[ $fail = 0 ] && echo "ALL PASSED" || { cat "$W/pack"; tail -5 "$W/log" "$W/qemu/log"; for n in made noconf nokernel; do echo "== $n"; tr -cd '\n\40-\176' < "$W/qemu/$n.out" 2>/dev/null | tail -25; cat "$W/qemu/$n.err"; done; cat "$W/qemu/failed.txt"; echo "SOME FAILED"; }; exit $fail
