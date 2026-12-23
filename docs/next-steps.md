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
- The window layout is fixed at 1120 x 680. Checked in the `ui` 0.0.19 signatures: `ui.app.WindowKind.Standard.min`
  and `ui.Window.set_min_size` set a minimum only; there is no maximum, no resizable flag and no fixed-size window,
  so the size cannot be locked. A minimum of 1120 x 680 was measured earlier to leave the strip and handles deaf to
  the pointer on X11, so it is not used. Known limit: a window dragged smaller than 1120 x 680 clips the right end of
  the header and the export footer (nothing scrolls); a bigger one shows margin. A resizable layout needs a toolkit
  that offers a maximum, or resize events that keep the pointer hit-test correct, and widths derived from the view.

## Features not built

- Play button (audio and video playback), cuts and splits inside the clip, undo and redo, multi-track,
  audio editing, other containers than mp4 in and out.
- Reduced motion is NOT honoured (none of the Ambient wander at 30 fps, the export bar spring, the strip fade-in).
  The `ui` 0.0.19 signatures have `ui.MotionPref { Full, Reduced, Instant }` (`WindowSpec.motion`,
  `Session.set_motion`) but that is a value the app sets, and the host capability `ui.CAP_REDUCE_MOTION` is in the
  reserved mask (`ui.CAP_RESERVED_MASK` = 0x38000, bit 16), so the toolkit does not report the OS setting yet.
  Reading it would be dead code. When the capability turns active: read it once at start, draw one frozen Ambient
  frame, fade by opacity only, and make `moving` false once the fade ends. The strip stagger is also not built.

## Performance and housekeeping

- Cache pruning: the strip cache under the cache base grows by one small file per clip and size; add an
  age or size bound and a sweep at start.
- `ui.app.run` does not expose a Window; the app keeps a copy of the run loop (`app/loop.blood`) to reach the
  window for image uploads. Expose a Window handle upstream and delete the copy.
- `strip_ms` counts from the first drawn frame (or the first Tick, whichever the loop sees first) or the strip's
  own start, the later one. With BVE_OPEN the strip job starts before the window, so a cache miss reports only the
  part of the ffmpeg run left after the window is up; the exec count (1 miss, 0 hit) is the cold-cache evidence.
- An export ticks and reads every 4 ms for its first 300 ms and then at the normal cadence; the keyframe ffprobe
  still runs synchronously in the click handler (two sequential child processes).
