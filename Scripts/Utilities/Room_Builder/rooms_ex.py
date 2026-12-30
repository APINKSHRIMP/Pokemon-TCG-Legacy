"""The EX League's own rooms: the card shop, the hotel, and the Elite Hall with an arena for each of the four and one for the final."""
import numpy as np
from PIL import ImageDraw

from drawn import drawn, things
from halls import MATS, Hall
from room_kit import T, Image, beside, carpet, sea_window
from town_kit import soften

CARDS, LOBBY, ROOM, PLANTS, DOORS, STAGE, FOUR = "43_card_shop", "38_hotel_lobby", "39_hotel_room", "190_plants_inside", "189_doors_inside", "12_tournament_inside", "23_elite_four"
INK = (44, 36, 66, 255)


def tile(n, size=64, soft=0.45):
    """One of the League's own floor tiles."""
    im = things("280_ex_ground_tiles")[n - 1]
    edge = im.width // 14
    im = im.crop((edge, edge, im.width - edge, im.height - edge)).resize((size, size), Image.BOX)
    return soften(im.convert("RGB").convert("RGBA"), soft)


def tiled(r, n, x0, y0, x1, y1, size=48, soft=0.62):
    """The League's own floor over a part of a room, with a thin border."""
    r.ground.paste(tile_pattern(n, x1 - x0, y1 - y0, size, soft), (x0, y0))
    ImageDraw.Draw(r.ground).rectangle((x0, y0, x1 - 1, y1 - 1), outline=(150, 132, 112, 255))


def tile_pattern(n, w, h, size, soft):
    out, one = Image.new("RGBA", (w, h)), tile(n, size, soft)
    for y in range(0, h, size):
        for x in range(0, w, size):
            out.paste(one, (x, y))
    return out


def banner(r, x, y, wide=22):
    r.hang(drawn(STAGE, 4, wide), x, y)


def plant(r, n, x, base, wide=22):
    r.stand(drawn(PLANTS, n, wide), x, base, depth=11)


def card_shop():
    r = Hall("EX_Card_Shop", 26, 17, "cream", "stone", wall_rows=3)
    r.way_out("EX_Hub", MATS["gold"])
    mid = r.w // 2
    tiled(r, 5, 5, r.wall + 3, r.w - 5, r.h)
    tiled(r, 1, mid - 72, 128, mid + 72, 224)
    case, till = drawn(CARDS, 1, 40, 28), drawn(CARDS, 4, 38, 32)
    for who, x in (("Pack_Seller", mid), ("Deck_Seller", 80), ("Points_Seller", r.w - 80)):
        r.counter(beside(case, till) if who != "Pack_Seller" else beside(beside(case, till), drawn(CARDS, 7, 40, 28)), x, 102, ((who, 14 if who != "Pack_Seller" else 0),), lift=5)
        for side in (-1, 1):
            r.stand(drawn(CARDS, 5, 30), x + side * (30 if who != "Pack_Seller" else 46), 82, depth=14)
    for x in (23, 134, r.w - 134, r.w - 23):
        r.stand(drawn(CARDS, 6, 32), x, 122, depth=16, tall=False)
        r.solid(x - 17, 104, 34, 16)
    for x in (30, 144, mid + 62, r.w - 30):
        banner(r, x, 18)
    for x in (62, r.w - 62):
        r.stand(drawn(CARDS, 11, 44), x, 200, tall=False, depth=26)
        for side in (-1, 1):
            r.stand(drawn(CARDS, 13, 17), x + side * 36, 196, tall=False, depth=14)
        r.stand(drawn(CARDS, 6, 34), x + (-40 if x < mid else 40), 246, depth=16)
    for x, n in ((mid - 84, 12), (mid + 84, 9)):
        plant(r, n, x, 246)
    for i, at in enumerate(((mid - 40, 150), (mid + 50, 170), (120, 160), (r.w - 120, 162), (62, 158), (r.w - 62, 158)), 1):
        r.marker("Spot_%d" % i, *at)
    for x, y in ((80, 80), (mid, 80), (r.w - 80, 80), (mid, 180), (62, 200), (r.w - 62, 200)):
        r.light(x, y)
    return r


