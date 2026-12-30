"""The EX League's plaza, in the middle of its maps. The left half is the right half in a mirror: the Elite Hall by itself at the
top of the steps, a round square with the gold ball and four stalls in the middle, two streets with the shops and more stalls along
them, and five gates: space beside the hall, the desert's on the left, the camp's on the right, the airfield's and the old city's
at the bottom.
"""
import math

import numpy as np
from PIL import ImageDraw

import rocks
from city_kit import drawn, lit_windows, picture_of, shift
from map_goldridge import night_glow
from room_kit import Image
from rooms_ex import tile
from tile_kit import BUSHES, GREEN, INK, Kit, keep_clear, paint
from town_kit import ch, flower, ramp, recolour, soften

W, H, MID = 1280, 1184, 640
BACK, TERRACE, WALL = 236, 316, 32          # the foot of the halls, the edge of their terrace, how high that is
CY = 600                                    # the middle of the square
SQUARE = 232                                # half as wide as it is; its corners are cut off
AVENUE = (CY - 36, CY + 36)
SOUTH = (868, 940)
SIDE = (60, 124)                            # the street along the left edge (and the right)
YARD = (500, 940, 780, 1092)
GATE_WIDE = 84
## map -> (middle, foot, which gate); the first three are walked through upwards, the last one downwards
GATES = {"EX_Desert": (92, 500, 1), "EX_Camp": (W - 92, 500, 2), "EX_Space": (452, BACK + 6, 3), "EX_City": (890, 1092, 4)}
AIRFIELD = (390, 1092)
## card shop, hotel, cafe, exchange
SHOPS = ((236, 560), (W - 236, 560), (236, 864), (W - 236, 864))
STALLS = (340, 412, W - 412, W - 340)
KIOSK, BOARD = (564, 1016), (716, 1016)
CONCRETE = soften(drawn("34_quay_set", 12, 32, 32).convert("RGB").convert("RGBA"), 0.45)
STREET = recolour(ch(21, 64, 23, 66, False), ramp((0, (120, 104, 90)), (140, (196, 178, 150)), (190, (232, 218, 190)), (255, (250, 242, 224))))
COBBLE = ch(4, 52, 8, 54, False)
WOOD = tuple("oak_" + k for k in "abcdef")
KERB = ((120, 104, 92, 255), (250, 244, 226, 255), (226, 212, 186, 255))


def octagon(t, cx, cy, half, cut=1.42):
    ys, xs = np.indices((t.h, t.w))
    u, v = abs(xs - cx), abs(ys - cy)
    return (u < half) & (v < half) & (u + v < half * cut)


def lit(t, sheet, n, wide, cx, base, night="", target=None, depth=None, size=(22, 14), colours=40):
    """A drawn building, glowing at night the way its night picture does."""
    im = drawn(sheet, n, wide, colours=colours)
    glow = night_glow(sheet, night, n, im.size) if night else lit_windows(im, t.rng, 0.8)
    t.ground.alpha_composite(Image.new("RGBA", (im.width - 4, 6), (40, 32, 64, 80)), (round(cx - im.width / 2) + 4, base - 3))
    t.build(im, cx, base, depth=depth or round(im.height * 0.62), inset=3, glow=glow)
    t.take(cx - im.width / 2 - 6, base - im.height - 2, cx + im.width / 2 + 6, base + 8)
    if target:
        t.door(target, cx, base - 6, "below", size)
    return im


def lantern(t, x, base):
    """The League's lamps: cream stone with a yellow window."""
    im = drawn("281_ex_decor", 3, 13)
    px = np.asarray(im).astype(int)
    glow = np.zeros(px.shape, dtype=np.uint8)
    glow[(px[:, :, 3] > 200) & (px[:, :, 0] > 210) & (px[:, :, 0] > px[:, :, 2] + 60)] = (255, 236, 160, 255)
    t.build(im, x, base, depth=8, inset=2, glow=Image.fromarray(glow))
    t.take(x - 9, base - 12, x + 9, base + 4)
    t.light(x, base - 14, 2.2, 0.62)


class Hub(Kit):
    trees_of = {name: (GREEN, n) for n, name in enumerate(WOOD, 1)}


def both(x):
    return x, 2 * MID - x


