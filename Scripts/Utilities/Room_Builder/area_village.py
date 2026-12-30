"""Holon: a small research town on a grid of pale streets. A canal runs round the island in the middle, where the transmitter
tower hums over everything; the institute is north of it, the farm west, the orchard east and the battle court by the road to the lake."""
import numpy as np
from PIL import Image

import rocks
from map_goldridge import fall
from rooms_holon import card_shop, guest_house, lab
from tile_kit import BUSHES, GREEN, ROCKS, Ground, Kit, keep_clear, marks, picture_of, quarter, recolour, run_on, shift

HOUSES, INSTITUTE, TOWER, CANAL_SHEET, GARDEN = "721_village_houses", "722_village_institute", "723_village_tower", "725_village_canal", "726_village_garden"
SPACE, PLANTERS, CAMP, FOUNTAINS = "773_space_buildings", "772_hub_things", "734_camp_things", "710_fountains"
NIGHT = {HOUSES: "802_night_721_village_houses", INSTITUTE: "803_night_722_village_institute", TOWER: "804_night_723_village_tower", SPACE: "810_night_773_space_buildings"}

W, H = 1392, 1264
CX, CY = 688, 592                       # the tower, and the middle of the canal
RING, ISLE = (472, 376, 904, 808), (520, 424, 856, 760)       # the canal's outer bank and its inner one
STREAM = 848                            # where its water comes in, and goes out again
CUT_IN, CUT_OUT = (STREAM - 24, 248, STREAM + 24, 392), (STREAM - 24, 792, STREAM + 24, H + 32)
FOREST_X, LAKE_X = 208, 1040            # where the two roads leave the map
TOWER_AT, LAB_AT, OBSERVATORY = (CX, 604), (CX, 312), (1120, 158)
GUEST, SHOP = (592, 984), (768, 984)
CIRCLE, COURT = (1040, 1008), (936, 936, 1144, 1080)      # where battles happen, in blue stone
HILL, CLIFF, STEPS = (800, -80, W + 80, 200), 44, 1120
SQUARE, PLAZA = (904, 888, 1176, 1128), (600, 536, 776, 664)
NORTH, LANE, SOUTH, EAST = (184, 328, 1208, 376), (40, 568, 472, 616), (40, 1016, 904, 1064), (904, 568, 1336, 616)
STREETS = (NORTH, LANE, SOUTH, EAST, (408, 328, 984, 856), (984, 808, 1336, 856), (1288, 568, 1336, 856), SQUARE, (FOREST_X - 24, -8, FOREST_X + 24, 376), (FOREST_X - 24, 568, FOREST_X + 24, 1064),
           (CX - 24, 808, CX + 24, 1064), (LAKE_X - 24, 808, LAKE_X + 24, H + 32), (STEPS - 24, 248, STEPS + 24, 376), (CX - 24, 296, CX + 24, 344), (GUEST[0] - 24, 968, GUEST[0] + 24, 1032), (SHOP[0] - 24, 968, SHOP[0] + 24, 1032))
PATHS = ((520, CY - 24, 856, CY + 24), (CX - 24, 600, CX + 24, 760), PLAZA)       # on the island
NORTH_ROW, FARM_ROW, EAST_ROW, SOUTH_ROW = ((296, 1), (424, 2), (552, 3)), ((72, 5), (184, 6), (296, 1)), ((1048, 4), (1176, 3), (1304, 2)), ((88, 6), (312, 2), (440, 4))
BASES = {NORTH_ROW: (292, 328), FARM_ROW: (532, 568), EAST_ROW: (532, 568), SOUTH_ROW: (980, 1016)}
APPLES = (1208, 772)
ORCHARD, FIELDS, YARD = (996, 648, 1136, 784), (28, 660, 172, 860), (1208, 906, 1344, 1070)
DEBUG_AT = (1364, 1130)


def greener(c):
    """The drawn grass, in the green of the rest of the game."""
    return (c[0] * 0.84, c[1] * 1.0, c[2] * 0.76) if c[1] >= c[0] and c[1] > c[2] + 14 else c


