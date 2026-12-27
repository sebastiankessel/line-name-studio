#!/usr/bin/env python3
"""Builds the mod.io cards, 1920x1080, in src/kesso247_line_name_studio/_metadata/:
0.png (cover) and 1.png (first gallery image, the same card), then one feature card each for
Line names, personal setups, own roles and rules, arrows and long names, roles and names, vehicles and colors, and the line window.
Same look as Line Insights and Warehouse Transfer: blue gradient, Lato, amber bar, Kesso247
logo bottom-left (24 px in). The cover has no line of facts.

Screenshots go in assets/screenshots/ under the file names in SHOTS (see docs/screenshots.md). A shot
that is missing shows as a dark placeholder that says what belongs there, so the layout can be
checked before the shots exist. Each crop is (left, top, right, bottom) in the shot's own pixels.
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

# view -> (file in assets/screenshots, crop, what it shows: the placeholder text)
SHOTS = {
    # names and arrows only: the icons beside them come from other mods. Four rows; the rest is cut off
    "manager":  ("manager.png", (266, 26, 1150, 313), "Line Manager: Local loop lines with their arrows"),
    # lines of an own role; the crop stops before the tooltip on the right
    "names":    ("own_role.png", (408, 354, 1162, 784), "Line Manager: lines of an own role, one with a nickname"),
    "nickname": ("own_role.png", (408, 642, 1162, 712), "The row with the nickname"),
    # without the preview: there are no lines of this role in this shot; below the tabs, which are those of 2.1
    "studio":   ("studio.png", (180, 372, 2596, 1845), "Studio, Line names tab, below the tabs"),
    "via":      ("via.png", (306, 772, 1108, 852), "Line Manager: a line name with Via"),
    "blocks":   ("studio.png", (1037, 501, 2336, 717), "Pattern strip"),
    "preview":  ("preview.png", None, "Preview: old name, new name with changes in yellow"),
    "short":    ("short.png", (136, 26, 2982, 1526), "Studio, Roles and names tab, Roles"),
    "rule":     ("rules.png", (1356, 628, 3427, 1786), "Studio, Roles and names tab, Rules: the rule being edited"),
    "rulelist": ("rules.png", (126, 628, 1289, 815), "The same rule in the list on the left"),
    "vehicles": ("vehicles.png", (1132, 372, 3500, 1396), "Studio, Vehicle names tab"),
    "colors":   ("colors.png", (145, 440, 3040, 1500), "Studio, Colors tab"),
    "switches": ("settings.png", (190, 656, 1390, 940), "Options tab, Line Manager switches"),
    "setups":   ("setups.png", (76, 78, 2980, 900), "Studio, Personal Setups tab"),
    "setupbtn": ("setups.png", (84, 314, 1578, 438), "The two buttons of the Personal Setups tab"),
    # from the role buttons down to the nickname
    "panel":    ("panel.png", (198, 343, 1085, 893), "Line window: roles, locks and nickname"),
}


def font(name, size):
    return ImageFont.truetype(os.path.join(BRAND, "fonts", "Lato-" + name + ".ttf"), size)


def shot(name, aspect):
    """The cropped shot, or a placeholder of the given width/height ratio."""
    file, crop, label = SHOTS[name]
    path = os.path.join(SHOT_DIR, file)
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
    d.text((40, 32), file, font=font("Regular", 28), fill=(110, 120, 136))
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
    text_block(d, 120, 630, "Name and color your lines by role, with patterns you build from blocks.",
               font("Light", 44), SUB, 720)
    paste_card(bg, shot("studio", 16 / 9), 900, 110, w=960)
    paste_card(bg, shot("names", 11 / 6), 1240, 660, w=620)
    add_logo(bg)
    return bg


def feature(title, body, panel, tiles):
    """Kicker, title, amber bar and text on the left; a big shot and its tiles on the right."""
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
    # The right column: the big shot, then the tiles with a caption under each, centered vertically.
    left, pw, gap = 940, 920, 25
    img = shot(*panel)
    ph = int(img.height * pw / img.width)
    views = [(shot(name, aspect), label) for name, aspect, label in tiles]
    if len(views) == 1:
        # one view: a card of its own, not boxed into a tile
        v = views[0][0]
        tw = min(pw, int(320 * v.width / v.height))
        th = int(v.height * tw / v.width)
        widths = [tw]
    elif views:
        # wider views get wider tiles, so their text stays readable
        th = 165
        shapes = [(v.width / v.height) ** 0.5 for v, _ in views]
        widths = [int((pw - gap * (len(views) - 1)) * a / sum(shapes)) for a in shapes]
    total = ph + (50 + th + 62 if views else 0)
    y = (H - total) // 2
    paste_card(bg, img, left, y, w=pw)
    ty = y + ph + 50
    tx = left + (pw - sum(widths) - gap * (len(widths) - 1)) // 2 if views else left
    for i, (v, label) in enumerate(views):
        tw = widths[i]
        paste_card(bg, v if len(views) == 1 else tile(v, tw, th), tx, ty, w=tw, h=th)
        caption(d, tx + tw / 2, ty + th + 16, label)
        tx += tw + gap
    add_logo(bg)
    return bg


CARDS = [
    ("Line names",
     "Every line has a role, and each role has a pattern made of blocks, such as number, route, via and nickname. "
     "The preview shows your own lines with their new names before anything is renamed.",
     ("studio", 16 / 9),
     [("blocks", 2.4, "Blocks"), ("via", 10, "With Via"), ("preview", 2.4, "Preview")]),
    ("Personal Setups",
     "Save your settings under a name, as many as you like, and load them in any game. Kesso's choice comes "
     "with the mod: the settings I play with. You can go back to the default settings at any time.",
     ("setups", 3.5), [("setupbtn", 12, "Save yours, or go back")]),
    ("Your own roles and rules",
     "Add up to 12 roles of your own, such as Subway. Rules give lines their role, for example when every "
     "stop of a tram line is underground. The first rule that fits decides.",
     ("rule", 1.82), [("rulelist", 6.2, "The rule in your list")]),
    ("Arrows and long names",
     "In the Line Manager, Local loop lines show an arrow in place of CW or CCW. If a name is too long for "
     "its row, point at it and it scrolls. You can switch off both on the Options tab.",
     ("manager", 3), [("switches", 4, "Options tab")]),
    ("Roles and names",
     "Change the codes and names of roles and vehicle types. Give towns and goods short names, and "
     "shorten words such as Station to Sta. The Roles list can also show when a line gets each role.",
     ("short", 16 / 9), []),
    ("Vehicles and colors",
     "Name vehicles after their line, and add the model or year. Color lines by role, vehicle type "
     "or cargo. Vehicles can use their line's color.",
     ("vehicles", 16 / 9), [("colors", 16 / 9, "Colors")]),
    ("The line window",
     "Click a role to set it, and type a nickname that the mod can put in the line's name. If you rename a line "
     "yourself, the mod locks its name. In a save that's new to the mod, all your lines start locked, and "
     "you can unlock them all at once.",
     ("panel", 1.6), [("nickname", 10.8, "In the Line Manager")]),
]

img = cover()
img.save(os.path.join(OUT, "0.png"), optimize=True)  # cover (mod grid)
img.save(os.path.join(OUT, "1.png"), optimize=True)  # first gallery image
for i, c in enumerate(CARDS):
    feature(*c).save(os.path.join(OUT, "%d.png" % (i + 2)), optimize=True)
for n in range(len(CARDS) + 2):
    p = os.path.join(OUT, "%d.png" % n)
    print(n, Image.open(p).size, os.path.getsize(p))
