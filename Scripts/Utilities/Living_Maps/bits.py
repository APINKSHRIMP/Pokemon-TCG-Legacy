"""Draws what Living_Map.gd uses: Living_Bits.png (puffs, wings, petals...), Living_Clouds.png, Living_Flame.png.

    python Scripts/Utilities/Living_Maps/bits.py
"""
import os

import numpy as np
from PIL import Image

import frames

OUT = os.path.join(frames.PROJECT, "Image_Assets", "Map_Objects", "Living")
CELL = 12
PUFFS = {0: ((172, 168, 176), (212, 209, 216)), 1: ((232, 240, 246), (252, 254, 255)), 8: ((120, 114, 120), (152, 146, 152))}


def puff(seed, r, dark, light):
    ys, xs = np.mgrid[0:CELL, 0:CELL].astype(float)
    dice = np.random.default_rng(seed)
    shape = np.zeros((CELL, CELL))
    for _ in range(4 if r > 2 else 1):
        dx, dy = (dice.random(2) - 0.5) * r * 0.9 if r > 2 else (0, 0)
        shape = np.maximum(shape, r * (0.78 if r > 2 else 1) - np.hypot(xs - 5.5 - dx, ys - 5.5 - dy))
    a = np.zeros((CELL, CELL, 4), np.uint8)
    a[shape > 0] = dark + (255,)
    a[(shape > 0) & (np.roll(np.roll(shape, 1, 0), 1, 1) > 0.6) & (ys + xs < 11 + r * 0.5)] = light + (255,)
    return a


def drawn(rows, colours):
    a = np.zeros((CELL, CELL, 4), np.uint8)
    top, left = (CELL - len(rows)) // 2, (CELL - max(map(len, rows))) // 2
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in colours:
                a[top + y, left + x] = tuple(colours[ch]) + (255,)
    return a


def bits():
    sheet = np.zeros((9 * CELL, 8 * CELL, 4), np.uint8)

    def put(col, row, a):
        sheet[row * CELL:(row + 1) * CELL, col * CELL:(col + 1) * CELL] = a

    for row, (dark, light) in PUFFS.items():
        for i in range(8):
            put(i, row, puff(row * 10 + i, (1.3, 2.4, 3.5, 4.6)[i % 4], dark, light))
    wings = (((250, 226, 120), (214, 160, 60)), ((255, 255, 255), (190, 206, 232)), ((132, 190, 250), (70, 116, 206)), ((250, 164, 96), (190, 88, 56)))
    for i, (a, b) in enumerate(wings):
        look = {"a": a, "b": b, "k": (54, 44, 60)}
        put(i * 2, 2, drawn(["aa.aa", "aakaa", ".bkb.", ".b.b."], look))
        put(i * 2 + 1, 2, drawn(["a.a", "aka", "bkb"], look))
    look = {"a": (244, 232, 200), "b": (196, 180, 150)}
    put(0, 3, drawn(["a.a", ".b."], look))
    put(1, 3, drawn([".a.", "aba"], look))
    kinds = {4: ((255, 196, 220), (240, 150, 190)), 5: ((196, 220, 96), (128, 172, 62)), 6: ((216, 150, 70), (170, 98, 48))}
    for row, (a, b) in kinds.items():
        look = {"a": a, "b": b}
        shapes = (["aa", ".b"], [".a", "ab"], ["ab"], ["a", "b"]) if row == 4 else (["aa.", ".bb"], [".a", "ab", "b."], ["aab"], [".aa", "bb."])
        for i in range(8):
            put(i, row, drawn(shapes[i % 4], look if i < 4 else {"a": b, "b": b}))
    white = {"a": (255, 255, 255), "b": (206, 226, 246)}
    put(0, 7, drawn(["a"], white))
    put(1, 7, drawn(["aa", "aa"], white))
    put(2, 7, drawn(["a"], {"a": (255, 246, 214)}))
    for i, rows in enumerate((["..b..", "..a..", "baaab", "..a..", "..b.."], [".b.", "bab", ".b."], ["b"], ["."])):
        put(4 + i, 7, drawn(rows, white))
    # Bubbles stand at the end of the moths.
    put(4, 3, drawn([".b.", "b.b", ".b."], {"b": (214, 244, 255)}))
    put(5, 3, drawn(["bb", "bb"], {"b": (190, 232, 250)}))
    put(6, 3, drawn(["b"], {"b": (224, 248, 255)}))
    Image.fromarray(sheet, "RGBA").save(os.path.join(OUT, "Living_Bits.png"), optimize=True)


def clouds(side=512):
    """A sky that repeats: a few clouds with a paler rim, three map pixels to one of these."""
    ys, xs = np.mgrid[0:side, 0:side].astype(float)
    total = np.zeros((side, side))
    for n, (cells, weight) in enumerate(((4, 1.0), (8, 0.5), (16, 0.28), (32, 0.14), (64, 0.07))):
        total += weight * (frames.smooth(frames.noise(40 + n, cells, cells), xs * cells / side, ys * cells / side) - 0.5)
    out = np.zeros((side, side), np.uint8)
    out[total > np.quantile(total, 0.70)] = 130
    out[total > np.quantile(total, 0.75)] = 255
    Image.fromarray(out, "L").save(os.path.join(OUT, "Living_Clouds.png"), optimize=True)


def flames():
    strip = np.concatenate(frames.flame(14, 16, 10, seed=21), axis=1)
    Image.fromarray(strip, "RGBA").save(os.path.join(OUT, "Living_Flame.png"), optimize=True)


if __name__ == "__main__":
    bits()
    clouds()
    flames()
