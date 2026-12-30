"""Inside the two big tents of the EX League's camp: the same tent twice, furnished by people who'd hate to hear it."""
from PIL import ImageDraw

from drawn import drawn
from halls import MATS, Hall
from room_kit import T, Image, carpet

THINGS, RED, BLUE, BAGS, TABLES, LONG, STOVE, DESK = "74_camp_things", "72_red_base", "73_blue_base", "199_luggage", "66_battle_tables", "184_tables", "16_inn_and_mine", "97_bedroom"
INK = (44, 30, 40, 255)
CREAM, CREAM_SHADE = (244, 226, 188, 255), (212, 184, 138, 255)
WOOD, WOOD_LIGHT = (164, 100, 54, 255), (214, 150, 90, 255)
FOLD = 20                       # how wide one fold of the cloth is
CLOTH = {"red": ((206, 60, 54), (164, 40, 44), (232, 92, 78)), "blue": ((58, 122, 218), (40, 88, 172), (104, 162, 240))}


def tent(name, colour, floor, rows=17):
    """Hall's room with cloth for walls: folds, a scalloped edge along the top, and poles that hold it up."""
    r = Hall(name, 28, rows, "cream", floor, wall_rows=4)
    body, dark, light = (c + (255,) for c in CLOTH[colour])
    d = ImageDraw.Draw(r.ground)
    top, foot = T - 5, r.wall
    for x in range(r.w):
        k = x % FOLD
        c = dark if k < 4 else light if k in (9, 10, 11) else body
        d.line((x, top, x, foot - 1), fill=c)
    d.line((0, foot - 1, r.w, foot - 1), fill=INK)
    d.line((0, foot - 2, r.w, foot - 2), fill=dark)
    for x in range(-FOLD, r.w, FOLD * 2):
        d.pieslice((x, top - 16, x + FOLD * 2, top + 18), 0, 180, fill=CREAM, outline=INK)
        d.line((x + FOLD, top + 2, x + FOLD, top + 14), fill=CREAM_SHADE)
    d.rectangle((0, top - 2, r.w, top + 2), fill=CREAM, outline=INK)
    for side in (0, r.w - 5):
        d.rectangle((side, top, side + 4, r.h), fill=dark)
        d.line((side + (4 if side == 0 else 0), top, side + (4 if side == 0 else 0), r.h), fill=INK)
    for x in (72, 160, r.w - 160, r.w - 72):
        pole(r, x)
    r.way_out("EX_Camp", MATS[colour])
    return r


def pole(r, x):
    d = ImageDraw.Draw(r.ground)
    d.rectangle((x - 4, T - 2, x + 3, r.wall + 5), fill=WOOD, outline=INK)
    d.line((x - 1, T, x - 1, r.wall + 3), fill=WOOD_LIGHT)
    d.rectangle((x - 6, r.wall + 2, x + 5, r.wall + 7), fill=WOOD_LIGHT, outline=INK)


def hung_lamp(r, x, y):
    r.hang(drawn(STOVE, 8, 24), x, y)
    r.light(x, y + 26, 1.7, 0.5)


def arena(r, table, cloth, trim):
    """The table the bosses play at, on a big rug."""
    mid = r.w // 2
    r.lay(carpet(212, 108, cloth, trim), mid, 176)
    r.stand(drawn(TABLES, table, 104), mid, 192, depth=26)
    r.marker("Table_Left", mid - 72, 172)
    r.marker("Table_Right", mid + 72, 172)
    r.light(mid, 170, 2.6, 0.5)


def read(r, name, text, cx, base, wide):
    r.signs.append((name, text, cx, base + 14, wide, 22))


def bunks(r, n, xs):
    for x in xs:
        im = drawn(THINGS, n, 50)
        r.stand(im, x, r.wall + 34, depth=22)


