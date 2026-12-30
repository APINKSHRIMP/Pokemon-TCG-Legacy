"""Holon's last two maps. The crystal island is a ring of rose sand and blue-green grass round a lagoon, with the tournament on an
islet in the middle under paper lanterns; the ferry comes in from the south and the cave is up the steps in the north.
The crystal cave goes round an underground lake, through five chambers that each shine in the colour of their own crystals; daylight
falls through a hole in the roof onto the island in the lake.
"""
import math
import os

import numpy as np
from PIL import ImageDraw, ImageFilter

import map_southern_island as isl
import rocks
import town_kit
from area_camp import burning
from city_kit import City, curve, drawn, noise, picture_of, shift
from map_ex_hub import INK, blob, ellipse, paint
from map_silver_lake import rough
from room_kit import PROJECT, Image
from town_kit import SHADOW, ramp, recolour

PICTURES = "Image_Assets/Map_Objects"
CRYSTALS, CAVE_THINGS, CAVES, PALMS, BEACH, REEF, SWAMP = "26_crystal_island", "91_crystal_cave", "216_caves", "48_palms", "49_beach", "51_reef", "218_swamp"
LAMPS, TABLES, FESTIVAL, MARKET, HUTS, CARAVAN, STONES = "200_lamps", "66_battle_tables", "65_festival", "98_market", "50_island_buildings", "70_caravan", "87_holon_water"
SEA_THINGS, BOATS, ROCKS = "52_sea_things", "220_boats_more", "99_rocks"


class Tinted(City):
    """A town whose water and grass wear the colours in `colours`. They stay on the fixed tiles, so they still move."""
    colours = {}

    def __init__(self, *args, **more):
        super().__init__(*args, **more)
        first, places = town_kit.first_tiles()
        self.bank = first.copy()
        for name, change in self.colours.items():
            x, y, w, h = (v * 16 for v in places[name])
            box = town_kit.WATERS[name][0] if name in town_kit.WATERS else town_kit.GRASSES[name]
            self.bank.paste(recolour(town_kit.ch(*box, False), change), (x, y))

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
def shining(im, share=0.42):
    """A crystal at night: everything on it but its outline and the stones round its foot."""
    px = np.asarray(im).astype(int)
    r, g, b = px[:, :, 0], px[:, :, 1], px[:, :, 2]
    colourful = np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b) > 22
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


def crystal(t, sheet, n, wide, x, base, change=None, light=0.0):
    im = drawn(sheet, n, wide)
    if change:
        im = change(im)
    shade_under(t, im, x, base)
    t.thing(im, x, base, depth=max(8, round(im.height * 0.34)), glow=shining(im))
    if light:
        t.light(x, base - im.height * 0.4, light, 0.4)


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


def posts(t, x, y0, y1, colour=((170, 116, 78, 255), (214, 160, 112, 255)), step=34):
    """A rope between short posts, up one side of a plank way."""
    d = ImageDraw.Draw(t.ground)
    ys = list(range(y0, y1 + 1, step))
    for a, b in zip(ys, ys[1:]):
        d.line((x, a - 9, x, b - 9), fill=(236, 214, 168, 255), width=2)
    for y in ys:
        im = Image.new("RGBA", (7, 17))
        p = ImageDraw.Draw(im)
        p.rectangle((0, 1, 6, 16), fill=colour[0], outline=INK)
        p.rectangle((1, 1, 5, 4), fill=colour[1])
        t.build(im, x, y + 3, depth=8, inset=1)


# -- the island ------------------------------------------------------------------------------------------------
W, H, MID = 1904, 1712, 950
COAST = [(560, -40), (1350, -40), (1420, 240), (1560, 276), (1680, 286), (1744, 340), (1768, 450), (1722, 590), (1738, 730), (1790, 880), (1782, 1030), (1704, 1160), (1640, 1290), (1560, 1410),
         (1440, 1500), (1280, 1556), (1110, 1566), (960, 1540), (820, 1556), (660, 1566), (500, 1530), (380, 1440), (280, 1340), (190, 1220), (150, 1090), (176, 980), (136, 840), (146, 680), (206, 560), (290, 486), (360, 430), (420, 300)]
LAGOON = (MID, 930, 338, 236)
MOUTH = [(1130, 1040), (1290, 1130), (1440, 1230), (1580, 1330), (1760, 1470)]
INLET = [(60, 700), (190, 690), (300, 676), (386, 720), (424, 800), (420, 884), (360, 946), (240, 968), (60, 950)]
ISLET = (MID, 916, 206, 132)
OUTER = [(1800, 250, 62, 26), (96, 1420, 60, 26), (1800, 1590, 58, 24), (110, 300, 52, 22)]
TERRACE = [(480, -40), (456, 110), (430, 190), (384, 300), (346, 410), (396, 500), (560, 536), (760, 552), (MID, 556), (1140, 552), (1330, 530), (1452, 470), (1470, 370), (1470, 230), (1440, 110), (1430, -40)]
MASSIF = [(540, -40), (520, 100), (610, 176), (780, 212), (MID, 220), (1120, 212), (1290, 176), (1390, 90), (1370, -40)]
TERRACE_TALL, MASSIF_TALL = 44, 93
CAVE_FOOT = 330
TERRACE_ENDS = ((420, 590), (1320, 1480))   # where crystals close the way round behind the massif
STEPS_WIDE = 128
JETTY = [(620, 1500, 676, 1662), (560, 1608, 740, 1662)]
BRIDGES = [(MID - 26, 1030, MID + 26, 1186), (MID - 26, 680, MID + 26, 806), (590, 896, 764, 940)]
MOUTH_BRIDGE = (1384, 1140, 1440, 1330)
BOARDWALK = [(268, 806, 480, 850), (232, 770, 330, 890)]
STONE_CIRCLE = (1590, 420, 106, 78)
CAMP = (1560, 900, 122, 84)
STALL = (780, 1300)
HUT = (330, 1190)
WARM_POOL = (1446, 690, 62, 36)
RING = [(MID, 640), (1130, 640), (1290, 690), (1370, 800), (1392, 930), (1400, 1060), (1412, 1160), (1412, 1330), (1330, 1390), (1180, 1310), (1060, 1262), (MID, 1240), (820, 1240), (660, 1190),
        (560, 1090), (520, 960), (520, 850), (550, 740), (650, 670), (780, 640), (MID, 640)]
TRAILS = [([(650, 1520), (650, 1400), (720, 1280), (780, 1240)], 62), ([(MID, 1240), (MID, 1170)], 58), ([(MID, 690), (MID, 580)], 70),
          ([(1310, 700), (1420, 600), (1510, 520), (1590, 450)], 52), ([(1390, 930), (1480, 930), (1560, 920)], 54), ([(1340, 1390), (1240, 1440), (1120, 1450), (980, 1430), (830, 1430), (660, 1430)], 50),
          ([(560, 1110), (470, 1200), (380, 1230), (330, 1220)], 50), ([(470, 1210), (480, 1330), (600, 1420)], 48), ([(420, 828), (520, 828)], 50), ([(1390, 760), (1440, 750)], 44)]
