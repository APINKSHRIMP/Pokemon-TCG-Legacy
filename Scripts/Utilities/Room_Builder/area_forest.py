"""Holon's Mirage Forest: a dim wood of giant trees, where the light comes down green and gold and nobody ever sees far. Its
glades hang round the Power Tree like beads on a string; every path leads round to another one, so nobody is ever really lost.
Along the bottom an old landing strip is cut straight through the trees, with the plane at its western end; in the north-east the
grass turns pink, and that's Holon.
"""
import json
import math
import os

import numpy as np
from PIL import ImageDraw, ImageFilter

import map_southern_island as isl
import rocks
from city_kit import City, curve, noise, picture_of, shift
from city_kit import drawn as cut
from map_ex_hub import INK, ellipse
from map_goldridge import DIRT, cover, rails
from map_silver_lake import rough
from room_kit import PROJECT, Image
from town_kit import first_tiles, recolour, soften

W, H = 1920, 1888
OLD, GIANT, STRANGE, FAIRY, LAMPS, WOOD = "24_holon_forest", "84_giant_forest", "85_strange_places", "260_fairy_ring", "262_forest_lamps", "261_old_trees"
CAPS, CAPS_LIT, SWAMP, LILIES, RAILS, LAKE_TREES = "258_glow_mushrooms", "259_glow_mushrooms_lit", "218_swamp", "276_lilies", "254_rails_long", "274_lake_trees"
SHADE = (20, 26, 40, 96)
CROWN = (960, 800)                      # the middle of the path round the Power Tree
RING = (306, 212, 232, 146)             # its outer and inner half width and height
STRIP = (96, 1672, 1824, 1744)          # the landing strip, and the wider place at its end where a plane can turn
TURNING = ((96, 1672), (108, 1658), (330, 1658), (378, 1672), (378, 1744), (330, 1758), (108, 1758), (96, 1744))
VERGE = (1612, 1782)                    # the grass that's kept short on both sides of it, from one edge of the map to the other
PLANE = (140, 1633)                     # its left top corner, with its wheels on the middle of the strip; League_Plane.gd draws it
# middle and half width and height of every glade
GLADES = {"map": (470, 1474, 116, 62), "stump": (960, 1312, 214, 120), "stones": (322, 900, 182, 116), "mud": (410, 520, 206, 108), "cave": (930, 330, 168, 88),
          "nearly": (1540, 330, 172, 94), "pool": (1590, 800, 206, 134), "rail": (1500, 1330, 244, 112)}
WAYS = ([(560, 1650), (556, 1560), (556, 1440)], [(556, 1440), (690, 1444), (770, 1410), (820, 1340)], [(556, 1440), (560, 1330), (530, 1220), (400, 1120), (330, 1000)],
        [(960, 990), (950, 1100), (950, 1196), (850, 1240), (820, 1340)], [(820, 1340), (850, 1404), (960, 1424), (1070, 1404), (1170, 1330)], [(1170, 1330), (1240, 1350), (1330, 1350), (1400, 1392), (1520, 1400), (1636, 1384)],
        [(1450, 1400), (1430, 1480), (1460, 1570), (1450, 1650)], [(500, 880), (600, 850), (690, 830)], [(330, 1000), (322, 910), (500, 880)], [(322, 910), (262, 850), (244, 760), (268, 660), (340, 604), (440, 600), (540, 552), (620, 470), (700, 420)],
        [(700, 420), (790, 356), (930, 352), (1090, 336)], [(770, 660), (700, 580), (590, 510)], [(970, 610), (930, 520), (940, 400), (930, 352)], [(1090, 336), (1190, 370), (1290, 356), (1440, 396), (1560, 392), (1680, 336)],
        [(1230, 790), (1330, 830), (1400, 820), (1500, 846), (1590, 838)], [(1400, 820), (1390, 660), (1460, 540), (1500, 450), (1480, 400)], [(1500, 846), (1580, 920), (1640, 1050), (1640, 1200), (1610, 1290), (1636, 1384)])
WAY_OUT = [(1680, 336), (1760, 350), (1840, 328), (1960, 330)]
TRACK = [(1960, 1300), (1780, 1290), (1640, 1326), (1500, 1340), (1330, 1336)]
POND = [(1640, 760), (1690, 700), (1790, 690), (1850, 750), (1846, 850), (1770, 906), (1680, 890), (1636, 830)]
MUD = (374, 512, 122, 54)
PUDDLE = (370, 504, 40, 17)
VIOLET, AMBER = (206, 140, 255, 255), (255, 220, 130, 255)
PINK_FROM = 1738                        # from here on the green goes out of the grass
LEAVES = ((226, 182, 70, 255), (196, 146, 52, 255), (160, 170, 64, 255))


def leafy(change):
    """Another colour for what is green on a tree; its trunk only gets darker."""
    return lambda c: change(c) if c[1] > c[0] * 1.02 or c[1] > c[2] * 1.5 and c[1] > c[0] * 0.86 and c[1] > 100 else (c[0] * 0.72, c[1] * 0.70, c[2] * 0.74)


DEEP = leafy(lambda c: (c[0] * 0.50, c[1] * 0.68, c[2] * 0.84 + 8))
MIDDLE = leafy(lambda c: (c[0] * 0.78, c[1] * 0.86, c[2] * 0.8))
GOLDEN = leafy(lambda c: (c[1] * 0.94 + 8, c[1] * 0.78 + 4, c[2] * 0.62))
DARK, UNDER, MOSS, GOLD_LIT = (lambda c: (c[0] * 0.34, c[1] * 0.44, c[2] * 0.42)), (lambda c: (c[0] * 0.50, c[1] * 0.60, c[2] * 0.50)), (lambda c: (c[0] * 0.80, c[1] * 0.76, c[2] * 0.66)), (lambda c: (min(255, c[0] * 1.12 + 22), c[1] * 0.88 + 6, c[2] * 0.66))
PINK = leafy(lambda c: (min(255, c[1] * 0.92 + 52), c[1] * 0.60 + 22, c[1] * 0.74 + 48))
EARTH = recolour(DIRT, lambda c: (c[0] * 0.66, c[1] * 0.62, c[2] * 0.52))
CONCRETE, SEAM, WORN = (124, 130, 112, 255), (92, 98, 82, 255), (196, 196, 168, 255)
# what grows in the wood, big ones first: sheet, number, width
KINDS = [(GIANT, 1, 156), (GIANT, 5, 150), (GIANT, 3, 158), (GIANT, 2, 150), (GIANT, 6, 134), (GIANT, 4, 150), (OLD, 7, 112), (LAKE_TREES, 1, 98), (LAKE_TREES, 6, 104), (LAKE_TREES, 2, 88), (LAKE_TREES, 5, 80), (LAKE_TREES, 4, 66), (LAKE_TREES, 8, 60)]
_trees, _fine = {}, {}
OUTLINE = 66                            # as dark as a drawn line
PINK_FROM_TOP, PINK_TO = 214, 440       # above and below these rows everything is green


