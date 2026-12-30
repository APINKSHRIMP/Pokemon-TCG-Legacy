"""Holon Lake: a silver lake in a pine wood. Three houses look out over it from the north bank, one long jetty crosses it by way
of the island with the old stones, and to the east it opens, which is where the ferry goes."""
import numpy as np
from PIL import Image

from city_kit import curve
from tile_kit import BUSHES, EARTH, LAKE, PINES, ROCKS, Kit, keep_clear, marks, picture_of, piece, run_on, shift

W, H = 1280, 1040
ROAD_X = 208                             # the road up to Holon
SHORE = [(330, 356), (480, 340), (640, 348), (800, 340), (960, 346), (1120, 338), (1330, 344), (1330, 636), (1190, 640), (1096, 676), (1060, 750), (980, 806), (840, 826), (690, 812), (540, 824), (400, 806),
        (292, 740), (242, 640), (232, 540), (244, 440), (276, 386)]
ISLE = (640, 568, 144, 96)               # its middle and how far it reaches
WALKS = (([(ROAD_X, -16), (ROAD_X, 180), (192, 300), (172, 430), (164, 560), (180, 690), (236, 800), (350, 866), (520, 886), (680, 874), (840, 888), (1000, 874), (1110, 900), (1200, 968)], 46),
         ([(196, 284), (330, 288), (480, 278), (640, 286), (800, 278), (960, 284), (1090, 278), (1196, 288)], 52), ([(164, 560), (104, 584)], 40))
CROSSING_N, CROSSING_S = (504, 306, 552, 520), (696, 632, 744, 850)
WEST_JETTY, WEST_END = (216, 472, 336, 520), (336, 448, 416, 544)
FERRY_JETTY, FERRY_END = (984, 304, 1032, 472), (968, 472, 1064, 520)
FERRY_AT = (1112, 516)
FISH = (396, 504, 20, 26)
BOATHOUSE, TEA_HOUSE, HOLIDAY = (900, 254), (400, 254), (596, 254)
SHRINE = (104, 560)
POLE = (860, 372)
DEBUG_AT = (1216, 992)
WOOD = ("pine_a", "pine_b", "pine_c", "pine_d", "pine_e")


class Lake(Kit):
    trees_of = {name: (PINES, n) for n, name in enumerate(WOOD, 1)}


