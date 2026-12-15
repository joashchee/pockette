# The guided sound check (docs/MENU.md). Sourced after common.sh and ui.sh by pockette-menu and pockette-sound-check.
# It is the first place the speaker and headphone trouble showed on r3i6nos, so it asks the questions that trouble raises, in order:
# does the route follow the jack in BOTH directions, is the speaker's charge pump on after each change (and while a tone plays, and after it),
# did the hotplug daemon do it by itself (or only a hand-run `apply` fixes it), did the toast come, do the volume keys move the level,
# and can a person hear each channel. Every answer is a line in the device-report grammar in /boot/pockette-spike/sound-check-N.txt,
# with the codec's registers at each step, so a failed run is a clue and not only a failure.
SC_P=0; SC_F=0; SC_S=0
sc_res() {   # sc_res PASS|FAIL|INFO|SKIP key value
  case $1 in PASS) c=32; SC_P=$((SC_P+1));; FAIL) c=31; SC_F=$((SC_F+1));; SKIP) c=33; SC_S=$((SC_S+1));; *) c=36;; esac
  printf '\033[%sm%-4s\033[0m %s: %s\n' "$c" "$1" "$2" "$3"
  printf '%s %s: %s\n' "$1" "$2" "$3" >> "$SC_OUT"
}
sc_head() { printf '\n\033[1m%s\033[0m\n' "$1"; printf '\n== %s ==\n' "$1" >> "$SC_OUT"; }
sc_say() { printf '%s\n' "$1" | fold -s -w $(( ${COLS:-64} - 1 )); }   # whole words at 64 cells
sc_regs() { r=; for x in 0x2f 0x31 0x32 0x38 0x39 0x3a 0x3d 0x3f 0x40 0x41; do r="$r $x=$(pk_reg $x)"; done; echo "$r"; }

sc_route() {   # sc_route LABEL: the route and the pump against the jack, right now
  jack=$(pk_jack); mux=$(pk_mux); want=$(pk_want_route "$jack"); pumpv=$(pk_reg 0x3f)
  if [ -z "$mux" ]; then sc_res FAIL "route $1" "no Playback Mux control"; return 1; fi
  if [ "$mux" = "$want" ]; then sc_res PASS "route $1" "Playback Mux $mux, jack $jack, policy ${POCKETTE_ROUTE:-HP}"; ok=0
  else sc_res FAIL "route $1" "Playback Mux is $mux but the jack is $jack (wanted $want by the ${POCKETTE_ROUTE:-HP} policy)"; ok=1; fi
  if [ "$want" = SPK ]; then
    if pk_pump_on "$pumpv"; then sc_res PASS "charge pump $1" "AHP_CP $pumpv (bit 4 set, bit 3 clear)"
    elif [ -z "$pumpv" ]; then sc_res SKIP "charge pump $1" "no i2cget or no answer from the codec"
    else sc_res FAIL "charge pump $1" "AHP_CP $pumpv: the speaker will be silent"; ok=1; fi
  else sc_res INFO "charge pump $1" "AHP_CP $pumpv (the driver owns it on headphones)"; fi
  sc_res INFO "registers $1" "$(sc_regs)"
  return $ok
}

