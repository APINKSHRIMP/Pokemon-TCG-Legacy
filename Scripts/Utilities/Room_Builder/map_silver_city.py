"""Port Silver: a grey, built-up port city.

The railway comes in from the right on the white brick viaduct and stops behind the station. The main street runs from
edge to edge, closed at both ends; Quay Street loops off it round the shops, the fountain, the Neo hall and the Bakushin
tower. The flats stand on a lane in the north-west, the container port lies along the bottom left, the ferry and the small
boats in the middle, and the grey rock pools at the bottom right. From the fountain it is one straight walk between the
towers up to the lake. Whatever can be entered has a doormat and light in its door; everything else has its shutter down.
"""
import math
from random import Random

import numpy as np
from PIL import ImageDraw

import map_southern_island as isl
import rocks
from city_blocks import TOWERS, concrete, doormat, railing, railing_down, shop, tower, things, viaduct
from city_kit import HALF, WALK, PAVING, City, drawn, flip, noise, picture_of, quay_wall, shift, slabs
from room_kit import PROJECT, Image
from town_kit import PAINT, _tree_art_cached, recolour, split_shadow

W, H = 3520, 2400
MAIN = [(-80, 1000), (500, 1000), (1000, 962), (1500, 950), (2100, 950), (2700, 985), (3100, 1000), (3620, 1000)]
QUAY = [(560, 1004), (560, 1200), (560, 1440), (640, 1552), (780, 1560), (1500, 1560), (2300, 1560), (2740, 1560), (2890, 1546), (2970, 1430), (2970, 1200), (2970, 1004)]
LANE = [(1080, 960), (1080, 760), (1070, 640), (980, 600), (700, 600), (300, 600)]
DRIVE = [(1000, 1560), (1000, 1616)]
CIRCLE = (290, 600)
AXIS = 1760                                       # the lake path, the avenue and the fountain, all in one line
FOUNTAIN = (AXIS, 1268)
PORT = (0, 1632, 1560, 2080)
PROMENADE = 1780
LOWER = (1560, 1806, 2640, 1884)
PIER = (1990, 2054, 2270)                         # left, right, how far out
ROCKS = 2640                                      # from here on the coast is rock
STREET_EDGE = 1632                                # where the town ends above the port and the rocks
SHORE = [(2610, 1600), (3580, 1600), (3580, 2236), (3420, 2190), (3260, 2262), (3060, 2240), (2900, 2262), (2760, 2170), (2690, 2030), (2640, 1930), (2610, 1880)]
POOL = [(2884, 1858), (2924, 1792), (3034, 1768), (3174, 1774), (3294, 1798), (3338, 1858), (3304, 1920), (3194, 1950), (3054, 1958), (2934, 1926)]
VIADUCT = (2480, 560)                             # its end, and its upper edge
WALL_NORTH, WALL_SOUTH = 1092, 1652

STATION, HOTEL, TOWN_HALL, FLATS = (2640, 884), (2030, 876), (1530, 876), (640, 526)
MART, FOOD, GIFTS, PIER_NINE, NEO, TOWER = (815, 1250), (815, 1478), (890, 884), (2510, 1732), (2115, 1478), (2600, 1440)
BLUE, GREEN, RED, GOLD, STEEL = (92, 128, 190), (92, 150, 110), (196, 92, 80), (208, 176, 96), (158, 166, 186)


def shapes(t):
    t.start()
    w = t.where
    for points, half, walk, dashes in ((MAIN, HALF, WALK, True), (QUAY, HALF, WALK, True), (LANE, 34, 26, False), (DRIVE, 34, 0, False)):
        t.road(points, half, walk, dashes)
    cx, cy = CIRCLE
    w["road"] |= t.drawing(("round", cx - 70, cy - 58, cx + 70, cy + 58), ("box", 2850, 872, 3400, 926), ("box", 3300, 900, 3372, 960))
    high = t.drawing(("box", 0, 0, W, STREET_EDGE), ("box", *PORT), ("box", PORT[2], STREET_EDGE, ROCKS, PROMENADE))
    w["slab"] |= t.drawing(("box", PORT[0], WALL_SOUTH, PORT[2], PORT[3]), ("box", *LOWER), ("box", PIER[0], LOWER[3] - 4, PIER[1], PIER[2]),
                           ("box", 1604, 1072, 1916, 1488), ("box", 1916, 1100, 2320, 1488), ("box", 2520, 1444, 2680, 1488),
                           ("box", 2470, 890, 2800, 912), ("box", 2820, 800, 3490, 872), ("box", PORT[2], 1640, ROCKS, PROMENADE))
    # the only grass: along the path to the lake
    green = t.drawing(("box", AXIS - 92, 0, AXIS - 33, 430), ("box", AXIS + 33, 0, AXIS + 92, 430))
    w["walk"] |= high & ~green
    stone = isl.blob(t, SHORE, noise(t, 46, 5), 9, 0.3)
    low = stone | t.drawing(("box", *LOWER), ("box", PIER[0], LOWER[3] - 4, PIER[1], PIER[2]))
    w.update(high=high, low=low & ~high, land=high | low, stone=stone & ~high & ~t.drawing(("box", LOWER[0], PROMENADE, LOWER[2], LOWER[3])), green=green)
    t.yards = t.drawing(("box", 0, 0, AXIS - 104, 540), ("box", 0, 540, 176, 880), ("box", 180, 684, 1014, 880), ("box", 1152, 540, AXIS - 104, 872),
                        ("box", AXIS + 104, 0, W, 560), ("box", AXIS + 104, 560, 2470, 872), ("box", 0, WALL_NORTH, 486, WALL_SOUTH), ("box", 3046, WALL_NORTH, W, STREET_EDGE),
                        ("box", 660, WALL_NORTH, 1590, 1240), ("box", 760, 1340, 1590, 1470), ("box", 2336, WALL_NORTH, 2860, 1430))


