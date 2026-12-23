#!/bin/bash
# Shared by shot_g1.sh / shot_g2.sh (source it after tools/m4_export.sh): pick PATH presses Open in the own window,
# finds the own zenity child and its window (own PID only), types PATH into it and presses Enter. UI-SAFE.
pick() { # PATH: press Open, find the own zenity child and its window, type PATH, Enter
  local z="" zid="" c i; win_click 953 20
  for i in $(seq 1 50); do z=$(pgrep -P "$WIN_PID" -x zenity | head -1); [ -n "$z" ] && break; sleep 0.2; done
  [ -n "$z" ] || { echo "zenity: NOT FOUND under pid $WIN_PID"; return 1; }
  for i in $(seq 1 50); do for c in $(DISPLAY="$WIN_DISPLAY" xdotool search --pid "$z" 2>/dev/null); do
      DISPLAY="$WIN_DISPLAY" xwininfo -id "$c" 2>/dev/null | grep -q IsViewable || continue
      [ "$(DISPLAY="$WIN_DISPLAY" xwininfo -id "$c" | awk '/Width:/{print $2}')" -gt 50 ] && { zid=$c; break; }
    done; [ -n "$zid" ] && break; sleep 0.2; done
  echo "zenity pid=$z window=$zid"; sleep 1
  # GTK ignores synthetic (--window) key events: activate the own zenity window by id and type only while it has the focus
  DISPLAY="$WIN_DISPLAY" xdotool windowactivate "$zid"; sleep 0.5
  X() { [ "$(DISPLAY="$WIN_DISPLAY" xdotool getwindowfocus)" = "$zid" ] || { echo "zenity not focused: no keys sent"; return 1; }
    DISPLAY="$WIN_DISPLAY" xdotool "$@"; }
  X key ctrl+l || return 1; sleep 0.4; X type --delay 150 "$1" || return 1; sleep 0.4; X key Return || return 1; sleep 3
  echo "zenity left: [$(pgrep -P "$WIN_PID" -x zenity | tr '\n' ' ')]"
}
