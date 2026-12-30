"""Holon and its lake. The village is bright and slightly the wrong colours: pink grass, turquoise trees, blue wheat, and a ring of
water round the transmitter tower that hums over all of it. The lake is the next map, wide and silver, and as flat as a mirror:
whatever stands by the water stands in it a second time, upside down.
"""
import math

import numpy as np
from PIL import ImageDraw, ImageFilter

import rocks
import town_kit
from city_kit import City, along, curve, drawn, noise, picture_of, shift
from drawn import things
from map_ex_hub import INK, blob, ellipse, paint
from map_goldridge import cover, fall, night_glow
from map_silver_lake import rough
from room_kit import Image, flip
from rooms_holon import card_shop, guest_house, lab
from town_kit import leaves, ramp, recolour

VILLAGE, HOUSES, MORE, WATER, FARM = "25_holon_village", "86_holon_houses", "86b_holon_houses", "87_holon_water", "88_holon_farm"
LAB, LAMPS, SPACE, CASTAWAY, LILIES, SWAMP = "78_lab", "200_lamps", "77_space_base", "50_island_buildings", "276_lilies", "218_swamp"
LAKE_THINGS, BOATS, SHORE_ROCKS = "36_lake_things", "220_boats_more", "234b"

PINK = ramp((0, (120, 58, 92)), (120, (202, 130, 158)), (165, (230, 170, 190)), (200, (240, 190, 206)), (225, (248, 210, 222)), (255, (255, 230, 236)))
AQUA = ramp((0, (14, 46, 66)), (55, (24, 92, 112)), (95, (36, 136, 148)), (135, (70, 182, 182)), (175, (128, 218, 208)), (215, (190, 242, 230)), (255, (230, 252, 246)))
BUTTER = ramp((0, (92, 54, 30)), (55, (164, 104, 40)), (95, (212, 152, 54)), (135, (240, 192, 82)), (175, (252, 220, 124)), (215, (255, 240, 178)), (255, (255, 250, 220)))
LILAC = ramp((0, (52, 34, 84)), (55, (96, 70, 140)), (95, (136, 106, 180)), (135, (174, 146, 210)), (175, (204, 182, 230)), (215, (228, 214, 244)), (255, (246, 238, 252)))
CREAM, CREAM_SHADE, CREAM_LIGHT = (244, 230, 202, 255), (214, 192, 160, 255), (255, 248, 230, 255)
CLAY = (206, 108, 84, 255)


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
    tints = {"grass": PINK, "pond": ramp((0, (52, 132, 196)), (110, (64, 158, 214)), (150, (98, 190, 230)), (190, (150, 220, 242)), (255, (226, 248, 252))),
             **{name: AQUA for name in ("round", "round_dark", "oak", "oak_dark", "large", "large_dark", "small", "small_dark", "pear", "pine", "pine_broad", "pine_wide")},
             **{name: BUTTER for name in ("birch", "olive", "cloud")}, **{name: LILAC for name in ("cone", "night", "root")}}


# -- pieces both maps use ----------------------------------------------------------------------------------
def shadow(t, wide, cx, base):
    t.ground.alpha_composite(Image.new("RGBA", (max(4, wide - 4), 9), (60, 32, 74, 74)), (round(cx - wide / 2) + 5, base - 5))


def lit(t, sheet, n, wide, cx, base, night="", target=None, change=None, depth=None, size=(26, 14), colours=40):
    """A drawn building that glows at night the way its night picture does."""
    im = drawn(sheet, n, wide, colours=colours)
    glow = night_glow(sheet, night, n, im.size) if night else Image.new("RGBA", im.size)
    if change:
        im = change(im)
    shadow(t, wide, cx, base)
    t.build(im, cx, base, depth=depth or round(im.height * 0.6), inset=4, glow=glow)
    t.take(cx - wide / 2 - 6, base - im.height - 2, cx + wide / 2 + 6, base + 10)
    if target:
        t.door(target, cx, base - 6, "below", size)
    return im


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


# -- the village --------------------------------------------------------------------------------------------
W, H = 1904, 1744
CX, CY = 900, 800                      # the tower, and the middle of the ring
RING, CANAL = (430, 340), 54           # the outer bank, and how wide the water is
ISLE = (RING[0] - CANAL, RING[1] - CANAL)
FOREST_X, LAKE_X = 300, 1424           # where the two roads leave the map
LAB_AT, OBSERVATORY = (900, 366), (1530, 300)
GUEST, SHOP = (610, 1400), (900, 1404)
CIRCLE = (1240, 1420, 132, 96)         # the battle circle
CLIFF = 62
HIGH = [(1300, -40), (1310, 120), (1296, 230), (1330, 330), (1440, 372), (1600, 380), (1740, 366), (1800, 330), (1960, 340), (1960, -40)]
STEPS = 1530
FALL_X = 1370
STREAM_IN = [(FALL_X, 392), (FALL_X, 470), (1340, 540), (1250, 600), (1200, 640)]
STREAM_OUT = [(1190, 990), (1290, 1060), (1420, 1110), (1560, 1150), (1650, 1230), (1680, 1360), (1650, 1500), (1690, 1620), (1680, 1800)]
LOCK = (1478, 1150)
DEBUG_AT = (1590, 1440)
FIELDS = ((56, 1000, 196, 1150), (250, 1000, 410, 1150), (56, 1210, 196, 1360), (250, 1210, 410, 1360))
WAYS = (([(FOREST_X, -30), (300, 120), (330, 260), (420, 400), (520, 450), (900, 452)], 74),
        ([(900, 452), (1120, 456), (1300, 440), (1420, 446), (1530, 450)], 62), ([(STEPS, 440), (STEPS, 500), (1560, 640), (1560, 800)], 58),
        ([(1300, 800), (1450, 800), (1560, 800), (1610, 900), (1600, 1000), (1500, 1040)], 60), ([(1560, 800), (1700, 790)], 52), ([(1600, 1000), (1720, 1000)], 52),
        ([(520, 450), (420, 560), (380, 700), (420, 800), (500, 800)], 60),
        ([(380, 700), (230, 720)], 50), ([(420, 800), (330, 900), (224, 960), (222, 1180), (224, 1400)], 46), ([(40, 1180), (440, 1180)], 40), ([(224, 1400), (420, 1420), (480, 1470), (610, 1480)], 50),
        ([(760, 1100), (756, 1240), (756, 1470)], 56), ([(610, 1480), (1240, 1470)], 62), ([(610, 1400), (610, 1480)], 48), ([(1030, 1100), (1080, 1200), (1200, 1300), (1240, 1420)], 62),
        ([(900, 1400), (900, 1470)], 48), ([(1240, 1430), (1330, 1500), (1400, 1600), (LAKE_X, 1790)], 74))


def ring_band(t, grow_out=0, grow_in=0):
    return ellipse(t, CX, CY, RING[0] + grow_out, RING[1] + grow_out) & ~ellipse(t, CX, CY, ISLE[0] - grow_in, ISLE[1] - grow_in)


