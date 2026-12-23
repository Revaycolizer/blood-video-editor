#!/bin/bash
# STALE (g1 check): the expected ring sizes below are the T6.2 layout and the ring colour also matches the testsrc clip, so it reports FAIL on the current UI; recalibrate before use.
# T6.2 window screenshots (UI-SAFE, tools/win_safe.sh only): the keyboard focus ring (F1) and the Tab order (F2).
# Scene A: Tab x6 around the ring, then Shift+Tab x1. Scene B: Tab to In, Right nudges it, Tab on to Open.
# The ring is found in each shot by its colour (#93baed): its size and position
# are printed, and a step that does not show the expected ring within 6 s is a FAIL (a frame takes 0.2 to 1.5 s).
# Usage: DISPLAY=:1 bash tools/shot_t62.sh     Needs scratch/tmp/bve (tools/ui-build.sh) and scratch/tmp/t.mp4.
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/win_safe.sh"
export TMPDIR="${TMPDIR:-$HOME/pipeline/blood-video-editor/scratch/tmp}"; export BVE_CACHE_DIR="$TMPDIR/cache_t62"
BIN="$TMPDIR/bve"; SH="$HOME/pipeline/blood-video-editor/shots"; mkdir -p "$SH" "$BVE_CACHE_DIR"; rc=0; LAST=""
[ -x "$BIN" ] && [ -f "$TMPDIR/t.mp4" ] || { echo "need $BIN and $TMPDIR/t.mp4" >&2; exit 2; }

ring() { convert "$1" -fuzz 3% -fill black +opaque "#93baed" -trim -format '%wx%h%O' info: 2>/dev/null; }   # WxH+X+Y
# step KEY NAME WxH: send KEY, shoot until the ring has the size WxH and moved, keep that shot as t62-NAME.png
step() {
  local f="$SH/t62-$2.png" i r=""; win_key "$1"
  for i in $(seq 1 12); do
    sleep 0.5; win_shot "$f"; r=$(ring "$f")
    case "$r" in "$3"+*) [ "$r" != "$LAST" ] && break ;; esac
  done
  case "$r" in
    "$3"+*) if [ "$r" != "$LAST" ]; then echo "PASS $2: ring $r"; else echo "FAIL $2: ring did not move ($r)"; rc=1; fi ;;
    *) echo "FAIL $2: wanted ring $3, got '$r'"; rc=1 ;;
  esac
  LAST=$r
}

echo "== A: Tab order In, Out, strip, Export, Open, wrap; Shift+Tab back"
win_start env BVE_OPEN="$TMPDIR/t.mp4" "$BIN" || exit 1
sleep 5; win_shot "$SH/t62-rest.png"; echo "rest: ring '$(ring "$SH/t62-rest.png")' (none expected)"
step Tab tab-in 22x88; step Tab tab-out 22x88; step Tab tab-strip 1056x74; step Tab tab-action 128x44
step Tab tab-open 80x44; step Tab tab-in-wrap 22x88
step shift+Tab shifttab-open 80x44
win_close

echo "== B: keys act on the ring"
win_start env BVE_OPEN="$TMPDIR/t.mp4" "$BIN" || exit 1
sleep 5
LAST=""; step Tab ring-in 22x88; step Right ring-in-nudged 22x88      # one frame right: ring and handle move
step Tab ring-out 22x88; step Tab ring-strip 1056x74; step Tab ring-action 128x44; step Tab ring-open 80x44
win_close
echo "left: [$(pgrep -x bve)] rc=$rc"; exit $rc