def drawn(sheet, n, wide):
    """A piece from a sheet with a line one pixel thin round it, as the real tiles have. Dark hollows stay dark."""
    if (sheet, n, wide) not in _fine:
        px = np.asarray(cut(sheet, n, wide)).copy()
        body = np.pad(px[..., 3] > 0, 4)
        dark = body & (np.pad(px[..., :3].max(axis=2), 4) < OUTLINE)
        near = [(a, b) for a in (-1, 0, 1) for b in (-1, 0, 1)]
        hollow = dark.copy()
        for grow in (False, False, True, True, True):
            around = [shift(hollow, a, b) for a, b in near]
            hollow = np.any(around, axis=0) if grow else np.all(around, axis=0)
        rim = body & ~np.all([shift(body, a, b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))], axis=0)
        inside = body & ~np.all([shift(body, a, b) for a in (-3, 0, 3) for b in (-3, 0, 3)], axis=0)
        loose = (dark & inside & ~rim & ~(hollow & dark))[4:-4, 4:-4]
        good = (body & ~dark)[4:-4, 4:-4]
        for y, x in np.argwhere(loose):
            y0, x0 = max(0, y - 4), max(0, x - 4)
            found = np.argwhere(good[y0:y + 5, x0:x + 5])
            if len(found):
                v, u = found[np.argmin(((found - (y - y0, x - x0)) ** 2).sum(axis=1))]
                px[y, x, :3] = px[y0 + v, x0 + u, :3] * 0.82
        _fine[sheet, n, wide] = Image.fromarray(px)
    return _fine[sheet, n, wide].copy()


def tree_art(kind, tint):
    if (kind, tint) not in _trees:
        _trees[kind, tint] = recolour(drawn(*KINDS[kind]), {"deep": DEEP, "middle": MIDDLE, "golden": GOLDEN, "pink": PINK}[tint])
    return _trees[kind, tint]


class Forest(City):
    """Everything that stands is put up at the end, from the back to the front: crowns of giant trees hang over one another."""
    def start(self):
        super().start()
        self.later = []

    def stand(self, im, cx, base, depth=None, solid=True, glow=None, inset=4, shadow=True):
        self.later.append((base, len(self.later), im, round(cx), depth or max(8, round(im.height * 0.4)), solid, glow, inset, shadow))
        self.take(cx - im.width / 2, base - im.height, cx + im.width / 2, base + 4)

    def put_up(self):
        for base, _, im, cx, depth, solid, glow, inset, shadow in sorted(self.later, key=lambda f: f[:2]):
            if shadow:
                shade = Image.new("RGBA", (im.width, 14))
                ImageDraw.Draw(shade).ellipse((im.width * 0.12, 0, im.width * 0.9, 12), fill=SHADE)
                self.ground.paste(Image.alpha_composite(self.ground.crop((round(cx - im.width / 2), base - 8, round(cx - im.width / 2) + im.width, base + 6)), shade), (round(cx - im.width / 2), base - 8))
            self.stamp(im, cx, base, depth, solid, glow, inset)

    def stamp(self, im, cx, base, depth, solid, glow, inset):
        """build() for things that may hang over the edge of the map, hiding the glow of what is behind them."""
        x, y = round(cx - im.width / 2), base - im.height
        left, top = max(0, -x), max(0, -y)
        right, foot = min(im.width, self.w - x), min(im.height, self.h - y)
        line = min(foot, im.height - depth)
        body = im.getchannel("A").point(lambda v: 255 * (v > 0))
        glow = glow or Image.new("RGBA", im.size)
        for low, high, onto, shine in ((top, line, self.over, self.glow_over), (line, foot, self.ground, self.glow_ground)):
            if high <= low or right <= left:
                continue
            box, at = (left, low, right, high), (x + left, y + low)
            onto.alpha_composite(im.crop(box), at)
            for behind in (self.glow_ground, self.glow_over):
                behind.paste((0, 0, 0, 0), at, body.crop(box))
            shine.alpha_composite(glow.crop(box), at)
        if solid:
            wide = im.getbbox()
            self.solid(x + wide[0] + inset, base - depth, wide[2] - wide[0] - 2 * inset, max(4, depth - 6))


# -- what shines ------------------------------------------------------------------------------------------
def lit_up(day, night):
    """The night copy's own light: every pixel of it that isn't the day's."""
    a, b = np.asarray(day).astype(int), np.asarray(night.resize(day.size, Image.NEAREST)).astype(int)
    on = (a[..., 3] > 200) & (b[..., 3] > 200) & (b[..., 0] > 190) & (b[..., 1] > 130) & (np.abs(a[..., :3] - b[..., :3]).sum(axis=2) > 60)
    out = np.zeros(b.shape, dtype=np.uint8)
    out[on] = b[on]
    return Image.fromarray(out)


def coloured(im, test, colour=None):
    """Whatever `test` (r, g, b as arrays) says yes to shines, in `colour` or its own."""
    px = np.asarray(im).astype(int)
    on = (px[..., 3] > 200) & test(px[..., 0], px[..., 1], px[..., 2])
    out = np.zeros(px.shape, dtype=np.uint8)
    out[on] = colour or px[on]
    return Image.fromarray(out)