sc_tone() {   # sc_tone left|right|both: plays one tone and reads the registers while it plays and just after
  f=${PK_CUES:-/usr/share/pockette/cues}/tone-$1.wav
  [ -f "$f" ] || { sc_res SKIP "tone $1" "no $f"; return 1; }
  aplay -D "plughw:$CARD" -q "$f" 2>"$RUN/aplay.err" & ap=$!
  nap 0.4; during=$(pk_reg 0x3f); muxd=$(pk_mux)
  wait "$ap"; rc=$?; after=$(pk_reg 0x3f)
  [ "$rc" -eq 0 ] || { sc_res FAIL "tone $1 played" "aplay failed ($rc): $(head -c 100 "$RUN/aplay.err" 2>/dev/null | tr '\n' ' ')"; return 1; }
  sc_res INFO "tone $1 registers" "mux $muxd, AHP_CP $during while playing, $after after"
  return 0
}
sc_heard() {   # sc_heard WHAT: A = heard, B = not, Start = skip
  printf '  \033[7m A \033[0m heard   \033[7m B \033[0m not heard   \033[7m Start \033[0m skip\n'
  while :; do
    wait_key
    case $KEY in a) sc_res PASS "heard $1" "yes"; return 0;; b) sc_res FAIL "heard $1" "nothing heard"; return 1;; start) sc_res SKIP "heard $1" "skipped"; return 0;; esac
    [ "$EOF_SEEN" = 1 ] && return 1
  done
}
sc_tone_heard() { sc_say "Listen: $1 ($2 channel)"; sc_tone "$2" && sc_heard "$1 $2"; }

SC_MANUAL=0
sc_wait_jack() {   # sc_wait_jack in|out: waits up to 45 s for the jack to read it (the toast comes up meanwhile). A = "I did it" when the detect does not fire (it has not on the first
  _end=$(( $(now_cs) + 4500 )); SC_MANUAL=0   # unit: the pin never moved), B or Start gives the step up
  while [ "$(pk_jack)" != "$1" ]; do
    wait_key 1
    [ "$EOF_SEEN" = 1 ] && return 1
    case $KEY in a) SC_MANUAL=1; return 0;; b|start) return 1;; esac
    [ "$(now_cs)" -ge "$_end" ] && return 1
  done
  return 0
}
sc_follow() {   # the jack changed to $1: did the daemon follow by itself, and did it say so?
  before=$2
  nap 2
  if [ "$SC_MANUAL" = 1 ] && [ "$(pk_jack)" != "$1" ]; then
    sc_res FAIL "jack detect $1" "A was pressed but the card still reads $(pk_jack), the input $(pk_jack_input): the detect pin did not move"
    sc_route "after $1 (not detected)"; return 0
  fi
  if sc_route "after $1 by the daemon"; then :; else
    sc_res INFO "daemon" "pockette-hotplug did not set the route by itself; running pockette-sound apply by hand"
    pockette-sound apply >/dev/null 2>&1; nap 0.5
    sc_route "after $1 and a hand-run apply" && sc_res INFO "clue" "a hand-run apply fixes it: the follower is not running or not seeing the jack"
  fi
  want="Headphones removed"; [ "$1" = in ] && want="Headphones connected"
  if tail -n +"$((before+1))" "$EV" 2>/dev/null | grep -q "$want"; then sc_res PASS "toast $1" "'$want' is in the events file"
  else sc_res FAIL "toast $1" "no '$want' event: pockette-hotplug is not running or not seeing the jack"; fi
}
sc_events() { [ -r "$EV" ] && wc -l < "$EV" || echo 0; }

