#!/bin/bash
# T6.2 window screenshots (UI-SAFE, tools/win_safe.sh only): the keyboard focus ring (F1) and the Tab order (F2).
# Scene A (fluid off): Tab x7 around the ring, then Shift+Tab x2. Scene B (fluid on): Tab to In, Right nudges it,
# Tab on to Ambient, Enter toggles it. The ring is found in each shot by its colour (#93baed): its size and position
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

echo "== A: fluid off, Tab order In, Out, strip, Export, Ambient, Open, wrap; Shift+Tab back"
win_start env BVE_OPEN="$TMPDIR/t.mp4" "$BIN" || exit 1
sleep 5; win_shot "$SH/t62-rest.png"; echo "rest: ring '$(ring "$SH/t62-rest.png")' (none expected)"
step Tab tab-in 22x88; step Tab tab-out 22x88; step Tab tab-strip 1056x74; step Tab tab-action 128x44
step Tab tab-ambient 158x50; step Tab tab-open 80x44; step Tab tab-in-wrap 22x88
step shift+Tab shifttab-open 80x44; step shift+Tab shifttab-ambient 158x50
win_close

echo "== B: fluid on, keys act on the ring"
win_start env BVE_OPEN="$TMPDIR/t.mp4" "$BIN" || exit 1
sleep 5; win_click $((WIN_W - 135)) 44; sleep 3            # the Ambient switch, header right
LAST=""; step Tab fluid-on-in 22x88; step Right fluid-on-in-nudged 22x88      # one frame right: ring and handle move
step Tab fluid-on-out 22x88; step Tab fluid-on-strip 1056x74; step Tab fluid-on-action 128x44
step Tab fluid-on-ambient 158x50
win_key Return; sleep 3; win_shot "$SH/t62-ambient-enter-toggled.png"; echo "after Enter: ring '$(ring "$SH/t62-ambient-enter-toggled.png")'"
win_close
echo "left: [$(pgrep -f '[s]cratch/tmp/bve')] rc=$rc"; exit $rc
