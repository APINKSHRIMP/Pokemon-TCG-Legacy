"""Where everything that Living_Map.gd shows stands: Map_Data/Living/<map>.json, and <map>_Ground.png for footprints.

    python Scripts/Utilities/Living_Maps/living_maps.py SURVEY_FOLDER [MAP ...]

SURVEY_FOLDER holds what Dev_Check --survey saved (do that again first after a map has changed). Chimneys, flowers and trees
are found by their tiles; the rest is in MAPS below, in map pixels. Then import.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

import frames
import shores

OUT = shores.OUT
ART = os.path.join(frames.PROJECT, "Image_Assets", "Map_Objects", "Living")

# (sheet, column, row) of a tile with a chimney's mouth on it, and where in the tile.
CHIMNEYS = {("Celeste_Harbour.png", 37, 51): (13, 4), ("Celeste_Harbour.png", 43, 51): (12, 4),
            ("Celeste_Harbour.png", 29, 60): (10, -2), ("Celeste_Harbour.png", 36, 60): (9, -2)}
STEAM = {("Celeste_Harbour.png", 24, 111): (16, 11)}
FLOWERS = {"Celeste_Harbour.png": [(21, 32, 23, 32), (8, 32, 8, 33), (12, 34, 14, 36), (20, 51, 27, 52), (42, 81, 42, 88), (52, 82, 52, 86), (15, 31, 15, 31)],
           "Verdant_Forest.png": [(56, 11, 56, 22), (28, 21, 28, 22)]}
TREES = {"Celeste_Harbour.png": [(0, 9, 5, 11), (4, 17, 6, 19), (7, 18, 10, 20), (0, 21, 2, 23), (19, 73, 24, 77)],
         "Verdant_Forest.png": [(0, 0, 10, 20), (35, 16, 38, 20)]}
PINK = [(14, 2, 17, 5), (20, 7, 22, 9), (23, 7, 26, 10)]   # on every built sheet
FIRS = [(36, 2, 51, 6), (27, 7, 45, 11), (6, 12, 29, 14)]

GOLD_SMOKE = [(583, 490), (924, 535), (1215, 530), (468, 770), (926, 825), (1354, 804), (1771, 773), (818, 1128), (886, 1128),
              (1177, 1132), (1303, 1120), (1772, 1020), (421, 1368), (1791, 1366)]

MAPS = {
    "Celeste_Harbour": {"clouds": True, "gulls": True, "moths": True, "sand": True, "leaf_gap": 230},
    "Verdant_Forest": {"clouds": True, "moths": True, "leaf_gap": 200},
    "Gym_Plaza": {"clouds": True, "moths": True, "leaf_gap": 230},
    "Goldridge_Harbour": {"clouds": True, "gulls": True, "moths": True, "leaf_gap": 0, "smoke": GOLD_SMOKE, "dark_smoke": [(1057, 822)],
                          "fires": [(1053, 898, 46, 0.5, 0.35)], "snow": [(0, 0, 2240, 420, 110)], "wheel": (1655, 1473, 23),
                          "butterflies": [(700, 1440, 60, 40, 1), (1450, 1450, 60, 40, 1), (1035, 1150, 50, 40, 1)]},
    "Goldridge_Ridge": {"clouds": True, "moths": True, "leaf_gap": 0, "snow": [(0, 0, 1600, 1280, 300)], "snowy": True,
                        "flames": [(600, 755, 0.8)], "fires": [(600, 748, 90, 0.7, 0.35)], "steam": [(600, 728)]},
    "Goldridge_Mine": {"glints": [(447, 105, 60, 40, 3), (510, 85, 80, 55, 5), (590, 100, 60, 45, 4), (375, 175, 40, 30, 1), (648, 160, 40, 30, 1),
                                  (680, 305, 40, 25, 1), (970, 275, 40, 25, 1), (1070, 345, 36, 28, 1), (1040, 600, 50, 40, 2), (992, 670, 36, 28, 1),
                                  (905, 340, 40, 20, 1), (540, 625, 40, 20, 1)]},
    "Southern_Island": {"clouds": True, "gulls": True, "moths": True, "sand": True, "leaf_gap": 0,
                        "butterflies": [(430, 440, 90, 60, 2), (520, 510, 140, 90, 3), (1255, 455, 70, 70, 2), (1250, 545, 90, 70, 2), (1600, 470, 120, 60, 2),
                                        (1290, 640, 90, 50, 1), (1520, 590, 90, 60, 2)]},
    "Port_Silver_Lake": {"clouds": True, "moths": True, "leaf_gap": 0,
                         "butterflies": [(745, 255, 90, 60, 2), (1725, 255, 90, 60, 2), (725, 1280, 100, 60, 2), (1740, 1280, 100, 60, 2), (1060, 1460, 90, 50, 2),
                                         (1410, 1460, 90, 50, 2), (640, 500, 100, 70, 1), (1880, 510, 100, 60, 1), (600, 1000, 110, 70, 1), (980, 1380, 90, 70, 1),
                                         (1890, 980, 110, 60, 1), (860, 680, 170, 60, 1)]},
    # Rooms
    "Goldridge_Inn": {"flames": [(250, 75, 1.0)], "fires": [(250, 68, 130, 0.62, 0.5)]},
    "Hotel": {"flames": [(250, 53, 0.8)], "fires": [(250, 50, 110, 0.55, 0.5)]},
    "Port_Silver_Hotel": {"flames": [(316, 54, 0.8)], "fires": [(316, 50, 110, 0.55, 0.5)]},
    "Port_Silver_Restaurant": {"steam": [(51, 42), (65, 156), (364, 208)]},
    "Cafe": {"steam": [(281, 34)]},
    "Fish_Shop": {"bubbles": [(-30, 100, 130, 48, 5), (362, 100, 130, 48, 5), (-30, 268, 130, 48, 4), (362, 268, 130, 48, 4), (-74, 208, 54, 16, 2), (86, 208, 54, 16, 2),
                              (320, 208, 54, 16, 2), (488, 208, 54, 16, 2)]},
    "Fish_Shop_Downstairs": {"bubbles": [(x, y, 128, 46, 4) for x in (-78, 122) for y in (46, 174, 302)]},
}


def spread(points, gap):
    """Some of the points, none nearer than `gap` to another."""
    kept = []
    order = np.random.default_rng(3).permutation(len(points))
    for i in order:
        x, y = points[i]
        if all((x - a) ** 2 + (y - b) ** 2 >= gap * gap for a, b in kept):
            kept.append((x, y))
    return sorted(kept)


def tiles(cells, wanted):
    """Every tile on the map that `wanted` (sheet, column, row) says yes to: its corner, its size, what it gave."""
    for layer in cells["layers"]:
        size = 16 * (layer["scale"] if not isinstance(layer["scale"], list) else layer["scale"][0])
        for x, y, ax, ay, flip, sheet in layer["cells"]:
            got = wanted(sheet, ax, ay)
            if got is not None:
                yield layer["at"][0] + x * size, layer["at"][1] + y * size, size / 16.0, got, flip


def inside(rects):
    return lambda sheet, x, y: True if any(a <= x <= c and b <= y <= d for a, b, c, d in rects.get(sheet, [])) else None


def wheel(raw, x, y, r):
    """The mill's wheel cut out of the map and turned: eight spokes, so an eighth of the way round comes back to the
    start. Its left half is behind the beam that carries it: the right half stands in for it, and the beam goes back on top."""
    ys, xs = np.mgrid[-r:r + 1, -r:r + 1].astype(float)
    part = np.asarray(raw.crop((x - r, y - r, x + r + 1, y + r + 1)).convert("RGBA"))
    clean = np.where((xs < 0)[..., None], part[:, ::-1], part)
    beam = (xs < -5) & (ys > -4) & (ys < 6)
    count, strip = 6, []
    for i in range(count):
        turn = -np.pi / 4 * i / count
        sx = np.clip(np.round(xs * np.cos(turn) - ys * np.sin(turn)).astype(int) + r, 0, 2 * r)
        sy = np.clip(np.round(xs * np.sin(turn) + ys * np.cos(turn)).astype(int) + r, 0, 2 * r)
        f = clean[sy, sx].copy()
        f[np.hypot(xs, ys) > r - 0.5] = 0
        f[beam] = part[beam]
        strip.append(f)
    Image.fromarray(np.concatenate(strip, axis=1), "RGBA").save(os.path.join(ART, "Living_Wheel.png"), optimize=True)
    return ["Living_Wheel.png", x + 0.5, y + 0.5, 0, count, 5.0]


def build(survey, name):
    rules = MAPS[name]
    cells = json.load(open(os.path.join(survey, name + "_cells.json"), encoding="utf-8"))
    raw = Image.open(os.path.join(survey, name + "_raw.png")).convert("RGB")
    left, top = round(cells["bounds"][0]), round(cells["bounds"][1])
    out = {"area": [left, top, raw.width, raw.height]}
    for key in ("clouds", "gulls", "moths", "flames", "fires", "steam", "smoke", "dark_smoke", "snow", "glints", "bubbles", "butterflies", "pieces"):
        if rules.get(key):
            out[key] = rules[key]
    for key, tile in (("smoke", CHIMNEYS), ("steam", STEAM)):
        found = {(round(x + (dx if not flip else 16 - dx) * k), round(y + dy * k)) for x, y, k, (dx, dy), flip in tiles(cells, lambda *t: tile.get(t))}
        if found:
            out[key] = out.get(key, []) + sorted(found)
    flowers = spread([(round(x), round(y)) for x, y, *_ in tiles(cells, inside(FLOWERS))], 130)
    if flowers:
        out["butterflies"] = out.get("butterflies", []) + [(x - 36, y - 24, 84, 56, 1) for x, y in flowers]
    if rules.get("leaf_gap"):
        trees = [(round(x), round(y)) for x, y, *_ in tiles(cells, inside(TREES))]
        out["leaves"] = [(x - 50, y - 10, 110, 50, 2) for x, y in spread(trees, rules["leaf_gap"])]
    built = name + ".png"
    pink = spread([(round(x), round(y)) for x, y, *_ in tiles(cells, inside({built: PINK}))] if rules.get("petals") else [], 60)
    if pink:
        out["petals"] = [(x - 24, y - 10, 70, 40, 2) for x, y in pink]
    if "wheel" in rules:
        out["pieces"] = out.get("pieces", []) + [wheel(raw, *rules["wheel"])]
    if rules.get("sand") or rules.get("snowy"):
        a = np.asarray(raw).astype(np.int16)
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        soft = shores.is_sand(a) if rules.get("sand") else (np.minimum(np.minimum(r, g), b) > 200) & (b >= r)
        h, w = soft.shape[0] // 8 * 8, soft.shape[1] // 8 * 8
        share = soft[:h, :w].reshape(h // 8, 8, w // 8, 8).mean(axis=(1, 3))
        ground = np.where(share > 0.6, 80 if rules.get("sand") else 160, 0).astype(np.uint8)
        Image.fromarray(ground, "L").save(os.path.join(OUT, name + "_Ground.png"), optimize=True)
        out["ground"] = name + "_Ground.png"
    with open(os.path.join(OUT, name + ".json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(out, f, separators=(",", ":"))
    print(name, {k: len(v) for k, v in out.items() if isinstance(v, list)})


if __name__ == "__main__":
    for one in sys.argv[2:] or MAPS:
        build(sys.argv[1], one)