def streets(t):
    """Where people walk: all of it straight and square, but for the cut corners of the middle."""
    x0, x1 = SIDE
    boxes = [(x0, AVENUE[0], W - x0, AVENUE[1]), (x0, SOUTH[0], W - x0, SOUTH[1]), (MID - 48, TERRACE, MID + 48, SOUTH[1]), YARD]
    for side in (lambda a, b: (a, b), lambda a, b: (W - b, W - a)):
        left, right = side(x0, x1)
        boxes.append((left, 408, right, SOUTH[1]))
        left, right = side(-2, x1)
        boxes.append((left, 408, right, 456))
        left, right = side(AIRFIELD[0] - 34, AIRFIELD[0] + 34)
        boxes.append((left, SOUTH[0], right, H + 2))
    for x, base in SHOPS:
        boxes.append((x - 24, base - 4, x + 24, base + 14))
    high = [(60, BACK, W - 60, TERRACE + 2), (GATES["EX_Space"][0] - 34, -2, GATES["EX_Space"][0] + 34, TERRACE)]
    return t.drawing(*[("box", *b) for b in boxes]), t.drawing(*[("box", *b) for b in high])


def lay(t, mask, pic):
    """Paving with a kerb: a dark line, a light one, and a shaded one inside."""
    px, stone = np.array(t.ground), np.array(t.pattern(pic, t.w, t.h))
    px[mask] = stone[mask]
    for k in (3, 2, 1):
        ring = mask & ~(shift(mask, k, 0) & shift(mask, -k, 0) & shift(mask, 0, k) & shift(mask, 0, -k) & shift(mask, k - 1, k - 1) & shift(mask, 1 - k, k - 1) & shift(mask, k - 1, 1 - k) & shift(mask, 1 - k, 1 - k))
        px[ring] = KERB[k - 1]
    t.ground = Image.fromarray(px)


def terrace_wall(t):
    """White coping and grey brick, the stone of Celeste Harbour. Gives back where the face is."""
    strip = ch(36.5, 68.5, 38.5, 1133 / 16, False)
    face = t.pattern(strip, W, strip.height)
    t.ground.paste(face, (0, TERRACE - strip.height + WALL))
    t.ground.alpha_composite(Image.new("RGBA", (W, 5), (40, 32, 64, 80)), (0, TERRACE + WALL))
    ys = np.indices((H, W))[0]
    return (ys >= TERRACE - 4) & (ys < TERRACE + WALL)


