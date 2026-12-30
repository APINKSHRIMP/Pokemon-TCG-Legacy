"""The EX League's plaza, in the middle of its maps. The left half is the right half in a mirror: the Elite Hall by itself at the
top behind a low wall, a square with a ring of water in the middle, two streets with the shops and stalls along them, and five
ways out: space beside the hall, the desert on the left, the camp on the right, the airfield and the old city at the bottom.
"""
import numpy as np

from city_kit import drawn
from tile_kit import BUSHES, GREEN, Ground, Kit, greener, keep_clear, marks, picture_of, quarter, recolour, run_on, shift

W, H, MID, CY = 1280, 1184, 640, 600
BACK = 240                                  # the foot of the hall
WALL = 346                                  # the foot of the low wall in front of its terrace
AVENUE, SOUTH = (568, 632), (872, 936)
SQUARE, MOAT, ISLE = (408, 376, 872, 824), (472, 440, 808, 760), (520, 488, 760, 712)
YARD = (504, 936, 776, 1096)
SIDE_ROAD = 432                             # the roads to the desert and to the camp
SPACE, AIRFIELD, CITY = 456, 392, 888       # the middle of the other three
## card shop, hotel, cafe, exchange
SHOPS = ((236, 562), (W - 236, 562), (236, 866), (W - 236, 866))
STALLS = (340, 412, W - 412, W - 340)
KIOSK, BOARD = (564, 1016), (716, 1016)
HALL, THINGS, INSTITUTE, CLOSED, CANAL = "771_hub_elite_hall", "772_hub_things", "722_village_institute", "792_silver_closed_buildings", "725_village_canal"
NIGHT = {HALL: "809_night_771_hub_elite_hall", INSTITUTE: "803_night_722_village_institute", CLOSED: "813_night_792_silver_closed_buildings"}


def cream(c):
    """The drawn paving, in the cream of the League."""
    c = greener(c)
    return (c[0] * 1.14 + 14, c[1] * 1.09 + 8, c[2] * 0.98 + 2) if max(c) - min(c) < 26 else c


def softer(c):
    """The bright old drawings, in the quieter colours of everything round them."""
    grey = (c[0] + c[1] + c[2]) / 3
    return tuple(v * 0.74 + grey * 0.2 + 14 for v in c)


STONE = Ground("743_city_ground_tiles", 3, cream)
BLUE = Ground("724_village_ground_tiles", 3, cream, STONE)
BANK, QUAY = Ground(CANAL, 2, greener), Ground(CANAL, 1, cream)
WOOD = tuple("oak_" + k for k in "abcdef")


class Hub(Kit):
    trees_of = {name: (GREEN, n) for n, name in enumerate(WOOD, 1)}
    lays = {"grass": (STONE, 0), "tarn": (BANK, 1)}


def both(x):
    return x, 2 * MID - x


def boxes(t, *what):
    return t.drawing(*[("box", x0, y0, x1 - 1, y1 - 1) for x0, y0, x1, y1 in what])


