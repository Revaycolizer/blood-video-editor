#!/bin/bash
# T6.2 part 2 window shots (UI-SAFE, tools/win_safe.sh only): F3 open sequence, F4 still at open, F7 size, F8 playhead.
# Usage: DISPLAY=:1 bash tools/shot_t62b.sh <binary> <tag>   (tag before|after: shots/t62b-<tag>-*.png)
# Needs scratch/tmp/t.mp4. Fresh strip cache each run so the open really builds a strip. Own window only.
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/win_safe.sh"
export TMPDIR="${TMPDIR:-$HOME/pipeline/blood-video-editor/scratch/tmp}"
BIN="$1"; TAG="$2"; SH="$HOME/pipeline/blood-video-editor/shots"; mkdir -p "$SH"
[ -x "$BIN" ] && [ -f "$TMPDIR/t.mp4" ] && [ -n "$TAG" ] || { echo "usage: $0 <binary> <tag>" >&2; exit 2; }
export BVE_CACHE_DIR="$TMPDIR/cache_t62b_$TAG"; rm -rf "$BVE_CACHE_DIR"; mkdir -p "$BVE_CACHE_DIR"
black() { [ "$(identify -format '%[fx:mean>0.01?1:0]' "$1")" = 0 ]; }   # not presented yet grabs as black

echo "== F3/F4: open t.mp4, first presented frames every 0.25 s (info card y and panel are read from the PNGs)"
win_start env BVE_OPEN="$TMPDIR/t.mp4" "$BIN" || exit 1
n=0; for i in $(seq 1 120); do
  win_shot "$SH/t62b-$TAG-open-$n.png" 2>/dev/null || { sleep 0.1; continue; }
  if black "$SH/t62b-$TAG-open-$n.png"; then continue; fi
  echo "open-$n at poll $i: $(identify -format '%wx%h' "$SH/t62b-$TAG-open-$n.png")"; n=$((n + 1)); [ $n -ge 6 ] && break; sleep 0.25
done
sleep 3; win_shot "$SH/t62b-$TAG-open-settled.png"
echo "== F8: click the strip mid-range, shoot after 2 s"
win_click 560 580; sleep 2; win_shot "$SH/t62b-$TAG-playhead.png"
# the playhead is a 2 px #f4f7fb line (1 px dark edges): count near-white pixels in a 6 px wide band over the strip (fuzz 1%: the thumbnails' #fff does not match)
f="$SH/t62b-$TAG-playhead.png"
for x in 556 560 700; do echo "playhead col x=$x: $(convert "$f" -crop 6x60+$((x - 3))+520 -fuzz 1% -fill gray50 -opaque white -fill '#ffffff' -opaque '#f4f7fb' -fill black +opaque '#ffffff' -format '%[fx:round(mean*w*h)]' info: 2>/dev/null) light px"; done
echo "== F7: own window resized (win_resize, own id only): smaller, then larger"
win_geom; echo "start ${WIN_W}x${WIN_H}"
for sz in "900 540" "1400 820"; do
  set -- $sz; win_resize "$1" "$2"
  echo "asked $1x$2 got ${WIN_W}x${WIN_H}"; win_shot "$SH/t62b-$TAG-size-$1.png"
done
win_close
echo "left: [$(pgrep -x "$(basename "$BIN")")]"