def hub():
    t = Hub("EX_Hub", W // 16, H // 16, seed=31)
    t.spawn = (MID, 1060)
    t.start()
    t.open = []
    ys, xs = np.indices((H, W))
    t.where.update(land=np.ones((H, W), bool))
    t.fill("grass", 0, 0, W, H)
    low, high = streets(t)
    square = octagon(t, MID, CY, SQUARE)
    yard = t.drawing(("box", *YARD))
    lay(t, low | square, STREET)
    lay(t, high, STREET)
    for part in (square, yard):
        stone = part & ~rocks.edge_of(part, 3)
        cobbles = np.array(t.pattern(COBBLE, W, H))
        px = np.array(t.ground)
        px[stone] = cobbles[stone]
        t.ground = Image.fromarray(px)
    carpet = t.drawing(("box", MID - 20, BACK + 2, MID + 20, TERRACE), ("box", MID - 20, CY + SQUARE + 4, MID + 20, SOUTH[1] - 4))
    paint(t, carpet, tile(2, 40), rim=(96, 128, 180, 255))
    face = terrace_wall(t)
    steps = drawn("64_elite_hall", 2, 140)
    t.ground.alpha_composite(steps, (MID - 70, TERRACE - 8))
    t.open.append((MID - 56, TERRACE - 20, MID + 56, TERRACE + WALL + 12))
    for side in (-1, 1):
        t.solid(MID + side * 64 - 8, TERRACE - 4, 16, WALL + 8)
    t.take(MID - 76, TERRACE - 20, MID + 76, TERRACE + 48)
    t.paths = low | high | square
    t.grass = ~t.paths & ~face
    t.hard_later = t.paths
    t.phone = {"path": low | high, "land": t.where["land"], "green": t.grass, "square": square | yard}
    back_row(t)
    middle(t)
    along_the_streets(t)
    ways_out(t)
    gardens(t)
    lamps(t)
    marks(t)
    woods(t)
    walls(t, face)
    return t


def back_row(t):
    """The Elite Hall by itself in the middle of its terrace: one long row of trees and one of flower beds run up to it from both sides."""
    lit(t, "64_elite_hall", 1, 224, MID, BACK, target="EX_Elite_Hall", size=(34, 14), colours=48)
    gate = GATES["EX_Space"][0]
    for x0, x1 in ((76, gate - 56), (W - 76 - (gate - 132), W - 76)):
        t.solid(x0, BACK - 34, x1 - x0, 8)
        for k in range(6):
            t.plant(WOOD[k % 3], round(x0 + 24 + k * (x1 - x0 - 48) / 5), BACK - 12, keep=16)
        for k in range(3):
            bed(t, round(x0 + 54 + k * (x1 - x0 - 108) / 2) - 36, BACK + 6, 4, 1, (0, 4, 1, 7))


def stall(t, n, x, base, name, words):
    im = drawn("278_ex_stalls", n, 48)
    t.thing(im, x, base, depth=22, glow=night_glow("278_ex_stalls", "298_night_ex_stalls", n, im.size))
    t.read(name, words, x, base - 2, 40)


def middle(t):
    """The gold ball on its stone, and four stalls in two rows beside it."""
    ball = drawn("17_hub", 4, 84)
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
    (x1, b1), (x2, b2), (x3, b3), (x4, b4) = SHOPS
    lit(t, "62_hub_buildings", 1, 96, x1, b1, "117_night_hub_buildings", "EX_Card_Shop")
    lit(t, "62_hub_buildings", 4, 108, x2, b2, "117_night_hub_buildings", "EX_Hotel")
    lit(t, "62_hub_buildings", 3, 104, x3, b3, "117_night_hub_buildings")
    t.read("Cafe", "The cafe's full. It's always full. Everybody's waiting for somebody else to get up.", x3, b3 - 4, 60)
    lit(t, "62_hub_buildings", 2, 96, x4, b4, "117_night_hub_buildings")
    for x, n, name, words in zip(STALLS, (4, 1, 5, 6), ("Lanterns", "Toffee_Apples", "Goldeen", "Hoops"), (
            "Paper lanterns. You're supposed to write a wish on one. This one says \"a bigger lantern\".", "Toffee apples. \"NOT RESPONSIBLE FOR TEETH.\"",
            "Win a Goldeen! They look calm. They've all been won before.", "You have to throw a hoop over a bottle. The bottle's bigger than the hoop.")):
        stall(t, n, x, SOUTH[0] - 4, name, words)
    booth = drawn("17_hub", 3, 84)
    t.thing(booth, *KIOSK, depth=52, glow=night_glow("17_hub", "104_night_hub", 3, booth.size))
    board = drawn("281_ex_decor", 1, 56)
    bx, by = BOARD
    t.thing(board, bx, by, depth=14)
    for i, c in enumerate(((226, 74, 66), (250, 204, 74), (72, 132, 214), (92, 176, 98))):
        x, y = bx - 17 + i % 2 * 19, by - board.height + 12 + i // 2 * 20
        ImageDraw.Draw(t.over).rounded_rectangle((x, y, x + 14, y + 15), 2, outline=c + (255,), width=1)
    t.read("Scoreboard", "The scoreboard. Four empty boxes, for four badges. Somebody's drawn it all by hand, and rubbed it out a lot.", bx, by - 2, 50)


def standing(t, im, glow, x, base, legs, door):
    """Something the road goes through: its feet stand on the ground, its top over whoever walks under it."""
    low = round(im.height * 0.6)
    x0, y0 = round(x - im.width / 2), base - im.height
    t.ground.alpha_composite(im.crop((0, low, im.width, im.height)), (x0, y0 + low))
    t.over.alpha_composite(im.crop((0, 0, im.width, low)), (x0, y0))
    if glow is not None:
        t.glow_ground.alpha_composite(glow.crop((0, low, im.width, im.height)), (x0, y0 + low))
        t.glow_over.alpha_composite(glow.crop((0, 0, im.width, low)), (x0, y0))
    for side in (-1, 1):
        t.solid(x + side * legs - 10, base - 28, 20, 26)
    t.take(x - im.width / 2 - 6, y0 - 4, x + im.width / 2 + 6, base + 30)
    if door:
        t.door(door, x, base - 24, "below", (40, 14))
        t.solid(x - 28, base - 48, 56, 16)
    t.open.append((x - 24, base - 32, x + 24, base + 40))


def ways_out(t):
    for name, (x, base, n) in GATES.items():
        gate = drawn("18_gates", n, GATE_WIDE, colours=48)
        standing(t, gate, night_glow("18_gates", "105_night_gates", n, gate.size), x, base, 33, name if n < 4 else None)
    standing(t, drawn("279_ex_gates", 1, GATE_WIDE), None, *AIRFIELD, 32, None)
    for x, name in ((AIRFIELD[0], "EX_Airfield"), (GATES["EX_City"][0], "EX_City")):
        t.door(name, x, H - 14, "above", (62, 16))
        t.open.append((x - 30, 1040, x + 30, H))


def bed(t, x0, y0, columns, rows, kinds):
    """Flowers in rows in a stone frame."""
    x1, y1 = x0 + columns * 16 + 8, y0 + rows * 16 + 8
    t.ground.alpha_composite(Image.new("RGBA", (x1 - x0, 4), (40, 32, 64, 80)), (x0 + 2, y1 - 1))
    t.ground.paste((112, 100, 96, 255), (x0, y0, x1, y1))
    t.ground.paste((250, 246, 232, 255), (x0 + 1, y0 + 1, x1 - 1, y1 - 1))
    t.ground.paste((112, 100, 96, 255), (x0 + 3, y0 + 3, x1 - 3, y1 - 3))
    t.ground.paste((112, 82, 60, 255), (x0 + 4, y0 + 4, x1 - 4, y1 - 4))
    for j in range(rows):
        for i in range(columns):
            t.ground.alpha_composite(flower(kinds[(i + j) % len(kinds)]), (x0 + 4 + i * 16, y0 + 4 + j * 16))
    t.solid(x0, y0 + 4, x1 - x0, y1 - y0 - 6)
    t.take(x0 - 4, y0 - 4, x1 + 4, y1 + 4)


def gardens(t):
    """The same beds and benches on either side. Every bench stands by a road, with nothing behind it, and looks at the road."""
    bench = drawn("275_castle_garden", 10, 30)
    mixed = (0, 4, 1, 7)
    for side in (-1, 1):
        at = lambda dx: MID + side * dx
        kinds = mixed[::-side]
        for dx in (404, 292):
            bed(t, at(dx) - 44, 692, 5, 2, kinds)
        bed(t, at(404) - 44, 988, 5, 2, kinds)
        bed(t, at(296) - 28, 478, 3, 2, kinds)
        for y in (CY - 152, CY + 112):
            bed(t, at(118) - 44, y, 5, 2, kinds)
        for x, y, n in ((150, 540, 6), (372, 780, 5), (150, 1040, 5), (320, 1060, 6), (468, 1050, 5)):
            t.stand(BUSHES, n, at(MID - x), y, 8)
        for dx, y in ((324, AVENUE[0] - 8), (272, AVENUE[0] - 8), (118, SOUTH[0] - 8)):
            t.thing(bench, at(dx), y, depth=9)
    for x in (YARD[0] + 18, YARD[2] - 18):
        t.thing(drawn("281_ex_decor", 4, 30), x, YARD[3] - 8, depth=10)


def lamps(t):
    lower = AVENUE[1] + 20
    for spots, y in (((148, 276, 396), TERRACE - 8), ((MID - 92,), TERRACE + WALL + 18), ((MID - 60,), SOUTH[0] - 8), ((164, 292), lower), ((164, 336, 456), SOUTH[1] + 20),
                     ((AIRFIELD[0] - 48,), 1008), ((MID - 218,), CY - 66), ((MID - 218,), CY + 86), ((MID - 118,), CY - 6), ((SIDE[1] + 14,), 500), ((SIDE[1] + 14,), 760)):
        for x in spots:
            lantern(t, x, y)
            lantern(t, 2 * MID - x, y)


def woods(t):
    keep_clear(t, [(m[1], m[2]) for m in t.markers])
    ys, xs = np.indices((H, W))
    where = (ys < 172) | (xs < 48) | (xs > W - 48) | (ys > 1124) | (ys > 372) & (ys < 404) & ((xs > 150) & (xs < 390) | (xs > W - 390) & (xs < W - 150))
    t.wood_of(WOOD, where & t.grass, 34, 26)


def walls(t, face):
    ys, xs = np.indices((H, W))
    shut = face | (ys < BACK - 30) | (xs < 52) | (xs > W - 52) | (ys > 1104)
    shut |= (ys > TERRACE) & (ys < 456) & ((xs < 124) | (xs > W - 124))
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)


