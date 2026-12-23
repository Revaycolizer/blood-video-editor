#!/bin/bash
# Sourced by win_safe.sh. win_close ends the own window and everything it started, in this order: (1) a graceful close of
# the own window id, so App.close aborts the children and removes the `.part`; (2) CONT then TERM for the CHILDREN of the
# own PID only (pgrep -P, the list taken before step 1, so a stopped ffmpeg is never left; a child only counts while its
# name is one of the app's helpers); (3) the own PID. Never pkill, never -f, never a process of someone else.
WIN_HELPERS="ffmpeg ffprobe zenity xdg-open"
win_wm_close() { [ -n "$WIN_ID" ] && DISPLAY="$WIN_DISPLAY" wmctrl -ic "$WIN_ID" 2>/dev/null; }

_win_wait_gone() { local i; for i in $(seq 1 "$2"); do kill -0 "$1" 2>/dev/null || return 0; sleep 0.2; done; kill -0 "$1" 2>/dev/null && return 1; return 0; }

_win_kids() { # alive helper children of $1 among the pids given before: prints them
  local k n; shift
  for k in "$@"; do n=$(ps -o comm= -p "$k" 2>/dev/null); case " $WIN_HELPERS " in *" $n "*) echo "$k";; esac; done
}

win_close() { # idempotent
  [ -n "$WIN_PID" ] || return 0
  local pid="$WIN_PID" kids k
  kids=$(pgrep -P "$pid" 2>/dev/null | tr '\n' ' ')
  win_wm_close; _win_wait_gone "$pid" 10
  for k in $(_win_kids "$pid" $kids); do kill -CONT "$k" 2>/dev/null; kill -TERM "$k" 2>/dev/null; done
  if kill -0 "$pid" 2>/dev/null; then
    kill -CONT "$pid" 2>/dev/null; kill "$pid" 2>/dev/null
    _win_wait_gone "$pid" 10 || kill -9 "$pid" 2>/dev/null
  fi
  wait "$pid" 2>/dev/null
  WIN_PID=""; WIN_ID=""; return 0
}