def magma_tent():
    r = tent("EX_Camp_Magma_Tent", "red", "red_brown")
    mid = r.w // 2
    arena(r, 5, (126, 38, 44, 255), (232, 154, 72, 255))
    bunks(r, 1, (36, 114))
    for x in (mid - 42, mid + 42):
        r.stand(drawn(RED, 5, 20), x, r.wall + 22, depth=10)
        r.light(x, r.wall, 1.7, 0.55)
    r.stand(drawn(STOVE, 4, 34), mid + 96, r.wall + 26, depth=16)
    r.stand(drawn(LONG, 6, 86), r.w - 58, r.wall + 34, depth=18)
    r.put(drawn(THINGS, 10, 30).crop((2, 2, 28, 15)), r.w - 72, r.wall + 5)
    for n, x, base in ((4, 62, 146), (2, 92, 142)):
        r.stand(drawn(BAGS, n, 20), x, base, depth=9)
    r.stand(drawn(RED, 9, 46), 34, r.h - 12, depth=20)
    r.stand(drawn(RED, 8, 28), 76, r.h - 12, depth=16)
    r.stand(drawn(RED, 4, 92), r.w - 58, r.h - 16, depth=34)
    r.stand(drawn(LONG, 5, 40), 46, 208, depth=20, tall=False)
    for x, base in ((18, 206), (76, 206)):
        r.stand(drawn(STOVE, 3, 15), x, base, depth=8)
    for x in (72, r.w - 72):
        hung_lamp(r, x, 22)
    read(r, "Empty_Hook", "A hook in the cloth, at saucepan height. There's a little plaque under it. \"IT KNOWS WHERE IT LIVES.\"", mid, r.wall + 6, 40)
    read(r, "Magma_Plan", "Team Magma's plan. \"1. More land. 2. Lunch.\" The first one's been crossed out and moved to the afternoon.", r.w - 58, r.wall + 34, 60)
    marks(r, {"Courtney": (356, 150), "Tabitha": (98, 192), "Cook": (mid + 60, r.wall + 34)})
    return r


def aqua_tent():
    r = tent("EX_Camp_Aqua_Tent", "blue", "planks")
    mid = r.w // 2
    arena(r, 6, (34, 72, 142, 255), (150, 212, 236, 255))
    bunks(r, 2, (r.w - 36, r.w - 114))
    r.stand(drawn(BLUE, 7, 82), 48, r.wall + 26, depth=18)
    r.stand(drawn(BLUE, 8, 28), 112, r.wall + 24, depth=12)
    for x in (mid - 40, mid + 40):
        r.stand(drawn(STOVE, 9, 50), x, r.wall + 24, depth=16)
    for n, x, base in ((3, r.w - 62, 146), (1, r.w - 94, 142)):
        r.stand(drawn(BAGS, n, 20), x, base, depth=9)
    r.stand(drawn(BLUE, 11, 46), r.w - 34, r.h - 12, depth=20)
    r.stand(drawn(BLUE, 10, 28), r.w - 76, r.h - 12, depth=16)
    r.stand(drawn(DESK, 9, 34), 34, 214, depth=20, tall=False)
    r.stand(drawn(DESK, 9, 34), 74, 230, depth=20, tall=False)
    r.stand(drawn(BAGS, 9, 18), 20, r.h - 12, depth=9)
    r.stand(drawn(LONG, 4, 40), r.w - 46, 208, depth=20, tall=False)
    for x in (r.w - 76, r.w - 16):
        r.stand(drawn(STOVE, 3, 15), x, 206, depth=8)
    for x in (72, r.w - 72, 160, r.w - 160):
        hung_lamp(r, x, 22)
    read(r, "Bath_Mat", "A bath mat, on its own, in the middle of nowhere. It's been hoovered.", 82, r.h - 30, 40)
    r.lay(carpet(38, 22, (108, 176, 224, 255), (240, 248, 252, 255), pattern=False), 82, r.h - 28)
    read(r, "Aqua_Pipes", "Pipes. They don't go anywhere. Team Aqua just likes having them about.", 48, r.wall + 26, 60)
    marks(r, {"Shelly": (r.w - 100, 184), "Matt": (104, 184), "Plumber": (76, r.wall + 38)})
    return r


def marks(r, more):
    mid = r.w // 2
    for name, at in {**more, "Leader": (mid, 135), "Meet": (mid, 222), "Player_Stands": (mid, 218)}.items():
        r.marker(name, *at)
    for i, at in enumerate(((mid - 110, 232), (mid + 104, 232), (mid - 60, 130), (mid + 64, 130)), 1):
        r.marker("Spot_%d" % i, *at)


