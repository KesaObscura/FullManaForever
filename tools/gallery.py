# CurseForge gallery images (1280x720), the description images and the GitHub social preview
# (1280x640), in the style of the Forever series (1.0.0): dark gradient, one blue glow behind the
# shot, Inter fonts, blue frame, the addon's icon in the footer.
# Usage: python3 tools/gallery.py <work dir>/ [01 02 ... social]
# The work dir holds shots/<name>.png (in-game screenshots, English addon texts) and gets out/*.png.
# Needs Pillow and the Inter fonts (/usr/share/fonts/opentype/inter/). Not part of the addon zip.
import os
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

BASE = (sys.argv[1].rstrip("/") + "/") if len(sys.argv) > 1 and sys.argv[1].endswith("/") else "./"
HERE = os.path.dirname(os.path.abspath(__file__))
W, H = 1280, 720
F = "/usr/share/fonts/opentype/inter/"
TITLE, MED, SEMI = F + "InterDisplay-Bold.otf", F + "Inter-Medium.otf", F + "Inter-SemiBold.otf"
WHITE, BLUE2, SUB, GOLD, FOOT = "#F5F7FC", "#4DA3FF", "#A9B6D3", "#F2C94C", "#8A96B0"
FRAME, INNER, GLOW = "#3D8BFF", "#0A0D14", "#1E5BD8"
ICON = os.path.join(HERE, "..", "icon.tga")


def font(path, size):
    return ImageFont.truetype(path, size)


def background(w, h, cx, cy):
    bg = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(bg)
    a, b = (0x0D, 0x10, 0x18), (0x14, 0x1B, 0x2B)
    for y in range(h):
        t = y / (h - 1)
        d.line([(0, y), (w, y)], fill=tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)))
    glow = Image.new("L", (w, h), 0)
    ImageDraw.Draw(glow).ellipse((cx - 420, cy - 220, cx + 420, cy + 220), fill=int(255 * 0.30))
    glow = glow.filter(ImageFilter.GaussianBlur(140))
    return Image.composite(Image.new("RGB", (w, h), GLOW), bg, glow)


def shot(name, box, scale, blur=()):
    """a crop of an in-game screenshot; blur: boxes (in shot pixels) to blur, e.g. names"""
    im = Image.open(BASE + "shots/" + name).convert("RGB")
    for b in blur:
        im.paste(im.crop(b).filter(ImageFilter.GaussianBlur(10)), b[:2])
    im = im.crop(box)
    return im.resize((int(im.width * scale), int(im.height * scale)), Image.LANCZOS)


def panel(bg, im, x, y, r=18):
    sh = Image.new("RGBA", (im.width + 80, im.height + 80), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((40, 48, im.width + 40, im.height + 48), r, fill=(0, 0, 0, 170))
    sh = sh.filter(ImageFilter.GaussianBlur(16))
    bg.paste(sh, (x - 40, y - 40), sh)
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, im.width - 1, im.height - 1), r, fill=255)
    bg.paste(im, (x, y), mask)
    d = ImageDraw.Draw(bg)
    d.rounded_rectangle((x - 1, y - 1, x + im.width, y + im.height), r, outline=INNER, width=1)
    d.rounded_rectangle((x - 3, y - 3, x + im.width + 2, y + im.height + 2), r + 2, outline=FRAME, width=3)


def footer(bg, x=64):
    d = ImageDraw.Draw(bg)
    ic = Image.open(ICON).convert("RGBA").resize((36, 36), Image.LANCZOS)
    bg.paste(ic, (x, bg.height - 56 - 18), ic)
    d.text((x + 46, bg.height - 56), "Full Mana Forever", font=font(SEMI, 18), fill=FOOT, anchor="lm")