sc_now_cs() { awk '{ printf "%d", $1 * 100 }' "$R/proc/uptime" 2>/dev/null; }
# sc_rate_eff FRAMES CENTISECONDS: the rate those frames really played at, in Hz
sc_rate_eff() { awk -v f="$1" -v cs="$2" 'BEGIN { if (cs <= 0) print 0; else printf "%d", f * 100 / cs }'; }
# sc_rate: plays silence at 16, 44.1 and 48 kHz straight to the hardware (hw:, no resampling), 1 s and then 5 s at each rate, and divides the
# 4 s of frames between them by the difference in time, so the start-up of each play (about 0.1 s, more after a change of rate) cancels out.
# It shows the rate the I2S clock really gives: mainline let the I2S source run at 1200 MHz, twice the PX30's rating, and 48 kHz played at
# 20-41 kHz on a V30 and a V20 (Gizlet OS fc6640f; docs/R36S-AUDIO.md; kernel patch 0018 caps it). Silent: nothing is heard. Over 2 % off fails.
sc_play_cs() {   # sc_play_cs RATE SECONDS: plays that much silence, prints how long it took in centiseconds, or nothing when aplay failed
  _p0=$(sc_now_cs)
  head -c $(($1 * $2 * 4)) /dev/zero | ${PK_APLAY:-aplay} -D "hw:$CARD" -q -t raw -f S16_LE -c 2 -r "$1" 2>"$RUN/aplay.err" || return 1
  echo $(( $(sc_now_cs) - _p0 ))
}
sc_rate() {   # SC_RATES=none skips it (other tests of the sound check)
  [ "${SC_RATES:-}" = none ] && return 0
  _dk=$R/sys/kernel/debug
  [ -d "$_dk/clk" ] || mount -t debugfs debugfs "$_dk" 2>/dev/null
  for _r in ${SC_RATES:-16000 44100 48000}; do
    _a=$(sc_play_cs "$_r" 1) && _b=$(sc_play_cs "$_r" 5); _rc=$?
    _src=; [ -r "$_dk/clk/clk_i2s1_src/clk_rate" ] && read -r _src < "$_dk/clk/clk_i2s1_src/clk_rate"
    _src=${_src:+, clk_i2s1_src $((_src / 1000000)) MHz}
    if [ "$_rc" -ne 0 ] || [ -z "$_a" ] || [ -z "$_b" ]; then sc_res INFO "rate $_r" "aplay on hw:$CARD failed: $(head -c 100 "$RUN/aplay.err" 2>/dev/null | tr '\n' ' ')$_src"; continue; fi
    _e=$(sc_rate_eff $((_r * 4)) $((_b - _a))); _off=$(awk -v e="$_e" -v r="$_r" 'BEGIN { printf "%+.1f", (e - r) * 100 / r }')
    if awk -v o="$_off" 'BEGIN { exit !(o <= 2 && o >= -2) }'; then sc_res PASS "rate $_r" "plays at about $_e Hz ($_off %; start-up $(( _a - 100 )) cs)$_src"
    else sc_res FAIL "rate $_r" "plays at about $_e Hz ($_off %): wrong pitch, the I2S clock is off (start-up $(( _a - 100 )) cs)$_src"; fi
  done
}

