#!/bin/sh
# Build a ui package on Linux with the workaround wrapper.
# Usage: tools/ui-build.sh <pkg-dir> <entry> <out> [extra blood build flags, e.g. --opt s --lto full]
# Release mode is mandatory (plain dev link fails on the TLS __blood_heap_allocs symbol).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
T="${SPIKE_TMP:-$HOME/pipeline/blood-video-editor/scratch/tmp}"
"$HERE/fetch-wgpu.sh"
cd "$1"; PKG="$1"; ENTRY="$2"; OUT="$3"; shift 3
BLOOD_CC="$HERE/blood-cc.py" SPIKE_TMP="$T" nice -n 19 taskset -c 0-2,6-8 \
  "$HOME/.blood/bin/blood" build --release "$@" "$ENTRY" -o "$OUT"
