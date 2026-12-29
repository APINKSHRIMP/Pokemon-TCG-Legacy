"""Port Silver's rooms and the island's huts, in Celeste Harbour's tiles with the furniture drawn for them.

Every room: a door you can see the way out of, what the room is for against the back wall, and a clear floor between."""
import colorsys
import os

from PIL import ImageDraw

from drawn import drawn
from halls import FLOORS, MATS, WALLS, Hall, a_till, desk, ev, inn, lamp_on, worktop
from room_kit import HEAD_ROOM, LINE, PROJECT, Image, beside, carpet, on_top, sea_window, shade, sheet, sign
from room_parts import doll, led_board
from room_props import P
from rooms_arena import hsv
from town_kit import recolour

TELLY = ("TV", "There's nothing on.")     # what is on comes from TV_Guide.gd
HOTEL, HALLWAY, DINER, KITCHEN, CARDS, GIFTS, SHOP, WASH, TRAINS = ("39_hotel_room", "40_corridor", "41_restaurant", "42_kitchen", "43_card_shop", "44_gift_shop", "13_shop_inside",
                                                                              "47_laundry_and_lobby", "45_station_inside")
TOYS, WALL_THINGS, TABLES, GROCER, PLATES, MARKET = ("181_shelves_toys", "187_wall_things", "184_tables", "180_shelves_food", "191_kitchen_food",
                                                           "198_market_boxes")


def potted(n, width):
    return drawn("190_plants_inside", n, width)


def fern():
    return drawn(HALLWAY, 9, 20)


def lights(r, *spots):
    for x, y in spots:
        r.light(x, y)


# -- the hotel -----------------------------------------------------------------------------------------
def corridor():
    r = Hall("Port_Silver_Hotel_Corridor", 26, 8, "wood", "brown")
    r.put(carpet(r.w - 10, r.h - 48, (150, 46, 58, 255)), 5, 48)
    r.wall_door(inn(0, 264, 36, 296), "Port_Silver_Hotel", 48)
    r.marker("Lift", 48, 66)
    door = drawn(HALLWAY, 1, 23, 36)
    for room, x in (("Port_Silver_Hotel_Room", 128), ("Port_Silver_Hotel_Room_Olly_Ellie", 216), ("Port_Silver_Hotel_Room_Alexander", 304)):
        r.wall_door(door, room, x)
    # The fourth door is only there at bedtime (Port_Silver_Hotel_Corridor.gd), on a bare piece of wall.
    door.save(os.path.join(PROJECT, "Image_Assets", "Map_Objects", "Mirror", "Fourth_Door.png"))
    r.door("Port_Silver_Mirror_Room", 354, 45, "below")
    r.arrivals.add("Port_Silver_Mirror_Room")
    r.stand(drawn(HALLWAY, 4, 25), 88, 64, depth=16)
    r.stand(fern(), 398, 66, depth=12)
    for x in (172, 260):
        r.hang(ev(384, 288, 414, 304), x, 24)
    r.spawn = (48, 82)
    lights(r, (88, 58), (216, 58), (344, 58))
    return r


