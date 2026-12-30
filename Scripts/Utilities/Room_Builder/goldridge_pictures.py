"""The whole of Goldridge's mountain, which goes past while the cable car runs, and the cabins it runs with.

    python -B Scripts/Utilities/Room_Builder/goldridge_pictures.py [--look FOLDER]

Prints the rows of the two stations for TravelCrossing.STATIONS.
"""
import sys

import room_props

room_props.load()

import numpy as np
from PIL import Image, ImageDraw

import map_goldridge as gold
import rocks
import town_kit
from city_kit import City, shift
from room_kit import PROJECT

W, H = 1008, 4416
TOP, BOTTOM = 620, 3890


def share(y, points):
    return float(np.interp(y, [p[0] for p in points], [p[1] for p in points]))


def ride():
    t = gold.Mountain("Mountain", W // 16, H // 16, seed=91)
    t.start()
    t.spawn = (W // 2, TOP)
    t.open = []
    edges = gold.above([gold.contour(500, 700, y, 40, 16, y * 0.013, 12) for y in range(H + 60, 20, -190)], 150)
    tops = [gold.shelf(t, e) for e in edges]
    everywhere = np.ones((H, W), dtype=bool)
    gold.earth(t, everywhere, 17)
    pads = np.zeros_like(everywhere)
    for y in (TOP, BOTTOM):
        pads |= t.drawing(("round", W // 2 - 190, y - 34, W // 2 + 190, y + 70))
    levels = [m & ~n for m, n in zip(tops, tops[1:] + [np.zeros_like(everywhere)])]
    at = lambda e: e(W // 2)
    gold.snow(t, [(m & ~pads, share(at(e), ((0, 0.78), (900, 0.5), (1900, 0.24), (2700, 0.02)))) for m, e in zip(levels, edges) if at(e) < 2700], 60)
    gold.green(t, [(m & ~pads, share(at(e), ((2500, 0.02), (3400, 0.16), (H, 0.36)))) for m, e in zip(levels, edges) if at(e) > 2500], 40)
    gold.pave(t, pads)
    faces = np.zeros_like(everywhere)
    for m in tops:
        faces |= rocks.raise_rock(t, m, rocks.STEP * 3, paint_top=False) & ~m
    cold = [m for m, e in zip(tops, edges) if at(e) < 2300]
    gold.lips(t, tops)
    gold.snowy_lips(t, cold, 9)
    for y, n in ((TOP, 3), (BOTTOM, 1)):
        t.take(W // 2 - 200, y - 150, W // 2 + 200, y + 76)
        t.ground.paste(t.pattern(gold.PAVING, W, H), (0, 0), gold.picture_of(t.drawing(("box", W // 2 - 90, y - 60, W // 2 + 90, y + 30))))
        gold.lit(t, "58_cable_car", n, 136, W // 2, y, gold.boarding_deck)
        if n == 3:
            gold.snow_on_top(t, W // 2, y, gold.drawn("58_cable_car", n, 136), 8)
        for side in (-1, 1):
            (gold.stone_lantern if n == 3 else City.street_lamp)(t, W // 2 + side * 88, y + 12)
    t.take(W // 2 - 26, 0, W // 2 + 26, H)
    for y in range(1150, BOTTOM - 300, 620):
        t.thing(gold.capped(gold.drawn("58_cable_car", 2, 66), 5) if y < 2000 else gold.drawn("58_cable_car", 2, 66), W // 2 + 60, y, depth=16)
    for m, e in zip(levels, edges):
        y = at(e)
        t.grass = m & ~faces & ~pads
        for kinds, chance in ((gold.FROSTED, share(y, ((0, 0.2), (900, 0.42), (1900, 0.6), (2500, 0)))), (gold.PINES, share(y, ((1500, 0), (2500, 0.62), (H, 0.85))))):
            if chance > 0.02:
                gold.pines(t, 8, max(8, y - 290), W - 8, min(H - 8, y + 60), chance, kinds=kinds)
    return town_kit.picture(t, []).convert("RGB")


TALLER = 10
DOORWAY = (14, 33, 32, 66)
INK, WALL, BENCH, FLOOR = (58, 28, 32, 255), (170, 112, 72, 255), (112, 66, 48, 255), (92, 84, 88, 255)
LEAF, RIM, PANE = (214, 62, 54, 255), (240, 104, 84, 255), (150, 208, 238, 255)


def cabin(gap):
    """The cabin from the front, its two doors `gap` px apart (0 = shut), and what glows of it at night."""
    im = gold.drawn("58_cable_car", 4, 46)
    tall = Image.new("RGBA", (im.width, im.height + TALLER))
    tall.paste(im.crop((0, 0, im.width, 52)), (0, 0))
    for y in range(TALLER):
        tall.paste(im.crop((0, 51, im.width, 52)), (0, 52 + y))
    tall.paste(im.crop((0, 52, im.width, im.height)), (0, 52 + TALLER))
    d, glow = ImageDraw.Draw(tall), Image.new("RGBA", tall.size)
    g = ImageDraw.Draw(glow)
    x0, y0, x1, y1 = DOORWAY
    middle = (x0 + x1) // 2
    d.rectangle((x0 - 1, y0 - 1, x1, y1), fill=INK)
    if gap:
        d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=WALL)
        d.rectangle((x0 + 3, y0 + 4, x1 - 4, y0 + 12), fill=PANE, outline=INK)
        d.rectangle((x0, y0 + 20, x1 - 1, y0 + 23), fill=BENCH)
        d.rectangle((x0, y0 + 24, x1 - 1, y1 - 5), fill=(78, 44, 40, 255))
        d.rectangle((x0, y1 - 5, x1 - 1, y1 - 1), fill=FLOOR)
        g.rectangle((x0, y0, x1 - 1, y1 - 1), fill=(255, 190, 110, 105))
    for side in (-1, 1):
        inner = middle + side * gap
        a, b = (x0, inner - 1) if side < 0 else (inner, x1 - 1)
        if b - a < 2:
            continue
        for board in (d, g):
            board.rectangle((a, y0, b, y1 - 1), fill=LEAF if board is d else (0, 0, 0, 0))
        d.line((a, y0, a, y1 - 1), fill=RIM if side < 0 else INK)
        d.line((b, y0, b, y1 - 1), fill=INK if side < 0 else RIM)
        if b - a >= 6:
            d.rectangle((a + 2, y0 + 3, b - 2, y0 + 13), fill=PANE, outline=INK)
            g.rectangle((a + 3, y0 + 4, b - 3, y0 + 12), fill=(255, 224, 140, 255))
    for x in (5, 34):
        g.rectangle((x, 35, x + 6, 43), fill=(255, 224, 140, 255))
    return tall, glow


def cabins():
    """Shut, half open and open side by side, and the same with only its lights."""
    parts = [cabin(gap) for gap in (0, 5, 9)]
    sheets = []
    for which in (0, 1):
        sheet = Image.new("RGBA", (sum(p[0].width for p in parts), parts[0][0].height))
        for i, p in enumerate(parts):
            sheet.paste(p[which], (i * p[0].width, 0))
        sheets.append(sheet)
    return sheets


if __name__ == "__main__":
    folder = sys.argv[2].rstrip("/\\") + "/" if "--look" in sys.argv else PROJECT + "/Image_Assets/Map_Objects/Train/"
    doors, lights = cabins()
    doors.save(folder + "Cable_Cabin.png")
    lights.save(folder + "Cable_Cabin_Open_Lights.png")
    for name, part in zip(("Cable_Car", "Cable_Car_Open_Lights"), cabin(0)):
        part.resize((part.width * 3, part.height * 3), Image.NEAREST).save(folder + name + ".webp", lossless=True)
    ride().save(folder + "Mountain.webp", quality=90, method=6)
    print("STATIONS", TOP - 40, BOTTOM - 40)
