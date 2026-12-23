# Next steps

Everything below is out of scope for this build and not done. Environment scope was this machine, Linux X11.

## Shipping

- Bundling ffmpeg and ffprobe: the app calls `/usr/bin/ffmpeg` and `/usr/bin/ffprobe` (one function in
  `io/paths.blood`). A release needs a pinned build beside the binary and the path resolved from it.
- The wgpu-native `libwgpu_native.so` (about 9 MB) is loaded from a scratch directory; it must be installed
  or linked statically, with a loader path that does not depend on the build machine.
- Signing and notarisation per platform; an installer or AppImage; a version stamp in the window title.

## Licences (to be checked before any redistribution)

- ffmpeg: LGPL, or GPL when built with x264 (the re-encode path uses libx264 from the system build).
  Bundling brings the source-offer and notice duties; shelling out to a system binary does not.
- wgpu-native (MIT and Apache-2.0 per its release) and the Blood `ui` toolkit: confirm the licence texts and
  list them in a third-party notice file.

## Other operating systems

- macOS and Windows: native open and save dialogs replace zenity (a new `Dialog` layer next to
  `Dialog.Zenity`), `xdg-open` becomes `open` or `explorer`, and cache paths follow each platform.
- Shaders: the fluid is a set of layered blobs because user shaders are unavailable on Linux in Blood 0.0.19.
  A real fluid needs a shader path; recheck on each platform and release.
- The window layout is fixed at 1120 x 680 (the toolkit has a minimum size only); a resizable layout needs
  a toolkit that offers a maximum or resize events that keep the pointer hit-test correct.

## Features not built

- Play button (audio and video playback), cuts and splits inside the clip, undo and redo, multi-track,
  audio editing, other containers than mp4 in and out.
- Reduced motion (a setting that disables the fluid and animation) and the strip stagger, listed as
  known gaps by the critique.

## Performance and housekeeping

- Cache pruning: the strip cache under the cache base grows by one small file per clip and size; add an
  age or size bound and a sweep at start.
- `ui.app.run` does not expose a Window; the app keeps a copy of the run loop (`app/loop.blood`) to reach the
  window for image uploads. Expose a Window handle upstream and delete the copy.
- A strip cache hit reports `strip_ms` as the time to the first drawn frame (see `docs/measurements.md`);
  start that clock at the first frame, or report the hit as ready at once.
- Export spends two sequential child processes (keyframe ffprobe, then ffmpeg) and detects exit on a tick
  (FRAME_MS); a faster poll while exporting would remove about 25 ms of the measured export time.
