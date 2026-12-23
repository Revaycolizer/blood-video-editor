# Item 5: image widget, drag, timers, shader/gpu (Blood 0.0.19, Linux X11)

Package `spike/ui5` (copy of `ui.app.run` loop, see below), driver `spike/ui5/drive.sh`.
Build: `tools/ui-build.sh spike/ui5 ui5.main scratch/tmp/ui5` (18 s). Release binary 1.5 MB, RSS 148 MB.
Run from `~/pipeline/blood-video-editor` (reads `scratch/tmp/frame.rgba`).
Screenshots in `scratch/tmp/`: `ui5-0.png`, `ui5-ticks.png`, `ui5-drag.png` (also `ui-window.png`,
`ui-ticks.png`, `ui-after-dialog.png` from item 2).

## (a) What actually renders (looked at the PNGs)
- `ui-window.png` 480x260: dark window; label "Blood UI spike", buttons "Open file..." and "Start timer",
  "dialog: none", "ticks: 0". Text and buttons draw correctly on wgpu/X11.
- `ui-ticks.png`: "ticks: 5". `ui-after-dialog.png`: "dialog: error: Error.Unsupported", "ticks: 15".
- `ui5-0.png`: the ffmpeg test frame (colour bars, 320x180) under the buttons, a red rect and a white rect.

## (b) View.image from a frame: YES
- `ffmpeg -i t.mp4 -frames:v 1 -vf scale=320:180 -f rawvideo -pix_fmt rgba frame.rgba` (230400 bytes).
- `std.sys.Fs.read(path) -> Vec<u8>`, then `ui.Window.upload_image(rgba.view_of(), 320, 180) -> ui.ImageId`,
  then `v.image("frame", ui.Size{w:320.0,h:180.0}, id)`. Rendered correctly (ui5-0.png).
- CATCH: `ui.app.run` never hands the app a `ui.Window`, so no upload is possible through it. `ui5` copies the
  ~60-line `run` loop and uploads in the `.Draw { slot }` arm via `r.take_slot(slot)` -> `lw.sh.upload_image`.
  Later cards must own this loop (all used calls are `pub`). New frames: `Window.replace_image(id, rgba, w, h)`,
  free with `Window.release_image(id)`. No PNG decoder was tested; always ask ffmpeg for raw rgba.

## (c) Canvas rect and on_drag: YES
- `v.rect(key, ui.Box{w,h,style})` + `v.on_drag(|ev| Some(Msg.Drag{ev}))` (red rect). xdotool press on the handle (window x=60,y=268),
  5 moves of (+10,+4), release. Real log:
```
DRAG DragKind.Start dx=0.0 dy=0.0 x=60.0
DRAG DragKind.Move dx=10.0 dy=4.0 x=70.0   ... Move dx=50.0 dy=20.0 x=110.0
DRAG DragKind.End dx=50.0 dy=20.0 x=110.0
```
- The canvas has no fill_rect: `v.canvas(key, size, |mut c, t| ...)` offers `line`, beziers, `tri_solid`, `tri`
  (per-vertex colours). Two `tri_solid` make the white rect (rendered). Use `ev.ratio_x()` for handle position.
- xdotool note: `getwindowgeometry` is off by (14,49) under GNOME; take the origin from `xwininfo -id`.

## (d) Timers: YES
`cmds.after(std.time.millis(500), Msg.Tick)` re-armed only while `ticks < 10`: label read "ticks: 5" at ~2.5 s
and "ticks: 10" at the end (ui5-ticks.png, ui5-drag.png). `Shell.every(name, dur, msg)` also exists.

## (e) shader / gpu: shader NO, gpu partial
- `ui` has user fragment materials (`QUAD_MATERIAL_BASE`, up to 8) but `blood_*_register_material` exists only
  in `mac/` (Metal). Nothing in `linux/`; `Window.shader_reload_status` is dev hot reload of built-ins.
  So a user shader cannot run as a ui background on Linux. NO.
- The `abi` package (`shader_decl`) only derives C/WGSL/Metal struct layouts, it draws nothing.
- Drawable instead: `canvas` triangles/strokes with `Drift`/`Time.cycle` (re-evaluated without `draw`),
  built-in `QUAD_GRADIENT`. Solid triangles proven; an animated mesh was NOT run.
  Verdict: no shader background on Linux. The animated background it was meant for was removed (owner decision D8).

## (f) Idle CPU: ~0
`/proc/PID/stat` utime+stime over 5 s with nothing moving (after timer ended and a drag): 0 ticks (0%).
Also 0 ticks over 3 s before any click and over 3 s with the 500 ms timer running. 5 threads, RSS 148 MB.