sound_check() {
  _ud=$(pk_unit_dir)
  n=1; while [ -e "$_ud/sound-check-$n.txt" ]; do n=$((n+1)); done
  SC_OUT=$_ud/sound-check-$n.txt
  SC_P=0; SC_F=0; SC_S=0
  printf '# pockette sound check %s, kernel %s\n' "$n" "$(uname -r 2>/dev/null)" > "$SC_OUT"
  cls; sc_head "Sound check"
  sc_say "Plug and unplug headphones when asked. B or Start gives up a step."
  have amixer || { sc_res FAIL "amixer" "not installed"; return 1; }
  [ -e "$R/proc/asound/card$CARD" ] && sc_res PASS "sound card" "card $CARD present" || { sc_res FAIL "sound card" "no card $CARD"; return 1; }
  pockette-sound status 2>/dev/null | while IFS= read -r l; do printf 'INFO %s\n' "$l" >> "$SC_OUT"; done
  sc_say "First, 18 s of silence to time the sound clock."; sc_rate
  jc=$(pk_jack); ji=$(pk_jack_input)
  sc_res INFO "jack" "sound card says $jc, input device says $ji"
  [ "$jc" != unknown ] && [ "$ji" != unknown ] && [ "$jc" != "$ji" ] && sc_res FAIL "jack agree" "card $jc, input $ji: the detect polarity or wiring is wrong"
  pgrep -f pockette-hotplug >/dev/null 2>&1 && sc_res PASS "hotplug daemon" "running" || sc_res FAIL "hotplug daemon" "not running: nothing follows the jack"
  raw=$(pk_val 'name=Master Playback Volume'); raw=${raw%%,*}
  if [ -n "$raw" ] && [ "$raw" -le 190 ]; then sc_res PASS "volume" "Master $raw of 255 (capped at 190)"; else sc_res FAIL "volume" "Master ${raw:-unreadable}: above the cap or not readable"; fi
  sc_route "at start"
  SC_VOL0=$raw; SC_PLUGGED=0
  if [ -n "$raw" ] && [ "$raw" -lt 150 ]; then pockette-sound raw 150 >/dev/null; sc_res INFO "volume" "raised from $raw to 150 for this check (the first heard level was 130 to 145); put back at the end"; fi

  sc_head "1. Speaker"
  if [ "$jc" = in ]; then
    sc_say "Take the headphones OUT."; ev0=$(sc_events)
    sc_wait_jack out && sc_follow out "$ev0" || sc_res SKIP "speaker step" "headphones not removed"
  fi
  if [ "$(pk_jack)" != in ]; then
    sc_tone_heard "speaker" left
    # the speaker is wired to the LEFT channel only (on a unit, both kernels, every setting): the right tone is a fact to record, not a check
    sc_say "Listen: speaker (right channel). It is expected to be silent: the speaker plays the left channel only."
    if sc_tone right; then
      printf '  \033[7m A \033[0m heard   \033[7m B \033[0m not heard\n'; wait_key
      case $KEY in a) sc_res INFO "speaker right" "heard: were earphones plugged in? the speaker alone plays the left channel only";; *) sc_res INFO "speaker right" "silent, as expected (left-only speaker; the default sound device mixes to mono)";; esac
    fi
    sc_tone_heard "speaker" both
    sc_route "after the tones"
  fi

  sc_head "2. Volume keys"
  r0=$(pk_val 'name=Master Playback Volume'); r0=${r0%%,*}
  if [ -n "$r0" ] && [ "$r0" -ge 190 ]; then sc_say "A tone plays; press VOLUME DOWN during it (8 s): the volume is at its top."
  elif [ -n "$r0" ] && [ "$r0" -le 0 ]; then sc_say "A tone plays; press VOLUME UP during it (8 s): the volume is at its bottom."
  else sc_say "A tone plays; press VOLUME UP or DOWN during it (8 s)."; fi
  ev0=$(sc_events)
  # the tone repeats for the whole window, so "during it" is true (it played once, then the 8 s began: 2026-12-13)
  : > "$RUN/sc-tone-on"
  ( while [ -e "$RUN/sc-tone-on" ]; do aplay -D "plughw:$CARD" -q "${PK_CUES:-/usr/share/pockette/cues}/tone-both.wav" 2>/dev/null || break; sleep 0.3; done ) >/dev/null 2>&1 & tl=$!
  _end=$(( $(now_cs) + 800 )); r1=$r0
  while [ "$r1" = "$r0" ] && [ "$(now_cs)" -lt "$_end" ]; do wait_key 1; [ "$EOF_SEEN" = 1 ] && break; r1=$(pk_val 'name=Master Playback Volume'); r1=${r1%%,*}; done
  rm -f "$RUN/sc-tone-on"; wait "$tl" 2>/dev/null
  # what the follower saw in the window, so a FAIL says whether any key press reached it
  sc_res INFO "volume events" "$(tail -n +"$((ev0+1))" "$EV" 2>/dev/null | grep -c "${TAB}Volume ") 'Volume' events in the window; Master ${r0:-?} then ${r1:-?}"
  if [ "$r1" != "$r0" ]; then
    sc_res PASS "volume keys" "Master $r0 -> $r1"
    nap 1.5; tail -n +"$((ev0+1))" "$EV" 2>/dev/null | grep -q '^[0-9]*'"$TAB"'info'"$TAB"'Volume ' && sc_res PASS "volume toast" "Volume NN% is in the events file" || sc_res FAIL "volume toast" "no Volume event"
    pockette-sound volume save
  else sc_res FAIL "volume keys" "Master stayed at $r0: no key pressed in the 8 s, or the keys are not reaching pockette-hotplug"; fi

  sc_head "3. Headphones in"
  sc_say "Plug the headphones IN fully, then press A (A is needed only if it is not noticed by itself)."; ev0=$(sc_events)
  SC_PLUGGED=0
  if sc_wait_jack in; then
    SC_PLUGGED=1
    sc_follow in "$ev0"
    sc_tone_heard "headphones" left; sc_tone_heard "headphones" right
    sc_say "Is the SPEAKER silent while the headphones are in? A yes  B no"
    wait_key; case $KEY in a) sc_res PASS "speaker silent with headphones" "yes";; b) sc_res FAIL "speaker silent with headphones" "the speaker still plays";; *) sc_res SKIP "speaker silent with headphones" "skipped";; esac
    sc_say "Did you hear a pop or click when you plugged them in? A yes  B no"
    wait_key; case $KEY in a) sc_res FAIL "pop on plug in" "a pop was heard";; b) sc_res PASS "pop on plug in" "none";; *) sc_res SKIP "pop on plug in" "skipped";; esac
  else sc_res SKIP "headphones step" "headphones not plugged in"; fi

  sc_head "4. Headphones out, the speaker again"
  if [ "$(pk_jack)" = in ] || [ "$SC_PLUGGED" = 1 ]; then
    sc_say "Take the headphones OUT, then press A."; ev0=$(sc_events)
    if sc_wait_jack out; then
      sc_follow out "$ev0"
      sc_tone_heard "speaker after the toggle" both
      sc_route "after the second tone"
    else sc_res SKIP "toggle back" "headphones not removed"; fi
  else sc_res SKIP "toggle back" "no headphones were plugged in"; fi
  [ -n "$SC_VOL0" ] && pockette-sound raw "$SC_VOL0" >/dev/null

  sc_head "Kernel log (audio, jack, USB)"
  dmesg 2>/dev/null | grep -i -E 'rk817|jack|headphone|hp-det|snd|asoc|usb [0-9]|audio|i2s' | tail -n 25 | while IFS= read -r l; do printf 'INFO dmesg: %s\n' "$l" >> "$SC_OUT"; done
  sc_res INFO "kernel log" "the last 25 matching lines are in the file"
  sc_head "Summary"
  sc_res INFO "summary" "$SC_P PASS, $SC_F FAIL, $SC_S SKIP; written to $SC_OUT"
  printf 'end\n' >> "$SC_OUT"
  sync
  if [ "$SC_F" -eq 0 ]; then pockette-cue 'done'; else pockette-cue error; fi
  return "$SC_F"
}

