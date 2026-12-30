"""Holon's Mirage Forest: a dim wood of giant trees, where the light comes down green and gold and nobody ever sees far. Its
glades hang round the Power Tree like beads on a string; every path leads round to another one, so nobody is ever really lost.
The plane stands in the south-west; in the north-east the grass turns pink, and that's Holon.
"""
import json
import math
import os

import numpy as np
from PIL import ImageDraw, ImageFilter

import map_southern_island as isl
import rocks
from city_kit import City, curve, drawn, noise, picture_of, shift
from map_ex_hub import INK, ellipse
from map_goldridge import DIRT, cover, rails
from map_silver_lake import rough
from room_kit import PROJECT, Image
from town_kit import first_tiles, recolour, soften

W, H = 1920, 1744
OLD, GIANT, STRANGE, FAIRY, LAMPS, WOOD = "24_holon_forest", "84_giant_forest", "85_strange_places", "260_fairy_ring", "262_forest_lamps", "261_old_trees"
CAPS, CAPS_LIT, ICE, SWAMP, LILIES, RAILS, LAKE_TREES = "258_glow_mushrooms", "259_glow_mushrooms_lit", "90_ice", "218_swamp", "276_lilies", "254_rails_long", "274_lake_trees"
SHADE = (20, 26, 40, 96)
CROWN = (960, 800)                      # the middle of the path round the Power Tree
RING = (306, 212, 232, 146)             # its outer and inner half width and height
PLANE = (176, 1262)                     # its left top corner; League_Plane.gd draws it
# middle and half width and height of every glade
GLADES = {"landing": (410, 1436, 340, 160), "stump": (960, 1312, 240, 132), "stones": (322, 900, 212, 136), "ice": (398, 408, 250, 150), "cave": (930, 330, 196, 100),
          "nearly": (1424, 330, 190, 104), "pool": (1590, 800, 226, 148), "rail": (1500, 1330, 276, 126)}
WAYS = ([(556, 1440), (690, 1444), (770, 1410), (820, 1340)], [(556, 1440), (560, 1330), (530, 1220), (400, 1120), (330, 1000)], [(230, 1480), (400, 1496), (556, 1440)],
        [(960, 990), (950, 1100), (950, 1196), (850, 1240), (820, 1340)], [(820, 1340), (850, 1404), (960, 1424), (1070, 1404), (1170, 1330)], [(1170, 1330), (1240, 1350), (1330, 1350), (1400, 1392), (1520, 1400), (1636, 1384)],
        [(500, 880), (600, 850), (690, 830)], [(330, 1000), (322, 910), (500, 880)], [(322, 910), (262, 850), (252, 760), (244, 680), (310, 530)], [(600, 440), (700, 420), (790, 356), (930, 352), (1090, 336)],
        [(770, 660), (700, 570), (570, 480)], [(970, 610), (930, 520), (940, 400), (930, 352)], [(1090, 336), (1190, 370), (1270, 356), (1350, 396), (1450, 392), (1560, 336)],
        [(1230, 790), (1330, 830), (1400, 820), (1500, 846), (1590, 838)], [(1400, 820), (1390, 660), (1460, 540), (1500, 420), (1470, 390)], [(1500, 846), (1580, 920), (1640, 1050), (1640, 1200), (1610, 1290), (1636, 1384)])
