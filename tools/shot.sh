#!/bin/bash
# F1 window screenshots (UI-SAFE, tools/win_safe.sh only): empty, info, error, real zenity dialog.
# Usage: bash tools/shot.sh   Needs scratch/tmp/bve (tools/ui-build.sh) and scratch/tmp/t.mp4 (tools/mkclip.sh).
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/win_safe.sh"
export TMPDIR="${TMPDIR:-$HOME/pipeline/blood-video-editor/scratch/tmp}"
export BVE_CACHE_DIR="${BVE_CACHE_DIR:-$TMPDIR/cache}"
BIN="$TMPDIR/bve"; SH="$HOME/pipeline/blood-video-editor/shots"; mkdir -p "$SH"
[ -x "$BIN" ] && [ -f "$TMPDIR/t.mp4" ] || { echo "need $BIN and $TMPDIR/t.mp4" >&2; exit 2; }
echo "not a video" > "$TMPDIR/bad.mp4"

shot() { # name [ENV=value...]: one window, one shot, closed again
  local name="$1"; shift
  win_start env "$@" "$BIN" || return 1
  sleep 2; for i in $(seq 1 30); do # a not yet presented window grabs as black: retry until drawn
    win_shot "$SH/f1-$name.png"; [ "$(identify -format '%[fx:mean>0?1:0]' "$SH/f1-$name.png")" = 1 ] && break; sleep 0.5
  done
  echo "$name: window ${WIN_W}x${WIN_H} shot $(identify -format '%wx%h' "$SH/f1-$name.png")"
  win_close
}
shot empty BVE_X=1 || exit 1
shot info BVE_OPEN="$TMPDIR/t.mp4" || exit 1
shot error BVE_OPEN="$TMPDIR/bad.mp4" || exit 1

win_start env BVE_X=1 "$BIN" || exit 1
sleep 3; win_click 953 20 || echo "click rc=$?"   # header Open button (window 1120x680)
z=""; for i in $(seq 1 50); do z=$(pgrep -P "$WIN_PID" zenity | head -1); [ -n "$z" ] && break; sleep 0.2; done
if [ -z "$z" ]; then echo "zenity: NOT FOUND under pid $WIN_PID"; win_close; exit 1; fi
zid=""; for i in $(seq 1 50); do # the zenity window id by PID: first one that is mapped and larger than 50 px
  for c in $(DISPLAY="$WIN_DISPLAY" xdotool search --pid "$z" 2>/dev/null); do
    DISPLAY="$WIN_DISPLAY" xwininfo -id "$c" 2>/dev/null | grep -q "IsViewable" || continue
    [ "$(DISPLAY="$WIN_DISPLAY" xwininfo -id "$c" | awk '/Width:/{print $2}')" -gt 50 ] && { zid=$c; break; }
  done; [ -n "$zid" ] && break; sleep 0.2
done
echo "zenity pid=$z window=$zid name='$(win_name_of_pid "$z")'"
for i in 1 2 3 4 5 6 7 8 9 10; do # the dialog may still be mapping: retry the window-only grab
  sleep 0.5; DISPLAY="$WIN_DISPLAY" import -window "$zid" "$SH/f1-dialog.png" 2>/dev/null && break
done
echo "dialog: shot $(identify -format '%wx%h' "$SH/f1-dialog.png")"
kill "$z" 2>/dev/null; sleep 1; win_shot "$SH/f1-after-dialog.png"
win_close
echo "left: [$(pgrep -x bve | tr '\n' ' ')]"
