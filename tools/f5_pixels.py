#!/usr/bin/env python3
"""F5 pixel checks on window screenshots (stdlib + ImageMagick `convert`). Never touches the display.
  f5_pixels.py bright FILE...       print the file with the highest glow luminance (fluid margins)
  f5_pixels.py contrast FILE        UI item 23: text vs glow-brightest pixel and vs its panel pixel; exit 1 if < 4.5
  f5_pixels.py colors FILE...       UI item 7: pure cyan / lime pixels outside the thumbnail strip; exit 1 if any
Window layout is the default 1120x680 (ui-reference 5)."""
import subprocess, sys

def load(f):
    w, h = map(int, subprocess.check_output(["identify", "-format", "%w %h", f]).split())
    return w, h, subprocess.check_output(["convert", f, "-depth", "8", "rgb:-"])

def px(img, x, y):
    w, _, d = img
    i = (y * w + x) * 3
    return d[i], d[i + 1], d[i + 2]

def lum(c):
    def ch(v):
        v /= 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    return 0.2126 * ch(c[0]) + 0.7152 * ch(c[1]) + 0.0722 * ch(c[2])

def ratio(a, b):
    la, lb = sorted((lum(a), lum(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)

def fluid_pixels(img):  # margins beside the still panel (x 281..839) and the band under the header, above the footer panel
    w, h, _ = img
    for y in range(60, 480):
        for x in list(range(0, 270)) + list(range(850, w)):
            yield x, y

def brightest(img, area):
    return max(((lum(px(img, x, y)), (x, y)) for x, y in area))

def peak(img, x0, y0, x1, y1):
    return max(((lum(px(img, x, y)), px(img, x, y), (x, y)) for y in range(y0, y1) for x in range(x0, x1)))

def cmd_bright(files):
    best = max(files, key=lambda f: brightest(load(f), fluid_pixels(load(f)))[0])
    print(best)

def cmd_contrast(f):
    img = load(f)
    gl, gxy = brightest(img, fluid_pixels(img))
    g = px(img, *gxy)
    print(f"glow-brightest pixel {gxy} rgb={g} L={gl:.4f}")
    bad = 0
    for name, box in (("body (title)", (300, 258, 352, 280)), ("quiet (meta)", (302, 286, 430, 304))):
        _, t, txy = peak(img, *box)
        p = px(img, 290, (box[1] + box[3]) // 2)
        pw = tuple(0.9 * a + 0.1 * b for a, b in zip((15, 18, 22), g))  # panel #0f1216 at 0.90 over the glow-brightest pixel
        r_glow, r_panel, r_worst = ratio(t, g), ratio(t, p), ratio(t, pw)
        ok = r_worst >= 4.5 and r_panel >= 4.5
        bad += not ok
        print(f"{name}: text {txy} rgb={t}; on bare glow (never happens, item 4) {r_glow:.2f}:1; vs panel over worst glow {r_worst:.2f}:1; vs panel pixel rgb={p} {r_panel:.2f}:1 {'PASS' if ok else 'FAIL'}")
    sys.exit(1 if bad else 0)

def cmd_colors(files):
    bad = 0
    for f in files:
        img = load(f)
        w, h, _ = img
        cy = lime = 0
        for y in range(h):
            if 500 <= y <= 600:  # thumbnails are the test pattern (cyan, lime by design), not the glow
                continue
            for x in range(w):
                r, g, b = px(img, x, y)
                if r <= 60 and g >= 200 and b >= 200: cy += 1
                if r <= 60 and g >= 200 and b <= 60: lime += 1
        print(f"{f.split('/')[-1]}: cyan={cy} lime={lime}")
        bad += cy + lime
    sys.exit(1 if bad else 0)

if __name__ == "__main__" and len(sys.argv) > 2:
    {"bright": cmd_bright, "contrast": lambda a: cmd_contrast(a[0]), "colors": cmd_colors}[sys.argv[1]](sys.argv[2:])
else:
    sys.exit(__doc__)