def lake():
    t = Lake("Holon_Lake", W // 16, H // 16, seed=23)
    t.start()
    t.spawn = (ROAD_X, 70)
    t.fill("grass", 0, 0, W, H)
    x, y, a, b = ISLE
    isle = t.drawing(("box", x - a, y - b + 32, x + a, y + b - 32), ("box", x - a + 32, y - b, x + a - 32, y + b))
    water = t.drawing(("shape", curve(SHORE))) & ~isle
    way = t.lay_ground(EARTH, t.drawing(*[("line", curve(points), wide) for points, wide in WALKS]))
    t.water = t.lay_ground(LAKE, water)
    run_on(t, way)
    t.busy |= way
    t.grass = ~way & ~t.water & ~shift(t.water, 0, -8)
    t.phone = {"way": way, "water": t.water, "decks": t.drawing(*[("box", *b) for b in (CROSSING_N, CROSSING_S, WEST_JETTY, WEST_END, FERRY_JETTY, FERRY_END)])}
    jetties(t)
    homes(t)
    island(t)
    shrine(t)
    afloat(t)
    point(t)
    ends(t)
    for x, y in LAMP_SPOTS:
        t.lamp_post(x, y)
    for x, y, way_round in SEATS:
        t.bench(x, y, way_round)
    t.read("Bench", "A bench with a view. The view's looking back. It doesn't mean anything by it.", SEATS[0][0], SEATS[0][1], 40)
    growing(t)
    keep_clear(t, [DEBUG_AT, *PEOPLE.values()])
    t.busy |= t.water
    woods(t)
    walls(t)
    marks(t, MARKS, PEOPLE)
    t.person("MR.DEBUG", *DEBUG_AT)
    return t


def jetties(t):
    posts = [(x, y) for y in range(338, 500, 40) for x in (504, 552)] + [(x, y) for y in range(676, 850, 40) for x in (696, 744)]
    posts += [(x, y) for x in (288, 336, 416) for y in (454 if x > 330 else 476, 548 if x > 330 else 524)]
    posts += [(x, y) for y in range(338, 470, 44) for x in (984, 1032)] + [(x, y) for x in (968, 1064) for y in (478, 524)]
    t.jetty((CROSSING_N, CROSSING_S, WEST_JETTY, WEST_END, FERRY_JETTY, FERRY_END), sorted(posts, key=lambda p: p[1]))


def homes(t):
    for n, (x, base) in ((4, BOATHOUSE), (3, TEA_HOUSE), (6, HOLIDAY)):
        t.home("202_houses_country", n, x, base)
        t.light(x, base - 16, 1.8, 0.5)
    t.read("Oar_Hut", "The Warden's boathouse. It's full of oars. There's a list of who's sorry.", BOATHOUSE[0], BOATHOUSE[1], 50)
    t.read("Tea_Stall", "A tea house. The kettle's not allowed to whistle, so it just looks at you.", TEA_HOUSE[0], TEA_HOUSE[1], 50)
    t.read("Holiday_Hut", "Somebody's holiday house. The bell's got a sock on it.", HOLIDAY[0], HOLIDAY[1], 50)
    for n, x in ((11, 826), (7, 804), (12, 966)):
        t.stand("198_market_boxes", n, x, 254, 8)
    for x, n in ((336, 5), (464, 5), (540, 4), (654, 4)):
        t.stand(BUSHES, n, x, 254, 8)


def island(t):
    """Three old stones round a ball of light that has never once explained itself."""
    x, y, _, _ = ISLE
    for n, dx, dy in ((8, 0, -40), (4, -54, -8), (6, 54, -8)):
        t.stand("25_holon_village", n, x + dx, y + dy, 12)
    orb = piece("25_holon_village", 7)
    px = np.asarray(orb)
    halo = np.zeros_like(px)
    halo[px[:, :, 3] > 200] = (176, 232, 255, 255)
    t.build(orb, x, y - 8, depth=14, inset=4, glow=Image.fromarray(halo))
    t.take(x - 60, y - 60, x + 60, y + 20)
    t.light(x, y - 24, 3.4, 0.9)
    t.read("Sphere", "Three old stones and a ball that floats. It's warm. People dry their socks on it.", x, y - 14, 50)


def shrine(t):
    x, base = SHRINE
    t.home("80b_old_city_more", 5, x, base)
    t.light(x, base - 16, 1.6, 0.5)
    t.read("Shrine", "A little stone house for whoever lived in the lake first. Somebody's left it a biscuit.", x, base, 40)


def afloat(t):
    """The ferry has oars, because the engine is the principle."""
    for n, x, y, name in ((5, *FERRY_AT, "Moored_1"), (5, 812, 380, "Moored_2"), (5, 456, 524, "Moored_3")):
        im = piece("36_lake_things", n)
        t.boat(im, x, y, name)
        t.take(x - 30, y - im.height - 2, x + 30, y + 8)
    x, base = POLE
    im = piece("94_fences", 7)
    t.build(im, x, base, depth=6, inset=1)
    t.take(x - 12, base - 36, x + 12, base + 8)
    t.read("Water_Mark", "It says how high the lake is. Same as yesterday. There's four hundred pages of yesterday.", x, 312, 40)


def point(t):
    """The stony end, where the first crystals of the island across the water have come up."""
    for n, x, y in ((1, 1112, 752), (3, 1160, 726), (1, 1214, 744), (3, 1130, 800), (1, 1186, 812), (3, 1246, 806)):
        t.stand("91_crystal_cave", n, x, y, 10)
        t.light(x, y - 10, 0.9, 0.35)
    t.crystals = [(1112, 752), (1214, 744), (1186, 812)]


def ends(t):
    t.fishing.append(("Fish_Right", *FISH))
    t.door("Holon_Village", ROAD_X, 8, "below", (48, 14))
    for x in (ROAD_X - 40, ROAD_X + 40):
        t.lamp_post(x, 66)


LAMP_SPOTS = ((148, 236), (272, 246), (494, 246), (704, 246), (990, 246), (1150, 248), (134, 420), (138, 690), (260, 860), (440, 922), (620, 916), (880, 924), (1070, 930), (566, 520), (684, 652), (756, 652))
SEATS = ((740, 250, "front"), (1080, 250, "front"), (440, 848, "back"), (880, 852, "back"), (1220, 936, "back"))
REED_BEDS = ((200, 560, 330, 840), (330, 740, 560, 840), (780, 740, 1000, 840), (1100, 300, W, 420), (250, 320, 420, 380))
LILY_GROUPS = ((330, 620), (430, 730), (464, 400), (860, 720), (900, 620), (1180, 420))
STONES = ((262, 344, 1), (1190, 334, 2), (252, 758, 1), (600, 846, 1), (1090, 704, 2), (1160, 862, 1), (1246, 900, 2), (1070, 806, 1))


def growing(t):
    for x, y, n in STONES:
        if t.free(x - 12, y - 10, x + 12, y + 2):
            t.stand(ROCKS, n, x, y, 8)
    for x, y in LILY_GROUPS:
        for k, (dx, dy) in enumerate(((0, 0), (32, 12), (-16, 22))):
            t.flat(piece("276_lilies", 1 + k), x + dx, y + dy)
    zone = t.drawing(*[("box", *b) for b in REED_BEDS])
    rim = t.water & ~shift(t.water, 0, 10) & shift(t.water, 0, -6) & zone | t.water & (~shift(t.water, 12, 0) | ~shift(t.water, -12, 0)) & zone
    ys, xs = np.nonzero(rim)
    order = list(range(len(ys)))
    t.rng.shuffle(order)
    spots = []
    for i in order:
        x, y = int(xs[i]), int(ys[i])
        if t.free(x - 8, y - 10, x + 8, y + 4) and all(abs(x - u) > 26 or abs(y - v) > 18 for u, v in spots):
            spots.append((x, y))
    for k, (x, y) in enumerate(sorted(spots, key=lambda p: p[1])):
        t.build(piece("276_lilies", (4, 6)[k // 2 % 2]), x, y + 4, depth=6, inset=5, solid=False)
        t.take(x - 8, y - 10, x + 8, y + 5)


def woods(t):
    ys, xs = np.indices((H, W))
    edge = (ys < 236) | (xs < 140) | (ys > 930) | (xs > 1200) & (ys > 200) & (ys < 300)
    t.thicket = edge & t.grass
    t.wood_of(WOOD, t.thicket, 36, 26)


def walls(t):
    ys, xs = np.indices((H, W))
    shut = t.water & ~t.decks | (ys < 60) & (abs(xs - ROAD_X) > 28) | (xs < 16) | (xs > W - 16) | (ys > H - 20)
    land = ~t.water
    rim = t.decks & ~(shift(t.decks, 5, 0) & shift(t.decks, -5, 0) & shift(t.decks, 0, 4) & shift(t.decks, 0, -4))
    near = shift(land, 0, 14) | shift(land, 0, -14) | shift(land, 14, 0) | shift(land, -14, 0)
    beside = shift(t.decks, 5, 0) & shift(t.decks, -5, 0) | shift(t.decks, 0, 5) & shift(t.decks, 0, -5)
    shut |= rim & ~land & ~(near & beside)
    t.block(picture_of(shut), 8)


MARKS = {"Arrive": (ROAD_X, 150), "Village_Road": (ROAD_X, 280), "Boat_Arrival": (1008, 440), "Ferry": (1008, 496), "Ferry_Shore": (1008, 280), "Pole": (860, 284), "Isle": (640, 604), "Boss": (832, 284)}
PEOPLE = {
    "Spot_1": (440, 276), "Spot_2": (64, 740), "Spot_4": (300, 332), "Spot_5": (64, 420), "Spot_6": (640, 270), "Spot_7": (1100, 976),
    "Spot_8": (216, 716), "Spot_10": (330, 820), "Spot_12": (930, 270), "Spot_13": (360, 524), "Spot_14": (536, 604), "Spot_16": (356, 470),
    "Spot_17": (736, 590), "Spot_18": (780, 312), "Spot_19": (556, 560), "Spot_21": (1180, 890), "Spot_23": (400, 270), "Spot_24": (352, 270),
    "Spot_25": (708, 760), "Spot_27": (516, 420), "Spot_29": (560, 872), "Spot_30": (540, 360), "Spot_32": (1180, 690), "Spot_33": (396, 472), "Spot_34": (780, 852),
    "Spot_36": (1172, 772), "Spot_38": (1130, 300), "Spot_39": (212, 800), "Spot_40": (1060, 880), "Spot_41": (900, 870), "Spot_43": (988, 498),
}


MAPS = {"Holon_Lake": lake}
