"""Port Silver: a harbour town on a bend of the coast.

One road comes in from the west, passes the station, the hotel and the town hall and leaves to the east. Quay Street
drops off it to the sea, runs past the shops and the Neo hall and climbs back up. The flats stand on a lane that ends
in a turning circle. The working port is in the south-west, the ferry and the small boats lie at the lower quay, and
east of that the quay gives way to the rock pools. Everybody walks from the town hall to the sea down the pink avenue.
"""
import math

import numpy as np
from PIL import ImageDraw

import map_southern_island as isl
import rocks
from city_kit import HALF, WALK, City, along, drawn, flip, noise, picture_of, quay_wall, shift, slabs
from room_kit import PROJECT, Image
from town_kit import PAINT, art, ch, flower, prop, recolour

W, H = 3520, 2304
MAIN = [(-80, 1010), (420, 1012), (700, 965), (1100, 905), (1600, 900), (2050, 930), (2450, 930), (2800, 872), (3100, 850), (3620, 850)]
QUAY = [(560, 990), (585, 1150), (650, 1310), (820, 1415), (1100, 1440), (1500, 1440), (2300, 1440), (2620, 1405), (2860, 1280), (2960, 1090), (2960, 860)]
LANE = [(2960, 850), (2950, 660), (2850, 520), (2620, 470), (2330, 470)]
DRIVE = [(860, 1424), (860, 1500)]
CIRCLE = (2310, 470)
LAKE_PATH = 1700
AVENUE, FOUNTAIN = 2200, (2200, 1186)
PORT = (0, 1548, 1560, 2010)
PROMENADE = 1590
LOWER = (1560, 1616, 2424, 1692)
PIER = (1916, 1980, 2052)            # left, right, how far out
COVE = [(2400, 1500), (2400, 1716), (2470, 1850), (2640, 1930), (2900, 1964), (3150, 1936), (3320, 1850), (3430, 1720), (3480, 1560), (3540, 1430), (3540, 940), (2400, 940)]
POOL = [(2890, 1560), (2930, 1494), (3040, 1470), (3180, 1476), (3300, 1500), (3344, 1560), (3310, 1622), (3200, 1652), (3060, 1660), (2940, 1628)]
GREENS = ("large", "round")

STATION, HOTEL, TOWN_HALL, FLATS = (340, 912), (975, 812), (1960, 842), (2480, 392)
MART, FOOD, GIFTS, PIER_NINE, NEO, TOWER = (870, 1152), (1000, 1356), (1282, 1356), (1430, 1356), (1862, 1352), (2700, 1286)


def shapes(t):
    t.start()
    w = t.where
    for points, half, walk, dashes in ((MAIN, HALF, WALK, True), (QUAY, HALF, WALK, True), (LANE, 34, 26, False), (DRIVE, 34, 0, False)):
        t.road(points, half, walk, dashes)
    cx, cy = CIRCLE
    w["road"] |= t.drawing(("round", cx - 70, cy - 58, cx + 70, cy + 58))
    w["walk"] |= t.drawing(("round", cx - 98, cy - 84, cx + 98, cy + 84))
    w["road"] |= t.drawing(("box", DRIVE[0][0] - 34, 1480, DRIVE[0][0] + 34, PORT[1] - 1))
    lane = 1190
    w["walk"] |= t.drawing(
        ("line", [(LAKE_PATH, -40), (LAKE_PATH, 880)], 60),                      # up to the lake
        ("line", [(640, 940), (640, 592), (LAKE_PATH, 592)], 40),                # the low flats' path
        ("line", [(610, lane), (1590, lane), (1590, 1400)], 56),                 # the shopping lane
        ("line", [(1560, 940), (1560, lane)], 44),
        ("line", [(1420, 592), (1420, 660)], 34),
        ("round", 1330, 446, 1470, 540), ("line", [(1400, 500), (1400, 592)], 34),
        ("box", 1560, 1500, 2424, PROMENADE),
        ("box", 1790, 846, 2136, 890), ("box", 200, 900, 480, 960), ("box", 900, 806, 1050, 870),
        ("box", AVENUE - 62, 960, AVENUE + 62, 1400), ("round", FOUNTAIN[0] - 150, FOUNTAIN[1] - 118, FOUNTAIN[0] + 150, FOUNTAIN[1] + 118),
        ("line", [(2480, 600), (2480, 520)], 34), ("line", [(2786, 660), (2940, 660)], 30))
    w["slab"] |= t.drawing(("box", *PORT), ("box", *LOWER), ("box", PIER[0], LOWER[3] - 4, PIER[1], PIER[2]), ("box", 2350, 584, 2700, 742),
                           ("box", 1716, 1346, 2010, 1380), ("box", 672, 1040, 792, 1150), ("box", 60, RAILS + 18, 622, RAILS + 48))
    # the way into each car park
    w["road"] |= t.drawing(("box", 2496, 480, 2552, 590), ("box", 620, 1076, 676, 1124))
    high = t.drawing(("shape", [(0, 0), (W, 0), (W, 1060), (3300, 1066), (3080, 1040), (2960, 1300), (2600, 1480), (2424, 1500), (2424, PROMENADE), (1560, PROMENADE),
                                (1560, PORT[3]), (0, PORT[3])]))
    wide = np.zeros_like(high)
    for line, half, _ in t.roads[:2]:
        wide |= t.drawing(("line", line, (half + WALK + 20) * 2))
    high |= wide & (np.indices((t.h, t.w))[1] > 2424)
    low = isl.blob(t, COVE, noise(t, 46, 5), 9, 0.3) | t.drawing(("box", *LOWER), ("box", PIER[0], LOWER[3] - 4, PIER[1], PIER[2]))
    w.update(high=high, low=low & ~high, land=high | low, islets=np.zeros_like(high))
    t.hard_later = w["walk"] | w["slab"] | w["road"]
    t.paths = []