def lamplit(im, test, colour):
    """A dark way in with a lamp on the floor behind it: bright at the bottom, dark at the top."""
    px = np.asarray(coloured(im, test, colour)).astype(float)
    rows = np.nonzero(px[..., 3].any(axis=1))[0]
    px[..., :3] *= np.interp(np.arange(im.height), (rows[0], rows[-1]), (0.16, 0.86))[:, None, None]
    return Image.fromarray(px.round().astype(np.uint8))


def carved(im, inner=7):
    """The marks cut into a stone: the dark lines that aren't its outline."""
    px = np.asarray(im).astype(int)
    body, inside = px[..., 3] > 200, px[..., 3] > 200
    for _ in range(inner):
        inside = inside & shift(inside, 1, 0) & shift(inside, -1, 0) & shift(inside, 0, 1) & shift(inside, 0, -1)
    ys, xs = np.indices(body.shape)
    dark = inside & (px[..., :3].max(axis=2) < 84) & (px[..., 1] <= px[..., 0] + 6) & (ys < im.height * 0.86)
    loose, marks = {(int(x), int(y)) for y, x in np.argwhere(dark)}, np.zeros_like(dark)
    while loose:
        found, group = [loose.pop()], []
        while found:
            x, y = found.pop()
            group.append((x, y))
            near = {(x + a, y + b) for a in (-1, 0, 1) for b in (-1, 0, 1)} & loose
            loose -= near
            found += near
        if len(group) >= max(14, im.width // 4):
            for x, y in group:
                marks[y, x] = True
    out = np.zeros(px.shape, dtype=np.uint8)
    out[marks] = VIOLET
    return Image.fromarray(out)


def lantern(t, x, base):
    """A mossy lantern of stone."""
    im, night = drawn(LAMPS, 4, 17), drawn(LAMPS, 8, 17)
    t.stand(im, x, base, depth=8, glow=lit_up(im, night), inset=3)
    t.light(x, base - 11, 2.8, 0.95)


def mushrooms(t, *spots):
    """n: 2, 6, 10 are green, 3 and 7 golden. They have no lamp of their own: Holon_Mirage_Forest.gd lets them breathe."""
    for n, wide, x, base in spots:
        day, night = drawn(CAPS, n, wide), drawn(CAPS_LIT, n, wide)
        px = np.asarray(night).astype(int)
        cap = (px[..., 3] > 200) & (np.arange(px.shape[0])[:, None] < px.shape[0] * 0.66)
        shine = np.zeros(px.shape, dtype=np.uint8)
        shine[cap] = np.round(px[cap] * (0.86, 0.86, 0.86, 1))
        t.stand(day, x, base, depth=max(7, round(day.height * 0.34)), glow=Image.fromarray(shine), inset=wide // 4)
        t.glows.append((x, round(base - day.height * 0.6), wide * 3, "gold" if n in (3, 7) else "green"))


def low(t, sheet, n, wide, x, base, tint=None, solid=False):
    """Ferns, bushes and roots."""
    im = drawn(sheet, n, wide)
    t.stand(recolour(im, tint) if tint else im, x, base, depth=max(6, round(im.height * 0.5)), solid=solid, shadow=False)


# -- the ground -------------------------------------------------------------------------------------------
def forest():
    t = Forest("Holon_Mirage_Forest", W // 16, H // 16, seed=12)
    t.start()
    t.spawn, t.glows = (540, 1708), []
    coarse, fine = noise(t, 46, 5), noise(t, 13, 3)
    ys, xs = np.indices((H, W))
    glades = np.zeros((H, W), dtype=bool)
    for x, y, a, b in GLADES.values():
        glades |= isl.blob(t, [(x + a * math.cos(k), y + b * math.sin(k)) for k in np.linspace(0, 6.28, 26)], coarse, 9, 0.3)
    x, y, a, b, c, d = *CROWN, *RING
    verge = noise(t, 24, 21) * 9
    glades |= (ys > VERGE[0] + verge) & (ys < VERGE[1] + verge)
    ring = ellipse(t, x, y, a, b) & ~ellipse(t, x, y, c, d)
    path = rough(picture_of(ring), coarse + fine * 0.5, 9, 0.24) | rough(picture_of(t.drawing(*[("line", curve(p), 54) for p in WAYS + (WAY_OUT,)])), fine, 5, 0.26)
    island = ellipse(t, x, y, c + 8, d + 8)
    t.open_ground = glades | path
    pond = isl.blob(t, POND, coarse, 16, 0.24)
    t.pond = pond
    near = isl.away((t.open_ground | island)[::4, ::4], 14).repeat(4, 0).repeat(4, 1) * 4 + noise(t, 20, 9) * 8
    turf(t, np.ones((H, W), dtype=bool), DARK)
    dots = (np.indices((H, W)).sum(0) // 2) % 2 == 0
    lawn = glades | island | (near < 9)
    turf(t, (near < 34) | (near < 42) & dots, UNDER)
    turf(t, lawn, MOSS)
    turf(t, sunlit(t, glades | island, dots), GOLD_LIT)
    paint_path(t, path)
    pink_grass(t, coarse, xs)
    mud_bath(t, coarse)
    water(t, pond)
    strip = landing_strip(t)
    fallen_leaves(t, near)
    t.way = path
    t.phone = {"open": t.open_ground | island, "path": path, "pond": pond, "mud": t.mud, "strip": strip, "pink": t.pink}
    railway(t)
    power_tree(t)
    landing(t)
    stump(t)
    stones(t)
    hollow(t)
    cave(t)
    nearly(t)
    pool(t)
    dressing(t)
    woods(t)
    t.put_up()
    walls(t)
    marks(t)
    glows(t)
    t.person("MR.DEBUG", 60, 1756)
    return t


def turf(t, where, colours):
    first, places = first_tiles()
    x, y, w, h = places["jungle"]
    cover(t, where, recolour(first.crop((x * 16, y * 16, (x + w) * 16, (y + h) * 16)), colours))


def sunlit(t, where, dots):
    """Where the light comes through the leaves."""
    grain = noise(t, 58, 31) + noise(t, 21, 32) * 0.4
    level = np.quantile(grain[where], 0.62)
    return where & ((grain > level + 0.05) | (grain > level - 0.05) & dots)


def paint_path(t, mask):
    px, earth = np.array(t.ground), np.array(t.pattern(soften(EARTH, 0.3), W, H))
    px[mask] = earth[mask]
    inner = mask & ~(shift(mask, 3, 0) & shift(mask, -3, 0) & shift(mask, 0, 3) & shift(mask, 0, -3))
    px[inner] = (150, 122, 74, 255)
    px[rocks.edge_of(mask)] = (74, 66, 44, 255)
    t.ground = Image.fromarray(px)


def pink_grass(t, coarse, xs):
    """Holon begins: a blade at a time, then all of it."""
    ys = np.arange(H)[:, None]
    far = (xs - PINK_FROM + coarse * 60 + noise(t, 12, 41) * 40) / 100
    grain = np.random.default_rng(4).random((H // 2, W // 2)).repeat(2, 0).repeat(2, 1)
    t.pink = (grain < far) & (ys > PINK_FROM_TOP - 60) & (ys < PINK_TO)
    px = np.array(t.ground)
    dyed = np.array(recolour(t.ground, lambda c: (min(255, c[1] * 0.74 + 94), c[1] * 0.52 + 44, c[1] * 0.58 + 74) if c[1] > c[0] else (min(255, c[0] * 0.9 + 60), c[1] * 0.8 + 34, c[2] * 0.7 + 72)))
    px[t.pink] = dyed[t.pink]
    t.ground = Image.fromarray(px)


def mud_bath(t, coarse):
    """Soft mud with a puddle in it, and somebody's been round and round it in the night."""
    x, y, a, b = MUD
    t.mud = rough(picture_of(ellipse(t, x, y, a, b)), coarse, 7, 0.3)
    puddle = rough(picture_of(ellipse(t, *PUDDLE)), noise(t, 13, 46), 4, 0.2)
    px = np.array(t.ground)
    px[t.mud] = (92, 72, 50, 255)
    px[t.mud & (noise(t, 14, 44) > 0.35)] = (80, 62, 44, 255)
    px[rocks.edge_of(t.mud)] = (58, 48, 34, 255)
    px[shift(rocks.edge_of(t.mud), 0, 1) & t.mud] = (124, 100, 68, 255)
    footprints(px)
    px[puddle] = (74, 92, 82, 255)
    px[puddle & ~shift(puddle, 0, 4)] = (50, 60, 54, 255)
    px[rocks.edge_of(puddle)] = (52, 42, 30, 255)
    u, v, c, _ = PUDDLE
    for dx, dy, wide in ((-14, -4, 12), (6, 5, 16), (-22, 4, 6)):
        px[v + dy, u + dx:u + dx + wide] = (150, 170, 148, 255)
    t.ground = Image.fromarray(px)


def footprints(px):
    x, y, a, b = PUDDLE
    steps = [(x + (a + 24) * math.cos(k), y + (b + 16) * math.sin(k)) for k in np.linspace(0.5, 6.6, 28)] + [(x + a + 24 + i * 12, y + 6 - i) for i in range(1, 6)]
    for i, (u, v) in enumerate(steps):
        u, v = round(u), round(v) + (2 if i % 2 else -2)
        px[v:v + 3, u:u + 5] = (54, 42, 30, 255)
        px[v + 3, u:u + 5] = (124, 100, 68, 255)


def water(t, mask):
    """The dark water of the pool, with a ring of stones no higher than a knee."""
    t.fill("tarn", 0, 0, W, H, picture_of(mask))
    px = np.array(t.ground)
    px[mask & ~shift(mask, 0, 6)] = (28, 92, 104, 255)
    px[mask & shift(mask, 0, 6) & ~shift(mask, 0, 7)] = (150, 208, 206, 255)
    t.ground = Image.fromarray(px)
    ys, xs = np.nonzero(rocks.edge_of(mask))
    order, spots = np.argsort(np.arctan2(ys - ys.mean(), xs - xs.mean())), []
    for x, y in ((int(xs[i]), int(ys[i])) for i in order):
        if not spots or math.hypot(x - spots[-1][0], (y - spots[-1][1]) * 1.3) > 15:
            spots.append((x, y))
    for x, y in sorted(spots, key=lambda at: at[1]):
        n, wide = t.rng.choice(((5, 21), (6, 18), (5, 19), (6, 20)))
        im = drawn("10_rock_pools", n, wide)
        t.ground.alpha_composite(im, (x - wide // 2, y - im.height // 2))


def landing_strip(t):
    """Old concrete, long and straight, with moss in every crack. Clear at both ends."""
    x0, y0, x1, y1 = STRIP
    t.hard = strip = t.drawing(("box", *STRIP), ("shape", TURNING))
    ys, xs = np.indices((H, W))
    px = np.array(t.ground)
    grain, patches = noise(t, 9, 51), noise(t, 38, 52)
    px[strip] = CONCRETE
    px[strip & (patches > 0.5)] = (116, 123, 104, 255)
    px[strip & (grain > 0.9)] = (134, 140, 121, 255)
    seams = strip & (((xs - x0) % 72 == 0) | ((ys - y0) % 36 == 0))
    px[seams] = SEAM
    moss = strip & ((patches + grain * 0.5 > 1.05) | (np.minimum((xs - x0) % 72, (ys - y0) % 36) < 3) & (patches + grain > 0.75))
    px[moss] = (98, 126, 62, 255)
    middle = (y0 + y1) // 2
    painted = np.zeros((H, W), dtype=bool)
    for x in range(TURNING[3][0] + 60, x1 - 130, 84):
        painted[middle - 2:middle + 2, x:x + 40] = True
    for y in range(y0 + 8, y1 - 8, 12):
        painted[y:y + 5, x1 - 78:x1 - 22] = True
    px[painted & (grain < 0.55)] = WORN
    px[rocks.edge_of(strip)] = (68, 74, 58, 255)
    px[shift(rocks.edge_of(strip), 0, 1) & strip] = (150, 156, 134, 255)
    under = shift(strip, 0, 3) & ~strip
    px[under] = (62, 92, 44, 255)
    t.ground = Image.fromarray(px)
    return strip


def fallen_leaves(t, near):
    d = ImageDraw.Draw(t.ground)
    for _ in range(3000):
        x, y = t.rng.randint(4, W - 6), t.rng.randint(4, H - 4)
        if near[y, x] < 30 and not t.mud[y, x] and not t.hard[y, x] and not t.pond[y, x] and not t.pink[y, x]:
            d.rectangle((x, y, x + 1 + (x % 2), y + (y % 2)), fill=LEAVES[(x + y) % 3])


# -- the places -------------------------------------------------------------------------------------------
def power_tree(t):
    """The oldest tree in the wood, with lamps that grew on it."""
    x, y = CROWN
    im = recolour(drawn(OLD, 1, 372), leafy(lambda c: (c[0] * 0.98 + 10, c[1] * 1.02, c[2] * 0.66)))
    glow = Image.new("RGBA", im.size)
    pod, shining = drawn(LAMPS, 3, 20), drawn(LAMPS, 7, 20)
    for u, v in ((62, 142), (112, 166), (252, 168), (306, 144), (90, 86), (164, 112), (222, 104), (284, 84), (186, 52)):
        im.alpha_composite(pod, (u, v))
        glow.alpha_composite(lit_up(pod, shining), (u, v))
    t.stand(im, x, y + 78, depth=44, glow=glow, inset=110, shadow=False)
    t.solid(x - 176, y - 128, 352, 170)
    t.light(x, y + 60, 3.4, 0.6)
    t.light(x, y - 90, 4.0, 0.5)
    t.read("Power_Tree", "The Power Tree. If you've dropped any Energy, it hands it back. It's never once asked where you found it.", x, y + 80, 120)
    for n, wide, u, v in ((8, 66, -150, 92), (9, 56, 156, 86), (10, 34, 92, 108)):
        low(t, GIANT, n, wide, x + u, y + v, MIDDLE)
    for u, v in ((-316, -110), (316, -110), (-300, 146), (300, 146)):
        lantern(t, x + u, y + v)
    mushrooms(t, (7, 30, x - 108, y + 104), (3, 18, x - 84, y + 112), (6, 24, x + 122, y + 116), (2, 15, x + 142, y + 108), (3, 17, x - 200, y + 34), (2, 15, x + 204, y + 26))
    for n, u, v in ((10, -176, 66), (9, 184, 62), (11, 30, 122), (12, -30, 126)):
        low(t, FAIRY, n, 26, x + u, y + v)


def landing(t):
    """The end of the strip with the blue plane, the cloakroom in a hollow tree, and the packs on a table."""
    x, y = PLANE
    t.take(0, y - 10, x + 180, VERGE[1])
    t.solid(x + 3, y + 47, 160, 14)
    t.solid(x + 56, y + 59, 37, 20)
    t.solid(x + 70, y + 75, 30, 8)
    t.solid(x + 30, y + 59, 24, 15)
    t.read("Plane", "The blue plane. There's a branch in the left engine, with a nest on it, and somebody very cross in the nest.", x + 130, y + 63, 50)
    tree = recolour(drawn(WOOD, 1, 122), MIDDLE)
    t.stand(tree, 650, 1632, depth=38, glow=lamplit(tree, lambda r, g, b: (r < 60) & (g < 50) & (b < 60) & (np.indices(r.shape)[0] > r.shape[0] * 0.42) & (np.abs(np.indices(r.shape)[1] - r.shape[1] / 2) < 15), AMBER))
    t.read("Cloakroom", "A hollow tree with coat hooks in it. It's the cloakroom. Somebody's handed in a door.", 650, 1632, 44)
    t.stand(pack_table(), 800, 1640, depth=14)
    windsock(t, 1000, 1644)
    t.read("Windsock", "A windsock. There's no wind in here. Somebody's put a stick in it, so that the pilots don't worry.", 1000, 1644, 40)
    t.read("Runway", "An old landing strip. Delia sweeps it every morning. By lunch it's a forest again.", STRIP[2] - 50, STRIP[3] - 12, 90, 16)
    for u in range(TURNING[3][0] + 54, STRIP[2] + 1, 144):
        for v in (STRIP[1] - 5, STRIP[3] + 14):
            edge_light(t, u, v)
    for u, v in ((734, 1640), (596, 1500)):
        lantern(t, u, v)
    for u in (22, W - 22):
        for v in range(VERGE[0] + 30, VERGE[1], 34):
            t.stand(recolour(drawn(WOOD, 3, 26), MIDDLE), u + (v % 5) - 2, v, depth=12)


def edge_light(t, x, base):
    im, glow = Image.new("RGBA", (8, 11)), Image.new("RGBA", (8, 11))
    d = ImageDraw.Draw(im)
    d.rectangle((2, 6, 5, 10), fill=(84, 92, 76, 255), outline=INK)
    d.ellipse((0, 0, 7, 7), fill=(236, 186, 92, 255), outline=INK)
    d.point((3, 2), fill=(255, 240, 196, 255))
    ImageDraw.Draw(glow).ellipse((1, 1, 6, 6), fill=AMBER)
    t.stand(im, x, base, depth=6, glow=glow, inset=1, shadow=False)
    t.light(x, base - 6, 1.0, 0.55)


def windsock(t, x, base):
    im = Image.new("RGBA", (74, 52))
    d = ImageDraw.Draw(im)
    d.rectangle((36, 3, 38, 51), fill=(196, 190, 164, 255), outline=INK)
    for k in range(5):
        x0, tall = 39 + k * 7, 6 - k * 0.6
        d.polygon([(x0, 9 - tall), (x0 + 7, 9 - tall + 0.6), (x0 + 7, 9 + tall - 0.6), (x0, 9 + tall)], fill=(206, 92, 60, 255) if k % 2 == 0 else (236, 226, 196, 255), outline=INK)
    t.stand(im, x, base, depth=8, solid=False, shadow=False)
    t.solid(x - 2, base - 8, 6, 6)


def seats(t, *spots):
    for x, base in spots:
        t.stand(recolour(drawn(WOOD, 3, 26), MIDDLE), x, base, depth=11)


def pack_table():
    """A folding table with packs in a neat row."""
    im = drawn("74_camp_things", 10, 50)
    px = np.array(im)
    r, g, b = (px[..., i].astype(int) for i in range(3))
    top = np.indices(r.shape)[0] < im.height * 0.62
    px[top & ((g > r) | (b > r) | (r > 224) & (b > 150))] = (206, 142, 84, 255)
    im = Image.fromarray(px)
    d = ImageDraw.Draw(im)
    for k, c in enumerate(((92, 150, 74), (222, 174, 60), (92, 150, 74), (150, 98, 190), (222, 174, 60))):
        x = 6 + k * 8
        d.rectangle((x, 4, x + 5, 12), fill=c + (255,), outline=INK)
        d.rectangle((x + 2, 7, x + 3, 9), fill=(250, 240, 208, 255))
    return im


def stump(t):
    """The giant stump: the best table in the wood, with seats all the way round."""
    x, y, _, _ = GLADES["stump"]
    im = recolour(drawn(OLD, 2, 214), lambda c: (c[0] * 0.92, c[1] * 0.88, c[2] * 0.78))
    t.stand(im, x, y + 60, depth=92, inset=26)
    t.read("Giant_Stump", "A giant stump. Somebody's counted the rings. There's a chalk mark at 412, and then \"lost count, sorry\".", x, y + 60, 120)
    seats(t, (x - 142, y - 14), (x + 142, y - 14), (x - 134, y + 46), (x + 134, y + 46), (x - 78, y + 84), (x + 78, y + 84))
    shelf = recolour(drawn(WOOD, 2, 76), lambda c: (c[0] * 0.86, c[1] * 0.80, c[2] * 0.74))
    t.stand(shelf, 1120, 1240, depth=22)
    t.read("Shelves", "A stump with shelves on it. They're mushrooms. Somebody's put a library book on one.", 1120, 1240, 50)
    for u, v in ((780, 1290), (1128, 1408)):
        lantern(t, u, v)


def stones(t):
    """The Cursed Stones, in a ring. They hum a bit."""
    x, y, _, _ = GLADES["stones"]
    for wide, u, v in ((54, 0, -44), (42, -84, -8), (42, 84, -8)):
        im = drawn(STRANGE, 1, wide)
        t.stand(im, x + u, y + v, depth=15, glow=carved(im, 3), shadow=False)
        t.glows.append((x + u, y + v - 16, 120, "violet"))
    for n, u, v in ((3, -62, 56), (5, 66, 54)):
        t.stand(drawn(OLD, n, 18), x + u, y + v, depth=9)
    flat = drawn(STRANGE, 5, 66)
    t.stand(flat, 196, 838, depth=19, glow=carved(flat, 3))
    t.read("Cursed_Stone", "A cursed stone. If you've got a Poké-Power, it gives you a bit of a headache. If you haven't, it's lovely to lean on.", x, y - 42, 56)
    t.read("Carved_Stone", "Old carvings. Nobody can read them. The experts think it's either a warning or a bus timetable.", 196, 840, 56)
    for u, v in ((452, 846), (226, 992)):
        lantern(t, u, v)


def hollow(t):
    """Ramsay's tree, with his mud bath in front of it."""
    tree = recolour(drawn(GIANT, 7, 116), MIDDLE)
    door = lamplit(tree, lambda r, g, b: (r < 70) & (g < 60) & (b < 60) & (np.abs(np.indices(r.shape)[1] - r.shape[1] / 2) < 15) & (np.indices(r.shape)[0] > r.shape[0] * 0.5), AMBER)
    t.stand(tree, 548, 478, depth=34, glow=door)
    t.light(548, 470, 1.8, 0.55)
    t.read("Hollow_Tree", "A hollow tree. There's a doormat, a bell, and a very small sign that says \"PLEASE SHUT THE DOOR\". There isn't a door.", 548, 478, 44)
    x, y, a, b = PUDDLE
    t.solid(x - a + 6, y - b + 4, 2 * a - 12, 2 * b - 10)
    t.read("Mud_Bath", "A puddle with a price list. Getting in is free. Getting out is a bit more.", x, y + b - 4, 70)
    for n, u, v in ((4, 268, 482), (3, 296, 466), (5, 470, 552)):
        low(t, SWAMP, n, 20, u, v)
    lantern(t, 236, 570)
    lantern(t, 480, 470)


def cave(t):
    im = drawn(STRANGE, 2, 146)
    glow = coloured(im, lambda r, g, b: (g > r + 50) & (b > r + 50) & (g > 90))
    t.stand(im, 930, 306, depth=46, glow=glow)
    t.light(930, 290, 3.0, 0.7)
    t.glows.append((930, 290, 280, "cyan"))
    t.read("Strange_Cave", "The Strange Cave. If you shout \"hello\", it shouts \"who is it?\"", 930, 308, 90)
    fossil = drawn(STRANGE, 7, 36)
    t.stand(fossil, 1034, 310, depth=15, glow=coloured(fossil, lambda r, g, b: (r > 170) & (r > b + 80)))
    t.read("Amber", "A big lump of amber. There's something asleep in it. It's snoring, very, very slowly.", 1034, 310, 40)
    for n, wide, x, base in ((4, 20, 832, 304), (3, 17, 812, 314)):
        t.stand(drawn(OLD, n, wide), x, base, depth=14)
    lantern(t, 1000, 404)
    lantern(t, 832, 402)


def nearly(t):
    """Algernon's camp. It's forty paces from the edge of the wood, and nobody has told anybody."""
    tent = recolour(drawn("20_camp", 1, 58), lambda c: (c[1] * 0.6 + 58, c[0] * 0.5 + 44, c[2] * 0.6 + 10) if c[0] > c[1] * 1.7 and c[0] > 90 else c)
    dark = lamplit(tent, lambda r, g, b: (r < 60) & (g < 60) & (b < 60) & (np.abs(np.indices(r.shape)[1] - r.shape[1] / 2) < 11) & (np.indices(r.shape)[0] > r.shape[0] * 0.5), AMBER)
    t.stand(tent, 1474, 312, depth=24, glow=dark)
    t.light(1474, 306, 1.7, 0.5)
    t.read("Tent", "A tent. The guy ropes have been here so long that something's nesting in the knots.", 1474, 314, 40)
    fire = drawn("20_camp", 8, 22)
    t.stand(fire, 1546, 346, depth=11, glow=coloured(fire, lambda r, g, b: (r > 200) & (r > b + 70)), inset=1)
    t.light(1546, 338, 3.2, 0.8)
    for x, base in ((1512, 354), (1582, 350)):
        t.stand(recolour(drawn(WOOD, 9, 32), MIDDLE), x, base, depth=8)
    t.stand(arrows(), 1650, 300, depth=6, inset=6)
    t.read("Arrows", "Four arrows. One says \"HOLON\". One says \"ALSO HOLON\". One says \"NOT HOLON\", and the last one says \"LUNCH\".", 1650, 300, 34)
    for x, base in ((1412, 356), (1626, 428), (1730, 306)):
        lantern(t, x, base)


def arrows():
    """A post with four arrows, and they don't agree."""
    im = Image.new("RGBA", (30, 40))
    d = ImageDraw.Draw(im)
    d.rectangle((13, 2, 16, 39), fill=(150, 104, 64, 255), outline=INK)
    for y, way, c in ((4, 1, (206, 158, 96)), (11, -1, (188, 140, 84)), (18, 1, (198, 150, 90)), (25, -1, (178, 132, 80))):
        points = [(4, y), (23, y), (27, y + 3), (23, y + 6), (4, y + 6)]
        d.polygon([(x if way > 0 else 29 - x, v) for x, v in points], fill=c + (255,), outline=INK)
    return im


def pool(t):
    """The overgrown pool: somebody built steps down to it once, and then everybody forgot."""
    spring = drawn(STRANGE, 6, 150)
    t.stand(spring, 1556, 776, depth=70, glow=None, inset=8, shadow=False)
    t.read("Old_Pool", "An old pool with steps. There's a coin at the bottom, and a note. \"IOU one wish.\"", 1556, 778, 44)
    for n, wide, x, y in ((1, 26, 1700, 776), (2, 24, 1762, 832), (3, 24, 1790, 754), (1, 22, 1716, 850)):
        t.ground.alpha_composite(drawn(LILIES, n, wide), (x - wide // 2, y - 12))
    for n, x, base in ((4, 1660, 742), (6, 1842, 776), (4, 1832, 868), (5, 1712, 908), (6, 1652, 872)):
        low(t, LILIES, n, 22, x, base)
    t.stand(recolour(drawn(SWAMP, 2, 96), MIDDLE), 1846, 700, depth=22, inset=28)
    for x, base in ((1452, 786), (1494, 912)):
        lantern(t, x, base)


def railway(t):
    """The end of a line nobody can remember the other end of."""
    rails(t, TRACK, 0.82)
    d = ImageDraw.Draw(t.ground)
    for _ in range(420):                    # the wood is taking it back
        x, y = t.rng.randint(1310, W - 4), t.rng.randint(1276, 1356)
        d.line((x, y, x + t.rng.choice((-1, 0, 1)), y - t.rng.randint(2, 4)), fill=t.rng.choice(((70, 118, 52, 255), (112, 146, 58, 255), (54, 92, 50, 255))))
    t.stand(drawn(RAILS, 10, 52), 1752, 1310, depth=20)
    end = drawn(RAILS, 8, 52).crop((40, 0, 52, 33))
    t.stand(end, 1322, 1351, depth=20, inset=1)
    x0, y0, x1, y1 = (1400, 1262, 1570, 1300)
    plank = recolour(drawn("95_paths", 10, 60).crop((4, 1, 56, 21)), lambda c: (c[0] * 0.70, c[1] * 0.70, c[2] * 0.66))
    t.ground.paste(t.pattern(plank, x1 - x0, y1 - y0), (x0, y0))
    d = ImageDraw.Draw(t.ground)
    d.rectangle((x0, y0, x1, y1), outline=INK)
    d.rectangle((x0, y1, x1, y1 + 8), fill=(86, 60, 44, 255), outline=INK)
    for x in range(x0 + 12, x1, 36):
        d.rectangle((x, y1 + 1, x + 4, y1 + 9), fill=(112, 78, 54, 255), outline=INK)
    t.take(x0 - 6, y0 - 4, x1 + 6, y1 + 14)
    bench = drawn("238_station_front", 3, 30)
    for x in (1424, 1546):
        t.stand(bench, x, 1277, depth=8, shadow=False)
    t.read("Platform", "A platform. The timetable says the next train's at 4.15. It doesn't say which year.", 1486, 1268, 50)
    t.read("Wagon", "A wagon full of stones. A label says \"CURSED. THIS WAY UP.\"", 1752, 1312, 50)
    for x, base in ((1380, 1290), (1690, 1424)):
        lantern(t, x, base)


# -- everything that grows ---------------------------------------------------------------------------------
def dressing(t):
    """Groups of mushrooms, roots and stones, on the corners of the paths."""
    mushrooms(t, (10, 32, 690, 726), (6, 16, 670, 738), (2, 11, 708, 740), (7, 28, 1262, 676), (3, 14, 1282, 686), (6, 20, 1240, 938), (7, 20, 700, 960), (3, 12, 718, 968),
              (10, 30, 420, 1216), (2, 12, 440, 1224), (7, 24, 1080, 1130), (2, 12, 1098, 1136), (6, 18, 862, 1120), (7, 22, 470, 740), (3, 12, 488, 746),
              (10, 28, 1180, 442), (3, 13, 1162, 452), (7, 22, 760, 474), (7, 26, 1720, 1090), (2, 12, 1702, 1098), (6, 20, 1500, 1090), (3, 12, 1516, 1096),
              (7, 22, 1244, 1440), (2, 12, 1260, 1446), (7, 24, 1396, 1546), (3, 13, 1380, 1554), (10, 26, 500, 1570), (3, 13, 88, 1330), (7, 20, 122, 980), (6, 18, 178, 720))
    t.ground.alpha_composite(drawn(FAIRY, 3, 60), (1210, 1500))
    for n, wide, x, base in ((8, 50, 560, 720), (7, 40, 1390, 1020), (8, 48, 520, 1160), (7, 40, 700, 1220), (7, 38, 1350, 690)):
        low(t, FAIRY, n, wide, x, base, MIDDLE)
    for n, wide, x, base in ((4, 64, 600, 990), (5, 54, 1330, 930), (4, 62, 1290, 500), (4, 60, 1700, 1180)):
        low(t, WOOD, n, wide, x, base, MIDDLE, True)
    for n, wide, x, base in ((7, 46, 574, 814), (7, 44, 1390, 904), (7, 44, 800, 1470), (7, 42, 1260, 424), (8, 30, 700, 356)):
        t.stand(recolour(drawn(WOOD, n, wide), MIDDLE), x, base, depth=13)


def woods(t):
    """Trees wherever nobody walks, so that no crown hangs far over a path; ferns where there's no room for a tree."""
    ys, xs = np.indices((H, W))
    keep = np.asarray(picture_of(t.open_ground).filter(ImageFilter.MinFilter(5))) > 0
    keep = keep | t.pond | ellipse(t, CROWN[0], CROWN[1], RING[0], RING[1])
    sums = np.pad((keep | t.busy).astype(np.int32), ((1, 0), (1, 0))).cumsum(0).cumsum(1)

    def full(x0, y0, x1, y1):
        x0, x1, y0, y1 = (int(min(max(v, 0), m)) for v, m in ((x0, W), (x1, W), (y0, H), (y1, H)))
        return sums[y1, x1] - sums[y0, x1] - sums[y1, x0] + sums[y0, x0]
    feet = []
    for tries, first in enumerate((0, 0, 6, 9, 9)):
        for y in range(24, H + 120, 30 if tries else 40):
            for x in range(-20 + (y // 30 % 2) * 34, W + 60, 62 if tries < 2 else 44):
                u, v = x + t.rng.randint(-16, 16), y + t.rng.randint(-10, 10)
                if not 20 < u < W - 20 and VERGE[0] - 6 < v < VERGE[1] + 70:
                    continue                # both ends of the strip stay clear
                kind = t.rng.randint(0, 5) if first == 0 else t.rng.randint(6, 9) if first == 6 else t.rng.randint(9, 12)
                im = tree_art(kind, "deep")
                gap = im.width * 0.46
                if any(abs(u - a) < gap and abs(v - b) < 34 for a, b in feet) or full(u - im.width * 0.42, v - im.height * 0.94, u + im.width * 0.42, v - im.height * 0.3) or full(u - im.width * 0.3, v - im.height * 0.3, u + im.width * 0.3, v + 6):
                    continue
                feet.append((u, v))
                tint = "pink" if PINK_FROM_TOP < v < PINK_TO and u > PINK_FROM + 60 else t.rng.choices(("deep", "middle", "golden"), (5, 3, 2))[0]
                t.stand(tree_art(kind, tint), u, v, depth=round(im.height * 0.2), solid=False)
    for _ in range(3200):
        x, y = t.rng.randint(10, W - 10), t.rng.randint(30, H - 6)
        n, wide = t.rng.choice(((15, 34), (16, 24), (15, 28), (21, 18), (20, 26)))
        if not keep[y, x] and not t.busy[max(0, y - 22):y + 4, max(0, x - wide // 2):x + wide // 2].any() and not t.mud[y, x]:
            low(t, GIANT, n, wide, x, y, PINK if x > PINK_FROM + 70 and y < PINK_TO else MIDDLE)


def walls(t):
    """Nobody gets further into the trees than an arm's length."""
    walk = np.asarray(picture_of(t.open_ground).filter(ImageFilter.MinFilter(9))) > 0
    walk |= t.way | ellipse(t, CROWN[0], CROWN[1], RING[0], RING[1])
    t.block(picture_of(~walk | t.pond), 8)
    for x, y, w, h in ((-10, 0, 16, H), (W - 4, 0, 14, 290), (W - 4, 372, 14, H - 372)):
        t.solid(x, y, w, h)
    t.door("Holon_Village", W - 8, 330, "left", (14, 76))


# -- who stands where --------------------------------------------------------------------------------------
PEOPLE = {
    "Locker": (696, 1646), "g1": (438, 1492), "g2": (470, 1502), "g3": (502, 1490), "w1": (1046, 952), "w2": (212, 880), "w3": (930, 350), "w4": (1486, 1290), "w5": (520, 508), "n1": (742, 656),
    "a1": (654, 1446), "a2": (1132, 1352), "a3": (962, 1422), "a4": (370, 948), "a5": (1480, 852), "a6": (722, 902), "b1": (846, 372), "b2": (1618, 392), "b3": (376, 540), "b4": (1196, 694),
    "c1": (1172, 1646), "c2": (1552, 1290), "c3": (1580, 822), "c4": (1228, 1644), "d1": (286, 978), "d2": (392, 900), "d3": (1030, 362), "d4": (1140, 936),
    "e1": (272, 518), "e2": (338, 1026), "e3": (884, 396), "e4": (1644, 1380), "e5": (824, 652)}


def marks(t):
    x, y = PLANE
    for name, at in {"Plane_Blue": PLANE, "Plane_Arrival": (x + 40, y + 97), "Pilot": (x + 18, y + 94), "Packs": (754, 1636), "Cloakroom_Front": (650, 1660), "Power_Tree_Middle": CROWN, "Tree_Front": (960, 990),
                     "Algernon": (1560, 388), "Algernon_Front": (1522, 392), "Edge": (1704, 350), "Way_On": (1890, 334), "Map_Spot": (470, 1458), "Mud_Spot": (440, 562), "Puddle": (370, 534)}.items():
        t.marker(name, *at)
    for name, at in PEOPLE.items():
        t.marker(name, *at)


def glows(t):
    """The pools of light round mushrooms and stones, for Holon_Mirage_Forest.gd: [x, y, how wide, colour]."""
    with open(os.path.join(PROJECT, "Map_Data/Holon_Mirage_Forest_Glows.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(t.glows, f, separators=(",", ":"))


MAPS = {"Holon_Mirage_Forest": forest}
