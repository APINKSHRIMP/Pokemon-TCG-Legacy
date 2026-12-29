"""Moving pictures for blocks of tiles on the map sheets: fountains, flags, awnings, wind turbines, the windmill, torches.

    python Scripts/Utilities/Living_Maps/frames.py

Writes Map_Data/Living/<sheet>_Frames.png and Map_Data/Living/Frames.json (World_Tile_FX.gd reads them): every map that uses
such a block shows it moving, wherever it stands. Frames drawn by hand: put the strip (frames side by side, each the size of
the block) in HAND_DRAWN and run this again.
"""
import json
import math
import os

import numpy as np
from PIL import Image

PROJECT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
SHEETS = "Image_Assets/Map_Sheets/Image_Sheets/"
OUT = os.path.join(PROJECT, "Map_Data", "Living")
T = 16
MAX_ACROSS = 240   # tiles in a row of the picture
HAND_DRAWN = {}    # (sheet, column, row): picture of the strip


def noise(seed, w, h):
    return np.random.default_rng(seed).random((h, w))


def smooth(field, x, y):
    """`field` read between its cells, wrapping round at its edges."""
    h, w = field.shape
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - x0, y - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = field[y0 % h, x0 % w] * (1 - fx) + field[y0 % h, (x0 + 1) % w] * fx
    b = field[(y0 + 1) % h, x0 % w] * (1 - fx) + field[(y0 + 1) % h, (x0 + 1) % w] * fx
    return a * (1 - fy) + b * fy


def paint(a, mask, colour):
    a[mask] = tuple(colour) + (255,)


def fountain(a, count):
    """The octagon basin with a jet at its back: strands run down, spray where they land, rings run out to the stone."""
    r, g, b = (a[..., i].astype(int) for i in range(3))
    water = (b > 200) & (b > r + 100)
    ys, xs = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    cx, top, land = 31.5, 0, 24
    half = 4.2 + np.clip(ys - top, 0, 40) * 0.30
    fall = water & (np.abs(xs - cx) < half) & (ys < land - 0.045 * (xs - cx) ** 2 + 1)
    pool = water & ~fall
    deep, mid, light, pale, foam = (48, 160, 222), (61, 184, 252), (92, 208, 255), (160, 230, 255), (240, 251, 255)
    field = noise(3, 16, 8)
    edge = np.zeros(a.shape[:2])
    solid = pool | fall
    for n in range(1, 5):
        inner = solid.copy()
        for dx, dy in ((n, 0), (-n, 0), (0, n), (0, -n)):
            inner &= np.roll(np.roll(solid, dx, 1), dy, 0)
        edge[solid & ~inner & (edge == 0)] = n
    out = []
    for i in range(count):
        t = i / count
        f = a.copy()
        paint(f, pool, mid)
        paint(f, pool & (edge > 0) & (edge < 4), deep)
        far = np.hypot((xs - cx) / 1.0, (ys - land) / 0.78)
        ring = np.mod(far / 9.0 - t, 1.0)
        torn = smooth(field, xs * 0.45, ys * 0.45)
        paint(f, pool & (ring < 0.13) & (far > 9) & (torn > 0.22), light)
        paint(f, pool & (ring < 0.13) & (far > 9) & (far < 17) & (torn > 0.45), pale)
        strand = smooth(field, xs * 0.62, (ys - t * 16) * 0.5)
        thin = smooth(noise(8, 32, 8), xs * 0.95, (ys - t * 32) * 0.25)
        paint(f, fall, light)
        paint(f, fall & (strand < 0.42), mid)
        paint(f, fall & (thin > 0.60), pale)
        paint(f, fall & (thin > 0.80), foam)
        rim = fall & (np.abs(xs - cx) > half - 1.1) & (strand > 0.35)
        paint(f, rim, pale)
        spray = smooth(noise(5, 16, 4), xs * 0.5 + 2, t * 4 + ys * 0.0)
        front = land - 0.045 * (xs - cx) ** 2
        paint(f, water & (np.abs(xs - cx) < 12) & (ys > front - 1.2 - 2.6 * spray) & (ys < front + 1.2 + 2.2 * (1 - spray)), foam)
        crown = smooth(noise(6, 16, 4), xs * 0.7, t * 4 + ys * 0.0)
        paint(f, fall & (ys < 1 + 2.4 * crown), foam)
        out.append(f)
    return out


