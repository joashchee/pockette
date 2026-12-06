#!/usr/bin/env python3
"""regdiff.py A.txt B.txt: compare the RK817 register dumps two `codec-dump.sh` runs wrote, and print every register that differs, with the codec register's name
(from the kernel's include/linux/mfd/rk808.h, v6.15.6) and the bits that differ. Registers 0x12 to 0x4f are the codec; the rest belong to the PMIC.
Standard library only. usage: tools/spike/regdiff.py ~/pk-spike-<ip>/codec-stock.txt ~/pk-spike-<ip>/codec-mainline.txt"""
import re, sys
NAMES = {18: 'DTOP_VUCTL', 19: 'DTOP_VUCTIME', 20: 'DTOP_LPT_SRST', 21: 'DTOP_DIGEN_CLKE', 22: 'AREF_RTCFG0', 23: 'AREF_RTCFG1', 24: 'AADC_CFG0', 25: 'AADC_CFG1', 26: 'DADC_VOLL', 27: 'DADC_VOLR', 30: 'DADC_SR_ACL0', 31: 'DADC_ALC1', 32: 'DADC_ALC2', 33: 'DADC_NG', 34: 'DADC_HPF', 35: 'DADC_RVOLL', 36: 'DADC_RVOLR', 39: 'AMIC_CFG0', 40: 'AMIC_CFG1', 41: 'DMIC_PGA_GAIN', 42: 'DMIC_LMT1', 43: 'DMIC_LMT2', 44: 'DMIC_NG1', 45: 'DMIC_NG2', 46: 'ADAC_CFG0', 47: 'ADAC_CFG1', 48: 'DDAC_POPD_DACST', 49: 'DDAC_VOLL', 50: 'DDAC_VOLR', 53: 'DDAC_SR_LMT0', 54: 'DDAC_LMT1', 55: 'DDAC_LMT2', 56: 'DDAC_MUTE_MIXCTL', 57: 'DDAC_RVOLL', 58: 'DDAC_RVOLR', 59: 'AHP_ANTI0', 60: 'AHP_ANTI1', 61: 'AHP_CFG0', 62: 'AHP_CFG1', 63: 'AHP_CP', 64: 'ACLASSD_CFG1', 65: 'ACLASSD_CFG2', 66: 'APLL_CFG0', 67: 'APLL_CFG1', 68: 'APLL_CFG2', 69: 'APLL_CFG3', 70: 'APLL_CFG4', 71: 'APLL_CFG5', 72: 'DI2S_CKM', 73: 'DI2S_RSD', 74: 'DI2S_RXCR1', 75: 'DI2S_RXCR2', 76: 'DI2S_RXCMD_TSD', 77: 'DI2S_TXCR1', 78: 'DI2S_TXCR2', 79: 'DI2S_TXCR3_TXCMD'}

def regs(path):
    """{address: value} from the regmap listing (lines like `3a: 28`) found after `== registers while playing`."""
    out, on = {}, False
    for line in open(path, errors="replace"):
        if line.startswith("== registers while playing"): on = True; continue
        if on and line.startswith("=="): break
        m = re.match(r"^([0-9a-f]{2,3}): ([0-9a-f]{2})\s*$", line)
        if on and m: out[int(m.group(1), 16)] = int(m.group(2), 16)
    return out

def main(a, b):
    ra, rb = regs(a), regs(b)
    if not ra or not rb: print("no register listing found in", a if not ra else b); return 1
    n = 0
    for addr in sorted(set(ra) | set(rb)):
        va, vb = ra.get(addr), rb.get(addr)
        if va == vb: continue
        n += 1
        kind = "codec" if 0x12 <= addr <= 0x4f else "pmic "
        diff = f"{va ^ vb:08b}" if va is not None and vb is not None else "--------"
        print(f"{kind} 0x{addr:02x} {NAMES.get(addr, ''):<22} A={'%02x' % va if va is not None else '--'} B={'%02x' % vb if vb is not None else '--'}  bits differing {diff}")
    print(f"{n} registers differ ({len(ra)} in A, {len(rb)} in B)")
    return 0

if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:3]) if len(sys.argv) == 3 else print(__doc__) or 2)