# ---- the output test and the jack watch (2026-12-07, after the first unit run: nothing heard, no jack change seen) -------------------
sc_open() {   # sc_open NAME: the result file, boot-drive/pockette-spike/NAME-N.txt
  _ud=$(pk_unit_dir)
  n=1; while [ -e "$_ud/$1-$n.txt" ]; do n=$((n+1)); done
  SC_OUT=$_ud/$1-$n.txt
  SC_P=0; SC_F=0; SC_S=0
  printf '# pockette %s %s, kernel %s\n' "$1" "$n" "$(uname -r 2>/dev/null)" > "$SC_OUT"
}
# A loud ramp on a FORCED route, so neither the jack detect nor a too-quiet tone can hide the output. SPK: Master 170 up to 215 (the level at which the
# speaker was last heard on this board, with a louder tone); HP: 130 up to 190, and hold the headphones AWAY from your ears. The volume is put back.
sc_output_test() {   # sc_output_test SPK|HP
  route=$1
  if [ "$route" = HP ]; then lo=130; hi=190; else lo=170; hi=215; fi
  sc_open "output-test-$route"
  cls; sc_head "Output test: $route, forced"
  sc_say "The route is forced; the jack is ignored."
  [ "$route" = HP ] && sc_say "Plug the headphones in, but hold them AWAY from your ears."
  sc_say "A tone plays at rising volume. Press A the moment you hear it."
  orig=$(pk_val 'name=Master Playback Volume'); orig=${orig%%,*}
  pockette-sound force "$route" >/dev/null 2>&1
  sc_res INFO "forced route" "mux $(pk_mux), AHP_CP $(pk_reg 0x3f), jack card $(pk_jack) input $(pk_jack_input)"
  v=$lo; heard=0
  while [ "$v" -le "$hi" ]; do
    pockette-sound raw "$v" >/dev/null
    sc_say "Master $v of 255 (about -$(( (255 - v) * 375 / 1000 )) dB)"
    f=${PK_CUES:-/usr/share/pockette/cues}/tone-loud.wav
    aplay -D "plughw:$CARD" -q "$f" 2>"$RUN/aplay.err" & ap=$!
    nap 0.5; during=$(sc_regs); wait "$ap"; rc=$?
    [ "$rc" -eq 0 ] || { sc_res FAIL "aplay" "failed ($rc): $(head -c 100 "$RUN/aplay.err" 2>/dev/null | tr '\n' ' ')"; break; }
    sc_res INFO "registers at $v" "$during"
    sc_say "Heard? A yes   B no (louder)   Start stop"
    wait_key
    case $KEY in a) heard=$v; break;; start) break;; esac
    [ "$EOF_SEEN" = 1 ] && break
    v=$((v + 15))
  done
  [ -n "$orig" ] && pockette-sound raw "$orig" >/dev/null
  pockette-sound apply >/dev/null 2>&1       # the route follows the jack again
  if [ "$heard" -gt 0 ]; then sc_res PASS "$route audible" "heard at Master $heard (the soft check tone at Master 170 was too quiet if this is above 170)"
  else sc_res FAIL "$route audible" "nothing heard up to Master $hi: look at the registers above; the pump, route and level are not the cause"; fi
  sc_res INFO "summary" "written to $SC_OUT"; printf 'end\n' >> "$SC_OUT"; sync
  [ "$heard" -gt 0 ] && return 0 || return 1
}