def banner(boxes, sway=1.0, fold=0.10):
    """Cloth hanging from a rod in each box (left, top, right, bottom): it swings and folds more the lower it hangs."""
    def make(a, count):
        out = []
        for i in range(count):
            f = a.copy()
            for n, (x0, y0, x1, y1) in enumerate(boxes):
                cloth = a[y0:y1, x0:x1].copy()
                f[y0:y1, x0:x1] = 0
                for y in range(cloth.shape[0]):
                    down = y / (cloth.shape[0] - 1)
                    turn = 2 * math.pi * (i / count) + n * 1.9 - down * 2.4
                    move = round(sway * down * (0.35 + math.sin(turn)))
                    line = cloth[y].copy()
                    along = np.arange(line.shape[0]) / line.shape[0]
                    shade = 1 + fold * (0.3 + 0.7 * down) * np.round(np.sin(turn + along * 5.0) * 1.4) / 1.4
                    line[:, :3] = np.clip(line[:, :3] * shade[:, None], 0, 255)
                    here = line[:, 3] > 0
                    to = np.arange(line.shape[0])[here] + x0 + move
                    ok = (to >= 0) & (to < a.shape[1])
                    f[y0 + y, to[ok]] = line[here][ok]
            out.append(f)
        return out
    return make


def awning(boxes, fold=0.07, hem=2):
    """Stretched cloth: a soft fold runs along it and its lower edge lifts by a pixel."""
    def make(a, count):
        out = []
        for i in range(count):
            f = a.copy()
            for x0, y0, x1, y1 in boxes:
                part = f[y0:y1, x0:x1]
                xs = np.arange(x1 - x0)
                for y in range(y1 - y0):
                    turn = 2 * math.pi * (i / count) - xs * 0.16 + y * 0.10
                    shade = 1 + fold * np.round(np.sin(turn) * 1.5) / 1.5
                    seen = part[y, :, 3] == 255
                    part[y, seen, :3] = np.clip(part[y, seen, :3] * shade[seen, None], 0, 255)
                if hem:
                    lift = np.sin(2 * math.pi * (i / count) - xs * 0.16) > 0.45
                    for x in xs[lift]:
                        column = part[:, x].copy()
                        full = np.flatnonzero(column[:, 3] == 255)
                        if full.size > hem + 2:
                            low = full[-1]
                            part[low - hem:low, x] = column[low - hem + 1:low + 1]
                            part[low, x] = 0
            out.append(f)
        return out
    return make


def line_of(shape, x0, y0, x1, y1, wide0, wide1):
    ys, xs = np.mgrid[0:shape[0], 0:shape[1]]
    dx, dy = x1 - x0, y1 - y0
    long2 = max(dx * dx + dy * dy, 0.01)
    along = np.clip(((xs - x0) * dx + (ys - y0) * dy) / long2, 0, 1)
    far = np.hypot(xs - x0 - along * dx, ys - y0 - along * dy)
    side = ((xs - x0) * dy - (ys - y0) * dx) / math.sqrt(long2)
    return far <= wide0 + (wide1 - wide0) * along, side


def grown(m):
    out = m.copy()
    out[1:] |= m[:-1]; out[:-1] |= m[1:]; out[:, 1:] |= m[:, :-1]; out[:, :-1] |= m[:, 1:]
    return out


def small_turbine(a, count):
    ys, xs = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    clean = a.copy()
    clean[(xs >= 12) & (ys >= 11) & (ys < 20)] = 0
    clean[(xs >= 9) & (ys >= 17) & (ys < 23)] = 0
    out = []
    for i in range(count):
        f = clean.copy()
        blades = np.zeros(a.shape[:2], bool)
        for k in range(3):
            turn = 2 * math.pi * (i / count + k) / 3
            blades |= line_of(a.shape, 10, 16, 10 + 5.2 * math.sin(turn), 16 - 6.4 * math.cos(turn), 0.62, 0.62)[0]
        paint(f, grown(blades) & ~blades, (62, 72, 104))
        paint(f, blades, (255, 251, 255))
        paint(f, (np.abs(xs - 10) + np.abs(ys - 16)) < 1, (115, 186, 180))
        out.append(f)
    return out


def big_turbine(a, count):
    ys, xs = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    clean = a.copy()
    clean[xs <= 16] = 0
    out = []
    for i in range(count):
        f = clean.copy()
        for k in range(3):
            turn = 2 * math.pi * (i / count + k) / 3
            blade, side = line_of(a.shape, 17, 26, 17 + 12 * math.sin(turn), 26 - 19 * math.cos(turn), 2.3, 0.7)
            paint(f, grown(blade) & ~blade, (66, 78, 76))
            paint(f, blade, (178, 194, 174))
            paint(f, blade & (side < 0.2), (245, 245, 245))
            paint(f, blade & (side > 1.0), (133, 150, 148))
        hub = np.hypot(xs - 17, ys - 26)
        paint(f, hub < 3.2, (66, 78, 76))
        paint(f, hub < 2.3, (214, 224, 226))
        out.append(f)
    return out