def paler(c):
    """The same, with paving that's swept every morning by somebody who measures it."""
    c = greener(c)
    return (c[0] * 1.08 + 12, c[1] * 1.06 + 9, c[2] * 1.02 + 3) if max(c) - min(c) < 26 else c


STONE = Ground("743_city_ground_tiles", 3, paler)
BLUE = Ground("724_village_ground_tiles", 3, paler, STONE)
BANK, QUAY = Ground(CANAL_SHEET, 2, greener), Ground(CANAL_SHEET, 1, paler)
WOOD = ("oak_a", "oak_b", "oak_c", "oak_d", "oak_e")


class Village(Kit):
    trees_of = {name: (GREEN, n) for n, name in enumerate(WOOD, 1)}
    lays = {"grass": (STONE, 0), "tarn": (BANK, 1)}


def village():
    t = Village("Holon_Village", W // 16, H // 16, seed=11)
    t.start()
    t.spawn, t.open = (FOREST_X, 70), []
    lay_ground(t)
    island(t)
    north(t)
    farm(t)
    east(t)
    south(t)
    instruments(t)
    ends(t)
    for x, y in LAMP_SPOTS:
        t.lamp_post(x, y, "modern")
    for x, y, way in BENCH_SPOTS:
        t.bench(x, y, way)
    growing(t)
    keep_clear(t, [DEBUG_AT, *VILLAGE_PEOPLE.values()])
    t.busy |= t.water
    woods(t)
    walls(t)
    marks(t, VILLAGE_MARKS, VILLAGE_PEOPLE)
    t.person("MR.DEBUG", *DEBUG_AT)
    t.gather_lights()
    return t


def boxes(t, *what):
    return t.drawing(*[("box", x0, y0, x1 - 1, y1 - 1) for x0, y0, x1, y1 in what])


def lay_ground(t):
    t.fill("grass", 0, 0, W, H)
    t.high = t.drawing(("box", HILL[0], 0, W, HILL[3] - 18), ("box", HILL[0] + 18, 0, W, HILL[3] - 1), ("round", HILL[0], HILL[3] - 37, HILL[0] + 36, HILL[3] - 1))
    t.face = high_ground(t)
    t.open.append(steps(t, STEPS, HILL[3] + CLIFF + 4))
    ring = boxes(t, RING, CUT_IN, CUT_OUT)
    for x in (RING[0], RING[2]):                              # the canal turns its corners at a slant
        for y in (RING[1], RING[3]):
            ring[max(0, y - 20):y + 20, x - 20:x + 20] &= x == RING[2] and abs(x - STREAM) < 30
    water = ring & ~boxes(t, ISLE)
    paths = np.zeros_like(water)
    for front in ((BASES[row], x) for row in BASES for x, _ in row):
        (base, street), x = front
        paths |= boxes(t, (x - 16, base - 4, x + 16, street + 16))
    way = boxes(t, *STREETS) & ~water & ~boxes(t, ISLE) | boxes(t, *PATHS) | paths | boxes(t, (APPLES[0] - 16, 768, APPLES[0] + 16, 824))
    terrace = t.lay_ground(STONE, boxes(t, (OBSERVATORY[0] - 72, 152, OBSERVATORY[0] + 72, HILL[3] - 8)))
    way = t.lay_ground(STONE, way) | terrace
    t.lay_ground(BLUE, boxes(t, COURT))
    t.water = t.lay_shore(BANK, QUAY, water, way)
    full = t.water.reshape(H // 16, 16, W // 16, 16).all(axis=(1, 3))
    t.fill("tarn", 0, 0, W, H, picture_of(np.kron(full, np.ones((16, 16), dtype=bool))))
    way &= ~t.water
    run_on(t, way)
    t.busy |= way | t.face
    t.grass = ~way & ~t.water & ~t.face & ~shift(t.water, 0, -8)
    fall(t, STREAM, HILL[3] - 14, HILL[3] + CLIFF + 8, 48)
    for x, y in ((RING[0] + 24, CY), (RING[2] - 24, CY), (STREAM, 352), (STREAM, 832), (STREAM, 1040)):
        t.bridge(CANAL_SHEET, 33, x, y)
    t.jetty(((CX - 24, ISLE[3] - 8, CX + 24, RING[3] + 8),), [(x, y) for x in (CX - 24, CX + 24) for y in (ISLE[3] - 2, RING[3] + 10)])
    t.phone = {"way": way, "water": t.water, "high": t.high, "face": t.face}


def high_ground(t):
    """The hill with the observatory: natural cliffs, with grass right up to the edge."""
    before = np.array(t.ground)
    face = rocks.raise_rock(t, t.high, CLIFF)
    px = np.array(t.ground)
    rim = rocks.edge_of(t.high, 4)
    ys, xs = np.indices(t.high.shape)
    plain = t.high & (~rim | (xs > t.w - 8) | (ys < 8))
    px[plain] = before[plain]
    t.ground = Image.fromarray(px)
    return face


def steps(t, cx, foot, wide=84):
    box = rocks.steps_up(t, cx, foot, wide)
    t.take(cx - wide / 2 - 4, foot - CLIFF - 40, cx + wide / 2 + 4, foot + 40)
    return box[0], box[1] - 24, box[2], box[3] + 8


# -- what stands -------------------------------------------------------------------------------------------
def house(t, sheet, n, x, base, target=None, share=0.55, reach=1.8):
    t.home(sheet, n, x, base, NIGHT[sheet], target, share)
    t.light(x, base - 8, reach, 0.5)


def row(t, houses):
    """Houses side by side, each with a path to its street and a flower bed on either side of the path."""
    base, street = BASES[houses]
    for x, n in houses:
        house(t, HOUSES, n, x, base)
        for side in (-1, 1):
            t.stand(BUSHES, 5 if n % 2 else 2, x + side * 32, street - 6, 8)


def fence(t, x0, x1, base, gap=None):
    """A wooden fence from left to right, with room for whoever wants to go through."""
    piece = quarter(GARDEN, 5)
    post = piece.crop((0, 0, 17, piece.height))
    line = Image.new("RGBA", (x1 - x0, piece.height))
    for x in range(0, x1 - x0, 17):
        line.alpha_composite(post, (x, 0)) if x + 17 <= x1 - x0 else None
    line.alpha_composite(piece.crop((0, 0, 5, piece.height)), (x1 - x0 - 5, 0))
    parts = [(0, x1 - x0)] if not gap else [(0, gap[0] - x0), (gap[1] - x0, x1 - x0)]
    for a, b in parts:
        t.build(line.crop((a, 0, b, piece.height)), x0 + (a + b) / 2, base, depth=6, inset=0)
    t.take(x0, base - 14, x1, base + 2)


def fence_down(t, x, y0, y1):
    """The same fence, seen from its end: post behind post."""
    post = quarter(GARDEN, 5).crop((0, 0, 5, 18))
    for y in range(y0 + 12, y1, 12):
        t.ground.alpha_composite(post, (x - 2, y - 18))
    t.solid(x - 3, y0, 6, y1 - y0)
    t.take(x - 5, y0 - 10, x + 5, y1)


def island(t):
    """The transmitter on its plaza, a dome on either hand, and two benches for listening."""
    x, base = TOWER_AT
    house(t, TOWER, 1, x, base, share=0.24, reach=2.4)
    t.light(x, base - 150, 2.6, 0.7)
    t.read("Tower", "The transmitter tower. It hums. If you hum back, it goes up a bit.", x, base, 40)
    for side, n, name, text in ((-1, 5, "Dome_Left", "A little dome. There's a dial on the door. It goes from 1 to \"OH DEAR\"."),
                                (1, 4, "Dome_Front", "A little dome. Nobody knows what's in it. There's a sign-up sheet to find out. It's full.")):
        cx = x + side * 122
        house(t, SPACE, n, cx, 530, reach=1.6)
        t.read(name, text, cx, 530, 40)
        t.stand(PLANTERS, 1, x + side * 88, 726, 26)


def north(t):
    x, base = LAB_AT
    house(t, INSTITUTE, 1, x, base, "Holon_Lab", reach=2.4)
    for side in (-1, 1):
        t.stand(PLANTERS, 3, x + side * 42, base + 10, 8)
    row(t, NORTH_ROW)
    x, base = OBSERVATORY
    house(t, SPACE, 3, x, base, reach=2.2)
    t.read("Observatory", "The observatory. The telescope's pointing at the lake. You can see somebody measuring it.", x, base, 50)


def farm(t):
    """The barn and its neighbours, the well, and a small kitchen garden that feeds all of them."""
    row(t, FARM_ROW)
    t.read("Barn", "The dairy. There's a Miltank in there who's been Water type since Tuesday. She does the washing-up.", 72, 532, 30)
    t.read("Twin_House", "There are two bells on the one door. They've fallen out over whose bell it is.", 184, 532, 30)
    t.read("Round_House", "\"PLEASE USE THE STAIRS\", it says. You can't see any stairs. You can't see anybody, either.", 296, 532, 30)
    x, base = 374, 546
    t.stand(FOUNTAINS, 2, x, base, 18)
    t.read("Well", "The village spring. The water's Grass type today. You can hear it rustling.", x, base, 36)
    x0, y0, x1, y1 = FIELDS
    for k in range(6):
        t.stand(GARDEN, 3 + k % 2, x0 + 38 + k % 2 * 68, y0 + 56 + k // 2 * 62, 34)
    fence(t, x0, x1, y0)
    fence(t, x0, x1, y1)
    for x in (x0 + 2, x1 - 2):
        fence_down(t, x, y0, y1)


def east(t):
    row(t, EAST_ROW)
    x, base = APPLES
    house(t, HOUSES, 1, x, base)
    t.read("Apple_House", "The blue apples have all been picked. They taste of red apples. It's been a very difficult year for the label people.", x, base, 40)
    x0, y0, x1, y1 = ORCHARD
    for k in range(6):
        t.stand(GREEN, 1 + k % 2, x0 + 26 + k % 3 * 44, y0 + 56 + k // 3 * 56, 10)
    fence(t, x0, x1, y0)
    fence(t, x0, x1, y1)
    for x in (x0 + 2, x1 - 2):
        fence_down(t, x, y0, y1)


def south(t):
    house(t, INSTITUTE, 2, *GUEST, "Holon_Guest_House")
    house(t, INSTITUTE, 3, *SHOP, "Holon_Card_Shop")
    row(t, SOUTH_ROW)
    t.read("Old_House", "There's a hole in the roof, round the back, the shape of a plus. There's a bucket under it. The bucket's the shape of a plus.", 88, 980, 30)
    t.read("Greenhouse", "\"GREENHOUSE\", it says on the door. It's a house. It's green. Visitors come from miles away.", 312, 980, 30)
    for k in range(3):
        t.stand(CAMP, 1, 96 + k * 34, 1106, 9)
    t.read("Beehives", "Three beehives. They used to be crates. The honey comes out as Lightning type. It's nice on toast. It makes the toast.", 130, 1066, 80)


def instruments(t):
    """What the researchers have put up behind a fence, to find out what the tower does."""
    x0, y0, x1, y1 = YARD
    middle = (x0 + x1) // 2
    for y in (966, 1036):
        t.stand(SPACE, 1, middle, y, 14)
    fence(t, x0, x1, y0)
    fence(t, x0, x1, y1)
    for x in (x0 + 2, x1 - 2):
        fence_down(t, x, y0, y1)
    t.read("Dish", "It listens to the tower. So far it's heard humming, and somebody eating crisps.", middle, y1, 100)


def ends(t):
    t.door("Holon_Mirage_Forest", FOREST_X, 8, "below", (48, 14))
    t.door("Holon_Lake", LAKE_X, H - 10, "above", (48, 14))


LAMP_SPOTS = ((168, 150), (248, 150), (168, 400), (360, 320), (488, 320), (616, 320), (784, 320), (960, 320), (1080, 296), (1160, 296), (396, 410), (396, 660), (992, 410), (992, 640),
              (612, 690), (764, 690), (616, 556), (760, 556), (176, 640), (176, 940), (240, 760), (1112, 640), (1280, 700), (640, 904), (736, 904),
              (240, 1086), (400, 1086), (520, 1086), (720, 1086), (920, 906), (1160, 906), (920, 1118), (1160, 1118), (240, 560), (1240, 560), (1000, 1226), (1080, 1226))
BENCH_SPOTS = ((640, 688, "back"), (736, 688, "back"), (926, 984, "right"), (1154, 984, "left"), (340, 1088, "front"))
STONES = ((180, 250, 2), (1330, 330, 3), (70, 640, 2), (1010, 440, 3), (270, 880, 3), (480, 1100, 2), (930, 1180, 2), (1300, 640, 2), (880, 300, 3), (930, 270, 2))
SHRUBS = ((450, 440, 0), (60, 420, 6), (360, 440, 3), (1220, 420, 6), (1330, 450, 3), (270, 640, 3), (390, 880, 6), (260, 900, 5), (620, 1110, 3), (780, 1090, 5), (900, 280, 3), (980, 290, 6), (1190, 330, 5), (544, 740, 5), (832, 740, 5),
          (540, 440, 3), (836, 440, 3), (1240, 300, 3), (1200, 1160, 5))
LONE = (("oak_a", 280, 700), ("oak_c", 350, 730), ("oak_b", 296, 800), ("oak_d", 360, 840), ("oak_b", 1000, 300), ("oak_a", 930, 320), ("oak_c", 1260, 440), ("oak_a", 1060, 450), ("oak_d", 120, 440), ("oak_b", 300, 440))


def growing(t):
    for name, x, y in LONE:
        if t.free(x - 18, y - 36, x + 18, y + 4):
            t.tree(name, x, y)
            t.take(x - 20, y - 40, x + 20, y + 4)
    for what, spots in ((ROCKS, STONES), (BUSHES, SHRUBS)):
        for x, y, n in spots:
            if n and t.free(x - 12, y - 10, x + 12, y + 2):
                t.stand(what, n, x, y, 8)


def woods(t):
    ys, xs = np.indices((H, W))
    t.forest = ((ys < 200) & (xs < 820) | (ys < 90) & (xs > 806) | (ys < 180) & (xs > 1230) | (ys > 1140) | (xs > 1362) & (ys > 250) | (xs < 24) | (ys < 330) & (xs < 160)) & t.grass
    t.wood_of(WOOD, t.forest, 34, 26)


def walls(t):
    ys, xs = np.indices((H, W))
    plateau = t.high & ~t.drawing(("box", OBSERVATORY[0] - 90, 120, OBSERVATORY[0] + 90, HILL[3]))
    shut = shift(t.water, 0, 3) | t.water | t.face | plateau
    shut |= (ys < 180) & (abs(xs - FOREST_X) > 24) & (xs < 800) | (ys > H - 22) & (abs(xs - LAKE_X) > 24) | (xs < 16) | (xs > W - 16)
    t.open.append((CX - 19, ISLE[3] - 16, CX + 19, RING[3] + 16))
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)


VILLAGE_MARKS = {"Arrive": (208, 300), "Tower_Front": (CX, 650), "Lab_Front": (CX, 344), "Farm_Gate": (216, 592), "Circle": CIRCLE, "Boss": (1040, 974), "Lake_Gate": (LAKE_X, 1150), "Guest_Front": (GUEST[0], 1036), "Shop_Front": (SHOP[0], 1036),
                 "Observatory_Front": (1120, 176), "Orchard": (1160, 834), "Well_Front": (374, 588), "Meet": (640, 836)}
VILLAGE_PEOPLE = {"Spot_%d" % i: at for i, at in enumerate((
    (330, 348), (440, 348), (560, 348), (940, 348), (1080, 180), (1160, 348),            # the avenue and the hill
    (570, 600), (806, 600), (646, 744), (730, 744), (540, 690), (836, 690),               # round the tower
    (208, 690), (208, 800), (110, 592), (330, 592), (262, 592), (208, 900),               # the farm
    (1180, 592), (1208, 834), (1120, 834), (1040, 592),                                   # the orchard
    (688, 930), (560, 1040), (688, 1040), (440, 1040), (980, 960), (1100, 960), (980, 1056), (1100, 1056), (1004, 1150), (330, 1040),    # the south
    (440, 520), (440, 700), (440, 780), (1312, 700), (950, 700), (640, 348), (780, 348), (1290, 834)), 1)}


MAPS = {"Holon_Village": village, "Holon_Lab": lab, "Holon_Guest_House": guest_house, "Holon_Card_Shop": card_shop}
