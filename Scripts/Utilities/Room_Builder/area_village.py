"""Holon and its lake. The village is a neat little town in slightly the wrong colours: rose grass, turquoise trees, and
an eight-cornered canal round the transmitter tower that hums over all of it. The lake is the next map: silent, silver and misty, with
straight jetties that meet on a small island in the middle.
"""
import math

import numpy as np
from PIL import ImageDraw, ImageFilter

import rocks
import town_kit
from city_kit import PAVING, City, curve, drawn, picture_of, shift
from map_ex_hub import INK, paint
from map_goldridge import cards_sign, fall, night_glow
from room_kit import Image, flip
from rooms_holon import card_shop, guest_house, lab
from town_kit import flower, leaves, ramp, recolour

VILLAGE, HOUSES, MORE, WATER, FARM = "25_holon_village", "86_holon_houses", "86b_holon_houses", "87_holon_water", "88_holon_farm"
LAB, LAMPS, SPACE, FENCES, DECOR = "78_lab", "200_lamps", "77_space_base", "94_fences", "281_ex_decor"
NIGHT_VILLAGE, NIGHT_HOUSES = "108_night_holon_village", "120_night_holon_houses"

ROSE = ramp((0, (120, 84, 100)), (120, (184, 146, 160)), (165, (206, 170, 181)), (200, (216, 182, 192)), (225, (226, 197, 204)), (255, (240, 218, 222)))
AQUA = ramp((0, (16, 44, 62)), (55, (30, 82, 100)), (95, (48, 118, 130)), (135, (82, 158, 160)), (175, (132, 196, 188)), (215, (186, 226, 214)), (255, (226, 246, 238)))
CANAL_BLUE = ramp((0, (60, 124, 176)), (110, (74, 146, 194)), (150, (104, 174, 212)), (190, (152, 208, 230)), (255, (222, 242, 248)))
CREAM, CREAM_SHADE, CREAM_LIGHT = (244, 230, 202, 255), (214, 192, 160, 255), (255, 248, 230, 255)
KERB, STONE_INK = (150, 122, 124, 255), (112, 84, 96, 255)
CLAY = (206, 108, 84, 255)
STREET = recolour(PAVING, ramp((0, (120, 100, 100)), (120, (196, 178, 162)), (170, (224, 208, 188)), (210, (236, 222, 202)), (255, (246, 236, 220))))
SHADE = (60, 32, 74, 74)


class Tinted(City):
    """A town whose grass, water and trees have colours of their own. They stay on the fixed tiles, so they still move."""
    tints = {}

    def __init__(self, *args, **more):
        super().__init__(*args, **more)
        first, places = town_kit.first_tiles()
        self.bank = first.copy()
        for name, change in self.tints.items():
            x, y, w, h = (v * 16 for v in places[name])
            box = (x, y, x + w, y + h)
            im = first.crop(box)
            self.bank.paste(recolour(im, change) if name in town_kit.WATERS or name in town_kit.GRASSES else leaves(im, change), box)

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


class Village(Tinted):
    tints = {"grass": ROSE, "pond": CANAL_BLUE, "oak": AQUA}


# -- pieces both maps use ----------------------------------------------------------------------------------
def shadow(t, wide, cx, base):
    t.ground.alpha_composite(Image.new("RGBA", (max(4, round(wide) - 4), 7), SHADE), (round(cx - wide / 2) + 4, base - 4))


def lit(t, sheet, n, wide, cx, base, night="", target=None, change=None, depth=None, size=(20, 12), colours=36):
    """A drawn building that glows at night the way its night picture does; one without a night picture gets its dark panes lit."""
    im = drawn(sheet, n, wide, colours=colours)
    glow = night_glow(sheet, night, n, im.size) if night else panes(im)
    if change:
        im = change(im)
    shadow(t, wide, cx, base)
    t.build(im, cx, base, depth=depth or round(im.height * 0.6), inset=3, glow=glow)
    t.take(cx - wide / 2 - 4, base - im.height, cx + wide / 2 + 4, base + 8)
    if target:
        t.door(target, cx, base - 6, "below", size)
    return im


def panes(im):
    """The little dark windows of Holon's houses, as they look with somebody at home."""
    px = np.asarray(im).astype(int)
    dark = (px[:, :, 3] > 200) & (px[:, :, :3].max(axis=2) < 84)
    inner = dark & shift(px[:, :, 3] > 200, 6, 0) & shift(px[:, :, 3] > 200, -6, 0) & shift(px[:, :, 3] > 200, 0, -8)
    inner[:round(im.height * 0.42)] = inner[round(im.height * 0.86):] = False
    pane = inner & (shift(inner, 1, 0) | shift(inner, -1, 0)) & (shift(inner, 0, 1) & shift(inner, 0, -1))
    out = np.zeros(px.shape, dtype=np.uint8)
    out[pane] = (255, 224, 140, 255)
    return Image.fromarray(out)


