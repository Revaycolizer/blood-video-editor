# Blood video editor

A small Linux (X11) desktop video trimmer written in Blood 0.0.19 with its native `ui` toolkit.
Open an mp4, see a thumbnail strip, drag In and Out handles with a still-frame preview that follows the
playhead, and export the trimmed clip. An optional ambient fluid background can be switched on.
It shows typed effects (`provide`-swapped fakes in tests) and measured speed in a small app.
Not built: play, cut, undo, multi-track, audio editing (see `docs/next-steps.md`).

## Features

1. Open a clip: file dialog (zenity) plus `ffprobe`.
2. Thumbnail strip: ONE `ffmpeg` call, cached on disk by path + size + mtime; a second open starts no strip process.
3. Trim: draggable In/Out handles, keyboard nudges, preview of the frame under the playhead (`-ss` before `-i`).
4. Export: `-c copy` when the cut starts on a keyframe, else re-encode (the mode is reported). Progress from
   `-progress`, Cancel, and a clean failure: the source and any existing output are never touched
   (written to `.part`, then linked into `<name>-trim.mp4`, `-2`, `-3`, ...).
5. Ambient fluid background (Ambient switch or key F, default off). Fidelity: fluid-like blobs, not a fluid
   simulation, because user shaders are unavailable on Linux in Blood 0.0.19. It animates only while on and idle.

## Requirements

Linux with X11, Blood 0.0.19 at `~/.blood/bin/blood`, clang-18, `/usr/bin/ffmpeg` and `/usr/bin/ffprobe`
(6.1.1), `zenity`, `xdg-open`. The wgpu-native library is fetched into the scratch dir by `tools/fetch-wgpu.sh`.

## Build

    cd ~/projects/blood-video-editor
    export TMPDIR=~/pipeline/blood-video-editor/scratch/tmp
    nice -n 19 taskset -c 0-2,6-8 tools/ui-build.sh . blood_video_editor.main $TMPDIR/bve

Release mode is mandatory (`ui-build.sh` runs `blood build --release` with the Linux link workaround
`tools/blood-cc.py`). The binary loads `libwgpu_native.so` from the scratch dir.

## Run

    DISPLAY=:1 nice -n 19 taskset -c 0-2,6-8 $TMPDIR/bve

The layout is fixed at 1120 x 680 (a bigger window shows margin).

## Environment hooks (`BVE_`)

| Variable | Effect |
|---|---|
| `BVE_OPEN=<path>` | Answers the open dialog with this path (no zenity); used by the scripts. |
| `BVE_CACHE_DIR=<dir>` | Strip cache base (default `$XDG_CACHE_HOME`, else `$HOME/.cache`, plus `/blood-video-editor`). |
| `BVE_TIMING=1` | Prints `strip_ms=`, `scrub_ms=`, `export_ms=`, `first_frame_ms=`, `tick_ms=`, `frame_us=` lines (microseconds). |
| `BVE_EXIT_AFTER_FIRST_FRAME=1` | Leaves after the first drawn frame. |

## Tests

    cd ~/projects/blood-video-editor
    BLOOD_CC=$PWD/tools/blood-cc.py SPIKE_TMP=$TMPDIR nice -n 19 taskset -c 0-2,6-8 ~/.blood/bin/blood test --release
    bash check-loc.sh | tail -3

Needs `bash tools/fetch-wgpu.sh` once, and `blood pkg lock` after any `package.blood` edit. Dev-mode
`blood test` does not link on this machine: use `--release`. No tracked file may exceed 100 lines.

## Measurements

`bash tools/measure.sh 5` runs all nine numbers (M1 to M9), one process at a time; results and the
machine limits are in `docs/measurements.md`. Tiny test clips come from `tools/mkclip.sh` (never in git).

## Scope

Environment: this machine, Linux X11 only. ffmpeg is used from `/usr/bin` (one function, `ffmpeg_path()`);
bundling, signing and licences are out of scope (`docs/next-steps.md`).
