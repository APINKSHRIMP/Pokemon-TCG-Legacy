"""The numbered coins that Goldridge's people (01-66) and the Town Hall club's fifth evening (01-20) give away. Needs Pillow and numpy.

    python Scripts/Utilities/numbered_coins_build.py
"""
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parents[2] / "Image_Assets" / "Coins"
N, INK = 1280, (17, 24, 43, 255)
METALS = [(196, 148, 32), (184, 84, 40), (150, 160, 176), (36, 140, 120), (120, 72, 184), (200, 48, 64), (40, 96, 200), (72, 150, 56), (212, 72, 140), (76, 84, 100)]

def metal(c):
    y, x = np.mgrid[0:N, 0:N] / N
    t = 0.5 + 0.5 * np.sin((x * 1.1 + y * 0.9) * 9.2 + 0.6)
    t = np.clip(t * 0.85 + 0.12, 0, 1)[..., None]
    c = np.array(c, float)
    a = c * 0.72 * (1 - t) + (c * 0.25 + 255 * 0.75) * t
    return Image.fromarray(np.dstack([a, np.full((N, N), 255.0)]).astype(np.uint8), "RGBA")

def pt(a, r, cx=640, cy=600):
    return cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a))

def emblem(kind):
    """White where the ink goes, black where the metal shows."""
    m = Image.new("L", (N, N)); d = ImageDraw.Draw(m)
    if kind == "picks":
        for s in (1, -1):
            d.line([(640 - s * 190, 830), (640 + s * 150, 430)], 255, 46)
            p = [(640 + s * a, b) for a, b in ((-40, 330), (90, 350), (200, 430), (270, 560), (170, 500), (90, 440), (0, 400))]; d.polygon(p, 255)
    elif kind == "pan":
        d.ellipse((380, 400, 900, 800), 255); d.ellipse((440, 440, 840, 720), 0); d.ellipse((470, 500, 810, 740), 255)
        for x, y in ((560, 600), (640, 560), (720, 620), (630, 660)): d.ellipse((x-26, y-26, x+26, y+26), 0)
    elif kind == "nugget":
        d.polygon([(420, 640), (480, 480), (620, 390), (780, 430), (880, 580), (840, 740), (680, 810), (500, 770)], 255)
        d.line([(480, 480), (600, 580), (780, 430)], 0, 16); d.line([(600, 580), (620, 800)], 0, 16); d.line([(600, 580), (850, 650)], 0, 16)
    elif kind == "lantern":
        d.arc((530, 320, 750, 540), 180, 360, 255, 34); d.rectangle((510, 430, 770, 490), 255); d.rectangle((540, 490, 740, 740), 255); d.ellipse((585, 530, 695, 710), 0); d.rectangle((500, 740, 780, 800), 255)
    elif kind == "cable":
        d.line([(340, 470), (940, 350)], 255, 26); d.line([(640, 410), (640, 520)], 255, 30); d.rounded_rectangle((450, 510, 830, 800), 60, 255)
        for x in (490, 605, 720): d.rounded_rectangle((x, 560, x+80, 670), 14, 0)
    elif kind == "dome":
        d.pieslice((420, 380, 860, 820), 180, 360, 255); d.rectangle((380, 600, 900, 650), 255); d.rectangle((420, 650, 860, 790), 255)
        for a in (210, 240, 270, 300, 330): d.line([(640, 600), pt(a, 205)], 0, 14)
        for x in (460, 560, 660, 760): d.rounded_rectangle((x, 680, x+60, 790), 20, 0)
        d.line([(640, 390), (640, 320)], 255, 24)
    elif kind == "fish":
        d.ellipse((400, 470, 780, 730), 255); d.polygon([(750, 600), (900, 460), (870, 600), (900, 740)], 255); d.ellipse((480, 555, 530, 605), 0); d.arc((500, 480, 680, 720), 290, 70, 0, 18)
    elif kind == "peak":
        d.polygon([(340, 790), (590, 370), (700, 560), (770, 470), (940, 790)], 255); d.polygon([(590, 370), (520, 490), (570, 470), (600, 520), (650, 475)], 0)
    elif kind == "cloud":
        for x, y, r in ((500, 640, 110), (630, 540, 140), (780, 620, 125)): d.ellipse((x-r, y-r, x+r, y+r), 255)
        d.rounded_rectangle((390, 640, 905, 750), 55, 255); d.line([(460, 800), (820, 800)], 255, 24)
    elif kind == "crystal":
        for p in ([(640, 340), (730, 470), (700, 790), (580, 790), (550, 470)], [(450, 500), (520, 570), (540, 790), (420, 790), (390, 580)], [(840, 460), (900, 560), (860, 790), (740, 790), (760, 560)]): d.polygon(p, 255)
        d.line([(640, 340), (640, 790)], 0, 14); d.line([(550, 470), (730, 470)], 0, 14)
    elif kind == "card":
        d.rounded_rectangle((460, 350, 820, 820), 30, 255); d.rectangle((560, 400, 780, 590), 0); [d.rectangle((490, y, 525, y+16), 0) for y in range(390, 790, 34)]; [d.rectangle((560, y, 780, y+18), 0) for y in (640, 690, 740)]
    elif kind == "ball":
        d.ellipse((410, 370, 870, 830), 255); d.rectangle((400, 580, 880, 620), 0); d.ellipse((560, 520, 720, 680), 0); d.ellipse((595, 555, 685, 645), 255)
    elif kind == "cup":
        d.pieslice((480, 200, 800, 700), 0, 180, 255); d.rectangle((480, 380, 800, 450), 255); d.arc((390, 400, 550, 600), 80, 280, 255, 30); d.arc((730, 400, 890, 600), 260, 100, 255, 30); d.rectangle((615, 680, 665, 770), 255); d.rectangle((520, 760, 760, 810), 255)
    elif kind == "fan":
        for a, x in ((-24, 500), (0, 640), (24, 780)):
            c = Image.new("L", (N, N)); ImageDraw.Draw(c).rounded_rectangle((540, 370, 740, 660), 24, 255); ImageDraw.Draw(c).rounded_rectangle((570, 400, 710, 520), 10, 0)
            c = c.rotate(-a, center=(640, 900), resample=Image.Resampling.BICUBIC); m.paste(0, mask=c.point(lambda v: 255 if v else 0)) if 0 else m.paste(c, mask=c)
    return m

