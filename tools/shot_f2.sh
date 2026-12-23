#!/bin/bash
# F2 window screenshots (UI-SAFE, tools/win_safe.sh only): skeleton burst, strip from a real clip (miss), strip from cache (hit).
# Usage: bash tools/shot_f2.sh   Needs scratch/tmp/bve (tools/ui-build.sh) and scratch/tmp/t.mp4 (tools/mkclip.sh).
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/win_safe.sh"
export TMPDIR="${TMPDIR:-$HOME/pipeline/blood-video-editor/scratch/tmp}"
export BVE_CACHE_DIR="$TMPDIR/cache_f2"; export BVE_TIMING=1
BIN="$TMPDIR/bve"; SH="$HOME/pipeline/blood-video-editor/shots"; mkdir -p "$SH"
[ -x "$BIN" ] && [ -f "$TMPDIR/t.mp4" ] || { echo "need $BIN and $TMPDIR/t.mp4" >&2; exit 2; }

drawn() { [ "$(identify -format '%[fx:mean>0?1:0]' "$1" 2>/dev/null)" = 1 ]; }

run() { # name burst: one window on t.mp4; burst=1 keeps a grab every ~0.1 s right after the window maps
  local name="$1" burst="$2" i
  win_start env BVE_OPEN="$TMPDIR/t.mp4" "$BIN" || return 1
  if [ "$burst" = 1 ]; then
    for i in $(seq 1 12); do win_shot "$SH/f2-skeleton-$i.png"; sleep 0.1; done
  fi
  sleep 4; for i in $(seq 1 30); do
    win_shot "$SH/f2-$name.png"; drawn "$SH/f2-$name.png" && break; sleep 0.5
  done
  echo "$name: window ${WIN_W}x${WIN_H} shot $(identify -format '%wx%h' "$SH/f2-$name.png")"
  win_close
}
rm -rf "$BVE_CACHE_DIR"; rm -f "$SH"/f2-skeleton-*.png
run strip-real 1 || exit 1
echo "cache: $(find "$BVE_CACHE_DIR" -type f | wc -l) file(s)"
run strip-cache 0 || exit 1
echo "left: [$(pgrep -f '[s]cratch/tmp/bve')]"
