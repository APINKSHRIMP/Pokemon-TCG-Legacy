"""The phone's map: the whole world in one picture, put together from the areas in phone_maps.py and the land between them.

    python -B world_map.py            writes the map, the mine's own picture and where everything on them is
    python -B world_map.py --look F   writes them to folder F instead

Import afterwards. The picture is saved at one pixel for every drawn one; places in World_Map.json are counted at two.
"""
import json
import math
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

import phone_maps as pm
from phone_maps import BLUE, CYAN, DIRT, GOLD, GREEN, LYING, NAVY, ORANGE, PURPLE, RED, SLATE, TEAL, WHITE, Sheet, grown, shade
from room_kit import PROJECT

W, H = 1794, 2350   # as tall and wide as the phone's screen
SEA, DASH, RIM, EDGE = (72, 128, 208), (96, 152, 224), (136, 192, 240), (40, 88, 40)
STONE, STONE_LIT, STONE_DARK = (150, 146, 140), (188, 184, 176), (104, 100, 100)
SOIL, SOIL_DARK = (140, 100, 80), (88, 60, 48)

CELESTE = (1010, 1116)
CITY = (165, 1495)
LAKE = (165, 1063)
HARBOUR = (165, 520)
RIDGE = (345, 100)
ISLAND = (1060, 1945)
COLD = (1020, 150)
DEEP = (345, 2130)
LEAGUE = (1435, 580)

# Celeste's island was traced by hand, each part of it at its own zoom: picture = world * scale + offset
TRACED = {"Celeste_Harbour": (0.1755, 462.3, 924.0), "Verdant_Forest": (0.2166, 235.9, 476.3), "Gym_Plaza": (0.2176, 245.4, -46.6)}
TRACED_PINS = {
    (300, 1168): ("Player_House_Downstairs", "Player_House_Upstairs"),
    (378, 1168): ("Ellie_House_Downstairs", "Ellie_House_Upstairs"),
    (542, 1010): ("Alexander_House_Downstairs", "Alexander_House_Upstairs"),
    (538, 1168): ("Card_Mart",),
    (167, 1010): ("Fish_Shop", "Fish_Shop_Downstairs"),
    (708, 1092): ("TownHall", "TownHall_Upstairs"),
    (816, 1093): ("Cafe",),
    (1002, 1043): ("TrainStation",),
    (1072, 1045): ("Hotel",),
    (333, 775): ("Rocket_Mart",),
    (1010, 422): ("Windmill",),
    (625, 213): ("Gym_Challenge_Reception", "Gym_Challenge_Hall"),
}
TRACED_AREA = {"Rocket_Mart": "Verdant_Forest", "Windmill": "Verdant_Forest", "Gym_Challenge_Reception": "Gym_Plaza", "Gym_Challenge_Hall": "Gym_Plaza"}

# What each place is called, where its label goes and what the mist covers until the player has been there (all in drawn pixels)
PLACES = {
    "Gym_Plaza": ("Gym Plaza", (CELESTE[0] + 312, CELESTE[1] + 26), (CELESTE[0] - 90, CELESTE[1] - 90, CELESTE[0] + 720, CELESTE[1] + 198)),
    "Verdant_Forest": ("Verdant Forest", (CELESTE[0] + 312, CELESTE[1] + 420), (CELESTE[0] - 95, CELESTE[1] + 198, CELESTE[0] + 720, CELESTE[1] + 472)),
    "Celeste_Harbour": ("Celeste Harbour", (CELESTE[0] + 312, CELESTE[1] + 792), (CELESTE[0] - 95, CELESTE[1] + 472, CELESTE[0] + 720, CELESTE[1] + 765)),
    "Port_Silver": ("Port Silver", (CITY[0] + 256, CITY[1] + 376), (CITY[0] - 110, CITY[1] - 48, CITY[0] + 610, CITY[1] + 350)),
    "Port_Silver_Lake": ("Port Silver Lake", (LAKE[0] + 256, LAKE[1] + 318), (LAKE[0] - 110, LAKE[1] - 14, LAKE[0] + 600, LAKE[1] + 384)),
    "Goldridge_Harbour": ("Goldridge", (HARBOUR[0] + 220, HARBOUR[1] + 512), (HARBOUR[0] - 120, HARBOUR[1] - 40, HARBOUR[0] + 620, HARBOUR[1] + 484)),
    "Goldridge_Ridge": ("Goldridge Ridge", (RIDGE[0] + 200, RIDGE[1] + 56), (HARBOUR[0] - 120, RIDGE[1] - 90, RIDGE[0] + 500, RIDGE[1] + 372)),
    "Southern_Island": ("Southern Island", (ISLAND[0] + 256, ISLAND[1] + 326), (ISLAND[0], ISLAND[1] + 40, ISLAND[0] + 512, ISLAND[1] + 330)),
    "ColdWaterFishing": ("Cold Water", (COLD[0], COLD[1] + 118), (COLD[0] - 150, COLD[1] - 110, COLD[0] + 150, COLD[1] + 110)),
    "DeepOceanFishing": ("Deep Ocean", (DEEP[0], DEEP[1] + 66), (DEEP[0] - 170, DEEP[1] - 120, DEEP[0] + 170, DEEP[1] + 120)),
    "EX_Hub": ("EX League", (LEAGUE[0], LEAGUE[1] + 272), (LEAGUE[0] - 330, LEAGUE[1] - 290, LEAGUE[0] + 330, LEAGUE[1] + 290)),
}


