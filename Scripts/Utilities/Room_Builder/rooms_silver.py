"""Port Silver's rooms and the island's huts, in Celeste Harbour's tiles with the furniture drawn for them.

Every room: a door you can see the way out of, what the room is for against the back wall, and a clear floor between."""
import os

from drawn import drawn
from halls import MATS, Hall, desk, ev, inn, lamp_on
from room_kit import PROJECT, Image, beside, carpet, on_top, sea_window
from room_parts import doll, led_board
from room_props import P

TELLY = ("TV", "There's nothing on.")     # what is on comes from TV_Guide.gd
HOTEL, HALLWAY, DINER, KITCHEN, CARDS, GIFTS, SHOP, WASH, TRAINS = ("39_hotel_room", "40_corridor", "41_restaurant", "42_kitchen", "43_card_shop", "44_gift_shop", "13_shop_inside",
                                                                              "47_laundry_and_lobby", "45_station_inside")


def plant():
    return inn(144, 198, 160, 224)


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


def card_mart():
    r = Hall("Port_Silver_Card_Mart", 24, 16, "blue", "mint")
    r.way_out("Port_Silver", MATS["blue"])
    case, till = drawn(CARDS, 1, 34, 25), drawn(CARDS, 4, 34, 30)
    for who, x in (("Deck_Seller", 74), ("Pack_Seller", 192), ("Card_Buyer", 310)):
        r.counter(beside(case, case, till), x, 86, ((who, -17),), lift=5)
    for x in (22, 133, 251, 362):
        r.stand(drawn(CARDS, 5, 30), x, 70, depth=16)
    for x, trio in ((78, ("neo1-9", "neo1-4", "neo1-18")), (192, ("base1-2", "base1-4", "base1-15")), (306, ("neo1-10", "neo1-11", "neo1-12"))):
        r.hang(framed(*trio), x, 17)
    # two tables to play at, and the bargain boxes
    for x in (112, 272):
        r.stand(drawn(CARDS, 11, 40), x, 176, tall=False, depth=26)
        for side in (-1, 1):
            r.stand(drawn(CARDS, 13, 16), x + side * 32, 172, tall=False, depth=14)
    for x in (30, 354):
        r.stand(drawn(CARDS, 10, 28), x, 196, tall=False, depth=22)
    r.marker("Ellie", 192, 160)
    r.person("Card Mart Regular", 304, 216)
    r.person("Card Mart Mum", 80, 214)
    lights(r, (80, 60), (192, 60), (304, 60), (112, 170), (272, 170))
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
    r = Hall("Port_Silver_Gift_Shop", 22, 15, "cream", "tan")
    r.way_out("Port_Silver", MATS["red"])
    r.hang(sea_window(60, 26, panes=3), 176, 18)
    case, coins, till = drawn(GIFTS, 5, 32, 25), drawn(GIFTS, 4, 30, 25), drawn(CARDS, 4, 34, 30)
    r.counter(beside(case, till), 88, 86, (("Gift_Seller", -16),), lift=5)
    r.counter(beside(coins, till), 264, 86, (("Doll_Seller", -17),), lift=5)
    for x, which in ((36, 1), (140, 6), (212, 6), (318, 1)):
        r.stand(drawn(GIFTS, which, 36 if which == 1 else 24), x, 78, depth=16)
    for x, y, names in ((64, 160, DOLLS[:3]), (64, 208, DOLLS[3:6]), (288, 160, DOLLS[6:9]), (288, 208, (DOLLS[9], DOLLS[2], DOLLS[0]))):
        r.stand(doll_shelf(names), x, y, depth=24)
    r.stand(drawn(GIFTS, 7, 36), 176, 164, depth=18)
    r.stand(drawn(GIFTS, 3, 26), 132, 214, depth=10)
    r.stand(drawn(GIFTS, 2, 30), 220, 212, depth=16)
    r.person("Souvenir Hunter", 226, 154)
    lights(r, (88, 60), (264, 60), (176, 150))
    return r


def food_hall():
    r = Hall("Port_Silver_Food_Hall", 26, 17, "glass", "stone")
    r.way_out("Port_Silver", MATS["green"])
    # the till in the middle of the back wall, the fridges against the wall on both sides of it
    fridge, till, case = drawn(SHOP, 7, 34), drawn(CARDS, 4, 34, 30), drawn(KITCHEN, 3, 44, 25)
    r.counter(beside(case, till), 208, 86, (("Food_Seller", -16),), lift=5)
    for x in (24, 58, 92, 324, 358, 392):
        r.stand(fridge, x, 78, depth=14)
    # four stalls in two rows with a wide aisle between
    fruit, fish = drawn(SHOP, 5, 60), drawn(SHOP, 6, 60)
    for x, y, stall in ((64, 168, fruit), (352, 168, fish), (64, 244, fish), (352, 244, fruit)):
        r.stand(stall, x, y, depth=22)
    r.stand(drawn(SHOP, 4, 34), 128, 168, depth=16)
    r.stand(drawn(SHOP, 4, 34), 288, 168, depth=16)
    r.stand(P["trolley_front"], 128, 252, depth=16)
    r.stand(P["trolley_front_red"], 288, 252, depth=16)
    r.person("Free Sample Man", 256, 178)
    r.person("Wonky Trolley Lady", 152, 224)
    lights(r, (92, 60), (208, 60), (324, 60), (64, 180), (352, 180), (208, 200))
    return r


