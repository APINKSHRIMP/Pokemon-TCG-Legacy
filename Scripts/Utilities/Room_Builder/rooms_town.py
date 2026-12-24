"""The rest of Port Silver, the Neo tournament, the train and the island huts."""
import os
import interior_art

from room_kit import LINE, PROJECT, Image, Room, beside, carpet, flip, on_top, sea_window, shade, sign, stack
from room_parts import (PACK_COLOURS, ball, banner, booster, counter, deck_box, doll, hatbox, led_board, led_number, match_table,
                        on_ice, reception, row_of, shelves, suitcase, train_side, tuba, view_window, wall_shelf)
from room_props import P

CRIMSON = (150, 42, 58, 255)
NAVY = (52, 78, 128, 255)
TEAL = (38, 98, 112, 255)
KEEPER = 34        # how far above the foot of a counter its keeper stands: near enough to be talked to

PACKS = [booster(c) for c in PACK_COLOURS]
DECKS = [deck_box(c) for c in PACK_COLOURS]


def turned(things, by):
    return things[by:] + things[:by]


def station():
    r = Room("Port_Silver_Station", 31, 17, wall=(0, 8), floor=(4, 30), wall_rows=4)
    interior_art.concourse(r)
    r.way_out("Port_Silver", mat=P["mat_blue"])
    train = train_side(r.w, 34)
    for x, w in ((22, 56), (84, 56), (221, 36)):
        r.put(view_window(train, x, w, 38), x, 16)
    # platform 1 for Celeste Harbour; platform 2 is as far away as Bill's goodbye walks (Silver_Days_Cutscene)
    for x, title in ((184, "PLATFORM 1"), (294, "PLATFORM 2")):
        r.lay(P["rug_dark_green"], x, 80)
        r.hang(sign(title), x, 20)
        r.stand(P["gate_left"], x - 32, 116, depth=20)
        r.stand(P["gate_right"], x + 32, 116, depth=20)
    r.wall_door(P["door_glass"], "TrainStation", 184)
    r.wall_door(P["door_glass"], "Town_3", 294)
    r.marker("Train_Arrival", 184, 84)
    # tickets, and the board nobody believes
    office = P["ticket_office"].copy()
    for x in (0, office.width - 1):
        office.paste(LINE, (x, 0, x + 1, office.height - 2))
    r.stand(office, 414, 104, depth=30)
    r.marker("Station_Staff", 396, 74)
    r.hang(led_board([("7:45 CELESTE", "HERE", False), ("8:15 CELESTE", "LATE", True), ("9:20 GOLDENROD", "SOON", False)], 132), 408, 9)
    r.stand(P["rope_posts_silver"], 414, 132, depth=12)
    # somewhere to wait
    for y in (156, 196):
        r.stand(beside(*[P["seat_blue_down"]] * 4, gap=2), 54, y)
    r.stand(P["vending"], 32, 104, depth=20)
    r.stand(P["vending_drink"], 58, 104, depth=20)
    r.stand(P["bin"], 80, 104, depth=12)
    r.stand(P["plant_big"], 28, 252)
    # left luggage
    bags = [suitcase((150, 90, 60)), suitcase((74, 112, 160)), hatbox((206, 110, 150)), suitcase((86, 132, 92)), hatbox((226, 168, 52))]
    r.stand(stack(sign("LEFT LUGGAGE"), shelves(86, bags, turned(bags, 2))), 428, 190, depth=26)
    r.stand(counter(92, "wood", (P["phone_red"], 70, 12), (hatbox((134, 84, 168)), 8, 12)), 428, 244)
    r.stand(tuba(), 370, 188, depth=8)
    r.put(suitcase((206, 66, 58), 18, 12), 360, 226)
    r.lay(carpet(60, 46, NAVY), 248, 236)
    r.marker("Police_Officer", 140, 168)
    r.person("Silver Trainspotter", 112, 78)
    r.person("Hat Box Lady", 320, 214)
    r.person("Commuter Adrian", 350, 138)
    r.person("Left Luggage Basil", 428, 210)
    for x in (112, 240, 400):
        r.light(x, 60)
    r.light(248, 180)
    return r