def flags():
    """Big cream flagstones, each a shade of its own, with a little of the wrong pink."""
    im = Image.new("RGBA", (96, 96), CREAM)
    d = ImageDraw.Draw(im)
    tones = ((246, 233, 207), (241, 226, 198), (248, 236, 214), (243, 226, 206))
    k = 0
    for y in range(0, 96, 16):
        x = -(y // 16 % 3) * 9
        while x < 96:
            k += 1
            wide = (22, 30, 26, 18)[(k * 7 + y // 16) % 4]
            d.rectangle((x, y, x + wide - 1, y + 15), fill=tones[(k * 5 + y) % 4] + (255,))
            d.line((x + wide - 1, y, x + wide - 1, y + 15), fill=(224, 204, 176, 255))
            x += wide
        d.line((0, y + 15, 95, y + 15), fill=(222, 202, 172, 255))
    return im


def wheat():
    """Blue wheat, in rows, ears and all."""
    im = Image.new("RGBA", (32, 24), (58, 92, 170, 255))
    d = ImageDraw.Draw(im)
    for row in range(2):
        for k in range(8):
            x, y = k * 4 + (row * 2) + (k % 3 == 0), row * 12 + (k * 5 % 3)
            d.line((x, y + 4, x, y + 11), fill=(44, 70, 140, 255))
            d.line((x + 1, y + 5, x + 1, y + 11), fill=(82, 122, 200, 255))
            d.rectangle((x - 1, y, x + 1, y + 5), fill=(108, 160, 232, 255))
            d.line((x - 1, y, x - 1, y + 4), fill=(172, 212, 252, 255))
            d.point((x, y), fill=(226, 242, 255, 255))
    return im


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


def village():
    t = Village("Holon_Village", W // 16, H // 16, seed=11)
    t.start()
    t.spawn, t.open = (FOREST_X, 70), []
    ys, xs = np.indices((H, W))
    coarse = noise(t, 46, 5)
    t.fill("grass", 0, 0, W, H)
    meadow = noise(t, 90, 31) + noise(t, 30, 32) * 0.5 + noise(t, 8, 33) * 0.2
    paint_patch(t, meadow > 0.62)
    high = rocks.rough_shape(t, HIGH, 0.2, 8)
    face = lilac_rock(t, high)
    foot = max(np.nonzero(face[:, STEPS])[0]) + 4
    t.open.append(steps(t, STEPS, foot))
    t.face = face
    ring = ring_band(t)
    stream = t.drawing(("line", curve(STREAM_IN), 44), ("line", curve(STREAM_OUT), 50)) & ~ellipse(t, CX, CY, ISLE[0] + 10, ISLE[1] + 10) & ~high & ~face
    water = ring | stream
    way = t.drawing(*[("line", curve(points), wide) for points, wide in WAYS]) | ring_band(t, 58) & ~ring | ellipse(t, CX, CY, ISLE[0] - 4, ISLE[1] - 4) & ~ellipse(t, CX, CY, ISLE[0] - 62, ISLE[1] - 58)
    way |= ellipse(t, CX, CY + 24, 178, 128) | t.drawing(("box", CX - 26, CY - ISLE[1], CX + 26, CY), ("box", CX - ISLE[0], CY - 22, CX + ISLE[0], CY + 26))
    way |= t.drawing(("line", [(760, CY + ISLE[1]), (820, CY + 90)], 44), ("line", [(1030, CY + ISLE[1]), (960, CY + 90)], 44))
    way |= t.drawing(("round", LAB_AT[0] - 220, LAB_AT[1] - 30, LAB_AT[0] + 220, LAB_AT[1] + 110)) | ellipse(t, *CIRCLE[:2], CIRCLE[2] + 40, CIRCLE[3] + 34) | ellipse(t, OBSERVATORY[0], OBSERVATORY[1] + 26, 96, 34)
    fields = t.drawing(*[("box", x0, y0, x1, y1) for x0, y0, x1, y1 in FIELDS])
    way = way & ~water & ~face & (~high | ellipse(t, OBSERVATORY[0], OBSERVATORY[1] + 26, 96, 60)) & ~fields
    old = forest_floor(t, coarse)
    paint(t, way, flags(), rim=(176, 118, 132, 255), light=CREAM_LIGHT)
    canal(t, water, ring)
    sow(t, fields)
    t.water, t.high, t.fields = water, high, fields
    t.hard_later = way
    t.grass = ~way & ~water & ~face & ~fields & ~high
    t.on_high = high
    t.phone = {"way": way, "water": water, "high": high, "face": face, "fields": fields, "old": old}
    for box in ((CX - 44, CY - RING[1] - 12, CX + 44, CY - ISLE[1] + 12), (760 - 40, 1066, 760 + 40, 1142), (1030 - 40, 1066, 1030 + 40, 1142)):
        bridge(t, *box, True)
    for x0, x1 in ((CX - RING[0] - 12, CX - ISLE[0] + 12), (CX + ISLE[0] - 12, CX + RING[0] + 12)):
        bridge(t, x0, CY - 40, x1, CY + 40, False)
    bridge(t, 1296, 420, 1444, 484, False)
    balustrade(t)
    tower(t)
    institute(t)
    observatory(t)
    farm(t)
    orchard(t)
    south(t)
    instruments(t)
    lock(t)
    ruin(t)
    ends(t)
    lamps(t)
    dressing(t)
    keep_clear(t, [DEBUG_AT, *VILLAGE_PEOPLE.values()])
    woods(t)
    walls(t)
    marks(t, VILLAGE_MARKS, VILLAGE_PEOPLE)
    t.person("MR.DEBUG", *DEBUG_AT)
    return t


def paint_patch(t, mask):
    """Where the pink has gone on a bit thicker."""
    px = np.array(t.ground)
    soft = mask & ((np.indices((t.h, t.w)).sum(0) // 2) % 2 == 0) | mask & shift(mask, 6, 0) & shift(mask, -6, 0) & shift(mask, 0, 6) & shift(mask, 0, -6)
    px[soft, :3] = np.clip(px[soft, :3] * np.array((0.985, 0.94, 1.0)), 0, 255)
    t.ground = Image.fromarray(px)


def lilac_rock(t, high):
    """The high ground: the natural cliffs in violet, with pink grass right up to the edge."""
    before = np.array(t.ground)
    face = rocks.raise_rock(t, high, CLIFF)
    px = np.array(t.ground)
    rim = rocks.edge_of(high, 4)
    px[high & ~rim] = before[high & ~rim]
    t.ground = Image.fromarray(px)
    where = face | rim
    tone = np.array(recolour(t.ground.copy(), lambda c: (c[0] * 0.80 + 18, c[1] * 0.74 + 12, min(255, c[2] * 0.98 + 52))))
    px[where] = tone[where]
    t.ground = Image.fromarray(px)
    return face


def steps(t, cx, foot, wide=104):
    before = t.ground.copy()
    box = rocks.steps_up(t, cx, foot, wide)
    new = (np.asarray(before) != np.asarray(t.ground)).any(axis=2)
    px, tone = np.array(t.ground), np.array(recolour(t.ground.copy(), lambda c: (c[0] * 0.86 + 20, c[1] * 0.80 + 16, min(255, c[2] * 0.98 + 44))))
    px[new] = tone[new]
    t.ground = Image.fromarray(px)
    t.take(cx - wide / 2 - 4, foot - CLIFF - 40, cx + wide / 2 + 4, foot + 40)
    return box[0], box[1] - 24, box[2], box[3] + 8


def forest_floor(t, coarse):
    """The road from the forest: its green comes a little way in, and then thinks better of it."""
    ys, xs = np.indices((H, W))
    green = ys < 150 - (np.abs(xs - FOREST_X) / 30.0) ** 2 + coarse * 40 + noise(t, 15, 21) * 26
    px = np.array(t.ground)
    px[green] = np.array(recolour(t.ground, lambda c: (c[1] * 0.62, c[0] * 0.72, c[1] * 0.52)))[green]
    t.ground = Image.fromarray(px)
    return green


def canal(t, water, ring):
    """Let into the ground between cream walls."""
    t.fill("pond", 0, 0, W, H, picture_of(water))
    px = np.array(t.ground)
    deep = 15
    inner = water & ~shift(water, 0, deep)
    ys, xs = np.nonzero(inner)
    px[ys, xs] = (222, 200, 168, 255)
    for k in range(1, deep + 1):
        line = water & shift(~water, 0, k) & ~(shift(~water, 0, k - 1) if k > 1 else ~water)
        if k in (6, 11):
            px[line] = (196, 170, 138, 255)
        if k == deep:
            px[line] = (142, 112, 108, 255)
        if k == 1:
            px[line] = CLAY
    px[inner & ((xs_of(water) + (ys_of(water) // 5 % 2) * 9) % 18 == 0)] = (196, 170, 138, 255)
    foam = water & shift(water, 0, deep) & ~shift(water, 0, deep + 2)
    px[foam] = (222, 246, 252, 255)
    lip = np.zeros_like(water)
    for k in range(1, 7):
        lip |= shift(water, k, 0) | shift(water, -k, 0) | shift(water, 0, k) | shift(water, 0, -k)
    lip &= ~water & ~t.face & ~shift(t.face, 0, 4)
    px[lip] = CREAM_LIGHT
    px[rocks.edge_of(lip | water)] = (150, 112, 118, 255)
    px[shift(~water, 0, 0) & (shift(water, 1, 0) | shift(water, -1, 0) | shift(water, 0, -1))] = (150, 112, 118, 255)
    t.ground = Image.fromarray(px)
    t.lip = lip


def xs_of(m):
    return np.indices(m.shape)[1]


def ys_of(m):
    return np.indices(m.shape)[0]


def bridge(t, x0, y0, x1, y1, down):
    """Cream stone with a clay stripe, and a stone ball on each corner."""
    w, h = x1 - x0, y1 - y0
    deck = Image.new("RGBA", (w, h))
    deck.paste(t.pattern(flags(), w, h), (0, 0))
    d = ImageDraw.Draw(deck)
    for a in ((0, 0, 8, h - 1), (w - 9, 0, w - 1, h - 1)) if down else ((0, 0, w - 1, 8), (0, h - 9, w - 1, h - 1)):
        d.rectangle(a, fill=CREAM_LIGHT, outline=(124, 90, 100, 255))
        x, y, u, v = a
        d.line((x + 4, y + 2, x + 4, v - 2) if down else (x + 2, y + 4, u - 2, y + 4), fill=CLAY)
    t.ground.paste(deck, (x0, y0))
    if not down:
        d = ImageDraw.Draw(t.ground)
        d.rectangle((x0 + 8, y1, x1 - 8, y1 + 9), fill=(222, 200, 168, 255), outline=(124, 90, 100, 255))
        d.pieslice((x0 + w // 2 - 20, y1 + 1, x0 + w // 2 + 20, y1 + 25), 180, 360, fill=(62, 104, 160, 255))
    for x in (x0 + 5, x1 - 5):
        for y in (y0 + 6, y1 + 3):
            ball_post(t, x, y + 3)
    t.open.append((x0 + 11, y0 - 12, x1 - 11, y1 + 12) if down else (x0 - 12, y0 + 9, x1 + 12, y1 - 11))
    t.take(x0 - 10, y0 - 24, x1 + 10, y1 + 12)


def ball_post(t, x, base, big=True):
    w, h = (14, 26) if big else (9, 18)
    im = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(im)
    d.rectangle((2, w - 4, w - 3, h - 1), fill=CREAM, outline=INK)
    d.line((3, w - 2, 3, h - 3), fill=CREAM_LIGHT)
    d.ellipse((1, 0, w - 2, w - 3), fill=CREAM_LIGHT, outline=INK)
    if big:
        d.line((3, h - 6, w - 4, h - 6), fill=CLAY)
        d.arc((3, 2, w - 4, w - 5), 20, 120, fill=CREAM_SHADE)
    t.build(im, x, base, depth=7, inset=2)


def balustrade(t):
    """A low railing along both banks of the ring, open at the bridges."""
    for (rx, ry), step in (((RING[0] + 9, RING[1] + 8), 34), ((ISLE[0] - 8, ISLE[1] - 5), 34)):
        around = [(CX + rx * math.cos(a), CY + ry * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 400)]
        spots = [(x, y) for x, y, _, _ in along(around, step)]
        keep = [(x, y, t.free(x - 9, y - 6, x + 9, y + 6) and not near_stream(t, x, y)) for x, y in spots]
        for (x0, y0, a), (x1, y1, b) in zip(keep, keep[1:] + keep[:1]):
            if a and b and math.hypot(x1 - x0, y1 - y0) < step * 1.6:
                wide, tall = round(abs(x1 - x0)) + 3, round(abs(y1 - y0)) + 12
                im = Image.new("RGBA", (wide, tall))
                d = ImageDraw.Draw(im)
                up = (x1 - x0) * (y1 - y0) < 0
                p, q = ((1, tall - 11 if up else 0), (wide - 2, 0 if up else tall - 11))
                for dy, c in ((2, INK), (3, CREAM_LIGHT), (4, CREAM), (5, INK)):
                    d.line((p[0], p[1] + dy, q[0], q[1] + dy), fill=c)
                t.build(im, (x0 + x1) / 2, max(y0, y1) + 1, depth=tall, inset=0, over=False, solid=False)
        for x, y, there in sorted(keep, key=lambda s: s[1]):
            if there:
                ball_post(t, x, y + 5, False)


def near_stream(t, x, y):
    return any(math.hypot(x - u, y - v) < 40 for u, v in ((1212, 632), (1196, 992), (1240, 602), (1250, 1030)))


def sow(t, fields):
    """Four fields of blue wheat, standing as high as somebody's knees."""
    top = shift(fields, 0, -7)
    px, ears = np.array(t.ground), np.array(t.pattern(wheat(), W, H))
    px[shift(fields, 5, 5) & ~fields] = np.round(px[shift(fields, 5, 5) & ~fields] * 0.78 + np.array((60, 32, 90, 255)) * 0.22)
    px[fields | top] = ears[fields | top]
    px[fields & ~shift(fields, 0, -5)] = (40, 62, 128, 255)
    px[rocks.edge_of(fields | top)] = (34, 48, 104, 255)
    t.ground = Image.fromarray(px)
    for x0, y0, x1, y1 in FIELDS:
        t.take(x0 - 4, y0 - 12, x1 + 4, y1 + 4)


def tower(t):
    """The transmitter on its stone, with three little domes round it that the cards show and nobody can explain."""
    im = drawn(VILLAGE, 1, 196, colours=44)
    thin = np.array(im)
    solid = thin[:, :, 3] > 200
    for way in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        solid &= shift(thin[:, :, 3] > 200, *way)
    thin[~solid] = 0
    thin = Image.fromarray(thin)
    base = CY + 74
    glow = night_glow(VILLAGE, "108_night_holon_village", 1, im.size)
    px, top = np.asarray(im).astype(int), round(im.height * 0.24)
    hot = (px[:, :, 3] > 200) & (px[:, :, 0] > 230) & (px[:, :, 1] > 170) & (px[:, :, 2] < 170)
    hot[top:] = False
    arc = np.array(glow)
    arc[hot] = (255, 240, 150, 255)
    shadow(t, 196, CX, base)
    t.build(thin, CX, base, depth=74, inset=8, glow=Image.fromarray(arc))
    t.take(CX - 104, base - im.height, CX + 104, base + 12)
    t.light(CX, base - im.height + 26, 3.6, 0.9)
    t.light(CX, base - 40, 3.0, 0.5)
    t.read("Tower", "The transmitter tower. It hums. If you hum back, it goes up a bit.", CX, base, 70)
    for x, y in ((CX - 196, CY - 74), (CX + 196, CY - 74), (CX, CY + 214)):
        lit(t, VILLAGE, 2, 92, x, y, "108_night_holon_village")
        for side in (-1, 1):
            ball_post(t, x + side * 56, y + 2)
    t.read("Dome_Left", "A little dome. There's a dial on the door. It goes from 1 to \"OH DEAR\".", CX - 196, CY - 74, 60)
    t.read("Dome_Front", "A little dome. Nobody knows what's in it. There's a sign-up sheet to find out. It's full.", CX, CY + 214, 60)


def institute(t):
    x, base = LAB_AT
    lit(t, VILLAGE, 3, 436, x, base, "108_night_holon_village", "Holon_Lab", size=(34, 14), colours=48)
    for side in (-1, 1):
        prop(t, "281_ex_decor", 7, 74, x + side * 116, base + 40, 18, odd_fruit)


def observatory(t):
    x, base = OBSERVATORY
    im = drawn(LAB, 5, 148, colours=44)
    glow = np.zeros((im.height, im.width, 4), dtype=np.uint8)
    px = np.asarray(im).astype(int)
    slit = (px[:, :, 3] > 200) & (px[:, :, :3].max(axis=2) < 70)
    slit[round(im.height * 0.5):] = False
    slit[:, :round(im.width * 0.3)] = slit[:, round(im.width * 0.82):] = False
    slit &= shift(slit, 2, 0) & shift(slit, -2, 0) & shift(slit, 0, 2) & shift(slit, 0, -2)
    glow[slit] = (255, 226, 142, 255)
    door = (px[:, :, 2] > px[:, :, 0] + 60) & (px[:, :, 3] > 200)
    glow[door] = (250, 208, 108, 255)
    shadow(t, 148, x, base)
    t.build(clay_dome(im), x, base, depth=90, inset=4, glow=Image.fromarray(glow))
    t.take(x - 80, base - im.height, x + 80, base + 10)
    t.light(x, base - 30, 2.6, 0.6)
    t.read("Observatory", "The observatory. The telescope's pointing at the lake. You can see somebody measuring it.", x, base, 70)
    for k, y in enumerate(range(70, 352, 36)):
        im = recolour(drawn("99_rocks", 2 if k % 3 else 1, 66 if k % 3 else 44), lambda c: (c[0] * 0.80 + 14, c[1] * 0.70 + 10, min(255, c[2] * 0.96 + 48)))
        t.thing(im, 1304 + (k * 17) % 22, y, depth=im.height - 6)
    fall(t, FALL_X, max(np.nonzero(t.high[:, FALL_X])[0]) - 12, 404, 40)
    t.take(FALL_X - 34, 240, FALL_X + 34, 420)


def farm(t):
    lit(t, MORE, 3, 148, 150, 470, "")
    t.light(150, 456, 1.8, 0.5)
    t.read("Twin_House", "Two doors, two bells, one house. They've fallen out over whose bell it is.", 150, 470, 60)
    lit(t, FARM, 1, 156, 190, 700, "", None)
    t.light(190, 690, 1.8, 0.5)
    t.read("Barn", "A barn. There's a Miltank in there who's been Water type since Tuesday. She does the washing-up.", 190, 700, 60)
    for n, wide, x, base, depth in ((14, 74, 82, 780, 22), (15, 40, 140, 792, 16), (15, 34, 306, 640, 14)):
        prop(t, FARM, n, wide, x, base, depth, bluer)
    for k in range(3):
        prop(t, FARM, 17 + k, 34, 60 + k * 42, 900 + (k % 2) * 6, 12)
    t.read("Beehives", "Three beehives. The honey comes out as Lightning type. It's nice on toast. It makes the toast.", 102, 908, 90)
    prop(t, FARM, 16, 54, 334, 1104, 12)
    t.solid(312, 1084, 44, 16)
    t.read("Scarecrow", "A scarecrow. It's got a lab coat on. The Murkrow bring it questions.", 334, 1146, 60)
    prop(t, FARM, 4, 92, 118, 1450, 30, lambda im: recolour(im, lambda c: (c[2] * 0.8 + 30, c[1] * 0.7 + 10, min(255, c[0] * 0.9 + 60)) if c[1] > c[0] else c))
    prop(t, FARM, 2, 58, 290, 850, 26)
    t.read("Well", "A well. The water's Grass type today. You can hear it rustling.", 290, 850, 50)


def orchard(t):
    """Three houses that can't stop growing apples."""
    lit(t, HOUSES, 5, 172, 1716, 742, "120_night_holon_houses", change=lambda im: odd_fruit(im, 0, 0.55))
    lit(t, MORE, 9, 82, 1470, 716, "")
    lit(t, MORE, 11, 232, 1740, 954, "", change=lambda im: odd_fruit(im, 0.55))
    lit(t, MORE, 5, 128, 1720, 552, "")
    t.light(1720, 540, 1.8, 0.5)
    t.light(1716, 730, 2.0, 0.5)
    t.light(1690, 940, 2.0, 0.5)
    t.read("Apple_House", "Blue apples. They taste of red apples. It's been a very difficult year for the label people.", 1716, 744, 90)
    for n, wide, x, base in ((5, 60, 1466, 900), (6, 56, 1520, 936), (7, 58, 1440, 960), (8, 56, 1826, 1060), (5, 58, 1770, 1086), (6, 58, 1700, 1100)):
        prop(t, FARM, n, wide, x, base, 12, odd_fruit)
    t.read("Round_House", "A house with stairs round the outside. They live upstairs. They've never found the inside.", 1470, 716, 50)


def south(t):
    lit(t, HOUSES, 2, 176, *GUEST, "120_night_holon_houses", "Holon_Guest_House")
    lit(t, HOUSES, 6, 176, *SHOP, "120_night_holon_houses", "Holon_Card_Shop")
    im = cards_board()
    t.thing(im, SHOP[0] + 112, SHOP[1] + 8, depth=10)
    lit(t, HOUSES, 4, 150, 500, 1236, "120_night_holon_houses")
    t.light(500, 1216, 2.2, 0.6)
    t.read("Greenhouse", "A greenhouse. Everything in it's green. Visitors come from miles away.", 500, 1236, 60)
    x, y, rx, ry = CIRCLE
    d = ImageDraw.Draw(t.ground)
    for grow, c in ((8, INK), (6, CLAY), (0, INK), (-2, (250, 240, 218, 255)), (-26, CLAY), (-29, (246, 232, 206, 255))):
        d.ellipse((x - rx - grow, y - ry - grow * 0.8, x + rx + grow, y + ry + grow * 0.8), fill=c)
    d.line((x - rx + 30, y, x + rx - 30, y), fill=CLAY, width=3)
    d.ellipse((x - 31, y - 23, x + 31, y + 23), fill=INK)
    d.ellipse((x - 29, y - 21, x + 29, y + 21), fill=(150, 162, 180, 255))
    metal_sign(d, x, y)
    t.take(x - rx - 12, y - ry - 12, x + rx + 12, y + ry + 12)
    for a in range(0, 360, 45):
        u, v = x + (rx + 26) * math.cos(math.radians(a + 22)), y + (ry + 20) * math.sin(math.radians(a + 22))
        if a in (45, 90):
            continue
        ball_post(t, u, v)
        t.take(u - 9, v - 20, u + 9, v + 6)


def metal_sign(d, x, y, r=15):
    """Holon's sign, the triangle and ring of the Metal Energy."""
    top, left, right = (x, y - r), (x - r, y + r * 0.6), (x + r, y + r * 0.6)
    for p, q in ((top, left), (left, right), (right, top)):
        d.line((*p, *q), fill=(66, 74, 94, 255), width=5)
    d.ellipse((x - 6, y - 5, x + 6, y + 5), fill=(236, 242, 248, 255), outline=(66, 74, 94, 255))


def cards_board():
    from map_goldridge import cards_sign
    im = Image.new("RGBA", (50, 52))
    d = ImageDraw.Draw(im)
    for x in (8, 38):
        d.rectangle((x, 20, x + 3, 51), fill=(196, 150, 104, 255), outline=INK)
    d.rounded_rectangle((0, 0, 49, 37), 3, fill=CREAM_LIGHT, outline=INK)
    im.alpha_composite(cards_sign(), (3, 4))
    return im


def instruments(t):
    """What the researchers have put up in the meadow by the stream, to find out what the tower does."""
    warm = lambda im: recolour(im, lambda c: (min(255, c[0] * 0.98), c[1] * 1.6 + 40, c[2] * 1.2 + 24) if c[0] > c[1] + 70 else (min(255, c[0] * 1.02), c[1] * 0.97, c[2] * 0.88) if min(c) > 90 else c)
    prop(t, SPACE, 10, 84, 1480, 1290, 30, warm)
    prop(t, SPACE, 10, 60, 1556, 1250, 22, warm)
    for x, y in ((1470, 1380), (1550, 1370)):
        prop(t, SPACE, 8, 66, x, y, 26, warm)
    t.read("Dish", "It listens to the tower. So far it's heard humming, and somebody eating crisps.", 1480, 1292, 70)


def lock(t):
    im = drawn(WATER, 7, 132)
    x, base = LOCK
    t.ground.alpha_composite(im.crop((0, 40, 132, im.height)), (x - 66, base - im.height + 40))
    t.over.alpha_composite(im.crop((0, 0, 132, 40)), (x - 66, base - im.height))
    t.solid(x - 66, base - 48, 132, 46)
    t.take(x - 72, base - im.height, x + 72, base + 8)
    t.read("Lock_Gate", "A lock gate. It goes up and down. The Lake Warden likes to know which.", 1410, 1150, 50)


def ruin(t):
    """The house nobody has mended: it was like that when they got here."""
    im = drawn(VILLAGE, 5, 150)
    x, base = 420, 1600
    lit(t, VILLAGE, 5, 150, x, base, "108_night_holon_village")
    t.read("Old_House", "It's got a hole in the roof, the shape of a plus. There's a bucket under it. The bucket's the shape of a plus.", x, base, 60)
    for n, dx, dy in ((14, -112, 4), (16, 112, 8)):
        prop(t, WATER, n, 34, x + dx, base + dy, 16)


def ends(t):
    t.door("Holon_Mirage_Forest", FOREST_X, 8, "below", (76, 14))
    t.door("Holon_Lake", LAKE_X, H - 10, "above", (90, 14))
    for x, y in ((226, 96), (386, 92)):
        t.thing(drawn("85_strange_places", 1, 54), x, y, depth=22)
        t.take(x - 30, y - 60, x + 30, y + 8)
    gate(t, LAKE_X, 1652)


def gate(t, x, base):
    """Two square posts with a wheel each, off the same drawing as the lock."""
    whole = drawn(WATER, 7, 170)
    left, right = whole.crop((0, 0, 50, whole.height)), whole.crop((120, 0, 170, whole.height))
    for side, im in ((-1, left), (1, right)):
        im = im.crop((0, 0, im.width, round(im.height * 0.93)))
        shadow(t, 44, x + side * 70, base)
        t.build(im, x + side * 70, base, depth=36, inset=4)
        t.take(x + side * 70 - 28, base - 100, x + side * 70 + 28, base + 6)


def lamps(t):
    for x, y in LAMP_SPOTS:
        lamp(t, x, y)


LAMP_SPOTS = ((258, 210), (400, 300), (560, 408), (690, 500), (1110, 500), (1240, 400), (1470, 424), (1606, 560), (1500, 760), (1650, 850), (1540, 1000), (440, 620), (330, 760), (470, 890), (270, 1000), (168, 1192), (440, 1228), (180, 1390),
              (520, 1430), (700, 1430), (800, 1520), (836, 1300), (1000, 1520), (1090, 1300), (1330, 1330), (1330, 1540), (1490, 1590), (560, 1160), (1250, 1170), (720, 700), (1080, 700), (740, 930), (1060, 930), (1596, 330), (1464, 330), (330, 1480))


def lamp(t, x, base):
    """The village's lamps: clay hats on cream posts, with a pale blue light that nobody ordered."""
    im = recolour(drawn(LAMPS, 1, 16), lambda c: c if c[0] > c[2] + 20 else (c[2] * 0.9 + 28, c[1] * 0.82 + 24, c[0] * 0.72 + 26))
    if not t.free(x - 7, base - 10, x + 7, base + 2):
        return
    t.build(im, x, base, depth=9, inset=3, glow=glass(im))
    t.take(x - 10, base - 14, x + 10, base + 4)
    t.light(x, base - 26, 2.3, 0.64)


def dressing(t):
    """Beds of flowers that are all the wrong colour, benches where there's something to look at."""
    kinds = ((255, 236, 120), (120, 214, 236), (255, 255, 255), (168, 132, 226))
    d = ImageDraw.Draw(t.ground)
    for _ in range(90):
        x, y = t.rng.randint(40, W - 40), t.rng.randint(160, H - 60)
        c = kinds[t.rng.randrange(4)]
        for _ in range(7):
            u, v = x + round(t.rng.gauss(0, 18)), y + round(t.rng.gauss(0, 9))
            if t.green(u - 3, v - 3, u + 5, v + 5) and t.free(u - 3, v - 3, u + 5, v + 5):
                d.rectangle((u - 1, v, u + 2, v + 1), fill=c + (255,))
                d.rectangle((u, v - 1, u + 1, v + 2), fill=c + (255,))
                d.point((u, v), fill=(236, 150, 60, 255))
                d.line((u, v + 3, u + 1, v + 3), fill=(196, 104, 142, 255))
    for x, y in ((CX - 250, CY + 100), (CX + 250, CY + 100), (740, 430), (1060, 430), (1010, 1330), (510, 640)):
        t.thing(drawn(LAMPS, 9, 42), x, y, depth=12)


def woods(t):
    aqua, few = ("round", "round_dark", "oak", "oak_dark", "small", "small_dark", "pear"), ("birch", "olive", "cone", "cloud")
    whole = t.grass
    ys, xs = np.indices((H, W))
    edge = (ys < 330) & (xs < 640) | (ys < 240) & (xs < 1290) | (xs < 44) | (xs > W - 70) | (ys > 1540) & ((xs < 330) | (xs > 500) & (xs < 1330) | (xs > 1520)) | (ys > 1440) & (xs > 1530) | (xs > 1720) & (ys > 1120) | (ys > 1640)
    t.grass = whole & edge
    for _ in range(3):
        t.grow(("large", "large_dark", "large", "cloud"), 14, 40, W - 14, H + 20, 64, 46, 0.7, keep=22, loose=18, tall=40)
    for _ in range(9):
        t.grow(aqua + aqua + few, 14, 40, W - 14, H + 20, 34, 27, 0.84, keep=14, loose=13, tall=30)
    t.grass = t.on_high & ~ellipse(t, OBSERVATORY[0], OBSERVATORY[1] + 30, 130, 80)
    for _ in range(6):
        t.grow(aqua + few, 1310, 40, W - 10, 340, 42, 34, 0.8, keep=18, loose=13, tall=42)
    t.grass = whole
    t.thicket = edge & whole
    for _ in range(2):
        t.grow(aqua + few, 60, 340, W - 60, 1540, 96, 76, 0.42, keep=22, loose=20, tall=54)


def walls(t):
    ys, xs = np.indices((H, W))
    lip = shift(t.water, 0, -4) | shift(t.water, 0, 4) | shift(t.water, 5, 0) | shift(t.water, -5, 0)
    plateau = t.high & ~ellipse(t, OBSERVATORY[0], OBSERVATORY[1] + 30, 124, 66) & ~t.drawing(("box", STEPS - 40, 300, STEPS + 40, 400))
    shut = t.water | lip | t.face | t.fields | plateau
    shut |= (ys < 60) & (abs(xs - FOREST_X) > 46) | (ys > H - 40) & (abs(xs - LAKE_X) > 52) | (xs < 16) | (xs > W - 16)
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)


def keep_clear(t, spots):
    """No tree in front of anybody."""
    for x, y in spots:
        t.take(x - 28, y - 20, x + 28, y + 64)


def marks(t, places, people):
    for name, at in {**places, **people}.items():
        t.marker(name, *at)


VILLAGE_MARKS = {"Arrive": (330, 230), "Tower_Front": (CX, CY + 104), "Lab_Front": (900, 398), "Farm_Gate": (300, 730), "Circle": CIRCLE[:2], "Boss": (1240, 1396), "Lake_Gate": (LAKE_X, 1610), "Guest_Front": (610, 1430), "Shop_Front": (900, 1434),
                 "Observatory_Front": (1530, 326), "Orchard": (1600, 900), "Well_Front": (290, 880), "Meet": (820, 1150)}
VILLAGE_PEOPLE = {"Spot_%d" % i: at for i, at in enumerate((
    (390, 340), (480, 470), (640, 450), (1190, 450), (1580, 330), (1550, 560),            # the road and the hill
    (740, 860), (1060, 860), (820, 960), (980, 960), (640, 760), (1160, 760),              # round the tower
    (222, 1080), (222, 1280), (130, 1182), (340, 1182), (300, 720), (250, 1404),           # the farm
    (1600, 780), (1700, 1000), (1560, 1020), (1420, 800),                                  # the orchard
    (756, 1230), (560, 1452), (760, 1470), (1020, 1470), (1140, 1360), (1330, 1390), (1150, 1440), (1300, 1470), (1396, 1566), (540, 1484),    # the south
    (430, 760), (454, 916), (620, 1150), (1180, 1140), (1372, 730), (780, 420), (1020, 420), (1480, 470)), 1)}


# -- the lake -------------------------------------------------------------------------------------------------
LW, LH = 2016, 1648
VILLAGE_X = 430                        # the road up to Holon
SHORE = [(560, 330), (760, 300), (960, 330), (1160, 300), (1400, 330), (1600, 380), (1780, 470), (2100, 520), (2100, 1090), (1880, 1130), (1720, 1210), (1560, 1240), (1380, 1300),
         (1180, 1290), (1000, 1330), (800, 1300), (640, 1330), (500, 1240), (420, 1100), (450, 960), (380, 820), (400, 640), (470, 460)]
ISLE_AT = (1010, 770, 196, 128)
RANGE = [(1180, -40), (1200, 90), (1330, 170), (1480, 240), (1640, 300), (1800, 380), (1920, 430), (2100, 440), (2100, -40)]
# boardwalks: boxes in the water, joined up
DECKS = ((360, 738, 640, 780), (600, 690, 730, 808), (700, 752, 850, 794), (1160, 752, 1330, 794), (1300, 676, 1440, 800), (1392, 640, 1434, 700), (1360, 540, 1490, 646), (1430, 720, 1600, 762), (1560, 690, 1700, 806),
         (1622, 790, 1664, 960), (1570, 930, 1710, 1040), (1430, 966, 1590, 1008), (1330, 920, 1450, 1040), (1370, 1020, 1412, 1310), (1000, 870, 1042, 1060), (950, 1030, 1096, 1136), (1000, 1120, 1042, 1340),
         (984, 290, 1026, 480), (940, 450, 1070, 548), (984, 530, 1026, 670), (640, 1080, 682, 1330), (590, 1010, 730, 1100), (760, 1180, 802, 1330))
LAKE_DEBUG_AT = (1930, 1262)
FERRY_AT, FERRY_DECK = (1254, 1240), (1140, 1200, 1182, 1330)
LAKE_WAYS = (([(VILLAGE_X, -30), (430, 100), (400, 220), (330, 340), (290, 520), (300, 760), (330, 960), (350, 1140), (430, 1290), (560, 1390), (800, 1400), (1020, 1390), (1200, 1380), (1400, 1370), (1560, 1360), (1720, 1330), (1840, 1260)], 60),
             ([(400, 200), (560, 220), (780, 224), (1000, 240), (1130, 236)], 56), ([(1000, 240), (1004, 320)], 50), ([(300, 760), (380, 760)], 50), ([(300, 520), (180, 560), (130, 640)], 46), ([(330, 960), (200, 1000), (130, 1080)], 46),
             ([(1200, 1380), (1230, 1470), (1330, 1530), (1500, 1540)], 50), ([(740, 1400), (690, 1480), (560, 1540)], 46))

SAGE = ramp((0, (52, 92, 92)), (120, (112, 156, 148)), (165, (142, 184, 170)), (200, (164, 202, 186)), (225, (190, 220, 204)), (255, (224, 240, 230)))
SILVER_LEAF = ramp((0, (32, 52, 66)), (55, (62, 92, 106)), (95, (96, 132, 142)), (135, (138, 172, 176)), (175, (180, 206, 204)), (215, (216, 232, 228)), (255, (244, 250, 246)))
BLUE_LEAF = ramp((0, (24, 40, 64)), (55, (46, 74, 106)), (95, (72, 108, 142)), (135, (108, 146, 176)), (175, (150, 184, 206)), (215, (198, 220, 232)), (255, (238, 246, 250)))
STRAW = ramp((0, (54, 56, 74)), (60, (104, 106, 118)), (110, (152, 152, 154)), (150, (190, 188, 180)), (190, (216, 212, 200)), (225, (236, 232, 220)), (255, (252, 250, 242)))
SLATE = ((32, 40, 74), (66, 82, 134), (92, 112, 168), (128, 150, 202), (176, 196, 232), (224, 236, 252))
BOARD, BOARD_DARK, BOARD_LIGHT, WOOD_INK = (196, 186, 178, 255), (158, 146, 144, 255), (220, 212, 202, 255), (70, 64, 82, 255)


class Lake(Tinted):
    tints = {"grass": SAGE, "tarn_light": ramp((0, (176, 196, 208)), (255, (226, 236, 240))), "tarn_mid": ramp((0, (150, 176, 194)), (255, (206, 222, 232))), "tarn": ramp((0, (128, 158, 182)), (255, (188, 208, 222))),
             **{name: SILVER_LEAF for name in ("round", "round_dark", "small", "small_dark", "birch", "olive", "cloud", "pear", "large", "large_dark")},
             **{name: BLUE_LEAF for name in ("pine", "pine_broad", "pine_wide", "cone", "night", "oak", "oak_dark")}}


def pebbles():
    im = Image.new("RGBA", (64, 64), (222, 224, 224, 255))
    d = ImageDraw.Draw(im)
    for k in range(120):
        x, y = k * 37 % 64, k * 23 % 61 + (k // 7) % 3
        c = ((206, 210, 214), (236, 238, 236), (196, 202, 210), (214, 214, 212))[k % 4]
        d.rectangle((x, y, x + 1 + k % 2, y + 1), fill=c + (255,))
    return im


def spike(wide, tall, lean, seed):
    """One blue rock, as sharp as somebody's sense of humour."""
    rng = np.random.default_rng(seed)
    im = Image.new("RGBA", (wide + 2, tall + 2))
    d = ImageDraw.Draw(im)
    top = (wide / 2 + lean * wide * 0.2, 0)
    ridge = [top]
    for k in range(1, 5):
        ridge.append((top[0] + (wide * (0.5 + lean * 0.1) - top[0]) * k / 4 + rng.uniform(-0.08, 0.08) * wide, tall * k / 4))
    left = [(0, tall), (wide * 0.12, tall * 0.62), (wide * 0.26, tall * 0.34)]
    right = [(wide * 0.76, tall * 0.36), (wide * 0.9, tall * 0.66), (wide, tall)]
    d.polygon(ridge + left, fill=SLATE[3])
    d.polygon(ridge[::-1] + right, fill=SLATE[1])
    d.polygon([ridge[0], ridge[1], ridge[2], (wide * 0.34, tall * 0.42)], fill=SLATE[4])
    d.polygon([ridge[1], ridge[3], (wide * 0.72, tall * 0.7), (wide * 0.66, tall * 0.34)], fill=SLATE[2])
    d.polygon([(wide * 0.10, tall), (wide * 0.2, tall * 0.66), (wide * 0.34, tall)], fill=SLATE[2])
    d.line(ridge, fill=SLATE[4], width=1)
    d.line([ridge[0], (wide * 0.27, tall * 0.35)], fill=SLATE[5], width=1)
    d.line([*left[::-1]][::-1] + [top] + right, fill=SLATE[0], width=1)
    d.line((0, tall, wide, tall), fill=SLATE[0], width=1)
    return im


def mirror(t, im, cx, base, strength=0.42, deep=1.0):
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
    t.spawn, t.open = (VILLAGE_X, 70), []
    coarse = noise(t, 46, 15)
    t.fill("grass", 0, 0, LW, LH)
    silver_patches(t)
    isle = ellipse(t, *ISLE_AT)
    isle = rough(picture_of(isle), coarse, 6, 0.26)
    islets = np.zeros_like(isle)
    for x, y, a, b in ((1800, 620, 70, 36), (780, 520, 60, 34), (1240, 460, 44, 24), (820, 960, 54, 30), (1860, 920, 80, 40)):
        islets |= rough(picture_of(ellipse(t, x, y, a, b)), coarse, 5, 0.26)
    water = rough(picture_of(t.drawing(("shape", curve(SHORE)))), coarse, 9, 0.3) & ~isle & ~islets
    high = rocks.rough_shape(t, RANGE, 0.2, 9) & ~water
    way = t.drawing(*[("line", curve(points), wide) for points, wide in LAKE_WAYS]) | ellipse(t, ISLE_AT[0], ISLE_AT[1] + 4, 130, 78) | t.drawing(("box", 830, 752, 900, 794), ("box", 1130, 752, 1196, 794), ("box", 1000, 850, 1042, 900), ("box", 984, 640, 1026, 700))
    way |= ellipse(t, 1500, 1540, 76, 40) | ellipse(t, 560, 1540, 80, 38) | ellipse(t, 1840, 1260, 80, 40) | ellipse(t, 130, 630, 76, 30) | ellipse(t, 128, 1070, 76, 32) | ellipse(t, 900, 1540, 90, 26) | t.drawing(("line", [(800, 1400), (800, 1560), (900, 1550)], 44))
    way = way & ~water & ~high
    t.water = water
    shore(t, water, coarse)
    paint(t, way, pebbles(), rim=(132, 160, 162, 255), light=(242, 244, 242, 255))
    t.hard_later, t.grass = way, ~way & ~water & ~high & ~shift(water, 0, -10)
    t.phone = {"way": way, "water": water, "high": high, "decks": t.drawing(*[("box", *b) for b in (*DECKS, FERRY_DECK)])}
    range_of_spikes(t, high)
    boards(t)
    huts(t)
    stones(t)
    spike_meadow(t)
    carved(t)
    benches(t)
    afloat(t)
    warden(t)
    lake_ends(t)
    for x, y in LANTERNS:
        lake_lamp(t, x, y)
    growing(t)
    keep_clear(t, [LAKE_DEBUG_AT, *LAKE_PEOPLE.values()])
    lake_woods(t)
    lake_walls(t, high)
    marks(t, LAKE_MARKS, LAKE_PEOPLE)
    t.person("MR.DEBUG", *LAKE_DEBUG_AT)
    return t


def silver_patches(t):
    """Long grass that lies over one way, as if it had been brushed."""
    m = noise(t, 80, 41) + noise(t, 26, 42) * 0.5 > 0.42
    px = np.array(t.ground)
    ys, xs = np.nonzero(m)
    stroke = (xs + ys * 2) % 11 < 4
    px[ys[stroke], xs[stroke], :3] = np.clip(px[ys[stroke], xs[stroke], :3].astype(int) + np.array((16, 14, 16)), 0, 255)
    t.ground = Image.fromarray(px)


def shore(t, water, coarse):
    near = np.asarray(picture_of(water).filter(ImageFilter.GaussianBlur(18)), dtype=np.float32) / 255
    far = np.asarray(picture_of(water).filter(ImageFilter.GaussianBlur(48)), dtype=np.float32) / 255
    t.fill("tarn_light", 0, 0, t.w, t.h, picture_of(water))
    t.fill("tarn_mid", 0, 0, t.w, t.h, picture_of(water & (near + coarse * 0.05 > 0.86)))
    t.fill("tarn", 0, 0, t.w, t.h, picture_of(water & (far + coarse * 0.06 > 0.92)))
    px = np.array(t.ground)
    beach = np.zeros_like(water)
    for k in range(1, 9):
        beach |= shift(water, 0, k - 2) | shift(water, k, 0) | shift(water, -k, 0) | shift(water, 0, -k)
    beach &= ~water
    px[beach] = (214, 216, 212, 255)
    px[rocks.edge_of(beach | water)] = (140, 166, 164, 255)
    top = water & ~shift(water, 0, 9)
    px[top] = (138, 148, 160, 255)
    px[water & ~shift(water, 0, 4)] = (176, 180, 184, 255)
    px[water & shift(water, 0, 9) & ~shift(water, 0, 11)] = (240, 246, 248, 255)
    px[water & ~shift(water, 0, -2)] = (240, 246, 248, 255)
    t.ground = Image.fromarray(px)


def range_of_spikes(t, high):
    """The blue range: it comes down from the north and walks straight into the lake."""
    rng = np.random.default_rng(5)
    px = np.array(t.ground)
    px[high] = (92, 112, 168, 255)
    t.ground = Image.fromarray(px)
    rows = []
    for y in range(10, 470, 36):
        for x in range(1170, LW + 30, 50):
            u, v = x + rng.integers(-14, 14), y + rng.integers(-8, 8)
            if 0 <= v < LH and high[min(LH - 1, v), min(LW - 1, max(0, u))]:
                rows.append((v, u, int(rng.integers(52, 92)), int(rng.integers(90, 190))))
    for k, (x, y) in enumerate(((1700, 430), (1770, 470), (1650, 470), (1560, 420), (1840, 500), (1730, 540), (1900, 560), (1960, 640), (1620, 560), (1880, 680), (1790, 720), (1950, 780))):
        rows.append((y, x, 60 - k * 2, 150 - k * 8))
    foot = high & ~shift(high, 0, -1)
    for x in range(1196, LW, 27):
        ys = np.nonzero(foot[:, x])[0]
        if len(ys):
            rows.append((int(ys.max()) + int(rng.integers(0, 9)), x, int(rng.integers(38, 66)), int(rng.integers(44, 110))))
    rows.sort()
    t.spikes = [(x, y) for y, x, _, _ in rows[::3] + rows[-12:]]
    pieces = [(spike(w, h, float(rng.uniform(-0.9, 0.9)), 100 + i), x, y) for i, (y, x, w, h) in enumerate(rows)]
    for im, x, y in pieces:
        if t.water[max(0, y - 40):min(LH, y + 60), min(LW - 1, max(0, x))].any():
            mirror(t, im, x, y, 0.5)
    for im, x, y in pieces:
        t.build(im, x, y, depth=min(26, im.height // 3), inset=6, solid=True)
        t.take(x - im.width / 2, y - im.height, x + im.width / 2, y + 6)


def boards(t):
    """Driftwood boardwalks on short legs, silver from the weather, with their own reflection under them."""
    boxes = (*DECKS, FERRY_DECK)
    whole = np.zeros((LH, LW), dtype=bool)
    for x0, y0, x1, y1 in boxes:
        whole[y0:y1, x0:x1] = True
    px = np.array(t.ground)
    under = shift(whole, 0, 26) & ~whole & t.water
    px[under] = np.round(px[under] * 0.72 + np.array((112, 116, 134, 255)) * 0.28)
    face = shift(whole, 0, 10) & ~whole
    legs = shift(whole, 0, 20) & ~whole & t.water & (xs_of(whole) % 34 < 5)
    px[legs] = BOARD_DARK
    px[legs & (xs_of(whole) % 34 == 4)] = WOOD_INK
    px[face] = BOARD_DARK
    px[face & ~shift(whole, 0, 9)] = WOOD_INK
    for x0, y0, x1, y1 in boxes:
        down = y1 - y0 > x1 - x0
        part = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.uint8)
        yy, xx = np.indices(part.shape[:2])
        k = yy if down else xx
        part[:] = BOARD
        part[(k // 9 * 7 % 5) == 1] = BOARD_LIGHT
        part[(k // 9 * 7 % 5) == 3] = (186, 174, 168, 255)
        part[k % 9 == 8] = BOARD_DARK
        part[(k % 9 == 4) & ((xx if down else yy) % 38 < 2)] = BOARD_DARK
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
                for y in (y0 + 4, y1 + 3):
                    if not whole[y - 4, min(LW - 1, x + (14 if x > x0 + 5 else -14))]:
                        post(t, x, y)
        t.take(x0 - 4, y0 - 6, x1 + 4, y1 + 14)


def post(t, x, base):
    im = Image.new("RGBA", (9, 20))
    d = ImageDraw.Draw(im)
    d.rectangle((1, 1, 7, 19), fill=BOARD_DARK, outline=WOOD_INK)
    d.rectangle((0, 0, 8, 4), fill=BOARD_LIGHT, outline=WOOD_INK)
    d.rectangle((2, 9, 6, 11), fill=(232, 226, 206, 255))
    t.build(im, x, base, depth=6, inset=1)


def thatch(im):
    """Leaves gone grey in the weather, and wood the colour of driftwood with a blue door."""
    def change(c):
        if c[1] > c[0] and c[1] > c[2]:
            return STRAW(c)
        k = (c[0] * 3 + c[1] * 4 + c[2]) / 8
        return (k * 0.86 + 22, k * 0.84 + 22, k * 0.82 + 30)
    return recolour(im, change)


def hut(t, n, wide, cx, base, text=None, name=None):
    im = thatch(drawn(CASTAWAY, n, wide, colours=40))
    if t.water[min(LH - 1, base + 6), cx]:
        mirror(t, im, cx, base - 4)
    else:
        shadow(t, wide, cx, base)
    glow = np.zeros((im.height, im.width, 4), dtype=np.uint8)
    px = np.asarray(drawn(CASTAWAY, n, wide, colours=40)).astype(int)
    pane = (px[:, :, 3] > 200) & (px[:, :, 0] > 236) & (px[:, :, 1] > 214) & (px[:, :, 2] > 150)
    pane[:round(im.height * 0.42)] = False
    glow[pane] = (255, 226, 150, 255)
    t.build(im, cx, base, depth=round(im.height * 0.5), inset=5, glow=Image.fromarray(glow))
    t.take(cx - wide / 2 - 4, base - im.height, cx + wide / 2 + 4, base + 8)
    t.light(cx, base - 24, 1.9, 0.55)
    if name:
        t.read(name, text, cx, base, 60)


def huts(t):
    hut(t, 4, 138, 665, 700, "A hut for listening to the quiet. There's a queue. You can hear it from here.", "Quiet_Hut")
    hut(t, 2, 122, 1424, 560, "Somebody's holiday hut. The bell's got a sock on it.", "Holiday_Hut")
    hut(t, 1, 124, 1640, 706, "A tea stall. The kettle's not allowed to whistle, so it just looks at you.", "Tea_Stall")
    hut(t, 4, 126, 1390, 936)
    hut(t, 2, 112, 660, 1026)
    hut(t, 2, 120, 130, 600, "A hut on legs, forty steps from the water. They're optimists.", "Optimists")
    hut(t, 1, 118, 128, 1036)


def stones(t):
    """Three cut stones round a sphere that floats and glows, and has never once explained itself."""
    x, y = ISLE_AT[0], ISLE_AT[1]
    orb = drawn(VILLAGE, 7, 58)
    px = np.asarray(orb)
    d = ImageDraw.Draw(t.ground)
    for r, c in ((74, (196, 204, 210, 255)), (70, (232, 236, 238, 255)), (52, (196, 204, 210, 255)), (50, (218, 226, 230, 255))):
        d.ellipse((x - r, y - r * 0.6, x + r, y + r * 0.6), fill=c)
    halo = np.zeros(px.shape, dtype=np.uint8)
    halo[px[:, :, 3] > 200] = (176, 232, 255, 255)
    for n, dx, dy in ((4, -78, -26), (6, 78, -26), (8, 0, -52)):
        im = drawn(VILLAGE, n, 42)
        shadow(t, 42, x + dx, y + dy)
        t.build(im, x + dx, y + dy, depth=18, inset=4)
        t.take(x + dx - 24, y + dy - im.height, x + dx + 24, y + dy + 6)
    t.build(orb, x, y + 16, depth=24, inset=6, glow=Image.fromarray(halo))
    t.take(x - 60, y - 60, x + 60, y + 40)
    t.light(x, y - 8, 4.2, 0.9)
    t.read("Sphere", "Three old stones and a ball that floats. It's warm. People dry their socks on it.", x, y + 18, 60)


def spike_meadow(t):
    """Where the last of the range comes up through the grass, no higher than a dog."""
    rng = np.random.default_rng(9)
    for k, (x, y) in enumerate(((1700, 1440), (1756, 1470), (1640, 1470), (1810, 1420), (1860, 1480), (1720, 1520), (1790, 1540), (1610, 1560), (1900, 1390), (1930, 1540), (1660, 1590), (1850, 1590), (1420, 1470), (1590, 1470), (1390, 1600), (1530, 1610))):
        im = spike(int(rng.integers(26, 44)), int(rng.integers(34, 84)), float(rng.uniform(-0.8, 0.8)), 400 + k)
        shadow(t, im.width, x, y)
        t.build(im, x, y, depth=12, inset=4)
        t.take(x - 26, y - im.height, x + 26, y + 8)


def slate(im):
    return recolour(im, lambda c: (c[0] * 0.72 + 34, c[1] * 0.76 + 38, min(255, c[2] * 0.9 + 66)) if not (c[1] > c[0] and c[1] > c[2] + 24) else (c[1] * 0.72, c[1] * 0.92, c[1] * 0.86))


def carved(t):
    """The domes with patterns on, older than the village and much better at not talking."""
    for n, wide, x, base, depth in ((5, 118, 214, 236, 40), (5, 92, 640, 1580, 34), (1, 50, 470, 1590, 20)):
        im = slate(drawn("85_strange_places", n, wide))
        shadow(t, wide, x, base)
        t.build(im, x, base, depth=depth, inset=5)
        t.take(x - wide / 2 - 4, base - im.height, x + wide / 2 + 4, base + 8)
    t.read("Carved_Dome", "An old stone with a pattern on it. Some people see a face. Some people see the other people.", 214, 240, 90)
    prop(t, LAKE_THINGS, 7, 48, 1500, 1548, 20, lambda im: recolour(im, STRAW))
    t.read("Picnic", "A picnic table. Somebody's carved \"SHHH\" in it. It must have taken hours, and made a terrible noise.", 1500, 1550, 50)


def benches(t):
    for x, y in ((1840, 1234), (1090, 222), (560, 206), (330, 1296), (74, 1052)):
        t.thing(drawn(LAMPS, 8, 40), x, y, depth=12)
    t.read("Bench", "A bench with a view. The view's looking back. It doesn't mean anything by it.", 1840, 1236, 50)


def grey_boat(im, tone):
    return recolour(im, lambda c: tone if c[0] > c[1] + 70 and c[0] > 140 else (c[0] * 0.8 + 34, c[1] * 0.86 + 30, c[2] * 0.9 + 36))


def afloat(t):
    ferry = recolour(drawn(BOATS, 2, 112), lambda c: (c[0] * 0.36 + 10, c[1] * 0.7 + 74, min(255, c[2] * 0.8 + 104)) if c[0] > c[1] + 80 and c[0] > c[2] + 60 and c[1] < 100 else c)
    x, y = FERRY_AT
    mirror(t, ferry, x, y - 6)
    t.boat(ferry, x, y, "Moored_1")
    t.take(x - 60, y - ferry.height, x + 60, y + 10)
    for i, (n, wide, u, v, tone) in enumerate(((6, 38, 566, 860, (92, 122, 176)), (6, 38, 870, 1250, (150, 170, 190)), (6, 36, 1500, 900, (120, 104, 160)), (6, 36, 1120, 560, (92, 150, 160))), 2):
        im = grey_boat(drawn(BOATS, n, wide), tone)
        mirror(t, im, u, v - 4, 0.3, 0.5)
        t.boat(im, u, v, "Moored_%d" % i)
        t.take(u - 24, v - im.height, u + 24, v + 8)
    swan = recolour(drawn(LILIES, 10, 88), lambda c: c if c[0] > c[2] + 110 else (c[0] * 0.92 + 12, c[1] * 0.95 + 12, min(255, c[2] * 0.95 + 34)))
    mirror(t, swan, 1200, 940 - 4)
    t.boat(swan, 1200, 940, "Moored_6")


def warden(t):
    """The Lake Warden's post: a pole with marks on it, and a hut full of other people's oars."""
    hut(t, 3, 150, 900, 1524, "The Warden's hut. It's full of oars. There's a list of who's sorry.", "Oar_Hut")
    x, base = 902, 1300
    im = Image.new("RGBA", (12, 74))
    d = ImageDraw.Draw(im)
    d.rectangle((2, 0, 9, 73), fill=(248, 248, 244, 255), outline=INK)
    for k in range(8):
        d.rectangle((3, 4 + k * 9, 8 if k % 2 else 6, 6 + k * 9), fill=(66, 98, 164, 255) if k != 5 else (222, 92, 82, 255))
    mirror(t, im, x, base)
    t.build(im, x, base, depth=6, inset=1)
    t.read("Water_Mark", "It says how high the lake is. Same as yesterday. There's four hundred pages of yesterday.", 902, 1322, 50)


def lake_ends(t):
    t.fishing.append(("Fish_Up", 781, 1186, 34, 22))
    t.door("Holon_Village", VILLAGE_X, 8, "below", (72, 14))
    for x in (VILLAGE_X - 66, VILLAGE_X + 66):
        im = drawn(VILLAGE, 4, 34)
        shadow(t, 34, x, 92)
        t.build(im, x, 92, depth=16, inset=3)
        t.take(x - 20, 40, x + 20, 98)


LANTERNS = ((372, 250), (250, 420), (350, 640), (372, 800), (270, 920), (420, 1210), (610, 1356), (880, 1356), (1110, 1352), (1260, 1346), (1470, 1330), (1660, 1310), (690, 190), (900, 196), (1090, 200), (612, 800), (718, 800), (1312, 792), (1428, 792), (1574, 798), (1690, 798), (1580, 1032), (1700, 1032), (962, 1128), (1086, 1128), (952, 540), (1060, 540), (900, 850), (1120, 850), (1178, 1212), (1420, 1500), (520, 1490), (1790, 1230))


def lake_lamp(t, x, base):
    """Low lamps with a cool white light; anything taller was felt to be showing off."""
    im = recolour(drawn(LAMPS, 4, 17), lambda c: c if c[0] > c[2] + 24 else (c[0] * 0.86 + 12, c[1] * 0.9 + 16, min(255, c[2] * 0.96 + 26)))
    on_deck = t.decks[min(LH - 1, base - 3), x]
    if not on_deck and not t.free(x - 7, base - 10, x + 7, base + 2):
        return
    t.build(im, x, base, depth=9, inset=3, glow=glass(im))
    t.take(x - 9, base - 14, x + 9, base + 4)
    t.light(x, base - 20, 2.2, 0.6)


def growing(t):
    """Reeds all along the edge, irises, and lilies that keep themselves to themselves."""
    reed = [recolour(drawn(LILIES, n, w), silver_reed) for n, w in ((4, 40), (6, 36), (4, 32), (6, 44), (5, 38))]
    lily = [recolour(drawn(sheet, n, w), lambda c: c if min(c) > 170 or c[0] > 220 else (c[1] * 0.62, c[1] * 0.92, c[1] * 0.84)) for sheet, n, w in ((LILIES, 2, 34), (LILIES, 1, 30), (SWAMP, 6, 42), (SWAMP, 9, 26), (LILIES, 2, 26))]
    edge = t.water & ~shift(t.water, 0, -12) | t.water & (~shift(t.water, 12, 0) | ~shift(t.water, -12, 0))
    ys, xs = np.nonzero(edge)
    order = t.rng.sample(range(len(ys)), min(len(ys), 5000))
    spots, marshy = [], lambda x, y: x < 700 and y > 900 or x > 1500 and y > 1000 or y > 1240 and x > 1420
    for i in order:
        x, y = int(xs[i]), int(ys[i])
        room = 20 if marshy(x, y) else 46
        if len(spots) < 150 and t.free(x - 14, y - 16, x + 14, y + 8) and all(abs(x - u) > room or abs(y - v) > room * 0.6 for u, v in spots) and x < LW - 16:
            spots.append((x, y))
    for x, y in sorted(spots, key=lambda s: s[1]):
        im = reed[t.rng.randrange(5)]
        mirror(t, im, x, y + 2, 0.3, 0.7)
        t.build(im, x, y + 4, depth=8, inset=6, solid=False)
        t.take(x - 12, y - 12, x + 12, y + 6)
    inside = t.water & shift(t.water, 0, 60) & shift(t.water, 0, -30) & shift(t.water, 40, 0) & shift(t.water, -40, 0)
    ys, xs = np.nonzero(inside)
    placed = 0
    for i in t.rng.sample(range(len(ys)), 1400):
        x, y = int(xs[i]), int(ys[i])
        if placed < 70 and noise_at(t, x, y) and t.free(x - 24, y - 22, x + 24, y + 6):
            im = lily[t.rng.randrange(5)]
            t.ground.alpha_composite(im, (x - im.width // 2, y - im.height))
            t.take(x - 20, y - 18, x + 20, y + 4)
            placed += 1
    d = ImageDraw.Draw(t.ground)
    for _ in range(110):
        x, y = t.rng.randint(30, LW - 30), t.rng.randint(120, LH - 30)
        c = ((255, 255, 255), (206, 196, 240), (244, 240, 206))[t.rng.randrange(3)]
        for _ in range(6):
            u, v = x + round(t.rng.gauss(0, 16)), y + round(t.rng.gauss(0, 9))
            if 4 < u < LW - 8 and 4 < v < LH - 8 and t.green(u - 3, v - 3, u + 5, v + 5) and t.free(u - 3, v - 3, u + 5, v + 5):
                d.rectangle((u - 1, v, u + 2, v + 1), fill=c + (255,))
                d.rectangle((u, v - 1, u + 1, v + 2), fill=c + (255,))
                d.point((u, v), fill=(236, 200, 110, 255))


def silver_reed(c):
    if c[0] > c[1] + 20 and c[2] > c[1]:
        return c
    if c[0] > c[1] * 1.25:
        return (c[0] * 0.8 + 20, c[1] * 0.84 + 24, c[2] * 0.9 + 40)
    k = max(c)
    return (k * 0.84 + 6, k * 0.98 + 10, k * 0.86 + 22)


def noise_at(t, x, y):
    if not hasattr(t, "lily_places"):
        t.lily_places = noise(t, 70, 77) > 0.12
    return bool(t.lily_places[y, x])


def lake_woods(t):
    silver, blue = ("round", "small", "small_dark", "birch", "olive", "pear", "large"), ("pine", "pine_broad", "pine_wide", "cone")
    whole = t.grass
    ys, xs = np.indices((LH, LW))
    edge = (ys < 130) & (xs < 1190) | (xs < 72) | (xs < 240) & (ys < 480) | (ys > 1530) & (xs < 1380) | (xs < 260) & (ys > 1150) | (ys > 1440) & (xs < 440) | (ys > LH - 50) | (xs > LW - 60) & (ys > 1160)
    t.grass = t.thicket = whole & edge
    for _ in range(3):
        t.grow(("large", "large_dark", *blue), 14, 40, LW - 14, LH + 20, 60, 44, 0.6, keep=20, loose=16, tall=40)
    for _ in range(8):
        t.grow(silver + blue, 14, 40, LW - 14, LH + 20, 36, 28, 0.84, keep=15, loose=13, tall=34)
    t.grass = whole
    for _ in range(2):
        t.grow(("small", "birch", "pine", "cone", "olive"), 60, 130, LW - 60, 1530, 90, 70, 0.4, keep=22, loose=20, tall=50)


def lake_walls(t, high):
    ys, xs = np.indices((LH, LW))
    shut = (t.phone["water"] | high) & ~t.decks
    shut |= (ys < 60) & (abs(xs - VILLAGE_X) > 44) | (xs < 16) | (xs > LW - 16) | (ys > LH - 20)
    inner = t.decks & shift(t.decks, 6, 0) & shift(t.decks, -6, 0) & shift(t.decks, 0, 4) & shift(t.decks, 0, -4)
    land = ~t.phone["water"] & ~high
    shut &= ~(inner | land & t.decks)
    ends = t.decks & (shift(land, 0, 14) | shift(land, 0, -14) | shift(land, 14, 0) | shift(land, -14, 0))
    shut &= ~(ends & (shift(t.decks, 6, 0) & shift(t.decks, -6, 0) | shift(t.decks, 0, 6) & shift(t.decks, 0, -6)))
    t.block(picture_of(shut), 8)


LAKE_MARKS = {"Arrive": (404, 214), "Boat_Arrival": (1161, 1262), "Ferry": (1161, 1226), "Ferry_Shore": (1161, 1372), "Pole": (936, 1372), "Isle": (1010, 836), "Boss": (940, 1384), "Water_Post": (980, 1384), "West_Deck": (665, 770), "South_Deck": (1022, 1090), "East_Deck": (1640, 1000),
              "Tea": (1640, 770), "North_Deck": (1004, 510), "Meadow": (1720, 1350), "Village_Road": (400, 200)}
LAKE_PEOPLE = {"Spot_%d" % i: at for i, at in enumerate((
    (560, 220), (800, 226), (1090, 240), (330, 330), (290, 540), (200, 580), (320, 700), (330, 960), (176, 1076), (400, 1250), (560, 1392), (690, 1396),    # the shore from the road to the hut
    (630, 780), (700, 780), (966, 508), (1044, 508), (900, 800), (1120, 800), (1330, 770), (1410, 770), (1400, 620), (1450, 620), (1600, 770), (1670, 766),           # the water
    (1600, 1010), (1680, 1010), (1360, 1010), (1420, 1010), (980, 1100), (1070, 1100), (620, 1070), (700, 1070), (780, 1240),
    (1100, 1390), (1390, 1390), (1560, 1360), (1720, 1330), (1840, 1260), (1450, 1550), (1550, 1550), (560, 1540), (500, 1524), (1330, 1530)), 1)}


MAPS = {"Holon_Village": village, "Holon_Lab": lab, "Holon_Guest_House": guest_house, "Holon_Card_Shop": card_shop, "Holon_Lake": lake}
