# The battery calibration (docs/CLOCK-AND-BATTERY.md): the fuel gauge's capacity figure is a guess, so while the unit runs on its battery the
# current is added up and set against how far the charge fell. Sourced by pockette-hotplug, which calls pk_gauge_poll at every look at the battery
# (reads only, no process). A window starts when the reported percent changes, ends at the first change after it has fallen by PK_GAUGE_WIN
# percent (10), and is written by `pockette-battery calib`. Any charger, sleep, stall or missing current throws the window away, so only an
# unbroken discharge counts: the capacity it gives is measured at the load that window had, which the log keeps.
G_P0=; G_Q=0; G_T0=; G_PREV=; G_LASTCS=
g_reset() { G_P0=; G_Q=0; G_T0=; }
pk_gauge_poll() {   # pk_gauge_poll PERCENT STATUS CURRENT_UA
  _gp=$1; _gs=$2; _gc=${3#-}; _gn=$(pk_cs)
  case $_gp in ''|*[!0-9]*) return 0 ;; esac
  _gdt=0; [ -n "$G_LASTCS" ] && _gdt=$((_gn - G_LASTCS)); G_LASTCS=$_gn
  case $_gc in ''|*[!0-9]*) g_reset; G_PREV=$_gp; return 0 ;; esac
  if [ "$_gs" != Discharging ] || [ "$_gdt" -gt "${PK_GAUGE_MAXGAP:-3000}" ] || [ -e "$RUN/sleep-guard" ]; then g_reset; G_PREV=$_gp; return 0; fi
  [ -n "$G_P0" ] && G_Q=$((G_Q + _gc * _gdt / 100))   # microamps times seconds
  if [ -n "$G_PREV" ] && [ "$_gp" != "$G_PREV" ]; then
    if [ "$_gp" -gt "$G_PREV" ]; then g_reset; G_P0=$_gp; G_T0=$_gn      # the gauge corrected itself upward: start again from here
    elif [ -z "$G_P0" ]; then G_P0=$_gp; G_Q=0; G_T0=$_gn
    elif [ $((G_P0 - _gp)) -ge "${PK_GAUGE_WIN:-10}" ]; then
      pockette-battery calib "$G_P0" "$_gp" $(( (_gn - G_T0) / 100 )) "$G_Q" >/dev/null 2>&1
      G_P0=$_gp; G_Q=0; G_T0=$_gn
    fi
  fi
  G_PREV=$_gp
}