def restaurant():
    r = Hall("Port_Silver_Restaurant", 26, 18, "wood", "red_brown")
    r.way_out("Port_Silver", MATS["red"])
    # the kitchen on the left behind its counter, with a floor of its own
    r.floor("stone", 5, 48, 178, 112)
    for x, n, w in ((22, 5, 32), (58, 1, 32), (92, 6, 32), (134, 2, 44)):
        r.stand(drawn(KITCHEN, n, w), x, 72, depth=14)
    r.hang(drawn(KITCHEN, 9, 36), 58, 12)
    r.hang(drawn(KITCHEN, 7, 40), 118, 17)
    side = drawn(KITCHEN, 3, 44, 25)
    r.counter(beside(side, side, side, drawn(DINER, 9, 38, 30)), 89, 104, (("Server", 0),), lift=5)
    r.hang(sea_window(60, 26, panes=3), 226, 18)
    r.hang(sea_window(60, 26, panes=3), 302, 18)
    r.hang(sea_window(60, 26, panes=3), 378, 18)
    r.stand(drawn(DINER, 10, 40), 226, 78, depth=16)
    # one long table for the champion's party, by the windows
    chair, back = drawn(DINER, 4, 18), drawn(DINER, 5, 18)
    left, right = drawn(DINER, 6, 18), drawn(DINER, 7, 18)

    def table(x, y, long=False):
        im = drawn(DINER, 3, 62, 30) if long else drawn(DINER, 2, 34)
        r.stand(im, x, y, tall=False, depth=im.height - 4)
        for px, seat in ((-1, left), (1, right)):
            r.put(seat, x + px * (im.width // 2 + 11) - 9, y - 32)
            r.solid(x + px * (im.width // 2 + 11) - 7, y - 18, 14, 10)

    for x in (324, 356):
        r.put(chair, x - 9, 92)
    table(340, 146, True)
    r.put(left, 288, 120)
    r.put(right, 374, 120)
    for name, x, y in (("Table_Player", 297, 108), ("Table_Ellie", 383, 108), ("Table_Olly", 297, 130), ("Table_Alexander", 383, 130), ("Games_Champion", 340, 86)):
        r.marker(name, x, y)
    for x, y in ((66, 186), (66, 250), (160, 218), (272, 236), (364, 236)):
        table(x, y)
    r.stand(fern(), 18, 282, depth=12)
    r.stand(fern(), 398, 282, depth=12)
    r.person("Fussy Diner", 39, 220)
    r.person("Birthday Boy", 133, 188)
    r.person("Hopeful Date", 245, 206)
    r.person("Waiter Julian", 200, 146)
    lights(r, (84, 62), (340, 100), (66, 200), (300, 220), (208, 160))
    return r


# -- town hall, flats ----------------------------------------------------------------------------------
def town_hall():
    r = Hall("Port_Silver_Town_Hall", 26, 16, "wood", "navy")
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
    r = Hall("Port_Silver_Flats", 26, 16, "cream", "slab")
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
    """Tickets by the door, a gate and a flight of steps to each platform, and the luggage nobody collects."""
    r = Hall("Port_Silver_Station", 31, 17, "grey", "slab")
    r.way_out("Port_Silver", MATS["blue"])
    stairs, gate, bench = drawn(WASH, 8, 48), drawn(TRAINS, 3, 26), drawn(TRAINS, 5, 48)
    for x, number, target in ((184, 1, "TrainStation"), (294, 2, "Town_3")):
        r.put(stairs, x - 24, 58 - stairs.height)
        r.hang(PLATFORM_SIGNS[number - 1](), x, 12)
        r.door(target, x, 50, "below")
        r.solid(x - 25, 40, 6, 16)
        r.solid(x + 19, 40, 6, 16)
        for side in (-1, 1):
            r.stand(drawn(TRAINS, 2, 16), x + side * 26, 112, depth=9)
        r.put(gate.crop((gate.width - 10, 0, gate.width, gate.height)), x - 5, 112 - gate.height)
        r.solid(x - 5, 103, 10, 6)
    # Arrival only. Travel keeps control of the existing Platform 2 lock.
    r.door("Goldridge_Harbour", 294, 50, "below")
    r.arrivals.add("Goldridge_Harbour")
    r.marker("Train_Arrival", 184, 84)
    # tickets, and the board nobody believes
    r.put(desk(104, "brown", 38), 368, 48)
    r.solid(368, 86, 104, 13)
    for x in (368, 456):
        r.solid(x, 48, 16, 30)
    r.marker("Station_Staff", 420, 71)
    r.hang(led_board([("CELESTE", "HERE", False), ("CELESTE", "LATE", True), ("GOLDENROD", "SOON", False)], 96), 420, 17)
    # somewhere to wait
    for x in (52, 112):
        for y in (170, 214):
            r.stand(bench, x, y, depth=14)
    for x in (24, 52):
        r.stand(drawn(HALLWAY, 4, 25), x, 66, depth=14)
    r.stand(drawn("31_city_street", 4, 15), 78, 64, depth=11)
    r.stand(drawn(TRAINS, 8, 22), 239, 78, depth=10)
    for x in (120, 344, 484):
        r.stand(fern(), x, 64, depth=12)
    # left luggage
    r.stand(drawn(TRAINS, 6, 46), 404, 168, depth=16)
    r.stand(drawn(TRAINS, 6, 46), 454, 168, depth=16)
    r.counter(drawn("41_restaurant", 3, 70, 25), 430, 214, (("", 0),))
    r.markers.pop()
    r.stand(drawn(TRAINS, 7, 36), 366, 240, depth=16)
    r.marker("Police_Officer", 256, 152)
    r.person("Silver Trainspotter", 128, 84)
    r.person("Hat Box Lady", 330, 206)
    r.person("Commuter Adrian", 344, 132)
    r.person("Left Luggage Basil", 430, 199)
    lights(r, (112, 60), (239, 60), (420, 60), (80, 180), (248, 180), (420, 190))
    return r


def _platform(box):
    return lambda: ev(*box)


# Celeste Harbour's own signs for its two platforms
PLATFORM_SIGNS = (_platform((88, 296, 104, 304)), _platform((106, 296, 121, 304)))


# -- the island's huts -----------------------------------------------------------------------------------
def _hut(name):
    r = Hall(name, 14, 10, "log", "brown")
    r.way_out("Southern_Island", MATS["green"])
    lights(r, (112, 60), (112, 120))
    return r


def card_hut():
    r = _hut("Southern_Island_Card_Hut")
    case = drawn(CARDS, 1, 34, 25)
    r.counter(beside(case, case, drawn(CARDS, 4, 34, 30)), 112, 86, (("Card_Seller", -17),), lift=5)
    for x in (30, 194):
        r.stand(drawn(CARDS, 5, 32), x, 76, depth=16)
    r.stand(drawn(CARDS, 10, 28), 30, 142, tall=False, depth=22)
    r.stand(plant(), 206, 150, depth=11)
    return r


def gift_hut():
    r = _hut("Southern_Island_Gift_Hut")
    r.counter(beside(drawn(GIFTS, 5, 32, 25), drawn(GIFTS, 4, 32, 25), drawn(CARDS, 4, 34, 30)), 112, 86, (("Gift_Seller", -16),), lift=5)
    r.stand(P["surf_red"], 28, 74, depth=12)
    r.stand(P["surf_blue"], 196, 74, depth=12)
    r.stand(drawn(GIFTS, 3, 26), 28, 142, depth=10)
    r.stand(drawn(GIFTS, 2, 30), 194, 140, depth=16)
    return r


def bait_hut():
    r = _hut("Southern_Island_Bait_Hut")
    r.counter(on_top(beside(drawn(KITCHEN, 3, 44, 25), drawn(CARDS, 4, 34, 30)), (P["bait_blue"], 26, 17)), 112, 86, (("Bait_Seller", -26),), lift=5)
    r.stand(P["rods_wide"], 32, 74, depth=14)
    r.stand(P["rods"], 192, 74, depth=14)
    r.hang(P["fish_picture"], 112, 24)
    for x, y, c in ((28, 128, "blue"), (28, 148, "yellow"), (196, 144, "green")):
        r.stand(P["cool_" + c], x, y)
    return r


def lodge():
    r = _hut("Southern_Island_Lodge")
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
    r.stand(P["surf_blue"], 196, 70, depth=12)
    r.stand(plant(), 206, 154, depth=11)
    return r


ROOMS = {"Port_Silver_Hotel_Corridor": corridor, "Port_Silver_Hotel_Room": room_301, "Port_Silver_Hotel_Room_Olly_Ellie": room_302,
         "Port_Silver_Hotel_Room_Alexander": room_303, "Port_Silver_Mirror_Room": mirror, "Port_Silver_Card_Mart": card_mart,
         "Port_Silver_Gift_Shop": gift_shop, "Port_Silver_Food_Hall": food_hall, "Port_Silver_Restaurant": restaurant,
         "Port_Silver_Town_Hall": town_hall, "Port_Silver_Station": station, "Port_Silver_Flats": flats, "Southern_Island_Card_Hut": card_hut,
         "Southern_Island_Gift_Hut": gift_hut, "Southern_Island_Bait_Hut": bait_hut, "Southern_Island_Lodge": lodge}