WAY_OUT = [(1560, 330), (1700, 356), (1810, 326), (1960, 330)]
TRACK = [(1960, 1300), (1780, 1290), (1640, 1326), (1500, 1340), (1330, 1336)]
POND = [(1640, 760), (1690, 700), (1790, 690), (1850, 750), (1846, 850), (1770, 906), (1680, 890), (1636, 830)]
RINK = [(210, 330), (300, 292), (420, 300), (500, 350), (510, 430), (430, 490), (300, 494), (214, 440)]
HOLE = (330, 372, 46, 22)
VIOLET, CYAN, AMBER = (206, 140, 255, 255), (120, 240, 236, 255), (255, 220, 130, 255)
PINK_FROM = 1590                        # from here on the green goes out of the grass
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
SNOW = Image.new("RGBA", (16, 16), (226, 238, 248, 255))
# what grows in the wood, big ones first: sheet, number, width
KINDS = [(GIANT, 1, 156), (GIANT, 5, 150), (GIANT, 3, 158), (GIANT, 2, 150), (GIANT, 6, 134), (GIANT, 4, 150), (OLD, 7, 112), (LAKE_TREES, 1, 98), (LAKE_TREES, 6, 104), (LAKE_TREES, 2, 88), (LAKE_TREES, 5, 80), (LAKE_TREES, 4, 66), (LAKE_TREES, 8, 60)]
_trees = {}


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
    im, night = drawn(LAMPS, 4, 26), drawn(LAMPS, 8, 26)
    t.stand(im, x, base, depth=10, glow=lit_up(im, night), inset=5)
    t.light(x, base - 16, 2.8, 0.95)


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
    t.spawn, t.glows = (300, 1490), []
    coarse, fine = noise(t, 46, 5), noise(t, 13, 3)
    ys, xs = np.indices((H, W))
    glades = np.zeros((H, W), dtype=bool)
    for x, y, a, b in GLADES.values():
        glades |= isl.blob(t, [(x + a * math.cos(k), y + b * math.sin(k)) for k in np.linspace(0, 6.28, 26)], coarse, 9, 0.3)
    x, y, a, b, c, d = *CROWN, *RING
    ring = ellipse(t, x, y, a, b) & ~ellipse(t, x, y, c, d)
    path = rough(picture_of(ring), coarse + fine * 0.5, 9, 0.24) | rough(picture_of(t.drawing(*[("line", curve(p), 54) for p in WAYS + (WAY_OUT,)])), fine, 5, 0.26)
    island = ellipse(t, x, y, c + 8, d + 8)
    t.open_ground = glades | path
    pond = isl.blob(t, POND, coarse, 7, 0.24)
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
    ice_sheet(t, coarse)
    rocks.big_pool(t, pond, "tarn")
    fallen_leaves(t, near)
    t.way = path
    t.phone = {"open": t.open_ground | island, "path": path, "pond": pond, "ice": t.rink, "pink": t.pink}
    railway(t)
    power_tree(t)
    landing(t)
    stump(t)
    stones(t)
    ice(t)
    cave(t)
    nearly(t)
    pool(t)
    dressing(t)
    woods(t)
    t.put_up()
    walls(t)
    marks(t)
    glows(t)
    t.person("MR.DEBUG", 140, 1506)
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
    far = (xs - PINK_FROM + coarse * 60 + noise(t, 12, 41) * 40) / 190
    grain = np.random.default_rng(4).random((H // 2, W // 2)).repeat(2, 0).repeat(2, 1)
    t.pink = (grain < far) & (ys < 540)
    px = np.array(t.ground)
    dyed = np.array(recolour(t.ground, lambda c: (min(255, c[1] * 0.74 + 94), c[1] * 0.52 + 44, c[1] * 0.58 + 74) if c[1] > c[0] else (min(255, c[0] * 0.9 + 60), c[1] * 0.8 + 34, c[2] * 0.7 + 72)))
    px[t.pink] = dyed[t.pink]
    t.ground = Image.fromarray(px)


def ice_sheet(t, coarse):
    x, y, a, b = GLADES["ice"]
    snow = isl.blob(t, [(x - 6 + (a + 16) * math.cos(k), y - 8 + (b + 12) * math.sin(k)) for k in np.linspace(0, 6.28, 26)], coarse, 9, 0.3)
    t.rink = isl.blob(t, RINK, coarse, 7, 0.2)
    cover(t, snow, SNOW, rim=(164, 190, 206, 255), under=(60, 84, 84, 255))
    grain = noise(t, 9, 44)
    px = np.array(t.ground)
    px[snow & (grain > 0.62)] = (240, 247, 252, 255)
    px[snow & (grain < -0.66)] = (206, 222, 238, 255)
    px[t.rink] = (166, 212, 236, 255)
    ys, xs = np.indices((H, W))
    px[t.rink & ((xs * 2 + ys * 3 + (noise(t, 30, 45) * 50).astype(int)) % 97 < 9)] = (194, 230, 246, 255)
    px[rocks.edge_of(t.rink, 2)] = (244, 250, 255, 255)
    px[shift(rocks.edge_of(t.rink), 0, 2) & t.rink] = (122, 176, 212, 255)
    prints(px)
    hole = ellipse(t, *HOLE)
    px[hole] = (40, 108, 160, 255)
    px[hole & ~shift(hole, 0, 5)] = (24, 76, 124, 255)
    px[rocks.edge_of(hole)] = (244, 250, 255, 255)
    t.ground = Image.fromarray(px)
    t.snow = snow


def prints(px):
    """Somebody has been round and round the hole, and it was the man from the igloo."""
    x, y, a, b = HOLE
    steps = [(x + (a + 26) * math.cos(k), y + (b + 24) * math.sin(k)) for k in np.linspace(0.5, 6.6, 30)] + [(x + a + 24 + i * 13, y + 24 + i * 2) for i in range(1, 9)]
    for i, (u, v) in enumerate(steps):
        u, v = round(u), round(v) + (3 if i % 2 else -3)
        px[v:v + 3, u:u + 5] = (112, 160, 200, 255)


def fallen_leaves(t, near):
    d = ImageDraw.Draw(t.ground)
    for _ in range(3000):
        x, y = t.rng.randint(4, W - 6), t.rng.randint(4, H - 4)
        if near[y, x] < 30 and not t.snow[y, x] and not t.pond[y, x] and not t.pink[y, x]:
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
    """The clearing with the blue plane, the cloakroom in a hollow tree, and the packs on a table."""
    x, y = PLANE
    t.take(x - 10, y - 10, x + 346, y + 214)
    t.solid(x + 6, y + 94, 320, 28)
    t.solid(x + 112, y + 118, 74, 40)
    t.solid(x + 140, y + 150, 60, 44)
    t.solid(x + 60, y + 118, 48, 30)
    t.read("Plane", "The blue plane. There's a branch in the left engine, with a nest on it, and somebody very cross in the nest.", x + 260, y + 126, 80)
    tree = recolour(drawn(WOOD, 1, 176), MIDDLE)
    t.stand(tree, 696, 1370, depth=56, glow=coloured(tree, lambda r, g, b: (r < 60) & (g < 50) & (b < 60) & (np.indices(r.shape)[0] > r.shape[0] * 0.42) & (np.abs(np.indices(r.shape)[1] - r.shape[1] / 2) < 22), (112, 78, 40, 255)))
    t.read("Cloakroom", "A hollow tree with coat hooks in it. It's the cloakroom. Somebody's handed in a door.", 696, 1370, 56)
    table = pack_table()
    t.stand(table, 700, 1520, depth=20)
    for u, v in ((120, 1420), (606, 1404), (250, 1560), (470, 1562), (612, 1540)):
        lantern(t, u, v)
    seats(t, (470, 1500), (520, 1526))


def seats(t, *spots):
    for x, base in spots:
        t.stand(recolour(drawn(WOOD, 3, 40), MIDDLE), x, base, depth=16)


def pack_table():
    """A folding table with packs in three neat rows."""
    im = drawn("74_camp_things", 10, 74)
    px = np.array(im)
    r, g, b = (px[..., i].astype(int) for i in range(3))
    top = np.indices(r.shape)[0] < im.height * 0.62
    px[top & ((g > r) | (b > r) | (r > 224) & (b > 150))] = (206, 142, 84, 255)
    im = Image.fromarray(px)
    d = ImageDraw.Draw(im)
    for k, c in enumerate(((92, 150, 74), (222, 174, 60), (92, 150, 74), (150, 98, 190), (222, 174, 60))):
        x = 11 + k * 11
        d.rectangle((x, 6, x + 8, 19), fill=c + (255,), outline=INK)
        d.rectangle((x + 2, 10, x + 6, 14), fill=(250, 240, 208, 255))
    return im


def stump(t):
    """The giant stump: the best table in the wood, with seats all the way round."""
    x, y, _, _ = GLADES["stump"]
    im = recolour(drawn(OLD, 2, 214), lambda c: (c[0] * 0.92, c[1] * 0.88, c[2] * 0.78))
    t.stand(im, x, y + 60, depth=92, inset=26)
    t.read("Giant_Stump", "A giant stump. Somebody's counted the rings. There's a chalk mark at 412, and then \"lost count, sorry\".", x, y + 60, 120)
    seats(t, (x - 170, y - 34), (x + 170, y - 34), (x - 186, y + 40), (x + 186, y + 40), (x - 92, y + 102), (x + 92, y + 102))
    shelf = recolour(drawn(WOOD, 2, 118), lambda c: (c[0] * 0.86, c[1] * 0.80, c[2] * 0.74))
    t.stand(shelf, 1146, 1236, depth=34)
    t.read("Shelves", "A stump with shelves on it. They're mushrooms. Somebody's put a library book on one.", 1146, 1236, 70)
    for u, v in ((774, 1290), (1118, 1420), (836, 1420)):
        lantern(t, u, v)


def stones(t):
    """The Cursed Stones, in a ring. They hum a bit."""
    x, y, _, _ = GLADES["stones"]
    for n, wide, u, v in ((1, 82, 0, -52), (1, 64, -128, -8), (1, 64, 128, -8)):
        im = drawn(STRANGE, n, wide)
        t.stand(im, x + u, y + v, depth=22, glow=carved(im, 5), shadow=False)
        t.glows.append((x + u, y + v - 24, 150, "violet"))
    for n, wide, u, v in ((3, 28, -92, 74), (5, 28, 98, 72)):
        t.stand(drawn(OLD, n, wide), x + u, y + v, depth=14)
    flat = drawn(STRANGE, 5, 104)
    t.stand(flat, 176, 830, depth=30, glow=carved(flat, 5))
    t.read("Cursed_Stone", "A cursed stone. If you've got a Poké-Power, it gives you a bit of a headache. If you haven't, it's lovely to lean on.", x, y - 50, 80)
    t.read("Carved_Stone", "Old carvings. Nobody can read them. The experts think it's either a warning or a bus timetable.", 176, 832, 80)
    for u, v in ((476, 832), (206, 1010)):
        lantern(t, u, v)


def ice(t):
    """A sheet of ice in the middle of a warm wood."""
    for n, wide, x, base in ((16, 84, 226, 292), (17, 142, 334, 272), (18, 82, 440, 290)):
        t.stand(drawn(ICE, n, wide), x, base, depth=44, shadow=False)
    hut = drawn(ICE, 10, 96)
    door = coloured(hut, lambda r, g, b: (r < 90) & (g < 90) & (b < 140) & (np.abs(np.indices(r.shape)[1] - r.shape[1] / 2) < 16) & (np.indices(r.shape)[0] > r.shape[0] * 0.5), AMBER)
    t.stand(hut, 548, 370, depth=38, glow=door)
    t.light(548, 366, 1.8, 0.55)
    t.read("Igloo", "An igloo. There's a doormat, a bell, and a very small sign that says \"PLEASE SHUT THE DOOR\". There isn't a door.", 548, 370, 60)
    for n, wide, x, base in ((6, 72, 156, 330), (7, 54, 146, 416), (8, 44, 178, 470), (6, 70, 598, 316), (9, 38, 620, 372), (7, 52, 236, 560), (8, 42, 462, 566)):
        t.stand(drawn(ICE, n, wide), x, base, depth=12, inset=wide // 3)
    for n, wide, x, base in ((12, 58, 190, 524), (13, 42, 494, 300), (14, 30, 500, 540), (13, 44, 410, 552)):
        t.stand(drawn(ICE, n, wide), x, base, depth=18)
    x, y, a, b = HOLE
    t.solid(x - a + 4, y - b + 2, 2 * a - 8, 2 * b - 8)
    t.read("Ice_Hole", "A hole in the ice. The water's 24 degrees. The ice isn't having it.", x, y + b - 4, 80)
    for u, v in ((560, 470), (260, 580)):
        lantern(t, u, v)


def cave(t):
    im = drawn(STRANGE, 2, 212)
    glow = coloured(im, lambda r, g, b: (g > r + 50) & (b > r + 50) & (g > 90))
    t.stand(im, 930, 306, depth=70, glow=glow)
    t.light(930, 290, 3.0, 0.7)
    t.glows.append((930, 292, 340, "cyan"))
    t.read("Strange_Cave", "The Strange Cave. If you shout \"hello\", it shouts \"who is it?\"", 930, 308, 90)
    fossil = drawn(STRANGE, 7, 58)
    t.stand(fossil, 1078, 312, depth=24, glow=coloured(fossil, lambda r, g, b: (r > 170) & (r > b + 80)))
    t.read("Amber", "A big lump of amber. There's something asleep in it. It's snoring, very, very slowly.", 1078, 312, 54)
    for n, wide, x, base in ((4, 30, 800, 306), (3, 24, 776, 322)):
        t.stand(drawn(OLD, n, wide), x, base, depth=14)
    lantern(t, 1012, 412)
    lantern(t, 806, 402)


def nearly(t):
    """Algernon's camp. It's forty paces from the edge of the wood, and nobody has told anybody."""
    tent = recolour(drawn("20_camp", 1, 88), lambda c: (c[1] * 0.6 + 58, c[0] * 0.5 + 44, c[2] * 0.6 + 10) if c[0] > c[1] * 1.7 and c[0] > 90 else c)
    dark = coloured(tent, lambda r, g, b: (r < 40) & (g < 40) & (b < 40) & (np.abs(np.indices(r.shape)[1] - r.shape[1] / 2) < 16) & (np.indices(r.shape)[0] > r.shape[0] * 0.5), AMBER)
    t.stand(tent, 1352, 300, depth=36, glow=dark)
    t.light(1352, 296, 1.7, 0.5)
    t.read("Tent", "A tent. The guy ropes have been here so long that something's nesting in the knots.", 1352, 302, 60)
    fire = drawn("20_camp", 8, 34)
    t.stand(fire, 1432, 350, depth=16, glow=coloured(fire, lambda r, g, b: (r > 214) & (r > b + 70)), inset=2)
    t.light(1432, 336, 3.2, 0.8)
    for x, base in ((1382, 362), (1486, 352)):
        t.stand(recolour(drawn(WOOD, 9, 52), MIDDLE), x, base, depth=11)
    post = arrows()
    t.stand(post, 1540, 292, depth=8, inset=9)
    t.read("Arrows", "Four arrows. One says \"HOLON\". One says \"ALSO HOLON\". One says \"NOT HOLON\", and the last one says \"LUNCH\".", 1540, 292, 40)
    for x, base in ((1486, 422), (1300, 402), (1700, 306), (1830, 384)):
        lantern(t, x, base)


def arrows():
    """A post with four arrows, and they don't agree."""
    im = Image.new("RGBA", (46, 58))
    d = ImageDraw.Draw(im)
    d.rectangle((20, 4, 25, 57), fill=(132, 88, 54, 255), outline=INK)
    d.line((22, 6, 22, 55), fill=(170, 118, 74, 255))
    for y, way, c in ((6, 1, (206, 158, 96)), (17, -1, (188, 140, 84)), (28, 1, (198, 150, 90)), (39, -1, (178, 132, 80))):
        points = [(6, y), (36, y), (43, y + 4), (36, y + 9), (6, y + 9)]
        d.polygon([(x if way > 0 else 45 - x, v) for x, v in points], fill=c + (255,), outline=INK)
        d.line([(x if way > 0 else 45 - x, y + 4) for x in (11, 31)], fill=(120, 78, 48, 255))
    return im


def pool(t):
    """The overgrown pool: somebody built steps down to it once, and then everybody forgot."""
    spring = drawn(STRANGE, 6, 236)
    t.stand(spring, 1560, 776, depth=112, glow=None, inset=8, shadow=False)
    t.read("Old_Pool", "An old pool with steps. There's a coin at the bottom, and a note. \"IOU one wish.\"", 1560, 778, 70)
    for n, wide, x, y in ((1, 40, 1700, 770), (2, 38, 1762, 832), (3, 38, 1790, 750), (1, 34, 1706, 850)):
        t.ground.alpha_composite(drawn(LILIES, n, wide), (x - wide // 2, y - 12))
    for n, x, base in ((4, 1660, 742), (6, 1842, 776), (4, 1832, 868), (5, 1712, 908), (6, 1652, 872)):
        low(t, LILIES, n, 34, x, base)
    t.stand(recolour(drawn(SWAMP, 2, 118), MIDDLE), 1850, 712, depth=26, inset=34)
    for x, base in ((1436, 780), (1480, 920), (1650, 936)):
        lantern(t, x, base)


def railway(t):
    """The end of a line nobody can remember the other end of."""
    rails(t, TRACK, 0.82)
    d = ImageDraw.Draw(t.ground)
    for _ in range(420):                    # the wood is taking it back
        x, y = t.rng.randint(1310, W - 4), t.rng.randint(1276, 1356)
        d.line((x, y, x + t.rng.choice((-1, 0, 1)), y - t.rng.randint(2, 4)), fill=t.rng.choice(((70, 118, 52, 255), (112, 146, 58, 255), (54, 92, 50, 255))))
    t.stand(drawn(RAILS, 10, 76), 1752, 1318, depth=30)
    end = drawn(RAILS, 8, 74).crop((58, 0, 74, 47))
    t.stand(end, 1318, 1356, depth=30, inset=1)
    x0, y0, x1, y1 = PLATFORM = (1390, 1258, 1580, 1300)
    plank = recolour(drawn("95_paths", 10, 96).crop((6, 1, 90, 34)), lambda c: (c[0] * 0.70, c[1] * 0.70, c[2] * 0.66))
    t.ground.paste(t.pattern(plank, x1 - x0, y1 - y0), (x0, y0))
    d = ImageDraw.Draw(t.ground)
    d.rectangle((x0, y0, x1, y1), outline=INK)
    d.rectangle((x0, y1, x1, y1 + 8), fill=(86, 60, 44, 255), outline=INK)
    for x in range(x0 + 12, x1, 40):
        d.rectangle((x, y1 + 1, x + 6, y1 + 10), fill=(112, 78, 54, 255), outline=INK)
    t.take(x0 - 6, y0 - 4, x1 + 6, y1 + 14)
    bench = drawn("238_station_front", 3, 46)
    for x in (1424, 1546):
        t.stand(bench, x, 1276, depth=10, shadow=False)
    t.read("Platform", "A platform. The timetable says the next train's at 4.15. It doesn't say which year.", 1486, 1268, 50)
    t.read("Wagon", "A wagon full of stones. A label says \"CURSED. THIS WAY UP.\"", 1752, 1320, 70)
    for x, base in ((1370, 1262), (1696, 1262), (1440, 1436), (1690, 1420)):
        lantern(t, x, base)


# -- everything that grows ---------------------------------------------------------------------------------
def dressing(t):
    mushrooms(t, (10, 44, 690, 726), (6, 22, 664, 742), (2, 14, 712, 742), (7, 38, 1262, 676), (3, 18, 1288, 688), (6, 26, 1240, 938), (7, 26, 700, 960), (3, 16, 722, 970),
              (10, 40, 420, 1216), (2, 15, 444, 1226), (3, 18, 396, 1230), (7, 32, 1080, 1130), (2, 16, 1104, 1138), (6, 24, 862, 1120), (7, 30, 470, 740), (3, 16, 492, 748), (6, 24, 180, 720),
              (10, 38, 1180, 442), (2, 16, 1206, 452), (3, 17, 1158, 456), (7, 30, 760, 474), (6, 20, 1046, 480), (7, 34, 1720, 1090), (2, 16, 1696, 1100), (6, 26, 1500, 1090), (3, 16, 1520, 1098),
              (7, 30, 1244, 1440), (2, 15, 1266, 1448), (6, 24, 740, 1540), (3, 18, 88, 1330), (7, 28, 122, 980), (6, 22, 1306, 640), (3, 16, 1326, 648))
    t.ground.alpha_composite(drawn(FAIRY, 3, 74), (1180, 1496 - 40))
    for n, wide, x, base in ((8, 74, 560, 720), (7, 58, 1390, 1020), (6, 46, 800, 540), (8, 70, 520, 1160), (6, 44, 1130, 530), (7, 56, 700, 1220), (6, 44, 1790, 1010), (7, 54, 1350, 690)):
        low(t, FAIRY, n, wide, x, base, MIDDLE)
    for n, wide, x, base in ((4, 104, 600, 990), (5, 84, 1330, 940), (4, 100, 1290, 500), (5, 80, 790, 1190), (6, 60, 1770, 620), (5, 80, 160, 1160), (4, 96, 1700, 1180)):
        low(t, WOOD, n, wide, x, base, MIDDLE, True)
    for n, wide, x, base in ((7, 74, 574, 820), (8, 50, 470, 1010), (7, 70, 1390, 910), (8, 48, 1120, 1470), (7, 72, 800, 1480), (8, 46, 1240, 1290), (7, 66, 1260, 430), (8, 46, 700, 350)):
        t.stand(recolour(drawn(WOOD, n, wide), MIDDLE), x, base, depth=20)


PATHSIDE = 26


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
                kind = t.rng.randint(0, 5) if first == 0 else t.rng.randint(6, 9) if first == 6 else t.rng.randint(9, 12)
                im = tree_art(kind, "deep")
                gap = im.width * 0.46
                if any(abs(u - a) < gap and abs(v - b) < 34 for a, b in feet) or full(u - im.width * 0.42, v - im.height * 0.94, u + im.width * 0.42, v - im.height * 0.3) or full(u - im.width * 0.3, v - im.height * 0.3, u + im.width * 0.3, v + 6):
                    continue
                feet.append((u, v))
                tint = "pink" if v < 520 and u > PINK_FROM + 40 + t.rng.randint(-50, 60) else t.rng.choices(("deep", "middle", "golden"), (5, 3, 2))[0]
                t.stand(tree_art(kind, tint), u, v, depth=round(im.height * 0.2), solid=False)
    for _ in range(3200):
        x, y = t.rng.randint(10, W - 10), t.rng.randint(30, H - 6)
        n, wide = t.rng.choice(((15, 34), (16, 24), (15, 28), (21, 18), (20, 26)))
        if not keep[y, x] and not t.busy[max(0, y - 22):y + 4, max(0, x - wide // 2):x + wide // 2].any() and not t.snow[y, x]:
            low(t, GIANT, n, wide, x, y, PINK if x > PINK_FROM + 60 and y < 520 else MIDDLE)


def walls(t):
    """Nobody gets further into the trees than an arm's length."""
    walk = np.asarray(picture_of(t.open_ground).filter(ImageFilter.MinFilter(9))) > 0
    walk |= t.way | ellipse(t, CROWN[0], CROWN[1], RING[0], RING[1]) | t.snow & t.open_ground
    t.block(picture_of(~walk | t.pond), 8)
    for x, y, w, h in ((-10, 0, 16, H), (W - 4, 0, 14, 290), (W - 4, 372, 14, H - 372)):
        t.solid(x, y, w, h)
    t.door("Holon_Village", W - 8, 330, "left", (14, 76))


# -- who stands where --------------------------------------------------------------------------------------
PEOPLE = {
    "Locker": (742, 1394), "g1": (340, 1542), "g2": (372, 1552), "g3": (404, 1540), "w1": (1046, 952), "w2": (252, 862), "w3": (930, 350), "w4": (1486, 1284), "w5": (520, 424), "n1": (742, 656),
    "a1": (546, 1490), "a2": (1106, 1350), "a3": (962, 1422), "a4": (370, 948), "a5": (1480, 852), "a6": (722, 902), "b1": (846, 372), "b2": (1506, 402), "b3": (330, 424), "b4": (1196, 694),
    "c1": (1560, 1416), "c2": (1552, 1290), "c3": (1580, 822), "c4": (1360, 1402), "d1": (256, 966), "d2": (392, 900), "d3": (1030, 362), "d4": (1140, 936),
    "e1": (430, 356), "e2": (376, 1000), "e3": (884, 402), "e4": (1664, 1392), "e5": (824, 652)}


def marks(t):
    x, y = PLANE
    for name, at in {"Plane_Blue": PLANE, "Plane_Arrival": (x + 81, y + 196), "Pilot": (x + 40, y + 192), "Packs": (648, 1502), "Cloakroom_Front": (696, 1400), "Power_Tree_Middle": CROWN, "Tree_Front": (960, 990),
                     "Algernon": (1450, 392), "Algernon_Front": (1412, 396), "Edge": (1640, 346), "Way_On": (1860, 334), "Map_Spot": (372, 1508), "Ice_Spot": (400, 430), "Hole": (330, 402)}.items():
        t.marker(name, *at)
    for name, at in PEOPLE.items():
        t.marker(name, *at)


def glows(t):
    """The pools of light round mushrooms and stones, for Holon_Mirage_Forest.gd: [x, y, how wide, colour]."""
    with open(os.path.join(PROJECT, "Map_Data/Holon_Mirage_Forest_Glows.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(t.glows, f, separators=(",", ":"))


MAPS = {"Holon_Mirage_Forest": forest}