def prop(t, sheet, n, wide, x, base, depth=None, change=None):
    im = drawn(sheet, n, wide)
    im = change(im) if change else im
    t.thing(im, x, base, depth=depth or max(8, round(im.height * 0.42)))


def glass(im, colour=(255, 236, 168, 255)):
    """The warm panes of a drawn lamp."""
    px = np.asarray(im).astype(int)
    out = np.zeros(px.shape, dtype=np.uint8)
    out[(px[:, :, 3] > 200) & (px[:, :, 0] > 220) & (px[:, :, 1] > 180) & (px[:, :, 0] > px[:, :, 2] + 18)] = colour
    return Image.fromarray(out)


def belt(t, kinds, where, across=46, down=30, crown=(26, 56), start=(6, 30)):
    """A wood: rows of trees that lean into each other, wherever `where` says and no crown would hang over something."""
    for row, y in enumerate(range(start[1], t.h + 60, down)):
        for x in range(start[0] + (across // 2 if row % 2 else 0), t.w + 20, across):
            u, v = x + t.rng.randint(-3, 3), y + t.rng.randint(-3, 3)
            if where[min(t.h - 1, v), min(t.w - 1, max(0, u))] and t.free(u - crown[0], v - crown[1], u + crown[0], v + 8):
                t.tree(kinds[(row * 3 + x // across) % len(kinds)], u, v)


def run_on(t, way):
    """A street that leaves the map has no kerb across its end."""
    px = np.array(t.ground)
    for edge, inside in (((slice(0, 3)), slice(32, 35)), (slice(t.h - 3, t.h), slice(t.h - 35, t.h - 32))):
        part = way[edge]
        px[edge][part] = px[inside][part]
    t.ground = Image.fromarray(px)


def keep_clear(t, spots):
    """No tree in front of anybody."""
    for x, y in spots:
        t.take(x - 16, y - 20, x + 16, y + 70)


def marks(t, *places):
    for group in places:
        for name, at in group.items():
            t.marker(name, *at)


# -- the village --------------------------------------------------------------------------------------------
W, H = 1392, 1264
CX, CY = 696, 588                       # the tower, and the middle of the canal
RING, CUT, CANAL = (472, 376, 920, 800), 48, 40       # the canal's outer bank, its cut corners, how wide the water is
ISLE = (RING[0] + CANAL, RING[1] + CANAL, RING[2] - CANAL, RING[3] - CANAL)
ISLE_CUT = CUT - round(CANAL * 0.586)
CUT_IN, CUT_OUT = (826, 230, 862, RING[1] + 20), (832, RING[3] - 20, 868, H)     # the water's way in and out
FOREST_X, LAKE_X = 204, 1042            # where the two roads leave the map
TOWER_AT, LAB_AT, OBSERVATORY = (CX, 604), (CX, 284), (1120, 158)
GUEST, SHOP = (600, 974), (778, 974)
CIRCLE = (1042, 1008, 100, 72)          # the battle circle
HILL, CLIFF, STEPS = (806, -80, W + 80, 200), 44, 1120
AVENUE, WEST_LANE, EAST_STREET, ORCHARD_LANE, SOUTH_STREET = (176, 312, 1196, 370), (40, 560, 412, 612), (980, 560, 1340, 612), (980, 806, 1340, 862), (40, 1010, 906, 1062)
SQUARE = (906, 892, 1180, 1128)
STREETS = (AVENUE, WEST_LANE, EAST_STREET, ORCHARD_LANE, SOUTH_STREET, SQUARE, (412, 312, 980, 862), (FOREST_X - 28, -4, FOREST_X + 28, 340), (190, 600, 242, 1020), (1288, 580, 1340, 850),
           (CX - 28, 850, CX + 28, 1020), (LAKE_X - 28, 850, LAKE_X + 28, 900), (LAKE_X - 28, 1120, LAKE_X + 28, H), (STEPS - 28, 236, STEPS + 28, 330), (594, 286, 798, 330))
BRIDGES = ((RING[0] - 6, CY - 28, ISLE[0] + 6, CY + 28), (ISLE[2] - 6, CY - 28, RING[2] + 6, CY + 28), (CX - 28, ISLE[3] - 6, CX + 28, RING[3] + 6),
           (CUT_IN[0] - 6, 314, CUT_IN[2] + 6, 368), (CUT_OUT[0] - 6, 808, CUT_OUT[2] + 6, 862), (CUT_OUT[0] - 6, 1012, CUT_OUT[2] + 6, 1062))
DEBUG_AT = (1364, 1130)


def eight(box, cut):
    x0, y0, x1, y1 = box
    return ("shape", [(x0 + cut, y0), (x1 - cut, y0), (x1, y0 + cut), (x1, y1 - cut), (x1 - cut, y1), (x0 + cut, y1), (x0, y1 - cut), (x0, y0 + cut)])


def village():
    t = Village("Holon_Village", W // 16, H // 16, seed=11)
    t.start()
    t.spawn, t.open = (FOREST_X, 70), []
    t.fill("grass", 0, 0, W, H)
    high = t.drawing(("box", HILL[0], 0, W, HILL[3] - 18), ("box", HILL[0] + 18, 0, W, HILL[3] - 1), ("round", HILL[0], HILL[3] - 37, HILL[0] + 36, HILL[3] - 1))
    face = lilac_rock(t, high)
    t.open.append(steps(t, STEPS, HILL[3] + CLIFF + 4))
    isle = t.drawing(eight(ISLE, ISLE_CUT))
    water = (t.drawing(eight(RING, CUT)) & ~isle | t.drawing(*[("box", x0, y0, x1 - 1, y1) for x0, y0, x1, y1 in (CUT_IN, CUT_OUT)])) & ~isle & ~high & ~face
    way = t.drawing(*[("box", x0, y0, x1 - 1, y1 - 1) for x0, y0, x1, y1 in STREETS]) & ~water & ~face
    way |= t.drawing(("box", OBSERVATORY[0] - 74, OBSERVATORY[1] - 14, OBSERVATORY[0] + 73, HILL[3] - 8))
    paint(t, way, STREET, rim=KERB, light=CREAM_LIGHT)
    run_on(t, way)
    t.water, t.high, t.face, t.way = water, high, face, way
    canal(t)
    t.grass = ~way & ~water & ~face
    t.phone = {"way": way, "water": water, "high": high, "face": face}
    t.busy |= way | water | face
    for box in BRIDGES:
        bridge(t, *box, box in (BRIDGES[2],))
    fall(t, (CUT_IN[0] + CUT_IN[2]) // 2, HILL[3] - 14, HILL[3] + CLIFF + 2, CUT_IN[2] - CUT_IN[0])
    island(t)
    north(t)
    observatory(t)
    farm(t)
    east(t)
    south(t)
    square(t)
    instruments(t)
    ends(t)
    for x, y in LAMP_SPOTS:
        lamp(t, x, y)
    for x, y in BENCHES:
        t.thing(drawn(LAMPS, 9, 28), x, y, depth=10)
    keep_clear(t, [DEBUG_AT, *VILLAGE_PEOPLE.values()])
    woods(t)
    walls(t)
    marks(t, VILLAGE_MARKS, VILLAGE_PEOPLE)
    t.person("MR.DEBUG", *DEBUG_AT)
    return t


def lilac_rock(t, high):
    """The high ground: the natural cliffs in violet, with grass right up to the edge."""
    before = np.array(t.ground)
    face = rocks.raise_rock(t, high, CLIFF)
    px = np.array(t.ground)
    rim = rocks.edge_of(high, 4)
    px[high & ~rim] = before[high & ~rim]
    tone = np.array(recolour(Image.fromarray(px), lambda c: (c[0] * 0.80 + 18, c[1] * 0.76 + 14, min(255, c[2] * 0.96 + 46))))
    px[face | rim] = tone[face | rim]
    off = high & (np.indices(high.shape)[1] > t.w - 8) | high & (np.indices(high.shape)[0] < 8)
    px[off] = before[off]
    t.ground = Image.fromarray(px)
    return face


def steps(t, cx, foot, wide=84):
    before = t.ground.copy()
    box = rocks.steps_up(t, cx, foot, wide)
    new = (np.asarray(before) != np.asarray(t.ground)).any(axis=2)
    px, tone = np.array(t.ground), np.array(recolour(t.ground.copy(), lambda c: (c[0] * 0.86 + 20, c[1] * 0.80 + 16, min(255, c[2] * 0.98 + 40))))
    px[new] = tone[new]
    t.ground = Image.fromarray(px)
    t.take(cx - wide / 2 - 4, foot - CLIFF - 40, cx + wide / 2 + 4, foot + 40)
    return box[0], box[1] - 24, box[2], box[3] + 8


def canal(t):
    """Let into the ground between cream walls: a flat coping all round, and the wall itself where you look at it."""
    water, deep, lip = t.water, 11, 5
    t.fill("pond", 0, 0, t.w, t.h, picture_of(water))
    px = np.array(t.ground)
    under_fall = t.drawing(("box", CUT_IN[0], CUT_IN[1], CUT_IN[2], CUT_IN[1] + 60))
    wall = water & ~shift(water, 0, deep) & ~under_fall
    xs = np.indices(water.shape)[1]
    px[wall] = (226, 206, 176, 255)
    px[wall & (xs % 16 == 0)] = (200, 176, 146, 255)
    px[wall & shift(~water, 0, 6) & ~shift(~water, 0, 5)] = (200, 176, 146, 255)
    px[wall & shift(~water, 0, 1)] = CREAM_SHADE
    px[wall & ~shift(wall, 0, -1)] = STONE_INK
    px[water & shift(wall, 0, 2) & ~wall] = (186, 224, 240, 255)
    coping = np.zeros_like(water)
    for k in range(1, lip + 1):
        coping |= shift(water, k, 0) | shift(water, -k, 0) | shift(water, 0, k) | shift(water, 0, -k)
    coping &= ~water & ~t.face & ~shift(t.face, 0, 2) & ~t.high
    px[coping] = CREAM_LIGHT
    px[coping & (shift(water, 1, 0) | shift(water, -1, 0) | shift(water, 0, 1) | shift(water, 0, -1))] = STONE_INK
    px[rocks.edge_of(coping | water) & coping] = KERB
    t.ground = Image.fromarray(px)


def bridge(t, x0, y0, x1, y1, down):
    """The street carried over the water between two low walls."""
    w, h = x1 - x0, y1 - y0
    deck = Image.new("RGBA", (w, h))
    deck.paste(t.pattern(STREET, w + 16, h + 16).crop((x0 % 16, y0 % 16, x0 % 16 + w, y0 % 16 + h)), (0, 0))
    d = ImageDraw.Draw(deck)
    for a in ((0, 0, 6, h - 1), (w - 7, 0, w - 1, h - 1)) if down else ((0, 0, w - 1, 6), (0, h - 7, w - 1, h - 1)):
        d.rectangle(a, fill=CREAM_LIGHT, outline=STONE_INK)
        x, y, u, v = a
        d.line((x + 3, y + 2, x + 3, v - 2) if down else (x + 2, y + 3, u - 2, y + 3), fill=CREAM_SHADE)
    t.ground.paste(deck, (x0, y0))
    if not down:
        d = ImageDraw.Draw(t.ground)
        d.rectangle((x0 + 5, y1, x1 - 6, y1 + 6), fill=(226, 206, 176, 255), outline=STONE_INK)
        d.pieslice((x0 + w // 2 - 13, y1 + 1, x0 + w // 2 + 13, y1 + 17), 180, 360, fill=(46, 84, 128, 255))
    for x in (x0 + 4, x1 - 4):
        for y in (y0 + 6, y1 + 3):
            ball_post(t, x, y)
    t.open.append((x0 + 9, y0 - 12, x1 - 9, y1 + 12) if down else (x0 - 12, y0 + 9, x1 + 12, y1 - 9))


def ball_post(t, x, base):
    im = Image.new("RGBA", (9, 17))
    d = ImageDraw.Draw(im)
    d.rectangle((1, 7, 7, 16), fill=CREAM, outline=STONE_INK)
    d.line((2, 9, 2, 15), fill=CREAM_LIGHT)
    d.ellipse((0, 0, 8, 8), fill=CREAM_LIGHT, outline=STONE_INK)
    d.line((5, 6, 6, 5), fill=CREAM_SHADE)
    t.build(im, x, base, depth=6, inset=1)


def hedge(t, x0, y0, x1, y1):
    """Clipped, and as turquoise as the trees. Nobody walks through it."""
    t.hedge(x0, y0, x1, y1)
    t.ground.paste(leaves(t.ground.crop((x0, y0, x1, y1)), AQUA), (x0, y0))
    t.solid(x0, y0 - 2, x1 - x0, y1 - y0 - 4)
    t.take(x0, y0, x1, y1)


def blooms(t, kinds, x0, y0, x1, y1):
    """A bed of flowers, one row one colour."""
    for row, y in enumerate(range(y0, y1 - 15, 16)):
        im = leaves(flower(kinds[row % len(kinds)]), AQUA)
        for x in range(x0, x1 - 15, 16):
            t.ground.alpha_composite(im, (x, y))
    t.take(x0, y0, x1, y1)


def garden(t, cx, wide, base, front, kind, path=20):
    """From a house down to its street: flowers under the windows, a clipped hedge along the front, and the way to the door."""
    x0, x1 = cx - wide // 2, cx + wide // 2
    door = np.zeros((t.h, t.w), dtype=bool)
    door[base - 3:front + 3, cx - path // 2:cx + path // 2] = True
    paint(t, door, STREET, rim=KERB, light=CREAM_LIGHT)
    street = np.array(t.ground)
    street[front:front + 3, cx - path // 2 + 1:cx + path // 2 - 1] = CREAM_LIGHT
    t.ground = Image.fromarray(street)
    for a, b in ((x0, cx - path // 2 - 2), (cx + path // 2 + 2, x1)):
        blooms(t, (kind,), a + (b - a) % 16 // 2, base + 1, b, base + 17)
        hedge(t, a, front - 14, b, front - 1)
    t.take(x0, base, x1, front)


def fence(t, x0, x1, base):
    """Cream rails and posts from left to right."""
    piece, step = drawn(FENCES, 1, 44), 37
    bays = round((x1 - x0 - 7) / step)
    row = Image.new("RGBA", (bays * step + 7, piece.height))
    for k in range(bays):
        row.alpha_composite(piece, (k * step, 0))
    t.build(row, (x0 + x1) / 2, base, depth=8, inset=0)
    t.take(x0, base - 14, x1, base + 2)


def fence_down(t, x, y0, y1):
    piece = drawn(FENCES, 2, 8)
    for base in range(y0 + piece.height, y1 + 1, 18):
        t.ground.alpha_composite(piece, (x - 4, base - piece.height))
    t.solid(x - 3, y0 + 8, 6, y1 - y0 - 10)
    t.take(x - 5, y0, x + 5, y1)


def island(t):
    """The transmitter on its stone, a dome on either hand, and nothing behind it but flowers."""
    x, base = TOWER_AT
    im = thinner(drawn(VILLAGE, 1, 114, colours=44))
    glow = night_glow(VILLAGE, NIGHT_VILLAGE, 1, im.size)
    px, arc = np.asarray(im).astype(int), np.array(glow)
    top = round(im.height * 0.24)
    hot = (px[:, :, 3] > 200) & (px[:, :, 0] > 230) & (px[:, :, 1] > 170) & (px[:, :, 2] < 170)
    hot[top:] = False
    arc[hot] = (255, 240, 150, 255)
    lawn(t, x - 86, ISLE[1] + 14, x + 86, base - 44)
    hedge(t, x - 80, ISLE[1] + 20, x + 80, ISLE[1] + 34)
    for side in (-1, 1):
        a = x + side * 68 - 12
        hedge(t, a, ISLE[1] + 34, a + 24, base - 50)
    shadow(t, 112, x, base)
    t.build(im, x, base, depth=52, inset=4, glow=Image.fromarray(arc))
    t.take(x - 60, base - im.height, x + 60, base + 8)
    t.light(x, base - im.height + 18, 3.2, 0.9)
    t.light(x, base - 24, 2.4, 0.5)
    t.read("Tower", "The transmitter tower. It hums. If you hum back, it goes up a bit.", x, base, 50)
    for side, name, text in ((-1, "Dome_Left", "A little dome. There's a dial on the door. It goes from 1 to \"OH DEAR\"."),
                             (1, "Dome_Front", "A little dome. Nobody knows what's in it. There's a sign-up sheet to find out. It's full.")):
        cx, foot = x + side * 130, 506
        lit(t, VILLAGE, 2, 58, cx, foot, NIGHT_VILLAGE)
        t.read(name, text, cx, foot, 40)
        a = cx - 42
        lawn(t, a, 692, a + 84, 736)
        hedge(t, a + 6, 716, a + 78, 730)
        blooms(t, (4 if side < 0 else 2,), a + 10, 698, a + 74, 714)


def thinner(im):
    """Without the outermost ring of its outline."""
    px = np.array(im)
    solid = px[:, :, 3] > 200
    px[~(solid & shift(solid, 1, 0) & shift(solid, -1, 0) & shift(solid, 0, 1))] = 0
    return Image.fromarray(px)


def lawn(t, x0, y0, x1, y1):
    """Grass with a stone edge, let into the paving."""
    t.lawn(x0, y0, x1, y1, 5, edge=(KERB, CREAM_LIGHT, CREAM_SHADE))


def north(t):
    x, base = LAB_AT
    lit(t, VILLAGE, 3, 202, x, base, NIGHT_VILLAGE, "Holon_Lab", colours=44)
    for side in (-1, 1):
        prop(t, DECOR, 4, 34, x + side * 44, base + 16, 10, odd_flowers)
    for i, (cx, n) in enumerate(((298, 1), (394, 5), (490, 1))):
        lit(t, MORE, n, 78, cx, 276)
        garden(t, cx, 84, 276, 312, (4, 2, 4)[i])
        t.light(cx, 262, 1.5, 0.45)


    x0, x1 = CUT_IN[2] + 24, STEPS - 60
    lawn(t, x0 - 6, 268, x1 + 6, 306)
    blooms(t, (2, 4), x0, 270, x1, 303)


def odd_flowers(im):
    return recolour(im, lambda c: AQUA(c) if c[1] > c[0] and c[1] > c[2] else c)


def clay_dome(im):
    """The observatory in Holon's colours: a clay roof, cream walls, the red stripe in gold."""
    px = np.array(im)
    roof = round(im.height * 0.44)
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = (int(v) for v in px[y, x])
            if a < 200:
                continue
            if r > g + 70:
                px[y, x, :3] = (min(255, r + 10), min(255, g + 110), min(255, b + 20))
            elif min(r, g, b) > 120 and max(r, g, b) - min(r, g, b) < 34:
                k = (r + g + b) / 765
                px[y, x, :3] = (min(255, 250 * k), min(255, 132 * k), min(255, 98 * k)) if y < roof and not im.width * 0.44 < x < im.width * 0.76 else (min(255, 262 * k), min(255, 247 * k), min(255, 216 * k))
    return Image.fromarray(px)


def observatory(t):
    x, base = OBSERVATORY
    im = drawn(LAB, 5, 92, colours=40)
    px = np.asarray(im).astype(int)
    slit = (px[:, :, 3] > 200) & (px[:, :, :3].max(axis=2) < 70)
    slit[round(im.height * 0.5):] = False
    slit[:, :round(im.width * 0.3)] = slit[:, round(im.width * 0.82):] = False
    slit &= shift(slit, 1, 0) & shift(slit, -1, 0) & shift(slit, 0, 1) & shift(slit, 0, -1)
    glow = np.zeros(px.shape, dtype=np.uint8)
    glow[slit] = (255, 226, 142, 255)
    glow[(px[:, :, 2] > px[:, :, 0] + 60) & (px[:, :, 3] > 200)] = (250, 208, 108, 255)
    shadow(t, 92, x, base)
    t.build(clay_dome(im), x, base, depth=54, inset=3, glow=Image.fromarray(glow))
    t.take(x - 76, base - im.height, x + 76, HILL[3])
    t.light(x, base - 20, 2.2, 0.6)
    t.read("Observatory", "The observatory. The telescope's pointing at the lake. You can see somebody measuring it.", x, base, 50)


def odd_fruit(im, x0=0.0, y0=0.0):
    """The orchard's trees: turquoise leaves and blue apples. Only right of x0 and below y0 (shares of the picture)."""
    def change(c):
        if c[1] > c[0] * 1.02 and c[1] > c[2]:
            return AQUA(c)
        if c[0] > 170 and c[0] > c[1] * 1.25 and c[1] < 190:
            return (c[2] * 0.7 + 30, c[1] * 0.8 + 20, min(255, c[0] * 1.02))
        return c
    at = (round(im.width * x0), round(im.height * y0), im.width, im.height)
    im.paste(recolour(im.crop(at), change), at)
    return im


def farm(t):
    lit(t, FARM, 1, 96, 92, 526)
    garden_path(t, 92, 526, 560, 30)
    t.read("Barn", "A barn. There's a Miltank in there who's been Water type since Tuesday. She does the washing-up.", 92, 526, 50)
    lit(t, MORE, 3, 84, 222, 526)
    garden(t, 210, 104, 526, 560, 4)
    t.light(222, 512, 1.5, 0.45)
    t.read("Twin_House", "Two doors, two bells, one house. They've fallen out over whose bell it is.", 210, 526, 30)
    lit(t, MORE, 9, 50, 312, 526)
    garden(t, 312, 60, 526, 560, 2)
    t.read("Round_House", "A house with stairs round the outside. They live upstairs. They've never found the inside.", 312, 526, 30)
    prop(t, FARM, 2, 34, 370, 544, 18)
    t.read("Well", "A well. The water's Grass type today. You can hear it rustling.", 370, 544, 36)
    for x, y in ((70, 700), (124, 724), (76, 790), (132, 830), (300, 704), (356, 730), (296, 800), (352, 836)):
        t.tree("oak", x, y)


def garden_path(t, cx, base, front, path):
    door = np.zeros((t.h, t.w), dtype=bool)
    door[base - 3:front + 3, cx - path // 2:cx + path // 2] = True
    paint(t, door, STREET, rim=KERB, light=CREAM_LIGHT)
    px = np.array(t.ground)
    px[front:front + 3, cx - path // 2 + 1:cx + path // 2 - 1] = CREAM_LIGHT
    t.ground = Image.fromarray(px)
    t.take(cx - path // 2, base, cx + path // 2, front)


def east(t):
    """Four houses that match, and across the way the two that can't stop growing apples."""
    for i, (cx, n) in enumerate(((1034, 2), (1124, 1), (1214, 2), (1304, 1))):
        lit(t, MORE, n, 76, cx, 526)
        garden(t, cx, 82, 526, 560, (2, 4, 2, 4)[i])
        t.light(cx, 512, 1.5, 0.45)
    lit(t, HOUSES, 5, 118, 1206, 770, NIGHT_HOUSES, change=lambda im: odd_fruit(im, 0, 0.55))
    garden_path(t, 1206, 770, 806, 24)
    t.light(1206, 752, 1.8, 0.5)
    t.read("Apple_House", "Blue apples. They taste of red apples. It's been a very difficult year for the label people.", 1206, 772, 60)
    for k in range(6):
        prop(t, FARM, 5 + k % 2, 40, 1022 + k % 3 * 44, 700 + k // 3 * 52, 10, odd_fruit)
    fence(t, 996, 1136, 648)
    fence(t, 996, 1136, 780)
    for x in (998, 1134):
        fence_down(t, x, 640, 776)


def south(t):
    lit(t, HOUSES, 2, 106, *GUEST, NIGHT_HOUSES, "Holon_Guest_House")
    lit(t, HOUSES, 6, 100, *SHOP, NIGHT_HOUSES, "Holon_Card_Shop")
    for (cx, base), wide in ((GUEST, 104), (SHOP, 92)):
        garden(t, cx, wide, base, 1010, 2, 26)
        t.light(cx, base - 14, 1.8, 0.55)
    board = cards_board()
    t.thing(board, SHOP[0] - 46, 1094, depth=8)
    lit(t, HOUSES, 4, 98, 306, 974, NIGHT_HOUSES)
    garden(t, 306, 98, 974, 1010, 4)
    t.light(306, 960, 1.9, 0.6)
    t.read("Greenhouse", "A greenhouse. Everything in it's green. Visitors come from miles away.", 306, 974, 30)
    for cx, n, kind in ((408, 1, 2), (500, 5, 4)):
        lit(t, MORE, n, 78, cx, 974)
        garden(t, cx, 84, 974, 1010, kind)
        t.light(cx, 960, 1.5, 0.45)
    lit(t, VILLAGE, 5, 86, 96, 974, NIGHT_VILLAGE)
    garden_path(t, 90, 974, 1010, 22)
    t.read("Old_House", "It's got a hole in the roof, the shape of a plus. There's a bucket under it. The bucket's the shape of a plus.", 90, 974, 40)
    for k in range(3):
        prop(t, FARM, 17 + k, 24, 100 + k * 30, 1106, 9)
    t.read("Beehives", "Three beehives. The honey comes out as Lightning type. It's nice on toast. It makes the toast.", 130, 1060, 80)


def cards_board():
    im = Image.new("RGBA", (50, 46))
    d = ImageDraw.Draw(im)
    for x in (8, 39):
        d.rectangle((x, 20, x + 2, 45), fill=(196, 150, 104, 255), outline=INK)
    d.rounded_rectangle((0, 0, 49, 37), 3, fill=CREAM_LIGHT, outline=INK)
    im.alpha_composite(cards_sign(), (3, 4))
    return im


def square(t):
    """The battle circle, let into a square of its own with a hedge round it."""
    x, y, rx, ry = CIRCLE
    d = ImageDraw.Draw(t.ground)
    for grow, c in ((5, STONE_INK), (4, CLAY), (0, STONE_INK), (-1, CREAM_LIGHT), (-18, CLAY), (-20, CREAM_LIGHT)):
        d.ellipse((x - rx - grow, y - ry - grow * 0.8, x + rx + grow, y + ry + grow * 0.8), fill=c)
    d.line((x - rx + 20, y, x + rx - 20, y), fill=CLAY, width=2)
    d.ellipse((x - 22, y - 16, x + 22, y + 16), fill=(166, 174, 190, 255), outline=STONE_INK)
    metal_sign(d, x, y)
    x0, y0, x1, y1 = SQUARE
    for a, b in ((x0 - 14, LAKE_X - 32), (LAKE_X + 32, x1 + 14)):
        hedge(t, a, y0 - 14, b, y0 - 1)
        hedge(t, a, y1 + 1, b, y1 + 14)
    hedge(t, x1 + 1, y0 - 2, x1 + 14, y1 + 2)
    hedge(t, x0 - 14, y0 - 2, x0 - 1, SOUTH_STREET[1] - 4)
    hedge(t, x0 - 14, SOUTH_STREET[3] + 5, x0 - 1, y1 + 2)


def metal_sign(d, x, y, r=10):
    """Holon's sign, the triangle and ring of the Metal Energy."""
    top, left, right = (x, y - r), (x - r, y + r * 0.6), (x + r, y + r * 0.6)
    for p, q in ((top, left), (left, right), (right, top)):
        d.line((*p, *q), fill=(66, 74, 94, 255), width=3)
    d.ellipse((x - 4, y - 3, x + 4, y + 4), fill=(236, 242, 248, 255), outline=(66, 74, 94, 255))


def instruments(t):
    """What the researchers have put up behind a fence, to find out what the tower does."""
    warm = lambda im: recolour(im, lambda c: (min(255, c[0] * 0.98), c[1] * 1.6 + 40, c[2] * 1.2 + 24) if c[0] > c[1] + 70 else (min(255, c[0] * 1.02), c[1] * 0.97, c[2] * 0.88) if min(c) > 90 else c)
    for x in (1240, 1304):
        prop(t, SPACE, 10, 54, x, 984, 20, warm)
        for y in (1026, 1060):
            prop(t, SPACE, 8, 46, x, y, 16, warm)
    fence(t, 1210, 1336, 898)
    fence(t, 1210, 1336, 1078)
    for x in (1212, 1334):
        fence_down(t, x, 890, 1074)
    t.read("Dish", "It listens to the tower. So far it's heard humming, and somebody eating crisps.", 1272, 1078, 100)


def ends(t):
    t.door("Holon_Mirage_Forest", FOREST_X, 8, "below", (52, 14))
    t.door("Holon_Lake", LAKE_X, H - 10, "above", (52, 14))
    whole = drawn(WATER, 7, 118)
    half = whole.crop((0, 0, 18, round(whole.height * 0.93)))
    pillar = Image.new("RGBA", (36, half.height))
    pillar.paste(half, (0, 0))
    pillar.paste(flip(half), (18, 0))
    for x, base in ((LAKE_X - 50, 1204), (LAKE_X + 50, 1204)):
        shadow(t, 36, x, base)
        t.build(pillar, x, base, depth=24, inset=2)
        t.take(x - 20, base - 70, x + 20, base + 6)
    x, base = (CUT_OUT[0] + CUT_OUT[2]) // 2, 1132
    gate = drawn(WATER, 7, 84)
    t.build(gate, x, base, depth=26, inset=0)
    t.take(x - 46, base - gate.height, x + 46, base + 6)
    t.read("Lock_Gate", "A lock gate. It goes up and down. The Lake Warden likes to know which.", 800, 1074, 40)


LAMP_SPOTS = ((168, 150), (242, 302), (346, 302), (442, 302), (570, 302), (960, 386), (1080, 300), (1060, 150), (1180, 150), (404, 460), (404, 700), (988, 460), (988, 700),
              (536, 660), (856, 660), (606, 556), (786, 556), (182, 690), (182, 830), (250, 760), (1152, 626), (1280, 760), (1190, 876), (580, 876), (752, 876),
              (250, 1078), (400, 1078), (520, 1078), (668, 1078), (922, 1112), (1164, 1112), (922, 914), (1164, 914))
BENCHES = ((345, 388), (390, 388), (1070, 388), (1130, 388), (325, 1084), (460, 1084), (595, 1084))


def lamp(t, x, base):
    """The village's lamps: clay hats on cream posts, with a pale blue light that nobody ordered."""
    im = recolour(drawn(LAMPS, 1, 13), lambda c: c if c[0] > c[2] + 20 else (c[2] * 0.9 + 28, c[1] * 0.82 + 24, c[0] * 0.72 + 26))
    t.build(im, x, base, depth=7, inset=2, glow=glass(im))
    t.take(x - 8, base - 12, x + 8, base + 4)
    t.light(x, base - 22, 2.0, 0.6)


def woods(t):
    ys, xs = np.indices((H, W))
    edge = (ys < 196) & (xs < 790) | (ys < 96) & (xs > 806) | (ys < 180) & (xs > 770) & (xs < 850) | (ys < 196) & (xs > 1230) | (ys > 1140) | (xs > 1352) & (ys > 240) | (xs < 30) | (ys > 400) & (ys < 446) | (ys < 330) & (xs < 160)
    t.thicket = edge & t.grass & ~t.way
    belt(t, ("oak",), t.thicket, 46, 30, (26, 70))


def walls(t):
    ys, xs = np.indices((H, W))
    plateau = t.high & ~t.drawing(("box", OBSERVATORY[0] - 90, 120, OBSERVATORY[0] + 90, HILL[3]))
    shut = shift(t.water, 0, -3) | shift(t.water, 0, 3) | shift(t.water, 3, 0) | shift(t.water, -3, 0) | t.face | plateau
    shut |= (ys < 60) & (abs(xs - FOREST_X) > 34) | (ys > H - 22) & (abs(xs - LAKE_X) > 34) | (xs < 16) | (xs > W - 16)
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)


VILLAGE_MARKS = {"Arrive": (204, 286), "Tower_Front": (CX, 650), "Lab_Front": (CX, 330), "Farm_Gate": (216, 586), "Circle": CIRCLE[:2], "Boss": (CX + 346, 978), "Lake_Gate": (LAKE_X, 1150), "Guest_Front": (GUEST[0], 1036), "Shop_Front": (SHOP[0], 1036),
                 "Observatory_Front": (1120, 176), "Orchard": (1160, 834), "Well_Front": (370, 584), "Meet": (640, 836)}
VILLAGE_PEOPLE = {"Spot_%d" % i: at for i, at in enumerate((
    (330, 340), (440, 340), (560, 340), (920, 340), (1080, 180), (1160, 340),            # the avenue and the hill
    (560, 600), (832, 600), (626, 704), (766, 704), (540, 560), (852, 560),               # round the tower
    (216, 690), (216, 800), (110, 586), (330, 586), (270, 586), (216, 900),               # the farm
    (1180, 586), (1206, 834), (1120, 834), (1040, 586),                                   # the orchard
    (696, 930), (560, 1036), (696, 1036), (440, 1036), (980, 960), (1104, 960), (980, 1050), (1104, 1050), (992, 1214), (330, 1036),    # the south
    (440, 520), (440, 700), (440, 780), (1314, 700), (952, 700), (640, 340), (790, 340), (1290, 834)), 1)}


MAPS = {"Holon_Village": village, "Holon_Lab": lab, "Holon_Guest_House": guest_house, "Holon_Card_Shop": card_shop}
