#!/usr/bin/env python3
"""Builds the mod.io cards, 1920x1080, in src/kesso247_line_name_studio/_metadata/:
0.png (cover) and 1.png (first gallery image, the same card), then one feature card each for
Line names, Short names, Vehicle names and colors, and Settings and the line window.
Same look as Line Manager Stats and Warehouse Transfer: blue gradient, Lato, amber bar, Kesso247
logo bottom-left (24 px in). The cover has no line of facts.

Screenshots go in assets/screenshots/ under the names in SHOTS (see docs/screenshots.md). A shot
that is missing shows as a dark placeholder that says what belongs there, so the layout can be
checked before the shots exist. Each crop is (left, top, right, bottom) in the shot's own pixels;
None uses the whole shot.
Dev only, not shipped. Needs Pillow.

Usage: python3 tools/mod_images.py [brand dir] [output dir]
"""
import os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BRAND = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/Development/kesso247-brand")
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, "src/kesso247_line_name_studio/_metadata")
SHOT_DIR = os.path.join(ROOT, "assets/screenshots")
W, H = 1920, 1080
YELLOW = (240, 184, 64)
SUB = (214, 226, 242)
WHITE = (255, 255, 255)
UI_BG = (33, 38, 46)
KICKER = "LINE NAME STUDIO"

# file -> (crop, what it shows: the placeholder text)
SHOTS = {
    "manager.png":   (None, "Line Manager: your renamed lines"),
    "studio.png":    (None, "Studio, Line names tab"),
    "preview.png":   (None, "Preview: old name struck, new name with changes in yellow"),
    "blocks.png":    (None, "Pattern strip with the Add block buttons"),
    "roles.png":     (None, "Role list on the left"),
    "short.png":     (None, "Studio, Short names tab"),
    "vehicles.png":  (None, "Studio, Vehicle names tab"),
    "colors.png":    (None, "Studio, Colors tab"),
    "panel.png":     (None, "Line window: role chips and locks"),
    "settings.png":  (None, "Studio, Settings tab"),
}


def font(name, size):
    return ImageFont.truetype(os.path.join(BRAND, "fonts", "Lato-" + name + ".ttf"), size)


def shot(name, aspect):
    """The cropped shot, or a placeholder of the given width/height ratio."""
    crop, label = SHOTS[name]
    path = os.path.join(SHOT_DIR, name)
    if os.path.exists(path):
        img = Image.open(path).convert("RGB")
        return img.crop(crop) if crop else img
    ph = Image.new("RGB", (1000, int(1000 / aspect)), UI_BG)
    d = ImageDraw.Draw(ph)
    d.rectangle((14, 14, ph.width - 15, ph.height - 15), outline=(90, 100, 116), width=3)
    f = font("Regular", 40)
    lines = wrap(d, label, f, ph.width - 120)
    y = (ph.height - len(lines) * 52) / 2
    for line in lines:
        d.text(((ph.width - d.textlength(line, font=f)) / 2, y), line, font=f, fill=(150, 160, 176))
        y += 52
    d.text((40, 32), name, font=font("Regular", 28), fill=(110, 120, 136))
    return ph


def background():
    top, bottom = (38, 82, 138), (84, 138, 196)
    bg = Image.new("RGB", (W, H))
    px = bg.load()
    for y in range(H):
        for x in range(W):
            t = min(1.0, max(0.0, (x / W) * 0.65 + (1 - y / H) * 0.35))
            px[x, y] = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
    return bg


def paste_card(bg, img, x, y, w=None, h=None, radius=14):
    if w and not h:
        h = int(img.height * w / img.width)
    if h and not w:
        w = int(img.width * h / img.height)
    img = img.resize((w, h), Image.LANCZOS)
    shadow = Image.new("RGBA", (w + 60, h + 60), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((30, 36, w + 30, h + 36), radius, fill=(0, 0, 0, 110))
    shadow = shadow.filter(ImageFilter.GaussianBlur(14))
    bg.paste(shadow, (x - 30, y - 30), shadow)
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius, fill=255)
    bg.paste(img, (x, y), mask)
    return w, h