HILL_TRAILS = [([(MID, 570), (MID, 330)], 74), ([(MID, 450), (780, 440), (600, 420), (500, 390)], 50), ([(MID, 450), (1130, 440), (1280, 420), (1380, 390)], 50)]
ROSE = recolour(isl.SAND, lambda c: (min(255, c[0] * 1.02), c[1] * 0.925, c[2] * 0.99 + 4))
SHELL = recolour(isl.SAND, lambda c: (min(255, c[0] * 1.02), c[1] * 0.985, c[2] * 1.03))
VIOLET_ROCK = ramp((0, (44, 30, 70)), (60, (74, 54, 112)), (105, (112, 88, 156)), (150, (152, 126, 190)), (195, (194, 172, 220)), (255, (238, 224, 246)))
STANDING_STONE = ramp((0, (44, 40, 66)), (110, (120, 116, 146)), (160, (168, 164, 190)), (255, (240, 236, 246)))
PLUM_WOOD = lambda c: (min(255, c[0] * 1.0), c[1] * 0.90, min(255, c[2] * 1.12))
LANTERN_GLOW = 130
PAPER = ((255, 128, 146), (255, 204, 96), (112, 226, 214), (196, 146, 255), (255, 166, 104))
FRONDS = {"teal": lambda c: (c[0] * 0.42, min(255, c[1] * 0.92), min(255, c[2] * 0.7 + c[1] * 0.62)), "violet": lambda c: (min(255, c[1] * 0.62 + c[0] * 0.3), c[1] * 0.46, min(255, c[1] * 0.98)),
          "rose": lambda c: (min(255, c[1] * 1.04), c[1] * 0.52, min(255, c[1] * 0.72))}


class CrystalIsland(Tinted):
    colours = {
        "lagoon": ramp((0, (126, 236, 222)), (163, (126, 236, 222)), (180, (150, 243, 229)), (193, (180, 249, 236)), (206, (220, 254, 246))),
        "shallows": ramp((0, (74, 208, 212)), (163, (74, 208, 212)), (180, (94, 219, 219)), (193, (124, 230, 228)), (206, (170, 242, 238))),
        "reef": ramp((0, (66, 158, 210)), (129, (66, 158, 210)), (163, (90, 178, 222)), (180, (116, 196, 230))),
        "ocean": ramp((0, (84, 112, 196)), (129, (84, 112, 196)), (163, (102, 132, 210)), (180, (124, 154, 222))),
        "grass": lambda c: (c[0] * 0.70, c[1] * 0.955, min(255, c[2] * 0.80 + 44)),
    }


def leaf(kind):
    """Leaves in one of the island's own colours; trunks stay as they are."""
    change = FRONDS[kind]
    return lambda im: recolour(im, lambda c: change(c) if c[1] > c[0] * 1.02 and c[1] > c[2] + 14 else c)


def palm(t, n, kind, x, base, wide=66):
    im = leaf(kind)(drawn(PALMS, n, wide))
    lean = {3: 0.22, 4: -0.26}.get(n, 0)
    t.ground.alpha_composite(shadow_oval(40, 13), (round(x + im.width * lean) - 14, base - 9))
    t.build(im, x, base, depth=10, inset=round(im.width * 0.38))
    t.take(x - wide * 0.42, base - im.height * 0.5, x + wide * 0.42, base + 5)


def shadow_oval(w, h):
    im = Image.new("RGBA", (w, h))
    ImageDraw.Draw(im).ellipse((0, 0, w - 1, h - 1), fill=SHADOW)
    return im