# Plug and unplug while this shows the headphone-detect pin (GPIO2_C6, gpio-86), the sound card's jack control, the input switch, the route and the pump,
# one line for every change, saved. X forces the headphone route, Y the speaker, A back to the jack. It answers: does the pin move, does the kernel see it.
sc_jackwatch() {
  sc_open jack-watch
  [ -d "$R/sys/kernel/debug/regmap" ] || mount -t debugfs none "$R/sys/kernel/debug" 2>/dev/null
  cls; sc_head "Jack watch"
  sc_say "Plug and unplug the 3.5 mm headphones. One line a change."
  sc_say "X force headphone route   Y force speaker   A follow the jack   B back"
  last=; changes=0
  while :; do
    pin=$(grep -E 'gpio-86 ' "$R/sys/kernel/debug/gpio" 2>/dev/null | sed -n 's/.*) *\(in\|out\) *\(hi\|lo\).*/\1 \2/p' | head -n 1)
    line="pin ${pin:-unreadable} | card $(pk_jack) | input $(pk_jack_input) | mux $(pk_mux) | AHP_CP $(pk_reg 0x3f)"
    if [ "$line" != "$last" ]; then
      read -r up _ < "$R/proc/uptime" 2>/dev/null
      sc_res INFO "t=${up}s" "$line"; last=$line; changes=$((changes+1))
    fi
    wait_key 1
    [ "$EOF_SEEN" = 1 ] && break
    case $KEY in
      x) pockette-sound force HP >/dev/null 2>&1; sc_say "forced: headphone route" ;;
      y) pockette-sound force SPK >/dev/null 2>&1; sc_say "forced: speaker route" ;;
      a) pockette-sound force auto >/dev/null 2>&1; sc_say "following the jack" ;;
      b|start) break ;;
    esac
  done
  sc_res INFO "summary" "$changes lines; the pin never changed if there is only one pin line"
  printf 'end\n' >> "$SC_OUT"; sync
}