def marks(t):
    for name, at in {"From_Airfield": (AIRFIELD[0], 980), "Welcome": (MID, 1050), "Scott": (KIOSK[0], 1040),
                     **{"Queue_%d" % k: (1040 - 28 * k, CY + 14) for k in range(1, 6)}, "Queue_End": (872, CY + 14),
                     "Scoreboard_Mark": (BOARD[0], 1044), "Hall_Steps": (MID, TERRACE + 56), "Hall_Front": (MID, BACK + 40), "Meet": (MID, 960)}.items():
        t.marker(name, *at)
    spots = [(183, 270), (289, 270), (424, 286), (852, 286), (991, 270), (1097, 270),                                          # the terrace
             (508, 296), (772, 296), (300, 580), (364, 610), (160, 590), (1120, 590),                                           # and the avenue
             (MID - 200, 520), (MID + 200, 520), (MID - 200, 690), (MID + 200, 690), (MID - 100, 578), (MID + 100, 578), (MID - 76, 700), (MID + 76, 700),
             (92, 660), (92, 780), (W - 92, 660), (W - 92, 780), (150, 904), (300, 918), (376, 890), (470, 904), (810, 904), (904, 890), (980, 918), (1130, 904),
             (AIRFIELD[0] + 20, 960), (870, 960), (YARD[0] + 48, 1062), (YARD[2] - 48, 1062), (MID - 100, 420), (MID + 100, 420)]
    for i, at in enumerate(spots, 1):
        t.marker("Spot_%d" % i, *at)
    t.person("MR.DEBUG", W - 92, 850)


MAPS = {"EX_Hub": hub}