# ─── Tools ────────────────────────────────────────────────────────────────────
def noise(size, seed, octaves=3):
    """Smooth hills between -1 and 1, `size` pixels across."""
    rng, out, total = np.random.default_rng(seed), np.zeros((H, W)), 0
    for k in range(octaves):
        step = max(2, size >> k)
        grid = Image.fromarray(rng.uniform(-1, 1, (H // step + 3, W // step + 3)).astype("float32"))
        out += np.asarray(grid.resize(((W // step + 3) * step, (H // step + 3) * step), Image.BICUBIC))[:H, :W] / 2 ** k
        total += 1 / 2 ** k
    return np.clip(out / total * 1.6, -1, 1)


def picture(mask):
    return Image.fromarray(mask.astype("uint8") * 255)


def curve(points, closed=False):
    """A smooth line through the points, a step of about a quarter of a pixel at a time."""
    n, out = len(points), []
    for i in range(n if closed else n - 1):
        a, b, c, d = (points[(i + k) % n] if closed else points[min(max(i + k, 0), n - 1)] for k in (-1, 0, 1, 2))
        steps = max(2, int(math.dist(b, c) * 4))
        for s in range(steps):
            t = s / steps
            out.append(tuple(0.5 * (2 * q + (r - p) * t + (2 * p - 5 * q + 4 * r - s4) * t * t + (3 * q - p - 3 * r + s4) * t ** 3)
                             for p, q, r, s4 in zip(a, b, c, d)))
    return out + ([] if closed else [tuple(points[-1])])


def coast(points, still=(), seed=1, rough=9, boxes=()):
    """Land inside the points, its edge bent about; at `still` it stays where it was put. `boxes` are land whatever happens."""
    flat = Image.new("L", (W, H))
    ImageDraw.Draw(flat).polygon(curve(points, True), fill=255)
    flat = np.asarray(flat) > 0
    yy, xx = np.mgrid[0:H, 0:W]
    calm = np.ones((H, W))
    for x, y in still:
        calm = np.minimum(calm, np.clip(np.hypot(xx - x, yy - y) / 40 - 0.15, 0, 1))
    dx, dy = noise(34, seed) * rough * calm, noise(34, seed + 1) * rough * calm
    land = flat[np.clip(yy + dy, 0, H - 1).round().astype(int), np.clip(xx + dx, 0, W - 1).round().astype(int)]
    for x0, y0, x1, y1 in boxes:
        land[y0:y1, x0:x1] = True
    return np.asarray(picture(land).filter(ImageFilter.MedianFilter(5))) > 0


def inland(mask, most):
    """How far every pixel of the land is from its edge, counted no further than `most`."""
    out, left = np.zeros((H, W), int), picture(mask)
    for k in range(most):
        out += np.asarray(left) > 0
        a = np.asarray(left)
        if k % 2:
            left = left.filter(ImageFilter.MinFilter(3))
        else:
            b = a.copy()
            b[1:] &= a[:-1]
            b[:-1] &= a[1:]
            b[:, 1:] &= a[:, :-1]
            b[:, :-1] &= a[:, 1:]
            left = Image.fromarray(b)
    return out


def is_colour(pixels, *colours):
    return np.logical_or.reduce([(pixels == c).all(2) for c in colours])


def open_sea(pixels):
    """The pixels of an area that are the sea round it, and those of its pale edge along the coast: ponds and fountains are neither."""
    wet = picture(is_colour(pixels, SEA, DASH, RIM, (48, 104, 184), (56, 104, 184)))
    wide = Image.new("L", (wet.width + 2, wet.height + 2), 255)
    wide.paste(wet, (1, 1))
    ImageDraw.floodfill(wide, (0, 0), 128)
    round_it, pale = np.asarray(wide)[1:-1, 1:-1] == 128, is_colour(pixels, RIM)
    return round_it & ~pale, round_it & pale


class World(Sheet):
    def __init__(self):
        super().__init__("World_Map", W, H, 1)
        self.areas, self.icons = {}, {}
        self.woods = pm.quilt(W, H)
        self.bends = noise(26, 90)

    def fill(self, mask, colour):
        self.im.paste(colour, (0, 0), picture(mask) if isinstance(mask, np.ndarray) else mask)

    def wood_on(self, mask):
        mask = picture(mask)
        self.im.paste((24, 80, 24), (0, 0), grown(mask, 1))
        self.im.paste(self.woods, (0, 0), mask)

    def pixels(self):
        return np.asarray(self.im).astype(int)

    # ── Areas ──
    def put(self, sheet, at, land=None, joins=()):
        """An area on the map without the sea it was drawn on. `joins` are the sides where its trees run on into the wood outside;
        with all four of them it has no sea."""
        art = np.asarray(sheet.im).astype(int)
        x, y = at
        sea, pale = open_sea(art)
        keep = np.ones((sheet.h, sheet.w), bool) if len(joins) == 4 else ~sea
        if land is not None and len(joins) < 4:
            keep &= ~(pale & land[y:y + sheet.h, x:x + sheet.w])
        under = self.pixels()[y:y + sheet.h, x:x + sheet.w]
        lap = 16
        for side in joins:
            turned = [np.rot90(v, {"left": 0, "top": 1, "right": 2, "bottom": 3}[side]) for v in (art, under, keep)]
            miss = abs(turned[0][:, :lap] - turned[1][:, :lap]).sum(2).astype(float)
            miss[~is_colour(turned[0][:, :lap], *pm.WOODS)] += 4000
            cost = miss.copy()
            for i in range(1, len(cost)):
                before = np.pad(cost[i - 1], 1, constant_values=1e9)
                cost[i] += np.minimum(np.minimum(before[:-2], before[1:-1]), before[2:])
            c = int(cost[-1].argmin())
            for i in range(len(cost) - 1, -1, -1):
                turned[2][i, :c] &= ~is_colour(turned[0][i:i + 1, :c], *pm.WOODS)[0]
                if i:
                    lo = max(0, c - 1)
                    c = lo + int(cost[i - 1][lo:c + 2].argmin())
        self.im.paste(sheet.im, at, picture(keep))
        if sheet.name in PLACES:
            self.areas[sheet.name] = (sheet.scale * 2, x * 2, y * 2)
        for name, u, v in sheet.pins:
            self.icons[name] = (sheet.name, u + x * 2, v + y * 2)

    # ── Lines ──
    def stamp(self, line, half, paint):
        """Along a line: `paint(across, along)` gives the colour, or None."""
        px = self.im.load()
        along, last = 0, line[0]
        for i, (x, y) in enumerate(line):
            u, v = line[min(i + 1, len(line) - 1)], line[max(i - 1, 0)]
            dx, dy = u[0] - v[0], u[1] - v[1]
            long = math.hypot(dx, dy) or 1
            along += math.dist((x, y), last)
            last = (x, y)
            for k in range(-half * 2, half * 2 + 1):
                across = k / 2
                colour = paint(abs(across), along)
                a, b = round(x - dy / long * across), round(y + dx / long * across)
                if colour is not None and 0 <= a < W and 0 <= b < H:
                    px[a, b] = colour

    def railway(self, points):
        line = curve(points)
        self.stamp(line, 6, lambda o, s: (112, 96, 80))
        self.stamp(line, 5, lambda o, s: (128, 88, 64) if s % 4 < 2 and o <= 3.5 else (200, 184, 144))
        self.stamp(line, 3, lambda o, s: (80, 80, 96) if 1.6 < o < 2.6 else None)

    def road(self, points, dashes=True):
        line = curve(points)
        self.stamp(line, 7, lambda o, s: (64, 72, 80))
        self.stamp(line, 6, lambda o, s: (168, 168, 184))
        if dashes:
            self.stamp(line, 1, lambda o, s: WHITE if s % 6 < 3 and o < 0.5 else None)

    def path(self, points, half=4):
        line = curve(points)
        self.stamp(line, half + 2, lambda o, s: (112, 72, 24))
        self.stamp(line, half, lambda o, s: (248, 232, 136))

    def route(self, points):
        """A boat's way over the open sea."""
        away = 0
        for i, (x, y) in enumerate(curve(points)):
            if i and i % 40 == 0:
                x, y = round(x), round(y)
                spot = self.im.crop((x - 3, y - 3, x + 5, y + 5)).get_flattened_data()
                if all(c in self.water for c in spot):
                    away += 1
                    self.d.rectangle((x, y, x + 1, y + 1), fill=(184, 216, 248))

    # ── Things ──
    def sprite(self, rows, x, y, ink):
        """Drawn from letters, its foot in the middle at (x, y)."""
        rows = rows.strip("\n").splitlines()
        wide = max(map(len, rows))
        for j, row in enumerate(rows):
            for i, k in enumerate(row):
                a, b = x - wide // 2 + i, y - len(rows) + 1 + j
                if k in ink and 0 <= a < W and 0 <= b < H:
                    self.im.putpixel((a, b), ink[k])

    def tree(self, x, y, kind=0):
        light, mid, dark = (((136, 208, 104), (72, 160, 64), (24, 80, 24)), ((248, 200, 220), (240, 152, 184), (160, 80, 120)), ((255, 224, 128), (240, 176, 64), (152, 88, 32)))[kind]
        self.sprite(TREE, x, y, {"D": dark, "G": mid, "L": light, "B": (112, 72, 24)})

    def stone(self, x, y, size=0):
        self.sprite(STONES[size], x, y, {"D": STONE_DARK, "G": STONE, "L": STONE_LIT})


TREE = """
..DDDD..
.DGLLGD.
DGLLGGGD
DGLGGGGD
DGGGGGDD
.DGGGDD.
..DDDD..
...BB..."""
STONES = ("""
.DD.
DLGD
DDDD""", """
..DDD..
.DLLGD.
DLLGGGD
DGGGGDD
.DDDDD.""")
PLANE = """
.....................
...NN................
...NRN...............
...NRRNNNNNNNNNNN....
..NNRRWWWWWWWWWBWNN..
.NRRWWWWNNWWWWWWWWWN.
..NNNWWWNSNWWWWWWNN..
.....NNNSSSNNNNNN....
.......NSSSN.........
........NSSSN........
.........NNNN........"""
WHALE = """
..C.C..C.C....
...C.CC.C.....
.....CC.......
.....CC.......
...DDDDDD...D.
..DDDDDDDD.DDD
.DDDDDDDDDDDD.
CDDCDDDCDDCDDC"""


# ─── The land ─────────────────────────────────────────────────────────────────
def moved(at, points):
    return [(at[0] + x, at[1] + y) for x, y in points]


def celeste_land():
    still = moved(CELESTE, [(4, 540), (636, 496)])
    return coast([still[0]] + moved(CELESTE, [
        (-24, 545), (-56, 542), (-78, 512), (-66, 455), (-96, 410), (-104, 368), (-56, 330), (-36, 290), (-52, 235), (-92, 200), (-98, 150), (-60, 110), (-38, 60), (-42, 6), (-24, -44), (30, -56),
        (76, -40), (120, -54), (160, -100), (214, -122), (262, -90), (300, -50), (352, -40), (410, -52), (452, -86), (530, -104), (590, -92), (634, -48), (652, -4), (694, 24), (712, 78), (676, 120),
        (656, 170), (668, 226), (712, 262), (722, 312), (682, 356), (662, 404), (690, 448), (714, 480), (708, 520), (680, 546), (654, 534)]) + [still[1]] + moved(CELESTE, [(620, 470), (320, 440), (30, 480)]), still, 11,
                 boxes=[(CELESTE[0] - 12, CELESTE[1] + 300, CELESTE[0] + 60, CELESTE[1] + 541), (CELESTE[0] + 580, CELESTE[1] + 300, CELESTE[0] + 650, CELESTE[1] + 496)])


def mainland():
    c, l, h, r = CITY, LAKE, HARBOUR, RIDGE
    still = [(c[0], c[1] + 303), (c[0] + 511, c[1] + 323), (h[0] + 447, h[1] + 312), (h[0], h[1] + 312)]
    return coast(
        [still[0]] + moved(c, [(-34, 304), (-66, 282), (-72, 210), (-92, 130), (-80, 30)]) + moved(l, [(-108, 290), (-100, 230), (-74, 170), (-88, 110), (-116, 60), (-106, 0)])
        + moved(h, [(-84, 470), (-82, 410), (-106, 330), (-94, 230), (-112, 130), (-92, 20), (-104, -90), (-72, -190), (0, -270), (70, -330)])
        + moved(r, [(-60, 10), (-10, -36), (90, -64), (200, -56), (300, -70), (400, -44), (456, 30), (442, 130), (476, 220), (446, 310), (462, 390)])
        + moved(h, [(602, 60), (560, 120), (548, 200), (512, 270), (480, 304)]) + [still[2]]
        + moved(h, [(420, 270), (30, 270)]) + [still[3]] + moved(h, [(-20, 326), (-40, 385), (-28, 450), (10, 506)])
        + moved(l, [(64, -12), (112, -34), (176, -44), (232, -22), (286, -14), (340, -36), (404, -56), (462, -46), (500, -22), (546, -12), (584, 30), (590, 84), (552, 126), (538, 176), (552, 216), (592, 246), (604, 300)])
        + moved(c, [(570, -50), (596, 20), (580, 90), (594, 160), (578, 240), (560, 306), (536, 334)]) + [still[1]] + moved(c, [(470, 220), (30, 230)]), still, 21,
        boxes=[(c[0] - 24, c[1] + 150, c[0] + 60, c[1] + 304), (c[0] + 460, c[1] + 150, c[0] + 530, c[1] + 324), (h[0] - 14, h[1] + 200, h[0] + 60, h[1] + 312),
               (h[0] + 400, h[1] + 200, h[0] + 466, h[1] + 312)])


def league_land():
    x, y = LEAGUE
    return coast([(x + 285 * math.cos(a) * (1 + 0.07 * math.sin(3 * a + 1)), y + 238 * math.sin(a) * (1 + 0.08 * math.cos(2 * a))) for a in np.linspace(0, 2 * math.pi, 22, endpoint=False)], (), 31, 12)


ISLETS = [(930, 1068, 30, 20), (874, 1236, 18, 12), (1736, 1690, 24, 17), (1698, 1745, 13, 9), (918, 1740, 34, 23), (883, 1782, 12, 9), (1708, 1905, 28, 19), (973, 1880, 14, 10)]


def islets():
    yy, xx = np.mgrid[0:H, 0:W]
    bent, out = noise(18, 41), np.zeros((H, W), bool)
    for x, y, a, b in ISLETS:
        out |= np.hypot((xx - x) / a, (yy - y) / b) + bent * 0.22 < 1
    return out


def dress(w, land, seed, sandy=0.1, rocky=-0.45, wood=9):
    """Woods up to a changing distance from the sea; the rest is grass, beach or bare rock."""
    deep = inland(land, 40)
    kind, wide = noise(110, seed, 2), noise(40, seed + 1)
    kind[CITY[1] - 60:, :CELESTE[0] - 150] = -1
    trees = land & (deep > wood + wide * 5 + np.where(kind > sandy, 5, 0))
    w.grass(picture(land))
    beach = land & (deep < 8 + wide * 4) & (kind > sandy)
    w.fill((np.asarray(grown(picture(beach), 1)) > 0) & land, (216, 192, 112))
    w.sand(picture(beach))
    crag = land & (deep < 7 + wide * 3) & (kind < rocky)
    w.fill(crag, STONE)
    low = np.zeros_like(crag)
    low[:-4] = crag[:-4] & ~land[4:]
    w.fill(low, STONE_DARK)
    w.wood_on(trees)
    rng = random.Random(seed)
    edge = np.argwhere(land & (deep < 4) & (kind < rocky + 0.25))
    for _ in range(len(edge) // 60):
        y, x = edge[rng.randrange(len(edge))]
        w.stone(int(x), int(y), rng.randrange(2))
    return trees, deep


# ─── Goldridge's mountain ─────────────────────────────────────────────────────
def massif(w, land):
    """The mountain round and between its two maps: their own ground carried on past the edges as in a mirror."""
    yy, xx = np.mgrid[0:H, 0:W]
    bend = noise(60, 51)
    low, high = pm.mountain("Goldridge_Harbour", 0.2, True), pm.mountain("Goldridge_Ridge", 0.25, True)

    def carried(sheet, at):
        art = np.asarray(sheet.im).astype(int)
        u, v = xx - at[0], yy - at[1]
        away = np.maximum(np.maximum(-u, u - sheet.w + 1), np.maximum(-v, v - sheet.h + 1))
        u, v = np.where(u < 0, -1 - u, u), np.where(v < 0, -1 - v, v)
        u, v = np.where(u >= sheet.w, 2 * sheet.w - 1 - u, u), np.where(v >= sheet.h, 2 * sheet.h - 1 - v, v)
        return art[np.clip(v, 0, sheet.h - 1), np.clip(u, 0, sheet.w - 1)], away
    (bottom, by_low), (top, by_high) = carried(low, HARBOUR), carried(high, RIDGE)
    bottom[is_colour(bottom, SEA, DASH, RIM, EDGE)] = DIRT
    lying = noise(46, 55) + (HARBOUR[1] - 100 - yy) / 240 > 0.2
    bare = np.where(lying[..., None], LYING, DIRT)
    top = np.where(((by_high > 20 + bend * 14) | (yy >= RIDGE[1] + high.h))[..., None], bare, top)
    bottom = np.where((yy < HARBOUR[1])[..., None], bare, bottom)
    ground = np.where((by_high < 40)[..., None] | (yy < HARBOUR[1] - 40)[..., None], top, bottom)
    here = land & (yy < HARBOUR[1] + 318 + bend * 26) & ((yy < HARBOUR[1] + 311) | (xx < HARBOUR[0] + 200))
    w.im.paste(Image.fromarray(ground.astype("uint8")), (0, 0), picture(here))
    foot = np.zeros_like(here)
    foot[:-7] = here[:-7] & ~land[7:]
    w.fill(foot, SOIL)
    foot[:-2] = here[:-2] & ~land[2:]
    w.fill(foot, SOIL_DARK)
    return here


def range_of_peaks(w, here):
    """Mountains on every side of the plateau at the top, and the high ones between it and the harbour."""
    rng, (x, y), (a, b) = random.Random(77), RIDGE, HARBOUR
    tops = [(x + 30, y + 8, 40, 62), (x + 104, y + 12, 50, 80), (x + 190, y + 16, 64, 98), (x + 276, y + 12, 50, 76), (x + 352, y + 10, 42, 64)]
    tops += [(x - 62, y + 74, 40, 62), (x - 108, y + 128, 44, 66), (x - 38, y + 142, 34, 48), (x - 160, y + 190, 46, 70), (x - 84, y + 206, 42, 60), (x - 214, y + 262, 44, 66), (x - 140, y + 270, 46, 68),
             (x - 52, y + 282, 40, 58), (x - 236, y + 330, 36, 50), (x + 434, y + 116, 24, 38), (x + 402, y + 188, 36, 66), (x + 446, y + 214, 26, 42), (x + 424, y + 290, 34, 50)]
    tops += [(x + 14, y + 352, 38, 54), (x + 112, y + 346, 46, 60), (x + 206, y + 356, 42, 50), (x + 312, y + 348, 48, 62), (x + 404, y + 356, 40, 54)]
    tops += [(a + 6, b - 24, 48, 66), (a + 86, b - 14, 56, 84), (a + 172, b - 22, 50, 74), (a + 250, b - 6, 58, 92), (a + 340, b - 26, 46, 62), (a + 408, b - 8, 60, 90), (a + 492, b - 18, 52, 72), (a + 566, b - 2, 40, 56)]
    firs = [(int(u), int(v)) for v, u in np.argwhere(here) if v < b - 4]
    for _ in range(170):
        u, v = firs[rng.randrange(len(firs))]
        if not (x < u < x + 400 and y < v < y + 300) and here[min(v + 8, H - 1), u] and v > y - 40:
            tops.append((u, v, 0, 0))
    for k, (u, v, half, tall) in enumerate(sorted(tops, key=lambda t: t[1])):
        if half:
            peak(w, u, v, half, tall, k + 3)
        else:
            w.fir(u, v, v < b - 60)


def peak(w, x, base, half, tall, seed):
    """A snowy top, lit from the left."""
    rng = random.Random(seed)
    left, right, y = [], [], 0
    a = b = 1.0
    for y in range(tall):
        a += half / tall + rng.uniform(-0.9, 0.9)
        b += half / tall + rng.uniform(-0.9, 0.9)
        left.append(max(1, round(a)))
        right.append(max(1, round(b)))
    ridge, snow = 0.0, [tall * 0.5 + 9 * math.sin(k * 0.55 + seed) + rng.uniform(-3, 3) for k in range(half * 3)]
    for y in range(tall):
        ridge += rng.uniform(-0.8, 0.9)
        for u in range(-left[y], right[y] + 1):
            shaded = u > ridge * 0.6 + y * 0.1
            white = y < snow[u + half + half // 2]
            colour = ((200, 216, 236) if shaded else (248, 252, 255)) if white else (SOIL if shaded else (176, 138, 114))
            if u in (-left[y], right[y]):
                colour = SOIL_DARK
            if 0 <= x + u < W:
                w.im.putpixel((x + u, base - tall + y), colour)


# ─── The EX League ────────────────────────────────────────────────────────────
def round_hall(w, x, base, half, roof, tall=12):
    """A round hall with a coloured dome and a flag on top."""
    high = round(half * 0.8)
    w.d.rectangle((x - half, base - tall, x + half, base), fill=(248, 240, 216), outline=NAVY)
    for u in range(x - half + 4, x + half - 3, 6):
        w.d.rectangle((u, base - tall + 4, u + 2, base - 3), fill=(96, 152, 216))
    w.d.rectangle((x - 3, base - 7, x + 3, base), fill=(120, 72, 40), outline=NAVY)
    box = (x - half - 2, base - tall - high, x + half + 2, base - tall + high)
    cap = Image.new("L", (W, H))
    ImageDraw.Draw(cap).ellipse(box, fill=255)
    ImageDraw.Draw(cap).rectangle((x - half - 3, base - tall + 2, x + half + 3, base + high), fill=0)
    w.fill(grown(cap, 1), NAVY)
    w.fill(cap, roof)
    lit = Image.new("L", (W, H))
    ImageDraw.Draw(lit).ellipse((box[0] + half // 4, box[1] + 2, x + half // 4, box[3] - high // 2), fill=255)
    w.fill(ImageChops.multiply(lit, cap), shade(roof, 0.35))
    w.d.line((x - half - 1, base - tall + 1, x + half + 1, base - tall + 1), fill=WHITE)
    w.d.line((x, box[1] - 9, x, box[1]), fill=NAVY)
    w.d.rectangle((x + 1, box[1] - 9, x + 7, box[1] - 5), fill=roof, outline=NAVY)


def league(w, land):
    x, y = LEAGUE
    deep = inland(land, 40)
    bend = noise(30, 61)
    w.fill(land, (216, 192, 112))
    w.sand(picture(land & (deep > 1)))
    w.grass(picture(land & (deep > 13 + bend * 5)))
    yy, xx = np.mgrid[0:H, 0:W]
    warm = ((240, 216, 184), (216, 184, 152), (252, 236, 212))
    ring = np.hypot((xx - x) / 178, (yy - y + 14) / 126)
    paved = ring < 1
    for box in ((x - 13, y + 90, x + 13, y + 154), (x - 236, y - 27, x - 170, y - 3), (x + 170, y - 27, x + 236, y - 3), (x - 13, y - 190, x + 13, y - 120)):
        paved[box[1]:box[3], box[0]:box[2]] = True
    paved &= deep > 16
    w.fill(grown(picture(paved), 1), (152, 112, 80))
    w.paving(picture(paved), warm)
    lawn = (ring < 0.86) & (ring > 0.62) & (abs(xx - x) > 16) & (abs(yy - y + 14) > 14)
    w.fill(grown(picture(lawn), 1), (152, 112, 80))
    w.grass(picture(lawn))

    grove = land & (deep > 20 + bend * 6) & (np.hypot((xx - x) / 236, (yy - y + 14) / 176) + noise(50, 63) * 0.12 > 1) & (yy < y + 92 + noise(24, 65) * 18) & (abs(xx - x) > 44 + noise(30, 66) * 20)
    w.wood_on(grove)

    # the great stadium in the middle
    seats = (RED, WHITE, BLUE, WHITE, GOLD, WHITE, GREEN, WHITE)
    cy = y - 16
    w.d.ellipse((x - 72, cy - 44, x + 72, cy + 56), fill=NAVY)
    w.d.ellipse((x - 71, cy - 43, x + 71, cy + 55), fill=(216, 208, 200))
    w.d.ellipse((x - 72, cy - 50, x + 72, cy + 44), fill=NAVY)
    for k in range(16):
        w.d.pieslice((x - 71, cy - 49, x + 71, cy + 43), k * 22.5, k * 22.5 + 22.5, fill=seats[k % 8])
    for k in (58, 46):
        w.d.ellipse((x - k - 2, cy - 3 - k * 0.65, x + k + 2, cy - 3 + k * 0.65), outline=shade(NAVY, 0.25))
    w.d.ellipse((x - 41, cy - 29, x + 41, cy + 23), fill=NAVY)
    w.d.ellipse((x - 40, cy - 28, x + 40, cy + 22), fill=(120, 200, 104))
    w.d.ellipse((x - 26, cy - 18, x + 26, cy + 12), outline=WHITE)
    w.d.line((x - 39, cy - 3, x + 39, cy - 3), fill=WHITE)
    w.d.ellipse((x - 6, cy - 7, x + 6, cy + 1), fill=RED, outline=WHITE)
    w.d.rectangle((x - 9, cy + 42, x + 9, cy + 55), fill=(88, 56, 40), outline=NAVY)
    for k in range(-3, 4):
        u, v = x + k * 23, round(cy - 3 - 46 * math.sqrt(1 - (k * 23 / 73) ** 2))
        w.d.line((u, v - 11, u, v), fill=NAVY)
        w.d.rectangle((u + 1, v - 11, u + 6, v - 7), fill=seats[(k * 2) % 8], outline=NAVY)

    for u, v, half, roof in ((-128, -84, 24, PURPLE), (128, -84, 24, TEAL), (-62, -118, 20, ORANGE), (62, -118, 20, (232, 96, 160)), (-146, 50, 26, BLUE), (146, 50, 26, RED),
                             (-76, 92, 22, GREEN), (76, 92, 22, GOLD)):
        round_hall(w, x + u, y + v, half, roof)
    # the airfield along the south shore
    a, b = x - 176, y + 158
    w.d.rectangle((a - 6, b - 5, a + 274, b + 27), fill=(104, 168, 64))
    w.d.rectangle((a, b, a + 268, b + 22), fill=(64, 72, 80))
    w.d.rectangle((a + 1, b + 1, a + 267, b + 21), fill=(120, 124, 140))
    for k in range(a + 34, a + 236, 12):
        w.d.line((k, b + 11, k + 6, b + 11), fill=WHITE)
    for side in (a + 5, a + 251):
        for k in range(b + 4, b + 20, 4):
            w.d.line((side, k, side + 12, k), fill=WHITE)
    for box in ((x + 70, y + 146, x + 84, y + 159), (x + 78, y + 136, x + 112, y + 148), (x + 104, y + 126, x + 164, y + 158)):
        w.d.rectangle(box, fill=(120, 124, 140))
    w.sprite(PLANE, x + 134, y + 148, {"N": NAVY, "R": RED, "W": WHITE, "B": CYAN, "S": (168, 184, 208)})
    w.d.rectangle((x + 172, y + 112, x + 216, y + 128), fill=(248, 240, 216), outline=NAVY)
    w.d.rectangle((x + 168, y + 106, x + 220, y + 114), fill=BLUE, outline=NAVY)
    w.d.rectangle((x + 204, y + 88, x + 212, y + 106), fill=(248, 240, 216), outline=NAVY)
    w.d.rectangle((x + 201, y + 80, x + 215, y + 89), fill=CYAN, outline=NAVY)
    # hotels, stalls and guests' houses, gardens between them
    for u, v, tall, colour in ((-222, -82, 40, PURPLE), (-204, -90, 30, TEAL), (-186, -102, 46, ORANGE), (222, -82, 40, RED), (204, -90, 30, GOLD), (186, -102, 46, BLUE),
                               (-120, -148, 34, BLUE), (-102, -156, 44, (232, 96, 160)), (120, -148, 34, GREEN), (102, -156, 44, PURPLE), (-240, 74, 36, RED), (-222, 80, 28, GOLD),
                               (240, 74, 36, TEAL), (222, 80, 28, ORANGE)):
        w.d.rectangle((x + u - 7, y + v - tall, x + u + 7, y + v), fill=shade(colour, 0.15), outline=NAVY)
        for k in range(y + v - tall + 3, y + v - 4, 4):
            w.d.line((x + u - 4, k, x + u + 4, k), fill=(255, 244, 200))
        w.d.rectangle((x + u - 2, y + v - 4, x + u + 2, y + v), fill=NAVY)
    for k in range(5):
        for side in (-1, 1):
            u, v, colour = x + side * 21, y + 104 + k * 11, (RED, GOLD, BLUE, GREEN, PURPLE)[(k + side) % 5]
            w.d.rectangle((u - 5, v - 6, u + 5, v), fill=(248, 240, 216), outline=NAVY)
            w.d.rectangle((u - 6, v - 8, u + 6, v - 4), fill=colour, outline=NAVY)
            for a in range(u - 4, u + 5, 4):
                w.d.line((a, v - 7, a, v - 5), fill=WHITE)
    for u, v, roof in ((-214, -44, TEAL), (-202, -62, RED), (-216, 14, PURPLE), (-208, 32, ORANGE), (214, -44, RED), (202, -62, PURPLE), (216, 14, GOLD),
                       (208, 32, BLUE), (-26, -158, RED), (26, -158, BLUE), (-44, -152, GOLD), (44, -152, TEAL)):
        w.house(x + u, y + v, roof)
    for k in range(40):
        t = k * math.pi / 20
        for wide, high in ((190, 137), (124, 88)):
            u, v = round(x + wide * math.cos(t)), round(y - 12 + high * math.sin(t))
            if w.pixels_at(u - 5, v - 8, u + 6, v + 2) <= {(152, 208, 104), (104, 168, 64), (192, 236, 144)}:
                w.tree(u, v, (0, 1, 0, 2)[k % 4])
    for u, v in ((-262, -10), (-250, 80), (262, 0), (252, 84), (-120, -196), (120, -200), (-190, 150), (0, 216), (90, 208)):
        if land[y + v, x + u]:
            w.palm(x + u, y + v)

    # where everything on the real island is: the plaza in the middle on the stadium, a quarter of its size
    def spot(u, v):
        return round(x + (u - 1120) / 4), round(y - 16 + (v - 1010) / 4)
    w.areas["EX_Hub"] = (0.5, spot(0, 0)[0] * 2, spot(0, 0)[1] * 2)
    for what, u, v, names in (("trophy", 1120, 330, ("EX_Elite_Hall", "EX_Elite_Sidney", "EX_Elite_Phoebe", "EX_Elite_Glacia", "EX_Elite_Drake", "EX_Elite_Final")),
                              ("shop", 640, 800, ("EX_Card_Shop",)), ("bed", 1600, 800, ("EX_Hotel", "EX_Hotel_Room"))):
        w.icon(what, *spot(u, v))
        for name in names:
            w.icons[name] = ("EX_Hub", spot(u, v)[0] * 2, spot(u, v)[1] * 2)


def pixels_at(self, a, b, c, d):
    return set(self.im.crop((a, b, c, d)).get_flattened_data())


World.pixels_at = pixels_at


# ─── The two fishing grounds ──────────────────────────────────────────────────
def cold(w):
    rng = random.Random(14)
    x, y = COLD
    placed = [(x, y, 34)]
    for k in range(700):
        size = 20 if k < 30 else 11 if k < 160 else 5
        a, far = rng.uniform(0, 6.28), rng.uniform(0.42, 1)
        u, v, half = x + 138 * far * math.cos(a), y + 96 * far * math.sin(a), size * rng.uniform(0.7, 1.1)
        if any(math.hypot(u - p, (v - q) * 1.5) < half + r + 3 for p, q, r in placed):
            continue
        placed.append((u, v, half))
        turn = [half * rng.uniform(0.8, 1.08) for _ in range(11)]
        ring = [(u + t * math.cos(i * 0.571), v + t * 0.55 * math.sin(i * 0.571)) for i, t in enumerate(turn)]
        w.d.polygon([(p, q + 3) for p, q in ring], fill=(56, 104, 176))
        w.d.polygon([(p, q + 2) for p, q in ring], fill=(136, 200, 232))
        w.d.polygon(ring, fill=(224, 248, 255), outline=(176, 224, 248))
        if half > 12 and rng.random() < 0.75:
            u, v, tall = round(u), round(v), rng.randrange(8, 15)
            w.d.polygon([(u - 8, v), (u - 1, v - tall), (u + 8, v)], fill=WHITE)
            w.d.polygon([(u + 1, v), (u - 1, v - tall), (u + 8, v)], fill=(168, 208, 240))
    w.icon("sail", x, y)


def deep_water(w):
    x, y = DEEP
    yy, xx = np.mgrid[0:H, 0:W]
    far = np.hypot((xx - x) / 175, (yy - y) / 122) + noise(50, 71) * 0.2
    for edge, by in ((1.0, -0.12), (0.76, -0.25), (0.5, -0.38)):
        there = far < edge
        w.fill(there, shade(SEA, by))
        w.fill(there & w.waves, shade(DASH, by))
        w.water |= {shade(SEA, by), shade(DASH, by)}
    w.sprite(WHALE, x + 74, y + 34, {"D": (40, 56, 96), "C": (184, 216, 248)})
    w.icon("sail", x, y)


# ─── All of it ────────────────────────────────────────────────────────────────
def world():
    w = World()
    w.waves = is_colour(w.pixels(), DASH)
    w.water = {SEA, DASH}
    deep_water(w)
    out = Image.new("L", (W, H))
    ImageDraw.Draw(out).line(curve(moved(LAKE, [(470, 158), (511, 157), (526, 156), (542, 160), (640, 172)])), fill=255, width=13)
    main, home, away, small = mainland() & (np.asarray(out) == 0), celeste_land(), league_land(), islets()
    for land in (main, home, away, small):
        w.shore(picture(land))
    dress(w, main, 101, rocky=-0.35)
    dress(w, home, 202, sandy=0.15)
    dress(w, small, 303, sandy=-0.2, wood=7)
    league(w, away)
    cold(w)

    # the mountain, its peaks and the cable car's line over it
    here = massif(w, main)
    w.put(pm.gold_ridge(), RIDGE)
    range_of_peaks(w, here)
    w.put(pm.gold_harbour(), HARBOUR, main)
    spring = curve(moved(HARBOUR, [(328, -52), (334, -34), (329, -16), (337, 1)]))
    for i, (u, v) in enumerate(spring):
        half = 1 + 5 * i / len(spring)
        w.d.rectangle((round(u - half), round(v), round(u + half), round(v)), fill=(88, 160, 232))
    line = [(RIDGE[0] + 27, RIDGE[1] + 318), (HARBOUR[0] + 268, HARBOUR[1] - 40), (HARBOUR[0] + 322, HARBOUR[1])]
    w.d.line(line, fill=NAVY)
    for u, v in line[:2]:
        w.d.rectangle((u - 1, v - 1, u + 1, v + 9), fill=(168, 168, 184), outline=NAVY)
        w.d.line((u - 4, v - 1, u + 4, v - 1), fill=NAVY)

    # the lake in its wood
    c, l, h = CITY, LAKE, HARBOUR
    w.put(pm.lake(), LAKE, main, ("left", "top", "right", "bottom"))
    w.put(pm.island(), ISLAND)

    # the city's ground, its ring road, the line to Goldridge and the avenue to the lake
    bend = noise(24, 81) * 7
    yy, xx = np.mgrid[0:H, 0:W]
    town = main & (xx > c[0] - 58 + bend) & (xx < c[0] + 552 + bend) & (yy > c[1] - 27 + bend / 2) & (inland(main, 12) > 9)
    w.fill(grown(picture(town), 2), (104, 168, 64))
    w.fill(town, (128, 134, 148))
    west = main & (xx < c[0]) & (xx > c[0] - 34 + bend) & (yy > c[1] + 236)
    w.paving(picture(west))
    w.fill(main & (xx > c[0] + 500) & (xx < c[0] + 546 + bend) & (yy > c[1] + 236), (112, 118, 132))
    w.grass(picture(main & (abs(xx - c[0] - 256) < 20) & (yy > c[1] - 86) & (yy < c[1] - 28)))
    w.road(moved(c, [(4, 145), (-20, 145), (-40, 138), (-46, 116), (-46, 20), (-42, -8), (-22, -18), (60, -18), (256, -18), (450, -18), (516, -18), (534, -8), (538, 16), (538, 118), (532, 140), (508, 145)]), False)
    w.path(moved(c, [(256, -26), (256, -60), (256, -92)]), 6)
    w.railway(moved(c, [(536, 105), (556, 102), (568, 84), (570, 40), (560, -20), (536, -42), (490, -48), (256, -48), (20, -48), (-30, -54), (-56, -90)])
              + moved(l, [(-62, 220), (-56, 60)]) + moved(h, [(-58, 460), (-66, 330), (-58, 262), (-34, 234), (4, 230)]))
    w.d.rectangle((c[0] + 249, c[1] - 53, c[0] + 263, c[1] - 43), fill=(200, 136, 72), outline=(88, 56, 24))
    w.put(pm.city(), CITY, main)
    greys = (SLATE, (120, 132, 156), (96, 104, 124))
    for k, (u, v, tall) in enumerate(((-30, 40, 24), (-15, 52, 18), (-30, 84, 30), (-14, 110, 20), (-28, 200, 26), (-12, 206, 18), (-44, 206, 16), (-28, 240, 20), (1, 41, 30), (511, 41, 24), (524, 60, 18), (523, 190, 26), (511, 197, 20),
                                       (540, 200, 18), (526, 236, 18), (546, 240, 22))):
        w.block(c[0] + u, c[1] + v, 12, tall, greys[k % 3])

    # Celeste's island as Olly drew it
    old = Sheet("", 640, 765, 1)
    old.im = pm.OLD.copy()
    inside = Sheet("", 630, 755, 1)
    inside.im = old.im.crop((5, 5, 635, 760))
    w.put(inside, (CELESTE[0] + 5, CELESTE[1] + 5), home, ("left", "top", "right"))
    for name, (scale, u, v) in TRACED.items():
        w.areas[name] = (scale, u + CELESTE[0] * 2, v + CELESTE[1] * 2)
    for (u, v), names in TRACED_PINS.items():
        for name in names:
            w.icons[name] = (TRACED_AREA.get(name, "Celeste_Harbour"), u + CELESTE[0] * 2, v + CELESTE[1] * 2)
    viaduct(w, c, main, home)
    home_roads(w)

    for way in routes():
        w.route(way)
    return w


def viaduct(w, c, main, home):
    """The railway from Celeste over the water to the city."""
    x, y = CELESTE
    first, last, top = c[0] + 505, x + 8, y + 474
    for u in range(first, last):
        if not (main | home)[top + 24, u]:
            w.d.line((u, top + 20, u, top + 23), fill=(48, 104, 184))
    for u in range(first + 14, last - 4, 20):
        if not (main | home)[top + 27, u]:
            w.d.rectangle((u, top + 20, u + 5, top + 26), fill=(112, 104, 96))
            w.d.rectangle((u + 1, top + 20, u + 4, top + 25), fill=(240, 236, 224))
    w.rails(first, last, top)
    w.rails(x + 634, x + 672, top)
    hill = (x + 684, top + 24)
    for by, colour in ((25, STONE_DARK), (24, STONE), (17, STONE_LIT)):
        w.d.ellipse((hill[0] - by, hill[1] - 6 - by * 1.3, hill[0] + by, hill[1] - 6 + by * 0.4), fill=colour)
    w.d.ellipse((hill[0] - 16, top - 12, hill[0] + 14, top + 2), fill=(104, 168, 64))
    w.d.rectangle((x + 664, top - 1, x + 674, top + 21), fill=(240, 236, 224), outline=(112, 104, 96))
    w.d.rectangle((x + 667, top + 3, x + 674, top + 18), fill=NAVY)


def home_roads(w):
    """Where the two roads that leave Celeste's old picture end."""
    x, y = CELESTE
    for points, end in ((moved((x, y), [(588, 6), (588, -10), (580, -30), (566, -38)]), (x + 560, y - 38)), (moved((x, y), [(6, 531), (-10, 531), (-34, 527)]), (x - 42, y + 524))):
        a, b = end
        w.d.ellipse((a - 15, b - 13, a + 15, b + 13), fill=(152, 208, 104), outline=(24, 80, 24))
        w.road(points)
        w.d.ellipse((a - 11, b - 9, a + 11, b + 9), fill=(168, 168, 184), outline=(64, 72, 80))
        w.d.ellipse((a - 3, b - 2, a + 3, b + 2), fill=(104, 168, 64), outline=(64, 72, 80))


def routes():
    (x, y), (c, d), (g, h), (i, j) = CELESTE, CITY, HARBOUR, ISLAND
    ferry, boat = (x + 448, y + 762), (x + 10, y + 560)
    return [
        [ferry, (x + 420, y + 800), (x + 200, y + 820), (i - 10, j + 100), (i + 28, j + 212)],
        [ferry, (x + 420, y + 790), (x + 120, y + 800), (x - 120, y + 730), (c + 430, d + 352), (c + 335, d + 330)],
        [(x + 120, y + 800), (x - 130, y + 640), (x - 165, y + 300), (x - 170, y - 40), (g + 560, h + 400), (g + 280, h + 455)],
        [boat, (x - 60, y + 590), (x - 160, y + 700), (c + 400, d + 440), (DEEP[0] + 190, DEEP[1] - 30), (DEEP[0] + 16, DEEP[1])],
        [boat, (x - 60, y + 585), (x - 140, y + 420), (x - 130, y + 100), (x - 120, y - 200), (COLD[0] - 40, COLD[1] + 330), (COLD[0], COLD[1] + 60), COLD],
    ]


def written(w, folder, data):
    w.im.save(folder + "World_Map.png", optimize=True)
    pm.gold_mine().save(folder)
    areas = {}
    for name, (label, spot, box) in PLACES.items():
        areas[name] = {"name": label, "label": [v * 2 for v in spot], "mist": [v * 2 for v in box]}
        if name in w.areas:
            scale, x, y = w.areas[name]
            areas[name].update(scale=round(scale, 5), offset=[round(x, 1), round(y, 1)])
    icons = {name: [area, [x, y]] for name, (area, x, y) in w.icons.items()}
    icons["ColdWaterFishing"] = ["ColdWaterFishing", [v * 2 for v in COLD]]
    icons["DeepOceanFishing"] = ["DeepOceanFishing", [v * 2 for v in DEEP]]
    with open(data + "World_Map.json", "w", encoding="utf8", newline="\n") as f:
        f.write('{\n\t"_help": "Written by Scripts/Utilities/Room_Builder/world_map.py",\n\t"areas": {\n')
        f.write(",\n".join("\t\t%s: %s" % (json.dumps(k), json.dumps(v)) for k, v in areas.items()))
        f.write('\n\t},\n\t"icons": {\n')
        f.write(",\n".join("\t\t%s: %s" % (json.dumps(k), json.dumps(v)) for k, v in icons.items()))
        f.write("\n\t}\n}\n")


if __name__ == "__main__":
    look = sys.argv[sys.argv.index("--look") + 1].rstrip("/\\") + "/" if "--look" in sys.argv else None
    written(world(), look or pm.FOLDER, look or PROJECT + "/Map_Data/")
