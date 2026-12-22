"""Draws the toolbar icon: a line badge, a rounded sign with three stops on a line and a name bar
under them. White mask (L mode), 48x48 @2x TGA.
Dev only; the rendered TGA ships, this script does not.
Usage: python3 tools/art/make_icon.py <out.tga>"""
import sys
from PIL import Image, ImageDraw

S = 4 * 48  # draw at 4x, then shrink for smooth edges
u = S / 48
im = Image.new("L", (S, S), 0)
d = ImageDraw.Draw(im)
d.rounded_rectangle([(5 * u, 7 * u), (43 * u, 41 * u)], radius=7 * u, fill=255)
d.line([(13 * u, 18 * u), (35 * u, 18 * u)], fill=0, width=int(3 * u))
for x in (13, 24, 35):
	d.ellipse([(x * u - 4.5 * u, 13.5 * u), (x * u + 4.5 * u, 22.5 * u)], fill=0)
	d.ellipse([(x * u - 2 * u, 16 * u), (x * u + 2 * u, 20 * u)], fill=255)
d.rectangle([(12 * u, 28 * u), (36 * u, 32 * u)], fill=0)
im.resize((48, 48), Image.LANCZOS).save(sys.argv[1])
