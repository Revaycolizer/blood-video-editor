#!/usr/bin/env python3
"""F9 (critique, UI item 7 rule): the brightest fluid pixel in the margins over a set of window screenshots must have
relative luminance <= LIMIT (0.20, ui-reference section 4). Reads PNGs with ImageMagick `convert`, never the display.
  f9_lmax.py FILE...      prints each file's margin maximum, then the overall maximum; exit 1 above the limit.
Margins: left (x 0..269) and right (x 850..W) of the still, y 60..479, as tools/f5_pixels.py `fluid_pixels`."""
import subprocess, sys

LIMIT = 0.20

def lin(v):
    v /= 255
    return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4

def margin_max(f):
    w = int(subprocess.check_output(["identify", "-format", "%w", f]))
    d = subprocess.check_output(["convert", f, "-depth", "8", "rgb:-"])
    best = (0.0, (0, 0), (0, 0, 0))
    for y in range(60, 480):
        for x in list(range(0, 270)) + list(range(850, w)):
            i = (y * w + x) * 3
            c = (d[i], d[i + 1], d[i + 2])
            lum = 0.2126 * lin(c[0]) + 0.7152 * lin(c[1]) + 0.0722 * lin(c[2])
            if lum > best[0]:
                best = (lum, (x, y), c)
    return best

if __name__ == "__main__" and len(sys.argv) > 1:
    top = 0.0
    for f in sys.argv[1:]:
        lum, xy, c = margin_max(f)
        top = max(top, lum)
        print(f"{f.split('/')[-1]}: max L={lum:.4f} at {xy} rgb={c}")
    print(f"overall max L={top:.4f} limit {LIMIT} {'PASS' if top <= LIMIT else 'FAIL'}")
    sys.exit(0 if top <= LIMIT else 1)
sys.exit(__doc__)
