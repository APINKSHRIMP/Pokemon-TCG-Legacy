"""The whole of Goldridge's mountain, which goes past while the cable car runs.

    python -B Scripts/Utilities/Room_Builder/goldridge_pictures.py [--look FOLDER]

Prints the rows of the two stations for TravelCrossing.STATIONS.
"""
import sys

import room_props

room_props.load()

import numpy as np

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
    t = City("Mountain", W // 16, H // 16, seed=91)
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
        gold.lit(t, "58_cable_car", n, 136, W // 2, y)
        if n == 3:
            gold.snow_on_top(t, W // 2, y, gold.drawn("58_cable_car", n, 136), 8)
        for side in (-1, 1):
            t.street_lamp(W // 2 + side * 88, y + 12)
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


if __name__ == "__main__":
    folder = sys.argv[2].rstrip("/\\") + "/" if "--look" in sys.argv else PROJECT + "/Image_Assets/Map_Objects/Train/"
    ride().save(folder + "Mountain.webp", quality=90, method=6)
    print("STATIONS", TOP - 40, BOTTOM - 40)
