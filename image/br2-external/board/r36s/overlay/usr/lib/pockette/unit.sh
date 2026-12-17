# Which R36S this is, so one card can carry the results of many units (docs/UNITS.md). Sourced after common.sh, never run.
# The unit ID is a hash of the RK3326's factory OTP cpu_id (mainline px30.dtsi: nvmem cell id@7, 16 bytes), never the raw serial, so reports
# can be shared. Without a readable OTP the ID is bound to the card instead (c-...), and says so. Reports, logs and results go to
# pockette-units/<id>/ on the data card when one is open, so they are harvested from one place, else on BOOT. What the system reads back (unit.txt,
# the battery's history and measurements) stays on BOOT and is copied to the data card with everything else (pk_unit_harvest).
UNITS=$R/boot/pockette-units

pk_sha() { if command -v sha256sum >/dev/null 2>&1; then sha256sum; else shasum -a 256; fi; }
pk_hash8() { printf '%s' "$1" | pk_sha | cut -c1-8; }

pk_otp() {   # the OTP's nvmem file, if the kernel exposes one
  for _d in "$R"/sys/bus/nvmem/devices/*otp* "$R"/sys/bus/nvmem/devices/*efuse*; do
    [ -r "$_d/nvmem" ] && { echo "$_d/nvmem"; return 0; }
  done
  return 1
}
pk_otp_hex() {   # pk_otp_hex OFFSET LENGTH: those OTP bytes as lower-case hex, or nothing
  _f=$(pk_otp) || return 1
  dd if="$_f" bs=1 skip="$1" count="$2" 2>/dev/null | od -An -v -tx1 | tr -d ' \n'
}

pk_unit_id() {   # prints the unit ID; sets nothing else. Cached for the boot in /run/pockette/unit-id (and unit-src: otp or card)
  if [ -s "$RUN/unit-id" ]; then cat "$RUN/unit-id"; return 0; fi
  _id=; _src=
  _h=$(pk_otp_hex 7 16 2>/dev/null)
  case $_h in
    ''|*[!0-9a-f]*) ;;
    00000000000000000000000000000000|ffffffffffffffffffffffffffffffff) ;;
    *) [ ${#_h} -eq 32 ] && { _id=u-$(pk_hash8 "pockette-unit:$_h"); _src=otp; } ;;
  esac
  if [ -z "$_id" ]; then
    _cf=$UNITS/card-id
    if [ ! -s "$_cf" ]; then
      mkdir -p "$UNITS" 2>/dev/null
      _seed=$(cat "$R/proc/sys/kernel/random/uuid" 2>/dev/null || echo "$$-$(date +%s)")
      printf 'c-%s\n' "$(pk_hash8 "pockette-card:$_seed")" > "$_cf.tmp" 2>/dev/null && mv "$_cf.tmp" "$_cf"
    fi
    _id=$(cat "$_cf" 2>/dev/null); _src=card
    [ -n "$_id" ] || _id=c-unknown
  fi
  mkdir -p "$RUN" 2>/dev/null
  printf '%s\n' "$_id" > "$RUN/unit-id"; printf '%s\n' "$_src" > "$RUN/unit-src"
  echo "$_id"
}
pk_unit_src() { pk_unit_id >/dev/null; cat "$RUN/unit-src" 2>/dev/null || echo card; }

pk_unit_boot_dir() {   # prints this unit's folder on BOOT (made if needed); a RAM folder if BOOT cannot be written
  _d=$UNITS/$(pk_unit_id)
  mkdir -p "$_d" 2>/dev/null
  if pk_writable "$_d"; then echo "$_d"; else mkdir -p "$RUN/out" 2>/dev/null; echo "$RUN/out"; fi
}
pk_data_dir() {   # prints this unit's folder on the data card (made if needed); fails when no data card is open or it cannot be written
  [ -r "$RUN/cards" ] && [ "$(sed -n 's/^DATA_STATE=//p' "$RUN/cards")" = open ] || return 1
  _at=$(sed -n 's/^DATA_AT=//p' "$RUN/cards"); [ -n "$_at" ] && [ -d "$R$_at" ] || return 1
  _dd=$R$_at/pockette-units/$(pk_unit_id)
  mkdir -p "$_dd" 2>/dev/null && pk_writable "$_dd" && echo "$_dd"
}
pk_unit_dir() { pk_data_dir || pk_unit_boot_dir; }   # where reports, logs and results are written
pk_unit_where() { if pk_data_dir >/dev/null; then echo "data card"; else echo "boot drive"; fi; }
pk_unit_harvest() {   # copies what is in this unit's folder on BOOT (early boot, no data card then, the state files) to the data card
  _to=$(pk_data_dir) || return 0
  _from=$UNITS/$(pk_unit_id); [ -d "$_from" ] || return 0
  ( cd "$_from" && find . -type f ! -name '*.tmp' ! -name '._*' ) | while IFS= read -r _f; do
    _s=$_from/${_f#./}; _t=$_to/${_f#./}
    if [ -e "$_t" ]; then
      { [ "$_s" -nt "$_t" ] && ! cmp -s "$_s" "$_t"; } || continue
      case ${_f##*/} in   # these only grow or are rewritten whole; any other file that differs is another run: keep both
        unit.txt|battery-*.tsv|session.log|menu.log|sleep.txt) ;;
        *) mv "$_t" "$_t.before-$(date +%Y%m%d-%H%M%S)" 2>/dev/null ;;
      esac
    fi
    mkdir -p "${_t%/*}" 2>/dev/null && cp "$_s" "$_t" 2>/dev/null
  done
  return 0
}

