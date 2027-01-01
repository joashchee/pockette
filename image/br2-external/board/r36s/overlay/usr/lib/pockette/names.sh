# The name a person reads for an app (docs/APPS.md, "An app's printed name"); its package, program and data folder keep their own. Sourced, never run.
#   pk_app_title NAME   NAME is a package's name (without r36s-) or a data folder's
# A package says its own in usr/share/pockette/name (one line). Without one: the NTT programs are NTT- and the word (the maintainer's rule,
# 2026-12-25), a few others as their makers write them, any other by its package name.
pk_app_title() {
  _ta=${POCKETTE_APPS:-$R/data/apps}/$1/usr/share/pockette/name; _tn=
  case $1 in ''|*/*) ;; *) [ -r "$_ta" ] && { IFS= read -r _tn < "$_ta" || :; } ;; esac
  # a name goes into lists and messages: plain letters only, or it is not used
  case $_tn in ''|*[!A-Za-z0-9\ .+-]*|' '*) ;; *) [ ${#_tn} -le 24 ] && { printf '%s\n' "$_tn"; return 0; } ;; esac
  case $1 in
    NTTFiles|nttfiles) echo "NTT-Files" ;;
    ntttrack) echo "NTT-Tracker" ;;
    fm1ntt) echo "FM1-NTT" ;; ambientt) echo "AmbieNTT" ;; tinyntt) echo "TinyNTT" ;;
    klamansi) echo "KlamANSI" ;; musicue) echo "MusiCue" ;; playfont) echo "PlayFont" ;; hydrolik) echo "Hydrolik" ;;
    nttplay|nttview) echo "$1" ;;   # command names, not app names
    ntt[a-z]*) _tw=${1#ntt}; _tl=${_tw#?}; printf 'NTT-%s%s\n' "$(printf '%s' "${_tw%"$_tl"}" | tr a-z A-Z)" "$_tl" ;;
    *) printf '%s\n' "$1" ;;
  esac
}
pk_have_app() { [ -x "$R/usr/bin/$1" ] || pockette-apps bin "$1" >/dev/null 2>&1; }   # in the image, or added from a card