def fronts(t):
    """Every building, standing back from the street it looks at."""
    t.front(drawn("27_hotel", 4, 200), *STATION, target="Port_Silver_Station", path=60, size=(44, 14))
    t.front(drawn("27_hotel", 1, 190), *HOTEL, target="Port_Silver_Hotel", path=44)
    t.front(drawn("27_hotel", 2, 150), *TOWN_HALL, target="Port_Silver_Town_Hall", path=44)
    for i, x in enumerate((716, 834, 1094, 1212)):
        t.front(drawn("28_flats_low", i + 1, 98), x, 560, share=0.45)
    for i, (x, y) in enumerate(((2350, 376), (FLATS), (2610, 392), (2744, 410), (3096, 762), (3226, 762), (3356, 762))):
        t.front(drawn("06_flats", (2, 1, 2, 3, 1, 2, 1)[i], 106), x, y, share=0.42, target="Port_Silver_Flats" if (x, y) == FLATS else None)
    t.front(card_mart(), *MART, target="Port_Silver_Card_Mart")
    t.front(drawn("27_hotel", 3, 146), 1022, 1152)
    for x, n in ((1164, 5), (1290, 4)):
        t.front(drawn("30_city_shops", n, 112), x, 1152)
    t.front(drawn("07_city_buildings", 3, 156), *FOOD, target="Port_Silver_Food_Hall")
    t.front(drawn("30_city_shops", 1, 112), 1148, 1356)
    t.front(drawn("30_city_shops", 2, 112), *GIFTS, target="Port_Silver_Gift_Shop")
    t.front(drawn("07_city_buildings", 4, 158), *PIER_NINE, target="Port_Silver_Restaurant")
    t.front(drawn("30_city_shops", 3, 112), 852, 1330)
    t.front(drawn("08_tournament_hall", 1, 310), *NEO, target="Neo_Tournament_Reception", path=0, size=(40, 16), share=1, top=0.4)
    t.front(drawn("29_office_towers", 1, 104), 2450, 1356, share=0.4)
    t.front(drawn("29_office_towers", 3, 110), 2576, 1332, share=0.4)
    t.front(drawn("29_office_towers", 2, 132), *TOWER, share=0.4)
    # the port's own
    for i, x in enumerate((86, 222, 452)):
        t.front(drawn("35_warehouses", i + 1, 130), x, 1668, path=0)
    t.front(drawn("07_city_buildings", 2, 170), 620, 1668, path=0)
    t.front(drawn("07_city_buildings", 1, 140), 1066, 1690, path=0)
    for x0, y0, x1, y1 in t.paths:
        t.where["walk"][y0:y1, x0:x1] = True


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
    """The sea, the grass, the sand of the cove, the streets, and the walls between high and low ground."""
    w = t.where
    isl.sea(t)
    t.fill("grass", 0, 0, t.w, t.h, picture_of(w["high"]))
    px = np.array(t.ground)
    sand = np.array(t.pattern(isl.SAND, t.w, t.h))
    px[w["low"]] = sand[w["low"]]
    out = isl.away(~w["land"], 12)
    wet = w["low"] & (out < 6)
    px[wet] = isl.WET + (255,)
    px[w["low"] & (out < 2)] = (204, 190, 146, 255)
    t.ground = Image.fromarray(px)
    hard = w["walk"] | w["slab"] | w["road"]
    for k in ("walk", "slab", "road"):
        w[k] &= w["land"]
    t.lay_streets(slabs(t.rng))
    # built walls along the port, the promenade and the lower quay; the cove has a cliff
    xs = np.indices((t.h, t.w))[1]
    built = w["high"] & (xs < 2424)
    face = quay_wall(t, built, level=w["high"])
    face &= ~w["high"]
    lower = t.drawing(("box", *LOWER), ("box", PIER[0], LOWER[3] - 4, PIER[1], PIER[2]))
    quay_wall(t, lower & (xs < 2416), 24, w["low"])
    cliff = rocks.raise_rock(t, w["high"] & (xs >= 2424), rocks.STEP, paint_top=False)
    t.face = face | (cliff & w["low"])
    t.grass = w["high"] & ~hard & ~t.face
    for x in (1690, 2310):
        stairs(t, x)
    t.open = [(1650, PROMENADE - 14, 1730, LOWER[1] + 14), (2270, PROMENADE - 14, 2350, LOWER[1] + 14)]