pk_card_id() {   # a hash of the SD card's CID: the same card in another unit shows the same value
  _c=; for _b in "$R"/sys/block/mmcblk*/device/cid; do [ -r "$_b" ] && { read -r _c < "$_b"; break; }; done
  [ -n "$_c" ] && echo "s-$(pk_hash8 "pockette-sd:$_c")" || echo unknown
}

pk_genuine() {   # empty output: a genuine RK3326 by what Linux can see (4 x Cortex-A35, about 1 or 2 GB, a readable OTP); else what differs
  _g=; _np=$(grep -c '^CPU part.*0xd04' "$R/proc/cpuinfo" 2>/dev/null); _nc=$(grep -c '^processor' "$R/proc/cpuinfo" 2>/dev/null)
  { [ "${_np:-0}" = 4 ] && [ "${_nc:-0}" = 4 ]; } || _g="$_g cpu(${_np:-0}/${_nc:-0} Cortex-A35)"
  _mk=$(sed -n 's/^MemTotal: *\([0-9]*\).*/\1/p' "$R/proc/meminfo" 2>/dev/null)
  # 1 GB, or 2 GB (a unit sold as 2 GB with built-in Wi-Fi reports 1949844 kB); pockette-spike-report has the same bands
  { [ -n "$_mk" ] && { { [ "$_mk" -gt 900000 ] && [ "$_mk" -lt 1100000 ]; } || { [ "$_mk" -gt 1800000 ] && [ "$_mk" -lt 2150000 ]; }; }; } || _g="$_g memory(${_mk:-?} kB)"
  pk_otp >/dev/null || _g="$_g otp(unreadable)"
  printf '%s' "$_g"
}
pk_clone_suspect() { [ -e "$RUN/clone-suspect" ]; }   # set at boot by register: the menu then refuses the speaker and codec labs

pk_unit_register() {   # writes UNITS/<id>/unit.txt (whole, through a .tmp) and rebuilds UNITS/index.tsv from every unit.txt
  _id=$(pk_unit_id); _d=$(pk_unit_boot_dir); _f=$_d/unit.txt
  _boots=0; _first=
  if [ -r "$_f" ]; then
    _boots=$(sed -n 's/^boots: //p' "$_f"); _first=$(sed -n 's/^first-kernel: //p' "$_f")
  fi
  case $_boots in ''|*[!0-9]*) _boots=0;; esac
  _k=$(uname -r 2>/dev/null); [ -n "$_first" ] || _first=$_k
  _gen=$(pk_genuine)
  if [ -n "$_gen" ]; then mkdir -p "$RUN" 2>/dev/null; printf '%s\n' "$_gen" > "$RUN/clone-suspect"; else rm -f "$RUN/clone-suspect"; fi
  _fp=$(pk_data_dir)/fingerprint.txt; [ -r "$_fp" ] || _fp=$_d/fingerprint.txt
  _fpv() { sed -n "s/^$1: //p" "$_fp" 2>/dev/null; }   # from the last measuring report (pockette-spike-report)
  _mem=$(sed -n 's/^MemTotal: *\([0-9]*\).*/\1/p' "$R/proc/meminfo" 2>/dev/null)
  _board=; _panel=
  if [ -r "$R/boot/pockette/board.txt" ]; then
    _board=$(sed -n 's/^board-name: //p' "$R/boot/pockette/board.txt"); _panel=$(sed -n 's/^panel: //p' "$R/boot/pockette/board.txt")
  fi
  {
    printf 'unit: %s\nid-source: %s\nboots: %s\nfirst-kernel: %s\nlast-kernel: %s\n' "$_id" "$(pk_unit_src)" "$((_boots + 1))" "$_first" "$_k"
    printf 'memtotal-kb: %s\ncpu-leakage: %s\nperformance: %s\nsd-card: %s\n' "${_mem:-?}" "$(pk_otp_hex 23 1 || echo '?')" "$(pk_otp_hex 30 1 || echo '?')" "$(pk_card_id)"
    printf 'board-name: %s\npanel: %s\n' "${_board:-unknown (write it in notes.txt beside this file)}" "${_panel:-panel4 (built in)}"
    printf 'genuine: %s\nfingerprint: %s\npanel-id: %s\n' "$( [ -z "$_gen" ] && echo yes || echo "no:$_gen")" "$(_fpv fingerprint || true)" "$(_fpv panel-id || true)"
  } > "$_f.tmp" 2>/dev/null && mv "$_f.tmp" "$_f"
  # the index: one line per unit this card has seen
  _i=$UNITS/index.tsv
  {
    printf 'unit\tid-source\tboots\tlast-kernel\tmemtotal-kb\tcpu-leakage\tperformance\tsd-card\tboard-name\tpanel\tgenuine\tfingerprint\tpanel-id\n'
    for _u in "$UNITS"/*/unit.txt; do
      [ -r "$_u" ] || continue
      _v() { sed -n "s/^$1: //p" "$_u"; }
      printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(_v unit)" "$(_v id-source)" "$(_v boots)" "$(_v last-kernel)" "$(_v memtotal-kb)" \
        "$(_v cpu-leakage)" "$(_v performance)" "$(_v sd-card)" "$(_v board-name)" "$(_v panel)" "$(_v genuine)" "$(_v fingerprint)" "$(_v panel-id)"
    done
  } > "$_i.tmp" 2>/dev/null && mv "$_i.tmp" "$_i"
}
