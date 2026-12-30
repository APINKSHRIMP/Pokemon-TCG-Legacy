"""The EX League's old city: three quiet streets on both sides of a canal. West of it are the gate, the theatre with its
restaurant, the square with the old tree and the noodle shop; east of it the pagoda, a garden pond, a bamboo wood and the harbour."""
import numpy as np

from drawn import drawn
from room_kit import Image
from rooms_city import restaurant, theatre
from tile_kit import BENCHES, BLOSSOM, BUSHES, GREEN, ROCKS, Ground, Kit, keep_clear, marks, picture_of, quarter, recolour, run_on, shift

W, H = 1152, 896
WEST, EAST = 160, 1032                    # the two avenues
NORTH, MIDDLE, SOUTH = 264, 488, 728      # the three streets, 48 wide
HALF = 24
CANAL = (656, 0, 704, 800)
HARBOUR = (656, 784, W + 32, H + 32)
POND = (800, 560, 928, 640)
SAND = (40, 384, 120, 448)                # raked every morning
SQUARE, TREE_BED = (352, 512, 560, 672), (424, 560, 488, 608)
TREE = (456, 598)
GATE, PAGODA = (WEST, 152), (872, 222)
ROW_A, ROW_B, NOODLES = 224, 448, (270, 688)
THEATRE, RESTAURANT = (510, ROW_A), (366, ROW_A)
JETTY, JETTY_END = (880, 752, 928, 848), (856, 816, 952, 864)
SEA_GATE = (1064, 852)
SHRINE = (EAST, 112)
STREETS = ((WEST - HALF, 0, WEST + HALF, SOUTH + HALF), *((WEST - HALF, y - HALF, EAST + HALF, y + HALF) for y in (NORTH, MIDDLE, SOUTH)), (EAST - HALF, NORTH, EAST + HALF, SOUTH),
           (EAST - 32, 112, EAST + 32, NORTH), SQUARE, (432, 656, 480, SOUTH), (800, 192, 944, NORTH), (WEST - HALF, SOUTH, 416, 816))
DEBUG_AT = (1096, 700)
NIGHT = {"741_city_houses": "805_night_741_city_houses", "742_city_landmarks": "806_night_742_city_landmarks"}


def greener(c):
    """The drawn grass, in the green of the rest of the game."""
    return (c[0] * 0.84, c[1] * 1.0, c[2] * 0.76) if c[1] >= c[0] and c[1] > c[2] + 14 else c


def warmer(c):
    """The same, with paving that has had the sun on it for 600 years."""
    c = greener(c)
    return (c[0] * 1.10 + 8, c[1] * 1.06 + 4, c[2] * 0.96) if max(c) - min(c) < 26 else c


STONE = Ground("743_city_ground_tiles", 3, warmer)
RAKED = Ground("743_city_ground_tiles", 2, greener)
WATER = Ground("744_city_canal", 2, greener)
WOOD, CHERRY, CANES = ("oak_a", "oak_b", "oak_c", "oak_d", "oak_e"), ("cherry_a", "cherry_b", "cherry_c", "cherry_d"), ("cane_a", "cane_b")


class OldCity(Kit):
    trees_of = {**{name: (GREEN, n) for n, name in enumerate(WOOD, 1)}, **{name: (BLOSSOM, n) for n, name in enumerate(CHERRY, 1)}, "cane_a": ("705_bamboo", 2), "cane_b": ("705_bamboo", 3)}
    lays = {"grass": (STONE, 0), "tarn": (WATER, 1)}