def restaurant():
    r = Room("Port_Silver_Restaurant", 26, 18, wall=(22, 13), floor=(4, 12))
    interior_art.kitchen(r)
    r.way_out("Port_Silver", mat=P["mat_red"])
    r.lay(carpet(48, 150, CRIMSON), 208, 200)
    r.hang(sign("PIER NINE"), 208, 8)
    r.hang(sea_window(54, 30, panes=3), 300, 10)
    r.hang(sea_window(54, 30, panes=3), 368, 10)
    # the kitchen
    r.put(beside(P["fridge"], P["fridge_dark"]), 20, 30)
    r.put(beside(P["stove"], P["stove_blue"], P["stove"]), 56, 34)
    r.hang(P["bar_shelf"], 128, 20)
    r.hang(P["clock"], 162, 14)
    r.stand(counter(132, "tile", (P["plate"], 16, 12), (P["cake"], 34, 13), (P["pie"], 52, 12), (P["salad"], 104, 12)), 84, 104)
    r.solid(16, 40, 128, 14)
    r.marker("Server", 84, 70)
    r.stand(P["tank_lobster"], 246, 78, depth=22)
    r.stand(P["plant"], 176, 74, depth=14)
    # tables

    def table(x, base, cloth, *things, chairs=True):
        r.stand(on_top(P[cloth], *things), x, base, tall=False)
        if chairs:
            if x != 66:
                r.put(P["chair_right"], x - 34, base - 34)
            r.put(P["chair_left"], x + 21, base - 34)

    table(66, 170, "table_cloth_red", (P["breakfast"], 3, 18), (P["plate"], 14, 30))
    table(66, 236, "table_cloth_white", (P["salad"], 3, 18), (P["fruit_plate"], 14, 30))
    table(140, 206, "table_cloth_red", (P["cake"], 8, 22))
    table(272, 246, "table_cloth_white", (P["plate"], 3, 18), (P["plate"], 14, 30))
    table(362, 236, "table_cloth_red", (P["pie"], 8, 22))
    # the champion's table by the window, and room for four
    r.lay(carpet(110, 76, NAVY), 340, 128)
    r.stand(on_top(P["table_cloth_white"], (P["breakfast"], 2, 14), (P["fruit_plate"], 16, 16), (P["salad"], 8, 30)), 340, 146, tall=False)
    for x, chair in ((312, "chair_right"), (368, "chair_left")):
        for y in (120, 144):
            r.put(P[chair], x - 6, y - 22)
    r.marker("Table_Player", 312, 108)
    r.marker("Table_Ellie", 368, 108)
    r.marker("Table_Olly", 312, 132)
    r.marker("Table_Alexander", 368, 132)
    interior_art.supper(r)
    r.marker("Games_Champion", 340, 84)
    r.stand(P["palm"], 34, 278)
    r.stand(P["palm"], 382, 278)
    r.person("Fussy Diner", 40, 214)
    r.person("Birthday Boy", 114, 184)
    r.person("Hopeful Date", 244, 222)
    r.person("Waiter Julian", 176, 122)
    for x, y in ((84, 60), (340, 100), (66, 200), (300, 220)):
        r.light(x, y)
    return r


