"""Draws the "new window" icon of the Settings tab: a window with an arrow out of its top right corner. White mask
(L mode), 32x32 @2x TGA, shown at 16x16. Dev only; the rendered TGA ships, this script does not.
Usage: python3 tools/art/make_new_window.py <out.tga>"""
import sys
from PIL import Image, ImageDraw

U = 16  # draw at 16x, then shrink for smooth edges
im = Image.new("L", (32 * U, 32 * U), 0)
d = ImageDraw.Draw(im)
W = 3.4


def line(points):
    d.line([(x * U, y * U) for x, y in points], fill=255, width=int(W * U), joint="curve")
    for x, y in (points[0], points[-1]):
        d.ellipse([(x - W / 2) * U, (y - W / 2) * U, (x + W / 2) * U, (y + W / 2) * U], fill=255)


line([(14, 7), (5, 7), (5, 27), (25, 27), (25, 18)])  # the window, open at its top right corner
line([(14, 18), (27, 5)])  # the arrow
line([(19, 5), (27, 5), (27, 13)])
im.resize((32, 32), Image.LANCZOS).save(sys.argv[1])
