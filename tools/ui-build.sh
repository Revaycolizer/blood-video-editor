#!/bin/sh
# Build a ui package on Linux with the workaround wrapper.
# Usage: tools/ui-build.sh <pkg-dir> <entry> <out>
# Release mode is mandatory (plain dev link fails on the TLS __blood_heap_allocs symbol).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
T="${SPIKE_TMP:-$HOME/pipeline/blood-video-editor/scratch/tmp}"
"$HERE/fetch-wgpu.sh"
cd "$1"
BLOOD_CC="$HERE/blood-cc.py" SPIKE_TMP="$T" nice -n 19 taskset -c 0-2,6-8 \
  "$HOME/.blood/bin/blood" build --release "$2" -o "$3"