def _shop(name, title, cols, rows, wall, floor, mat="mat_red"):
    r = Room(name, cols, rows, wall=wall, floor=floor)
    if name == "Port_Silver_Food_Hall":
        interior_art.market(r)
    if name == "Port_Silver_Gift_Shop":
        interior_art.keepsakes(r)
    if name == "Port_Silver_Flats":
        interior_art.residents(r)
    if name == "Port_Silver_Card_Mart":
        interior_art.silver_cards(r)
    r.way_out("Port_Silver", mat=P[mat])
    r.hang(sign(title), r.w // 2, 8)
    for x in (r.w // 4, r.w * 3 // 4):
        r.light(x, 60)
    r.light(r.w // 2, r.h - 80)
    return r


def card_mart():
    r = _shop("Port_Silver_Card_Mart", "SILVER CARDS", 24, 16, (22, 4), (12, 30), "mat_blue")

    for i, (who, x) in enumerate((("Deck_Seller", 80), ("Pack_Seller", 192), ("Card_Buyer", 304))):
        r.stand(counter(84, "wood", (P["monitor"], 58, 10), ((row_of(DECKS if i == 0 else PACKS, 34)), 6, 12)), x, 106)
        r.marker(who, x, 106 - KEEPER)
        if i != 1:
            r.hang(wall_shelf(74, turned(DECKS, i) if i == 0 else turned(PACKS, 3)), x, 10)
            r.hang(wall_shelf(74, turned(PACKS, i * 2)), x, 27)
        else:
            r.hang(wall_shelf(74, turned(PACKS, 5)), x, 27)
    for x in (16 + 26, 384 - 16 - 26):
        r.stand(shelves(48, PACKS, turned(PACKS, 2), DECKS), x, 160)
        r.stand(shelves(48, turned(PACKS, 4), turned(DECKS, 2), turned(PACKS, 1)), x, 226)
    r.lay(carpet(112, 74, NAVY), 192, 176)
    r.stand(match_table((74, 132, 190)), 192, 190, depth=24)
    r.put(P["stool_red"], 186, 194)
    r.put(P["stool_red"], 186, 140)
    r.stand(P["plant_big"], 124, 228, solid=True)
    r.stand(P["plant_big"], 262, 228)
    interior_art.collectibles(r)
    r.marker("Ellie", 128, 150)
    r.person("Card Mart Regular", 290, 196)
    r.person("Card Mart Mum", 92, 200)
    return r


def gift_shop():
    r = _shop("Port_Silver_Gift_Shop", "KEEPSAKES", 22, 15, (22, 2), (4, 2))
    r.hang(sea_window(54, 20, panes=3), 176, 25)
    toys = [doll(n) for n in ("Caterpie", "Ledyba", "Mew", "Celebi", "Venonat", "Scyther", "Heracross", "Butterfree", "Yanma", "Paras")]
    r.stand(counter(84, "weave", (P["vase_small_blue"], 8, 14), (P["vase_small_gold"], 22, 14), (P["monitor"], 58, 10)), 88, 106)
    r.marker("Gift_Seller", 88, 106 - KEEPER)
    r.stand(counter(84, "weave", (toys[2], 6, 13), (toys[3], 22, 13), (toys[0], 34, 13), (P["monitor"], 58, 10)), 264, 106)
    r.marker("Doll_Seller", 264, 106 - KEEPER)
    r.hang(wall_shelf(76, [P["vase_small_red"], P["flowers_pink"], P["vase_small_green"], P["flowers_blue"]]), 72, 20)
    r.hang(wall_shelf(76, toys[4:]), 280, 20)
    r.stand(shelves(62, toys, turned(toys, 4)), 303, 164)
    r.stand(shelves(62, turned(toys, 7), turned(toys, 2)), 303, 222)
    pots = [P["vase_small_blue"], P["vase_small_red"], P["vase_small_gold"], P["vase_small_green"]]
    r.stand(shelves(62, pots, [P["table_lamp_red"], P["table_lamp_cream"], P["table_lamp_blue"]]), 49, 164)
    r.stand(shelves(62, [P["flowers_yellow"], P["flowers_pink"], P["flowers_white"]], turned(pots, 2)), 49, 222)
    r.lay(carpet(116, 78, (134, 84, 140, 255)), 176, 168)
    r.stand(on_top(P["table_red"], (toys[5], 2, 14), (toys[2], 20, 13), (toys[1], 3, 27), (toys[6], 20, 27)), 176, 188)
    r.stand(P["globe"], 118, 212, depth=12)
    r.stand(P["mirror"], 234, 214, depth=12)
    r.person("Souvenir Hunter", 230, 160)
    return r


def food_hall():
    r = _shop("Port_Silver_Food_Hall", "PORT MARKET", 26, 17, (0, 0), (0, 4), "mat_green")
    r.stand(counter(116, "tile", (P["doughnuts"], 8, 14), (P["bread_basket"], 46, 13), (P["monitor"], 88, 10)), 208, 106)
    r.marker("Food_Seller", 208, 106 - KEEPER)
    for x in (32, 62, 354, 384):
        r.stand(P["fridge_glass"], x, 80, depth=20)
    r.stand(P["bread_rack"], 100, 82, depth=20)
    r.stand(P["bread_stand"], 316, 82, depth=20)
    # bread, round and round
    r.stand(beside(P["bread_stand"], P["bread_rack"], P["bread_stand"], gap=2), 66, 150)
    r.stand(beside(P["bread_rack"], P["bread_stand"], P["bread_rack"], gap=2), 66, 206)
    crates = ["limes", "tomatoes", "oranges", "lemons", "apples", "melons"]
    for row, base in ((0, 150), (3, 206)):
        r.stand(beside(*[P["crate_" + c] for c in crates[row:] + crates[:row]][:5]), 346, base)
    r.stand(on_ice(P["fish_counter"]), 342, 262, depth=24)
    r.stand(on_top(P["table_round_red"], (P["cake"], 5, 15)), 240, 170)
    r.hang(P["sale"], 132, 12)
    r.hang(P["sale"], 284, 12)
    r.stand(P["trolley_front"], 34, 262, depth=16)
    r.stand(P["trolley_front_red"], 56, 262, depth=16)
    r.stand(P["trolley"], 146, 198, depth=14)
    r.lay(carpet(76, 46, (74, 132, 92, 255)), 208, 224)
    r.person("Free Sample Man", 264, 156)
    r.person("Wonky Trolley Lady", 126, 184)
    return r


def flats():
    r = _shop("Port_Silver_Flats", "QUAYSIDE FLATS", 26, 16, (0, 4), (12, 4), "mat_brown")
    # the lift nobody has ever seen work
    r.put(P["lift"], 208 - 19, 48 - 25)
    r.stand(P["works"], 208, 76, depth=14)
    # upstairs
    r.put(P["stairs"].crop((0, 14, 32, 59)), 40, 3 + 3)
    r.stand(P["post_red"], 106, 70, depth=16)
    r.stand(P["post_cream"], 142, 70, depth=16)
    r.stand(P["parcels"], 130, 96, depth=10)
    r.hang(sign("RESIDENTS"), 116, 8)
    r.hang(P["noticeboard"], 116, 26)
    # the launderette: number four does a little jump at the end
    for i in range(6):
        x = 262 + i * 24
        r.stand(P["washer"], x, 74 - (1 if i == 3 else 0), depth=18)
        r.hang(led_number(i + 1), x, 30)
    r.lay(carpet(148, 60, (96, 132, 168, 255)), 322, 122)
    r.stand(beside(P["bench_plain"], P["bench_plain"], gap=3), 310, 150)
    r.stand(P["basket_full"], 268, 106, depth=10)
    r.stand(P["basket"], 382, 106, depth=10)
    r.stand(P["basket_full"], 382, 150, depth=10)
    r.stand(on_top(P["table_small_pale"], (P["basket_purple"], 4, 12)), 382, 206)
    r.lay(carpet(76, 46, TEAL), 208, 214)
    r.stand(P["sofa_grey"], 70, 168)
    r.stand(P["table_low"], 70, 200)
    r.stand(P["plant_big"], 32, 232)
    r.stand(P["plant_big"], 386, 246)
    r.stand(P["bin"], 30, 116, depth=12)
    r.person("Waiting For The Lift", 208, 100)
    r.person("Third Floor Neighbour", 330, 196)
    r.person("Washing Machine Fan", 334, 98)
    r.person("Launderette Yvonne", 290, 112)
    return r


def town_hall():
    r = _shop("Port_Silver_Town_Hall", "NEO LEAGUE", 26, 16, (22, 13), (8, 36))
    for who, x in (("Registrar", 140), ("Points_Shop", 276)):
        r.stand(on_top(reception(96), (P["monitor"], 8, 23), (P["flowers_white"], 2, 13), (P["phone_blue"], 60, 25)), x, 112, depth=26)
        r.marker(who, x, 112 - KEEPER)
    r.hang(P["portrait_1"], 40, 10)
    r.hang(P["portrait_2"], 66, 10)
    r.hang(P["portrait_3"], 92, 10)
    r.hang(P["portrait_1"], 326, 10)
    r.hang(P["portrait_3"], 352, 10)
    r.hang(led_number(9), 140, 26)
    r.hang(P["map_wall"], 276, 14)
    r.stand(P["bookcase"], 382 - 6, 76, depth=20)
    r.stand(P["cabinet"], 34, 78, depth=20)
    r.lay(carpet(200, 60, CRIMSON), 208, 156)
    for x in (72, 344):
        for y in (176, 216):
            r.stand(beside(*[P["seat_green_down"]] * 4, gap=2), x, y)
    r.lay(carpet(60, 46, CRIMSON), 208, 224)
    r.stand(P["ropes"], 208, 132, depth=10)
    r.stand(on_top(P["table_small_red"], (P["doughnuts_low"].crop((0, 0, 20, 17)), 1, 10)), 30, 128)
    r.stand(P["water_cooler"], 386, 130, depth=16)
    r.stand(P["plant_big"], 32, 244)
    r.stand(P["plant_big"], 386, 246)
    r.person("Ticket Four Hundred And Twelve", 122, 184)
    r.person("Councillor Winterbourne", 150, 222)
    r.person("IT Support Graham", 342, 116)
    return r


def tournament_reception():
    r = _shop("Neo_Tournament_Reception", "NEO TOURNAMENT", 24, 15, (22, 0), (8, 32))
    r.stand(on_top(reception(104, 9.2), (P["monitor"], 8, 25), (P["phone_red"], 78, 27)), 110, 114, depth=26)
    r.marker("Desk", 110, 114 - KEEPER)
    r.wall_door(P["door_glass"], "Neo_Tournament_Hall", 290)
    r.hang(sign("ARENA"), 290, 6)
    r.lay(carpet(44, 66, NAVY), 290, 88)
    r.stand(flip(P["ropes"]), 246, 84, depth=10)
    r.stand(P["ropes"], 334, 84, depth=10)
    r.hang(banner(20, 38, (150, 42, 58), ball(11)), 64, 7)
    r.hang(banner(20, 38, (52, 78, 128), ball(11)), 32, 7)
    r.hang(banner(20, 38, (52, 78, 128), ball(11)), 96, 7)
    r.hang(banner(20, 38, (150, 42, 58), ball(11)), 330, 7)
    cups = [P["trophy_gold"], P["trophy_silver"], P["trophy_bronze"]]
    r.stand(shelves(62, cups, turned(cups, 1)), 335, 166)
    r.stand(shelves(62, turned(cups, 2), DECKS), 335, 220)
    r.stand(P["sofa_blue"], 54, 160)
    r.stand(P["table_low"], 54, 190)
    r.stand(P["plant_big"], 32, 232)
    r.lay(carpet(116, 70, CRIMSON), 192, 180)
    r.put(ball(36, top=(196, 70, 84, 255)), 174, 162)
    r.stand(P["plant"], 272, 230)
    return r


LEADERS = {"Jasmine": (128, 128, (134, 146, 168)), "Clair": (320, 128, (74, 74, 150)), "Pryce": (512, 128, (110, 176, 208)),
           "Morty": (128, 246, (126, 92, 164)), "Chuck": (512, 246, (196, 110, 70)),
           "Falkner": (128, 364, (96, 146, 206)), "Bugsy": (320, 364, (112, 156, 72)), "Whitney": (512, 364, (214, 128, 160))}


def tournament_hall():
    r = Room("Neo_Tournament_Hall", 40, 29, wall=(22, 0), floor=(0, 24))
    r.way_out("Neo_Tournament_Reception", mat=P["mat_red"])
    r.hang(sign("NEO LEAGUE  PORT SILVER", board=(150, 42, 58, 255)), 320, 6)
    for i, x in enumerate((52, 124, 196, 444, 516, 588)):
        r.hang(banner(22, 38, (52, 78, 128) if i % 2 else (150, 42, 58), ball(12)), x, 7)
    # the middle of the floor
    r.lay(carpet(40, 330, CRIMSON), 320, 282)
    r.lay(carpet(148, 96, CRIMSON), 320, 246)
    r.put(ball(72, top=(196, 70, 84, 255)), 284, 210)
    r.marker("Announcer", 320, 238)
    r.stand(P["microphone"], 336, 262, depth=10, width=8)
    r.stand(P["cup"], 268, 214, depth=10)
    r.stand(P["cup"], 372, 214, depth=10)
    for name, (x, y, cloth) in LEADERS.items():
        r.lay(carpet(118, 92, cloth + (255,), band=(244, 232, 196, 255)), x, y + 14)
        r.stand(match_table(cloth, 60, 30), x, y + 40, depth=24)
        r.put(P["stool"], x - 6, y - 4)
        r.lay(sign(name.upper(), board=shade(cloth + (255,), 0.62)), x, y + 66)
        r.marker(name, x, y)
    # the crowd: rows down both sides and along the back
    for i in range(10):
        y = 82 + i * 34
        r.put(P["seat_red_right"], 26, y - 8)
        r.put(P["seat_red_left"], 640 - 26 - 11, y - 8)
        r.marker("Left_%d" % (i + 1), 32, y, "Seats")
        r.marker("Right_%d" % (i + 1), 608, y, "Seats")
        x = 86 + i * 52
        r.put(P["seat_blue_down"], x - 7, 55)
        r.marker("Top_%d" % (i + 1), x, 62, "Seats")
    r.stand(P["plant_big"], 32, 450)
    r.stand(P["plant_big"], 608, 450)
    for x in (128, 320, 512):
        for y in (120, 250, 370):
            r.light(x, y)
    return r


def train():
    r = Room("Train_Interior", 26, 10, wall=(11, 15), floor=(8, 30))
    for i, x in enumerate((44, 104, 164)):
        r.hang(sea_window(44, 30), x, 9)
    r.hang(sea_window(44, 30), 372, 9)
    # the luggage rack: one black bag that belongs to somebody else, and a gap beside it for the player's
    ours = suitcase((40, 40, 56))
    bags = [suitcase((150, 90, 60)), suitcase((74, 112, 160)), hatbox((206, 110, 150)), suitcase((86, 132, 92)), ours,
            Image.new("RGBA", ours.size, (0, 0, 0, 1)), suitcase((178, 78, 66))]
    rack = wall_shelf(118, bags)
    r.hang(rack, 268, 24)
    ours.save(os.path.join(PROJECT, "Image_Assets", "Map_Objects", "Black_Bag.png"))
    r.marker("Player_Bag", 268 + 26, 24 + rack.height - 4 - ours.height / 2)
    r.marker("Luggage_Rack", 268, 40)
    r.marker("Thief_Enter", 28, 76)
    r.marker("Thief_Exit", 388, 76)
    # seats four and four about a table
    for x in (76, 208, 340):
        r.stand(on_top(P["table_pale"], *([(P["plate"], 5, 14), (P["pie"], 21, 28)] if x == 208 else [(P["coffee"], 12, 20)] if x == 76 else [(P["fruit"], 12, 22)])), x, 146, tall=False)
        for side, chair in ((-28, "seat_blue_right"), (28, "seat_blue_left")):
            for y in (112, 136):
                r.put(P[chair], x + side - 5, y - 10)
    r.marker("Seat_Player", 180, 112)
    r.marker("Seat_Ellie", 236, 112)
    r.marker("Seat_Olly", 236, 136)
    r.marker("Seat_Alexander", 180, 136)
    r.spawn = (180, 112)
    r.stand(P["bin"], 28, 148, depth=12)
    r.stand(P["extinguisher"], 392, 150, depth=8)
    for x in (76, 208, 340):
        r.light(x, 70)
    return r


def _hut(name, title, floor=(4, 12), wall=(0, 13)):
    r = Room(name, 14, 11, wall=wall, floor=floor)
    r.way_out("Southern_Island", mat=P["mat_green"])
    r.hang(sign(title, board=(134, 84, 52, 255)), 112, 8)
    r.light(112, 60)
    r.light(112, 130, 1.2)
    return r


def bait_hut():
    r = _hut("Southern_Island_Bait_Hut", "HOOK & LINE")
    r.stand(counter(88, "wood", (P["bait_blue"], 4, 13), (P["bait_yellow"], 21, 13), (P["bait_red"], 38, 13), (P["monitor"], 62, 10)), 112, 106)
    r.marker("Bait_Seller", 112, 106 - KEEPER)
    r.stand(P["rods_wide"], 36, 80, depth=18)
    r.stand(P["rods"], 190, 80, depth=18)
    r.hang(P["fish_picture"], 36, 14)
    r.hang(P["shark_sign"], 188, 14)
    r.stand(P["cool_blue"], 34, 132)
    r.stand(P["cool_yellow"], 34, 158)
    r.stand(P["cool_green"], 190, 158)
    r.put(P["net"], 172, 108)
    r.put(P["net_red"], 188, 108)
    r.lay(P["rug_blue"], 112, 134)
    return r


def card_hut():
    r = _hut("Southern_Island_Card_Hut", "ISLAND CARDS")
    r.stand(counter(88, "weave", (row_of(PACKS, 44), 4, 12), (P["monitor"], 62, 10)), 112, 106)
    r.marker("Card_Seller", 112, 106 - KEEPER)
    r.hang(wall_shelf(52, PACKS), 38, 16)
    r.hang(wall_shelf(52, turned(DECKS, 2)), 38, 32)
    r.hang(wall_shelf(52, turned(PACKS, 3)), 188, 16)
    r.hang(wall_shelf(52, turned(DECKS, 4)), 188, 32)
    r.stand(shelves(42, turned(PACKS, 2), DECKS), 40, 156)
    r.stand(P["palm"], 196, 158)
    r.lay(P["rug_olive"], 112, 134)
    return r


def gift_hut():
    r = _hut("Southern_Island_Gift_Hut", "SALT & SHELL")
    r.stand(counter(88, "weave", (P["vase_small_red"], 6, 14), (P["vase_small_blue"], 20, 14), (P["flowers_pink"], 36, 13), (P["monitor"], 62, 10)), 112, 106)
    r.marker("Gift_Seller", 112, 106 - KEEPER)
    r.stand(P["surf_red"], 38, 78, depth=14)
    r.stand(P["surf_blue"], 190, 78, depth=14)
    r.hang(P["beach_picture"], 38, 14)
    r.hang(P["fish_picture_2"], 188, 14)
    r.stand(P["surf_green"], 38, 156, depth=14)
    r.stand(P["deck_chair"], 190, 156, depth=16)
    r.stand(P["vase_blue"], 34, 122, depth=12)
    r.stand(P["vase_gold"], 194, 122, depth=12)
    r.lay(P["rug_red"], 112, 134)
    return r


def lodge():
    r = _hut("Southern_Island_Lodge", "THE PALMS")
    r.stand(P["bed_green"], 184, 92, width=24)
    r.marker("Bed", 184, 74)
    r.stand(on_top(P["nightstand"], (P["table_lamp_red"], 2, 10)), 156, 70, depth=16)
    r.marker("Pokemon_Bed", 186, 132)
    r.lay(P["rug_round_sand"], 186, 136)
    r.stand(P["dresser"], 36, 76, depth=18)
    r.stand(on_top(P["table_round_yellow"], (P["fruit"], 5, 14)), 48, 134)
    r.put(P["stool"], 26, 118)
    r.put(P["stool"], 64, 118)
    r.hang(P["beach_picture"], 40, 14)
    r.hang(sea_window(36, 26), 184, 11)
    r.lay(P["rug_blue"], 112, 112)
    r.stand(P["palm"], 30, 166)
    r.stand(P["surf_blue"], 76, 74, depth=14)
    return r


ROOMS = {"Port_Silver_Station": station, "Port_Silver_Restaurant": restaurant, "Port_Silver_Card_Mart": card_mart,
         "Port_Silver_Gift_Shop": gift_shop, "Port_Silver_Food_Hall": food_hall, "Port_Silver_Flats": flats,
         "Port_Silver_Town_Hall": town_hall, "Neo_Tournament_Reception": tournament_reception,
         "Neo_Tournament_Hall": tournament_hall, "Train_Interior": train, "Southern_Island_Bait_Hut": bait_hut,
         "Southern_Island_Card_Hut": card_hut, "Southern_Island_Gift_Hut": gift_hut, "Southern_Island_Lodge": lodge}
