# Where an app's data is, the data card first and one place only (docs/DATA-CARD.md, "Moving an app's data"; r3i6nos's rule and words,
# its theme/r3i6nos_appdata.h). Sourced after common.sh and games.sh, never run. pockette-appdata decides and moves (it needs python3,
# so it is the graphics image that has it); the menu asks with appdata_ask, and the run scripts take the folder from pk_app_dir.
export R3I6NOS_CARDS_FILE="$RUN/cards" R3I6NOS_APPDATA_STATE="$R/boot/pockette/appdata" R3I6NOS_POWER_SUPPLY="$R/sys/class/power_supply"
# nttplay plays MIDI with as many voices as it can (its own default is 64, which cuts notes short in dense songs). The same engine and SoundFont
# played 240 voices at 2.19x real time on a unit (NTT Tracker's report, 2026-12-19). A caller that sets its own number keeps it.
export NTTPLAY_VOICES="${NTTPLAY_VOICES:-256}"
PK_APPDATA=${PK_APPDATA:-pockette-appdata}
pk_appdata_have() { have "$PK_APPDATA" && have python3; }

# pk_app_dir NAME: the folder NAME's data is in now. Never asks and never moves; made if missing, /tmp when no card can be written.
pk_app_dir() {
  _ad=
  pk_appdata_have && _ad=$("$PK_APPDATA" path "$1" 2>/dev/null)
  if [ -z "$_ad" ]; then
    if pk_card_open "$ROMS2" && pk_writable "$ROMS2"; then _ad=$ROMS2/$1; else _ad=$ROMS/$1; fi
  fi
  { mkdir -p "$_ad" 2>/dev/null && pk_writable "$_ad"; } || { _ad=/tmp/pockette-$1; mkdir -p "$_ad"; }
  echo "$_ad"
}