# -- buildings -----------------------------------------------------------------------------------------
TALL = (("plain", None), ("cream", "concrete"), ("office", "steel"), ("round", None), ("cream", "sand"), ("stepped", None), ("plain", "slate"), ("office", "brown"),
        ("round", "steel"), ("cream", "brown"), ("stepped", "concrete"), ("office", None), ("plain", "soot"), ("stepped", "steel"), ("cream", "sage"))
LOW = (("tank", None), ("wings", "concrete"), ("flat", "brown"), ("drum", None), ("garden", None), ("twin", "sand"), ("tin", "concrete"), ("terrace", None), ("drum", "steel"), ("flat", "slate"))


def skyline(t, x0, x1, base, room, kinds=TALL, start=0, least=0.72):
    """A row of towers from x0 to x1, side by side, each as tall as chance and `room` allow, all shut."""
    rng = Random(start * 31 + base)
    row, k, taken = [], start, 0
    while True:
        kind, colour = kinds[k % len(kinds)]
        wide = rng.randint(104, 120) if kinds is TALL else {"wings": 146, "twin": 144, "terrace": 130, "drum": 112}.get(kind, 100)
        if taken + wide + 7 * len(row) > x1 - x0:
            break
        row.append((kind, colour, wide))
        taken += wide
        k += 1
    gap = (x1 - x0 - taken) / len(row)
    x = x0 + gap / 2
    for kind, colour, wide in row:
        sheet, n, _, step, there, _ = TOWERS[kind]
        im = things(sheet)[n - 1]
        most = there + math.floor((room * im.width / wide - im.height) / step)
        floors = max(3, min(most, there + 3) - rng.randint(0, round(most * (1 - least))))
        t.stand_up(tower(kind, wide, floors, colour), x + wide / 2, base)
        x += wide + gap


