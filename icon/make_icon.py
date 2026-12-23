"""Draws the app icon (needs Pillow): python3 icon/make_icon.py"""
import os
from PIL import Image, ImageDraw

S = 4096
HERE = os.path.dirname(os.path.abspath(__file__))


def curve(a, c, b, n=900):
    return [((1 - t) ** 2 * a[0] + 2 * (1 - t) * t * c[0] + t * t * b[0],
             (1 - t) ** 2 * a[1] + 2 * (1 - t) * t * c[1] + t * t * b[1]) for t in (i / n for i in range(n + 1))]


def rounded(box, r):
    m = Image.new('L', (S, S), 0)
    ImageDraw.Draw(m).rounded_rectangle(box, r, fill=255)
    return m


art = Image.new('RGBA', (S, S), (9, 12, 18, 255))
d = ImageDraw.Draw(art)
ICE = (234, 244, 255, 255)
cx, cy, w, h = S / 2, S / 2, S * .54, S * .42
left, right = (cx - w / 2, cy), (cx + w / 2, cy)
lids = curve(left, (cx, cy - h * .9), right) + curve(right, (cx, cy + h * .9), left)


def dot(x, y, r, fill):
    d.ellipse((x - r, y - r, x + r, y + r), fill=fill)


# the same eye as in the menu bar: one line and one iris
for x, y in lids:
    dot(x, y, S * .0165, ICE)
dot(cx, cy, S * .104, ICE)
dot(cx, cy, S * .043, (9, 12, 18, 255))
dot(cx + S * .036, cy - S * .036, S * .019, (255, 255, 255, 255))

out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
out.paste(art, (0, 0), rounded((S * .098, S * .098, S * .902, S * .902), S * .18))
out = out.resize((1024, 1024), Image.LANCZOS)
out.save(os.path.join(HERE, 'icon.png'))
out.save(os.path.join(HERE, 'AppIcon.icns'))
