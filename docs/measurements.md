# Measurements (final binary)

Run: `DISPLAY=:1 bash tools/measure.sh 5` (2026-12-23, 18:54 to 19:00 EAT). Binary: release `bve`, 2,229,904 bytes
(sha256 2086a4cb1db79d16), commit `3181ffc`. Every job pinned to 3 cores (`taskset -c 0-2,6-8`) at `nice -n 19`, one window
or process at a time, ffmpeg 6.1.1, X11 on the owner's desktop. Each row is n=5 as min / median / max unless noted.
Clips: `t.mp4` (320x180, 3 s), `g15.mp4` (keyframe each second), `real.mp4` (1280x720, 12 s, keyframe each second).

| # | What | Result | Budget | Verdict |
|---|------|--------|--------|---------|
| M1 | First window (n=7) | 134 / 138 / 145 ms | none | measured |
| M1b | First frame: empty, `t.mp4`, `real.mp4` | 199/230/236, 216/219/228, 215/225/237 ms | none | measured |
| M2 | Strip, miss, `t.mp4` | 68 / 69 / 75 ms (bare ffmpeg 51 / 54 / 63) | 250 ms | PASS, 1 ffmpeg |
| M2 | Strip, hit | 0 / 1 / 1 ms, 0 ffmpeg started | 250 ms | PASS |
| M10 | Strip, miss, `real.mp4` | 265 / 268 / 315 ms (bare ffmpeg 230 / 243 / 268) | 250 ms | median misses by 18 ms |
| M3 | Scrub, `t.mp4`, n=35 steps | 69 / 91 / 129 ms | max 150 ms | PASS |
| M11 | Scrub, `real.mp4`, n=59 steps | 89 / 128 / 167 ms (bare frame 81 / 86 / 89) | max 150 ms | **FAIL** on max, median under |
| M4 | Export, copy, `g15.mp4`, 1 s | 154 / 157 / 182 ms | 300 ms | PASS |
| M4 | Export, re-encode, 2 s | 129 / 134 / 148 ms | none | measured |
| M12 | Export, copy, `real.mp4`, 0 to 6 s | 160 / 166 / 169 ms | 300 ms | PASS |
| M12 | Export, re-encode, `real.mp4`, 3 to 9 s | 977 / 983 / 1013 ms | none | measured |
| M6 | Idle CPU over 5 s | 0 / 0 / 0 ticks (0.00 %) | about 0 % | PASS |
| M8 | Binary size | 2,229,904 B, +45.4 % over the 1,533,584 B spike | +25 % | **FAIL**, accepted |
| M8 | wgpu library (separate) | 9,330,952 B | not counted | measured |
| M9 | Idle memory (RSS) | 155,656 / 155,744 / 155,916 kB | +25 % of 148 MB | PASS |
| M9 | Session peak memory | 163,236 / 163,400 / 163,600 kB | +25 % of 148 MB | PASS (+10.4 %) |

Output durations: re-encode is exact (2000 ms for a 2 s span, 6000 ms for 6 s). Copy overshoots by the stream's
2-frame B-reorder delay (1133 ms for 1 s on 15 fps, 6083 ms for 6 s); the UI says so. Every export left the source file
unchanged (hash checked) and no `.part` files behind.

## Notes

- **Scrub on 720p misses its budget at the max (167 ms).** Bare ffmpeg takes 81 to 89 ms, so about 40 ms of the median
  is decode to RGBA, upload and redraw. 8 or 9 of the 20 drag steps are dropped on purpose (stale requests), so the
  latest position always wins. Not fixed.
- **Binary size** grew with the UI and trim and export code (the spike was one window). It was +32 % at the first UI
  and is +45 % after the redesign (14 view modules). Not shrunk: the owner chose to stop optimising. The budget is
  recorded as missed, not moved.
- **Strip hit** is now about 1 ms with no ffmpeg; an earlier build showed about 219 ms because `strip_ms` counted window
  and GPU start-up. Fixed by taking the clock at the first tick (commit `1750843`).
- **Export** is two processes by design: one keyframe `ffprobe` (about 41 ms) then one `ffmpeg` (about 42 ms), plus
  a few ms to see the exit; the poll interval is shorter while exporting.
- **Idle CPU is 0** because nothing animates. The ambient background was removed on purpose, with its measurements.
- The first run of M3 and M11 showed 0 frames because `tools/drive.sh` still pressed the old handle row (y 564). It
  now uses `HANDLE_Y` (default 512) like `m4_export.sh`; the scrub rows above come from the re-run.
- Not measured: clips longer than a minute, exports over 1 minute, resizing below 1120x680, other machines.

## Commands

    tools/measure.sh 5          all twelve blocks, one at a time      tools/measure.sh selftest
    tools/m3_scrub.sh BIN CLIP  scrub alone (needs the window and DISPLAY)

Machine: kernel 7.0.0-44-generic, clang 18.1.3, ffmpeg 6.1.1, NVIDIA Vulkan driver, not a dedicated box, so the spread
is real. Linux X11 only.
