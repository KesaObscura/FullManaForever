# The moving pictures of the CurseForge description and the README (960x540), in the style of the
# gallery images: title, one line, the recording in a blue frame, a gold caption for each moment.
# Usage: python3 tools/gifs.py <work dir>/ [one-fight ...]
# The work dir holds clips/ (recordings of the addon, 10 frames per second are used) and gets
# out/*.gif. Needs Pillow, numpy, ffmpeg and the Inter fonts. Not part of the addon zip.
import os
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gallery as g

W, H, FPS = 960, 540, 10
# the areas where the addon draws are taken from every picture, the water around them only from every
# REST-th one (smaller file); colour changes up to CALM are left out in the addon areas
REST, CALM = 10, 8

# file, clip, start in s, crop (x, y, w, h), first and last picture, seconds the last one stays,
# title, line below, captions [(from picture, text)],
# areas of the crop where the addon and the cast bar are: (x0, y0, x1, y1), then from which picture
# up to before which one something is drawn there (nothing given: always)
CLIPS = {
    "one-fight": ("full-mana-forever-one-fight", "one-fight.mp4", 2.4, (360, 250, 1300, 380), 7, 133, 1.0,
                  "Never waste a mana potion", "It lights up when it fits your missing mana.",
                  [(7, "Five-second rule: it counts down after a spell"), (21, "Casting: the darker part is the cost"),
                   (45, "Slightly down: a small potion fits"), (85, "Lower: a strong one fits"),
                   (116, "And your own mana spells")],
                  [(670, 0, 1010, 165, (45, 999)), (510, 0, 670, 165, (116, 999)), (0, 170, 1010, 218), (1010, 175, 1100, 210), (1135, 175, 1300, 210),
                   (395, 212, 640, 252),
                   (235, 280, 795, 360, (21, 51), (60, 89), (91, 120))]),
    "see-it-coming": ("see-it-coming-mana-potion", "see-it-coming-mana-potion.gif", 0, (0, 0, 425, 133), 5, 108, 1.0,
                      "See it coming", "Grey with a countdown, then it lights up.",
                      [(5, "Potion still on cooldown"), (15, "Ready in a few seconds"), (64, "Ready")],
                      [(224, 2, 294, 70, (15, 999)), (28, 68, 294, 92), (294, 72, 332, 90), (348, 72, 411, 90),
                       (112, 92, 208, 104)]),
    "five-second-rule": ("five-second-rule-live-regen", "five-second-rule-live-regen.gif", 0, (0, 0, 425, 133), 0, 99, 1.0,
                         "Five-second rule at a glance", "Gold strip and seconds after every spell, then your regen runs again.",
                         [(0, "Before the spell"), (15, "Right after a spell: lower regen"),
                          (64, "5 s later: your regen runs again"), (77, "Next spell: it starts over")],
                         [(224, 2, 294, 70, (15, 999)), (12, 72, 28, 92, (15, 64), (77, 999)), (28, 68, 294, 92),
                          (294, 72, 332, 90), (348, 72, 411, 90), (112, 92, 208, 104)]),
    "cast-cost": ("see-what-your-cast-costs", "see-what-your-cast-costs.gif", 0, (0, 0, 468, 133), 13, 99, 0.8,
                  "See what your cast costs", "The darker end of the bar is what this spell takes.",
                  [(13, "First cast"), (39, "Second cast"),
                   (63, "Third cast"), (93, "Fourth cast")],
                  [(286, 0, 356, 70, (93, 999)), (356, 0, 426, 70, (40, 56), (63, 999)), (12, 72, 28, 92, (39, 999)),
                   (28, 68, 426, 94), (426, 72, 464, 90), (174, 92, 280, 104),
                   (110, 116, 340, 133)]),
}

# where the icons and the cast bar are in the finished picture (x0, y0, x1, y1): their colours come first
COLOURS = {"one-fight": (200, 138, 730, 380)}


def pictures(clip, start, crop):
    x, y, w, h = crop
    cmd = ["ffmpeg", "-v", "error", "-ss", str(start), "-i", g.BASE + "clips/" + clip, "-vf",
           "fps=%d,crop=%d:%d:%d:%d" % (FPS, w, h, x, y), "-f", "rawvideo", "-pix_fmt", "rgb24", "-"]
    raw = subprocess.run(cmd, check=True, capture_output=True).stdout
    return np.frombuffer(raw, np.uint8).reshape(-1, h, w, 3)


def make(key):
    out, clip, start, crop, first, last, hold, title, line, captions, areas = CLIPS[key]
    pics = pictures(clip, start, crop)[first:last + 1]
    pw = 864
    ph = round(pw * crop[3] / crop[2])
    x, y = (W - pw) // 2, 138
    base = g.background(W, H, W // 2, y + ph // 2)
    d = ImageDraw.Draw(base)
    d.text((48, 32), title, font=g.font(g.TITLE, 46), fill=g.WHITE)
    d.text((50, 91), line, font=g.font(g.MED, 21), fill=g.SUB)
    g.footer(base, 48)
    os.makedirs(g.BASE + "out", exist_ok=True)
    path = g.BASE + "out/" + out + ".gif"
    scenes, kept, done = {}, None, []
    shown = None
    for n, pic in enumerate(pics, first):
        pic = pic.astype(np.int16)
        now = [a[:4] for a in areas if len(a) == 4 or any(at <= n < end for at, end in a[4:])]
        live = np.zeros(pic.shape[:2], bool)
        for x0, y0, x1, y1 in now:
            live[y0:y1, x0:x1] = True
        if kept is None:
            kept = pic.copy()
        else:
            diff = np.abs(pic - kept).max(axis=2)
            moved = live & (diff > CALM)
            if (n - first) % REST == 0 or n == last or now != shown:
                moved[:] = True
            kept[moved] = pic[moved]
        shown = now
        text = [t for at, t in captions if at <= n][-1]
        im = Image.fromarray(kept.astype(np.uint8)).resize((pw, ph), Image.LANCZOS)
        if text not in scenes:
            bg = base.copy()
            g.panel(bg, im, x, y, 14)
            ImageDraw.Draw(bg).text((W // 2, y + ph + 14), text, font=g.font(g.SEMI, 26), fill=g.GOLD, anchor="ma")
            scenes[text] = bg
        bg = scenes[text].copy()
        mask = Image.new("L", im.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, pw - 1, ph - 1), 14, fill=255)
        bg.paste(im, (x, y), mask)
        done.append(bg)
    done += [done[-1]] * round(hold * FPS)
    sheet = done[::6]
    if key in COLOURS:
        for im in done[::6]:
            part, tiles = im.crop(COLOURS[key]), Image.new("RGB", (W, H))
            for i in range(0, W, part.width):
                for j in range(0, H, part.height):
                    tiles.paste(part, (i, j))
            sheet += [tiles] * 3
    else:
        sheet = done
    pal = g.BASE + "out/" + out + "-palette.png"
    raw = ["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (W, H),
           "-r", str(FPS), "-i", "-"]
    subprocess.run(raw + ["-vf", "palettegen=stats_mode=full", pal], check=True,
                   input=b"".join(im.tobytes() for im in sheet))
    subprocess.run(raw + ["-i", pal, "-lavfi", "paletteuse=dither=none:diff_mode=rectangle", "-loop", "0", path],
                   check=True, input=b"".join(im.tobytes() for im in done))
    os.remove(pal)
    print(path, os.path.getsize(path))


if __name__ == "__main__":
    for key in CLIPS:
        if g.only(key):
            make(key)
