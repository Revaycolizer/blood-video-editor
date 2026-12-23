#!/bin/bash
# Window-safety harness. Source it (`. tools/win_safe.sh`) from any script that opens a window; `bash tools/win_safe.sh selftest`
# runs it alone (the covered-window check: `bash tools/win_top_test.sh`). Everything works on the window this file started (own PID, own window id); coordinates are
# window-relative and refused (return 2, no xdotool call) outside 0..W, 0..H. No full-screen capture, no wmctrl listing.
WIN_DISPLAY="${WIN_DISPLAY:-:1}"
. "$(dirname "${BASH_SOURCE[0]}")/win_top.sh"
WIN_PID=""; WIN_ID=""; WIN_X=0; WIN_Y=0; WIN_W=0; WIN_H=0

win_start() {
  DISPLAY="$WIN_DISPLAY" nice -n 19 taskset -c 0-2,6-8 "$@" >/dev/null 2>&1 &
  WIN_PID=$!
  trap win_close EXIT INT TERM
  local i id w
  for i in $(seq 1 100); do
    kill -0 "$WIN_PID" 2>/dev/null || { echo "win_start: process exited" >&2; return 1; }
    for id in $(DISPLAY="$WIN_DISPLAY" xdotool search --pid "$WIN_PID" 2>/dev/null); do
      w=$(DISPLAY="$WIN_DISPLAY" xwininfo -id "$id" 2>/dev/null | awk '/Width:/{print $2}')
      if [ "${w:-0}" -gt 50 ]; then WIN_ID=$id; win_geom; return 0; fi
    done
    sleep 0.1
  done
  echo "win_start: no window within 10 s" >&2; win_close; return 1
}

win_geom() {
  local o
  o=$(DISPLAY="$WIN_DISPLAY" xwininfo -id "$WIN_ID" 2>/dev/null) || return 1
  WIN_X=$(echo "$o" | awk '/Absolute upper-left X:/{print $4}')
  WIN_Y=$(echo "$o" | awk '/Absolute upper-left Y:/{print $4}')
  WIN_W=$(echo "$o" | awk '/Width:/{print $2}')
  WIN_H=$(echo "$o" | awk '/Height:/{print $2}')
}

_win_in() { # every x y pair must be inside the own window
  [ -n "$WIN_ID" ] || return 2
  while [ $# -ge 2 ]; do
    [ "$1" -ge 0 ] && [ "$1" -le "$WIN_W" ] && [ "$2" -ge 0 ] && [ "$2" -le "$WIN_H" ] || return 2
    shift 2
  done
}

win_move() { _win_in "$1" "$2" || return 2; DISPLAY="$WIN_DISPLAY" xdotool mousemove $((WIN_X + $1)) $((WIN_Y + $2)); }
win_click() {
  _win_top || return 2
  win_move "$1" "$2" || return 2
  local w; w=$(DISPLAY="$WIN_DISPLAY" xdotool getmouselocation --shell | sed -n 's/^WINDOW=//p')
  [ "$w" = "$WIN_ID" ] || { echo "win_click: pointer not over own window (covered?), no click" >&2; return 3; }
  DISPLAY="$WIN_DISPLAY" xdotool click 1
}
win_drag() { # x0 y0 x1 y1 steps
  _win_top || return 2
  _win_in "$1" "$2" "$3" "$4" || return 2
  local n=${5:-5} i
  win_move "$1" "$2"; DISPLAY="$WIN_DISPLAY" xdotool mousedown 1
  for i in $(seq 1 "$n"); do win_move $(($1 + ($3 - $1) * i / n)) $(($2 + ($4 - $2) * i / n)); sleep 0.05; done
  DISPLAY="$WIN_DISPLAY" xdotool mouseup 1
}
win_key() { [ -n "$WIN_ID" ] && DISPLAY="$WIN_DISPLAY" xdotool key --window "$WIN_ID" "$1"; }
win_resize() { [ -n "$WIN_ID" ] && [ "$1" -ge 100 ] && [ "$2" -ge 100 ] && DISPLAY="$WIN_DISPLAY" xdotool windowsize "$WIN_ID" "$1" "$2" && sleep 2 && win_geom; }  # own window only
win_shot() { _win_top || return 2; DISPLAY="$WIN_DISPLAY" import -window "$WIN_ID" "$1"; }
win_name_of_pid() { local id; id=$(DISPLAY="$WIN_DISPLAY" xdotool search --pid "$1" 2>/dev/null | head -1); [ -n "$id" ] && DISPLAY="$WIN_DISPLAY" xdotool getwindowname "$id"; }
win_wm_close() { [ -n "$WIN_ID" ] && DISPLAY="$WIN_DISPLAY" wmctrl -ic "$WIN_ID"; }

win_close() { # idempotent: kill own PID only
  [ -n "$WIN_PID" ] || return 0
  kill "$WIN_PID" 2>/dev/null
  local i; for i in 1 2 3 4 5 6 7 8 9 10; do kill -0 "$WIN_PID" 2>/dev/null || break; sleep 0.2; done
  kill -9 "$WIN_PID" 2>/dev/null; wait "$WIN_PID" 2>/dev/null
  WIN_PID=""; WIN_ID=""; return 0
}

win_selftest() { # builds nothing; needs scratch/tmp/ui5 (tools/ui-build.sh spike/ui5 ui5.main <out>)
  local bin="$HOME/pipeline/blood-video-editor/scratch/tmp/ui5" m0 m1 f pid
  cd "$HOME/pipeline/blood-video-editor" || return 1
  win_start "$bin" || { echo "FAIL start"; return 1; }
  pid=$WIN_PID
  [ -n "$WIN_ID" ] && [ "$WIN_W" -gt 0 ] && [ "$WIN_H" -gt 0 ] && echo "PASS geometry ${WIN_W}x${WIN_H} at ${WIN_X},${WIN_Y}" || echo "FAIL geometry"
  m0=$(DISPLAY="$WIN_DISPLAY" xdotool getmouselocation); win_click $((WIN_W + 50)) 10; local rc=$?
  m1=$(DISPLAY="$WIN_DISPLAY" xdotool getmouselocation)
  [ "$rc" = 2 ] && [ "$m0" = "$m1" ] && echo "PASS click outside refused rc=2, pointer unchanged" || echo "FAIL click rc=$rc"
  f="${TMPDIR:-/nonexistent}/win_selftest.png"; win_shot "$f"
  local sz; sz=$(identify -format '%w %h' "$f" 2>/dev/null); set -- $sz
  [ -n "$1" ] && [ "${1#-}" -le $((WIN_W + 5)) ] && [ "$1" -ge $((WIN_W - 5)) ] && [ "$2" -le $((WIN_H + 5)) ] && [ "$2" -ge $((WIN_H - 5)) ] \
    && echo "PASS shot ${1}x${2} matches window" || echo "FAIL shot size '$sz' vs ${WIN_W}x${WIN_H}"
  win_close
  if ! kill -0 "$pid" 2>/dev/null && [ -z "$(pgrep -f [s]cratch/tmp/ui5)" ]; then echo "PASS close, no window left"; else echo "FAIL close"; fi
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  [ "$1" = selftest ] && { win_selftest; exit $?; }
  echo "usage: source this file, or: bash tools/win_safe.sh selftest" >&2; exit 2
fi