def city():
    t = OldCity("EX_City", W // 16, H // 16, seed=23)
    t.start()
    t.spawn, t.open = (WEST, 70), []
    lay_ground(t)
    gate(t)
    houses(t)
    pagoda(t)
    square(t)
    noodles(t)
    west_side(t)
    garden(t)
    harbour(t)
    shrine(t)
    for x, y in LANTERNS:
        lantern(t, x, y)
    for name, x, y in CHERRIES:
        t.tree(name, x, y)
        t.take(x - 18, y - 36, x + 18, y + 4)
    growing(t)
    keep_clear(t, [DEBUG_AT, *PEOPLE.values()])
    t.busy |= t.water
    woods(t)
    walls(t)
    marks(t, MARKS, PEOPLE)
    t.door("EX_Hub", WEST, 8, "below", (48, 14))
    t.person("MR.DEBUG", *DEBUG_AT)
    t.gather_lights()
    return t


def boxes(t, *what):
    return t.drawing(*[("box", x0, y0, x1 - 1, y1 - 1) for x0, y0, x1, y1 in what])


def lay_ground(t):
    t.fill("grass", 0, 0, W, H)
    bed = boxes(t, TREE_BED)
    way = t.lay_ground(STONE, boxes(t, *STREETS) & ~bed & ~boxes(t, (CANAL[0] - 8, 0, CANAL[2] + 8, H)))
    t.sand = t.lay_ground(RAKED, boxes(t, SAND))
    t.water = t.lay_ground(WATER, boxes(t, CANAL, HARBOUR)) | t.lay_ground(WATER, boxes(t, POND))
    full = t.water.reshape(H // 16, 16, W // 16, 16).all(axis=(1, 3))
    t.fill("tarn", 0, 0, W, H, picture_of(np.kron(full, np.ones((16, 16), dtype=bool))))
    run_on(t, way)
    t.busy |= way | t.sand
    t.grass = ~way & ~t.water & ~t.sand & ~shift(t.water, 0, -8)
    for y, n in ((NORTH, 33), (MIDDLE, 34), (SOUTH, 33)):
        bridge(t, n, (CANAL[0] + CANAL[2]) // 2, y)
    t.jetty((JETTY, JETTY_END), [(x, y) for x, y in ((880, 796), (928, 796), (856, 820), (952, 820), (856, 868), (952, 868))])
    t.phone = {"way": way, "water": t.water, "sand": t.sand, "decks": t.decks}


def bridge(t, n, x, y):
    """People go over it from left to right, behind its near railing."""
    im = quarter("744_city_canal", n)
    wide, tall = im.size
    x0, y0, rail = x - wide // 2, y - tall // 2, tall - 17
    t.ground.alpha_composite(im, (x0, y0))
    t.over.alpha_composite(im.crop((0, rail, wide, tall)), (x0, y0 + rail))
    t.solid(x0, y0, wide, 13)
    t.solid(x0, y0 + tall - 8, wide, 8)
    t.open.append((x0 - 6, y0 + 13, x0 + wide + 6, y0 + tall - 8))
    t.take(x0 - 4, y0 - 4, x0 + wide + 4, y0 + tall + 4)


# -- what stands -----------------------------------------------------------------------------------------
def house(t, sheet, n, x, base, target=None, share=0.55):
    t.home(sheet, n, x, base, NIGHT[sheet], target, share)
    t.light(x, base - 6, 1.9, 0.5)


def lantern(t, x, base):
    im = quarter("745_city_garden", 36)
    px = np.asarray(im).astype(int)
    glass = (px[:, :, 3] > 200) & (px[:, :, 0] > 215) & (px[:, :, 1] > 180) & (px[:, :, 0] > px[:, :, 2] + 40)
    glow = np.zeros(px.shape, dtype=np.uint8)
    glow[glass] = (255, 234, 156, 255)
    t.shadow(im.width, x, base)
    t.build(im, x, base, depth=9, inset=3, glow=Image.fromarray(glow))
    t.take(x - 13, base - 12, x + 13, base + 4)
    t.light(x, base - 30, 1.8, 0.55)


def gate(t):
    """The gate from the plaza: people walk through between its posts."""
    im, (x, base) = quarter("745_city_garden", 33), GATE
    x0, y0, low = x - im.width // 2, base - im.height, round(im.height * 0.5)
    t.ground.alpha_composite(im.crop((0, low, im.width, im.height)), (x0, y0 + low))
    t.over.alpha_composite(im.crop((0, 0, im.width, low)), (x0, y0))
    for side in (-1, 1):
        t.solid(x + side * 24 - 7, base - 12, 14, 12)
    t.take(x0, y0, x0 + im.width, base + 6)


def houses(t):
    for n, x, base in ((1, 250, ROW_A), (6, 250, ROW_B), (2, 366, ROW_B), (3, 544, ROW_B), (5, 790, ROW_B), (4, 926, ROW_B)):
        house(t, "741_city_houses", n, x, base)
    house(t, "742_city_landmarks", 2, *THEATRE, "EX_City_Theatre", 0.5)
    house(t, "741_city_houses", 4, *RESTAURANT, "EX_City_Restaurant")
    t.read("Tea_House", "\"TEA\", it says. Then \"NO COFFEE\". Then, smaller, \"PLEASE STOP ASKING HAROLD\".", 250, ROW_B, 40)
    t.read("Lantern_Maker", "Lanterns for every occasion. \"Birthday\", \"Festival\", \"Couldn't Find the Switch\".", 366, ROW_B, 40)
    t.read("Baths", "The baths. \"HOT\", \"HOTTER\" and \"PLEASE KNOCK\".", 544, ROW_B, 40)


def pagoda(t):
    house(t, "742_city_landmarks", 1, *PAGODA, share=0.3)
    t.read("Pagoda", "The pagoda has five floors. The stairs only go up to the fourth. The fifth is for the view, from outside.", *PAGODA, 44)


def square(t):
    """The oldest tree in the city, in its own bed in the middle of the square, with a bench on each side."""
    x, base = TREE
    t.tree("cherry_d", x, base)
    t.solid(TREE_BED[0] + 6, TREE_BED[1] + 14, TREE_BED[2] - TREE_BED[0] - 12, TREE_BED[3] - TREE_BED[1] - 14)
    t.read("Old_Tree", "The tree's 900 years old. It's small for its age. There's a card stuck in it, right at the top. Nobody says whose.", x, TREE_BED[3], 60)
    for side, way in ((-1, "stone_right"), (1, "stone_left")):
        t.bench(x + side * 80, 604, way)


def noodles(t):
    """The noodle shop, with its tables outside. Nobody has ever asked for one inside."""
    x, base = NOODLES
    house(t, "742_city_landmarks", 3, x, base)
    t.read("Noodle_Bar", "The noodle shop. There's one star on the door. It's a sticker. It was there when they moved in.", x, base, 44)
    for u in (x - 92, x, x + 92):
        table(t, u, base + 66)
    im = quarter("734_camp_things", 4)
    t.shadow(im.width, 588, 700)
    t.build(im, 588, 700, depth=10, inset=1)
    t.take(574, 676, 602, 706)
    t.read("Goldfish", "A barrel of goldfish. If you win one, you have to come and visit it.", 588, 700, 34)


def table(t, x, base):
    """A low table, one person on each side."""
    im = recolour(drawn("200_lamps", 9, 30), lambda c: tuple(v * 0.86 + 12 for v in c))
    t.shadow(im.width, x, base)
    t.build(im, x, base, depth=12, inset=2)
    t.take(x - 18, base - im.height, x + 18, base + 4)


def west_side(t):
    """The picnic lawn behind the theatre, and the sand by the little shrine."""
    for x in (266, 520):
        mat = recolour(drawn("82_old_city_inside", 2, 40), lambda c: tuple(v * 0.8 + 24 for v in c))
        t.flat(mat, x, 348 - mat.height // 2)
        t.take(x - 22, 320, x + 22, 350)
    x0, y0, x1, y1 = SAND
    t.solid(x0 + 4, y0 + 4, x1 - x0 - 8, y1 - y0 - 10)
    t.read("Raked_Sand", "Sand, raked into perfect lines. There's one footprint, right in the middle. It's yours. You don't know how.", (x0 + x1) // 2, y1, 74)
    im = quarter("715_lake_things", 11)
    t.shadow(im.width, 80, 352)
    t.build(im, 80, 352, depth=16, inset=2)
    t.take(56, 300, 104, 358)
    t.read("Temple", "You ring the bell. Somebody a long way off shouts \"IT'S OPEN\".", 80, 352, 34)


def garden(t):
    """A pond to sit by."""
    for x, y in ((826, 596), (892, 610), (858, 580)):
        for k, (dx, dy) in enumerate(((0, 0), (20, 8), (-12, 12))):
            t.flat(quarter("715_lake_things", 6 + k), x + dx, y + dy)
    t.stand(BENCHES, 5, 864, 534, 10)
    t.read("Garden_Hut", "A bench for looking at the pond in silence. It seats four. They take turns to be silent.", 864, 532, 40)


def harbour(t):
    """The jetty, its boats, and the red gate that has stood in the water since the day somebody read the plan upside down."""
    t.fishing.append(("Fish_Down", (JETTY_END[0] + JETTY_END[2]) // 2, JETTY_END[3] - 12, 60, 20))
    im, (x, base) = quarter("745_city_garden", 33), SEA_GATE
    t.build(im, x, base, depth=8, inset=0, solid=False)
    t.read("Sea_Gate", "A gate, in the water. You could walk through it, if you were a fish. The fish go round.", 930, 836, 30)
    for n, u, v, name in ((1, 804, 838, "Moored_1"), (5, 756, 866, "Moored_2"), (1, 990, 846, "Moored_3")):
        boat = quarter("715_lake_things", n)
        t.boat(boat, u, v, name)


def shrine(t):
    """One short path through a wood so thick that it's always evening."""
    x, base = SHRINE
    im = quarter("715_lake_things", 11)
    t.shadow(im.width, x, base)
    t.build(im, x, base, depth=16, inset=2)
    t.take(x - 24, base - 50, x + 24, base + 6)
    t.light(x, base - 16, 1.6, 0.5)
    t.read("Small_Shrine", "A very small shrine. Somebody's left a sandwich, and somebody else has left a note asking whose sandwich it is.", x, base, 34)


LANTERNS = ((116, 166), (204, 166), (800, 230), (944, 230), (214, 536), (344, 536), (568, 536), (344, 664), (568, 664), (636, 452), (724, 452), (760, 536), (980, 536), (840, 776), (968, 776),
            (988, 226), (1076, 226), (120, 700), (430, 790), (740, 690), (1068, 420), (636, 226), (724, 226))
CHERRIES = (("cherry_a", 212, 376), ("cherry_b", 418, 372), ("cherry_c", 462, 384), ("cherry_a", 612, 352), ("cherry_b", 608, 416), ("cherry_c", 748, 340), ("cherry_a", 746, 180), ("cherry_b", 612, 180),
            ("cherry_c", 782, 206), ("cherry_a", 966, 200), ("cherry_b", 770, 628), ("cherry_c", 956, 620), ("cherry_a", 612, 616), ("cherry_b", 740, 580), ("cherry_c", 96, 600), ("cherry_a", 300, 600),
            ("cherry_b", 984, 690), ("cherry_a", 1090, 560), ("cherry_c", 1092, 330), ("cherry_b", 860, 358), ("cherry_a", 960, 352))
STONES = ((790, 650, 3), (938, 654, 2), (742, 764, 3), (1090, 768, 4), (56, 470, 2), (622, 800, 2))
SHRUBS = ((210, 230, 5), (940, 560, 5), (786, 556, 4), (92, 520, 5), (246, 580, 4), (600, 780, 5), (1088, 470, 5))


def growing(t):
    for what, spots in ((ROCKS, STONES), (BUSHES, SHRUBS)):
        for x, y, n in spots:
            if t.free(x - 12, y - 10, x + 12, y + 2):
                t.stand(what, n, x, y, 8)


def woods(t):
    ys, xs = np.indices((H, W))
    t.grove = (xs > 948) & (ys < 230) & t.grass
    t.wood_of(CANES, t.grove, 32, 24)
    t.forest = ((ys < 150) & (xs < 920) | (xs < 60) & ~((ys > 330) & (ys < 480)) | (ys > 836) | (ys > 800) & (xs > 440) | (xs > 1110) & (ys > 240) & (ys < 760)) & t.grass
    t.wood_of(WOOD, t.forest, 34, 26)


def walls(t):
    ys, xs = np.indices((H, W))
    shut = t.water & ~t.decks | (ys < 120) & (abs(xs - WEST) > HALF) & (xs < 940) | (xs < 16) | (xs > W - 16) | (ys > H - 40) | t.grove & (ys < 224)
    land = ~t.water
    rim = t.decks & ~(shift(t.decks, 5, 0) & shift(t.decks, -5, 0) & shift(t.decks, 0, 4) & shift(t.decks, 0, -4))
    near = shift(land, 0, 14) | shift(land, 0, -14)
    joined = boxes(t, (JETTY[0] + 5, 740, JETTY[2] - 5, JETTY_END[1] + 8))
    shut |= rim & ~land & ~joined
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)


MARKS = {"Gate": (WEST - 4, 200), "Square": (456, 640), "Restaurant": (RESTAURANT[0], 244), "Theatre": (THEATRE[0], 244), "Noodles": (270, 710), "Cook": (234, 704), "Whisper": (456, 632), "Quay": (904, 726),
         "Umeko": (154, 748), "Sayo": (202, 748), "Kikyo": (246, 748), "Azami": (338, 748), "Hagi": (386, 748)}
PEOPLE = {
    "Gate_Side": (124, 206), "Eevee": (500, 634), "Lamps": (590, 262), "Fish": (560, 700), "Early": (420, 690), "Boats": (812, 758), "Raker": (128, 420),
    "Spot_1": (240, 338), "Spot_2": (292, 338), "Spot_3": (408, 330), "Spot_5": (400, 540), "Spot_6": (110, 366), "Spot_7": (80, 468), "Spot_8": (300, 262), "Spot_9": (524, 530),
    "Spot_10": (366, 640), "Spot_11": (400, 634), "Spot_12": (544, 634), "Spot_14": (826, 270), "Spot_15": (846, 236), "Spot_16": (520, 728), "Spot_17": (596, 484), "Spot_18": (918, 236),
    "Spot_19": (226, 476), "Spot_20": (290, 476), "Spot_21": (790, 476), "Spot_22": (950, 480), "Spot_23": (556, 478), "Spot_24": (1080, 440), "Spot_25": (1014, 160), "Spot_26": (1050, 160),
    "Spot_27": (1050, 200), "Spot_28": (1014, 130), "Spot_29": (330, 338), "Spot_30": (384, 476), "Spot_31": (864, 662), "Spot_32": (800, 684), "Spot_33": (640, 580), "Spot_34": (640, 640),
    "Spot_35": (904, 530), "Spot_36": (740, 740), "Spot_37": (320, 800), "Spot_38": (400, 780), "Spot_39": (560, 780), "Spot_40": (330, 500), "Spot_42": (772, 760), "Spot_43": (1050, 640),
    "Spot_44": (740, 610), "Spot_46": (880, 840), "Spot_47": (1000, 762), "Spot_48": (1050, 762), "Spot_49": (556, 340), "Spot_50": (180, 580), "Spot_51": (932, 676)}


MAPS = {"EX_City": city, "EX_City_Theatre": theatre, "EX_City_Restaurant": restaurant}
