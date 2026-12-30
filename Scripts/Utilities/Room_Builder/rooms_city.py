"""Indoors in the EX League's old city: the theatre, whose stage has a roof of its own although there's one already, and the restaurant
where a table for five has been kept free for 11 years."""
from PIL import ImageDraw

from drawn import drawn
from halls import MATS, Hall, worktop
from room_kit import T, Image, carpet

INSIDE, LAMPS, GARDEN = "82_old_city_inside", "200_lamps", "81_garden"
INK = (52, 34, 44, 255)
BEAM, BEAM_LIGHT = (132, 78, 50, 255), (184, 118, 76, 255)
RED, CREAM, GREEN = 10, 11, 12          # the cushions
STAGE_WIDE = 286
STAGE_BASE = 190
AISLE = 26


def old_house(name, cols, rows, floor):
    """Hall's room with a wall of paper windows between dark posts."""
    r = Hall(name, cols, rows, "cream", floor, wall_rows=4)
    wide = 84
    windows = drawn(INSIDE, 13, wide)
    for x in range(-wide, r.w, wide):
        at = x + (r.w // 2 - wide // 2) % wide
        part = windows.crop((max(0, -at), 0, min(wide, r.w - at), windows.height)) if at < r.w and at + wide > 0 else None
        if part and part.width:
            r.put(part, max(0, at), r.wall - 55)
    d = ImageDraw.Draw(r.ground)
    for y, tall in ((T, 6), (r.wall - 58, 5)):
        d.rectangle((0, y, r.w, y + tall), fill=BEAM, outline=INK)
        d.line((0, y + 1, r.w, y + 1), fill=BEAM_LIGHT)
    d.rectangle((0, r.wall - 7, r.w, r.wall), fill=BEAM, outline=INK)
    r.way_out("EX_City", MATS["red"])
    return r


def mats(r, x0, y0, x1, y1):
    """Straw mats, laid in step."""
    mat = drawn(INSIDE, 4, 64)
    for j, y in enumerate(range(y0, y1 - mat.height + 1, mat.height)):
        for x in range(x0 - (j % 2) * 32, x1, 64):
            a, b = max(x, x0), min(x + 64, x1)
            if b - a > 8:
                r.put(mat.crop((a - x, 0, b - x, mat.height)), a, y)


def cushion(r, n, x, y):
    im = drawn(INSIDE, n, 20)
    r.put(im, x - 10, y - im.height // 2)


def standing_lamp(r, n, x, base, wide=22):
    r.stand(drawn(INSIDE, n, wide), x, base, depth=11)
    r.light(x, base - 30, 1.8, 0.5)


def read(r, name, text, cx, base, wide):
    r.signs.append((name, text, cx, base + 14, wide, 22))


def theatre():
    r = old_house("EX_City_Theatre", 32, 24, "cherry")
    mid = r.w // 2
    mats(r, 44, 204, r.w - 44, 340)
    r.lay(carpet(44, 168, (164, 44, 52, 255), (226, 176, 92, 255), pattern=False), mid, 278)
    stage(r, mid)
    for j, y in enumerate((232, 268, 304)):
        for side in (-1, 1):
            for k in range(4):
                cushion(r, (RED, CREAM, GREEN)[(j + k) % 3], mid + side * (52 + k * 36), y)
    for side in (-1, 1):
        r.stand(drawn(INSIDE, 15, 60), mid + side * 200, r.wall + 24, depth=12)
        standing_lamp(r, 21, mid + side * 160, 208)
        standing_lamp(r, 20, mid + side * 232, 330)
        r.stand(drawn(GARDEN, 10, 46), mid + side * 226, 196, depth=12)
    r.light(mid, 130, 3.2, 0.6)
    read(r, "Programme", "\"Tonight: The Eevee Who Couldn't Decide. A play in five acts. There's a sixth, if it decides.\"", mid - 200, r.wall + 24, 50)
    read(r, "Costume_Screen", "Behind the screen, somebody's getting changed. \"DON'T COME IN\", says a voice. \"DON'T GO AWAY, EITHER. I'M STUCK.\"", mid + 200, r.wall + 24, 50)
    seats = {"Seat_%d" % (i + 1): at for i, at in enumerate((mid + side * (52 + k * 36), y - 12) for y in (232, 268, 304) for side in (-1, 1) for k in range(4))}
    for name, at in {"Stage_Left": (mid - 46, 134), "Stage_Right": (mid + 46, 134), "Stage_Middle": (mid, 134), "Stage_Foot": (mid, 204), "Aisle": (mid, 316), **seats}.items():
        r.marker(name, *at)
    return r


def stage(r, mid):
    """Its boards can be walked on: the roof is over everybody, the railings and the drop are in the way."""
    im = drawn(INSIDE, 18, STAGE_WIDE, colours=96)
    x0, y0 = mid - im.width // 2, STAGE_BASE - im.height
    r.put(im, x0, y0)
    r.put(im.crop((0, 0, im.width, round(im.height * 0.36))), x0, y0, over=True)
    back, front = y0 + round(im.height * 0.66), y0 + round(im.height * 0.83)
    left, right = x0 + round(im.width * 0.27), x0 + round(im.width * 0.73)
    r.solid(x0, r.wall - 20, im.width, back - r.wall + 20 - 6)
    for a, b in ((x0, left), (right, x0 + im.width)):
        r.solid(a, back - 10, b - a, STAGE_BASE - back + 4)
    step = round(im.width * 0.115)
    for a, b in ((left, mid - step), (mid + step, right)):
        r.solid(a, front, b - a, STAGE_BASE - front - 6)


def restaurant():
    r = old_house("EX_City_Restaurant", 28, 19, "bleached")
    mid = r.w // 2
    mats(r, 20, 158, 188, 272)
    mats(r, r.w - 188, 158, r.w - 20, 272)
    r.serve(worktop("wood", 190, 40, left=True, right=True, tills=(160,)), 8, r.wall + 40, (("Owner", 104),))
    for n, x in ((16, 52), (16, 122)):
        tea = drawn(INSIDE, n, 24)
        r.put(tea, x - 12, r.wall + 34)
    table(r, 7, 104, r.w - 104, 150, 5)
    r.stand(drawn(INSIDE, 15, 72), mid + 2, r.wall + 22, depth=12)
    for x, base in ((70, 210), (138, 262), (r.w - 138, 262), (r.w - 66, 218)):
        table(r, 8, 48, x, base, 2)
    for x in (24, r.w - 24):
        standing_lamp(r, 21, x, r.h - 20)
    standing_lamp(r, 19, mid - 6, 168)
    for x in (70, mid, r.w - 70):
        r.light(x, 60, 2.0, 0.45)
    read(r, "Table_For_Five", "A table for five. There's a card on it. \"RESERVED: FRIDAY.\" It's gone yellow. Somebody's dusted it.", r.w - 104, 150, 90)
    read(r, "Menu", "The menu. \"Noodles. Better noodles. Noodles that you'll tell people about.\"", mid + 2, r.wall + 22, 60)
    for name, at in {"Big_Table": (r.w - 104, 178), "Door_In": (mid, r.h - 50), "Spot_1": (36, 196), "Spot_2": (r.w - 34, 204), "Spot_3": (172, 248), "Before_Counter": (104, 164)}.items():
        r.marker(name, *at)
    return r


def table(r, n, wide, cx, base, seats):
    im = drawn(INSIDE, n, wide)
    r.stand(im, cx, base, depth=min(im.height, 20), tall=False)
    if seats == 2:
        for side in (-1, 1):
            cushion(r, RED if side < 0 else GREEN, cx + side * (wide // 2 + 12), base - 8)
    else:
        for k in range(3):
            cushion(r, (RED, CREAM, GREEN)[k], cx - 30 + k * 30, base + 12)
        for side in (-1, 1):
            cushion(r, CREAM if side < 0 else RED, cx + side * (wide // 2 + 14), base - 8)
