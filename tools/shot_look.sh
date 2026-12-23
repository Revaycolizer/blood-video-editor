#!/bin/bash
# Look check: open a clip, Ambient on, window-only screenshots (UI-SAFE via win_safe.sh).
# Usage: DISPLAY=:1 bash tools/shot_look.sh CLIP OUTPREFIX
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/win_safe.sh"
export TMPDIR="${TMPDIR:-$HOME/pipeline/blood-video-editor/scratch/tmp}"; export BVE_CACHE_DIR="$TMPDIR/cache_look"
CLIP="$1"; OUT="$2"; mkdir -p "$(dirname "$OUT")" "$BVE_CACHE_DIR"
win_start env BVE_OPEN="$CLIP" "$TMPDIR/bve" || exit 1
sleep 5; win_shot "${OUT}-off.png"
win_click $((WIN_W - 135)) 44; sleep 4
win_shot "${OUT}-on.png"; sleep 2; win_shot "${OUT}-on2.png"
win_close