def bracket(bg, x0, x1, y, text):
    """the small gold "fits" bracket of the hero image"""
    d = ImageDraw.Draw(bg)
    d.line([(x0, y - 10), (x0, y), (x1, y), (x1, y - 10)], fill=GOLD, width=3)
    d.text(((x0 + x1) // 2, y + 8), text, font=font(SEMI, 24), fill=GOLD, anchor="mt")


def make(out, title, subtitle, panels, hero=False, top=180):
    """panels: list of (image, caption or ""), placed side by side (or stacked when they are wide)"""
    total_w = sum(p[0].width for p in panels) + 60 * (len(panels) - 1)
    stack = total_w > W - 128
    if stack:
        total_h = sum(p[0].height for p in panels) + 56 * (len(panels) - 1)
        cy = top + total_h // 2
    else:
        cy = top + max(p[0].height for p in panels) // 2
    bg = background(W, H, W // 2, cy)
    d = ImageDraw.Draw(bg)
    if hero:
        l1, l2 = title
        d.text((64, 40), l1, font=font(TITLE, 84), fill=WHITE)
        d.text((64, 128), l2, font=font(TITLE, 84), fill=BLUE2)
        d.text((66, 236), subtitle, font=font(MED, 26), fill=SUB)
    else:
        d.text((64, 48), title, font=font(TITLE, 58), fill=WHITE)
        if subtitle:
            d.text((66, 124), subtitle, font=font(MED, 26), fill=SUB)
    places = []
    if stack:
        y = top
        for im, cap in panels:
            x = (W - im.width) // 2
            panel(bg, im, x, y)
            if cap:
                d.text((x + im.width + 24, y + im.height // 2), cap, font=font(SEMI, 24), fill=GOLD, anchor="lm")
            places.append((x, y))
            y += im.height + 56
    else:
        x = (W - total_w) // 2
        for im, cap in panels:
            panel(bg, im, x, top)
            if cap:
                d.text((x + im.width // 2, top + im.height + 22), cap, font=font(SEMI, 24), fill=GOLD, anchor="mt")
            places.append((x, top))
            x += im.width + 60
    footer(bg)
    os.makedirs(BASE + "out", exist_ok=True)
    bg.save(BASE + "out/" + out, optimize=True)
    return bg, places


def social(shot_im):
    """GitHub social preview, 1280x640: icon, name, line, the hero crop"""
    w, h = 1280, 640
    bg = background(w, h, 900, 330)
    d = ImageDraw.Draw(bg)
    big = BASE + "icon_512.png"  # the 512 px icon from tools/draw_icons.py, sharper than icon.tga
    ic = Image.open(big if os.path.exists(big) else ICON).convert("RGBA").resize((220, 220), Image.LANCZOS)
    bg.paste(ic, (48, 48), ic)
    d.text((300, 70), "Full Mana Forever", font=font(TITLE, 72), fill=WHITE)
    d.text((302, 168), "Never waste a mana potion in WoW Forever", font=font(MED, 32), fill=SUB)
    im = shot_im
    if im.width > 560:
        k = 560 / im.width
        im = im.resize((560, int(im.height * k)), Image.LANCZOS)
    panel(bg, im, w - 48 - im.width, h - 48 - im.height)
    os.makedirs(BASE + "out", exist_ok=True)
    bg.save(BASE + "out/social-preview.png", optimize=True)


def only(name):
    args = [a for a in sys.argv[1:] if not a.endswith("/")]
    return not args or name in args


# ---- the 1.0.0 gallery (FMF-GALLERY-PLAN.md): crops are filled in when the shots arrive ----
# Each entry: file name, title (hero: two lines), subtitle, [(shot, box, scale, caption)], options.
# Boxes are in screenshot pixels (1920x1080); keep scale <= 1.5.
GALLERY = []

if __name__ == "__main__":
    for e in GALLERY:
        if not only(e["key"]):
            continue
        panels = [(shot(s, box, k, e.get("blur", ())), cap) for s, box, k, cap in e["panels"]]
        bg, places = make(e["out"], e["title"], e["sub"], panels, hero=e.get("hero", False), top=e.get("top", 180))
        if e.get("social") and only("social"):
            social(panels[0][0])
