"""Holon and its lake. The village is a neat little town in slightly the wrong colours: rose grass, turquoise trees, blue wheat, and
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
FIELDS = ((40, 644, 174, 850), (258, 644, 392, 850))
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
    fields = t.drawing(*[("box", x0, y0, x1 - 1, y1 - 1) for x0, y0, x1, y1 in FIELDS])
    t.grass = ~way & ~water & ~face & ~fields
    t.phone = {"way": way, "water": water, "high": high, "face": face, "fields": fields}
    t.busy |= way | water | face | fields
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


def wheat():
    """Blue wheat, one row in front of the other."""
    im = Image.new("RGBA", (16, 12), (70, 104, 168, 255))
    d = ImageDraw.Draw(im)
    for k in range(4):
        x, y = k * 4 + 1, (0, 2, 1, 2)[k]
        d.line((x, y + 5, x, y + 9), fill=(58, 88, 150, 255))
        d.rectangle((x - 1, y, x + 1, y + 4), fill=(116, 158, 214, 255))
        d.line((x - 1, y, x - 1, y + 3), fill=(164, 198, 236, 255))
        d.point((x, y), fill=(210, 228, 246, 255))
    return im


SOIL = (150, 112, 116, 255)


def sow(t):
    """Two fields in even strips, half as high as a person's knee, with the soil between them."""
    d = ImageDraw.Draw(t.ground)
    for x0, y0, x1, y1 in FIELDS:
        d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=SOIL, outline=(108, 78, 92, 255))
        for y in range(y0 + 7, y1 - 4, 6):
            d.line((x0 + 3, y, x1 - 4, y), fill=(136, 100, 108, 255))
        for y in range(y0 + 6, y1 - 30, 40):
            row = t.pattern(wheat(), x1 - x0 - 12, 32)
            ImageDraw.Draw(row).rectangle((0, 0, row.width - 1, 31), outline=(44, 68, 124, 255))
            t.ground.paste(row, (x0 + 6, y))
            d.rectangle((x0 + 7, y + 28, x1 - 8, y + 31), fill=(48, 74, 132, 255))
            d.rectangle((x0 + 8, y + 32, x1 - 6, y + 34), fill=(112, 82, 96, 255))


def bluer(im):
    """Straw of the same wheat."""
    return recolour(im, lambda c: (c[2] * 0.62 + 44, c[1] * 0.66 + 40, min(255, c[0] * 0.92 + 24)) if c[0] > c[2] + 30 else c)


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
    sow(t)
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
    prop(t, FARM, 14, 38, 154, 540, 14, bluer)
    prop(t, FARM, 16, 30, 325, 762, 10)
    t.read("Scarecrow", "A scarecrow. It's got a lab coat on. The Murkrow bring it questions.", 325, 850, 60)
    for x0, _, x1, y1 in FIELDS:
        fence(t, x0, x1, y1 + 14)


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
    shut = shift(t.water, 0, -3) | shift(t.water, 0, 3) | shift(t.water, 3, 0) | shift(t.water, -3, 0) | t.face | t.phone["fields"] | plateau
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


# -- the lake -------------------------------------------------------------------------------------------------
CASTAWAY, LILIES, LAKE_THINGS, BOATS, STRANGE, ISLAND, CRYSTALS = "50_island_buildings", "276_lilies", "36_lake_things", "220_boats_more", "85_strange_places", "26_crystal_island", "91_crystal_cave"
LW, LH = 1456, 1184
VILLAGE_X = 304                        # the road up to Holon
SHORE = [(336, 304), (432, 256), (620, 240), (820, 256), (1010, 244), (1130, 290), (1230, 336), (1360, 352), (1560, 360), (1560, 838), (1390, 850), (1290, 900), (1120, 932), (940, 912), (760, 936), (560, 920), (430, 880),
         (352, 800), (320, 690), (336, 520), (304, 400)]
