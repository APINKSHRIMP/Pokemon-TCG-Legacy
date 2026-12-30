"""The EX League's airfield, in the south-west: hangars, terminal and control tower in one row along the back, the apron with the
two planes in front of them (the game puts those there itself: EX_Airfield.gd), the runway right below it, and the promenade and
the sea. There are two paths, one along the buildings and one by the sea, and one straight road from the hub joins them.
"""
import numpy as np
from PIL import Image, ImageDraw

import map_southern_island as isl
from tile_kit import GREEN, PALMS, STREET, Ground, Kit, keep_clear, marks, paint, picture_of, recolour, run_on, shift
from town_kit import ch

W, H = 1504, 928
HUB_X = 1296
BACK = 276                      # the foot of the buildings along the back
ROAD = (1272, -20, 1320, 744)
FRONT, PROMENADE = (216, 280, 1296, 328), (216, 696, 1296, 744)
APRON = (216, 344, 1176, 536)
RUNWAY = (184, 568, 1240, 632)
COAST = 812
TAXIWAYS = (416, 1008)
## the planes' left top corners, 166 x 99 each, and an empty stand
RED, BLUE, FREE = (628, 392), (332, 392), (924, 392)
THINGS = "35_warehouses"
WHITE, YELLOW = (240, 242, 244, 255), (240, 196, 76, 255)


def tarmac(shade):
    """The quiet grey patch from Celeste's sheet, darker."""
    return Ground(recolour(ch(9, 51, 11, 53, False), lambda c: tuple(v * k for v, k in zip(c, shade))), (74, 78, 90, 255), (206, 210, 216, 255), (206, 210, 216, 255))


SLAB, TARMAC = tarmac((0.86, 0.88, 0.92)), tarmac((0.62, 0.65, 0.7))
WOOD = tuple("oak_" + k for k in "abcdef")


class Airfield(Kit):
    trees_of = {**{name: (GREEN, n) for n, name in enumerate(WOOD, 1)}, "palm_a": (PALMS, 2), "palm_b": (PALMS, 5)}


def paint_lines(t):
    """The runway's bars and dashes, and the yellow lines the planes follow from their stands."""
    d = ImageDraw.Draw(t.ground)
    x0, y0, x1, y1 = RUNWAY
    middle = (y0 + y1) // 2
    for x in (x0 + 14, x1 - 46):
        for y in range(y0 + 10, y1 - 10, 9):
            d.rectangle((x, y, x + 31, y + 3), fill=WHITE)
    for x in range(x0 + 80, x1 - 90, 48):
        d.rectangle((x, middle - 1, x + 23, middle + 1), fill=WHITE)
    foot = APRON[3] - 18
    d.rectangle((TAXIWAYS[0] - 1, foot, FREE[0] + 85, foot + 2), fill=YELLOW)
    for x, y, end in [(x, foot, y0 - 4) for x in TAXIWAYS] + [(x + 84, y + 104, foot) for x, y in (RED, BLUE, FREE)]:
        d.rectangle((x - 1, y, x + 1, end), fill=YELLOW)


