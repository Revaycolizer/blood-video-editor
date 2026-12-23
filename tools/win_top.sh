#!/bin/bash
# Sourced by win_safe.sh. _win_top: the own window (WIN_ID) must be viewable and not covered before a capture, click
# or drag. It re-reads the geometry, raises ONLY the own window by id, then walks the WM's stacking list
# (`_NET_CLIENT_LIST_STACKING`, ids only, bottom to top; nothing of other windows is printed) and refuses (return 2)
# when a viewable window above it overlaps its rectangle. Without that list the focus must be the own window.
_win_state() { DISPLAY="$WIN_DISPLAY" xwininfo -id "$1" 2>/dev/null | awk '/Map State:/{print $3}'; }

_win_top() {
  [ -n "$WIN_ID" ] || return 2
  win_geom || return 2
  [ "$(_win_state "$WIN_ID")" = IsViewable ] || { echo "win_top: own window not viewable, refused" >&2; return 2; }
  # own id only: raise, then activate (a plain raise is ignored by the WM while another app holds the focus)
  DISPLAY="$WIN_DISPLAY" xdotool windowraise "$WIN_ID" 2>/dev/null; DISPLAY="$WIN_DISPLAY" xdotool windowactivate "$WIN_ID" 2>/dev/null; sleep 0.25
  local ids id seen=0 me=$((WIN_ID)) o ox oy ow oh
  ids=$(DISPLAY="$WIN_DISPLAY" xprop -root _NET_CLIENT_LIST_STACKING 2>/dev/null | sed -n 's/.*# //p' | tr -d ',')
  for id in $ids; do
    if [ $((id)) = "$me" ]; then seen=1; continue; fi
    [ "$seen" = 1 ] || continue
    [ "$(_win_state "$id")" = IsViewable ] || continue
    o=$(DISPLAY="$WIN_DISPLAY" xwininfo -id "$id" 2>/dev/null)
    ox=$(echo "$o" | awk '/Absolute upper-left X:/{print $4}'); oy=$(echo "$o" | awk '/Absolute upper-left Y:/{print $4}')
    ow=$(echo "$o" | awk '/Width:/{print $2}'); oh=$(echo "$o" | awk '/Height:/{print $2}')
    if [ "${ox:-0}" -lt $((WIN_X + WIN_W)) ] && [ $((${ox:-0} + ${ow:-0})) -gt "$WIN_X" ] \
      && [ "${oy:-0}" -lt $((WIN_Y + WIN_H)) ] && [ $((${oy:-0} + ${oh:-0})) -gt "$WIN_Y" ]; then
      echo "win_top: a window above the own one overlaps it (covered), refused" >&2; return 2
    fi
  done
  [ "$seen" = 1 ] && return 0
  [ "$(DISPLAY="$WIN_DISPLAY" xdotool getwindowfocus 2>/dev/null)" = "$WIN_ID" ] && return 0
  echo "win_top: cannot verify the own window is on top (no stacking list, no focus), refused" >&2; return 2
}