def windmill(a, count):
    """The old mill: its six sails are lifted off the tower, one good one is copied round, and they turn a sixth of the way."""
    h, w = a.shape[:2]
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    cx, cy, flat = 143 - 32, 104.4 + 48, 0.75
    r, g, b = (a[..., i].astype(int) for i in range(3))
    dark = (a[..., 3] > 0) & (r < 104) & (g < 96) & (b < 74)
    angles = [math.atan2(y / flat, x) for x, y in ((97, -26), (14.5, -76), (-82, -44), (-97, 26), (-14.5, 76), (82, 44))]
    ux, uy = xs - cx, (ys - cy) / flat
    region = np.hypot(ux, uy) < 38
    for turn in angles:
        along, side = ux * math.cos(turn) + uy * math.sin(turn), np.abs(uy * math.cos(turn) - ux * math.sin(turn))
        region |= (along > 0) & (along < 111) & (side < 25)
    near_roof = (ys < cy - 26) & ~((np.abs(xs - cx - (cy - ys) * 0.19) < 21) & (ys > 74)) & (np.abs(ux) < 72)
    sails = region & (a[..., 3] > 0) & (r < 125) & ~((b > 88) & (r > 100)) & ~(near_roof & ~dark)
    sails &= ~((r > 90) & (r - b > 70))
    tower = a.copy()
    left = np.interp(ys[:, 0], [0, 56, 92, 158, 188, 200, 230], [44, 43, 39, 32, 32, 32, 75])
    right = np.interp(ys[:, 0], [0, 58, 112, 150, 176, 204, 230], [177, 177, 183, 187, 187, 178, 146])
    for y in range(h):
        row, gone = a[y], sails[y]
        known = np.flatnonzero(~gone & (row[:, 3] == 255))
        for x in np.flatnonzero(gone):
            if x < left[y] or x > right[y] or known.size == 0:
                tower[y, x] = 0
            else:
                mirror = int(round(left[y] + right[y] - x))
                if 0 <= mirror < w and not gone[mirror] and row[mirror, 3] == 255:
                    tower[y, x] = row[mirror]
                else:
                    tower[y, x] = row[known[np.argmin(np.abs(known - x))]]
    turn = math.atan2(-26 / flat, 97)
    out = []
    for i in range(count):
        f = tower.copy()
        shade = np.zeros((h, w), bool)
        sail = np.zeros_like(a)
        for k in range(6):
            back = math.radians(60 * (k + i / count))
            # A tenth shorter than painted: that is as far as the map's tiles go on both sides.
            x = 1.11 * (ux * math.cos(back) + uy * math.sin(back))
            y = 1.11 * (-ux * math.sin(back) + uy * math.cos(back))
            sx, sy = np.round(cx + x).astype(int), np.round(cy + y * flat).astype(int)
            ok = (sx >= 0) & (sy >= 0) & (sx < w) & (sy < h)
            along, side = x * math.cos(turn) + y * math.sin(turn), y * math.cos(turn) - x * math.sin(turn)
            ok &= (along > 26) & (along < 106) & (np.abs(side) < 21)
            got = np.zeros((h, w), bool)
            got[ok] = sails[sy[ok], sx[ok]] & dark[sy[ok], sx[ok]]
            sail[got] = a[np.clip(sy, 0, h - 1), np.clip(sx, 0, w - 1)][got]
        moved = np.roll(np.roll(sail[..., 3] > 0, 3, 0), 2, 1)
        shade = moved & (f[..., 3] == 255) & (sail[..., 3] == 0)
        f[shade, :3] = (f[shade, :3] * 0.86).astype(np.uint8)
        f[sail[..., 3] > 0] = sail[sail[..., 3] > 0]
        hub = (np.hypot(ux, uy) < 34) & (a[..., 3] > 0)
        solid = np.where(dark[..., None], a, np.array((62, 64, 48, 255), np.uint8))
        f[hub] = solid[hub]
        out.append(f)
    return out


