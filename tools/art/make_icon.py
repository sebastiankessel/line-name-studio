"""Draws the toolbar icon: a line with two stops and a pencil. White mask (L mode), 48x48 @2x TGA.
Dev only; the rendered TGA ships, this script does not."""
import sys
from PIL import Image, ImageDraw

S = 4 * 48  # draw at 4x, then shrink for smooth edges
im = Image.new("L", (S, S), 0)
d = ImageDraw.Draw(im)
u = S / 48
# the line: from a stop at the bottom left, up, across to a stop at the right
w = int(4.5 * u)
d.line([(9 * u, 39 * u), (9 * u, 24 * u)], fill=255, width=w)
d.arc([(9 * u - w / 2, 15 * u), (27 * u, 33 * u)], 180, 270, fill=255, width=w)
d.line([(18 * u, 15 * u + w / 2 - w / 2), (24 * u, 15 * u)], fill=255, width=w)
for cx, cy in ((9, 39), (24, 15)):
	r = 5.5 * u
	d.ellipse([(cx * u - r, cy * u - r), (cx * u + r, cy * u + r)], fill=255)
	r2 = 2.4 * u
	d.ellipse([(cx * u - r2, cy * u - r2), (cx * u + r2, cy * u + r2)], fill=0)
# the pencil, at 45 degrees, bottom right
p = Image.new("L", (S, S), 0)
q = ImageDraw.Draw(p)
x0, x1, y0, y1 = 15 * u, 35 * u, 20.5 * u, 27.5 * u
q.rectangle([(x0 + 5 * u, y0), (x1, y1)], fill=255)  # body
q.polygon([(x0 + 5 * u, y0), (x0 + 5 * u, y1), (x0 - 1 * u, (y0 + y1) / 2)], fill=255)  # tip
q.line([(x1 - 6 * u, y0), (x1 - 6 * u, y1)], fill=0, width=int(1.6 * u))  # ferrule line
p = p.rotate(-45, center=(S / 2, S / 2), resample=Image.BICUBIC).transform(
	(S, S), Image.AFFINE, (1, 0, -6 * u, 0, 1, -7 * u), resample=Image.BICUBIC)
im = Image.composite(Image.new("L", (S, S), 255), im, p)
im.resize((48, 48), Image.LANCZOS).save(sys.argv[1])