ISLE_AT, ISLE_SIZE = (728, 584), (120, 78)
CRAGS = ((1040, 0, LW, 128), (1184, 0, LW, 184), (1312, 0, LW, 240))
CRAG_TALL = 56
# jetties that meet on the island, and the platforms on them: boxes
DECKS = ((252, 566, 624, 602), (832, 566, 1160, 602), (710, 212, 746, 520), (710, 648, 746, 976), (416, 510, 536, 646), (920, 510, 1040, 646), (1144, 510, 1272, 694), (664, 336, 792, 424), (664, 756, 792, 844), (548, 836, 584, 976))
FERRY_AT, FERRY_DECK = (1200, 902), (1112, 836, 1148, 976)
FISH_UP = (566, 846, 28, 18)
LAKE_WAYS = ((VILLAGE_X - 26, -4, VILLAGE_X + 26, 224), (216, 176, 1000, 224), (216, 176, 264, 1016), (216, 968, 1330, 1016), (56, 474, 230, 518), (56, 806, 230, 850), (824, 1000, 872, 1130), (824, 1084, 1010, 1130), (1186, 1000, 1234, 1080), (1130, 1066, 1290, 1118))
LAKE_DEBUG_AT = (1372, 1000)

SAGE = ramp((0, (64, 100, 98)), (120, (124, 162, 154)), (165, (150, 184, 172)), (200, (164, 196, 184)), (225, (182, 210, 197)), (255, (212, 230, 220)))
BLUE_LEAF = ramp((0, (22, 38, 58)), (55, (42, 70, 96)), (95, (66, 102, 128)), (135, (98, 138, 160)), (175, (140, 176, 192)), (215, (194, 216, 224)), (255, (236, 245, 248)))
STRAW = ramp((0, (54, 56, 74)), (60, (104, 106, 118)), (110, (152, 152, 154)), (150, (190, 188, 180)), (190, (216, 212, 200)), (225, (236, 232, 220)), (255, (252, 250, 242)))
GRAVEL = recolour(PAVING, ramp((0, (120, 126, 134)), (120, (184, 190, 192)), (170, (208, 213, 212)), (210, (222, 226, 224)), (255, (238, 240, 238))))
BOARD, BOARD_DARK, BOARD_LIGHT, WOOD_INK = (196, 186, 178, 255), (158, 146, 144, 255), (216, 208, 198, 255), (84, 76, 92, 255)
BANK, BANK_LIGHT, BANK_INK = (150, 158, 166, 255), (222, 226, 224, 255), (98, 116, 126, 255)


class Lake(Tinted):
    tints = {"grass": SAGE, "tarn_light": ramp((0, (180, 200, 212)), (255, (226, 236, 240))), "tarn": ramp((0, (146, 172, 192)), (255, (200, 216, 227))),
             **{name: BLUE_LEAF for name in ("pine", "pine_broad", "pine_tall")}}