def coin(name, number, kind, colour):
    im = Image.new("RGBA", (N, N)); face = metal(colour); d = ImageDraw.Draw(face)
    for r, w in ((600, 22), (468, 14)): d.ellipse((640-r, 640-r, 640+r, 640+r), None, INK, w)
    for i in range(48):
        x, y = pt(i * 7.5, 532, 640, 640); r = 15 if i % 4 == 0 else 8; d.ellipse((x-r, y-r, x+r, y+r), INK)
    m = emblem(kind); hi = Image.new("RGBA", (N, N), (255, 255, 255, 190)); face.paste(hi, (10, 12), m.point(lambda v: v * 190 // 255)); face.paste(Image.new("RGBA", (N, N), INK), mask=m)
    d.rounded_rectangle((520, 868, 760, 1010), 50, INK); f = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 116); d.text((640, 938), "%02d" % number, (255, 250, 225), f, anchor="mm")
    mask = Image.new("L", (N, N)); ImageDraw.Draw(mask).ellipse((8, 8, 1272, 1272), 255); im.paste(face, mask=mask)
    im.resize((320, 320), Image.Resampling.LANCZOS).save(OUT / f"{name} {number:02d}.webp", quality=88, method=6)

if __name__ == "__main__":
    old, sea, top = ("picks", "pan", "nugget", "lantern"), ("fish", "dome", "cable"), ("peak", "cloud", "crystal", "card")
    for i in range(1, 67):
        group = old if i <= 24 else sea if i <= 42 else top
        coin("Goldridge", i, group[i % len(group)], METALS[(i * 3 + i // 10) % len(METALS)])
    for i in range(1, 21):
        coin("TCG Club", i, ("ball", "cup", "fan")[i % 3], METALS[(i * 7 + 2) % len(METALS)])
