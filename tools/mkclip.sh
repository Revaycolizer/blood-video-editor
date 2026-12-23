#!/bin/sh
# Writes the two tiny test clips (never tracked) into $TMPDIR:
#  t.mp4   3 s testsrc, one keyframe (probe, strip, scrub, re-encode path)
#  g15.mp4 same, keyframes at 0, 1, 2 s (the only clip that can take the copy path)
set -e
T="${TMPDIR:-$HOME/pipeline/blood-video-editor/scratch/tmp}"
mkdir -p "$T"
SRC="testsrc=size=320x180:rate=15"
nice -n 19 taskset -c 0-2,6-8 ffmpeg -v error -y -f lavfi -i "$SRC" -t 3 \
  -c:v libx264 -pix_fmt yuv420p "$T/t.mp4"
nice -n 19 taskset -c 0-2,6-8 ffmpeg -v error -y -f lavfi -i "$SRC" -t 3 \
  -c:v libx264 -pix_fmt yuv420p -g 15 -keyint_min 15 -sc_threshold 0 "$T/g15.mp4"
echo "wrote $T/t.mp4 $T/g15.mp4"