def stairs(t, cx):
    """From the promenade down to the lower quay."""
    im = drawn("34_quay_set", 6, 96)
    t.ground.alpha_composite(im, (cx - 48, PROMENADE - 12))
    for x in (cx - 48, cx + 34):
        t.solid(x, PROMENADE - 8, 14, im.height - 8)
    t.take(cx - 50, PROMENADE - 30, cx + 50, LOWER[1] + 40)


def coves(t):
    """The rock pools: sand, shelves of rock at two heights, and whatever the tide left behind."""
    coarse = 0.3
    shelves = [([(2600, 1690), (2660, 1640), (2790, 1636), (2860, 1690), (2840, 1760), (2740, 1786), (2630, 1770)], (2650, 1816)),
               ([(3120, 1180), (3200, 1130), (3400, 1120), (3530, 1130), (3530, 1330), (3420, 1356), (3260, 1340), (3140, 1280)], (3300, 1386))]
    faces = np.zeros((t.h, t.w), dtype=bool)
    t.shelf = np.zeros_like(faces)
    for i, (points, foot) in enumerate(shelves):
        top = rocks.rough_shape(t, points, coarse, 8, 21 + i) & t.where["low"]
        faces |= rocks.raise_rock(t, top)
        t.shelf |= top
    upper = rocks.rough_shape(t, [(3300, 1150), (3400, 1128), (3530, 1130), (3530, 1236), (3400, 1250), (3310, 1220)], coarse, 7, 30) & t.shelf
    faces |= rocks.raise_rock(t, upper)
    t.shelf_edges = np.zeros_like(faces)
    for m in (t.shelf, upper):
        t.shelf_edges |= m & ~(shift(m, 7, 0) & shift(m, -7, 0) & shift(m, 0, 5))
    t.open.append(rocks.steps_up(t, 2740, 1822, 76))
    t.open.append(rocks.steps_up(t, 3250, 1384, 76))
    t.open.append(rocks.steps_up(t, 3400, 1284, 64))
    # the way down from the street
    t.open.append(rocks.steps_up(t, 2560, 1536, 92))
    t.open.append(rocks.steps_up(t, 3120, 1096, 84))
    t.where["walk"][1060:1062, 3090:3150] = False
    t.face |= faces
    # the one pool everybody fishes in, with nothing in it but water and fish
    pool = rocks.rough_shape(t, POOL, 0.35, 9, 44)
    rocks.big_pool(t, pool)
    t.pools = pool
    t.take(2860, 1440, 3380, 1690)
    for n, x, base, wide in ((9, 2716, 1712, 74), (8, 2540, 1826, 112), (10, 2990, 1830, 74), (9, 3216, 1812, 80), (10, 3440, 1470, 68), (10, 3350, 1186, 62), (8, 2990, 1384, 108)):
        im = drawn("10_rock_pools", n, wide)
        t.ground.alpha_composite(im, (x - wide // 2, base - im.height))
        t.solid(x - wide / 2 + 5, base - im.height + 6, wide - 10, im.height - 16)
        t.take(x - wide / 2, base - im.height, x + wide / 2, base)
    for n, x, y, wide in ((4, 2456, 1716, 60), (6, 2500, 1742, 30), (7, 2640, 1880, 22), (5, 2900, 1762, 42), (6, 2936, 1774, 28), (4, 3130, 1890, 64), (6, 3084, 1904, 30),
                          (5, 3380, 1716, 44), (7, 3410, 1730, 22), (4, 3470, 1420, 60), (6, 2830, 1500, 30), (5, 2880, 1880, 42), (4, 3056, 1240, 58), (7, 3090, 1254, 22), (7, 2700, 1560, 22)):
        rocks.boulder(t, n, x, y, wide)
        t.take(x - wide / 2, y - wide * 0.7, x + wide / 2, y)
    for n, x, y in ((18, 2620, 1610), (19, 2800, 1860), (17, 3060, 1770), (13, 3280, 1760), (12, 2690, 1900), (19, 3000, 1290), (14, 3420, 1590)):
        im = drawn("49_beach", n, 12)
        t.ground.alpha_composite(im, (x, y))


def port(t):
    """Cranes on the edge, containers where they can reach them, and room to drive between."""
    crane = drawn("1b_cranes", 1, 226)
    for x in (330, 760):
        t.build(crane, x, 2000, depth=112, inset=8, solid=False)
        for side in (-100, 76):
            t.solid(x + side, 1888, 28, 34)
            t.solid(x + side, 1970, 28, 28)
        t.solid(x - 100, 1938, 204, 34)
        t.take(x - 116, 1600, x + 116, 2000)
    small = flip(drawn("1b_cranes", 2, 78))
    t.build(small, 1470, 2042, depth=90, inset=6)
    t.take(1420, 1840, 1520, 2050)
    red = drawn("1b_cranes", 3, 60)
    kinds = [red] + [recolour(red, by) for by in (lambda c: (c[2] * 0.9 + 10, c[0] * 0.55, c[0] * 0.95), lambda c: (c[0] * 0.55, c[0] * 0.72, c[2] * 0.9), lambda c: (c[0] * 1.02, c[0] * 0.82, c[2]))]
    for x, base, columns in ((548, 1800, (0, 1)), (548, 1880, (2, 3)), (1000, 1830, (1, 2, 0)), (1000, 1910, (3, 0, 1)), (1220, 1830, (2, 3)), (1220, 1910, (0, 2)), (130, 1800, (3, 1))):
        for i, k in enumerate(columns):
            u = x + (i - (len(columns) - 1) / 2) * 62
            t.build(kinds[k], u, base, depth=26, inset=1)
            if (i + base // 80) % 3 != 2:
                t.over.alpha_composite(kinds[(k + 1) % 4], (round(u - 30), base - 43 - 26))
            t.take(u - 32, base - 80, u + 32, base + 4)
    for n, x, base, wide in ((6, 178, 1700, 38), (5, 60, 1716, 36), (7, 668, 1700, 34), (8, 1380, 1990, 30), (6, 1180, 1690, 38)):
        t.thing(drawn("35_warehouses", n, wide), x, base)
    t.thing(drawn("35_warehouses", 9, 32), 60, 1850, depth=24)
    t.build(drawn("33_parking", 3, 62), DRIVE[0][0] - 4, PORT[1] + 4, depth=8, inset=20, solid=False)
    for x in (52, 190, 480, 610, 900, 1010, 1130, 1250, 1360):
        t.thing(drawn("09_harbour_boats", 7, 15), x, 2004, depth=8)
    for x, y in ((452, 1740), (700, 1740), (900, 1740), (1160, 1740), (1340, 1740), (60, 1890), (548, 1990), (960, 1990), (1300, 1990), (1530, 1840)):
        t.street_lamp(x, y, True, 2.6, 0.62)
    # lorries wait in their own bays by the gate
    d = ImageDraw.Draw(t.ground)
    for i in range(5):
        x = 1240 + i * 58
        d.rectangle((x - 29, 1600, x - 27, 1690), fill=PAINT)
    d.rectangle((1240 + 5 * 58 - 29, 1600, 1240 + 5 * 58 - 27, 1690), fill=PAINT)
    for i, n in ((0, 8), (1, 7), (3, 8)):
        vehicle(t, n, 1240 + i * 58, 1690, 42)


def vehicle(t, n, x, base, wide=38):
    im = drawn("33_parking", n, wide)
    t.ground.alpha_composite(Image.new("RGBA", (wide - 2, 7), (40, 32, 64, 80)), (round(x - wide / 2) + 3, base - 4))
    t.thing(im, x, base, depth=round(im.height * 0.7))


def car_parks(t):
    d = ImageDraw.Draw(t.ground)
    for x0, y0, n, cars in ((2366, 592, 6, {0: 5, 1: 7, 3: 6, 5: 5}), (2366, 684, 6, {1: 5, 2: 9, 4: 7}), (682, 1048, 2, {0: 5}), (682, 1100, 0, {})):
        for i in range(n + 1 if n else 0):
            d.rectangle((x0 + i * 52, y0, x0 + i * 52 + 2, y0 + 52), fill=PAINT)
        for i, kind in cars.items():
            vehicle(t, kind, x0 + i * 52 + 27, y0 + 52)
    t.thing(drawn("33_parking", 4, 16), 2686, 610)
    t.take(2350, 584, 2700, 742)
    for x, y in ((2360, 744), (2690, 744), (2524, 744), (668, 1156), (796, 1156)):
        t.street_lamp(x, y)


def avenue(t):
    """Pink trees down both sides from the town hall to the sea, opening round the fountain half-way."""
    fx, fy = FOUNTAIN
    im = drawn("11_fountains", 1, 150)
    t.build(im, fx, fy + im.height // 2 + 6, depth=im.height - 24, inset=8)
    t.solid(fx - 52, fy - 58, 104, 20)
    t.take(fx - 80, fy - 74, fx + 80, fy + 80)
    for y in (1026, 1090, 1330):
        for side in (-1, 1):
            t.plant("pink", AVENUE + side * 88, y, 30)
    for a in (-150, -30, 30, 150):
        u, v = fx + 188 * math.cos(math.radians(a)), fy + 128 * math.sin(math.radians(a))
        t.plant("pink", u, v + 20, 30)
    for y in (1050, 1322):
        for side in (-1, 1):
            t.street_lamp(AVENUE + side * 52, y)
    for a in (40, 140, 220, 320):
        t.street_lamp(fx + 128 * math.cos(math.radians(a)), fy + 96 * math.sin(math.radians(a)) + 10)
    for x in (fx - 112, fx + 112):
        t.thing(drawn("31_city_street", 3, 34), x, fy + 14, depth=10)


def parks(t):
    """The pond by the hotel, the bandstand, the allotments and the green by the flats."""
    cx, cy = 1420, 722
    pond = isl.blob(t, [(cx + 128 * math.cos(a / 8 * math.pi), cy + 54 * math.sin(a / 8 * math.pi)) for a in range(16)], noise(t, 40, 12), 9, 0.4)
    t.fill("pond", 0, 0, t.w, t.h, picture_of(pond))
    px = np.array(t.ground)
    rim = (shift(pond, 1, 0) | shift(pond, -1, 0) | shift(pond, 0, 1) | shift(pond, 0, -1)) & ~pond
    px[rim] = (94, 148, 66, 255)
    px[pond & ~shift(pond, 0, 5)] = (96, 78, 60, 255)
    px[pond & ~shift(pond, 0, 6) & shift(pond, 0, 5)] = (206, 236, 246, 255)
    t.ground = Image.fromarray(px)
    t.pond = pond
    t.take(cx - 150, cy - 80, cx + 150, cy + 76)
    for x, y, name in ((1356, 734, "lily"), (1372, 744, "pads"), (1480, 706, "lily"), (1466, 716, "pads")):
        t.ground.alpha_composite(prop(name), (x, y))
    t.build(drawn("32_city_plaza", 3, 104), 1400, 520, depth=60, inset=6)
    t.take(1340, 390, 1460, 530)
    for x, y in ((1330, 806), (1510, 806), (1300, 576), (1540, 576)):
        t.thing(drawn("31_city_street", 3, 34), x, y, depth=10)
    # allotments
    from old_crops import crop
    for i, x0 in enumerate((1800, 1864, 1928, 1992, 2056)):
        for j, y0 in enumerate((410, 480)):
            t.nine_dirt(x0, y0, x0 + 48, y0 + 48)
            crop(t, x0, y0, (i + j * 4) % 5)
            t.take(x0 - 2, y0 - 2, x0 + 52, y0 + 50)
    t.where["path"] = t.drawing(("line", [(1720, 556), (2110, 556)], 26))
    # flower beds in drawn stone
    for n, x, y, wide in ((6, 1838, 838, 96), (6, 2064, 838, 96), (5, 620, 880, 56), (5, 2830, 640, 56)):
        t.thing(drawn("32_city_plaza", n, wide), x, y)
    t.build(drawn("32_city_plaza", 2, 60), 2166, 846, depth=70, inset=4)
    t.take(2130, 720, 2200, 856)
    t.thing(drawn("32_city_plaza", 4, 46), 1780, 1040)


def furniture(t):
    """What a street needs, where it needs it."""
    for n, x, y, wide in ((6, 1230, 832, 74), (6, 2060, 1378, 74), (5, 500, 938, 15), (5, 1660, 1182, 15), (3, 250, 938, 34), (3, 436, 938, 34), (4, 220, 940, 15), (9, 920, 830, 30), (9, 1032, 830, 30),
                          (3, 1230, 1218, 34), (3, 1470, 1218, 34), (4, 1264, 1218, 15), (9, 1060, 1218, 30), (9, 1350, 1218, 30), (9, 1736, 1374, 30), (9, 1990, 1374, 30),
                          (3, 1620, 1530, 34), (3, 1830, 1530, 34), (3, 2060, 1530, 34), (3, 2220, 1530, 34), (4, 1866, 1530, 15), (10, 2100, 1530, 18), (9, 2400, 1530, 30)):
        t.thing(drawn("31_city_street", n, wide), x, y, depth=12)
    for x in range(1600, 2420, 136):
        if abs(x - 1690) > 60 and abs(x - 2310) > 60:
            t.street_lamp(x, PROMENADE - 6)
    for x, y in ((LAKE_PATH - 36, 80), (LAKE_PATH + 36, 200), (LAKE_PATH - 36, 320), (LAKE_PATH + 36, 440), (LAKE_PATH - 36, 552), (LAKE_PATH + 36, 700), (LAKE_PATH - 36, 820), (660, 760), (900, 622), (1160, 622), (1310, 540), (1500, 540), (1560, 760),
                 (760, 1224), (980, 1224), (1190, 1224), (1420, 1224), (1530, 1080), (1624, 1300), (1700, 1100), (1940, 1090), (1880, 540), (2090, 570), (2840, 700)):
        t.street_lamp(x, y)
    for x in (1600, 1870, 2400):
        t.street_lamp(x, LOWER[3] - 8)
    for x in (1640, 1780, 2016, 2150, 2280):
        t.thing(drawn("09_harbour_boats", 7, 15), x, LOWER[3] - 6, depth=8)
    for y in (1780, 1900, 2020):
        t.street_lamp(PIER[0] + 12, y)


def railway(t):
    """In from the west, and the buffers behind the station."""
    rail, stop = drawn("57_mine_inside", 1, 60), drawn("57_mine_inside", 8, 60)
    y = RAILS - 26
    t.ground.paste((150, 142, 134, 255), (0, y - 4, 610, y + rail.height + 6))
    for x in range(0, 610):
        for v, c in ((y - 4, (112, 106, 100, 255)), (y + rail.height + 5, (112, 106, 100, 255))):
            t.ground.putpixel((x, v), c)
    for x in range(0, 560, 52):
        t.ground.alpha_composite(rail.crop((4, 0, 56, rail.height)), (x, y))
    t.ground.alpha_composite(stop, (560, y))
    t.solid(0, y - 6, 620, rail.height + 14)
    t.take(0, y - 60, 630, y + rail.height + 10)
    t.take(0, RAILS + 14, 624, RAILS + 60)
    for x in (90, 560):
        t.street_lamp(x, RAILS + 44)
    for x in (160, 490):
        t.thing(drawn("31_city_street", 3, 34), x, RAILS + 40, depth=10)


RAILS = 724


def boats(t):
    """Everything afloat lies along something you can step off."""
    for n, x, wide in ((1, 1610, 66), (3, 1704, 96), (2, 1824, 104), (1, 2070, 66), (3, 2166, 96), (1, 2272, 66), (2, 2366, 100)):
        im = drawn("09_harbour_boats", n, wide)
        t.boat(im, x, LOWER[3] + 22 + im.height)
    train = PROJECT + "/Image_Assets/Map_Objects/Train/"
    gallop = Image.open(train + "Sea_Gallop.webp").convert("RGBA")
    x, base = PIER[1] + 10 + gallop.width // 2, 2042
    t.boat(gallop, x, base)
    t.extra["Boats/Moored"][2].alpha_composite(Image.open(train + "Sea_Gallop_Open_Lights.webp").convert("RGBA"), (x - gallop.width // 2, base - gallop.height))
    # the big one, on her way in
    t.boat(drawn("1a_ship", 1, 640, colours=40), 3090, 2272)
    for n, x, y in ((1, 2560, 2110), (4, 2560, 2250)):
        t.boat(drawn("52_sea_things", n, 20), x, y)


def trees(t):
    # the woods to the north, thinning towards the town
    t.grow(GREENS, 20, 66, 1640, 330, 66, 54, keep=30, loose=5)
    t.grow(GREENS, 1770, 66, W - 20, 124, 66, 54, keep=30, loose=5)
    t.grow(GREENS, 1770, 178, 2240, 330, 66, 54, keep=30, loose=5)
    t.grow(GREENS, 2830, 178, W - 20, 480, 66, 54, keep=30, loose=5)
    t.grow(GREENS, 20, 1126, 540, 1500, 66, 54, keep=30, loose=5)
    t.grow(GREENS, 20, 384, 590, 640, 66, 54, keep=30, loose=5)
    for x, y in ((40, 860), (120, 900), (560, 880), (700, 800), (800, 850), (1130, 830), (1240, 700), (1620, 660), (1620, 760), (1590, 460), (1500, 420), (1280, 440), (700, 690), (820, 720),
                 (1760, 640), (1850, 680), (2200, 640), (2280, 700), (2280, 820), (2420, 850), (2560, 850), (2700, 820), (2820, 780), (2850, 600), (2720, 580), (2760, 700),
                 (690, 1490),
                 (1700, 1080), (1990, 1090), (2060, 1040), (2340, 1060), (2440, 1030), (2560, 1020), (2820, 1090), (2860, 1010), (2050, 1290), (2340, 1290),
                 (3070, 940), (3170, 1000), (3280, 960), (3380, 1000), (3480, 960), (1400, 1080), (1450, 1130), (1510, 1080)):
        if t.green(x - 14, y - 10, x + 14, y + 4) and t.free(x - 28, y - 58, x + 28, y + 6):
            t.plant(t.rng.choice(GREENS), x, y, 28)
    # a few flowers in the grass, away from the paths
    grass = shift(t.grass, 14, 10) & shift(t.grass, -20, -20) & t.grass
    for x, y in ((760, 660), (1180, 800), (1540, 700), (1330, 640), (1800, 770), (2070, 780), (2300, 1040), (2100, 1300), (1760, 1080), (2640, 1080), (2800, 560), (3240, 930)):
        kind = t.rng.choice((0, 3, 5, 9))
        for _ in range(t.rng.randint(5, 8)):
            u, v = x + round(t.rng.gauss(0, 22)), y + round(t.rng.gauss(0, 13))
            if grass[v, u] and t.free(u, v, u + 16, v + 16):
                t.ground.alpha_composite(flower(kind), (u, v))


MARKERS = {"Station_Front": (340, 952), "Hotel_Front": (975, 846), "Rock_Pool_Olly": (3090, 1446), "Rock_Pool_Ellie": (3170, 1446), "Rock_Pool_Player": (3130, 1446),
           "Docks_Alexander": (950, 1740), "Docks_Bill": (994, 1740), "Boat_Arrival": (1960, 1990), "Boat_Captain": (1936, 1830), "Lake_Entrance": (1700, 96),
           "Burglar_Start": (1220, 962), "Burglar_Escape": (1660, 850), "Tower_Front": (2700, 1310), "Silver_Meet": (1560, 1060),
           "Gang_1": (708, 1186), "Gang_2": (780, 1200), "Gang_3": (850, 1186), "Gang_4": (930, 1204), "Gang_5": (1010, 1188), "Gang_6": (1110, 1204),
           "Gang_7": (1210, 1186), "Gang_8": (1320, 1204), "Gang_9": (1400, 1186), "Gang_10": (1500, 1204),
           "Gang_Street_1": (660, 610), "Gang_Street_2": (2060, 868), "Gang_Street_3": (2850, 1330), "Gang_Street_4": (860, 1740)}


def places(t):
    t.door("Port_Silver_Lake", LAKE_PATH, 26, "below", (56, 20))
    t.fishing.append(("Fish_Down", 3130, 1452, 330, 30))
    for name, at in MARKERS.items():
        t.marker(name, *at)
    for text in READ:
        t.read(*text)


READ = (
    ("Sign_Station", "Port Silver Station\nThe next train is on time. We're as surprised as you are.", 420, 908, 60),
    ("Sign_Hotel", "Silver Quay Hotel\nBreakfast is from seven. The pool is on the roof, so please use the stairs and not the window.", 1040, 806, 50),
    ("Sign_Bus_Stop", "Buses to everywhere\nEvery ten minutes, or three at once every half an hour.", 1230, 824, 70),
    ("Sign_Flats", "Quayside Flats\nNo ball games. That means you, number nine.", 2520, 386, 30),
    ("Sign_Card_Mart", "Port Silver Card Mart\nNew packs in! Please open them in the shop, because we like to watch.", 910, 1146, 36),
    ("Sign_Cinema", "Tonight: a very long film about a lighthouse. Tomorrow: the other half.", 1022, 1146, 90),
    ("Sign_Town_Hall", "Town Hall\nPlease take a ticket. If the ticket machine's broken, please take a ticket to report it.", 2014, 836, 40),
    ("Sign_Neo_Cup", "Home of the Neo Cup\nNo running, no shouting and no bending the cards.", 1810, 1346, 40),
    ("Sign_Tower", "Bakushin\nAll visitors must sign the book. Has anybody seen the book?", 2742, 1280, 36),
    ("Sign_Food_Hall", "Food Hall\nSmell everything. Pay for some of it.", 1052, 1350, 40),
    ("Sign_Bakery", "Bakery\nWe bake all night, so please buy a bun and keep us awake.", 1148, 1350, 60),
    ("Sign_Gifts", "Silver Gifts\nPresents for everybody you forgot about until now.", 1320, 1350, 30),
    ("Sign_Pier_Nine", "Pier Nine\nThere isn't a pier nine, and nobody's ever found the other eight.", 1484, 1350, 40),
    ("Sign_Harbour_Office", "Harbour Office\nPlease don't feed the cranes.", 1066, 1684, 80),
    ("Sign_Bandstand", "Bandstand\nBrass band every Sunday. Peace and quiet every Monday.", 1400, 514, 50),
    ("Sign_Allotments", "Silver Allotments\nWe've counted the strawberries.", 1952, 526, 60),
)


def walls(t):
    """Where nobody can walk."""
    w = t.where
    shut = ~w["land"] | t.face | t.pools | t.pond | t.shelf_edges
    lip = w["high"] & ~(shift(w["high"], 4, 0) & shift(w["high"], -4, 0) & shift(w["high"], 0, -6))
    shut |= lip & (np.indices((t.h, t.w))[1] > 8) & (np.indices((t.h, t.w))[1] < t.w - 8)
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    t.solid(-T_, 0, T_ + 6, H)
    t.solid(W - 6, 0, T_ + 6, H)
    t.solid(0, -T_, LAKE_PATH - 40, T_ + 40)
    t.solid(LAKE_PATH + 40, -T_, W, T_ + 40)


T_ = 16


def city():
    t = City("Port_Silver", W // 16, H // 16)
    t.spawn = (340, 950)
    shapes(t)
    fronts(t)
    land(t)
    railway(t)
    coves(t)
    for n, x in ((0, 340), (0, 975), (0, 1560), (0, 1960), (0, 2200), (1, 1000), (1, 1590), (1, 1862), (1, 2200), (1, 2562)):
        t.zebra(n, x)
    avenue(t)
    parks(t)
    car_parks(t)
    port(t)
    furniture(t)
    t.light_streets()
    trees(t)
    t.put_up()
    boats(t)
    places(t)
    walls(t)
    return t


MAPS = {"Port_Silver": city}


def pond(t, cx, cy, rx, ry, water="pond"):
    """A round garden pond with a stone rim."""
    d = ImageDraw.Draw(t.ground)
    for grow, colour in ((6, (92, 100, 104, 255)), (5, (214, 218, 214, 255)), (2, (150, 158, 160, 255)), (0, (44, 92, 122, 255))):
        d.ellipse((cx - rx - grow, cy - ry - grow, cx + rx + grow, cy + ry + grow), fill=colour)
    mask = Image.new("L", (rx * 2 + 1, ry * 2 - 3), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, rx * 2, ry * 2 - 4), fill=255)
    t.fill(water, cx - rx, cy - ry + 4, cx + rx + 1, cy + ry + 1, mask)
    t.solid(cx - rx - 4, cy - ry * 0.7, rx * 2 + 8, ry * 1.4)
    t.solid(cx - rx * 0.7, cy - ry - 2, rx * 1.4, ry * 2)