def hub():
    t = Hub("EX_Hub", W // 16, H // 16, seed=31)
    t.spawn = (MID, 1060)
    t.start()
    t.open = []
    t.fill("grass", 0, 0, W, H)
    ground(t)
    back_row(t)
    middle(t)
    along_the_streets(t)
    ways_out(t)
    gardens(t)
    for x, y in LAMPS:
        for u in both(x):
            t.lamp_post(u, y, "city")
    keep_clear(t, [*SPOTS, *MARKS.values()])
    woods(t)
    walls(t)
    marks(t, MARKS, {"Spot_%d" % i: at for i, at in enumerate(SPOTS, 1)})
    t.person("MR.DEBUG", W - 92, 850)
    t.gather_lights()
    return t


def ground(t):
    """All of it straight and square, but for the corners of the water."""
    ring = boxes(t, MOAT)
    for x in (MOAT[0], MOAT[2]):
        for y in (MOAT[1], MOAT[3]):
            ring[y - 20:y + 20, x - 20:x + 20] = False
    water = ring & ~boxes(t, ISLE)
    way = [(56, AVENUE[0], W - 56, AVENUE[1]), (56, SOUTH[0], W - 56, SOUTH[1]), SQUARE, YARD, (72, 248, W - 72, 312), (MID - 56, 232, MID + 56, SOUTH[1]), (SPACE - 32, -20, SPACE + 32, 280),
           (AIRFIELD - 32, SOUTH[0], AIRFIELD + 32, H + 40), (CITY - 32, SOUTH[0], CITY + 32, H + 40), (-20, SIDE_ROAD - 24, 120, SIDE_ROAD + 24), (W - 120, SIDE_ROAD - 24, W + 20, SIDE_ROAD + 24),
           (56, SIDE_ROAD - 24, 120, SOUTH[1]), (W - 120, SIDE_ROAD - 24, W - 56, SOUTH[1])]
    way = t.lay_ground(STONE, boxes(t, *way) & ~water)
    t.lay_ground(BLUE, boxes(t, (MID - 24, 248, MID + 24, 424), (MID - 24, 776, MID + 24, 920)))
    t.water = t.lay_shore(BANK, QUAY, water, way)
    full = t.water.reshape(H // 16, 16, W // 16, 16).all(axis=(1, 3))
    t.fill("tarn", 0, 0, W, H, picture_of(np.kron(full, np.ones((16, 16), dtype=bool))))
    way &= ~t.water
    run_on(t, way)
    for x in ((MOAT[0] + ISLE[0]) // 2, (MOAT[2] + ISLE[2]) // 2):
        t.bridge(CANAL, 33, x, CY)
    ends = ((MOAT[1] - 8, ISLE[1] + 8), (ISLE[3] - 8, MOAT[3] + 8))
    t.jetty([(MID - 24, y0, MID + 24, y1) for y0, y1 in ends], [(x, y) for x in (MID - 24, MID + 24) for y0, y1 in ends for y in (y0 + 6, y1 + 2)])
    t.open += [(MID - 19, y0 - 8, MID + 19, y1 + 8) for y0, y1 in ends]
    t.busy |= way | t.water
    t.grass = ~way & ~t.water
    t.phone = {"path": way, "wet": t.water, "green": t.grass}


def back_row(t):
    """The Elite Hall by itself: one row of trees and one of flower beds run up to it from both sides, and flags stand by its door."""
    t.home(HALL, 2, MID, BACK, NIGHT[HALL], "EX_Elite_Hall", 0.5, (30, 14))
    t.light(MID, BACK - 20, 3.0, 0.6)
    for x in (140, 252, 364):
        for u in both(x):
            t.stand(THINGS, 1, u, BACK - 2, 26)
    for u in both(504):
        t.stand(THINGS, 3, u, BACK - 2, 8)
    for u in both(566):
        t.stand(THINGS, 9 if u < MID else 10, u, WALL + 4, 8)
    piece = quarter(THINGS, 5)
    for k in range(7):
        for u in both(56 + piece.width // 2 + k * piece.width):
            t.stand(THINGS, 5, u, WALL, 12)


def stall(t, n, x, base, name, words):
    im = recolour(drawn("278_ex_stalls", n, 48), softer)
    t.shadow(im.width, x, base)
    t.build(im, x, base, depth=22, inset=2)
    t.take(x - 28, base - im.height, x + 28, base + 4)
    t.light(x, base - 16, 1.5, 0.4)
    t.read(name, words, x, base - 2, 40)


def middle(t):
    """The gold ball on its stone, and four stalls in two rows beside it."""
    ball = recolour(drawn("17_hub", 4, 84), softer)
    x0, y0 = MID - 42, CY - ball.height // 2
    t.ground.alpha_composite(ball, (x0, y0))
    t.over.alpha_composite(ball.crop((28, 24, 56, 40)), (x0 + 28, y0 + 24))
    t.solid(MID - 14, CY - 6, 28, 18)
    t.take(MID - 46, CY - 46, MID + 46, CY + 46)
    t.read("Gold_Ball", "A big gold ball. It says \"DO NOT TOUCH\". It's covered in handprints.", MID, CY + 12, 40)
    stall(t, 2, MID - 82, CY - 46, "Candyfloss", "Pink, white and blue candyfloss. The sign says \"SAME FLAVOUR. WE CHECKED.\"")
    stall(t, 3, MID + 82, CY - 46, "Dumplings", "Little round dumplings. \"ONE EACH\", it says, and under that, \"YOU KNOW WHO YOU ARE\".")
    stall(t, 7, MID - 82, CY + 84, "Darts", "You have to hit the target. The prizes are other targets.")
    stall(t, 8, MID + 82, CY + 84, "Raffle", "A raffle. First prize is a chair. Everybody wants the chair.")


def along_the_streets(t):
    for (x, base), sheet, n, target in zip(SHOPS, (INSTITUTE, INSTITUTE, CLOSED, CLOSED), (3, 2, 5, 4), ("EX_Card_Shop", "EX_Hotel", None, None)):
        t.home(sheet, n, x, base, NIGHT[sheet], target)
        t.light(x, base - 12, 2.0, 0.5)
        t.stand(BUSHES, 5, x + (-70 if x < MID else 70), base - 2, 8)
    t.read("Cafe", "The cafe's shut. It was so full that the staff couldn't get in.", SHOPS[2][0], SHOPS[2][1] - 4, 60)
    for x, n, name, words in zip(STALLS, (4, 1, 5, 6), ("Lanterns", "Toffee_Apples", "Goldeen", "Hoops"), (
            "Paper lanterns. You're supposed to write a wish on one. This one says \"a bigger lantern\".", "Toffee apples. \"NOT RESPONSIBLE FOR TEETH.\"",
            "Win a Goldeen! They look calm. They've all been won before.", "You have to throw a hoop over a bottle. The bottle's bigger than the hoop.")):
        stall(t, n, x, SOUTH[0] - 6, name, words)
    t.stand("784_desert_things", 12, *KIOSK, 8)
    t.stand("734_camp_things", 7, *BOARD, 8)
    t.read("Scoreboard", "The scoreboard. There's room on it for four badges. Somebody does it all by hand, and rubs it out a lot.", BOARD[0], BOARD[1] - 2, 50)


def ways_out(t):
    """A road off every side, each with a pair of flags where it leaves."""
    t.door("EX_Space", SPACE, 8, "below", (60, 14))
    t.door("EX_Desert", 8, SIDE_ROAD, "right", (14, 44))
    t.door("EX_Camp", W - 8, SIDE_ROAD, "left", (14, 44))
    t.door("EX_Airfield", AIRFIELD, H - 10, "above", (60, 14))
    t.door("EX_City", CITY, H - 10, "above", (60, 14))
    for n, spots in ((9, ((SPACE - 48, 130), (SPACE + 48, 130), (AIRFIELD - 48, 1096), (AIRFIELD + 48, 1096), (138, 482))), (10, ((CITY - 48, 1096), (CITY + 48, 1096), (W - 138, 482)))):
        for x, y in spots:
            t.stand(THINGS, n, x, y, 8)


def gardens(t):
    """The same beds and benches on either side. Every bench stands by a road and looks at it."""
    for x, base in ((186, 722), (292, 722), (236, 1030)):
        for u in both(x):
            t.stand(THINGS, 1, u, base, 26)
    for u in both(346):
        t.stand(THINGS, 2, u, 520, 26)
    for x, y in ((324, 560), (372, 560), (524, 864)):
        for u in both(x):
            t.bench(u, y)
    for x in (YARD[0] + 18, YARD[2] - 18):
        t.stand(THINGS, 3, x, YARD[3] - 8, 8)
    for x, y, n in ((150, 536, 6), (176, 780, 6), (372, 780, 5), (150, 1010, 6), (320, 1060, 5), (470, 1060, 6), (470, 980, 5)):
        for u in both(x):
            t.stand(BUSHES, n, u, y, 8)


LAMPS = ((100, 306), (240, 306), (400, 306), (164, 670), (390, 670), (430, 420), (430, 800), (548, 860), (200, 960), (340, 960), (486, 1090), (136, 770))
MARKS = {"From_Airfield": (AIRFIELD, 980), "Welcome": (MID, 1050), "Scott": (KIOSK[0], 1040), **{"Queue_%d" % k: (1040 - 28 * k, CY + 10) for k in range(1, 6)}, "Queue_End": (872, CY + 10),
         "Scoreboard_Mark": (BOARD[0], 1044), "Hall_Steps": (MID, 372), "Hall_Front": (MID, BACK + 36), "Meet": (MID, 960)}
SPOTS = [(183, 272), (289, 272), (424, 286), (852, 286), (991, 272), (1097, 272),                                          # the terrace
         (508, 296), (772, 296), (300, 584), (364, 610), (160, 594), (1120, 594),                                           # and the avenue
         (MID - 200, 520), (MID + 200, 520), (MID - 200, 690), (MID + 200, 690), (MID - 90, 584), (MID + 90, 584), (MID - 60, 696), (MID + 60, 696),
         (92, 660), (92, 780), (W - 92, 660), (W - 92, 780), (150, 904), (300, 918), (376, 896), (470, 904), (810, 904), (904, 896), (980, 918), (1130, 904),
         (AIRFIELD + 18, 956), (870, 956), (YARD[0] + 48, 1062), (YARD[2] - 48, 1062), (MID - 100, 412), (MID + 100, 412)]


def woods(t):
    for x in range(100, 400, 48):
        for u in both(x):
            if t.free(u - 16, 170, u + 16, 198):
                t.tree(WOOD[x // 48 % 3], u, 196)
    ys, xs = np.indices((H, W))
    where = ((ys < 160) | (xs < 46) | (xs > W - 46) | (ys > 1112) | (ys > 372) & (ys < 402) & ((xs > 150) & (xs < 390) | (xs > W - 390) & (xs < W - 150))) & t.grass
    t.wood_of(WOOD, where, 34, 26)


def walls(t):
    ys, xs = np.indices((H, W))
    shut = shift(t.water, 0, 3) | t.water | (ys < BACK - 30) & (abs(xs - SPACE) > 28) | (xs < 52) & (abs(ys - SIDE_ROAD) > 20) | (xs > W - 52) & (abs(ys - SIDE_ROAD) > 20)
    shut |= (ys > 1104) & (abs(xs - AIRFIELD) > 28) & (abs(xs - CITY) > 28)
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)


MAPS = {"EX_Hub": hub}