def airfield():
    t = Airfield("EX_Airfield", W // 16, H // 16, seed=53)
    t.spawn = (HUB_X, 100)
    t.start()
    t.open = []
    ys, xs = np.indices((H, W))
    coast = COAST + np.round(5 * np.sin(xs / 90) + 3 * np.sin(xs / 37 + 1))
    left = 34 + np.round(5 * np.sin(ys / 70))
    corner = (xs < 190) & (ys > COAST - 154) & (((190 - xs) / 160) ** 2 + ((ys - COAST + 154) / 158) ** 2 > 1)
    land = (ys < coast) & (xs > left) & ~corner
    t.where.update(land=land)
    isl.sea(t)
    t.fill("grass", 0, 0, W, H, picture_of(land))
    inland = land.copy()
    for k in (9, 18, 27):
        inland &= shift(land, 0, -k) & (shift(land, k, 0) | (xs < k)) & (shift(land, k, -k) | (xs < k))
    beach = land & ~inland
    paint(t, beach, isl.SAND, rim=(196, 170, 112, 255), light=(246, 230, 182, 255))
    paths = t.lay_ground(STREET, t.drawing(*[("box", *box) for box in (ROAD, FRONT, PROMENADE)]))
    apron = t.lay_ground(SLAB, t.drawing(("box", *APRON), *[("box", x - 24, APRON[3] - 16, x + 24, RUNWAY[1] + 16) for x in TAXIWAYS]))
    slab = t.lay_ground(TARMAC, t.drawing(("box", *RUNWAY))) | apron
    run_on(t, paths)
    paint_lines(t)
    t.busy |= paths | slab
    t.grass = inland & ~paths & ~slab
    t.phone = {"path": paths, "land": land, "sand": beach, "slab": slab}
    buildings(t)
    on_the_apron(t)
    t.door("EX_Hub", HUB_X, 8, "below", (44, 14))
    by_the_sea(t)
    for x, y in LAMP_SPOTS:
        t.lamp_post(x, y, "modern")
    keep_clear(t, PEOPLE)
    woods(t)
    shut = ~land | (ys > coast - 10) | (xs < 48) | (ys < BACK - 30) & (abs(xs - HUB_X) > 28) | (xs > ROAD[2] + 24)
    t.block(picture_of(shut), 8)
    t.fishing.append(("Fish_Down", 740, COAST - 18, 1000, 22))
    marks(t, MARKS, {"Spot_%d" % n: at for n, at in enumerate(PEOPLE, 1)})
    t.gather_lights()
    return t


def buildings(t):
    for n, x, name, words in ((1, 306, "Hangar_1", "Hangar one. It's full of deckchairs."),
                              (2, 462, "Hangar_2", "Hangar two. There's a plane in there under a very big blanket. It's snoring. That's probably a person."),
                              (3, 1004, "Hangar_3", "Hangar three. \"LOST LUGGAGE\". It's stacked to the roof, and most of it is umbrellas.")):
        t.home(THINGS, n, x, BACK)
        t.read(name, words, x, BACK - 2, 70)
    t.home("208_stations", 4, 682, BACK)
    t.light(682, BACK - 24, 2.4, 0.5)
    t.read("Terminal", "The terminal. There's one gate, one desk and one chair, and somebody's asleep in the chair.", 682, BACK - 2, 60)
    t.home("207_towers", 2, 852, BACK)
    t.light(852, BACK - 104, 1.8, 0.6)
    t.read("Tower", "The control tower. A voice is coming out of it. \"I can SEE you, Orville. I'm waving. Look up.\"", 852, BACK - 2, 40)


def on_the_apron(t):
    for n, x, base, depth in ((6, 1114, 268, 14), (7, 252, 410, 14), (7, 282, 414, 14), (5, 1146, 410, 12), (9, 1122, 450, 14), (6, 1148, 488, 14)):
        t.stand(THINGS, n, x, base, depth)
    t.stand("65_festival", 3, 196, 690, 6)
    t.read("Luggage", "Three crates of suitcases. The one at the bottom has a label. \"FRAGILE. SORRY.\"", 1114, 268, 60)
    t.read("Fuel", "Six barrels. \"FUEL OR SOUP\", they say. One of the words will have to be crossed out one day.", 268, 410, 80)
    for x, y in (RED, BLUE):
        t.take(x - 14, y - 12, x + 180, y + 120)
        for box in ((3, 47, 160, 14), (56, 59, 37, 20), (70, 75, 30, 22), (30, 59, 4, 20), (47, 59, 4, 20), (33, 59, 15, 5)):
            t.solid(x + box[0], y + box[1], *box[2:])


def by_the_sea(t):
    """Benches that look out to sea, with a palm between every two."""
    base = PROMENADE[3] + 22
    for x in range(270, 1200, 180):
        t.bench(x, base)
        t.tree("palm_a" if x % 360 else "palm_b", x + 48, base + 16)
    t.read("Spotters", "A plane spotters' bench. Somebody's scratched the score into it. \"PLANES 2. BIRDS 611.\"", 630, base, 40)


def woods(t):
    ys, xs = np.indices((H, W))
    where = ((ys < 182) & (xs < ROAD[0] - 20) & (xs > 84) | (xs > ROAD[2] + 34) & (ys < COAST - 40) | (xs > 84) & (xs < 176) & (ys < 640)) & t.grass
    t.wood_of(WOOD, where, 34, 26)


LAMP_SPOTS = [(x, 276) for x in (222, 384, 554, 806, 904, 1176)] + [(x, 692) for x in (240, 420, 600, 780, 960, 1140)] + [(1262, y) for y in (200, 440, 670)] + [(1330, 120), (1330, 360), (1330, 600)]
MARKS = {"Plane_Arrival": (RED[0] + 40, RED[1] + 92), "Pilot": (RED[0] + 16, RED[1] + 94), "Pilot_2": (BLUE[0] + 16, BLUE[1] + 94), "Plane_Red": RED, "Plane_Blue": BLUE,
         "Welcome": (700, 508), "Scott": (740, 508), "Lamp_Man": (1284, 600)}
SEA_WALK = 720
PEOPLE = [(560, 304), (760, 304), (650, 304), (1160, 304), (888, 304), (1050, 306), (980, 306), (1066, 384), (606, 304), (300, 440),
          (960, 456), (1092, 440), (520, 440), (840, 440), (280, 500), (420, 306), (262, SEA_WALK), (750, SEA_WALK), (900, SEA_WALK), (544, 770),
          (680, SEA_WALK), (1100, SEA_WALK), (330, 306), (HUB_X, 306), (1230, 306), (240, 306), (HUB_X, 480), (HUB_X, 540), (330, SEA_WALK), (440, SEA_WALK),
          (560, SEA_WALK), (820, SEA_WALK), (930, 778), (1040, SEA_WALK), (1180, SEA_WALK), (HUB_X, 664)]
MAPS = {"EX_Airfield": airfield}
