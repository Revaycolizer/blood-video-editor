#!/bin/sh
# Fetch wgpu-native v29.0.1.1 (Linux x86_64 release) into scratch; nothing is installed system-wide.
set -e
T="${SPIKE_TMP:-$HOME/pipeline/blood-video-editor/scratch/tmp}"
mkdir -p "$T/wgpu"
cd "$T/wgpu"
[ -f lib/libwgpu_native.so ] && { echo "wgpu already in $T/wgpu"; exit 0; }
curl -fL -o w.zip https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/wgpu-linux-x86_64-release.zip
unzip -oq w.zip
ls lib include
