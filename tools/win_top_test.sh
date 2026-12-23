#!/bin/bash
# Covered-window check for win_safe.sh (UI-SAFE: two windows of the ui5 spike, own PIDs, own geometry only).
# A is the window under test. B is moved onto A and set always-on-top by its own id, so raising A cannot uncover it:
# A must refuse shot, drag, click and _win_top (rc 2, no file, pointer unchanged). With B closed A is accepted again.
# Usage: DISPLAY=:1 bash tools/win_top_test.sh   (needs scratch/tmp/ui5, see win_selftest). `left:` must print [].
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/win_safe.sh"
BIN="$HOME/pipeline/blood-video-editor/scratch/tmp/ui5"; F="${TMPDIR:?}/top_test.png"; rc=0
ok() { if [ "$1" = "$2" ]; then echo "PASS $3"; else echo "FAIL $3 (got $1, want $2)"; rc=1; fi; }
win_start "$BIN" || exit 1; aP=$WIN_PID; aI=$WIN_ID
rm -f "$F"; win_shot "$F"; ok "$?" 0 "A alone: shot accepted"; [ -s "$F" ] || { echo "FAIL no file"; rc=1; }
win_start "$BIN" || { win_close; WIN_PID=$aP; win_close; exit 1; }; bP=$WIN_PID; bI=$WIN_ID
WIN_PID=$aP; WIN_ID=$aI; win_geom
DISPLAY="$WIN_DISPLAY" xdotool windowmove "$bI" "$WIN_X" "$WIN_Y"
DISPLAY="$WIN_DISPLAY" wmctrl -i -r "$bI" -b add,above; DISPLAY="$WIN_DISPLAY" xdotool windowraise "$bI"; sleep 0.6
m0=$(DISPLAY="$WIN_DISPLAY" xdotool getmouselocation)
_win_top 2>/dev/null; ok "$?" 2 "covered A: _win_top refuses"
rm -f "$F"; win_shot "$F" 2>/dev/null; ok "$?" 2 "covered A: shot refused"; [ -e "$F" ] && { echo "FAIL file written"; rc=1; }
win_drag 100 100 200 100 3 2>/dev/null; ok "$?" 2 "covered A: drag refused"
win_click 100 100 2>/dev/null; ok "$?" 2 "covered A: click refused"
m1=$(DISPLAY="$WIN_DISPLAY" xdotool getmouselocation); [ "$m0" = "$m1" ] && echo "PASS pointer unchanged" || { echo "FAIL pointer moved"; rc=1; }
WIN_PID=$bP; WIN_ID=$bI; win_close
WIN_PID=$aP; WIN_ID=$aI; sleep 0.5; win_shot "$F"; ok "$?" 0 "B closed: A accepted again"; rm -f "$F"
win_close; sleep 0.5; echo "left: [$(pgrep -f '[s]cratch/tmp/ui5')]"; exit $rc
