#!/bin/bash
# F5 window screenshots (UI-SAFE, tools/win_safe.sh only): fluid off (+1 s later), on (pair), mid-drag at 500 ms (pair),
# 10 on-frames (brightest kept). Then UI items 7, 18, 20, 23 are asserted; exit 1 on any miss.
# Usage: DISPLAY=:1 bash tools/shot_f5.sh      Needs scratch/tmp/bve (tools/ui-build.sh) and scratch/tmp/t.mp4 (tools/mkclip.sh).
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/win_safe.sh"
export TMPDIR="${TMPDIR:-$HOME/pipeline/blood-video-editor/scratch/tmp}"; export BVE_CACHE_DIR="$TMPDIR/cache_f5"
BIN="$TMPDIR/bve"; SH="$HOME/pipeline/blood-video-editor/shots"; mkdir -p "$SH" "$BVE_CACHE_DIR"; rc=0
[ -x "$BIN" ] && [ -f "$TMPDIR/t.mp4" ] || { echo "need $BIN and $TMPDIR/t.mp4" >&2; exit 2; }
ae() { compare -metric AE "$1" "$2" null: 2>&1; }          # differing pixels
fae() { # AE summed over the fluid-only margins (left, right, strip under the header); the still, strip and footer are excluded
  local s=0 r n; for r in 230x400+0+76 230x400+890+76 1120x20+0+72; do
    convert "$1" -crop "$r" +repage "$TMPDIR/f5_1.png"; convert "$2" -crop "$r" +repage "$TMPDIR/f5_2.png"
    n=$(ae "$TMPDIR/f5_1.png" "$TMPDIR/f5_2.png"); s=$((s + n)); done; echo "$s"
}
expect() { # LABEL GOT want_zero|want_diff
  local ok=1; { [ "$3" = want_zero ] && [ "$2" = 0 ]; } && ok=0; { [ "$3" = want_diff ] && [ "$2" -gt 0 ]; } && ok=0
  if [ $ok = 0 ]; then echo "PASS $1: AE=$2"; else echo "FAIL $1: AE=$2 ($3)"; rc=1; fi
}
win_start env BVE_OPEN="$TMPDIR/t.mp4" "$BIN" || exit 1
sleep 5; win_shot "$SH/f5-off-a.png"; sleep 1; win_shot "$SH/f5-off-b.png"
expect "item 20 off, 1 s apart (whole window)" "$(ae "$SH/f5-off-a.png" "$SH/f5-off-b.png")" want_zero
win_click $((WIN_W - 135)) 44; sleep 3          # the Ambient switch (header, right)
win_shot "$SH/f5-on-a.png"; sleep 1; win_shot "$SH/f5-on-b.png"
expect "on, 1 s apart (whole window)" "$(ae "$SH/f5-on-a.png" "$SH/f5-on-b.png")" want_diff
for i in $(seq 1 10); do win_shot "$SH/f5-on-$i.png"; sleep 0.4; done
cp "$(python3 "$D/f5_pixels.py" bright "$SH"/f5-on-{1..10}.png)" "$SH/f5-brightest.png"
Y=$((WIN_H - 132)); win_move 40 "$Y"; sleep 0.3; win_move 36 "$Y"; sleep 0.3
win_drag 36 "$Y" 536 "$Y" 70 & dp=$!               # In handle, 70 steps ~ 4.5 s
sleep 0.5; win_shot "$SH/f5-drag-a.png"; sleep 1; win_shot "$SH/f5-drag-b.png"; sleep 1; win_shot "$SH/f5-drag-c.png"; wait "$dp"
echo "control: fluid margins b vs c (1 s later) AE=$(fae "$SH/f5-drag-b.png" "$SH/f5-drag-c.png")"
expect "item 18 mid-drag, 500 ms after press, 1 s apart (fluid margins)" "$(fae "$SH/f5-drag-a.png" "$SH/f5-drag-b.png")" want_zero
echo "mid-drag whole window AE=$(ae "$SH/f5-drag-a.png" "$SH/f5-drag-b.png") (handle, still and footer move by design)"
sleep 2.5; win_shot "$SH/f5-after-a.png"; sleep 1; win_shot "$SH/f5-after-b.png"
expect "after release + 2.5 s, fluid moves again (whole window)" "$(ae "$SH/f5-after-a.png" "$SH/f5-after-b.png")" want_diff
expect "on pair, fluid margins differ" "$(fae "$SH/f5-on-a.png" "$SH/f5-on-b.png")" want_diff
win_close; rm -f "$TMPDIR"/f5_?.png
echo "== item 23"; python3 "$D/f5_pixels.py" contrast "$SH/f5-brightest.png" || rc=1
echo "== item 7 (10 on-frames, outside the thumbnail strip)"; python3 "$D/f5_pixels.py" colors "$SH"/f5-on-{1..10}.png || rc=1
echo "== F9 (brightest margin pixel over the 10 on-frames, limit L 0.20)"; python3 "$D/f9_lmax.py" "$SH"/f5-on-{1..10}.png | tail -3 || rc=1
for f in off-a on-a drag-a brightest; do echo "$SH/f5-$f.png $(identify -format '%wx%h' "$SH/f5-$f.png")"; done
echo "left: [$(pgrep -f '[s]cratch/tmp/bve')] rc=$rc"; exit $rc
