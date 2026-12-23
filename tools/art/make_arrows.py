"""Draws the direction arrows for the Line Manager: an open ring with one arrowhead, clockwise and
counterclockwise (the mirror image). White mask (L mode), 28x28 @2x TGA, shown at 14x14.
Dev only; the rendered TGAs ship, this script does not.
Usage: python3 tools/art/make_arrows.py <out-dir>"""
import math
import pathlib
import sys
from PIL import Image, ImageDraw, ImageOps

N = 28
K = 16  # draw at 16x, then shrink for smooth edges
S = N * K
C, R, W = S / 2, 8.8 * K, 3.2 * K  # center, ring radius, stroke
START, END = -20, 265  # degrees, clockwise from 3 o'clock; the arrowhead stands at END

im = Image.new("L", (S, S), 0)
d = ImageDraw.Draw(im)
box = [C - R - W / 2, C - R - W / 2, C + R + W / 2, C + R + W / 2]
d.arc(box, START, END, fill=255, width=int(W))
a = math.radians(START)
x, y = C + R * math.cos(a), C + R * math.sin(a)
d.ellipse([x - W / 2, y - W / 2, x + W / 2, y + W / 2], fill=255)
a = math.radians(END)
x, y = C + R * math.cos(a), C + R * math.sin(a)
tx, ty = -math.sin(a), math.cos(a)  # the way the ring runs (clockwise on screen)
nx, ny = math.cos(a), math.sin(a)
H, L = 5.0 * K, 7.6 * K  # half width and length of the arrowhead
d.polygon([(x + nx * H, y + ny * H), (x - nx * H, y - ny * H), (x + tx * L, y + ty * L)], fill=255)

out = pathlib.Path(sys.argv[1])
cw = im.resize((N, N), Image.LANCZOS)
cw.save(out / "loop_cw@2x.tga")
ImageOps.mirror(cw).save(out / "loop_ccw@2x.tga")