def tile(img, tw, th):
    """`img` fitted into a tw x th tile of the game's panel color."""
    t = Image.new("RGB", (tw, th), UI_BG)
    scale = min(tw * 0.94 / img.width, th * 0.88 / img.height)
    im = img.resize((max(1, int(img.width * scale)), max(1, int(img.height * scale))), Image.LANCZOS)
    t.paste(im, ((tw - im.width) // 2, (th - im.height) // 2))
    return t


def wrap(draw, text, fnt, width):
    lines, line = [], ""
    for word in text.split():
        test = (line + " " + word).strip()
        if draw.textlength(test, font=fnt) <= width:
            line = test
        else:
            lines.append(line)
            line = word
    lines.append(line)
    return lines


def text_block(draw, x, y, text, fnt, fill, width, spacing=1.32):
    for line in wrap(draw, text, fnt, width):
        draw.text((x, y), line, font=fnt, fill=fill)
        y += int(fnt.size * spacing)
    return y


def caption(draw, cx, y, text):
    f = font("Regular", 34)
    draw.text((cx - draw.textlength(text, font=f) / 2, y), text, font=f, fill=WHITE)


def add_logo(bg):
    logo = Image.open(os.path.join(BRAND, "logo", "kesso247-logo@2x.png")).convert("RGBA")
    logo = logo.resize((220, 84), Image.LANCZOS)
    bg.paste(logo, (24, H - 24 - 84), logo)


def cover():
    bg = background()
    d = ImageDraw.Draw(bg)
    big = font("Bold", 124)
    d.text((118, 250), "Line Name", font=big, fill=WHITE)
    d.text((118, 390), "Studio", font=big, fill=WHITE)
    d.rectangle((122, 572, 252, 580), fill=YELLOW)
    text_block(d, 120, 630, "Name and color your lines with roles and patterns you click together.",
               font("Light", 44), SUB, 720)
    paste_card(bg, shot("studio.png", 16 / 9), 900, 150, w=960)
    paste_card(bg, shot("manager.png", 4 / 3), 1180, 610, w=520)
    add_logo(bg)
    return bg


def feature(title, body, panel, tiles):
    """Kicker, title, amber bar and text on the left; a big shot and up to three tiles on the right."""
    bg = background()
    d = ImageDraw.Draw(bg)
    k, x = font("Bold", 32), 120
    for ch in KICKER:
        d.text((x, 280), ch, font=k, fill=YELLOW)
        x += d.textlength(ch, font=k) + 7
    tf = font("Bold", 96 if d.textlength(title, font=font("Bold", 96)) <= 760 else 80)
    y = 330
    for line in wrap(d, title, tf, 760):
        d.text((118, y), line, font=tf, fill=WHITE)
        y += int(tf.size * 1.08)
    d.rectangle((122, y + 22, 252, y + 30), fill=YELLOW)
    text_block(d, 120, y + 70, body, font("Light", 40), SUB, 720)
    pname, paspect = panel
    pw = 920
    img = shot(pname, paspect)
    ph = int(img.height * pw / img.width)
    if tiles:
        ph = min(ph, 470)
    py = 90 if tiles else (H - ph) // 2
    paste_card(bg, img, 940, py, w=pw, h=ph) if tiles else paste_card(bg, img, 940, py, w=pw)
    if tiles:
        n = len(tiles)
        gap = 25
        tw, th = (pw - gap * (n - 1)) // n, 220
        ty = py + ph + 60
        for i, (name, aspect, label) in enumerate(tiles):
            tx = 940 + i * (tw + gap)
            paste_card(bg, tile(shot(name, aspect), tw, th), tx, ty, w=tw)
            caption(d, tx + tw / 2, ty + th + 16, label)
    add_logo(bg)
    return bg


CARDS = [
    ("Line names",
     "Every line gets a role. Click blocks together into a pattern for each role, and see your own "
     "lines change in the preview before anything is renamed.",
     ("studio.png", 16 / 9),
     [("roles.png", 0.6, "Nine roles"), ("blocks.png", 2.4, "Blocks"), ("preview.png", 2.4, "Before and after")]),
    ("Short names",
     "Role codes in every game language, town short names and codes, shorter words like Station → Sta., "
     "and short names for goods, so long names stay readable.",
     ("short.png", 16 / 9), []),
    ("Vehicles and colors",
     "Name vehicles after their line, with model and year. Color lines by role, vehicle type or cargo, "
     "and let vehicles follow their line.",
     ("vehicles.png", 16 / 9), [("colors.png", 16 / 9, "Colors")]),
    ("Your lines, your call",
     "Set a line's role in its own window, and lock a name or color you want to keep. Settings renames "
     "and recolors every line at once, or unlocks them all.",
     ("settings.png", 16 / 9), [("panel.png", 2.2, "Line window")]),
]

img = cover()
img.save(os.path.join(OUT, "0.png"), optimize=True)  # cover (mod grid)
img.save(os.path.join(OUT, "1.png"), optimize=True)  # first gallery image
for i, c in enumerate(CARDS):
    feature(*c).save(os.path.join(OUT, "%d.png" % (i + 2)), optimize=True)
for n in range(len(CARDS) + 2):
    p = os.path.join(OUT, "%d.png" % n)
    print(n, Image.open(p).size, os.path.getsize(p))