def _bedroom(name, double=False):
    """The same room every time: the bed under the window, a table and a lamp each side of it, the wardrobe in the corner."""
    r = Hall(name, 14, 11, "wood", "planks")
    r.way_out("Port_Silver_Hotel_Corridor", MATS["blue"])
    r.hang(sea_window(44, 26), 112, 18)
    r.lay(carpet(92, 58, (74, 110, 164, 255)), 112, 98)
    bed = drawn(HOTEL, 2 if double else 1, 36 if double else 25)
    r.stand(bed, 112, 44 + bed.height, depth=bed.height - 12, tall=False)
    r.marker("Bed", 112, 44 + bed.height - 22)
    side = lamp_on(drawn(HOTEL, 3, 17), drawn(HOTEL, 8, 12))
    for x in (-1, 1):
        r.stand(side, 112 + x * (bed.width // 2 + 13), 68, depth=14)
    r.stand(drawn(HOTEL, 4, 30), 30, 80, depth=16)
    r.stand(inn(224, 192, 256, 224), 190, 76, depth=18)
    if name != "Port_Silver_Hotel_Room_Alexander":
        r.signs.append(TELLY + (190, 88, 34, 22))
    r.stand(drawn(HOTEL, 5, 36), 34, 134, depth=16)
    r.stand(drawn(HOTEL, 6, 22), 196, 138, depth=16)
    r.stand(fern(), 204, 172, depth=11)
    lights(r, (86, 60), (138, 60), (112, 130))
    return r


def room_301():
    return _bedroom("Port_Silver_Hotel_Room")


def room_302():
    r = _bedroom("Port_Silver_Hotel_Room_Olly_Ellie", True)
    r.marker("Olly", 90, 112)
    r.marker("Ellie", 134, 112)
    r.marker("Visitor", 112, 134)
    return r


def room_303():
    return _bedroom("Port_Silver_Hotel_Room_Alexander")


def mirror():
    """An empty room and a mirror. The reflection and the glass go behind the hole in the wall (Mirror_Glass.gd)."""
    r = Hall("Port_Silver_Mirror_Room", 14, 12, "cream", "dark", wall_rows=5)
    r.way_out("Port_Silver_Hotel_Corridor", MATS["blue"])
    gold = ((58, 36, 30), (150, 96, 40), (232, 178, 76), (250, 218, 132), (214, 154, 62), (150, 96, 40), (58, 36, 30))
    for i, c in enumerate(gold):
        r.ground.paste(c + (255,), (17 + i, 11 + i, 207 - i, 89 - i))
    r.ground.paste((0, 0, 0, 0), (24, 18, 200, 82))
    r.light(112, 96, 1.1, 0.48)
    r.marker("Mirror", 112, 50)
    r.marker("Centre", 112, 118)
    return r


# -- shops ---------------------------------------------------------------------------------------------
def framed(*cards):
    """Real cards behind glass."""
    out = drawn(CARDS, 18, 46, 28)
    for i, card in enumerate(cards):
        face = Image.open(os.path.join(PROJECT, "Image_Assets", "Card_Image_Library", card.split("-")[0], "Large", card + ".webp")).convert("RGB")
        out.paste(face.resize((12, 17), Image.LANCZOS), (4 + i * 13, 5))
    return out


WALNUT = hsv(lambda h, s, v: (0.035, min(1, s * 1.05), v * 0.62) if 0.02 < h < 0.16 and s > 0.25 else (h, s, v))
DOLL_THINGS, DARK = "272_doll_shop", "273_card_mart_dark"


BLUE, RED, GOLD, GREEN, PURPLE = (0.60, 0.55), (0.02, 0.60), (0.12, 0.60), (0.36, 0.40), (0.75, 0.35)


def dark_shelf(n, wide, rows, tall=None, start=0.27):
    """A dark shelf or glass case with its own colour of box on every board; rows are (hue, saturation).
    start: how far down the boards begin."""
    im = drawn(DARK, n, wide, tall)
    px, top = im.load(), round(im.height * start)
    for y in range(top, im.height):
        hue, sat = rows[(y - top) * len(rows) // (im.height - top)]
        for x in range(im.width):
            c = px[x, y]
            if c[3] and c[0] > 190 and c[1] > 130 and c[0] - c[2] > 50:
                v = c[0] / 255
                px[x, y] = tuple(round(k * 255) for k in colorsys.hsv_to_rgb(hue, sat, v * 0.86)) + (255,)
    return im


def white_till():
    """A till with its body filled in, for a counter that isn't white."""
    till = a_till()
    around = Image.new("L", (till.width + 2, till.height + 2))
    around.paste(till.getchannel("A").point(lambda a: 255 if a else 0), (1, 1))
    ImageDraw.floodfill(around, (0, 0), 128)
    body = around.crop((1, 1, till.width + 1, till.height + 1)).point(lambda v: 255 if v == 0 else 0)
    till.paste((226, 222, 214, 255), (0, 0), body)
    return till


def card_mart():
    """Dark and long: one glass counter across the whole back wall, new cards on the left, a corner to play in on the right."""
    r = Hall("Port_Silver_Card_Mart", 24, 16, "midnight", "walnut")
    r.way_out("Port_Silver", MATS["blue"])
    till = on_top(drawn(DARK, 2, 34, 26), (white_till(), 10, 11))
    r.counter(beside(*[part for a, b in ((BLUE, RED), (GOLD, GREEN), (PURPLE, BLUE)) for part in (dark_shelf(1, 34, (a,), 26, 0.5), till, dark_shelf(1, 34, (b,), 26, 0.5))]), 192, 86, (("Deck_Seller", -102), ("Pack_Seller", 0), ("Card_Buyer", 102)), lift=5)
    for x in (22, 362):
        r.close(dark_shelf(4, 34, (BLUE, RED, GOLD, GREEN)), x, 100)
    for x, trio in ((90, ("neo1-9", "neo1-4", "neo1-18")), (192, ("base1-2", "base1-4", "base1-15")), (294, ("neo1-10", "neo1-11", "neo1-12"))):
        r.hang(framed(*trio), x, 17)
    for x in (141, 243):
        r.hang(drawn(WALL_THINGS, 5, 13), x, 20)
    # shelves to look through, back to back
    for x, y, rows in ((40, 172, (BLUE, PURPLE)), (77, 172, (RED, GOLD)), (40, 220, (GREEN, BLUE)), (77, 220, (GOLD, RED))):
        r.stand(dark_shelf(5, 36, rows), x, y, depth=18)
    # two tables pushed together on a rug
    r.lay(carpet(124, 72, (58, 92, 128, 255)), 306, 186)
    for x in (286, 326):
        r.stand(recolour(drawn(CARDS, 11, 40), WALNUT), x, 200, tall=False, depth=26)
    for x in (254, 358):
        r.stand(recolour(drawn(CARDS, 13, 16), WALNUT), x, 196, tall=False, depth=14)
    r.stand(potted(10, 22), 366, 246, depth=11)
    r.marker("Ellie", 192, 160)
    r.person("Card Mart Regular", 306, 224)
    r.person("Card Mart Mum", 116, 226)
    lights(r, (90, 60), (192, 60), (294, 60), (60, 170), (306, 180))
    return r


DOLLS = ("Caterpie", "Ledyba", "Mew", "Celebi", "Venonat", "Scyther", "Heracross", "Butterfree", "Yanma", "Paras")


def doll_shelf(names):
    """A low shelf with dolls standing on it, no two the same."""
    base = drawn(GIFTS, 8, 60)
    out = Image.new("RGBA", (60, base.height + 10))
    out.alpha_composite(base, (0, 10))
    for i, name in enumerate(names):
        im = doll(name)
        out.alpha_composite(im, (4 + i * 18 + (16 - im.width) // 2, 20 - im.height if im.height < 20 else 0))
    return out


def gift_shop():
    """Roses on the wall: the counter in the left-hand corner, the bears along the wall beside it, dolls on every table."""
    r = Hall("Port_Silver_Gift_Shop", 22, 15, "roses", "cherry")
    r.way_out("Port_Silver", MATS["red"])
    r.serve(worktop("stone", 204, 38, right=True, tills=(66, 160)), 5, 86, (("Gift_Seller", 71), ("Doll_Seller", 165)))
    for name, x in (("Mew", 18), ("Celebi", 104), ("Ledyba", 184)):
        toy = doll(name)
        r.put(toy, x - toy.width // 2, 99 - toy.height)
    r.hang(sea_window(60, 26, panes=3), 98, 17)
    for im, x in ((drawn(DOLL_THINGS, 1, 46), 240), (drawn(DOLL_THINGS, 2, 40), 285), (drawn(TOYS, 1, 38), 326)):
        r.stand(im, x, 88, depth=16)
    # the best of them on a round table in the middle of the shop, the rest on low shelves by the walls
    r.lay(carpet(108, 64, (222, 160, 168, 255), (246, 226, 214, 255)), 112, 172)
    table = drawn(DOLL_THINGS, 4, 48)
    r.stand(on_top(table, (doll("Butterfree"), 6, 13), (doll("Scyther"), 26, 13), (doll("Caterpie"), 17, 19)), 112, 192, depth=30)
    r.stand(drawn(DOLL_THINGS, 3, 34), 26, 160, depth=12)
    r.stand(drawn(GIFTS, 2, 30), 26, 220, depth=16)
    for y, names in ((162, DOLLS[4:7]), (212, (DOLLS[8], DOLLS[9], DOLLS[1]))):
        r.stand(doll_shelf(names), 306, y, depth=24)
    r.stand(drawn(GIFTS, 7, 36), 248, 214, depth=18)
    r.person("Souvenir Hunter", 226, 154)
    lights(r, (98, 60), (278, 60), (112, 160), (306, 160))
    return r


def food_hall():
    """A covered market: the till in the right-hand corner, fridges and bread along the wall, an island of crates in the middle."""
    r = Hall("Port_Silver_Food_Hall", 26, 17, "market", "flagstones")
    r.way_out("Port_Silver", MATS["green"])
    r.serve(worktop("wood", 118, 40, left=True, tills=(80,)), 293, 88, (("Food_Seller", 373),))
    for n, x in ((1, 324), (6, 388)):
        cake = drawn(PLATES, 8 if n == 1 else 4, 18)
        r.put(cake, x - 9, 91)
    r.hang(drawn(WALL_THINGS, 3, 24), 352, 18)
    for x in (24, 58, 92):
        r.stand(drawn(SHOP, 7, 34), x, 78, depth=14)
    for x, n in ((138, 1), (168, 2), (198, 3), (228, 4)):
        r.stand(drawn(GROCER, n, 30), x, 80, depth=14)
    # the crates, two rows deep, with the way round them
    for y, row in ((160, (1, 2, 4)), (186, (2, 1, 3))):
        for x, n in zip((170, 208, 246), row):
            r.stand(drawn(MARKET, n, 38), x, y, tall=y == 160, depth=24)
    r.stand(drawn(SHOP, 5, 60), 42, 178, depth=22)
    r.stand(drawn(SHOP, 6, 60), 374, 190, depth=22)
    for x, y, n in ((24, 226, 5), (52, 226, 6), (392, 236, 12), (366, 236, 13)):
        r.stand(drawn(MARKET, n, 26), x, y, depth=14)
    r.stand(on_top(drawn(GROCER, 11, 34), (drawn(PLATES, 4, 18), 8, 15)), 304, 190, depth=14)
    r.stand(P["trolley_front"], 128, 252, depth=16)
    r.stand(P["trolley_front_red"], 28, 262, depth=16)
    r.person("Free Sample Man", 304, 206)
    r.person("Wonky Trolley Lady", 152, 230)
    lights(r, (58, 60), (184, 60), (352, 60), (42, 170), (208, 170), (374, 180))
    return r


def restaurant():
    r = Hall("Port_Silver_Restaurant", 26, 18, "pier", "oak")
    r.way_out("Port_Silver", MATS["red"])
    # the kitchen on the left behind its counter, tiled all round
    r.paper("tiles", 5, 178)
    r.floor("kitchen", 5, 48, 178, 112)
    r.serve(worktop("steel", 178, 56, right=True), 5, 104, (("Server", 89),))
    for x, n, w in ((22, 5, 32), (58, 1, 32), (92, 6, 32), (134, 2, 44)):
        r.stand(drawn(KITCHEN, n, w), x, 72, depth=14)
    r.hang(drawn(KITCHEN, 9, 36), 58, 12)
    r.hang(drawn(KITCHEN, 7, 40), 118, 17)
    for x, n in ((22, 4), (48, 5), (132, 7)):
        r.put(drawn(PLATES, n, 18), x, 107)
    for x in (226, 302, 378):
        r.hang(sea_window(60, 26, panes=3), x, 17)
    r.stand(drawn(DINER, 10, 40), 214, 78, depth=16)
    chair = drawn(DINER, 4, 18)
    left, right = drawn(DINER, 6, 18), drawn(DINER, 7, 18)

    def table(x, y, n=2, *food):
        im = drawn(DINER, 3, 62, 30) if n == 3 else drawn(DINER, n, 34)
        r.stand(im, x, y, tall=False, depth=im.height - 4)
        for dish, dx in food:
            plate = drawn(PLATES, dish, 16)
            r.put(plate, x + dx - 8, y - im.height + 5)
        for px, seat in ((-1, left), (1, right)):
            r.put(seat, x + px * (im.width // 2 + 11) - 9, y - 32)
            r.solid(x + px * (im.width // 2 + 11) - 7, y - 18, 14, 10)

    # one long table for the champion's party, by the windows
    for x in (324, 356):
        r.put(chair, x - 9, 92)
    table(340, 146, 3)
    r.put(left, 288, 120)
    r.put(right, 374, 120)
    for name, x, y in (("Table_Player", 297, 108), ("Table_Ellie", 383, 108), ("Table_Olly", 297, 130), ("Table_Alexander", 383, 130), ("Games_Champion", 340, 86)):
        r.marker(name, x, y)
    for x, y, n, food in ((66, 186, 1, ((2, 0),)), (66, 250, 2, ((5, -7),)), (160, 218, 1, ((7, 0),)), (272, 236, 2, ((4, -7), (4, 8))), (364, 236, 1, ((3, 0),))):
        table(x, y, n, *food)
    for x in (18, 398):
        r.stand(potted(9, 22), x, 282, depth=12)
    r.person("Fussy Diner", 39, 220)
    r.person("Birthday Boy", 133, 188)
    r.person("Hopeful Date", 245, 206)
    r.person("Waiter Julian", 200, 146)
    lights(r, (84, 62), (340, 100), (66, 200), (300, 220), (208, 160))
    return r


# -- town hall, flats ----------------------------------------------------------------------------------
def town_hall():
    r = Hall("Port_Silver_Town_Hall", 26, 16, "civic", "sandstone")
    r.way_out("Port_Silver", MATS["gold"])
    r.lay(carpet(56, 150, (52, 92, 104, 255)), 208, 160)
    for who, x in (("Registrar", 112), ("Points_Shop", 304)):
        r.put(desk(112, "brown", 38), x - 56, 48)
        for side in (-48, 48):
            r.solid(x + side - 8, 48, 16, 30)
        r.solid(x - 56, 86, 112, 13)
        r.marker(who, x, 71)
    r.put(ev(384, 288, 414, 304), 97, 22)
    r.put(ev(384, 288, 414, 304), 289, 22)
    r.hang(ev(451, 288, 480, 304), 208, 22)
    # rope off a place to queue at each desk
    ropes = drawn("12_tournament_inside", 6, 46)
    for x in (112, 304):
        r.stand(ropes, x, 136, depth=9)
    for x in (24, 180, 236, 392):
        r.stand(ev(128, 164, 144, 206), x, 72, depth=12)
    seat = ev(160, 270, 208, 302)
    for x in (70, 346):
        r.stand(seat, x, 200, depth=22, tall=False)
    for x in (24, 392):
        r.stand(ev(128, 164, 144, 206), x, 248, depth=12)
    r.person("Ticket Four Hundred And Twelve", 124, 172)
    r.person("Councillor Winterbourne", 150, 222)
    r.person("IT Support Graham", 366, 116)
    lights(r, (112, 60), (304, 60), (208, 150), (70, 190), (346, 190))
    return r


def flats():
    r = Hall("Port_Silver_Flats", 26, 16, "sage", "olive")
    r.way_out("Port_Silver", MATS["blue"])
    # the lift nobody has ever seen work, the locked door to the stairs, and the post
    r.hang(inn(0, 264, 36, 296), 208, 16)
    r.stand(drawn("12_tournament_inside", 6, 40), 208, 76, depth=9)
    r.hang(ev(384, 80, 424, 112), 146, 17)
    r.stand(drawn(WASH, 3, 46), 40, 68, depth=14)
    r.hang(drawn(WASH, 6, 40), 88, 20)
    r.lay(carpet(92, 62, (74, 110, 164, 255)), 70, 172)
    r.stand(drawn("38_hotel_lobby", 4, 44), 70, 160, tall=False, depth=22)
    r.stand(drawn("38_hotel_lobby", 8, 36), 70, 192, tall=False, depth=16)
    r.stand(fern(), 18, 248, depth=12)
    r.stand(fern(), 252, 66, depth=12)
    # the launderette: the machines along the wall, a table to fold on and a bench to wait on
    r.floor("washroom", 266, 48, r.w - 5, 238)
    for x, which in ((292, 1), (338, 2), (384, 5)):
        r.stand(drawn(WASH, which, 46), x, 70, depth=16)
    r.stand(drawn(WASH, 4, 50), 338, 156, tall=False, depth=24)
    r.stand(drawn("45_station_inside", 5, 48), 338, 226, depth=14)
    r.person("Waiting For The Lift", 208, 100)
    r.person("Third Floor Neighbour", 390, 196)
    r.person("Washing Machine Fan", 322, 90)
    r.person("Launderette Yvonne", 290, 138)
    lights(r, (112, 60), (338, 60), (70, 150), (338, 170))
    return r


# -- the station ---------------------------------------------------------------------------------------
def station():
    """Two flights of steps up to the platforms, each in its own recess with the gates right across it, and the tickets between."""
    r = Hall("Port_Silver_Station", 31, 21, "grey", "slab")
    r.way_out("Port_Silver", MATS["blue"])
    recesses = ((40, 1, "TrainStation", "Train_Arrival"), (376, 2, "Town_3", "Train_Arrival_2"))
    _recessed_wall(r, 80, [x for x, *_ in recesses])
    stairs = drawn(WASH, 8, 60)
    gate = drawn("239_station_hall", 1, 80, 32)      # from wall to wall
    for x, number, target, arrival in recesses:
        r.put(stairs, x + 40 - stairs.width // 2, 80 - stairs.height)
        r.put(gate, x, 114 - gate.height)
        r.over.alpha_composite(gate.crop((0, 0, gate.width, 12)), (x, 114 - gate.height))
        r.solid(x, 98, 80, 13)
        arrows = ev(416, 368, 448, 400)
        r.put(arrows.crop((0, 0, arrows.width, 15)), x + 6, 115)
        r.put(arrows.crop((0, 16, arrows.width, 31)), x + 44, 115)
        r.hang(sign(str(number), board=(32, 85, 105, 255)), x + 96 if number == 1 else x - 16, 86)
        r.door(target, x + 40, 118, "below", (72, 12))
        r.marker(arrival, x + 40, 148)
    # Arrival only. Travel keeps control of the existing Platform 2 lock.
    r.door("Goldridge_Harbour", 416, 118, "below", (72, 12))
    r.arrivals.add("Goldridge_Harbour")
    # tickets, and the board nobody believes
    r.put(desk(120, "blue", 38), 188, 112)
    r.solid(188, 150, 120, 13)
    for x in (188, 292):
        r.solid(x, 112, 16, 30)
    r.marker("Station_Staff", 248, 135)
    r.hang(led_board([("CELESTE", "HERE", False), ("GOLDRIDGE", "LATE", True), ("GOLDENROD", "SOON", False)], 96), 248, 81)
    # somewhere to wait
    bench = drawn(TRAINS, 5, 48)
    for x in (52, 116):
        for y in (278, 318):
            r.stand(bench, x, y, depth=14)
    r.stand(drawn(TRAINS, 8, 22), 476, 182, depth=10)
    for x in (152, 344):
        r.stand(drawn(HALLWAY, 4, 25), x, 132, depth=14)
    r.stand(drawn("31_city_street", 4, 15), 20, 136, depth=11)
    for x, y in ((20, 180), (196, 328), (300, 328)):
        r.stand(fern(), x, y, depth=12)
    r.stand(drawn("239_station_hall", 6, 48), 38, 236, depth=16)
    # left luggage
    for x in (404, 454):
        r.stand(drawn(TRAINS, 6, 46), x, 240, depth=16)
    r.counter(drawn("41_restaurant", 3, 70, 25), 430, 286, (("", 0),))
    r.markers.pop()
    r.stand(drawn(TRAINS, 7, 36), 368, 312, depth=16)
    r.marker("Police_Officer", 256, 216)
    r.person("Silver Trainspotter", 150, 160)
    r.person("Hat Box Lady", 336, 262)
    r.person("Commuter Adrian", 340, 184)
    r.person("Left Luggage Basil", 430, 271)
    lights(r, (80, 90), (248, 124), (416, 90), (90, 240), (248, 240), (420, 250))
    return r


def _recessed_wall(r, top, recesses, wide=80, deep=56):
    """Moves a Hall's back wall down to `top`, with recesses `wide` across and `deep` pixels back in it."""
    where, box, rim = WALLS["grey"]
    face, rim = sheet(where).crop(box), rim + (255,)
    foot = top + face.height
    r.ground.paste((0, 0, 0, 255), (0, 0, r.w, top))
    r.pave(sheet(FLOORS["slab"][0]).crop(FLOORS["slab"][1]), 0, foot - 48, r.w, foot + 16)
    r.solids = [b for b in r.solids if b[1] > 48 or b[2] < r.w]
    d = ImageDraw.Draw(r.ground)

    def wall(x0, x1, y):
        for x in range(x0, x1, face.width):
            r.ground.paste(face.crop((0, 0, min(face.width, x1 - x), face.height)), (x, y))
        d.rectangle((x0, y - 4, x1 - 1, y - 1), rim)
        d.line((x0, y - 5, x1 - 1, y - 5), LINE)
        r.ground.alpha_composite(Image.new("RGBA", (x1 - x0, 3), (30, 24, 50, 60)), (x0, y + face.height))

    at = 0
    d.rectangle((0, top - deep - 5, r.w, foot), (0, 0, 0, 255))
    for x in recesses:
        r.pave(sheet(FLOORS["slab"][0]).crop(FLOORS["slab"][1]), x, top - deep + face.height, x + wide, foot + 1)
        wall(x, x + wide, top - deep)
    for x in [*recesses, r.w]:
        wall(at, x, top)
        r.solid(at, 0, x - at, foot - HEAD_ROOM)
        at = x + wide
    for x in recesses:
        for u, line in ((x - 4, x - 5), (x + wide, x + wide + 4)):
            d.rectangle((u, top - deep - 4, u + 3, top - 1), rim)
            d.line((line, top - deep - 5, line, top - 5), LINE)
    for u, line in ((0, 4), (r.w - 4, r.w - 5)):
        d.rectangle((u, top - 4, u + 3, foot + 20), rim)
        d.line((line, top, line, foot + 20), shade(rim, 0.6))


# -- the island's huts -----------------------------------------------------------------------------------
def _hut(name, wall, floor):
    r = Hall(name, 14, 10, wall, floor)
    r.way_out("Southern_Island", MATS["green"])
    lights(r, (112, 60), (112, 120))
    return r


def card_hut():
    """The counter in the left-hand corner, and a table by the door for anybody who can't wait."""
    r = _hut("Southern_Island_Card_Hut", "umber", "driftwood")
    r.counter(beside(drawn(CARDS, 1, 34, 25), drawn(CARDS, 1, 34, 25), drawn(CARDS, 4, 34, 30)), 56, 86, (("Card_Seller", 30),), lift=5)
    r.close(drawn(CARDS, 5, 32), 123, 100)
    r.hang(framed("base2-1", "base2-3", "base2-11"), 56, 17)
    r.stand(drawn(CARDS, 6, 34), 164, 70, depth=14)
    r.stand(drawn(CARDS, 6, 34), 200, 70, depth=14)
    r.lay(carpet(84, 48, (74, 128, 126, 255)), 176, 122)
    r.stand(drawn(CARDS, 11, 36), 176, 132, tall=False, depth=22)
    for x in (148, 204):
        r.stand(drawn(CARDS, 13, 14), x, 128, tall=False, depth=11)
    r.stand(potted(12, 26), 24, 152, depth=11)
    return r


def gift_hut():
    """Turquoise and coral, with the counter on the right and the presents down the left."""
    r = _hut("Southern_Island_Gift_Hut", "turquoise", "peach")
    r.serve(worktop("wood", 116, 38, left=True, tills=(72,)), 103, 86, (("Gift_Seller", 175),))
    for n, x in ((8, 124), (11, 200)):
        r.put(drawn(MARKET, n, 18), x - 9, 82)
    r.hang(drawn(WALL_THINGS, 2, 22), 164, 17)
    r.stand(drawn(GIFTS, 6, 26), 24, 76, depth=14)
    r.stand(P["surf_red"], 62, 72, depth=12)
    r.stand(drawn(GIFTS, 4, 40), 32, 122, depth=16)
    r.stand(drawn(GIFTS, 3, 26), 76, 126, depth=10)
    r.stand(drawn(GIFTS, 2, 30), 200, 152, depth=16)
    return r


def bait_hut():
    """A counter from wall to wall, the rods safely behind it."""
    r = _hut("Southern_Island_Bait_Hut", "slate", "wet_slate")
    r.serve(worktop("steel", 214, 42, tills=(107,)), 5, 90, (("Bait_Seller", 112),))
    for c, x in (("blue", 26), ("yellow", 48), ("red", 70)):
        r.put(P["bait_" + c], x - 8, 88)
    r.stand(P["rods_wide"], 40, 78, depth=14)
    r.stand(P["rods"], 184, 78, depth=14)
    r.hang(P["fish_picture"], 112, 20)
    r.stand(drawn(MARKET, 13, 26), 22, 150, depth=14)
    r.stand(drawn(MARKET, 11, 26), 50, 150, depth=14)
    for x, c in ((168, "green"), (202, "yellow")):
        r.stand(P["cool_" + c], x, 150)
    return r


def lodge():
    r = _hut("Southern_Island_Lodge", "sky", "bleached")
    r.lay(P["rug_round_sand"], 112, 110)
    # the window's glass is a hole: the sea behind it moves (Southern_Island_Lodge.gd)
    r.hang(sea_window(60, 28, panes=3), 112, 17)
    for x0, x1 in ((3, 20), (23, 38), (41, 57)):
        r.ground.paste((0, 0, 0, 0), (82 + x0, 20, 82 + x1, 41))
    bed = drawn(HOTEL, 1, 25)
    r.stand(bed, 112, 44 + bed.height, depth=bed.height - 12, tall=False)
    r.marker("Bed", 112, 44 + bed.height - 22)
    side = lamp_on(drawn(HOTEL, 3, 17), drawn(HOTEL, 8, 12))
    r.stand(side, 138, 68, depth=14)
    r.marker("Pokemon_Bed", 176, 84)
    r.stand(inn(192, 180, 224, 206), 34, 70, depth=16)
    r.stand(drawn(CARDS, 12, 34), 48, 128, tall=False, depth=20)
    for x in (-1, 1):
        r.stand(drawn(CARDS, 13, 14), 48 + x * 26, 122, tall=False, depth=11)
    r.stand(potted(12, 30), 202, 154, depth=11)
    return r


ROOMS = {"Port_Silver_Hotel_Corridor": corridor, "Port_Silver_Hotel_Room": room_301, "Port_Silver_Hotel_Room_Olly_Ellie": room_302,
         "Port_Silver_Hotel_Room_Alexander": room_303, "Port_Silver_Mirror_Room": mirror, "Port_Silver_Card_Mart": card_mart,
         "Port_Silver_Gift_Shop": gift_shop, "Port_Silver_Food_Hall": food_hall, "Port_Silver_Restaurant": restaurant,
         "Port_Silver_Town_Hall": town_hall, "Port_Silver_Station": station, "Port_Silver_Flats": flats, "Southern_Island_Card_Hut": card_hut,
         "Southern_Island_Gift_Hut": gift_hut, "Southern_Island_Bait_Hut": bait_hut, "Southern_Island_Lodge": lodge}
