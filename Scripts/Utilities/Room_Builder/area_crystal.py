"""Holon's last two maps. The crystal island is jungle with a rim of rose sand that hardly anybody has set foot on: narrow paths from
clearing to clearing, a lagoon under a waterfall, crystals that get bigger the nearer you come to the cave in the rock up north.
The people have a jetty, a few tents by the beach and a wreck.
The crystal cave goes round an underground lake, through five chambers that each shine in the colour of their own crystals; daylight
falls through a hole in the roof onto the island in the lake.
"""
import json
import math
import os
import random

import numpy as np
from PIL import ImageDraw, ImageFilter

import map_southern_island as isl
import rocks
import town_kit
from area_camp import burning
from city_kit import City, curve, drawn, noise, picture_of, shift
from drawn import reduce, things
from map_ex_hub import INK, blob, ellipse, paint
from map_silver_lake import rough
from room_kit import PROJECT, Image
from town_kit import SHADOW, ch, ramp, recolour

PICTURES = "Image_Assets/Map_Objects"
CRYSTALS, CAVE_THINGS, CAVES, PALMS, BEACH, REEF, SWAMP = "26_crystal_island", "91_crystal_cave", "216_caves", "48_palms", "49_beach", "51_reef", "218_swamp"
LAMPS, TABLES, FESTIVAL, MARKET, HUTS, CARAVAN, STONES = "200_lamps", "66_battle_tables", "65_festival", "98_market", "50_island_buildings", "70_caravan", "87_holon_water"
SEA_THINGS, BOATS, ROCKS = "52_sea_things", "220_boats_more", "99_rocks"


class Tinted(City):
    """A town whose water and grass wear the colours in `colours`, its trees those in `trees_too`. They stay on the fixed tiles,
    so they still move."""
    colours, trees_too = {}, {}

    def __init__(self, *args, **more):
        super().__init__(*args, **more)
        first, places = town_kit.first_tiles()
        self.bank = first.copy()
        for name, change in self.colours.items():
            x, y, w, h = (v * 16 for v in places[name])
            box = town_kit.WATERS[name][0] if name in town_kit.WATERS else town_kit.GRASSES[name]
            self.bank.paste(recolour(town_kit.ch(*box, False), change), (x, y))
        for name, change in self.trees_too.items():
            x, y, w, h = (v * 16 for v in places[name])
            self.bank.paste(recolour(first.crop((x, y, x + w, y + h)), change), (x, y))

    def _ours(self, do, *args):
        theirs = town_kit._first["picture"]
        town_kit._first["picture"] = self.bank
        try:
            return do(*args)
        finally:
            town_kit._first["picture"] = theirs

    def fill(self, *args):
        self._ours(super().fill, *args)

    def peel(self):
        return self._ours(super().peel)

    def first_tiles(self):
        return self.bank


# -- pieces both maps use --------------------------------------------------------------------------------------
def shining(im, share=0.42, least=22):
    """A crystal at night: everything on it but its outline and the stones round its foot."""
    px = np.asarray(im).astype(int)
    r, g, b = px[:, :, 0], px[:, :, 1], px[:, :, 2]
    colourful = np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b) > least
    on = (px[:, :, 3] > 200) & (px[:, :, :3].max(axis=2) > 110) & (colourful | (px[:, :, :3].min(axis=2) > 214))
    out = np.zeros(px.shape, dtype=np.uint8)
    out[on] = px[on]
    out[:, :, 3] = np.where(on, round(255 * share), 0)
    return Image.fromarray(out)


def violet(im):
    """The blue of a drawn crystal turned to violet, and the violet to rose."""
    return recolour(im, lambda c: (min(255, c[0] * 0.55 + c[2] * 0.42), c[1] * 0.80, min(255, c[2] * 1.0)) if c[2] > c[0] + 20 else c)


def turquoise(im):
    return recolour(im, lambda c: (c[0] * 0.62, min(255, c[1] * 1.06 + 8), c[2] * 0.93) if c[2] > c[0] + 20 else c)


def rosy(im):
    """Rose leaves on a palm; its trunk stays as it is."""
    return recolour(im, lambda c: (min(255, c[1] * 1.04), c[1] * 0.52, min(255, c[1] * 0.72)) if c[1] > c[0] * 1.02 and c[1] > c[2] + 14 else c)