def flame(w, h, count, seed=1):
    """A little fire `w` by `h`, looping."""
    ys, xs = np.mgrid[0:h, 0:w].astype(float)
    a, b = noise(seed, 32, 8), noise(seed + 1, 32, 8)
    out = []
    for i in range(count):
        t = i / count
        up = (h - 1 - ys) / (h - 1)
        lean = (smooth(noise(seed + 2, 8, 4), np.zeros_like(xs), t * 4 + ys * 0) - 0.5) * 3.0 * up
        body = 1 - np.abs(xs - (w - 1) / 2 - lean) / (w / 2) / np.maximum(1.0 - 0.72 * up, 0.12)
        heat = body * 1.1 + 0.75 * (smooth(a, xs * 0.42, ys * 0.25 + t * 8 * 1.0) - 0.5) + 0.45 * (smooth(b, xs * 0.8, ys * 0.5 + t * 8) - 0.5) - 0.55 * up
        f = np.zeros((h, w, 4), np.uint8)
        for level, colour in ((0.10, (214, 74, 40)), (0.24, (240, 134, 46)), (0.44, (248, 200, 92)), (0.68, (255, 244, 196))):
            paint(f, heat > level, colour)
        out.append(f)
    return out


def torch(a, count):
    ys, xs = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    clean = a.copy()
    r, g, b = (a[..., i].astype(int) for i in range(3))
    fire = (ys < 22) & (r > 215) & (g > 190)
    clean[fire & (ys < 17)] = 0
    paint(clean, fire & (ys >= 17), (140, 52, 30))
    out = []
    for f in flame(11, 20, count):
        c = clean.copy()
        seen = f[..., 3] > 0
        c[1:21, 3:14][seen] = f[seen]
        out.append(c)
    return out


C, V = "Celeste_Harbour", "Verdant_Forest"
FLAGS = banner([(10, 5, 28, 25), (36, 5, 54, 25)])
FLAGS_V = banner([(11, 5, 29, 25), (39, 5, 57, 25)])
# sheet, first column and row, tiles across and down, how, frames, frames a second
BLOCKS = [
    (C, 18, 95, 4, 4, fountain, 8, 11), (V, 29, 21, 4, 4, fountain, 8, 11),
    (C, 14, 95, 4, 2, FLAGS, 12, 7), (V, 22, 24, 4, 2, FLAGS_V, 12, 7),
    (C, 55, 46, 1, 2, small_turbine, 8, 12), (C, 50, 46, 3, 3, big_turbine, 12, 10),
    (C, 50, 33, 6, 2, awning([(0, 0, 96, 32)], hem=0), 12, 6), (C, 50, 37, 6, 2, awning([(0, 0, 96, 32)], hem=0), 12, 6),
    (V, 13, 25, 4, 2, awning([(9, 2, 26, 32), (37, 2, 55, 32)], hem=0), 12, 6),
    (C, 40, 76, 1, 2, torch, 10, 9),
    (V, 19, 29, 14, 15, windmill, 16, 5),
]


def main():
    listed = {}
    for name in dict.fromkeys(b[0] for b in BLOCKS):
        sheet = Image.open(os.path.join(PROJECT, SHEETS, name + ".png")).convert("RGBA")
        strips, x, y, tall, blocks = [], 0, 0, 0, []
        for _, col, row, across, down, make, count, rate in (b for b in BLOCKS if b[0] == name):
            hand = HAND_DRAWN.get((name, col, row))
            if hand:
                strip = Image.open(os.path.join(PROJECT, hand)).convert("RGBA")
                count = strip.width // (across * T)
            else:
                tile = np.asarray(sheet.crop((col * T, row * T, (col + across) * T, (row + down) * T)))
                strip = Image.fromarray(np.concatenate(make(tile, count), axis=1), "RGBA")
            if x + across * count > MAX_ACROSS:
                x, y, tall = 0, y + tall, 0
            strips.append((strip, x, y))
            blocks.append([col, row, across, down, x, y, rate, count])
            x, tall = x + across * count, max(tall, down)
        picture = Image.new("RGBA", (max(s.width + px * T for s, px, _ in strips), (y + tall) * T))
        for strip, px, py in strips:
            picture.paste(strip, (px * T, py * T))
        picture.save(os.path.join(OUT, name + "_Frames.png"), optimize=True)
        listed["res://" + SHEETS + name + ".png"] = {"picture": "res://Map_Data/Living/%s_Frames.png" % name, "blocks": blocks}
        print(name, picture.size)
    with open(os.path.join(OUT, "Frames.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(listed, f, indent=1)


if __name__ == "__main__":
    main()