class Port(City):
    paving = recolour(PAVING, lambda c: (sum(c) / 3 * 0.93, sum(c) / 3 * 0.95, sum(c) / 3 * 1.0))

    def __init__(self, *size):
        super().__init__(*size)
        self.roofs = []          # (middle of the roof, its height on the map, base, width, height) of every building
        self.mats = []

    def street_lamp(self, x, base, *more):
        super().street_lamp(x, base, *more)
        self.take(x - 64, base - 46, x + 64, base + 30)

    def stand_up(self, im, cx, base, share=0.42, top=0.2, roof=0.12):
        self.front(im, cx, base, path=0, share=share, top=top)
        self.roofs += [(round(cx), round(base - im.height * (1 - roof)), base, im.width, im.height)]

    def open_shop(self, im, at, target, mat=BLUE, size=(30, 14), door=None, **more):
        """A place you can go into: its door is lit and has a mat in front of it."""
        self.front(im, *at, target=target, path=0, size=size, share=more.pop("share", 1), **more)
        self.roofs += [(round(at[0]), round(at[1] - im.height * 0.86), at[1], im.width, im.height)]
        glow = self.fronts[-1][4]
        if door:
            ImageDraw.Draw(glow).rectangle((im.width // 2 - door[0] // 2, im.height - door[1], im.width // 2 + door[0] // 2, im.height - 5), fill=(255, 226, 150, 255))
        self.mats.append((at, mat))
        self.take(at[0] - 40, at[1] - 4, at[0] + 40, at[1] + 60)


def buildings(t):
    # behind everything: towers all round
    skyline(t, 8, AXIS - 104, 292, 288, start=0)
    skyline(t, AXIS + 106, W - 6, 292, 288, start=5)
    skyline(t, 8, 566, 526, 292, start=3)
    skyline(t, 714, 1140, 526, 292, start=9)
    t.open_shop(tower("brick", 122, 10, None, shut=False), FLATS, "Port_Silver_Flats", RED, door=(26, 21), share=0.6)
    skyline(t, 8, 168, 700, 160, LOW, start=0)
    skyline(t, 8, 172, 880, 150, LOW, start=2)
    skyline(t, 1160, AXIS - 104, 526, 240, start=7)
    skyline(t, 1160, AXIS - 104, 716, 196, start=12)
    skyline(t, AXIS + 106, 2470, 500, 215, start=1)
    skyline(t, AXIS + 106, 2470, 696, 200, start=10)
    skyline(t, 2486, W - 6, 552, 270, start=4)
    # the main street, upper side
    for im, x in ((tower("tank", 100, 6, "brown"), 236), (shop("204_public_buildings", 2, 150, STEEL), 370), (shop("204_public_buildings", 6, 138), 524), (shop("204_public_buildings", 1, 132, GREEN), 668),
                  (tower("flat", 96, 6, "slate"), 790), (tower("garden", 66, 5), 980)):
        t.stand_up(im, x, 884)
    t.open_shop(shop("30b_city_shops", 2, 112), GIFTS, "Port_Silver_Gift_Shop", GREEN, door=(24, 28))
    t.stand_up(tower("flat", 96, 6, "brown"), 1206, 876)
    t.stand_up(shop("27b_hotel", 3, 150, GOLD), 1340, 876)
    t.open_shop(drawn("204_public_buildings", 4, 172, colours=44), TOWN_HALL, "Port_Silver_Town_Hall", BLUE, door=(22, 22))
    t.open_shop(drawn("27b_hotel", 1, 252, colours=48), HOTEL, "Port_Silver_Hotel", RED, door=(24, 20))
    t.stand_up(shop("30b_city_shops", 4, 112, GREEN), 2224, 876)
    t.stand_up(shop("205_cafes", 3, 118, RED), 2346, 882)
    t.open_shop(drawn("27b_hotel", 4, 300, colours=40), STATION, "Port_Silver_Station", BLUE, size=(36, 14), door=(22, 24))
    # the old estates at both ends of town
    skyline(t, 8, 482, 1352, 244, start=6)
    skyline(t, 8, 482, 1622, 256, start=11)
    skyline(t, 3052, W - 6, 1352, 244, start=8)
    skyline(t, 3052, W - 6, 1612, 250, start=13)
    # the shopping lane, both sides of it
    t.open_shop(card_mart(), MART, "Port_Silver_Card_Mart", BLUE, door=(24, 26))
    for im, x in ((tower("tank", 96, 5), 704), (shop("30b_city_shops", 6, 108, BLUE), 936), (tower("terrace", 128, 5), 1064), (shop("30_city_shops", 5, 112, BLUE), 1194),
                  (tower("drum", 108, 5, "steel"), 1314), (shop("30b_city_shops", 3, 112, RED), 1434), (tower("flat", 92, 6, "concrete"), 1546)):
        t.stand_up(im, x, 1250)
    t.open_shop(drawn("07_city_buildings", 3, 156), FOOD, "Port_Silver_Food_Hall", GREEN)
    for im, x in ((shop("30_city_shops", 1, 112, GOLD), 958), (tower("tin", 98, 5, "concrete"), 1072), (shop("204_public_buildings", 5, 140, BLUE), 1200), (tower("twin", 142, 5, "brown"), 1350), (shop("30_city_shops", 2, 112, RED), 1488)):
        t.stand_up(im, x, 1478)
    # the big hall, and the offices
    t.open_shop(drawn("08_tournament_hall", 1, 310), NEO, "Neo_Tournament_Reception", None, size=(40, 16), top=0.4)
    skyline(t, 2344, 2520, 1250, 150, LOW, start=1)
    skyline(t, 2690, 2856, 1250, 150, LOW, start=3)
    t.stand_up(tower("round", 116, 11, "steel"), 2412, 1446)
    t.stand_up(tower("stepped", 168, 11, "slate"), *TOWER, share=0.55)
    t.stand_up(tower("office", 118, 11, None), 2782, 1446)
    t.open_shop(drawn("07_city_buildings", 4, 158), PIER_NINE, "Port_Silver_Restaurant", BLUE, door=(26, 24))
    # the port's own
    for i, x in enumerate((78, 212, 420, 716)):
        t.stand_up(drawn("35_warehouses", (1, 2, 3, 2)[i], 128), x, 1786)
    t.stand_up(drawn("07_city_buildings", 2, 156), 866, 1786)
    t.stand_up(shop("07_city_buildings", 1, 140, STEEL), 1150, 1800)


def fences(t):
    """Everything that stands between the street and what is private."""
    concrete(t, 0, 176, 896)
    railing(t, 176, 572, 542, (290, 440))
    railing(t, 708, 1150, 542, (790, 940, 1080))
    railing_down(t, 574, 512, 544)
    railing_down(t, 706, 512, 544)
    railing_down(t, 176, 536, 892)
    concrete(t, 180, 1012, 690)
    railing_down(t, 1014, 672, 884)
    railing_down(t, 1150, 536, 876)
    # up to the lake
    for x in (AXIS - 98, AXIS + 98):
        railing_down(t, x, 16, 880)
    close_gaps(t, 884, 180, 1014)
    close_gaps(t, 876, 1154, AXIS - 98)
    close_gaps(t, 876, AXIS + 98, 2496)
    # the south side of the main street
    concrete(t, 0, 490, WALL_NORTH)
    concrete(t, 654, 1598, WALL_NORTH)
    concrete(t, 2330, 2876, WALL_NORTH)
    concrete(t, 3040, W, WALL_NORTH)
    railing_down(t, 490, WALL_NORTH - 6, WALL_SOUTH)
    railing_down(t, 3040, WALL_NORTH - 6, STREET_EDGE - 2)
    railing_down(t, 654, WALL_NORTH - 6, 1248)
    railing_down(t, 1598, WALL_NORTH - 6, 1248)
    railing_down(t, 1598, 1344, 1476)
    railing_down(t, 734, 1340, 1476)
    concrete(t, 734, 1598, 1354)
    close_gaps(t, 1250, 654, 1598)
    close_gaps(t, 1478, 734, 1598)
    # the offices
    railing_down(t, 2330, WALL_NORTH - 6, 1470)
    railing_down(t, 2870, WALL_NORTH - 6, 1470)
    railing(t, 2330, 2508, 1470, (2412,))
    railing(t, 2692, 2870, 1470, (2782,))
    railing_down(t, 2508, 1420, 1470)
    railing_down(t, 2692, 1420, 1470)
    # the port's wall, open where the lorries go in
    concrete(t, 0, 958, WALL_SOUTH)
    concrete(t, 1042, PORT[2], WALL_SOUTH)
    railing(t, 3044, W, STREET_EDGE - 2)
    # both ends of the main street
    for x, side in ((26, 1), (W - 26, -1)):
        railing_down(t, x, 912, 1094)
        for y in (978, 1028):
            t.thing(flip(drawn("33_parking", 3, 62)) if side < 0 else drawn("33_parking", 3, 62), x + side * 46, y, depth=12)


def close_gaps(t, base, x0, x1):
    """Walls between the houses of a row, so that nobody gets behind them."""
    at = x0
    for left, right in sorted((cx - im.width / 2, cx + im.width / 2) for im, cx, b, _, _ in t.fronts if abs(b - base) < 9 and x0 - 20 < cx < x1 + 20) + [(x1, x1)]:
        if left - at > 3:
            concrete(t, round(at) - 1, round(left) + 1, base - 4)
        at = max(at, right)


def card_mart():
    """The same shop as its neighbours, with three cards standing on the roof."""
    im = drawn("30_city_shops", 3, 116)
    px = im.load()
    roof = px[14, 36]
    for y in range(0, 52):
        for x in range(20, 96):
            r, g, b, a = px[x, y]
            if y < 24:
                px[x, y] = (0, 0, 0, 0)
            elif y < 52 and not (y > 46 and b < 120):
                px[x, y] = roof if y > 27 else (30, 28, 70, 255) if y == 24 else (176, 204, 240, 255)
    d = ImageDraw.Draw(im)
    for i, (x, lift, colour) in enumerate(((28, 4, (70, 130, 216)), (68, 4, (214, 76, 70)), (47, 0, (240, 188, 62)))):
        d.rounded_rectangle((x, 6 + lift, x + 21, 38 + lift), 2, fill=(248, 246, 236, 255), outline=(30, 28, 70, 255))
        d.rectangle((x + 3, 9 + lift, x + 18, 35 + lift), fill=colour + (255,))
        d.rectangle((x + 5, 12 + lift, x + 16, 21 + lift), fill=(250, 244, 220, 255))
        for y in (25, 29, 32):
            d.line((x + 5, y + lift, x + 15, y + lift), fill=tuple(round(v * 0.72) for v in colour) + (255,))
    return im


def land(t):
    """The sea, the streets, the closed yards, and the walls between high and low ground."""
    w = t.where
    isl.sea(t)
    t.fill("grass", 0, 0, t.w, t.h, picture_of(w["green"]))
    for k in ("walk", "slab", "road"):
        w[k] &= w["land"]
    w["walk"] &= ~w["stone"]
    t.lay_streets(slabs(t.rng))
    px = np.array(t.ground)
    dim = t.yards & ~w["road"]
    px[dim, :3] = np.round(px[dim, :3] * np.array((0.83, 0.84, 0.87)))
    t.ground = Image.fromarray(px)
    xs = np.indices((t.h, t.w))[1]
    face = quay_wall(t, w["high"] & (xs < ROCKS), level=w["high"]) & ~w["high"]
    lower = t.drawing(("box", *LOWER), ("box", PIER[0], LOWER[3] - 4, PIER[1], PIER[2]))
    quay_wall(t, lower & (xs < ROCKS - 6), 24, w["low"])
    t.face = face
    t.grass = w["green"]
    for x in (1700, 2300):
        stairs(t, x)
    t.open = [(1660, PROMENADE - 14, 1740, LOWER[1] + 14), (2260, PROMENADE - 14, 2340, LOWER[1] + 14)]


def stairs(t, cx):
    """From the promenade down to the lower quay."""
    im = drawn("34_quay_set", 6, 96)
    t.ground.alpha_composite(im, (cx - 48, PROMENADE - 12))
    for x in (cx - 48, cx + 34):
        t.solid(x, PROMENADE - 8, 14, im.height - 8)
    t.take(cx - 50, PROMENADE - 30, cx + 50, LOWER[1] + 40)


def shore(t):
    """The rock pools: bare grey rock down to the water, in ledges, and whatever the tide left behind."""
    stone = t.where["stone"]
    t.face |= rocks.raise_rock(t, stone, 17, shade=False)
    # lighter and darker patches, so that no pattern shows
    px = np.array(t.ground).astype(float)
    grain = noise(t, 58, 71) + noise(t, 21, 72) * 0.5
    px[stone & (grain > 0.42), :3] *= 1.05
    px[stone & (grain < -0.42), :3] *= 0.92
    t.ground = Image.fromarray(np.clip(np.round(px), 0, 255).astype(np.uint8))
    t.face |= rocks.raise_rock(t, t.where["high"] & (np.indices((t.h, t.w))[1] >= ROCKS), rocks.STEP, paint_top=False) & stone
    faces = np.zeros((t.h, t.w), dtype=bool)
    t.shelf = np.zeros_like(faces)
    for i, points in enumerate(([(2722, 1960), (2790, 1920), (2870, 1950), (2920, 2010), (2900, 2070), (2810, 2090), (2736, 2050)],
                                [(3380, 1700), (3460, 1684), (3580, 1684), (3580, 2060), (3470, 2050), (3410, 1960), (3396, 1830)])):
        top = rocks.rough_shape(t, points, 0.3, 8, 21 + i) & stone
        faces |= rocks.raise_rock(t, top)
        t.shelf |= top
    upper = rocks.rough_shape(t, [(3450, 1690), (3580, 1690), (3580, 1880), (3490, 1870), (3444, 1790)], 0.3, 7, 30) & t.shelf
    faces |= rocks.raise_rock(t, upper)
    t.shelf_edges = np.zeros_like(faces)
    for m in (t.shelf, upper):
        t.shelf_edges |= m & ~(shift(m, 7, 0) & shift(m, -7, 0) & shift(m, 0, 5))
    t.open += [rocks.steps_up(t, 2812, 2124, 76), rocks.steps_up(t, 3452, 2086, 76), rocks.steps_up(t, 2740, STREET_EDGE + 38, 92), rocks.steps_up(t, 2970, STREET_EDGE + 38, 92)]
    t.face |= faces
    px = np.array(t.ground).astype(float)
    px[t.shelf, :3] = np.clip(px[t.shelf, :3] * 1.07, 0, 255)
    t.ground = Image.fromarray(np.round(px).astype(np.uint8))
    # the one pool everybody fishes in, with nothing in it but water and fish
    pool = rocks.rough_shape(t, POOL, 0.35, 9, 44)
    rocks.big_pool(t, pool)
    t.pools = pool
    t.take(2860, 1730, 3370, 1990)
    for n, x, base, wide in ((9, 2830, 2012, 70), (8, 2756, 1850, 108), (10, 2990, 2130, 74), (9, 3190, 2150, 82), (10, 3330, 2090, 66), (10, 3400, 1770, 0)):
        if wide:
            im = drawn("10_rock_pools", n, wide)
            t.ground.alpha_composite(im, (x - wide // 2, base - im.height))
            t.solid(x - wide / 2 + 5, base - im.height + 6, wide - 10, im.height - 16)
            t.take(x - wide / 2, base - im.height, x + wide / 2, base)
    for n, x, y, wide in ((4, 2684, 1776, 58), (6, 2712, 1796, 30), (7, 2700, 1930, 22), (5, 2954, 2050, 44), (6, 2986, 2060, 28), (4, 3090, 2210, 66), (6, 3050, 2222, 30), (5, 3270, 2200, 46),
                          (7, 3300, 2210, 22), (4, 3350, 1750, 56), (6, 2872, 1722, 28), (5, 2880, 2190, 44), (4, 3120, 2060, 54), (7, 3150, 2070, 22), (5, 3390, 2150, 40)):
        rocks.boulder(t, n, x, y, wide)
        t.take(x - wide / 2, y - wide * 0.7, x + wide / 2, y)
    # shells and a starfish the sea has left in the hollows
    for n, x, y in ((18, 2700, 1710), (19, 3040, 2030), (17, 3230, 2030), (14, 3330, 2000), (13, 3100, 2110)):
        t.ground.alpha_composite(drawn("49_beach", n, 12), (x, y))
    grey_rock(t)


def grey_rock(t):
    """The drawn rocks are brown; here they are the grey of the harbour."""
    x0, y0 = ROCKS - 40, STREET_EDGE - 60
    here = t.where["stone"] | t.face | ~t.where["land"]
    for left, top, right, foot in t.open[2:]:
        here[round(top) - 6:round(foot), round(left) - 30:round(right) + 30] = True
    here = here[y0:, x0:]
    for im in (t.ground, t.over):
        px = np.array(im)
        part = px[y0:, x0:].astype(float)
        r, g, b = (part[:, :, i] for i in range(3))
        brown = here & (part[:, :, 3] > 0) & (r > b + 7) & (r < g + 70)
        v = (r * 0.36 + g * 0.5 + b * 0.14)[brown]
        part[brown, :3] = np.stack((v * 0.90 + 4, v * 0.95 + 5, v * 1.02 + 12), axis=1)
        px[y0:, x0:] = np.clip(np.round(part), 0, 255).astype(np.uint8)
        im.paste(Image.fromarray(px), (0, 0))


def port(t):
    """Cranes on the edge over the ship, containers where they can reach them, and room to drive between."""
    crane = drawn("1b_cranes", 1, 226)
    for x in (230, 560, 880):
        t.build(crane, x, 2070, depth=112, inset=8, solid=False)
        for side in (-100, 76):
            t.solid(x + side, 1958, 28, 34)
            t.solid(x + side, 2040, 28, 28)
        t.solid(x - 100, 2008, 204, 34)
        t.take(x - 116, 1670, x + 116, 2070)
    small = flip(drawn("1b_cranes", 2, 78))
    t.build(small, 1490, 2112, depth=90, inset=6)
    t.take(1440, 1910, 1540, 2120)
    red = drawn("1b_cranes", 3, 60)
    kinds = [red] + [recolour(red, by) for by in (lambda c: (c[2] * 0.9 + 10, c[0] * 0.55, c[0] * 0.95), lambda c: (c[0] * 0.55, c[0] * 0.72, c[2] * 0.9), lambda c: (c[0] * 1.02, c[0] * 0.82, c[2]))]
    for x, base, columns in ((395, 1880, (1,)), (395, 1960, (3,)), (720, 1880, (0,)), (720, 1960, (2,)), (74, 1880, (2, 0)), (1130, 1890, (1, 2, 0)), (1130, 1970, (3, 0, 1)), (1370, 1890, (2, 3)), (1370, 1970, (0, 2))):
        for i, k in enumerate(columns):
            u = x + (i - (len(columns) - 1) / 2) * 62
            t.build(kinds[k], u, base, depth=26, inset=1)
            if (i + base // 80) % 3 != 2:
                t.over.alpha_composite(kinds[(k + 1) % 4], (round(u - 30), base - 43 - 26))
            t.take(u - 32, base - 80, u + 32, base + 4)
    for n, x, base, wide in ((6, 316, 1800, 38), (5, 540, 1810, 36), (7, 620, 1810, 34), (8, 1250, 2050, 30), (6, 1262, 1806, 38)):
        t.thing(drawn("35_warehouses", n, wide), x, base)
    t.thing(drawn("35_warehouses", 9, 32), 60, 1980, depth=24)
    # the barrier is up: whoever wants to can walk in
    t.thing(drawn("31_city_street", 7, 9), 952, WALL_SOUTH + 8, depth=8)
    t.thing(drawn("31_city_street", 7, 9), 1048, WALL_SOUTH + 8, depth=8)
    for x in (52, 390, 720, 1010, 1130, 1250, 1360):
        t.thing(drawn("09_harbour_boats", 7, 15), x, 2074, depth=8)
    for x, y in ((316, 1840), (640, 1840), (960, 1860), (1250, 1850), (1420, 1812), (395, 2030), (720, 2030), (1010, 2040), (1310, 2040), (1530, 1950)):
        t.street_lamp(x, y, True, 2.6, 0.62)
    # lorries wait in their own bays by the gate
    d = ImageDraw.Draw(t.ground)
    for i in range(5):
        d.rectangle((1310 + i * 58, 1700, 1312 + i * 58, 1790), fill=PAINT)
    for i, n in ((0, 8), (1, 7), (3, 8)):
        vehicle(t, n, 1340 + i * 58, 1788, 42)


def vehicle(t, n, x, base, wide=38):
    im = drawn("33_parking", n, wide)
    t.ground.alpha_composite(Image.new("RGBA", (wide - 2, 7), (40, 32, 64, 80)), (round(x - wide / 2) + 3, base - 4))
    t.thing(im, x, base, depth=round(im.height * 0.7))


def car_park(t):
    """Beside the station, under the arches of the line: the taxis and whoever came by car to catch a train."""
    d = ImageDraw.Draw(t.ground)
    bays = 9
    for i in range(bays + 1):
        d.rectangle((2852 + i * 52, 812, 2854 + i * 52, 868), fill=PAINT)
    for i, kind in ((0, 6), (1, 6), (2, 6), (4, 5), (5, 7), (7, 5)):
        vehicle(t, kind, 2852 + i * 52 + 27, 864)
    t.thing(drawn("33_parking", 4, 16), 3340, 850)
    t.take(2820, 800, 3490, 940)
    concrete(t, 3376, W - 26, 932)
    concrete(t, 2830, 3290, 940)


def pit(t, kind, x, y):
    """A street tree in its own square of earth."""
    im = _tree_art_cached()[kind][0]
    box = split_shadow(im)[0].getbbox()
    middle, foot = (box[0] + box[2]) / 2, box[3]
    x, y = round((x - middle) / 16) * 16 + middle, round((y - foot) / 16) * 16 + foot
    t.lawn(round(x) - 15, y - 13, round(x) + 15, y + 6, 3)
    t.plant(kind, x, y, 28)


def avenue(t):
    """Pink trees round the fountain and down to the sea."""
    fx, fy = FOUNTAIN
    im = drawn("11_fountains", 1, 158)
    t.build(im, fx, fy + im.height // 2 + 6, depth=im.height - 24, inset=8)
    t.solid(fx - 54, fy - 62, 108, 20)
    t.take(fx - 84, fy - 80, fx + 84, fy + 86)
    for y in (1128, 1196, 1356, 1424):
        for side in (-1, 1):
            pit(t, "pink", AXIS + side * 122, y)
    for y in (1112, 1440):
        for side in (-1, 1):
            t.street_lamp(AXIS + side * 78, y)
    for side in (-1, 1):
        t.thing(drawn("31_city_street", 3, 34), AXIS + side * 122, 1262, depth=10)
    for x in (AXIS - 122, AXIS + 122):
        pit(t, "pink", x, 1712)


def square(t):
    """The bandstand and the raised beds between the fountain and the Neo hall."""
    t.build(drawn("32_city_plaza", 3, 104), 2010, 1226, depth=60, inset=6)
    t.take(1950, 1100, 2070, 1236)
    from old_crops import crop
    for i, x0 in enumerate((2128, 2188, 2248)):
        for j, y0 in enumerate((1112, 1176)):
            t.lawn(x0 - 3, y0 - 3, x0 + 51, y0 + 47, 3)
            t.nine_dirt(x0, y0, x0 + 48, y0 + 48)
            crop(t, x0, y0, (i * 2 + j) % 5)
            t.solid(x0, y0, 48, 40)
            t.take(x0 - 4, y0 - 6, x0 + 52, y0 + 52)
    for x in (1936, 2094, 2312):
        t.street_lamp(x, 1250)
    t.thing(drawn("32_city_plaza", 4, 42), 1944, 1130)


def furniture(t):
    """What a street needs, where it needs it."""
    for n, x, y, wide in ((6, 1440, 906, 74), (5, 1246, 902, 15), (5, 1396, 1268, 15), (3, 2510, 906, 34), (3, 2770, 906, 34), (4, 2476, 906, 15), (9, 1954, 892, 30), (9, 2106, 892, 30),
                          (9, 1450, 892, 30), (9, 1610, 892, 30), (3, 870, 1268, 34), (3, 1128, 1268, 34), (4, 1254, 1268, 15), (3, 1490, 1268, 34), (9, 1000, 1500, 30), (9, 1140, 1500, 30),
                          (3, 1716, 1664, 34), (3, 1810, 1664, 34), (3, 2120, 1664, 34), (3, 2340, 1664, 34), (4, 1840, 1664, 15), (10, 2160, 1664, 18), (9, 2424, 1746, 30), (9, 2596, 1746, 30),
                          (3, 2538, 1482, 34), (3, 2662, 1482, 34), (3, 430, 562, 34), (3, 850, 562, 34), (5, 716, 562, 15)):
        t.thing(drawn("31_city_street", n, wide), x, y, depth=12)
    for x in range(1600, 2420, 136):
        if abs(x - 1700) > 60 and abs(x - 2300) > 60:
            t.street_lamp(x, PROMENADE - 6)
    for i, y in enumerate(range(90, 860, 110)):
        t.street_lamp(AXIS + (-44 if i % 2 else 44), y)
    for x in (700, 950, 1200, 1440, 1580):
        t.street_lamp(x, 1270 if x != 1200 else 1346)
    for x, y in ((2446, 900), (2830, 900), (592, 562), (688, 562), (2530, 1470), (2670, 1470), (3440, 956), (90, 940), (2690, 1640), (3010, 1640)):
        t.street_lamp(x, y)
    for x in (1600, 1900, 2420, 2610):
        t.street_lamp(x, LOWER[3] - 8)
    for x in (1640, 1780, 2090, 2190, 2320, 2500):
        t.thing(drawn("09_harbour_boats", 7, 15), x, LOWER[3] - 6, depth=8)
    for y in (1980, 2110, 2230):
        t.street_lamp(PIER[0] + 12, y)
    for x, y in ((690, 1484),):
        pit(t, "round", x, y)
    for at, colour in t.mats:
        if colour:
            t.ground.alpha_composite(doormat(colour), (at[0] - 18, at[1] + 1))


def railway(t):
    """In from the right, from Celeste Harbour, and the buffers behind the station."""
    x0, top = VIADUCT
    t.rail, _ = viaduct(t, x0, top, W)
    stop = drawn("57_mine_inside", 8, 34)
    for y in (top + 3 * 16, top + 6 * 16):
        t.ground.alpha_composite(stop, (x0 + 8, y - 6))


def boats(t):
    """Everything afloat lies along something you can step off."""
    for n, x, wide in ((1, 1610, 66), (3, 1704, 96), (2, 1824, 104), (1, 1930, 62), (3, 2250, 96), (1, 2370, 66), (2, 2490, 100)):
        im = drawn("09_harbour_boats", n, wide)
        t.boat(im, x, LOWER[3] + 22 + im.height)
    train = PROJECT + "/Image_Assets/Map_Objects/Train/"
    gallop = Image.open(train + "Sea_Gallop.webp").convert("RGBA")
    x, base = PIER[1] + 10 + gallop.width // 2, 2260
    t.boat(gallop, x, base)
    t.extra["Boats/Moored"][2].alpha_composite(Image.open(train + "Sea_Gallop_Open_Lights.webp").convert("RGBA"), (x - gallop.width // 2, base - gallop.height))
    # the big one, under the cranes
    t.boat(drawn("1a_ship", 1, 720, colours=40), 500, 2356)
    for n, x, y in ((1, 2560, 2150), (4, 2480, 2300), (1, 1440, 2290)):
        t.boat(drawn("52_sea_things", n, 20), x, y)


def trees(t):
    for x, y in ((300, 760), (446, 752), (604, 744), (730, 756), (890, 760), (944, 776)):
        t.plant("round", x, y, 24)
    for i, y in enumerate((74, 140, 206, 272, 338, 404)):
        for side in (-1, 1):
            t.plant("round" if i % 2 else "large", AXIS + side * 64, y, 24)
    for y in (490, 590, 690, 790):
        for side in (-1, 1):
            pit(t, "round", AXIS + side * 66, y)


MARKERS = {"Station_Front": (2640, 910), "Hotel_Front": (2030, 896), "Rock_Pool_Olly": (3084, 1744), "Rock_Pool_Ellie": (3164, 1744), "Rock_Pool_Player": (3124, 1744),
           "Docks_Alexander": (984, 1806), "Docks_Bill": (1028, 1806), "Boat_Arrival": (2024, 2210), "Boat_Captain": (2036, 2060), "Lake_Entrance": (AXIS, 96),
           "Burglar_Start": (AXIS, 930), "Burglar_Escape": (AXIS - 40, 800), "Tower_Front": (2600, 1462), "Silver_Meet": (AXIS, 1080),
           "Gang_1": (708, 1286), "Gang_2": (780, 1300), "Gang_3": (850, 1286), "Gang_4": (930, 1304), "Gang_5": (1010, 1288), "Gang_6": (1110, 1304),
           "Gang_7": (1210, 1286), "Gang_8": (1320, 1304), "Gang_9": (1400, 1286), "Gang_10": (1500, 1304),
           "Gang_Street_1": (660, 640), "Gang_Street_2": (2180, 900), "Gang_Street_3": (2760, 1500), "Gang_Street_4": (1000, 1840)}


def places(t):
    t.door("Port_Silver_Lake", AXIS, 26, "below", (56, 20))
    t.fishing.append(("Fish_Down", 3124, 1750, 330, 30))
    for name, at in MARKERS.items():
        t.marker(name, *at)
    for text in READ:
        t.read(*text)


READ = (
    ("Sign_Station", "Port Silver Station\nThe next train is on time. We're as surprised as you are.", 2730, 880, 60),
    ("Sign_Hotel", "Silver Quay Hotel\nBreakfast is from seven. The pool is on the roof, so please use the stairs and not the window.", 2106, 872, 50),
    ("Sign_Bus_Stop", "Buses to everywhere\nEvery ten minutes, or three at once every half an hour.", 1440, 900, 70),
    ("Sign_Flats", "Quayside Flats\nNo ball games. That means you, number nine.", 686, 522, 30),
    ("Sign_Card_Mart", "Port Silver Card Mart\nNew packs in! Please open them in the shop, because we like to watch.", 856, 1244, 36),
    ("Sign_Cinema", "Tonight: a very long film about a lighthouse. Tomorrow: the other half.", 1340, 870, 90),
    ("Sign_Town_Hall", "Town Hall\nPlease take a ticket. If the ticket machine's broken, please take a ticket to report it.", 1590, 870, 40),
    ("Sign_Neo_Cup", "Home of the Neo Cup\nNo running, no shouting and no bending the cards.", 2060, 1472, 40),
    ("Sign_Tower", "Bakushin\nAll visitors must sign the book. Has anybody seen the book?", 2600, 1436, 60),
    ("Sign_Food_Hall", "Food Hall\nSmell everything. Pay for some of it.", 866, 1472, 40),
    ("Sign_Bakery", "Bakery\nWe bake all night, so please buy a bun and keep us awake.", 958, 1472, 60),
    ("Sign_Gifts", "Silver Gifts\nPresents for everybody you forgot about until now.", 930, 878, 30),
    ("Sign_Pier_Nine", "Pier Nine\nThere isn't a pier nine, and nobody's ever found the other eight.", 2562, 1726, 32),
    ("Sign_Harbour_Office", "Harbour Office\nPlease don't feed the cranes.", 1150, 1794, 80),
    ("Sign_Bandstand", "Bandstand\nBrass band every Sunday. Peace and quiet every Monday.", 2010, 1220, 50),
    ("Sign_Allotments", "Silver Allotments\nWe've counted the strawberries.", 2212, 1220, 60),
)


def walls(t):
    """Where nobody can walk."""
    w = t.where
    shut = ~w["land"] | t.face | t.pools | t.shelf_edges
    lip = w["high"] & ~(shift(w["high"], 4, 0) & shift(w["high"], -4, 0) & shift(w["high"], 0, -6))
    shut |= lip & (np.indices((t.h, t.w))[1] > 8) & (np.indices((t.h, t.w))[1] < t.w - 8)
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    t.solid(-T_, 0, T_ + 6, H)
    t.solid(W - 6, 0, T_ + 6, H)
    t.solid(0, -T_, AXIS - 40, T_ + 40)
    t.solid(AXIS + 40, -T_, W, T_ + 40)


T_ = 16


def city():
    t = Port("Port_Silver", W // 16, H // 16)
    t.spawn = (2640, 930)
    shapes(t)
    buildings(t)
    land(t)
    railway(t)
    shore(t)
    t.put_up()
    for n, x in ((0, 890), (0, 1530), (0, AXIS), (0, 2030), (0, 2640), (1, 860), (1, AXIS), (1, 2115), (1, 2600)):
        t.zebra(n, x)
    fences(t)
    avenue(t)
    square(t)
    car_park(t)
    port(t)
    furniture(t)
    trees(t)
    t.light_streets()
    boats(t)
    places(t)
    walls(t)
    return t


MAPS = {"Port_Silver": city}