def lamp(t, x, base, colour=None):
    """A paper lantern on a wooden post."""
    im = drawn(LAMPS, 5, 24)
    px = np.array(im).astype(int)
    paper = (px[:, :, 3] > 200) & (px[:, :, 0] > 210) & (px[:, :, 2] > 150)
    paper[:, :10] = False
    colour = np.array(colour or PAPER[(x // 7 + base // 5) % len(PAPER)])
    px[paper, :3] = np.clip(px[paper, :3] * 0.35 + colour * 0.68, 0, 255)
    im = Image.fromarray(px.astype(np.uint8))
    glow = np.zeros(px.shape, dtype=np.uint8)
    glow[paper, :3] = colour
    glow[paper, 3] = LANTERN_GLOW
    t.build(im, x, base, depth=9, inset=8, glow=Image.fromarray(glow))
    t.take(x - 13, base - 14, x + 13, base + 4)
    t.light(x + 4, base - 22, 2.4, 0.64)


def lantern_strings(t, spans):
    """Paper lanterns on strings high over the ground."""
    over, glow = ImageDraw.Draw(t.over), ImageDraw.Draw(t.glow_over)
    n = 0
    for (x0, y0), (x1, y1), many, sag in spans:
        at = lambda u: (x0 + (x1 - x0) * u, y0 + (y1 - y0) * u + sag * (1 - (2 * u - 1) ** 2))
        over.line([at(k / 24) for k in range(25)], fill=INK, width=1)
        for k in range(1, many + 1):
            x, y = (round(v) for v in at(k / (many + 1)))
            c = PAPER[n % len(PAPER)]
            n += 1
            dark, light = tuple(round(v * 0.74) for v in c), tuple(round(v * 0.4 + 153) for v in c)
            over.ellipse((x - 6, y + 2, x + 6, y + 15), fill=c + (255,), outline=INK)
            over.line((x - 3, y + 5, x - 3, y + 11), fill=light + (255,), width=2)
            over.line((x + 3, y + 4, x + 3, y + 13), fill=dark + (255,))
            over.rectangle((x - 2, y + 1, x + 2, y + 2), fill=INK)
            over.rectangle((x - 2, y + 15, x + 2, y + 16), fill=INK)
            glow.ellipse((x - 5, y + 3, x + 5, y + 14), fill=c + (LANTERN_GLOW,))


def tall_post(t, x, base):
    im = Image.new("RGBA", (8, 62))
    d = ImageDraw.Draw(im)
    d.rectangle((1, 3, 6, 61), fill=(172, 116, 84, 255), outline=INK)
    d.line((3, 5, 3, 59), fill=(216, 160, 118, 255))
    d.rectangle((0, 0, 7, 5), fill=(236, 190, 140, 255), outline=INK)
    t.build(im, x, base, depth=8, inset=1)
    t.take(x - 8, base - 14, x + 8, base + 4)
    return x, base - 58


def violet_rock(t, top, tall):
    face = rocks.raise_rock(t, top, tall)
    px, ours = np.array(t.ground), top | face
    ours |= shift(ours, 0, 1)
    px[ours] = np.array(recolour(t.ground, VIOLET_ROCK))[ours]
    t.ground = Image.fromarray(px)
    return face


def stone_steps(t, cx, foot, wide):
    im = recolour(drawn(rocks.CLIFFS, 13, wide), VIOLET_ROCK)
    x, y = round(cx - im.width / 2), foot - im.height
    t.ground.alpha_composite(im, (x, y))
    side = round(im.width * 0.24)
    for sx in (x, x + im.width - side):
        t.solid(sx, y + 6, side, im.height - 10)
    t.take(x - 6, y - 10, x + im.width + 6, foot + 10)
    return x + side, y - 8, x + im.width - side, foot + 6


def island():
    t = CrystalIsland("Holon_Crystal_Island", W // 16, H // 16, seed=23)
    t.start()
    t.spawn, t.open = (648, 1560), []
    ys, xs = np.indices((H, W))
    coarse = noise(t, 46, 5)
    lagoon = blob(t, *LAGOON, 7) & ~blob(t, *ISLET, 4) | t.drawing(("line", curve(MOUTH), 112))
    lagoon = rough(picture_of(lagoon), coarse, 9, 0.34) & ~blob(t, *ISLET, 4)
    inlet = isl.blob(t, INLET, coarse, 8, 0.28)
    land = isl.blob(t, COAST, coarse, 9, 0.3) & ~lagoon & ~inlet
    land = np.asarray(picture_of(land).filter(ImageFilter.GaussianBlur(13))) > 127
    land &= ~blob(t, *WARM_POOL, 3)
    islets = np.zeros((H, W), dtype=bool)
    for i, spot in enumerate(OUTER):
        islets |= blob(t, *spot, 3 + i)
    high = isl.blob(t, TERRACE, coarse, 8, 0.16)
    land |= islets | high
    t.where.update(land=land)
    isl.sea(t)
    beach(t, land)
    top = isl.blob(t, MASSIF, coarse, 8, 0.18)
    wet = np.asarray(Image.fromarray(isl.away(np.asarray(picture_of(~land).resize((W // 4, H // 4), Image.BOX)) > 127, 24).astype(np.float32)).resize((W, H), Image.BICUBIC)) * 4
    islet = ellipse(t, ISLET[0], ISLET[1], ISLET[2] + 30, ISLET[3] + 30)
    grass = land & ~islets & ~islet & (wet + noise(t, 34, 11) * 20 + noise(t, 12, 12) * 6 > 46) & (ys < 1360 + noise(t, 60, 14) * 36)
    for x, y, a, b in (STONE_CIRCLE[:2] + (150, 120), CAMP):
        grass &= ~blob(t, x, y, a, b, 6) | (x < 1500)
    lawn(t, grass)
    faces = violet_rock(t, high, TERRACE_TALL)
    meadow = high & ~shift(~high, 12, 0) & ~shift(~high, -12, 0) & ~shift(~high, 0, -12) & (noise(t, 40, 19) + noise(t, 14, 20) * 0.4 > -0.52)
    lawn(t, meadow)
    faces |= violet_rock(t, top, MASSIF_TALL)
    lips(t, high | top)
    ways = t.drawing(("line", curve(RING), 62), *[("line", curve(points), wide) for points, wide in TRAILS])
    ways = rough(picture_of(ways), noise(t, 13, 3), 4, 0.18) & land & ~high & ~faces & ~islet
    hill = rough(picture_of(t.drawing(*[("line", curve(points), wide) for points, wide in HILL_TRAILS])), noise(t, 13, 4), 4, 0.18) & high & ~top & ~faces
    circle = blob(t, *STONE_CIRCLE, 8) & land
    paint(t, ways | hill | circle, SHELL, rim=(196, 146, 158, 255), light=(255, 246, 222, 255))
    foot = max(np.nonzero(faces[400:720, MID])[0]) + 404
    t.open.append(stone_steps(t, MID, foot, STEPS_WIDE))
    t.lagoon, t.high, t.top, t.faces, t.ways = lagoon | inlet, high, top, faces, ways | hill | circle
    t.hard_later = t.ways
    t.grass = (grass & ~high | meadow & ~top) & ~t.ways & ~faces
    t.deck = planks(t, BRIDGES + [MOUTH_BRIDGE] + BOARDWALK + JETTY, PLUM_WOOD)
    t.busy |= t.ways | t.deck
    t.sand = land & ~grass & ~high & ~faces & ~t.ways
    t.phone = {"land": land, "grass": t.grass, "rock": high, "top": top, "face": faces, "way": t.ways, "deck": t.deck}
    handrails(t)
    cave_mouth(t)
    lookout(t)
    ground_of_the_cup(t)
    jetty(t)
    mangroves(t)
    hermit(t)
    xylophone(t)
    mart(t)
    stone_circle(t)
    warm_pool(t)
    wreck(t)
    bathing(t)
    coral(t)
    lamps(t)
    greenery(t)
    loose_crystals(t)
    island_walls(t, land)
    island_marks(t)
    return t


def beach(t, land):
    px = np.array(t.ground)
    sand = np.array(t.pattern(ROSE, W, H))
    px[land] = sand[land]
    grain = noise(t, 60, 41) + noise(t, 20, 42) * 0.4
    px[land & (grain > 0.55), :3] = np.clip(px[land & (grain > 0.55), :3] * np.array((1.0, 0.965, 1.03)), 0, 255).astype(np.uint8)
    out = isl.away(~land, 12) + noise(t, 9, 16) * 1.2
    px[land & (out < 6)] = (224, 184, 196, 255)
    px[land & (out < 1.8)] = (186, 140, 178, 255)
    t.ground = Image.fromarray(px)


def lawn(t, where):
    t.fill("grass", 0, 0, W, H, picture_of(where))
    px = np.array(t.ground)
    px[rocks.edge_of(where)] = (84, 156, 128, 255)
    px[shift(where, 0, 1) & ~where] = (178, 140, 176, 255)
    t.ground = Image.fromarray(px)


def lips(t, tops):
    px = np.array(t.ground)
    px[tops & ~shift(tops, 0, -3) & shift(tops, 0, -1)] = (240, 226, 248, 255)
    t.ground = Image.fromarray(px)


def handrails(t):
    for x0, y0, x1, y1 in BRIDGES[:2] + [MOUTH_BRIDGE]:
        for x in (x0 + 3, x1 - 3):
            posts(t, x, y0 + 8, y1 - 2)
    for x in (JETTY[0][0] + 3, JETTY[0][2] - 3):
        posts(t, x, JETTY[0][1] + 44, JETTY[1][1] - 6)


def cave_mouth(t):
    """The way into the cave, between crystals taller than anybody. The rope across it is the map script's."""
    im = drawn(CAVES, 6, 168)
    glow = shining(im)
    t.build(im, MID, CAVE_FOOT, depth=40, inset=4, glow=glow)
    t.take(MID - 96, CAVE_FOOT - im.height, MID + 96, CAVE_FOOT + 26)
    t.door("Holon_Crystal_Cave", MID, CAVE_FOOT - 4, "below", (34, 14))
    t.light(MID, CAVE_FOOT - 60, 3.0, 0.5)
    for n, wide, x, base, change in ((1, 116, 806, 322, None), (1, 104, 1098, 322, turquoise), (1, 82, 716, 304, turquoise), (1, 88, 1196, 302, None)):
        crystal(t, CRYSTALS, n, wide, x, base, change, 1.8)
    for n, wide, x, base, change in ((1, 128, 760, 110, None), (1, 150, 1010, 122, turquoise), (1, 104, 1216, 96, None), (1, 86, 640, 84, turquoise), (2, 34, 900, 78, None), (3, 30, 1122, 70, None)):
        crystal(t, CRYSTALS, n, wide, x, base, change, 1.6)
    for n, wide, x, base, change in ((1, 74, 486, 156, turquoise), (1, 60, 540, 166, None), (1, 74, 1424, 156, None), (1, 60, 1366, 170, turquoise)):
        crystal(t, CRYSTALS, n, wide, x, base, change, 1.4)
    rope = rope_picture()
    rope.save(os.path.join(PROJECT, PICTURES, "Holon_Island_Rope.png"), optimize=True)
    for side in (-1, 1):
        post = Image.new("RGBA", (8, 26))
        d = ImageDraw.Draw(post)
        d.rectangle((1, 2, 6, 25), fill=(172, 116, 84, 255), outline=INK)
        d.rectangle((0, 0, 7, 5), fill=(236, 190, 140, 255), outline=INK)
        t.build(post, MID + side * ROPE_REACH, CAVE_FOOT + 26, depth=7, inset=1)
    t.marker("Rope", MID, CAVE_FOOT + 12)
    t.read("Cave_Rope", "A rope, and a knot the size of a melon. There's a little label on it. \"MY BEST ONE YET. T.\"", MID, CAVE_FOOT + 6, 60)


ROPE_REACH = 40


def rope_picture():
    w = ROPE_REACH * 2
    im = Image.new("RGBA", (w, 30))
    d = ImageDraw.Draw(im)
    line = [(x, 6 + 10 * (1 - (2 * x / (w - 1) - 1) ** 2)) for x in range(w)]
    d.line(line, fill=INK, width=5)
    d.line(line, fill=(228, 188, 124, 255), width=3)
    for x, y in line[::5]:
        d.line((x, y - 1, x + 2, y + 1), fill=(176, 126, 78, 255))
    cx, cy = w // 2, 16
    for box, c in (((cx - 11, cy - 9, cx + 10, cy + 8), INK), ((cx - 10, cy - 8, cx + 9, cy + 7), (228, 188, 124, 255))):
        d.ellipse(box, fill=c)
    for k in range(-6, 8, 4):
        d.arc((cx - 9 + k, cy - 8, cx + 5 + k, cy + 7), 110, 250, fill=(176, 126, 78, 255), width=1)
    d.line((cx - 6, cy + 6, cx - 9, cy + 13), fill=(228, 188, 124, 255), width=2)
    d.line((cx + 4, cy + 6, cx + 8, cy + 12), fill=(228, 188, 124, 255), width=2)
    return im


def lookout(t):
    """The meadow over the lagoon: where dragons would be fed on the left, somebody's quiet corner on the right."""
    x, y = 510, 384
    put(t, "10_rock_pools", 8, 74, x, y, 26, recolour_with(VIOLET_ROCK))
    t.read("Dragon_Bowl", "A bowl, big enough for a dragon. \"DRAGON\", it says on the side. It's spotless. There's never been anything in it.", x, y, 70)
    crystal(t, CRYSTALS, 1, 66, 436, 330, turquoise, 1.4)
    crystal(t, CRYSTALS, 1, 58, 1410, 316, None, 1.4)
    for u in (1330, 1396):
        put(t, LAMPS, 7, 46, u, 372, 12)
    t.read("Lookout", "You can see the whole ring from up here. From this side the lagoon looks like an eye. It looks a bit tired.", 1364, 372, 110)


def recolour_with(change):
    return lambda im: recolour(im, change)


def ground_of_the_cup(t):
    """The last tournament: a circle of crystals, two tables, a board with everybody on it and a podium with nothing on it."""
    x, y = MID, 916
    im = drawn(CRYSTALS, 5, 172)
    rows = round(im.height * 0.93)
    t.ground.alpha_composite(shadow_oval(im.width, 40), (x - im.width // 2 + 3, y + im.height // 2 - 34))
    t.ground.alpha_composite(im, (x - im.width // 2, y - im.height // 2))
    glow = shining(im)
    blue = np.array(glow)
    blue[blue[:, :, 2] < blue[:, :, 0] + 10] = 0
    t.glow_ground.alpha_composite(Image.fromarray(blue), (x - im.width // 2, y - im.height // 2))
    t.take(x - 100, y - 84, x + 100, y + 84)
    board = drawn(FESTIVAL, 13, 62)
    shade_under(t, board, 826, 862)
    t.build(board, 826, 862, depth=14, inset=3)
    t.take(790, 800, 862, 868)
    t.read("Cup_Board", "Everybody who's playing, in chalk. There's no prize. Somebody's underlined \"NO PRIZE\", and somebody else has underlined it harder.", 826, 862, 60)
    podium = drawn(FESTIVAL, 15, 64)
    shade_under(t, podium, 1076, 858)
    t.build(podium, 1076, 858, depth=18, inset=3)
    t.take(1040, 820, 1112, 864)
    t.read("Podium", "A podium. First, second and third. There's a cushion on the top step, for the trophy. There isn't a trophy. It's a very nice cushion.", 1076, 858, 60)
    for n, u in ((4, 836), (7, 1068)):
        put(t, TABLES, n, 52, u, 974, 22)
    corners = [tall_post(t, *at) for at in ((786, 832), (1116, 832), (770, 1000), (1132, 1000), (MID - 40, 812), (MID + 40, 812), (MID - 40, 1044), (MID + 40, 1044))]
    a, b, c, d, e, f, g, h = corners
    lantern_strings(t, [(a, e, 4, 12), (f, b, 4, 12), (c, g, 5, 14), (h, d, 5, 14), (a, c, 4, 4), (b, d, 4, 4), (a, d, 12, 34), (b, c, 12, 34)])
    for u, v, scale in ((x, y, 4.4), (830, 900, 2.6), (1070, 900, 2.6), (x, 1010, 2.6), (x, 826, 2.4)):
        t.light(u, v, scale, 0.6)


def jetty(t):
    x0, y0, x1, y1 = JETTY[1]
    put(t, SEA_THINGS, 8, 34, 582, 1630, 14)
    lamp(t, 726, 1626)
    t.boat(drawn(BOATS, 6, 40), 776, 1668)
    t.boat(drawn(BOATS, 1, 70), 500, 1690, "Moored_2")
    t.marker("Boat_Arrival", 648, 1588)
    t.marker("Ferry", 684, 1632)
    t.read("Lobster_Pots", "Lobster pots. There's a note in the top one. It's from the lobster. It's found somewhere else.", 582, 1628, 40, 20)


def mangroves(t):
    """The wet corner: trees on stilts, and boards between them."""
    green = leaf("teal")
    for n, wide, x, base, kind in ((1, 92, 214, 744, "teal"), (2, 88, 350, 766, "teal"), (2, 80, 196, 950, "violet"), (1, 96, 372, 948, "teal"), (1, 70, 140, 850, "teal"), (2, 74, 282, 962, "teal")):
        im = leaf(kind)(drawn(SWAMP, n, wide))
        t.ground.alpha_composite(Image.new("RGBA", (round(wide * 0.6), 6), (40, 120, 150, 110)), (round(x - wide * 0.3), base - 6))
        t.build(im, x, base, depth=14, inset=round(wide * 0.2))
        t.take(x - wide / 2, base - im.height, x + wide / 2, base + 6)
    for n, wide, x, base in ((6, 38, 380, 890), (9, 30, 204, 800), (7, 34, 354, 790), (10, 22, 250, 910), (6, 34, 150, 900)):
        t.ground.alpha_composite(drawn(SWAMP, n, wide), (x - wide // 2, base - 12))
    for n, wide, x, base in ((3, 32, 424, 796), (5, 32, 432, 890), (4, 28, 396, 928)):
        put(t, SWAMP, n, wide, x, base, 9, green, shadow=False)
    lamp(t, 246, 884)
    t.read("Mangrove", "The trees are standing on their toes. Somebody's knitted one of them a sock.", 240, 770, 40)


def hermit(t):
    x, base = HUT
    im = leaf("violet")(drawn(HUTS, 4, 128))
    px = np.asarray(im).astype(int)
    glow = np.zeros(px.shape, dtype=np.uint8)
    glass = (px[:, :, 3] > 200) & (px[:, :, 0] > 90) & (px[:, :, 0] < 170) & (px[:, :, 1] < 92)
    glass[:round(im.height * 0.62)] = False
    glow[glass] = (255, 206, 120, 255)
    shade_under(t, im, x, base)
    t.build(im, x, base, depth=52, inset=4, glow=Image.fromarray(glow))
    t.take(x - 72, base - im.height, x + 72, base + 10)
    put(t, CARAVAN, 6, 38, x - 82, base + 8, 14)
    put(t, CARAVAN, 5, 56, x + 104, base - 22, 10)
    t.read("Hermit_Hut", "A hermit's hut. There's a doorbell, a visitors' book, and a queue barrier.", x, base, 60)


def xylophone(t):
    """Seven crystals in a row, longest first. They hum in tune, if you ask nicely."""
    x, base = 452, 1386
    for k in range(7):
        tall = 62 - k * 6
        im = drawn(CRYSTALS, 2 if k % 2 else 3, 20, tall)
        if k % 3 == 2:
            im = turquoise(im)
        u = x - 84 + k * 27
        t.ground.alpha_composite(shadow_oval(24, 9), (u - 12, base - 5))
        t.build(im.crop((0, 0, 20, tall - 8)), u, base, depth=12, inset=2, glow=shining(im).crop((0, 0, 20, tall - 8)))
        t.ground.alpha_composite(drawn(ROCKS, 1, 14), (u - 14, base - 7))
        t.ground.alpha_composite(drawn(ROCKS, 1, 11), (u + 3, base - 6))
    t.take(x - 100, base - 66, x + 96, base + 6)
    t.light(x - 40, base - 20, 2.4, 0.5)
    t.light(x + 40, base - 16, 2.0, 0.45)
    t.read("Xylophone", "Seven crystals in a row. The big one goes \"mmm\". The little one goes \"mee\". There's a spoon on a string.", x, base, 190)


def mart(t):
    x, base = STALL
    im = drawn(MARKET, 7, 96)
    im = recolour(im, lambda c: (min(255, c[2] * 0.70), c[1] * 0.62, min(255, c[2] * 0.98)) if c[2] > c[0] + 44 else c)
    shade_under(t, im, x, base)
    t.build(im, x, base, depth=30, inset=2)
    t.take(x - 56, base - im.height, x + 56, base + 10)
    t.light(x, base - 30, 2.0, 0.6)
    t.marker("Stall", x, base - 34)
    crystal(t, CAVE_THINGS, 9, 26, x - 66, base + 2, violet, 1.2)
    crystal(t, CAVE_THINGS, 9, 26, x + 66, base + 2, turquoise, 1.2)


def stone_circle(t):
    """Three old stones round a short one. Nobody knows what it was for; everybody has a theory and a flask."""
    x, y, _, _ = STONE_CIRCLE
    grey = recolour_with(STANDING_STONE)
    for u, base, wide in ((x, y - 40, 40), (x - 66, y + 26, 42), (x + 66, y + 26, 42)):
        put(t, STONES, 14, wide, u, base, 16, grey)
    im = recolour(drawn(ROCKS, 1, 34), STANDING_STONE)
    shade_under(t, im, x, y + 14)
    t.thing(im, x, y + 14, depth=12)
    crystal(t, CRYSTALS, 1, 54, x + 112, y - 34, turquoise, 1.4)
    crystal(t, CRYSTALS, 1, 48, x - 116, y - 24, None, 1.3)
    t.read("Stone_Circle", "Three very old stones round a short one. A plaque says \"WE DON'T KNOW EITHER\".", x, y + 16, 60)



def warm_pool(t):
    x, y, a, b = WARM_POOL
    ring_between(t, ellipse(t, x, y, a + 4, b + 4), 22, ((1, 26), (2, 28), (1, 24)), change=recolour_with(VIOLET_ROCK))
    t.solid(x - a - 6, y - b - 2, 2 * a + 12, 2 * b)
    t.take(x - a - 16, y - b - 16, x + a + 16, y + b + 18)
    crystal(t, CRYSTALS, 1, 44, x + 70, y - 34, turquoise, 1.6)
    t.light(x, y, 2.4, 0.4)
    t.read("Warm_Pool", "The water's warm. The crystals do that. Nobody's asked them how, in case they stop.", x, y + b + 2, 90)


def wreck(t):
    """A ship that came for the last tournament but one, and those who are still waiting for a lift home."""
    x, y, _, _ = CAMP
    im = drawn(REEF, 8, 220)
    shade_under(t, im, 1640, 1080, 30)
    t.build(im, 1640, 1080, depth=60, inset=16)
    t.take(1526, 960, 1756, 1090)
    t.read("Wreck", "A shipwreck. The damage is mostly on the side that somebody parked it with.", 1640, 1080, 120)
    fire = drawn("74_camp_things", 9, 52)
    t.build(fire, x, y + 14, depth=24, inset=4, glow=burning(fire))
    t.take(x - 30, y - 34, x + 30, y + 20)
    t.light(x, y, 3.0, 0.8)
    put(t, CARAVAN, 2, 86, 1662, 896, 34)
    put(t, CARAVAN, 1, 82, 1556, 806, 34)
    put(t, REEF, 9, 34, 1510, 1056, 16)
    t.read("Chest", "A treasure chest. It's full of sand. There's a crab in it, and he'd like you to knock.", 1510, 1056, 40)
    for u, v in ((1500, 930), (1612, 948)):
        t.thing(town_kit.prop("log"), u, v, depth=10)


def bathing(t):
    for n, wide, x, base, depth in ((2, 50, 1096, 1410, 12), (3, 50, 1282, 1476, 12), (5, 28, 1140, 1416, 16), (5, 28, 1322, 1480, 16), (9, 46, 1190, 1520, 16), (10, 54, 1010, 1508, 14)):
        put(t, BEACH, n, wide, x, base, depth)
    for n, x, y in ((12, 1050, 1470), (14, 1240, 1536), (19, 940, 1500), (17, 870, 1530), (13, 1350, 1530), (19, 1480, 1450), (12, 330, 1380), (18, 540, 1500), (14, 1700, 740), (19, 1730, 980)):
        im = drawn(BEACH, n, 13)
        t.ground.alpha_composite(im, (x, y))
    t.read("Sandcastle", "A sandcastle. It's got a moat, a drawbridge and planning permission.", 1190, 1520, 50)


def coral(t):
    """Coral under the lagoon and along the coast, where the water is thin enough to see it."""
    beds = ((1, 40, 684, 830), (5, 38, 718, 1048), (3, 38, 1200, 812), (6, 36, 1228, 1020), (2, 34, 1150, 1090), (4, 34, 660, 990), (1, 34, 1066, 756), (6, 34, 812, 744), (5, 34, 806, 1108), (3, 32, 1090, 1104),
            (2, 34, 1240, 880), (4, 36, 1530, 1370), (1, 38, 420, 1580), (3, 40, 1010, 1610), (6, 36, 1330, 1610), (5, 36, 96, 1060), (1, 34, 1830, 700), (2, 34, 1836, 1130))
    for n, wide, x, base in beds:
        im = drawn(REEF, n, wide)
        px = np.array(im).astype(float)
        deep = np.linspace(0.18, 0.5, im.height)[:, None, None]
        px[:, :, :3] = px[:, :, :3] * (1 - deep) + np.array((92, 218, 218)) * deep
        im = Image.fromarray(px.astype(np.uint8))
        t.ground.alpha_composite(im, (x - wide // 2, base - im.height))
    for x, base, wide in ((1826, 420, 48), (70, 560, 42), (1846, 1330, 46), (60, 1240, 40), (300, 1560, 36)):
        im = recolour(drawn(REEF, 10, wide), VIOLET_ROCK)
        t.ground.alpha_composite(im, (x - wide // 2, base - im.height))
    for (x, y, _, _), change in zip(OUTER, (None, turquoise, None, turquoise)):
        crystal(t, CRYSTALS, 1, 58, x, y + 6, change, 1.6)


def lamps(t):
    for x, y in ((880, 1290), (1040, 1220), (596, 1236), (470, 1040), (468, 720), (596, 634), (780, 606), (1120, 606), (1270, 634), (1330, 866), (1340, 1080), (1456, 1130), (1354, 1330), (1470, 1376),
                 (600, 1376), (584, 1500), (712, 1470), (930, 1390), (1170, 1360), (400, 1290), (1480, 484), (1500, 640), (1500, 850), (1690, 960), (870, 400), (1030, 400), (640, 460), (1240, 460), (880, 500), (1020, 500)):
        if t.free(x - 9, y - 10, x + 9, y + 2) and not t.lagoon[y, x]:
            lamp(t, x, y)


def loose_crystals(t):
    """Crystals growing out of the sand and the grass, in twos and threes."""
    groups = ((230, 1080), (300, 600), (420, 610), (1680, 640), (1660, 1200), (1500, 1470), (1280, 1300), (560, 1300), (300, 1300), (1450, 1040), (640, 760), (1290, 780), (1240, 1180), (650, 1110), (1690, 340),
              (470, 1480), (820, 1500), (1420, 1420), (700, 500), (1190, 500), (590, 340), (1300, 330), (1080, 1340), (1340, 580), (560, 590))
    for i, (x, y) in enumerate(groups):
        for k, (dx, dy, n, wide) in enumerate(((0, 0, 1, 50), (32, 14, 1, 30), (-30, 12, 3, 13))):
            u, v = x + dx, y + dy
            if not t.free(u - wide / 2 - 4, v - 16, u + wide / 2 + 4, v + 4) or t.lagoon[v - 10:v + 10, u - 20:u + 20].any() or not t.where["land"][v, u] or t.faces[v - 20:v + 6, u - 16:u + 16].any():
                continue
            crystal(t, CRYSTALS, n, wide, u, v, (None, turquoise, None)[(i + k) % 3], 1.3 if k == 0 else 0)


def greenery(t):
    kinds = ("teal", "violet", "teal", "rose", "teal", "violet")
    row = 0
    spots = ((210, 620), (260, 540), (330, 500), (250, 660), (480, 660), (440, 1000), (200, 1040), (240, 1160), (220, 1270), (420, 1130), (520, 1180), (470, 1290), (600, 1300), (700, 1190), (700, 1380), (860, 1330), (890, 1180), (1010, 1330), (1030, 1190),
             (1150, 1240), (1240, 1250), (1330, 1260), (1330, 1160), (1290, 990), (1320, 900), (1480, 1000), (1470, 800), (1650, 720), (1560, 620), (1650, 560), (1520, 560), (1400, 540), (1540, 330), (1640, 280), (1700, 500), (1740, 860), (1600, 1180), (1560, 1290), (1520, 1240),
             (1500, 1420), (1390, 1470), (1220, 1360), (960, 1470), (760, 1500), (420, 1460), (620, 660), (700, 620), (860, 640), (1040, 640), (1210, 640), (590, 1010), (590, 830), (1320, 740), (470, 460), (420, 400), (560, 480), (720, 470), (660, 370), (1180, 480), (1260, 360), (1330, 490), (1420, 430))
    for i, (x, y) in enumerate(spots):
        kind, n = kinds[(i * 7 + x // 40) % len(kinds)], (1, 3, 2, 4, 5, 1, 6)[i % 7]
        wide = {5: 84}.get(n, 66)
        if t.free(x - 26, y - 22, x + 26, y + 4) and t.where["land"][y - 6:y + 6, x - 16:x + 16].all() and not t.faces[y - 30:y + 8, x - 20:x + 20].any():
            palm(t, n, kind, x, y, wide)
            row += 1
    bush = [("teal", 7, 48), ("violet", 9, 46), ("teal", 9, 44), ("rose", 8, 40)]
    for _ in range(520):
        x, y = t.rng.randrange(150, W - 150), t.rng.randrange(330, 1440)
        kind, n, wide = bush[t.rng.randrange(4)]
        if t.green(x - 24, y - 20, x + 24, y + 4) and t.free(x - 28, y - 34, x + 28, y + 8) and t.rng.random() < 0.34:
            im = leaf(kind)(drawn(PALMS, n, wide))
            shade_under(t, im, x, y)
            t.thing(im, x, y, depth=14)
    for _ in range(1500):
        x, y = t.rng.randrange(150, W - 150), t.rng.randrange(330, 1440)
        if t.green(x - 2, y - 2, x + 14, y + 14) and t.free(x, y, x + 12, y + 12):
            blossom(t, x, y, ((246, 176, 226), (206, 160, 255), (255, 236, 190))[(x // 60 + y // 50) % 3])
            t.take(x - 6, y - 4, x + 16, y + 14)


def blossom(t, x, y, colour):
    """A small flower with four petals."""
    d = ImageDraw.Draw(t.ground)
    d.line((x + 3, y + 5, x + 3, y + 9), fill=(44, 116, 122, 255))
    for dx, dy in ((0, 2), (4, 2), (2, 0), (2, 4)):
        d.rectangle((x + dx, y + dy, x + dx + 2, y + dy + 1), fill=colour + (255,))
    d.rectangle((x + 2, y + 2, x + 4, y + 3), fill=(255, 224, 110, 255))


def island_walls(t, land):
    ys, xs = np.indices((H, W))
    shut = ~land & ~t.deck | t.faces | t.top
    shut |= t.high & (~shift(t.high, 0, -8) | ~shift(t.high, 10, 0) | ~shift(t.high, -10, 0))
    for x0, y0, x1, y1 in t.open:
        shut[round(y0) - 6:round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)
    for x0, x1 in TERRACE_ENDS:
        t.solid(x0, 128, x1 - x0, 20)
    t.solid(0, H - 8, W, 16)
    t.fishing.append(("Fish_Right", JETTY[1][2] - 8, 1640, 22, 40))


ISLAND_MARKS = {"Meet": (648, 1470), "Welcome": (MID, 1230), "Cup": (MID, 990), "Thessaly": (MID + 58, 372), "Knot": (MID, 420), "Hermit": (330, 1222), "Spoon": (452, 1424), "Camp_Fire": (1560, 950), "Circle_Mark": (1590, 466), "Bowl_Mark": (556, 412),
                "Towels": (1210, 1440), "Pool_Mark": (1392, 776), "Lookout_Mark": (1364, 412), "Alexander": (1290, 414), "Stall_Front": (780, 1330)}
ISLAND_PEOPLE = {"Score": (872, 884), "w1": (1602, 900), "w2": (1660, 930), "t1": (1540, 372), "l1": (1086, 1262), "p1": (1534, 712), "x1": (404, 1418),
                 "o1": (1110, 1440), "o2": (860, 1476), "o3": (560, 1200), "o4": (690, 1300), "o5": (720, 690), "o6": (1486, 878), "o7": (1500, 1120), "o8": (360, 826), "o9": (1530, 482), "o10": (448, 1212),
                 "o11": (1026, 884), "o12": (1200, 1300), "o13": (520, 700), "o14": (620, 424), "o15": (1180, 640), "o16": (616, 1092), "o17": (646, 1120), "o18": (1130, 436),
                 "o20": (1390, 1030), "o21": (860, 1010), "o22": (612, 1636), "o23": (1424, 610), "o24": (780, 440)}


def island_marks(t):
    for name, at in {**ISLAND_MARKS, **ISLAND_PEOPLE}.items():
        t.marker(name, *at)
    t.person("MR.DEBUG", 548, 1450)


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
ROCK_TOP = 0.66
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
        dry = ~self.wet
        px[dry, :3] = np.clip(px[dry, :3] * light[dry], 0, 255)
        self.ground = Image.fromarray(px.astype(np.uint8))
        waiting, self.waiting = self.waiting, None
        for base, im, cx, args, more in waiting:
            super().build(im, cx, base, *args, **more)


def gem(t, colour, shape, wide, x, base, reach=0.0, energy=0.5, change=None):
    n, tint = GEMS[colour][shape], GEMS[colour][3]
    im = drawn(CAVE_THINGS, n, wide)
    if tint:
        im = tint(im)
    shade_under(t, im, x, base)
    t.thing(im, x, base, depth=max(8, round(im.height * 0.34)), glow=shining(im))
    if reach:
        t.light(x, base - 8, reach, energy, colour)


def cave():
    t = CrystalCave("Holon_Crystal_Cave", CW // 16, CH // 16, seed=31)
    t.start()
    t.spawn, t.open = (CMID, 1500), []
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
    px[~inside, :3] = np.round(px[~inside, :3] * ROCK_TOP)
    px[~inside & ~shift(~inside, 0, -3) & shift(~inside, 0, -1)] = (196, 188, 222, 255)
    t.ground = Image.fromarray(px)
    floor = inside & ~face & ~lakes
    trodden = rough(picture_of(t.drawing(("line", curve([(CMID, 1600), (CMID, 1080)]), 54), *[("line", curve(points), 50) for points, _ in PASSAGES[1:10]],
        ("line", curve([(CMID, 1100), (680, 1070), (556, 960), (536, 850), (580, 720), (700, 610), (CMID, 580), (1110, 610), (1228, 720), (1272, 850), (1252, 960), (1130, 1070), (CMID, 1100)]), 50), *[("round", x - 116, y - 66, x + 116, y + 66) for x, y in CLEARINGS])), noise(t, 13, 3), 4, 0.2) & floor
    paint(t, trodden, TRODDEN, rim=(118, 110, 140, 255), light=(224, 216, 232, 255))
    t.wet, t.floor, t.trodden = lakes, floor, trodden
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
    in_the_rock(t, inside)
    small_things(t)
    t.paint_light()
    still_shining(t)
    walls = ~inside | face | lakes & ~t.deck
    t.block(picture_of(walls), 8)
    t.solid(0, CH - 6, CW, 14)
    t.door("Holon_Crystal_Island", CMID, CH - 18, "above", (96, 18))
    for name, at in {**CAVE_MARKS, **CAVE_PEOPLE}.items():
        t.marker(name, *at)
    t.fishing.append(("Fish_Lake", 720, 1062, 60, 40))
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
    tree = leaf("rose")(drawn(PALMS, 1, 62))
    t.build(tree, x - 72, y - 22, depth=10, inset=22)
    t.take(x - 100, y - 90, x - 44, y - 16)
    gem(t, "white", CLUSTER, 44, x + 70, y - 26)
    put(t, LAMPS, 7, 42, x + 74, y + 48, 12)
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
    im = drawn(LAMPS, 3, 20)
    shade_under(t, im, x, base, 4)
    t.build(im, x, base, depth=9, inset=5, glow=burning(im))
    t.take(x - 12, base - 14, x + 12, base + 4)
    t.light(x, base - 6, 1.9, 0.62)


def way_in(t):
    t.light(CMID, 1600, 2.6, 1.3, "sun")
    t.light(CMID, 1420, 4.4, 0.34, "white")
    for x, base in ((834, 1520), (974, 1520), (836, 1300), (972, 1300)):
        cave_lamp(t, x, base)
    put(t, LAMPS, 9, 54, 1062, 1388, 20)
    t.read("Sign_In", "The visitors' book. Under \"reason for visit\" everybody's put \"just looking\". There are four pages of it.", 1062, 1388, 56)
    put(t, "252_mine_props", 5, 26, 1106, 1376, 14)
    for k, x in enumerate((742, 776, 810)):
        gem(t, "white", (CLUSTER, PILLAR, CLUSTER)[k], (40, 24, 34)[k], x - 14, (1362, 1346, 1356)[k], 1.5, 0.3)
    put(t, "252_mine_props", 6, 28, 752, 1430, 14)
    t.read("Helmets", "A barrel for lost property. One glove, one flask, and one very small helmet with \"FLUFFY\" on it.", 752, 1430, 40)
    gem(t, "white", CLUSTER, 48, 1096, 1450, 1.6, 0.4)


def green_hall(t):
    """Moss, mushrooms and a pond: the damp room. Everything in it is comfortable except the chairs."""
    t.light(330, 1200, 5.0, 0.95, "green")
    for shape, wide, x, base in ((CLUSTER, 86, 200, 1124), (PILLAR, 30, 256, 1112), (CLUSTER, 70, 428, 1122), (CLUSTER, 58, 130, 1220), (CLUSTER, 54, 470, 1360), (PILLAR, 28, 156, 1172), (CLUSTER, 48, 356, 1382)):
        gem(t, "green", shape, wide, x, base, 1.9, 0.42)
    for n, wide, x, base in ((2, 34, 118, 1300), (6, 26, 142, 1326), (1, 30, 314, 1330), (5, 24, 340, 1346), (3, 28, 520, 1180), (10, 34, 204, 1368), (9, 24, 236, 1380), (2, 26, 486, 1146)):
        put(t, "259_glow_mushrooms_lit", n, wide, x, base, 10)
        t.light(x, base - 8, 1.0, 0.4, {1: "blue", 5: "blue", 9: "blue", 3: "amber"}.get(n, "green"))
    put(t, TABLES, 5, 54, 380, 1226, 22)
    t.read("Pond", "A pond. The frog in it hums a third above the crystals. It's a duet, and they've been rehearsing.", 226, 1324, 80)


def blue_hall(t):
    """The waterfall."""
    t.light(350, 560, 5.0, 0.8, "blue")
    t.light(300, 490, 3.0, 0.5, "water")
    for shape, wide, x, base in ((CLUSTER, 92, 432, 442), (CLUSTER, 78, 172, 450), (PILLAR, 34, 494, 474), (CLUSTER, 60, 540, 520), (CLUSTER, 56, 138, 620), (PILLAR, 30, 118, 572), (CLUSTER, 60, 470, 710), (CLUSTER, 44, 214, 716)):
        gem(t, "blue", shape, wide, x, base, 1.9, 0.42)
    put(t, TABLES, 4, 54, 420, 598, 22)
    t.read("Waterfall", "Somebody's put a rubber duck in the waterfall. It goes round. It seems to be having a better day than most people.", 300, 554, 120)


def champions_hall(t):
    """Where the best deck in the game sits in a very comfortable chair."""
    t.light(CMID, 250, 5.6, 0.86, "violet")
    im = recolour(drawn(CRYSTALS, 5, 176), lambda c: (min(255, c[0] * 0.62 + c[2] * 0.25), c[1] * 0.56, min(255, c[0] * 0.78 + 8)) if c[0] > c[2] else (min(255, c[0] * 0.7 + c[2] * 0.3), c[1] * 0.78, min(255, c[2] * 1.02)))
    t.arena = im
    t.take(CMID - 96, 210, CMID + 96, 370)
    for shape, wide, x, base in ((CLUSTER, 120, 800, 182), (CLUSTER, 120, 1008, 182), (PILLAR, 40, 724, 218), (PILLAR, 40, 1084, 218), (CLUSTER, 74, 670, 262), (CLUSTER, 74, 1138, 262), (CLUSTER, 54, 740, 386), (CLUSTER, 54, 1068, 386)):
        gem(t, "violet", shape, wide, x, base, 2.0, 0.44)
    chair = armchair()
    shade_under(t, chair, CMID, 190)
    t.build(chair, CMID, 190, depth=18, inset=3)
    t.take(CMID - 26, 150, CMID + 26, 194)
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
    put(t, TABLES, 7, 54, 1400, 600, 22)
    t.read("Echo", "If you say \"hello\", it says \"hello\". If you say \"good game\", it says \"was it?\"", 1460, 450, 60)
    t.read("Spring", "A warm spring. There's a towel over the best rock. There's been a towel over the best rock since six o'clock.", 1600, 668, 70)


def amber_hall(t):
    """Everybody's camp: tents, a kettle and socks."""
    t.light(1476, 1200, 5.0, 1.25, "amber")
    for shape, wide, x, base in ((CLUSTER, 88, 1376, 1122), (PILLAR, 30, 1562, 1112), (CLUSTER, 74, 1616, 1124), (CLUSTER, 58, 1682, 1230), (CLUSTER, 50, 1340, 1368), (PILLAR, 28, 1656, 1176), (CLUSTER, 46, 1450, 1388)):
        gem(t, "amber", shape, wide, x, base, 1.9, 0.42)
    put(t, CARAVAN, 1, 84, 1612, 1330, 32)
    put(t, CARAVAN, 2, 78, 1330, 1206, 30)
    put(t, "74_camp_things", 9, 50, 1488, 1270, 22, glow=burning(drawn("74_camp_things", 9, 50)))
    t.light(1488, 1264, 2.2, 0.8)
    for x, base in ((1428, 1290), (1546, 1296)):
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


def in_the_rock(t, inside):
    """Crystals nobody can get to, shining up on the dark rock between the halls."""
    kinds = list(GEMS)
    far = isl.away(inside, 80)
    for _ in range(900):
        x, y = t.rng.randrange(30, CW - 30), t.rng.randrange(50, CH - 20)
        if far[y, x] > 44 and t.free(x - 44, y - 50, x + 44, y + 12):
            near = min((k for k in HALLS if k != "lake"), key=lambda k: math.hypot(HALLS[k][0] - x, HALLS[k][1] - y))
            colour = near if near in kinds else "white"
            wide = t.rng.choice((26, 34, 46, 58))
            gem(t, colour, CLUSTER, wide, x, y, wide / 38, 0.36)
            t.take(x - 70, y - 60, x + 70, y + 40)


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
            im = recolour(drawn(ROCKS, 1 + done % 2, 20), DARK_ROCK)
            t.ground.alpha_composite(im, (x - 10, y - im.height))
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
    for n, wide, x, y in ((31, 60, 176, 1246), (32, 44, 446, 1282), (31, 50, 300, 1178), (31, 46, 500, 1236), (32, 34, 390, 1320), (31, 44, 180, 1346)):
        if t.floor[y:y + 24, x - wide // 2:x + wide // 2].all():
            t.ground.alpha_composite(drawn(CAVE_THINGS, n, wide), (x - wide // 2, y))
    for n, wide, x, y in ((33, 60, 286, 1034), (34, 46, 440, 1040), (33, 50, 200, 1050), (34, 38, 342, 1022)):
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
CAVE_PEOPLE = {"k1": (1532, 1262), "e1": (1500, 500), "t1": (560, 780), "r1": (1034, 396),
               "o1": (800, 1400), "o2": (420, 1330), "o3": (330, 1296), "o4": (1440, 1216), "o5": (1392, 1246), "o6": (250, 590), "o7": (430, 520), "o8": (1500, 640), "o9": (1360, 540), "o10": (744, 1112),
               "o11": (1130, 1080), "o12": (860, 880), "o13": (1040, 1440), "o14": (230, 1190), "o15": (1560, 710), "o16": (770, 330), "o17": (300, 900), "o18": (1510, 900),
               "o20": (634, 362), "o21": (1178, 362), "o22": (700, 640), "o23": (780, 236), "o24": (1110, 640)}

MAPS = {"Holon_Crystal_Island": island, "Holon_Crystal_Cave": cave}