# The speaker lab (2026-12-07). The first unit run: the route, the pump (AHP_CP 0x11) and the level were right and the speaker stayed silent up to Master 215,
# while the stock kernel's capture of a WORKING speaker also has AHP_CFG0 (0x3d) = 0x80, the headphone stages ON, where ours has 0xe0 (OFF). The earlier live
# experiment that first made the speaker sound turned on 0x3d AND 0x3f together; "the pump alone is enough" was read from a codec already warmed by those writes.
# So: play a 6 s tone on the forced speaker route and, while it plays, write the stock values in steps, asking each time. RAM only; the original values
# are written back at the end and a reboot restores everything.
sc_wr() { i2cset -f -y "$I2C_BUS" "$I2C_ADDR" "$1" "$2" 2>/dev/null; }
sc_reg_lab() {   # sc_reg_lab NAME ROUTE TONEFILE QUESTION "step;step;..." where a step is "label:reg val reg val"
  L_NAME=$1; L_ROUTE=$2; L_TONE=$3; L_Q=$4; L_STEPS=$5   # `set --` below would overwrite the arguments
  sc_open "$L_NAME"
  cls; sc_head "$L_NAME"
  have i2cset || { sc_res FAIL "i2cset" "not installed"; return 1; }
  sc_say "A long tone plays at Master 190 ($L_Q)."
  sc_say "Press A as soon as it is right, B for not yet (next step), Start to stop."
  orig=$(pk_val 'name=Master Playback Volume'); orig=${orig%%,*}
  pockette-sound force "$L_ROUTE" >/dev/null 2>&1; pockette-sound raw 190 >/dev/null
  o2f=$(pk_reg 0x2f); o38=$(pk_reg 0x38); o3d=$(pk_reg 0x3d); o40=$(pk_reg 0x40); o41=$(pk_reg 0x41)
  sc_res INFO "start" "$(sc_regs)"
  f=${PK_CUES:-/usr/share/pockette/cues}/$L_TONE
  found=; OLDIFS=$IFS; IFS=';'
  for v in $L_STEPS; do
    IFS=$OLDIFS
    label=${v%%:*}; regs=${v#*:}
    sc_say "Step $label"
    aplay -D "plughw:$CARD" -q "$f" 2>"$RUN/aplay.err" & ap=$!
    nap 0.8
    set -- $regs; while [ $# -ge 2 ]; do sc_wr "$1" "$2"; shift 2; done
    sc_res INFO "regs step ${label%% *}" "$(sc_regs)"
    wait_key
    kill "$ap" 2>/dev/null; wait "$ap" 2>/dev/null
    case $KEY in
      a) sc_res PASS "$L_Q" "step $label"; found=$label; break ;;
      start) sc_res SKIP "$L_NAME" "stopped"; break ;;
      *) sc_res FAIL "not yet at step" "$label" ;;
    esac
    [ "$EOF_SEEN" = 1 ] && break
    IFS=';'
  done
  IFS=$OLDIFS
  [ -n "$o3d" ] && sc_wr 0x3d "$o3d"; [ -n "$o2f" ] && sc_wr 0x2f "$o2f"; [ -n "$o38" ] && sc_wr 0x38 "$o38"; [ -n "$o40" ] && sc_wr 0x40 "$o40"; [ -n "$o41" ] && sc_wr 0x41 "$o41"
  [ -n "$orig" ] && pockette-sound raw "$orig" >/dev/null
  pockette-sound apply >/dev/null 2>&1
  [ -n "$found" ] && sc_res INFO "result" "right at step $found: those registers are the fix" || sc_res FAIL "result" "no step worked: it is not the registers tried here"
  printf 'end\n' >> "$SC_OUT"; sync
  [ -n "$found" ]
}
sc_speaker_lab() {
  sc_reg_lab speaker-lab SPK tone-long.wav "the speaker sounds" "0 as it is:;1 headphone stage on (0x3d=0x80):0x3d 0x80;2 and every DAC on (0x2f=0x00):0x3d 0x80 0x2f 0x00;3 and the DAC mute register as stock (0x38=0x10):0x3d 0x80 0x2f 0x00 0x38 0x10;4 and the mute ramp as stock (0x40=0xa5):0x3d 0x80 0x2f 0x00 0x38 0x10 0x40 0xa5"
}
# The right earphone was silent on the HP route (2026-12-07, the maintainer: only the left was heard in the earphones). On HP the driver leaves 0x2f = 0x04 where the stock
# kernel has 0x00 (every DAC on), and 0x2f = 0x00 is what made the speaker sound in the speaker lab. A RIGHT-only tone plays; plug the earphones in first.
sc_channel_lab() {
  sc_reg_lab channel-lab HP tone-right-long.wav "the right earphone sounds" "0 as it is:;1 every DAC on (0x2f=0x00):0x2f 0x00;2 and the DAC mute register as stock (0x38=0x10):0x2f 0x00 0x38 0x10;3 and the mute ramp and class-D as stock (0x40=0xa5, 0x41=0x4c):0x2f 0x00 0x38 0x10 0x40 0xa5 0x41 0x4c"
}