def hotel():
    r = Hall("EX_Hotel", 30, 19, "cream", "stone", wall_rows=3)
    r.way_out("EX_Hub", MATS["blue"])
    mid = r.w // 2
    tiled(r, 5, 5, r.wall + 3, r.w - 5, r.h)
    r.lay(carpet(70, r.h - r.wall - 44, (52, 104, 188, 255)), mid, r.wall + 40 + (r.h - r.wall - 44) // 2)
    desk = drawn(LOBBY, 1, 74)
    front = round(desk.height * 0.42)
    y = 118
    r.ground.alpha_composite(desk.crop((0, 0, 74, desk.height - front)), (mid - 37, y - desk.height))
    r.put(desk.crop((0, desk.height - front, 74, desk.height)), mid - 37, y - front)
    r.solid(mid - 37, r.wall, 74, y - r.wall - 8)
    r.marker("Receptionist", mid + 52, 92)
    r.marker("Reception_Desk", mid, 136)
    r.wall_door(drawn(DOORS, 8, 34), "EX_Hotel_Room", 70)
    for x in (120, 360, 440):
        r.hang(sea_window(44, 30), x, 24)
    for x, n in ((34, 10), (106, 12), (322, 9), (400, 10)):
        plant(r, n, x, 84)
    for x in (84, r.w - 84):
        r.stand(drawn(LOBBY, 4, 58), x, 170, depth=20, tall=False)
        r.stand(drawn(LOBBY, 8, 50), x, 206, tall=False, depth=20)
        r.stand(drawn(LOBBY, 6, 30), x - 46, 212, depth=18, tall=False)
        r.stand(drawn(LOBBY, 7, 30), x + 46, 212, depth=18, tall=False)
    r.stand(drawn(LOBBY, 3, 34), mid + 96, 128, depth=12)
    for x in (22, r.w - 22):
        plant(r, 12, x, r.h - 8)
    for name, at in {"Sofa_1": (72, 158), "Sofa_2": (96, 158), "Sofa_3": (r.w - 96, 158), "Sofa_4": (r.w - 72, 158), "Lift": (70, 92)}.items():
        r.marker(name, *at)
    for i, at in enumerate(((170, 140), (330, 150), (150, 240), (330, 250), (200, 262), (290, 200)), 1):
        r.marker("Spot_%d" % i, *at)
    for x, y in ((70, 80), (mid, 90), (410, 80), (84, 190), (r.w - 84, 190), (mid, 220)):
        r.light(x, y)
    return r


def hotel_room():
    r = Hall("EX_Hotel_Room", 15, 12, "sky", "oak", wall_rows=2)
    r.way_out("EX_Hotel", MATS["blue"])
    r.lay(carpet(96, 58, (58, 112, 196, 255)), 120, 138)
    bed = drawn(ROOM, 1, 40)
    r.stand(bed, 40, 44 + bed.height, depth=bed.height - 16, tall=False)
    r.marker("Bed", 38, 44 + bed.height - 14)
    r.stand(drawn(ROOM, 3, 24), 76, 76, depth=14)
    r.hang(sea_window(46, 26), 120, 18)
    r.stand(drawn(ROOM, 4, 36), 200, 84, depth=16)
    r.stand(drawn(ROOM, 5, 46), 152, 78, depth=16)
    r.marker("Pokemon_Bed", 40, 150)
    plant(r, 9, 222, 180, 20)
    for x in (40, 120, 200):
        r.light(x, 74)
    r.light(120, 140)
    return r


# -- the Elite Hall ------------------------------------------------------------------------------------
def hall():
    r = Hall("EX_Elite_Hall", 34, 24, "cream", "stone", wall_rows=5)
    r.way_out("EX_Hub", MATS["gold"])
    mid = r.w // 2
    tiled(r, 5, 5, r.wall + 3, r.w - 5, r.h)
    tiled(r, 2, 40, 150, r.w - 40, r.h - 44)
    tiled(r, 5, 88, 190, r.w - 88, r.h - 84)
    r.lay(carpet(58, r.h - r.wall - 10, (176, 44, 56, 255)), mid, r.wall + (r.h - r.wall) // 2)
    door = drawn("64_elite_hall", 5, 92)
    r.ground.alpha_composite(door, (mid - 46, r.wall + 4 - door.height))
    r.door("EX_Elite_Sidney", mid, r.wall + 6, "below", (40, 14))
    r.arrivals.add("EX_Elite_Sidney")
    for x in (mid - 76, mid + 76):
        banner(r, x, 24, 34)
    for i, x in enumerate((84, 158, r.w - 158, r.w - 84)):
        column(r, x, r.wall + 22)
    for x in (46, r.w - 46):
        r.hang(drawn("64_elite_hall", 9, 30), x, 30)
    for side in (-1, 1):
        for y in (196, 262, 328):
            column(r, mid + side * 92, y)
        r.stand(drawn(STAGE, 6, 60), mid + side * 62, 138, depth=8)
        for y in (210,) if side < 0 else (210, 280):
            r.stand(drawn("15_lookout", 4, 46), mid + side * 180, y, depth=10)
        plant(r, 12, mid + side * 246, 340, 26)
        plant(r, 9, mid + side * 246, 140, 24)
    desk = drawn(STAGE, 1, 110)
    r.put(desk, 40, 320 - desk.height)
    r.solid(40, 320 - desk.height + 8, 110, desk.height - 18)
    r.marker("Referee", 95, 320 - desk.height - 12)
    for name, at in {"Meet": (mid, 220), "Friend_1": (mid - 26, 176), "Friend_2": (mid, 170), "Friend_3": (mid + 26, 176)}.items():
        r.marker(name, *at)
    for i, at in enumerate(((mid - 150, 170), (mid + 150, 170), (mid - 180, 234), (mid + 180, 234), (mid + 150, 310), (mid + 190, 330)), 1):
        r.marker("Spot_%d" % i, *at)
    for x, y in ((mid, 110), (110, 120), (r.w - 110, 120), (mid, 220), (110, 270), (r.w - 110, 270), (mid, 340)):
        r.light(x, y)
    return r


def column(r, x, base):
    r.stand(drawn("64_elite_hall", 6, 20), x, base, depth=12)


# whose room -> (which arena, floor colour, wall colour, the way back, the way on)
CHAMBERS = {
    "Sidney": (1, (72, 66, 84), (58, 50, 70), "EX_Elite_Hall", "EX_Elite_Phoebe"),
    "Phoebe": (2, (112, 84, 142), (76, 54, 104), "EX_Elite_Sidney", "EX_Elite_Glacia"),
    "Glacia": (3, (186, 222, 238), (120, 176, 206), "EX_Elite_Phoebe", "EX_Elite_Drake"),
    "Drake": (4, (74, 96, 158), (46, 54, 92), "EX_Elite_Glacia", "EX_Elite_Final"),
    "Final": (5, (236, 226, 204), (222, 206, 172), "EX_Elite_Drake", None),
}


def floor_of(colour, w, h):
    """The League's tile washed in one colour."""
    pat = np.asarray(tile_pattern(5, w, h, 48, 0.2)).astype(float)
    grey = pat[:, :, :3].mean(axis=2, keepdims=True)
    grey = (grey - grey.mean()) / max(1, grey.std())
    out = np.clip(np.array(colour)[None, None, :] * (1 + grey * 0.07), 0, 255)
    return Image.fromarray(np.dstack([out, np.full((h, w), 255)]).astype(np.uint8))


def chamber(who):
    n, floor, wall, back, on = CHAMBERS[who]
    final = who == "Final"
    cols, rows, wide = (44, 34, 420) if final else (32, 27, 330)
    r = Hall("EX_Elite_" + who, cols, rows, "cream", "stone", wall_rows=5)
    mid = r.w // 2
    r.ground.paste(floor_of(floor, r.w - 10, r.h - r.wall - 3), (5, r.wall + 3))
    d = ImageDraw.Draw(r.ground)
    d.rectangle((5, T, r.w - 6, r.wall - 1), fill=wall + (255,))
    for x in range(5, r.w - 5, 40):
        d.rectangle((x, T, x + 3, r.wall - 1), fill=tuple(round(c * 0.8) for c in wall) + (255,))
    light = tuple(min(255, round(c * 1.25 + 20)) for c in wall) + (255,)
    d.rectangle((5, T, r.w - 6, T + 5), fill=light)
    d.rectangle((5, r.wall - 8, r.w - 6, r.wall - 1), fill=tuple(round(c * 0.66) for c in wall) + (255,))
    d.rectangle((5, r.wall - 9, r.w - 6, r.wall - 9), fill=INK)
    r.way_out(back, MATS["gold"])
    r.arrivals.add(back)
    if on:
        door = drawn("64_elite_hall", 5, 78)
        r.ground.alpha_composite(door, (mid - 39, r.wall + 4 - door.height))
        r.door(on, mid, r.wall + 6, "below", (36, 14))
        r.arrivals.add(on)
    for x in ((mid - 90, mid + 90) if not final else (mid - 150, mid - 90, mid + 90, mid + 150)):
        r.hang(drawn("64_elite_hall", 9, 30), x, 26)
    stage = drawn(FOUR, n, wide, colours=40)
    x0, base = mid - wide // 2, r.h - 96
    y0 = base - stage.height
    r.lay(carpet(46, r.h - base + 6, (176, 44, 56, 255) if n != 1 else (56, 56, 66, 255)), mid, base + (r.h - base) // 2 - 6)
    r.put(stage, x0, y0)
    h = stage.height
    lane = 40 if not final else 56
    # up the steps in the middle, as far as the table; everything else is for looking at
    table = y0 + round(h * (0.60 if not final else 0.54))
    inner = round(wide * 0.26)
    r.solid(x0 + 10, y0 + 14, wide - 20, table - y0 - 14)
    for side in (-1, 1):
        r.solid(mid + side * (lane / 2 + (wide / 2 - 12 - lane / 2) / 2) - (wide / 2 - 12 - lane / 2) / 2, base - round(h * 0.2), wide / 2 - 12 - lane / 2, round(h * 0.2) - 12)
        r.solid(mid + side * (inner + (wide / 2 - 14 - inner) / 2) - (wide / 2 - 14 - inner) / 2, table, wide / 2 - 14 - inner, base - table - 14)
    r.marker("Elite", mid, table + 18)
    for name, dx, dy in (("Player_Stands", 0, 56), ("Left", -44, 24), ("Right", 44, 24)):
        r.marker(name, mid + dx, table + dy)
    if final:
        for i, x in enumerate((70, 160, r.w - 160, r.w - 70), 1):
            seats = drawn(STAGE, 5, 108)
            r.stand(seats, x, 176, depth=40, tall=False)
        for i in range(16):
            col, row = i % 4, i // 4 % 2
            u = (70, 160, r.w - 160, r.w - 70)[i // 4]
            r.marker("Seat_%d" % (i + 1), u - 30 + (i % 4) * 20, 134 + (i % 2) * 14, "Seats")
        for name, at in {"Commentator": (mid - 190, 250), "Scott": (mid + 190, 250), "Final_Ellie": (mid - 130, table - 12), "Final_Olly": (mid - 98, table + 14), "Final_Alexander": (mid + 98, table + 14), "Final_First": (mid + 130, table - 12)}.items():
            r.marker(name, *at)
    for x in (24, r.w - 24):
        for y in (r.wall + 24, r.h - 14):
            column(r, x, y)
    r.light(mid, y0 + h * 0.5, 3.4, 0.7)
    for x in (60, r.w - 60):
        for y in (110, r.h - 80):
            r.light(x, y)
    return r


ROOMS = {"EX_Card_Shop": card_shop, "EX_Hotel": hotel, "EX_Hotel_Room": hotel_room, "EX_Elite_Hall": hall, **{"EX_Elite_" + who: (lambda who=who: chamber(who)) for who in CHAMBERS}}