def shade_under(t, im, x, base, inset=6):
    t.ground.alpha_composite(Image.new("RGBA", (max(4, im.width - inset), 7), SHADOW), (round(x - im.width / 2) + inset // 2 + 2, base - 4))


def put(t, sheet, n, wide, x, base, depth=None, change=None, glow=None, shadow=True):
    im = drawn(sheet, n, wide)
    if change:
        im = change(im)
    if shadow:
        shade_under(t, im, x, base)
    t.thing(im, x, base, depth=depth or max(8, round(im.height * 0.42)), glow=glow)
    return im


def ring_between(t, mask, gap, pieces, sheet=ROCKS, change=None, gaps=()):
    """Stones along the edge of a shape: pieces = [(number, width)], none in the gaps (boxes)."""
    ys, xs = np.nonzero(rocks.edge_of(mask))
    cx, cy = xs.mean(), ys.mean()
    spots, last = [], None
    for i in np.argsort(np.arctan2(ys - cy, xs - cx)):
        x, y = int(xs[i]), int(ys[i])
        if any(x0 < x < x1 and y0 < y < y1 for x0, y0, x1, y1 in gaps):
            last = None
            continue
        if last is None or (x - last[0]) ** 2 + ((y - last[1]) * 1.3) ** 2 > gap ** 2:
            spots.append((x, y))
            last = (x, y)
    for x, y in sorted(spots, key=lambda s: s[1]):
        n, wide = t.rng.choice(pieces)
        im = drawn(sheet, n, wide)
        if change:
            im = change(im)
        t.ground.alpha_composite(im, (x - im.width // 2, y - im.height // 2))


def planks(t, boxes, wood=None, deep=20):
    """Boards on posts over the water; where they lie on the land they need no posts."""
    plank = drawn("95_paths", 10, 96).crop((6, 1, 90, 34))
    if wood:
        plank = recolour(plank, wood)
    d = ImageDraw.Draw(t.ground)
    deck = np.zeros((t.h, t.w), dtype=bool)
    for x0, y0, x1, y1 in boxes:
        deck[y0:y1, x0:x1] = True
        for x in list(range(x0 + 7, x1 - 8, 44)) + [x1 - 8]:
            if t.where["land"][min(t.h - 1, y1 + deep // 2), x]:
                continue
            d.rectangle((x - 4, y1 - 4, x + 4, y1 + deep), fill=(112, 72, 62, 255), outline=INK)
            d.line((x - 1, y1 + 8, x - 1, y1 + deep - 1), fill=(158, 108, 84, 255))
            t.ground.alpha_composite(Image.new("RGBA", (16, 3), (206, 246, 246, 200)), (x - 8, y1 + deep - 1))
    px, pat = np.array(t.ground), np.array(t.pattern(plank, t.w, t.h))
    px[deck] = pat[deck]
    front = shift(deck, 0, 8) & ~deck
    px[front] = (142, 92, 70, 255)
    px[shift(deck, 0, 8) & ~shift(deck, 0, 7)] = INK
    px[shift(deck, 0, 1) & ~deck] = (96, 60, 52, 255)
    px[rocks.edge_of(deck)] = INK
    t.ground = Image.fromarray(px)
    for x0, y0, x1, y1 in boxes:
        t.take(x0 - 12, y0 - 12, x1 + 12, y1 + deep + 8)
    return deck


# -- the island ------------------------------------------------------------------------------------------------
W, H, MID = 1504, 1408, 752
COAST = [(250, -40), (1300, -40), (1284, 60), (1340, 150), (1330, 230), (1410, 310), (1430, 400), (1380, 480), (1310, 540), (1330, 620), (1410, 690), (1428, 800), (1390, 910), (1290, 980), (1262, 1050), (1300, 1140),
         (1236, 1230), (1100, 1280), (940, 1270), (800, 1240), (680, 1262), (560, 1258), (430, 1290), (310, 1250), (230, 1170), (190, 1080), (112, 1000), (96, 890), (130, 800), (120, 700), (66, 600), (76, 500), (150, 420), (140, 340), (206, 260), (196, 120)]
JUNGLE = [(262, -40), (1288, -40), (1270, 60), (1324, 150), (1314, 236), (1378, 320), (1372, 410), (1312, 490), (1262, 560), (1250, 640), (1230, 720), (1196, 800), (1176, 900), (1110, 980), (1080, 1040), (960, 1050), (820, 1052),
          (690, 1084), (560, 1090), (440, 1110), (330, 1130), (260, 1080), (226, 1010), (150, 950), (128, 880), (150, 800), (136, 700), (84, 600), (94, 500), (168, 424), (158, 340), (224, 260), (212, 120)]
TERRACE = [(280, -40), (300, 130), (290, 260), (330, 400), (420, 452), (560, 462), (MID, 470), (940, 462), (1070, 452), (1136, 414), (1160, 330), (1156, 200), (1190, 100), (1184, -40)]
MASSIF = [(330, -40), (350, 90), (400, 150), (540, 172), (MID, 176), (960, 170), (1060, 146), (1110, 80), (1124, -40)]
TERRACE_TALL, MASSIF_TALL = 40, 62
LAGOON = (470, 640, 112, 78)
BROOK = [(430, 180), (440, 260), (428, 340), (444, 400), (448, 480)]
OUTFLOW = [(400, 660), (330, 700), (270, 780), (190, 812), (60, 830)]
FALLS = {"High": (430, 40), "Low": (446, 44)}          # where each comes down, and how wide
WARM_POOL = (1085, 676, 44, 25)
CAVE_FOOT = 262
STEPS_FOOT = 532
JETTY = (578, 1222, 622, 1352)
GLADES = [(800, 748, 118, 76), (1085, 700, 98, 72), (1266, 410, 84, 62), (330, 1042, 88, 56), (286, 886, 70, 44), (650, 986, 62, 44), (548, 812, 76, 44), (860, 886, 62, 46), (620, 660, 50, 64), (MID, 566, 96, 44)]
MEADOWS = [(MID, 352, 180, 74), (566, 372, 96, 54), (960, 366, 120, 58), (1066, 376, 70, 50)]
TRAILS = [[(MID, 500), (748, 580), (766, 660), (800, 740), (846, 830), (856, 900), (800, 964), (720, 1010), (668, 1060), (640, 1130)], [(752, 600), (690, 640), (610, 650)], [(628, 646), (616, 710), (590, 780), (540, 826), (450, 850), (360, 880), (290, 890)],
          [(290, 890), (272, 960), (280, 1040), (330, 1096), (370, 1160)], [(806, 750), (880, 762), (960, 730), (1040, 722), (1100, 724), (1170, 770), (1260, 800)], [(1160, 760), (1168, 690), (1142, 610), (1146, 530), (1210, 470), (1266, 430)],
          [(1266, 420), (1320, 430), (1380, 410)]]
HILL_TRAILS = [[(MID, 484), (MID, 256)], [(MID, 396), (660, 402), (566, 384)], [(MID, 396), (900, 400), (1000, 384), (1066, 386)]]
TRAIL_WIDE, VERGE = 25, 12          # a trodden path, and the short grass on either side of it
FIRE = (944, 1176)
STALL = (838, 1150)
HERMIT = (352, 1016)
ROSE_SAND = recolour(isl.SAND, lambda c: (min(255, c[0] * 1.01), c[1] * 0.93, c[2] * 0.98 + 4))
TRODDEN_SAND = recolour(isl.SAND, lambda c: (c[0] * 0.93, c[1] * 0.83, c[2] * 0.86))
SOFT_ROCK = ramp((0, (40, 34, 58)), (60, (72, 62, 94)), (105, (108, 96, 132)), (150, (148, 134, 166)), (195, (190, 176, 202)), (255, (236, 226, 240)))
STANDING_STONE = ramp((0, (44, 40, 66)), (110, (120, 116, 146)), (160, (168, 164, 190)), (255, (240, 236, 246)))
OLD_WOOD = lambda c: (c[0] * 0.80, c[1] * 0.80, c[2] * 0.84)
LEAF = (lambda c: c[1] > c[0] * 1.02 or c[1] > c[2] * 1.5 and c[1] > c[0] * 0.86 and c[1] > 100)
PAPER = ((255, 196, 104), (255, 150, 140))
LANTERNS = ((700, 1060), (820, 1056), (900, 1052), (1010, 1046), (1080, 1030), (560, 1084), (900, 830), (700, 770), (640, 560))
ROSE_SHARD = lambda c: (min(255, c[2]), c[0] * 0.5 + c[1] * 0.32, c[1] * 0.5 + c[2] * 0.36) if c[2] > c[0] + 12 else c
TURQUOISE_SHARD = lambda c: (c[0] * 0.62, min(255, c[1] * 1.10 + 6), c[2] * 0.90) if c[2] > c[0] + 12 else c
SHARDS = {"blue": (CAVE_THINGS, 5, None), "violet": (CRYSTALS, 3, None), "turquoise": (CAVE_THINGS, 5, TURQUOISE_SHARD), "rose": (CAVE_THINGS, 5, ROSE_SHARD), "white": (CAVE_THINGS, 7, None)}
FINE = 4                       # crystals are put together this many times bigger than they stand on the map
# x, foot, how tall, its colour, the other one in between; the nearer to the cave, the bigger
BUNCHES = [(642, 268, 92, "turquoise", "blue"), (866, 268, 100, "violet", "rose"), (566, 258, 60, "violet", "turquoise"), (950, 256, 68, "turquoise", "violet"), (1024, 262, 42, "rose", "violet"), (506, 266, 38, "turquoise", "white"),
           (1080, 316, 46, "violet", "rose"), (494, 356, 34, "rose", "violet"), (876, 440, 26, "turquoise", "violet"), (628, 440, 24, "violet", "rose"),
           (672, 556, 44, "violet", "turquoise"), (836, 552, 38, "turquoise", "blue"), (800, 712, 88, "turquoise", "violet"), (716, 730, 36, "rose", "violet"), (886, 726, 42, "violet", "rose"),
           (566, 560, 44, "turquoise", "blue"), (352, 596, 40, "violet", "rose"), (600, 616, 30, "rose", "white"), (1060, 640, 34, "rose", "violet"), (1022, 662, 28, "turquoise", "white"),
           (1340, 376, 34, "turquoise", "violet"), (1110, 340, 28, "violet", "white"), (1376, 760, 26, "violet", "turquoise"), (1216, 966, 22, "turquoise", "blue"), (1234, 1084, 24, "rose", "violet"),
           (496, 1124, 20, "violet", "white"), (258, 1140, 26, "turquoise", "blue"), (716, 1220, 16, "rose", "white"), (1096, 1256, 18, "turquoise", "white"), (238, 868, 24, "turquoise", "violet"), (396, 1016, 24, "rose", "violet"),
           (1356, 470, 22, "rose", "white"), (612, 960, 24, "violet", "rose"), (150, 470, 40, "turquoise", "violet"), (128, 720, 24, "violet", "rose"), (908, 868, 24, "rose", "violet"), (596, 800, 22, "turquoise", "white")]
ROOF_BUNCHES = [(664, 138, 76, "violet", "turquoise"), (836, 132, 88, "turquoise", "violet"), (560, 92, 48, "turquoise", "blue"), (956, 88, 54, "rose", "violet"), (752, 74, 60, "violet", "rose")]
STACKS = [(1456, 560, 26), (54, 640, 30), (46, 300, 24), (1462, 960, 30), (90, 1180, 24), (1380, 1230, 28), (300, 1350, 26), (820, 1340, 22)]


class CrystalIsland(Tinted):
    colours = {"jungle": lambda c: (c[0] * 0.62, c[1] * 0.86, c[2] * 0.84), "jungle_dark": lambda c: (c[0] * 0.30, c[1] * 0.50, c[2] * 0.54)}
    trees_too = {"large_dark": lambda c: (c[0] * 0.62, c[1] * 0.84, c[2] * 1.06), "large": lambda c: (c[0] * 0.66, c[1] * 0.92, c[2] * 1.02), "plaza": lambda c: (c[0] * 0.78, c[1] * 0.90, c[2] * 0.88),
                 "oak_dark": lambda c: (c[0] * 0.70, c[1] * 0.92, c[2] * 1.06), "cloud": lambda c: (c[0] * 0.66, c[1] * 0.92, c[2] * 1.0), "round_dark": lambda c: (c[0] * 0.56, c[1] * 0.84, c[2] * 1.05),
                 "blossom": lambda c: (c[0] * 0.70 + 6, c[1] * 0.74 + 20, min(255, c[2] * 1.04)), "palm_low": lambda c: (min(255, c[1] * 0.80 + 20), c[1] * 0.46, min(255, c[1] * 0.96)) if LEAF(c) else c}


def bunch(colour, other, tall, seed):
    """A group of crystals fanning out of a heap of stones: one picture, made of single ones leaning every way."""
    dice = random.Random(seed)
    wide = round(tall * 1.6)
    im = Image.new("RGBA", (wide * FINE, round(tall * 1.12) * FINE))
    foot, middle = im.height - round(tall * 0.05) * FINE, im.width / 2

    def shard(kind, high, turn):
        sheet, n, tint = SHARDS[kind]
        one = things(sheet)[n - 1]
        if tint:
            one = recolour(one, tint)
        one = one.resize((round(one.width * high * FINE / one.height * 0.74), high * FINE), Image.LANCZOS)
        return one.crop((0, 0, one.width, round(one.height * 0.86))).rotate(-turn, Image.BICUBIC, expand=True)

    def stand(one, x, y):
        im.alpha_composite(one, (min(im.width - one.width, max(0, round(x - one.width / 2))), min(im.height - one.height, max(0, round(y - one.height / 2)))))
    turns = sorted([-46 + 92 * k / 7 + dice.uniform(-5, 5) for k in range(8)], key=abs)
    turns[0] = dice.uniform(-4, 4)
    for k, turn in enumerate(turns):
        high = round(tall * (1.0 - 0.60 * abs(turn) / 50) * dice.uniform(0.84, 1.04)) if k else tall
        lean = math.radians(turn)
        stand(shard(other if k % 3 == 2 else colour, high, turn), middle + turn / 46 * wide * 0.2 * FINE + math.sin(lean) * high * FINE * 0.43, foot - math.cos(lean) * high * FINE * 0.43)
    for k in range(3):
        high = round(tall * dice.uniform(0.24, 0.36))
        stand(shard((colour, other)[k % 2], high, dice.uniform(-20, 20)), im.width * (0.3 + 0.2 * k + dice.uniform(-0.05, 0.05)), foot - high * FINE * 0.40)
    stones = max(3, round(wide / 17))
    for k in range(stones):
        across = k / (stones - 1)
        stone = recolour(things(ROCKS)[dice.choice((0, 1))], SOFT_ROCK)
        size = round(dice.uniform(0.09, 0.17) * im.width + 3 * FINE)
        stone = stone.resize((size, round(stone.height * size / stone.width)), Image.LANCZOS)
        stand(stone, im.width * (0.16 + 0.68 * across + dice.uniform(-0.04, 0.04)), foot - stone.height * (0.16 + 0.22 * (2 * across - 1) ** 2))
    small = reduce(im, (wide, im.height // FINE), 26)
    return small.crop(small.getbbox())


def grown(t, x, base, tall, colour, other):
    im = bunch(colour, other, tall, x * 7 + base)
    t.ground.alpha_composite(shadow_oval(round(im.width * 0.86), max(7, round(tall * 0.16))), (round(x - im.width * 0.40), base - max(5, round(tall * 0.11))))
    t.thing(im, x, base, depth=max(8, round(im.height * 0.34)), glow=shining(im, 0.5, 44))
    t.glows.append((x, round(base - im.height * 0.42), round(tall * 2.0 + 30), colour))


def shadow_oval(w, h):
    im = Image.new("RGBA", (w, h))
    ImageDraw.Draw(im).ellipse((0, 0, w - 1, h - 1), fill=SHADOW)
    return im


def island():
    t = CrystalIsland("Holon_Crystal_Island", W // 16, H // 16, seed=23)
    t.start()
    t.spawn, t.open, t.glows = (600, 1276), [], []
    coarse, fine = noise(t, 46, 5), noise(t, 13, 3)
    lagoon = blob(t, *LAGOON, 7) | rough(picture_of(t.drawing(("line", curve(OUTFLOW), 40))), coarse + fine * 0.4, 7, 0.2)
    high, top = isl.blob(t, TERRACE, coarse, 8, 0.16), isl.blob(t, MASSIF, coarse, 7, 0.18)
    land = (isl.blob(t, COAST, coarse + fine * 0.3, 9, 0.34) | high) & ~lagoon & ~blob(t, *WARM_POOL, 3) | high
    t.where.update(land=land)
    isl.sea(t)
    beach(t, land)
    shore = isl.away(~land, 24)
    wood = isl.blob(t, JUNGLE, coarse + fine * 0.5, 7, 0.3) & land & (shore > 13 + fine * 5)
    glades = np.zeros((H, W), dtype=bool)
    for i, spot in enumerate(GLADES):
        glades |= blob(t, *spot, 4 + i)
    meadows = np.zeros((H, W), dtype=bool)
    for i, spot in enumerate(MEADOWS):
        meadows |= blob(t, *spot, 4 + i)
    trails = rough(picture_of(t.drawing(*[("line", curve(points), TRAIL_WIDE) for points in TRAILS])), fine, 4, 0.22)
    hill = rough(picture_of(t.drawing(*[("line", curve(points), TRAIL_WIDE) for points in HILL_TRAILS])), fine, 4, 0.22)
    lawn(t, wood, "jungle_dark")
    verges = grow(trails, VERGE)
    lawn(t, wood & (glades | verges), "jungle")
    faces = soft_rock(t, high, TERRACE_TALL)
    turf = high & ~shift(~high, 8, 0) & ~shift(~high, -8, 0) & ~shift(~high, 0, -9)
    lawn(t, turf, "jungle_dark")
    lawn(t, turf & (meadows | grow(hill, VERGE)), "jungle")
    faces |= soft_rock(t, top, MASSIF_TALL)
    lawn(t, top & ~shift(~top, 8, 0) & ~shift(~top, -8, 0) & ~shift(~top, 0, -9), "jungle_dark")
    t.lagoon, t.high, t.top, t.faces = lagoon, high, top, faces
    brook(t, coarse)
    ways = (trails & wood & ~high | hill & high & ~top) & ~faces & ~t.water
    paint(t, ways, TRODDEN_SAND, rim=(122, 124, 104, 255), light=(238, 212, 200, 255))
    t.open_ground = (land & ~wood & ~high | (glades | verges) & ~high & land | (meadows | grow(hill, VERGE)) & turf & ~top) & ~faces & ~t.water
    t.grass = t.open_ground & (wood | high) & ~ways
    t.busy |= ways | t.water | lagoon | faces
    t.open.append(stone_steps(t, MID, STEPS_FOOT, 76))
    jetty(t)
    t.phone = {"land": land, "grass": (wood | high) & ~top, "open": t.open_ground, "rock": high, "top": top, "face": faces, "way": ways, "water": t.water, "deck": t.deck}
    cave_mouth(t)
    lookout(t)
    warm_pool(t)
    stone_circle(t)
    mangroves(t)
    hermit(t)
    wreck(t)
    camp(t)
    bathing(t)
    xylophone(t)
    for x, base, tall, colour, other in BUNCHES:
        grown(t, x, base, tall, colour, other)
    in_the_sea(t)
    crowns(t)
    undergrowth(t)
    lanterns(t)
    island_walls(t)
    island_marks(t)
    save_glows(t)
    return t


def grow(mask, by):
    """The shape and everything within `by` of it."""
    return isl.away(mask, by) < by


def beach(t, land):
    px = np.array(t.ground)
    sand = np.array(t.pattern(ROSE_SAND, W, H))
    px[land] = sand[land]
    out = isl.away(~land, 12) + noise(t, 9, 16) * 1.2
    px[land & (out < 6)] = (226, 194, 188, 255)
    px[land & (out < 1.8)] = (190, 150, 164, 255)
    t.ground = Image.fromarray(px)


def lawn(t, where, kind):
    t.fill(kind, 0, 0, W, H, picture_of(where))
    px = np.array(t.ground)
    px[rocks.edge_of(where)] = {"jungle": (76, 138, 84, 255), "jungle_dark": (40, 82, 66, 255)}[kind]
    t.ground = Image.fromarray(px)


def soft_rock(t, top, tall):
    face = rocks.raise_rock(t, top, tall)
    px, ours = np.array(t.ground), top | face
    ours |= shift(ours, 0, 1)
    px[ours] = np.array(recolour(t.ground, SOFT_ROCK))[ours]
    t.ground = Image.fromarray(px)
    return face


def brook(t, coarse):
    """Down from the rock, over the terrace and down again into the lagoon."""
    run = rough(picture_of(t.drawing(("line", curve(BROOK), 30))), coarse, 5, 0.16) & t.high & ~t.top & ~t.faces
    t.fill("lagoon", 0, 0, W, H, picture_of(run))
    px = np.array(t.ground)
    px[grow(run, 5) & ~run & t.high & ~t.faces & ~t.top] = (150, 136, 166, 255)
    px[rocks.edge_of(run)] = (74, 98, 130, 255)
    t.ground = Image.fromarray(px)
    t.water, t.falls = run, {}
    for name, (x, wide) in FALLS.items():
        ys = np.nonzero(t.faces[:, x])[0]
        ys = ys[(ys < 330) if name == "High" else (ys > 330)]
        y0, tall = int(ys[0]) - 7, int(ys[-1] - ys[0]) + 18
        strip = Image.new("RGBA", (wide * FALL_FRAMES, tall))
        for k in range(FALL_FRAMES):
            strip.paste(fall_picture(k, wide, tall), (k * wide, 0))
        strip.save(os.path.join(PROJECT, PICTURES, "Living", "Holon_Island_Fall_%s.png" % name), optimize=True)
        t.ground.alpha_composite(fall_picture(0, wide, tall), (x - wide // 2, y0))
        t.falls[name] = (x, y0 + tall // 2)
        for side in (-1, 1):
            stone = recolour(drawn(ROCKS, 2, 18), SOFT_ROCK)
            t.ground.alpha_composite(stone, (x + side * (wide // 2 + 4) - 9, y0 + tall - 14))
            t.ground.alpha_composite(stone, (x + side * (wide // 2 + 5) - 9, y0 - 6))


def stone_steps(t, cx, foot, wide):
    im = recolour(drawn(rocks.CLIFFS, 13, wide), SOFT_ROCK)
    x, y = round(cx - im.width / 2), foot - im.height
    t.ground.alpha_composite(im, (x, y))
    side = round(im.width * 0.24)
    for sx in (x, x + im.width - side):
        t.solid(sx, y + 6, side, im.height - 10)
    t.take(x - 6, y - 10, x + im.width + 6, foot + 10)
    return x + side, y - 14, x + im.width - side, foot + 8


def cave_mouth(t):
    """The way into the cave, between crystals taller than anybody. The rope across it is the map script's."""
    for x, base, tall, colour, other in sorted(ROOF_BUNCHES, key=lambda b: b[1]):
        grown(t, x, base, tall, colour, other)
    im = drawn(CAVES, 6, 108)
    t.build(im, MID, CAVE_FOOT, depth=30, inset=4, glow=shining(im, 0.5))
    t.take(MID - 60, CAVE_FOOT - im.height, MID + 60, CAVE_FOOT + 22)
    t.door("Holon_Crystal_Cave", MID, CAVE_FOOT - 2, "below", (26, 12))
    t.glows.append((MID, CAVE_FOOT - 60, 190, "violet"))
    rope_picture().save(os.path.join(PROJECT, PICTURES, "Holon_Island_Rope.png"), optimize=True)
    for side in (-1, 1):
        post = Image.new("RGBA", (6, 20))
        d = ImageDraw.Draw(post)
        d.rectangle((0, 1, 5, 19), fill=(150, 104, 78, 255), outline=INK)
        d.rectangle((1, 2, 4, 4), fill=(214, 168, 124, 255))
        t.build(post, MID + side * ROPE_REACH, CAVE_FOOT + 20, depth=6, inset=1)
    t.marker("Rope", MID, CAVE_FOOT + 10)
    t.read("Cave_Rope", "A rope, and a knot the size of a melon. There's a little label on it. \"MY BEST ONE YET. T.\"", MID, CAVE_FOOT + 4, 60)


ROPE_REACH = 26


def rope_picture():
    w = ROPE_REACH * 2
    im = Image.new("RGBA", (w, 22))
    d = ImageDraw.Draw(im)
    line = [(x, 4 + 7 * (1 - (2 * x / (w - 1) - 1) ** 2)) for x in range(w)]
    d.line(line, fill=INK, width=4)
    d.line(line, fill=(228, 188, 124, 255), width=2)
    cx, cy = w // 2, 11
    d.ellipse((cx - 8, cy - 7, cx + 7, cy + 6), fill=(228, 188, 124, 255), outline=INK)
    for k in range(-4, 6, 3):
        d.arc((cx - 7 + k, cy - 6, cx + 3 + k, cy + 5), 110, 250, fill=(176, 126, 78, 255), width=1)
    d.line((cx - 4, cy + 5, cx - 7, cy + 10), fill=(228, 188, 124, 255), width=2)
    d.line((cx + 3, cy + 5, cx + 6, cy + 9), fill=(228, 188, 124, 255), width=2)
    return im


def recolour_with(change):
    return lambda im: recolour(im, change)


def lookout(t):
    """The meadow over the trees: where a dragon would be fed on the left, somebody's quiet corner on the right."""
    x, y = 548, 372
    put(t, "10_rock_pools", 8, 40, x, y, 16, recolour_with(SOFT_ROCK))
    t.read("Dragon_Bowl", "A bowl, big enough for a dragon. \"DRAGON\", it says on the side. It's spotless. There's never been anything in it.", x, y, 50)
    t.thing(town_kit.prop("log"), 1040, 352, depth=10)
    t.read("Lookout", "You can see nearly the whole island from up here. It's mostly trees. They've got a very good view of you, too.", 1040, 352, 50)


def jetty(t):
    """One old landing stage. It was there before anybody can remember, and it looks like it."""
    t.deck = planks(t, [JETTY], OLD_WOOD, 12)
    t.busy |= t.deck
    x0, y0, x1, y1 = JETTY
    put(t, SEA_THINGS, 8, 20, x1 - 11, y0 + 58, 10)
    t.boat(drawn(BOATS, 6, 26), x1 + 26, y1 - 6)
    t.boat(drawn(BOATS, 1, 44), x0 - 34, y1 + 10, "Moored_2")
    t.marker("Boat_Arrival", 600, 1290)
    t.marker("Ferry", x0 + 12, 1320)
    t.read("Lobster_Pots", "Lobster pots. There's a note in the top one. It's from the lobster. It's found somewhere else.", x1 - 11, y0 + 56, 26, 18)


def mangroves(t):
    """The wet corner: trees on stilts, where the brook reaches the sea."""
    for n, wide, x, base in ((1, 62, 300, 838), (2, 58, 366, 838), (1, 58, 196, 890), (2, 56, 230, 948), (1, 50, 160, 850)):
        im = recolour(drawn(SWAMP, n, wide), lambda c: (c[0] * 0.62, c[1] * 0.86, c[2] * 1.15) if LEAF(c) else c)
        t.ground.alpha_composite(shadow_oval(round(wide * 0.8), 9), (round(x - wide * 0.4), base - 6))
        t.build(im, x, base, depth=12, inset=round(wide * 0.2))
        t.take(x - wide / 2, base - im.height * 0.7, x + wide / 2, base + 4)
    for n, wide, x, base in ((6, 22, 214, 800), (9, 18, 250, 772), (7, 20, 180, 824), (10, 13, 270, 790)):
        t.ground.alpha_composite(drawn(SWAMP, n, wide), (x - wide // 2, base - 8))
    for n, wide, x, base in ((5, 18, 262, 852), (3, 18, 334, 846), (5, 16, 248, 910)):
        t.thing(drawn(SWAMP, n, wide), x, base, depth=7)
    t.read("Mangrove", "The trees are standing on their toes. Somebody's knitted one of them a sock.", 300, 838, 40)


def hermit(t):
    x, base = HERMIT
    im = recolour(drawn("261_old_trees", 1, 84), lambda c: (c[0] * 0.66, c[1] * 0.86, c[2] * 1.2) if LEAF(c) else c)
    shade_under(t, im, x, base)
    t.build(im, x, base, depth=26, inset=6)
    t.take(x - 44, base - im.height, x + 44, base + 6)
    t.light(x, base - 12, 1.2, 0.5)
    t.read("Hermit_Hut", "A hermit's tree. There's a doorbell, a visitors' book, and somewhere to queue.", x, base, 50)


def xylophone(t):
    """Seven crystals in a row, longest first. They hum in tune, if you ask nicely."""
    x, base = 400, 1190
    for k in range(7):
        tall = 40 - k * 4
        im = drawn(CRYSTALS, 2 if k % 2 else 3, 13, tall)
        if k % 3 == 2:
            im = turquoise(im)
        im, u = im.crop((0, 0, 13, tall - 6)), x - 57 + k * 19
        t.ground.alpha_composite(shadow_oval(17, 7), (u - 8, base - 4))
        t.build(im, u, base, depth=9, inset=1, glow=shining(im, 0.5))
        for n, dx, size in ((1, -9, 9), (2, 1, 8)):
            t.ground.alpha_composite(recolour(drawn(ROCKS, n, size), SOFT_ROCK), (u + dx, base - 5))
        t.glows.append((u, base - tall // 2, tall + 18, ("violet", "blue", "turquoise")[2 if k % 3 == 2 else k % 2]))
    t.take(x - 68, base - 44, x + 68, base + 5)
    t.read("Xylophone", "Seven crystals in a row. The big one goes \"mmm\". The little one goes \"mee\". There's a spoon on a string.", x, base, 130)


def stone_circle(t):
    """Three old stones round a short one. Nobody knows what it was for; everybody has a theory and a flask."""
    x, y = 1266, 408
    grey = recolour_with(STANDING_STONE)
    for u, base, wide in ((x, y - 24, 24), (x - 42, y + 12, 25), (x + 42, y + 12, 25)):
        put(t, STONES, 14, wide, u, base, 11, grey)
    im = recolour(drawn(ROCKS, 1, 19), STANDING_STONE)
    shade_under(t, im, x, y + 6)
    t.thing(im, x, y + 6, depth=9)
    t.read("Stone_Circle", "Three very old stones round a short one. Somebody's scratched \"WE DON'T KNOW EITHER\" on the back.", x, y + 8, 44)


def warm_pool(t):
    x, y, a, b = WARM_POOL
    ring_between(t, ellipse(t, x, y, a + 3, b + 3), 15, ((1, 14), (2, 17), (1, 15), (2, 12)), change=recolour_with(SOFT_ROCK))
    t.solid(x - a - 3, y - b, 2 * a + 6, 2 * b + 2)
    t.take(x - a - 10, y - b - 10, x + a + 10, y + b + 12)
    t.glows.append((x, y, 120, "turquoise"))
    t.read("Warm_Pool", "The water's warm. The crystals do that. Nobody's asked them how, in case they stop.", x, y + b + 6, 90)


def wreck(t):
    """A ship that came for the last tournament but one, and those who are still waiting for a lift home."""
    im = drawn(REEF, 8, 136)
    shade_under(t, im, 1310, 870, 20)
    t.build(im, 1310, 870, depth=38, inset=10)
    t.take(1238, 800, 1382, 876)
    t.read("Wreck", "A shipwreck. The damage is mostly on the side that somebody parked it with.", 1310, 870, 90)
    put(t, REEF, 9, 21, 1222, 868, 11)
    t.read("Chest", "A treasure chest. It's full of sand. There's a crab in it, and he'd like you to knock.", 1222, 868, 30)
    t.thing(town_kit.prop("log"), 1292, 926, depth=10)


def camp(t):
    """Everybody's tents at the edge of the trees, one fire, and the packs on a cloth."""
    for n, wide, x, base in ((2, 50, 890, 1112), (1, 52, 950, 1104), (2, 50, 1012, 1114)):
        put(t, CARAVAN, n, wide, x, base, 24)
    x, y = FIRE
    fire = drawn("74_camp_things", 9, 32)
    shade_under(t, fire, x, y + 6)
    t.build(fire, x, y + 6, depth=15, inset=3, glow=burning(fire))
    t.take(x - 20, y - 20, x + 20, y + 10)
    t.light(x, y - 2, 2.6, 0.8)
    for u, v in ((x - 46, y + 12), (x + 46, y + 12)):
        t.thing(town_kit.prop("log"), u, v, depth=10)
    u, v = STALL
    t.flat(pack_cloth(), u, v)
    t.solid(u - 22, v - 9, 44, 16)
    t.take(u - 26, v - 40, u + 26, v + 12)
    t.marker("Stall", u, v - 28)
    board = drawn(FESTIVAL, 13, 34)
    shade_under(t, board, 770, 1138)
    t.build(board, 770, 1138, depth=10, inset=2)
    t.take(750, 1106, 790, 1142)
    t.read("Cup_Board", "Everybody who's playing, in chalk. There's no prize. Somebody's underlined \"NO PRIZE\", and somebody else has underlined it harder.", 770, 1138, 40)


def pack_cloth():
    """A cloth on the sand with booster packs in two rows."""
    im = Image.new("RGBA", (48, 28))
    d = ImageDraw.Draw(im)
    d.rectangle((1, 2, 47, 27), fill=SHADOW)
    d.rectangle((0, 0, 45, 25), fill=(122, 82, 168, 255), outline=(66, 44, 104, 255))
    d.rectangle((2, 2, 43, 23), outline=(206, 170, 232, 255))
    for row in range(2):
        for k in range(5):
            x, y = 5 + k * 8, 4 + row * 10
            colour = ((96, 190, 214), (232, 132, 156), (240, 196, 92))[(k + row) % 3]
            d.rectangle((x, y, x + 5, y + 7), fill=colour + (255,), outline=INK)
            d.line((x + 1, y + 1, x + 4, y + 1), fill=(250, 244, 236, 255))
    return im


def bathing(t):
    for n, x, y in ((6, 1132, 1172), (8, 1164, 1172), (7, 1212, 1156)):
        towel = drawn(BEACH, n, 17)
        t.flat(towel, x, y)
        t.take(x - 12, y - 14, x + 12, y + 14)
    put(t, BEACH, 3, 28, 1148, 1146, 8)
    put(t, BEACH, 9, 26, 1070, 1218, 11)
    t.read("Sandcastle", "A sandcastle. It's got a moat, a drawbridge and planning permission.", 1070, 1218, 34)
    for n, x, y in ((17, 520, 1226), (12, 330, 1204), (19, 880, 1238), (18, 1190, 1226), (14, 1360, 700), (19, 1398, 850), (12, 680, 1200), (17, 1376, 420)):
        t.ground.alpha_composite(drawn(BEACH, n, 7), (x, y))


def in_the_sea(t):
    """Rocks off the coast, some of them with crystals on, and coral where the water is thin."""
    for k, (x, base, wide) in enumerate(STACKS):
        im = recolour(drawn(REEF if k % 2 else ROCKS, 10 if k % 2 else 2, wide), SOFT_ROCK)
        t.ground.alpha_composite(Image.new("RGBA", (wide + 4, 2), (214, 246, 244, 220)), (x - wide // 2 - 2, base - 1))
        t.ground.alpha_composite(im, (x - wide // 2, base - im.height))
        if k % 3 == 0:
            grown(t, x + 2, base - im.height // 2 + 2, 20, ("turquoise", "rose", "violet")[k // 3 % 3], "white")
    for n, wide, x, base in ((1, 18, 480, 640), (5, 17, 430, 610), (3, 18, 540, 670), (6, 17, 496, 690), (5, 18, 1420, 620), (1, 18, 1444, 740), (2, 17, 180, 1220), (4, 18, 880, 1310), (6, 18, 1180, 1310), (3, 17, 700, 1310)):
        px = np.array(drawn(REEF, n, wide)).astype(float)
        px[:, :, :3] = px[:, :, :3] * 0.62 + np.array((112, 208, 210)) * 0.38
        im = Image.fromarray(px.astype(np.uint8))
        t.ground.alpha_composite(im, (x - wide // 2, base - im.height))


# -- what grows --------------------------------------------------------------------------------------------------
TREES = {"wood": ("plaza", "large_dark", "oak_dark", "large", "cloud", "oak_dark", "plaza"), "shore": ("palm_tall", "palm_mid", "palm_tall", "palm_low"), "low": ("cloud", "teal_round", "round_dark", "root")}
TREE_ACROSS, TREE_DOWN, CROWN_OVER = 38, 22, 15
JUNGLE_END = 1130
SINGLE_PALMS = [(520, 1160, "palm_tall"), (300, 1176, "palm_mid"), (1100, 1100, "palm_tall"), (1130, 1086, "palm_mid"), (1256, 760, "palm_tall"), (1340, 700, "palm_mid"), (1372, 730, "palm_tall"), (1190, 1010, "palm_tall"), (1230, 1190, "palm_mid"),
                (720, 1130, "palm_mid"), (1408, 360, "palm_tall"), (616, 968, "palm_low"), (690, 968, "palm_low"), (1330, 990, "palm_tall"), (1270, 1120, "palm_tall"), (1386, 640, "palm_mid"), (610, 1130, "palm_mid"), (160, 1020, "palm_tall"), (196, 1100, "palm_mid"), (760, 1090, "palm_tall")]


def fits(t, name, x, base):
    """Whether a tree here would keep off everything that isn't jungle; its crown may lean a little over what is behind it."""
    im, _, _ = town_kit._tree_art_cached()[name]
    box = town_kit.split_shadow(im)[0].getbbox()
    col, row = round((x - (box[0] + box[2]) / 2) / 16), round((base - box[3]) / 16)
    x0, y0, x1, y1 = col * 16 + box[0], row * 16 + box[1], col * 16 + box[2], row * 16 + box[3]
    inner = (box[2] - box[0]) // 7
    if y1 >= H + 30 or x0 < -30 or x1 > W + 30:
        return None
    shut = t.closed[max(0, y0 + CROWN_OVER):max(0, y1), max(0, x0 + inner):x1 - inner]
    if shut.size and shut.any():
        return None
    return (x0 + x1) // 2, y1


def crowns(t):
    """The jungle: rows of real trees, closed at the top, palms along the sea, and a violet one here and there near the crystals."""
    edge = isl.away(~(t.phone["grass"] | t.top), 60)
    t.closed = t.open_ground | t.water | t.faces | ~t.where["land"] | t.lagoon | t.busy & ~t.phone["grass"]
    for x, y, tall, *_ in [(b[0], b[1], b[2]) for b in BUNCHES + ROOF_BUNCHES]:
        t.closed[max(0, y - round(tall * 0.8)):y + 4, max(0, x - round(tall * 0.6)):x + round(tall * 0.6)] = True
    t.closed[CAVE_FOOT - 110:CAVE_FOOT + 8, MID - 60:MID + 60] = True
    t.closed |= t.busy
    t.planted = []
    kind_of = noise(t, 90, 61)
    for x, y, name in SINGLE_PALMS:
        t.tree(name, x, y)
        t.take(x - 12, y - 14, x + 12, y + 4)
        t.planted.append((x, y, name))
    for row, y in enumerate(range(20, JUNGLE_END, TREE_DOWN)):
        for x in range(-10 + (TREE_ACROSS // 2 if row % 2 else 0), W + 20, TREE_ACROSS):
            u, v = x + t.rng.randint(-7, 7), y + t.rng.randint(-5, 5)
            near_sea = edge[min(H - 1, max(0, v)), min(W - 1, max(0, u))] < 26 and not t.high[min(H - 1, max(0, v)), min(W - 1, max(0, u))]
            names = [t.rng.choice(TREES["shore" if near_sea else "wood"])]
            if kind_of[min(H - 1, max(0, v)), min(W - 1, max(0, u))] > 0.70 and t.rng.random() < 0.4:
                names = ["blossom"]
            for name in names + [t.rng.choice(TREES["low"])]:
                at = fits(t, name, u, v)
                if at:
                    t.tree(name, u, v, solid=False)
                    t.planted.append((*at, name))
                    break
    for y in range(20, JUNGLE_END, 12):
        for x in range(0, W, 16):
            at = fits(t, "round_dark", x, y)
            if at and all(abs(at[0] - u) > 25 or abs(at[1] - v) > 21 for u, v, _ in t.planted):
                name = t.rng.choice(TREES["low"])
                t.tree(name, x, y, solid=False)
                t.planted.append((*at, name))


def undergrowth(t):
    """Bushes and ferns where no tree fits, most of them along the edge of the trees; flowers in the clearings."""
    covered = np.zeros((H, W), dtype=bool)
    for x, y, name in t.planted:
        covered[max(0, y - 40):y + 2, max(0, x - 20):x + 20] = True
    leafy = lambda c: (c[0] * 0.58, c[1] * 0.80, c[2] * 1.2)
    kinds = [recolour(drawn(PALMS, 7, 28), leafy), recolour(drawn(PALMS, 9, 28), leafy), recolour(drawn(PALMS, 8, 24), leafy), recolour(drawn(SWAMP, 5, 18), leafy)]
    bare = t.phone["grass"] & ~t.open_ground & ~covered & ~t.faces & ~t.water
    for _ in range(9000):
        x, y = t.rng.randrange(10, W - 10), t.rng.randrange(20, H - 10)
        im = t.rng.choice(kinds)
        if bare[y - 4, x] and t.free(x - 11, y - 12, x + 11, y + 2) and not (t.closed[y - 12:y, x - 9:x + 9]).any():
            t.build(im, x, y, depth=im.height - 4, solid=False)
            t.take(x - 8, y - 9, x + 8, y + 2)
    dune = [blades(ch(19, 36, 20, 37)), blades(ch(20, 36, 21, 37)), blades(ch(19, 37, 20, 38))]
    sand = t.open_ground & ~t.phone["grass"]
    for _ in range(90):
        x, y = t.rng.randrange(90, W - 90), t.rng.randrange(360, 1230)
        if sand[y - 12:y + 12, x - 14:x + 14].all() and t.free(x - 12, y - 10, x + 12, y + 10):
            t.flat(t.rng.choice(dune), x, y)
            t.take(x - 40, y - 30, x + 40, y + 30)
    for _ in range(700):
        x, y = t.rng.randrange(90, W - 90), t.rng.randrange(280, 1100)
        if t.green(x - 9, y - 9, x + 9, y + 9) and t.free(x - 9, y - 9, x + 9, y + 9):
            t.flat(town_kit.flower((1, 5, 9)[(x // 120 + y // 90) % 3]), x, y)
            t.take(x - 22, y - 18, x + 22, y + 18)


def blades(im):
    """Dune grass without the pale sand it was drawn on."""
    px = np.array(im)
    px[px[:, :, 1].astype(int) < px[:, :, 0].astype(int) + 14] = 0
    return Image.fromarray(px)


def lanterns(t):
    """A few paper lanterns, each in a tree by the way."""
    t.layer("Lanterns", 12)
    _, over, glow = t.extra["Lanterns"]
    for k, (x, y) in enumerate(LANTERNS):
        u, v, name = min(t.planted, key=lambda p: (p[0] - x) ** 2 + (p[1] - y) ** 2)
        c = PAPER[k % len(PAPER)]
        for picture, alpha in ((over, 255), (glow, 235)):
            d = ImageDraw.Draw(picture)
            if picture is over:
                d.line((u, v - 34, u, v - 27), fill=INK)
            d.ellipse((u - 5, v - 27, u + 5, v - 15), fill=c + (alpha,), outline=INK if picture is over else None)
            if picture is over:
                d.line((u - 2, v - 24, u - 2, v - 18), fill=tuple(round(q * 0.4 + 153) for q in c) + (255,))
                d.rectangle((u - 2, v - 28, u + 2, v - 27), fill=INK)
                d.rectangle((u - 2, v - 15, u + 2, v - 14), fill=INK)
        t.light(u, v - 18, 1.9, 0.62)


def island_walls(t):
    shut = ~t.open_ground & ~t.deck
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    shut[CAVE_FOOT - 10:CAVE_FOOT + 40, MID - 18:MID + 18] = False
    t.block(picture_of(shut), 8)
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)
    t.solid(0, H - 8, W, 16)
    t.fishing.append(("Fish_Right", JETTY[2] - 6, 1330, 18, 34))


ISLAND_MARKS = {"Meet": (600, 1172), "Thessaly": (MID + 40, 312), "Knot": (MID, 344), "Hermit": (352, 1040), "Towels": (1216, 1206), "Alexander": (1030, 384)}
ISLAND_PEOPLE = {"Score": (742, 1150), "w1": (1262, 906), "w2": (1334, 896), "t1": (1216, 442), "l1": (700, 1090), "p1": (1140, 716), "x1": (366, 1216),
                 "o1": (1196, 1130), "o2": (500, 1190), "o3": (636, 1004), "o4": (1040, 1146), "o5": (622, 700), "o6": (992, 1200), "o7": (1200, 838), "o8": (290, 896), "o9": (1302, 374), "o10": (322, 1060),
                 "o11": (852, 772), "o12": (872, 900), "o13": (1402, 392), "o14": (590, 398), "o15": (704, 584), "o16": (520, 806), "o17": (560, 830), "o18": (880, 340),
                 "o20": (1220, 900), "o21": (752, 768), "o22": (664, 1238), "o23": (1310, 760), "o24": (946, 378)}


def island_marks(t):
    for name, at in {**ISLAND_MARKS, **ISLAND_PEOPLE}.items():
        t.marker(name, *at)
    t.person("MR.DEBUG", 324, 1222)


def save_glows(t):
    with open(os.path.join(PROJECT, "Map_Data/%s_Glows.json" % t.name), "w", encoding="utf-8", newline="\n") as f:
        json.dump([[round(x), round(y), round(size), colour] for x, y, size, colour in t.glows], f, separators=(",", ":"))


# -- the cave --------------------------------------------------------------------------------------------------
CW, CH, CMID = 1808, 1600, 904
HALLS = {"door": (CMID, 1396, 236, 118), "lake": (CMID, 850, 452, 334), "green": (336, 1200, 256, 196), "blue": (356, 556, 262, 206), "violet": (CMID, 262, 306, 178), "rose": (1456, 556, 262, 206), "amber": (1476, 1200, 256, 196)}
PASSAGES = [([(CMID, 1400), (CMID, 1140)], 118), ([(CMID, 1400), (700, 1356), (480, 1290)], 136), ([(CMID, 1400), (1110, 1356), (1330, 1290)], 136), ([(330, 1180), (300, 900), (340, 640)], 104), ([(1482, 1180), (1510, 900), (1470, 640)], 104),
            ([(300, 880), (520, 868)], 96), ([(1510, 880), (1290, 868)], 96), ([(400, 520), (560, 360), (760, 280)], 100), ([(1410, 520), (1250, 360), (1050, 280)], 100), ([(CMID, 300), (CMID, 580)], 124), ([(CMID, 1400), (CMID, 1640)], 112)]
LAKES = {"lake": (CMID, 858, 322, 214), "fall": (300, 494, 142, 62), "pond": (226, 1286, 78, 38), "spring": (1600, 632, 72, 36)}
CLEARINGS = [(372, 1226), (380, 604), (CMID, 300), (1440, 596), (1470, 1240), (CMID, 1390)]
HOLE = (CMID, 850, 132, 88)
GLASS = [(CMID - 26, 930, CMID + 26, 1086), (CMID - 26, 628, CMID + 26, 774), (570, 836, 782, 880), (1026, 836, 1238, 880)]
CAVE_TALL = rocks.STEP * 2
SHADES = {"white": (226, 214, 255), "green": (70, 255, 130), "blue": (60, 150, 255), "violet": (190, 90, 255), "rose": (255, 76, 136), "amber": (255, 152, 20), "sun": (255, 244, 206), "lamp": (255, 206, 140), "water": (84, 206, 232)}
DARKNESS = np.array((0.34, 0.31, 0.46))
SLATE = recolour(isl.SAND, ramp((0, (120, 116, 142)), (190, (142, 138, 166)), (240, (158, 154, 182)), (255, (170, 166, 192))))
TRODDEN = recolour(isl.SAND, ramp((0, (158, 150, 172)), (190, (178, 170, 190)), (240, (196, 188, 206)), (255, (208, 200, 216))))
DARK_ROCK = ramp((0, (18, 14, 34)), (60, (44, 38, 70)), (105, (72, 66, 104)), (150, (100, 94, 134)), (195, (112, 106, 146)), (255, (150, 144, 182)))
BLACK = (17, 13, 30, 255)
RIM = ((13, (30, 24, 50, 255)), (10, (66, 58, 96, 255)), (6, (92, 84, 126, 255)), (2.6, (150, 142, 182, 255)))     # the black rock's edge, from the inside out
ROSE_GEM = lambda c: (min(255, c[2] * 1.02), c[0] * 0.55 + c[1] * 0.28, c[1] * 0.62 + c[2] * 0.22) if c[2] > c[0] + 16 else c
GEMS = {"blue": (1, 5, 9, None), "green": (2, 6, 10, None), "white": (3, 7, 11, None), "amber": (4, 8, 12, None), "rose": (1, 5, 9, recolour_with(ROSE_GEM)), "violet": (1, 5, 9, violet)}
CLUSTER, SHARD, PILLAR = 0, 1, 2
FALL_WIDE, FALL_FRAMES, FALL_X = 58, 4, 300


class CrystalCave(Tinted):
    """Everything that stands waits until the light has been painted on the floor and the walls, so it is not painted over."""
    colours = {
        "lagoon": ramp((0, (72, 190, 214)), (163, (72, 190, 214)), (180, (98, 212, 228)), (193, (140, 232, 240)), (206, (196, 250, 250))),
        "shallows": ramp((0, (42, 132, 184)), (163, (42, 132, 184)), (180, (58, 152, 200)), (193, (84, 176, 216)), (206, (130, 208, 234))),
        "reef": ramp((0, (32, 92, 156)), (129, (32, 92, 156)), (163, (44, 110, 176)), (180, (62, 132, 194))),
        "ocean": ramp((0, (32, 70, 134)), (129, (32, 70, 134)), (163, (42, 86, 152)), (180, (56, 104, 170))),
        "moss": lambda c: (c[0] * 0.66, c[1] * 1.0, min(255, c[2] * 0.7 + 40)),
    }

    def __init__(self, *args, **more):
        super().__init__(*args, **more)
        self.waiting, self.shine = [], []

    def build(self, im, cx, base, *args, **more):
        if self.waiting is None:
            return super().build(im, cx, base, *args, **more)
        self.waiting.append((base, im, cx, args, more))
        return round(cx - im.width / 2), round(base - im.height)

    def light(self, x, y, scale, energy, colour="lamp"):
        self.shine.append((x, y, scale * 52, colour, energy))

    def paint_light(self):
        """Every crystal's colour on the floor and the walls. It is the same all day long down here."""
        ys, xs = np.indices((self.h, self.w), dtype=np.float32)
        light = np.tile(DARKNESS.astype(np.float32), (self.h, self.w, 1))
        for x, y, reach, colour, energy in self.shine:
            x0, x1, y0, y1 = max(0, round(x - reach * 2.4)), min(self.w, round(x + reach * 2.4)), max(0, round(y - reach * 2)), min(self.h, round(y + reach * 2))
            near = np.exp(-(((xs[y0:y1, x0:x1] - x) / reach) ** 2 + ((ys[y0:y1, x0:x1] - y) * 1.25 / reach) ** 2) * 1.1)
            light[y0:y1, x0:x1] += near[:, :, None] * np.array(SHADES[colour], dtype=np.float32) / 255 * energy
        light = 1.28 * (1 - np.exp(-light * 1.15))
        light = np.round(light * 26) / 26
        px = np.array(self.ground).astype(np.float32)
        dry = ~self.wet & ~self.black
        px[dry, :3] = np.clip(px[dry, :3] * light[dry], 0, 255)
        self.ground = Image.fromarray(px.astype(np.uint8))
        waiting, self.waiting = self.waiting, None
        for base, im, cx, args, more in waiting:
            super().build(im, cx, base, *args, **more)


def gem(t, colour, shape, wide, x, base, reach=0.0, energy=0.5):
    """A crystal on the floor. Where the rock would be under it, it moves to the nearest free floor in front of the wall."""
    n, tint = GEMS[colour][shape], GEMS[colour][3]
    im = drawn(CAVE_THINGS, n, wide)
    if tint:
        im = tint(im)
    x, base = on_the_floor(t, x, base, wide // 2, 12)
    shade_under(t, im, x, base)
    t.thing(im, x, base, depth=max(8, round(im.height * 0.34)), glow=shining(im))
    if reach:
        t.light(x, base - 8, reach, energy, colour)
    t.glows.append((x, round(base - im.height * 0.42), round(im.width * 1.3 + 34), colour))


def on_the_floor(t, x, base, half, deep):
    """The spot nearest to this one with floor under the whole of a thing's foot, and a little beyond."""
    for far in range(0, 150, 3):
        for turn in range(0, 360, 20 if far else 360):
            u, v = round(x + far * math.cos(math.radians(turn))), round(base + far * math.sin(math.radians(turn)))
            if t.floor[v - deep:v + 5, u - half - 3:u + half + 3].all():
                return u, v
    raise ValueError("no floor near %d, %d" % (x, base))


def cave():
    t = CrystalCave("Holon_Crystal_Cave", CW // 16, CH // 16, seed=31)
    t.start()
    t.spawn, t.glows = (CMID, 1500), []
    grain = noise(t, 46, 9) + noise(t, 18, 4) * 0.5
    halls = t.drawing(*[("round", x - a, y - b, x + a, y + b) for x, y, a, b in HALLS.values()], *[("line", curve(points), wide) for points, wide in PASSAGES])
    inside = np.asarray(picture_of(halls).filter(ImageFilter.GaussianBlur(12)), dtype=np.float32) / 255 + grain * 0.10 > 0.5
    lakes = np.zeros((CH, CW), dtype=bool)
    for i, spot in enumerate(LAKES.values()):
        lakes |= blob(t, *spot, 3 + i)
    lakes &= inside & ~blob(t, *HOLE, 5)
    t.where.update(land=~lakes)
    isl.sea(t)
    px = np.array(t.ground)
    dry = ~lakes
    px[dry] = np.array(t.pattern(SLATE, CW, CH))[dry]
    coast = isl.away(lakes, 10) + noise(t, 9, 16)
    px[dry & (coast < 5)] = (128, 122, 152, 255)
    px[dry & (coast < 1.6)] = (72, 66, 104, 255)
    t.ground = Image.fromarray(px)
    face = rocks.raise_rock(t, ~inside, CAVE_TALL)
    wall = ~inside | face
    px = np.array(t.ground)
    px[wall] = np.array(recolour(t.ground, DARK_ROCK))[wall]
    rim = isl.away(inside, 18) + noise(t, 11, 77) * 1.6
    px[~inside] = BLACK
    for reach, colour in RIM:
        px[~inside & (rim < reach)] = colour
    t.ground = Image.fromarray(px)
    floor = inside & ~face & ~lakes
    trodden = rough(picture_of(t.drawing(("line", curve([(CMID, 1600), (CMID, 1080)]), 54), *[("line", curve(points), 50) for points, _ in PASSAGES[1:10]],
        ("line", curve([(CMID, 1100), (680, 1070), (556, 960), (536, 850), (580, 720), (700, 610), (CMID, 580), (1110, 610), (1228, 720), (1272, 850), (1252, 960), (1130, 1070), (CMID, 1100)]), 50), *[("round", x - 116, y - 66, x + 116, y + 66) for x, y in CLEARINGS])), noise(t, 13, 3), 4, 0.2) & floor
    paint(t, trodden, TRODDEN, rim=(118, 110, 140, 255), light=(224, 216, 232, 255))
    t.wet, t.floor, t.trodden, t.black = lakes, floor, trodden, ~inside & (rim >= RIM[1][0])
    t.phone = {"inside": inside, "lakes": lakes, "face": face, "way": trodden}
    t.busy |= trodden
    island_in_the_lake(t)
    glass_bridges(t)
    way_in(t)
    green_hall(t)
    blue_hall(t)
    champions_hall(t)
    rose_hall(t)
    amber_hall(t)
    round_the_lake(t)
    for x, y in list(CAVE_MARKS.values()) + list(CAVE_PEOPLE.values()):
        t.take(x - 24, y - 20, x + 24, y + 30)
    small_things(t)
    t.paint_light()
    still_shining(t)
    walls = ~inside | face | lakes & ~t.deck
    t.block(picture_of(walls), 8)
    t.solid(0, CH - 6, CW, 14)
    t.door("Holon_Crystal_Island", CMID, CH - 18, "above", (96, 18))
    for name, at in {**CAVE_MARKS, **CAVE_PEOPLE}.items():
        t.marker(name, *at)
    save_glows(t)
    return t


def island_in_the_lake(t):
    """The hole in the roof is right over it, so this is the only place down here where anything green grows."""
    x, y, a, b = HOLE
    turf = blob(t, x, y, a - 12, b - 11, 8)
    bare = t.drawing(("line", [(x, y - 90), (x, y + 90)], 22), ("line", [(x - 130, y + 8), (x + 130, y + 8)], 22), ("round", x - 50, y - 26, x + 50, y + 40))
    turf &= ~rough(picture_of(bare), noise(t, 13, 6), 5, 0.3)
    t.fill("moss", 0, 0, CW, CH, picture_of(turf))
    px = np.array(t.ground)
    px[rocks.edge_of(turf)] = (70, 124, 96, 255)
    t.ground = Image.fromarray(px)
    t.light(x, y, 3.0, 1.5, "sun")
    t.light(x, y, 1.6, 0.9, "sun")
    tree = rosy(drawn(PALMS, 1, 62))
    t.build(tree, x - 72, y - 22, depth=10, inset=22)
    t.take(x - 100, y - 90, x - 44, y - 16)
    gem(t, "white", CLUSTER, 44, x + 70, y - 26)
    put(t, LAMPS, 7, 27, x + 74, y + 48, 9)
    t.take(x - a, y - b, x + a, y + b)
    t.read("Sunny_Bench", "The only bench down here in the sun. There's a rota.", x + 74, y + 48, 44)


def glass_bridges(t):
    """Glass over deep water, held up at both ends by crystals. It's thicker than it looks."""
    glass = drawn(CAVE_THINGS, 14, 64)
    glass = glass.crop((4, 4, 60, glass.height - 4))
    deck = np.zeros((CH, CW), dtype=bool)
    for x0, y0, x1, y1 in GLASS:
        deck[y0:y1, x0:x1] = True
        t.take(x0 - 10, y0 - 10, x1 + 10, y1 + 16)
    px, pat = np.array(t.ground).astype(float), np.array(t.pattern(glass, CW, CH)).astype(float)
    px[deck, :3] = px[deck, :3] * 0.22 + pat[deck, :3] * 0.76
    under = shift(deck, 0, 7) & ~deck
    px[under, :3] = (74, 118, 172)
    px[shift(deck, 0, 7) & ~shift(deck, 0, 6), :3] = (24, 28, 62)
    edge = rocks.edge_of(deck, 4)
    px[edge, :3] = (206, 236, 255)
    px[rocks.edge_of(deck), :3] = (36, 44, 88)
    t.ground = Image.fromarray(px.astype(np.uint8))
    t.deck = deck
    t.wet = t.wet & ~deck & ~under
    for x0, y0, x1, y1 in GLASS:
        tall = y1 - y0 > x1 - x0
        t.light((x0 + x1) / 2, (y0 + y1) / 2, 1.8, 0.9, "blue")
        for x, y in ((x0 - 4, y0 + 10), (x1 + 4, y0 + 10), (x0 - 4, y1 + 4), (x1 + 4, y1 + 4)) if tall else ((x0 + 4, y0 + 2), (x1 - 4, y0 + 2), (x0 + 4, y1 + 12), (x1 - 4, y1 + 12)):
            im = drawn(CAVE_THINGS, 9, 15)
            t.build(im, x, y, depth=8, inset=2)


def cave_lamp(t, x, base):
    im = drawn(LAMPS, 3, 13)
    x, base = on_the_floor(t, x, base, 8, 10)
    shade_under(t, im, x, base, 4)
    t.build(im, x, base, depth=8, inset=3, glow=burning(im))
    t.take(x - 12, base - 14, x + 12, base + 4)
    t.light(x, base - 6, 1.9, 0.62)


def way_in(t):
    t.light(CMID, 1600, 2.6, 1.3, "sun")
    t.light(CMID, 1420, 4.4, 0.34, "white")
    for x, base in ((834, 1520), (974, 1520), (836, 1300), (972, 1300)):
        cave_lamp(t, x, base)
    put(t, LAMPS, 9, 34, 1062, 1388, 13)
    t.read("Sign_In", "The visitors' book. Under \"reason for visit\" everybody's put \"just looking\". There are four pages of it.", 1062, 1388, 56)
    put(t, "252_mine_props", 5, 16, 1092, 1384, 9)
    for k, x in enumerate((742, 776, 810)):
        gem(t, "white", (CLUSTER, PILLAR, CLUSTER)[k], (40, 24, 34)[k], x - 14, (1362, 1346, 1356)[k], 1.5, 0.3)
    put(t, "252_mine_props", 6, 17, 752, 1430, 9)
    t.read("Helmets", "A barrel for lost property. One glove, one flask, and one very small helmet with \"FLUFFY\" on it.", 752, 1430, 40)
    gem(t, "white", CLUSTER, 48, 1096, 1450, 1.6, 0.4)


def green_hall(t):
    """Moss, mushrooms and a pond: the damp room. Everything in it is comfortable except the chairs."""
    t.light(330, 1200, 5.0, 0.95, "green")
    for shape, wide, x, base in ((CLUSTER, 86, 200, 1124), (PILLAR, 30, 256, 1112), (CLUSTER, 70, 428, 1122), (CLUSTER, 58, 130, 1220), (CLUSTER, 54, 470, 1360), (PILLAR, 28, 156, 1172), (CLUSTER, 48, 356, 1382)):
        gem(t, "green", shape, wide, x, base, 1.9, 0.42)
    for n, wide, x, base in ((2, 21, 126, 1296), (6, 16, 144, 1310), (1, 19, 314, 1330), (5, 15, 330, 1340), (3, 18, 520, 1180), (10, 21, 204, 1362), (9, 15, 222, 1370), (2, 16, 486, 1146)):
        put(t, "259_glow_mushrooms_lit", n, wide, x, base, 10)
        t.light(x, base - 8, 1.0, 0.4, {1: "blue", 5: "blue", 9: "blue", 3: "amber"}.get(n, "green"))
    put(t, TABLES, 5, 34, 380, 1226, 14)
    t.read("Pond", "A pond. The frog in it hums a third above the crystals. It's a duet, and they've been rehearsing.", 226, 1324, 80)


def blue_hall(t):
    """The waterfall."""
    t.light(350, 560, 5.0, 0.8, "blue")
    t.light(300, 490, 3.0, 0.5, "water")
    for shape, wide, x, base in ((CLUSTER, 92, 432, 442), (CLUSTER, 78, 172, 450), (PILLAR, 34, 494, 474), (CLUSTER, 60, 540, 520), (CLUSTER, 56, 138, 620), (PILLAR, 30, 118, 572), (CLUSTER, 60, 470, 710), (CLUSTER, 44, 214, 716)):
        gem(t, "blue", shape, wide, x, base, 1.9, 0.42)
    put(t, TABLES, 4, 34, 420, 598, 14)
    t.read("Waterfall", "Somebody's put a rubber duck in the waterfall. It goes round. It seems to be having a better day than most people.", 300, 554, 120)


def champions_hall(t):
    """Where the best deck in the game sits in a very comfortable chair."""
    t.light(CMID, 250, 5.6, 0.86, "violet")
    im = recolour(drawn(CRYSTALS, 5, 132), lambda c: (min(255, c[0] * 0.62 + c[2] * 0.25), c[1] * 0.56, min(255, c[0] * 0.78 + 8)) if c[0] > c[2] else (min(255, c[0] * 0.7 + c[2] * 0.3), c[1] * 0.78, min(255, c[2] * 1.02)))
    t.arena = im
    t.take(CMID - 96, 210, CMID + 96, 370)
    for shape, wide, x, base in ((CLUSTER, 120, 800, 182), (CLUSTER, 120, 1008, 182), (PILLAR, 40, 724, 218), (PILLAR, 40, 1084, 218), (CLUSTER, 74, 670, 262), (CLUSTER, 74, 1138, 262), (CLUSTER, 54, 740, 386), (CLUSTER, 54, 1068, 386)):
        gem(t, "violet", shape, wide, x, base, 2.0, 0.44)
    chair = reduce(armchair().resize((176, 184), Image.NEAREST), (31, 32))
    shade_under(t, chair, CMID, 190)
    t.build(chair, CMID, 190, depth=14, inset=2)
    t.take(CMID - 20, 156, CMID + 20, 194)
    t.read("Chair", "An armchair, carried down here by hand, by somebody who then needed to sit in it. The cushion says \"RUNNER-UP, NINE TIMES\".", CMID, 190, 40, 20)


def armchair():
    im = Image.new("RGBA", (44, 46))
    d = ImageDraw.Draw(im)
    dark, mid, light = (112, 44, 108, 255), (170, 74, 156, 255), (212, 122, 196, 255)
    d.rounded_rectangle((6, 0, 37, 34), 8, fill=mid, outline=INK)
    d.rounded_rectangle((10, 3, 33, 22), 6, fill=light)
    for x in (15, 22, 29):
        d.rectangle((x - 1, 10, x, 11), fill=dark)
    d.rounded_rectangle((8, 22, 35, 40), 4, fill=(244, 206, 120, 255), outline=INK)
    d.line((11, 25, 32, 25), fill=(255, 236, 178, 255))
    for x in (0, 33):
        d.rounded_rectangle((x, 16, x + 10, 41), 4, fill=mid, outline=INK)
        d.line((x + 3, 19, x + 7, 19), fill=light)
        d.rectangle((x + 2, 42, x + 8, 45), fill=(120, 76, 60, 255), outline=INK)
    d.rectangle((11, 36, 32, 42), fill=dark, outline=INK)
    return im


def rose_hall(t):
    """The echo chamber. It answers back."""
    t.light(1460, 560, 5.0, 0.84, "rose")
    for shape, wide, x, base in ((CLUSTER, 96, 1390, 446), (CLUSTER, 84, 1530, 446), (PILLAR, 36, 1320, 470), (PILLAR, 36, 1604, 480), (CLUSTER, 60, 1272, 520), (CLUSTER, 58, 1676, 560), (CLUSTER, 58, 1340, 712), (CLUSTER, 46, 1500, 728)):
        gem(t, "rose", shape, wide, x, base, 1.9, 0.42)
    put(t, TABLES, 7, 34, 1400, 600, 14)
    t.read("Echo", "If you say \"hello\", it says \"hello\". If you say \"good game\", it says \"was it?\"", 1460, 450, 60)
    t.read("Spring", "A warm spring. There's a towel over the best rock. There's been a towel over the best rock since six o'clock.", 1600, 668, 70)


def amber_hall(t):
    """Everybody's camp: tents, a kettle and socks."""
    t.light(1476, 1200, 5.0, 1.25, "amber")
    for shape, wide, x, base in ((CLUSTER, 88, 1376, 1122), (PILLAR, 30, 1562, 1112), (CLUSTER, 74, 1616, 1124), (CLUSTER, 58, 1682, 1230), (CLUSTER, 50, 1340, 1368), (PILLAR, 28, 1656, 1176), (CLUSTER, 46, 1450, 1388)):
        gem(t, "amber", shape, wide, x, base, 1.9, 0.42)
    put(t, CARAVAN, 1, 52, 1604, 1320, 24)
    put(t, CARAVAN, 2, 50, 1336, 1212, 24)
    put(t, "74_camp_things", 9, 32, 1488, 1268, 14, glow=burning(drawn("74_camp_things", 9, 32)))
    t.light(1488, 1264, 2.2, 0.8)
    for x, base in ((1440, 1282), (1536, 1282)):
        t.thing(town_kit.prop("log"), x, base, depth=10)
    t.read("Kettle", "The kettle. It's the reason anybody ever finds this place.", 1488, 1270, 50)


def round_the_lake(t):
    t.light(CMID, 850, 7.0, 0.42, "water")
    for colour, shape, wide, x, base in (("blue", CLUSTER, 70, 626, 640), ("rose", CLUSTER, 70, 1180, 640), ("green", CLUSTER, 60, 606, 1104), ("amber", CLUSTER, 60, 1202, 1104), ("white", PILLAR, 32, 800, 584), ("white", PILLAR, 32, 1008, 584),
                                         ("green", PILLAR, 28, 700, 1132), ("amber", PILLAR, 28, 1108, 1132), ("blue", CLUSTER, 46, 494, 742), ("rose", CLUSTER, 46, 1316, 742)):
        gem(t, colour, shape, wide, x, base, 1.8, 0.4)
    for x, base in ((470, 940), (1338, 940), (840, 1180), (968, 1180), (232, 880), (1578, 880), (600, 420), (1208, 420)):
        cave_lamp(t, x, base)
    t.read("Lake", "The lake's so clear that you can see the bottom. Somebody's lost a coin down there. It landed on tails, of course.", CMID - 150, 1060, 90)


def small_things(t):
    """Stones, moss and single crystals along the walls."""
    near = [k for k in HALLS if k != "lake"]
    done = 0
    for _ in range(5000):
        x, y = t.rng.randrange(60, CW - 60), t.rng.randrange(90, CH - 60)
        if done > 80 or not t.floor[y - 14:y + 6, x - 18:x + 18].all() or not t.free(x - 20, y - 18, x + 20, y + 6):
            continue
        done += 1
        colour = min(near, key=lambda k: math.hypot(HALLS[k][0] - x, HALLS[k][1] - y))
        colour = colour if colour in GEMS else "white"
        if done % 3:
            im = recolour(drawn(ROCKS, 1 + done % 2, 14), DARK_ROCK)
            t.ground.alpha_composite(im, (x - 7, y - im.height))
            t.take(x - 46, y - 40, x + 46, y + 40)
        else:
            gem(t, colour, CLUSTER, 26, x, y, 0.9, 0.35)
            t.take(x - 60, y - 50, x + 60, y + 50)


def fall_picture(frame, wide, tall):
    """The waterfall, four pictures that follow one another."""
    ys, xs = np.indices((tall, wide))
    lane = np.sin(xs * 1.9) * 7 + np.sin(xs * 0.63) * 9
    run = ((ys - frame * 16 / FALL_FRAMES * 1.0 + lane).astype(int)) % 16
    px = np.zeros((tall, wide, 4), dtype=np.uint8)
    px[:] = (74, 158, 214, 255)
    px[run < 8] = (112, 196, 234, 255)
    px[run < 3] = (206, 244, 252, 255)
    px[(xs < 2) | (xs >= wide - 2)] = (46, 104, 170, 255)
    foam = ys > tall - 9 - (np.sin(xs * 0.8 + frame * 1.6) * 2.5)
    px[foam] = (228, 250, 255, 255)
    px[ys < 3] = (228, 250, 255, 255)
    return Image.fromarray(px)


def still_shining(t):
    """What the light must not be painted over: the waterfall, the moss that glows, the champion's circle and the beam from the roof."""
    column = np.nonzero(t.wet[:, FALL_X])[0]
    foot = int(column[column > 300][0]) + 12
    tall = CAVE_TALL + 26
    strip = Image.new("RGBA", (FALL_WIDE * FALL_FRAMES, tall))
    for k in range(FALL_FRAMES):
        strip.paste(fall_picture(k, FALL_WIDE, tall), (k * FALL_WIDE, 0))
    strip.save(os.path.join(PROJECT, PICTURES, "Living", "Holon_Cave_Fall.png"), optimize=True)
    t.ground.alpha_composite(fall_picture(0, FALL_WIDE, tall), (FALL_X - FALL_WIDE // 2, foot - tall))
    t.fall = (FALL_X, foot - tall // 2)
    im = t.arena
    t.ground.alpha_composite(shadow_oval(im.width, 40), (CMID - im.width // 2 + 3, 288 + im.height // 2 - 34))
    t.ground.alpha_composite(im, (CMID - im.width // 2, 288 - im.height // 2))
    for n, wide, x, y in ((31, 38, 176, 1246), (32, 28, 446, 1282), (31, 32, 300, 1178), (31, 30, 500, 1236), (32, 22, 390, 1320), (31, 28, 180, 1346)):
        if t.floor[y:y + 24, x - wide // 2:x + wide // 2].all():
            t.ground.alpha_composite(drawn(CAVE_THINGS, n, wide), (x - wide // 2, y))
    for n, wide, x, y in ((33, 38, 286, 1034), (34, 30, 440, 1040), (33, 32, 200, 1050), (34, 25, 342, 1022)):
        column = np.nonzero(t.phone["face"][:, x])[0]
        column = column[column > 900]
        if len(column):
            t.ground.alpha_composite(drawn(CAVE_THINGS, n, wide), (x - wide // 2, int(column[0]) - 6))
    beam = Image.new("RGBA", (CW, CH))
    d = ImageDraw.Draw(beam)
    x, y, a, b = HOLE
    d.polygon([(x - 70, 470), (x + 50, 470), (x + a - 22, y + 20), (x - a + 22, y + 20)], fill=(255, 246, 206, 40))
    d.ellipse((x - a + 22, y - 40, x + a - 22, y + b - 8), fill=(255, 246, 206, 40))
    d.polygon([(x - 40, 470), (x + 16, 470), (x + 56, y + 30), (x - 62, y + 30)], fill=(255, 250, 224, 62))
    alpha = np.array(beam)
    fade = np.clip((np.arange(CH) - 470) / 190, 0, 1)[:, None]
    alpha[:, :, 3] = (alpha[:, :, 3] * fade).astype(np.uint8)
    t.over.alpha_composite(Image.fromarray(alpha))


CAVE_MARKS = {"Way_In": (CMID, 1440), "Torch": (1000, 1410), "Sunny": (CMID, 872), "Champion_Chair": (CMID, 204), "Champion_Mark": (CMID, 400), "Echo_Mark": (1460, 500), "Kettle_Mark": (1488, 1300), "Fall_Mark": (330, 590), "Pond_Mark": (290, 1330), "Lake_South": (CMID, 1112)}
CAVE_PEOPLE = {"k1": (1560, 1246), "e1": (1500, 500), "t1": (560, 780), "r1": (1034, 396),
               "o1": (800, 1400), "o2": (420, 1330), "o3": (330, 1296), "o4": (1440, 1216), "o5": (1392, 1246), "o6": (250, 590), "o7": (430, 520), "o8": (1500, 640), "o9": (1360, 540), "o10": (744, 1112),
               "o11": (1130, 1080), "o12": (860, 880), "o13": (1040, 1440), "o14": (230, 1190), "o15": (1560, 710), "o16": (770, 330), "o17": (300, 900), "o18": (1510, 900),
               "o20": (634, 362), "o21": (1178, 362), "o22": (700, 640), "o23": (780, 236), "o24": (1110, 640)}

MAPS = {"Holon_Crystal_Island": island, "Holon_Crystal_Cave": cave}