def stepped(mask, cell=16, blur=4):
    """A shore the way tiles draw one: in steps, with their corners taken off."""
    h, w = mask.shape
    cells = mask[:h // cell * cell, :w // cell * cell].reshape(h // cell, cell, w // cell, cell).mean(axis=(1, 3)) > 0.5
    big = np.pad(np.repeat(np.repeat(cells, cell, 0), cell, 1), 32, mode="edge")
    return (np.asarray(picture_of(big).filter(ImageFilter.GaussianBlur(blur)), dtype=float) > 127)[32:-32, 32:-32]


def mirror(t, im, cx, base, strength=0.4, deep=1.0):
    """The same thing upside down in the water, a little squashed and in slices that don't quite line up."""
    flat = im.convert("RGBA").transpose(Image.FLIP_TOP_BOTTOM).resize((im.width, max(1, round(im.height * 0.8 * deep))), Image.NEAREST)
    a, px = np.array(flat), np.array(t.ground)
    x0, y0 = round(cx - im.width / 2), round(base)
    for y in range(a.shape[0]):
        if not 0 <= y0 + y < t.h:
            continue
        off = round(math.sin((y0 + y) * 0.55) * (1 + y / 60)) if y % 6 < 2 else 0
        xs = np.arange(a.shape[1]) + x0 + off
        ok = (xs >= 0) & (xs < t.w)
        ok[ok] &= t.water[y0 + y, xs[ok]]
        ok &= a[y, :, 3] > 127
        k = strength * (1 - 0.55 * y / a.shape[0])
        px[y0 + y, xs[ok], :3] = np.round(px[y0 + y, xs[ok], :3] * (1 - k) + a[y, ok, :3] * k)
    t.ground = Image.fromarray(px)


def lake():
    t = Lake("Holon_Lake", LW // 16, LH // 16, seed=23)
    t.start()
    t.spawn = (VILLAGE_X, 70)
    t.fill("grass", 0, 0, LW, LH)
    x, y = ISLE_AT
    a, b = ISLE_SIZE
    isle = t.drawing(("box", x - a, y - b + 14, x + a - 1, y + b - 15), ("box", x - a + 32, y - b, x + a - 33, y + b - 1))
    water = stepped(t.drawing(("shape", curve(SHORE))) & ~isle)
    high = stepped(t.drawing(*[("box", *b) for b in CRAGS]), blur=5)
    way = t.drawing(*[("box", x0, y0, x1 - 1, y1 - 1) for x0, y0, x1, y1 in LAKE_WAYS]) & ~water
    t.water = water
    shore(t, water)
    paint(t, way, GRAVEL, rim=BANK_INK, light=(240, 243, 241, 255))
    run_on(t, way)
    face = crags(t, high)
    t.busy |= way | high | face
    t.grass = ~way & ~water & ~high & ~face & ~shift(water, 0, -8)
    t.phone = {"way": way, "water": water, "high": high | face, "decks": t.drawing(*[("box", *b) for b in (*DECKS, FERRY_DECK)])}
    boards(t)
    huts(t)
    stones(t)
    carved(t)
    afloat(t)
    warden(t)
    lake_ends(t)
    for x, y in LANTERNS:
        lake_lamp(t, x, y)
    for x, y in LAKE_BENCHES:
        t.thing(drawn(LAMPS, 8, 28), x, y, depth=10)
    t.read("Bench", "A bench with a view. The view's looking back. It doesn't mean anything by it.", *LAKE_BENCHES[0], 40)
    growing(t)
    keep_clear(t, [LAKE_DEBUG_AT, *LAKE_PEOPLE.values()])
    t.busy |= water
    lake_woods(t)
    lake_walls(t)
    marks(t, LAKE_MARKS, LAKE_PEOPLE)
    t.person("MR.DEBUG", *LAKE_DEBUG_AT)
    return t


def shore(t, water):
    """Still water with a stony bank: a pale shallow along the edge, a clean line where the land begins."""
    deep = stepped(water & np.logical_and.reduce([shift(water, dx, dy) | ~np.pad(np.ones((LH, LW - abs(dx)), dtype=bool), ((0, 0), (max(0, dx), max(0, -dx)))) for dx, dy in ((26, 0), (-26, 0), (0, 34), (0, -26))]))
    t.fill("tarn_light", 0, 0, t.w, t.h, picture_of(water))
    t.fill("tarn", 0, 0, t.w, t.h, picture_of(deep & water))
    px = np.array(t.ground)
    beach = np.zeros_like(water)
    for k in range(1, 6):
        beach |= shift(water, 0, k) | shift(water, k, 0) | shift(water, -k, 0) | shift(water, 0, -k)
    beach &= ~water
    px[beach] = BANK_LIGHT
    px[rocks.edge_of(beach | water) & beach] = BANK_INK
    top = water & ~shift(water, 0, 8)
    px[top] = BANK
    px[water & ~shift(water, 0, 2)] = BANK_INK
    line = water & ~top & (shift(top, 0, 1) | shift(top, 0, 2) | ~shift(water, 2, 0) | ~shift(water, -2, 0) | ~shift(water, 0, -2))
    line[:, -4:] = line[-4:] = False
    px[line] = (240, 246, 248, 255)
    t.ground = Image.fromarray(px)


def crags(t, high):
    """The crystal range comes down to the lake as one cliff in the corner, and stops there."""
    face = rocks.raise_rock(t, high, CRAG_TALL)
    px = np.array(t.ground)
    tone = np.array(recolour(t.ground, lambda c: (c[0] * 0.52 + 26, c[1] * 0.66 + 34, min(255, c[2] * 0.86 + 74))))
    px[high | face] = tone[high | face]
    t.ground = Image.fromarray(px)
    dull = lambda c: (c[0] * 0.54 + 34, c[1] * 0.54 + 48, c[2] * 0.56 + 70)
    big, slim = (recolour(crop_foot(drawn(ISLAND, 2, w)), dull) for w in (36, 27))
    small = recolour(drawn(CRYSTALS, 1, 32), dull)
    edge = lambda x: max(y1 for x0, _, x1, y1 in CRAGS if x0 <= x < x1)
    rows = []
    for row in range(8):
        for x in range(1062 + row % 2 * 17, LW + 20, 34):
            base = edge(min(LW - 1, x + 12)) - 8 - row * 30
            if edge(max(1040, x - 16)) - 6 >= base and base > 4:
                rows.append((base + t.rng.randint(-7, 7), x + t.rng.randint(-6, 6), small if row == 0 else (big, slim, big)[t.rng.randrange(3)]))
    for base, x, im in sorted(rows, key=lambda r: r[0]):
        t.build(im, x, base, depth=10, inset=6, solid=False)
    t.crystals = [(x, base) for base, x, im in rows if im is not small]
    return face


def crop_foot(im):
    """A crystal that grows out of the ground: its lower point is in there."""
    return im.crop((0, 0, im.width, round(im.height * 0.8)))


def boards(t):
    """Driftwood on short legs, silver from the weather, with its shadow in the water."""
    boxes = (*DECKS, FERRY_DECK)
    whole = np.zeros((LH, LW), dtype=bool)
    for x0, y0, x1, y1 in boxes:
        whole[y0:y1, x0:x1] = True
    px, xs = np.array(t.ground), np.indices(whole.shape)[1]
    under = shift(whole, 0, 18) & ~whole & t.water
    px[under] = np.round(px[under] * 0.72 + np.array((112, 116, 134, 255)) * 0.28)
    face = shift(whole, 0, 7) & ~whole & t.water
    legs = shift(whole, 0, 14) & ~whole & t.water & (xs % 30 < 4)
    px[legs] = BOARD_DARK
    px[legs & (xs % 30 == 3)] = WOOD_INK
    px[face] = BOARD_DARK
    px[face & ~shift(whole, 0, 6)] = WOOD_INK
    for x0, y0, x1, y1 in boxes:
        yy, xx = np.indices((y1 - y0, x1 - x0))
        down = y1 - y0 > x1 - x0
        k = yy if down else xx
        part = np.zeros((*k.shape, 4), dtype=np.uint8)
        part[:] = BOARD
        part[(k // 8 * 7 % 5) == 1] = (204, 195, 186, 255)
        part[k % 8 == 7] = (172, 160, 156, 255)
        px[y0:y1, x0:x1] = part
    rim = whole & ~(shift(whole, 1, 0) & shift(whole, -1, 0) & shift(whole, 0, 1) & shift(whole, 0, -1))
    px[whole & (shift(rim, 1, 0) | shift(rim, -1, 0) | shift(rim, 0, 1) | shift(rim, 0, -1)) & ~rim] = BOARD_LIGHT
    px[rim] = WOOD_INK
    t.ground = Image.fromarray(px)
    t.decks = whole
    t.water = t.water & ~whole & ~face
    for x0, y0, x1, y1 in boxes:
        if min(x1 - x0, y1 - y0) > 70:
            for x in (x0 + 3, x1 - 3):
                for y in (y0 + 8, y1 + 3):
                    post(t, x, y)
        t.take(x0 - 4, y0 - 6, x1 + 4, y1 + 14)
    for x, y in ((551, 848), (581, 848), (1115, 848), (1145, 848)):
        post(t, x, y)


def post(t, x, base):
    im = Image.new("RGBA", (7, 15))
    d = ImageDraw.Draw(im)
    d.rectangle((1, 1, 5, 14), fill=BOARD_DARK, outline=WOOD_INK)
    d.rectangle((0, 0, 6, 3), fill=BOARD_LIGHT, outline=WOOD_INK)
    t.build(im, x, base, depth=5, inset=1)


def thatch(im):
    """Leaves gone grey in the weather, and wood the colour of driftwood."""
    def change(c):
        if c[1] > c[0] and c[1] > c[2]:
            return STRAW(c)
        k = (c[0] * 3 + c[1] * 4 + c[2]) / 8
        return (k * 0.86 + 22, k * 0.84 + 22, k * 0.82 + 30)
    return recolour(im, change)


def hut(t, n, wide, cx, base, name, text):
    plain = drawn(CASTAWAY, n, wide, colours=40)
    im = thatch(plain)
    shadow(t, wide, cx, base)
    px = np.asarray(plain).astype(int)
    pane = (px[:, :, 3] > 200) & (px[:, :, 0] > 236) & (px[:, :, 1] > 214) & (px[:, :, 2] > 150)
    pane[:round(im.height * 0.42)] = False
    glow = np.zeros(px.shape, dtype=np.uint8)
    glow[pane] = (255, 226, 150, 255)
    t.build(im, cx, base, depth=round(im.height * 0.5), inset=4, glow=Image.fromarray(glow))
    t.take(cx - wide / 2 - 4, base - im.height, cx + wide / 2 + 4, base + 8)
    t.light(cx, base - 18, 1.7, 0.55)
    t.read(name, text, cx, base, 50)


def huts(t):
    hut(t, 4, 94, 476, 572, "Quiet_Hut", "A hut for listening to the quiet. There's a queue. You can hear it from here.")
    hut(t, 2, 94, 980, 572, "Holiday_Hut", "Somebody's holiday hut. The bell's got a sock on it.")
    hut(t, 1, 94, 1208, 572, "Tea_Stall", "A tea stall. The kettle's not allowed to whistle, so it just looks at you.")
    hut(t, 2, 94, 112, 478, "Optimists", "A hut on legs, forty steps from the water. They're optimists.")


def stones(t):
    """Three cut stones round a sphere that floats and glows, and has never once explained itself."""
    x, y = ISLE_AT[0], ISLE_AT[1] - 14
    d = ImageDraw.Draw(t.ground)
    for r, c in ((62, BANK_INK), (61, (236, 240, 240, 255)), (57, (204, 211, 214, 255)), (40, BANK_INK), (39, (222, 228, 230, 255))):
        d.ellipse((x - r, y - r * 0.56, x + r, y + r * 0.56), fill=c)
    orb = drawn(VILLAGE, 7, 38)
    px = np.asarray(orb)
    halo = np.zeros(px.shape, dtype=np.uint8)
    halo[px[:, :, 3] > 200] = (176, 232, 255, 255)
    for n, dx, dy in ((8, 0, -26), (4, -50, -8), (6, 50, -8)):
        im = drawn(VILLAGE, n, 25)
        shadow(t, 25, x + dx, y + dy)
        t.build(im, x + dx, y + dy, depth=14, inset=2)
    t.build(orb, x, y + 12, depth=16, inset=4, glow=Image.fromarray(halo))
    t.take(x - 64, y - 60, x + 64, y + 36)
    t.light(x, y, 3.6, 0.9)
    t.read("Sphere", "Three old stones and a ball that floats. It's warm. People dry their socks on it.", x, y + 14, 50)


def carved(t):
    """Older than the village, and much better at not talking."""
    slate = lambda c: (c[0] * 0.72 + 34, c[1] * 0.76 + 38, min(255, c[2] * 0.9 + 66)) if not (c[1] > c[0] and c[1] > c[2] + 24) else (c[1] * 0.72, c[1] * 0.92, c[1] * 0.86)
    im = recolour(drawn(STRANGE, 5, 74), slate)
    shadow(t, 74, 112, 812)
    t.build(im, 112, 812, depth=26, inset=3)
    t.take(72, 812 - im.height, 152, 820)
    t.read("Carved_Dome", "An old stone with a pattern on it. Some people see a face. Some people see the other people.", 112, 812, 60)
    prop(t, LAKE_THINGS, 7, 32, 1210, 1098, 14, lambda im: recolour(im, STRAW))
    t.read("Picnic", "A picnic table. Somebody's carved \"SHHH\" in it. It must have taken hours, and made a terrible noise.", 1210, 1098, 40)


def grey_boat(im, tone):
    return recolour(im, lambda c: tone if c[0] > c[1] + 70 and c[0] > 140 else (c[0] * 0.8 + 34, c[1] * 0.86 + 30, c[2] * 0.9 + 36))


def afloat(t):
    ferry = recolour(drawn(BOATS, 2, 78), lambda c: (c[0] * 0.36 + 10, c[1] * 0.7 + 74, min(255, c[2] * 0.8 + 104)) if c[0] > c[1] + 80 and c[0] > c[2] + 60 and c[1] < 100 else c)
    x, y = FERRY_AT
    mirror(t, ferry, x, y - 4)
    t.boat(ferry, x, y, "Moored_1")
    t.take(x - 44, y - ferry.height, x + 44, y + 10)
    for i, (u, v, tone) in enumerate(((770, 742, (92, 122, 176)), (640, 420, (120, 104, 160)), (1070, 660, (92, 150, 160))), 2):
        im = grey_boat(drawn(BOATS, 6, 25), tone)
        mirror(t, im, u, v - 4, 0.3, 0.5)
        t.boat(im, u, v, "Moored_%d" % i)
        t.take(u - 20, v - im.height, u + 20, v + 8)
    swan = recolour(drawn(LILIES, 10, 56), lambda c: c if c[0] > c[2] + 110 else (c[0] * 0.92 + 12, c[1] * 0.95 + 12, min(255, c[2] * 0.95 + 34)))
    mirror(t, swan, 880, 690)
    t.boat(swan, 880, 694, "Moored_5")
    t.take(846, 660, 914, 704)


def warden(t):
    """The Lake Warden's post: a pole with marks on it, and a hut full of other people's oars."""
    hut(t, 3, 98, 930, 1088, "Oar_Hut", "The Warden's hut. It's full of oars. There's a list of who's sorry.")
    x, base = POLE
    im = Image.new("RGBA", (9, 52))
    d = ImageDraw.Draw(im)
    d.rectangle((1, 0, 7, 51), fill=(248, 248, 244, 255), outline=INK)
    for k in range(8):
        d.rectangle((2, 3 + k * 6, 6 if k % 2 else 4, 4 + k * 6), fill=(66, 98, 164, 255) if k != 5 else (222, 92, 82, 255))
    mirror(t, im, x, base)
    t.build(im, x, base, depth=6, inset=1)
    t.take(x - 12, base - 52, x + 12, base + 40)
    t.read("Water_Mark", "It says how high the lake is. Same as yesterday. There's four hundred pages of yesterday.", x, 944, 40)


POLE = (900, 900)


def lake_ends(t):
    t.fishing.append(("Fish_Up", *FISH_UP))
    t.door("Holon_Village", VILLAGE_X, 8, "below", (48, 14))
    for x in (VILLAGE_X - 42, VILLAGE_X + 42):
        im = drawn(VILLAGE, 4, 24)
        shadow(t, 24, x, 76)
        t.build(im, x, 76, depth=12, inset=2)
        t.take(x - 14, 40, x + 14, 82)


LANTERNS = ((340, 172), (500, 172), (660, 172), (800, 172), (940, 172), (208, 330), (208, 620), (272, 760), (208, 940), (400, 1030), (560, 1030), (690, 1030), (770, 1030), (1060, 1030), (1164, 1030), (1310, 1030),
            (424, 638), (528, 638), (928, 638), (1032, 638), (1152, 686), (1264, 686), (674, 418), (782, 418), (674, 838), (782, 838), (636, 540), (820, 540))
LAKE_BENCHES = ((1270, 964), (984, 172), (580, 172), (480, 1032))


def lake_lamp(t, x, base):
    """Low lamps with a cool white light; anything taller was felt to be showing off."""
    im = recolour(drawn(LAMPS, 4, 13), lambda c: c if c[0] > c[2] + 24 else (c[0] * 0.86 + 12, c[1] * 0.9 + 16, min(255, c[2] * 0.96 + 26)))
    t.build(im, x, base, depth=7, inset=2, glow=glass(im))
    t.take(x - 8, base - 12, x + 8, base + 4)
    t.light(x, base - 16, 2.0, 0.6)


REED_BEDS = ((290, 640, 440, 910), (430, 840, 540, 940), (596, 880, 700, 950), (760, 880, 880, 950), (930, 880, 1090, 950), (1250, 800, 1456, 920), (380, 230, 660, 320), (800, 230, 1010, 300))
LILY_GROUPS = ((420, 340), (600, 320), (880, 380), (1090, 440), (470, 740), (880, 800), (1300, 740))


def growing(t):
    """Reeds in belts under the banks, and a few groups of lilies out where it's still."""
    reed = [recolour(drawn(LILIES, n, w), silver_reed) for n, w in ((4, 27), (6, 25))]
    lily = [recolour(drawn(LILIES, n, 27), lambda c: c if min(c) > 170 or c[0] > 220 else (c[1] * 0.62, c[1] * 0.92, c[1] * 0.84)) for n in (1, 2)]
    zone = t.drawing(*[("box", *b) for b in REED_BEDS])
    lake = t.phone["water"]
    rim = lake & (~shift(lake, 0, -7) | ~shift(lake, 9, 0) | ~shift(lake, -9, 0) | ~shift(lake, 0, 20)) & zone & shift(lake, 0, 16)
    ys, xs = np.nonzero(rim)
    spots = []
    for i in np.lexsort((xs, ys)):
        x, y = int(xs[i]), int(ys[i])
        if t.free(x - 8, y - 6, x + 8, y + 4) and all(abs(x - u) > 13 or abs(y - v) > 11 for u, v in spots):
            spots.append((x, y))
    for k, (x, y) in enumerate(spots):
        t.build(reed[(k // 3) % 2], x, y + 3, depth=7, inset=6, solid=False)
    for x, y in spots:
        t.take(x - 8, y - 8, x + 8, y + 4)
    for x, y in LILY_GROUPS:
        for k, (dx, dy) in enumerate(((0, 0), (26, 10), (-20, 16), (12, 28))):
            im = lily[k % 2]
            t.ground.alpha_composite(im, (x + dx - im.width // 2, y + dy - im.height // 2))


def silver_reed(c):
    if c[0] > c[1] * 1.25:
        return (c[0] * 0.8 + 20, c[1] * 0.84 + 24, c[2] * 0.9 + 40)
    k = max(c)
    return (k * 0.80 + 6, k * 0.94 + 10, k * 0.84 + 22)


def lake_woods(t):
    ys, xs = np.indices((LH, LW))
    edge = (ys < 160) & (xs < 1036) | (xs < 200) | (ys > 1070) | (xs > 1330) & (ys > 900)
    t.thicket = edge & t.grass
    belt(t, ("pine", "pine_broad", "pine"), t.thicket, 34, 25, (17, 66), (4, 24))


def lake_walls(t):
    ys, xs = np.indices((LH, LW))
    shut = (t.phone["water"] | t.phone["high"]) & ~t.decks
    shut |= (ys < 60) & (abs(xs - VILLAGE_X) > 30) | (xs < 16) | (xs > LW - 16) | (ys > LH - 20)
    rim = t.decks & ~(shift(t.decks, 5, 0) & shift(t.decks, -5, 0) & shift(t.decks, 0, 4) & shift(t.decks, 0, -4))
    land = ~t.phone["water"] & ~t.phone["high"]
    beside = shift(t.decks, 5, 0) & shift(t.decks, -5, 0) | shift(t.decks, 0, 5) & shift(t.decks, 0, -5)
    near = shift(land, 0, 14) | shift(land, 0, -14) | shift(land, 14, 0) | shift(land, -14, 0)
    shut |= rim & ~land & ~(near & beside)
    t.block(picture_of(shut), 8)


LAKE_MARKS = {"Arrive": (304, 150), "Boat_Arrival": (1130, 900), "Ferry": (1130, 864), "Ferry_Shore": (1130, 990), "Pole": (934, 990), "Isle": (728, 632), "Boss": (960, 990), "Water_Post": (996, 990), "West_Deck": (476, 612), "South_Deck": (728, 800), "East_Deck": (980, 612),
              "Tea": (1208, 612), "North_Deck": (728, 380), "Meadow": (1240, 992), "Village_Road": (304, 196)}
LAKE_PEOPLE = {"Spot_%d" % i: at for i, at in enumerate((
    (520, 200), (640, 200), (840, 200), (240, 300), (240, 440), (150, 496), (240, 540), (240, 700), (150, 828), (240, 880), (320, 992), (440, 992),    # the shore from the road to the south
    (440, 612), (512, 612), (690, 376), (766, 376), (640, 584), (816, 584), (944, 612), (1016, 612), (880, 584), (1090, 584), (1208, 610), (1250, 610),           # on the west, north and east jetties
    (1170, 620), (728, 290), (690, 800), (766, 800), (728, 700), (728, 900), (360, 584), (566, 930), (566, 880),
    (1030, 990), (1220, 990), (1290, 990), (1160, 1092), (1264, 1092), (860, 1108), (980, 1108), (640, 992), (580, 992), (848, 1050)), 1)}


MAPS = {"Holon_Village": village, "Holon_Lab": lab, "Holon_Guest_House": guest_house, "Holon_Card_Shop": card_shop, "Holon_Lake": lake}