# Which GPIO moves when headphones go in? Reads every line in the kernel's GPIO list three times (nothing in, in, out again) and shows what changed.
# The detect pin the device tree names (gpio-86) stayed high with headphones in on the first run; a different pin, or none, would show here.
sc_gpio_snap() { grep -E '^ *gpio-[0-9]+' "$R/sys/kernel/debug/gpio" 2>/dev/null | sed 's/  */ /g' | sort; }
sc_pinscan() {
  sc_open pin-scan
  [ -d "$R/sys/kernel/debug/regmap" ] || mount -t debugfs none "$R/sys/kernel/debug" 2>/dev/null
  cls; sc_head "Jack pin scan"
  sc_gpio_snap > "$RUN/gpio-a"
  [ -s "$RUN/gpio-a" ] || { sc_res FAIL "gpio list" "/sys/kernel/debug/gpio is empty or not readable"; printf 'end\n' >> "$SC_OUT"; return 1; }
  sc_res INFO "lines" "$(wc -l < "$RUN/gpio-a") GPIO lines read; headphones must be OUT now"
  sc_say "Plug the headphones IN fully, then press A."
  wait_key; [ "$EOF_SEEN" = 1 ] && return 1
  nap 1; sc_gpio_snap > "$RUN/gpio-b"
  sc_say "Now take them OUT, then press A."
  wait_key; nap 1; sc_gpio_snap > "$RUN/gpio-c"
  diff "$RUN/gpio-a" "$RUN/gpio-b" | grep '^[<>]' | while IFS= read -r l; do printf 'INFO in: %s\n' "$l" >> "$SC_OUT"; printf 'in:  %s\n' "$l"; done
  diff "$RUN/gpio-b" "$RUN/gpio-c" | grep '^[<>]' | while IFS= read -r l; do printf 'INFO out: %s\n' "$l" >> "$SC_OUT"; printf 'out: %s\n' "$l"; done
  if diff "$RUN/gpio-a" "$RUN/gpio-b" >/dev/null; then sc_res FAIL "pin scan" "no GPIO line changed when the headphones went in: the detect is not a GPIO the kernel lists (or the plug was not seated)"
  else sc_res INFO "pin scan" "the lines above changed; a line that changed in and changed back out is the detect pin"; fi
  printf 'end\n' >> "$SC_OUT"; sync
}
