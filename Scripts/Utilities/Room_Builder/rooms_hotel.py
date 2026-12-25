"""The Silver Quay: lobby, corridor and the three rooms on the third floor."""
import interior_art
from room_kit import Room, carpet, on_top, sea_window, sign
from room_parts import reception, soap_trolley, suitcase
from room_props import P

CRIMSON = (150, 42, 58, 255)
NAVY = (52, 78, 128, 255)
SAGE = (84, 132, 124, 255)
CREAM = (232, 220, 178, 255)
WALL = (22, 12)


def lobby():
    r = Room("Port_Silver_Hotel", 30, 20, wall=WALL, floor=(4, 6))
    interior_art.quay_lobby(r)
    r.way_out("Port_Silver", mat=P["mat_red"])
    r.lay(carpet(176, 92, CRIMSON), 240, 196)
    # the front desk
    r.hang(sign("THE SILVER QUAY"), 240, 8)
    r.hang(P["keys"], 240, 26)
    r.stand(on_top(reception(104), (P["monitor"], 8, 23), (P["phone_red"], 78, 25), (P["flowers_red"], 2, 13)), 240, 122, depth=26)
    r.marker("Reception_Desk", 214, 136)
    r.stand(P["lectern"], 316, 122, depth=18)
    r.marker("Guest_Book", 316, 108)
    r.stand(P["plant"], 176, 120)
    r.hang(P["picture_ship"], 322, 10)
    r.hang(P["clock"], 172, 12)
    # the lift
    r.wall_door(P["lift"], "Port_Silver_Hotel_Corridor", 372)
    r.hang(sign("LIFT"), 372, 7)
    r.marker("Lift", 372, 66)
    r.marker("Guest_4", 402, 96)
    r.stand(soap_trolley(), 330, 78, depth=16)
    # the lounge
    r.hang(sea_window(54, 30, panes=3), 54, 10)
    r.hang(sea_window(54, 30, panes=3), 122, 10)
    r.lay(P["rug_blue"], 88, 128)
    r.stand(P["sofa_blue"], 88, 100)
    r.stand(P["sofa_blue_left"], 40, 150)
    r.stand(P["sofa_blue_right"], 136, 150)
    r.stand(P["table_glass"], 88, 140)
    r.stand(P["lamp_cream"], 27, 96, width=8, depth=12)
    r.marker("Guest_1", 80, 88)
    # the piano, and somebody hiding behind a pot plant
    r.stand(P["piano"], 44, 214)
    r.put(P["piano_stool"], 34, 218)
    r.stand(P["palm"], 34, 300)
    r.stand(P["plant_big"], 136, 284)
    r.marker("Mr_Smiht", 112, 262)
    # breakfast
    r.stand(on_top(P["table_cloth_white"], (P["breakfast"], 3, 16), (P["fruit_plate"], 15, 18), (P["plate"], 9, 30)), 396, 238, tall=False)
    for x, chair in ((373, "chair_right"), (419, "chair_left")):
        for y in (212, 236):
            r.put(P[chair], x - 6, y - 22)
    r.marker("Breakfast_Player", 373, 200)
    r.marker("Breakfast_Ellie", 419, 200)
    r.marker("Breakfast_Olly", 373, 224)
    r.marker("Breakfast_Alexander", 419, 224)
    r.stand(on_top(P["sideboard"], (P["doughnuts"], 0, 8)), 444, 176)
    r.stand(on_top(P["sideboard_small"], (P["coffee"], 5, 10)), 413, 176)
    r.stand(on_top(P["table_round_yellow"], (P["pie"], 6, 14)), 436, 132)
    r.put(P["chair_right"], 407, 107)
    r.marker("Guest_2", 422, 116)
    r.stand(on_top(P["table_round_yellow"], (P["plate"], 6, 13)), 336, 292)
    r.marker("Guest_3", 310, 280)
    r.put(P["chair_right"], 310, 265)
    r.put(P["chair_left"], 351, 265)
    r.stand(on_top(P["table_cloth_red"], (P["bread_basket"], 4, 18)), 416, 299)
    r.put(P["chair_right"], 388, 267)
    r.put(P["chair_left"], 433, 267)
    r.put(P["chair_left"], 447, 107)
    r.marker("Mum", 206, 168)
    r.marker("Dad", 274, 168)
    r.person("Rounders Player Desmond", 84, 238)
    r.person("Skier Anders", 176, 262)
    for x, y in ((88, 70), (240, 100), (396, 210), (240, 250)):
        r.light(x, y)
    return r


def corridor():
    r = Room("Port_Silver_Hotel_Corridor", 26, 8, wall=WALL, floor=(4, 6))
    interior_art.landing(r)
    interior_art.runner(r)
    r.wall_door(P["lift"], "Port_Silver_Hotel", 48)
    r.hang(sign("LIFT"), 48, 7)
    r.marker("Lift", 48, 66)
    for room, x, number in (("Port_Silver_Hotel_Room", 128, "301"), ("Port_Silver_Hotel_Room_Olly_Ellie", 216, "302"),
                            ("Port_Silver_Hotel_Room_Alexander", 304, "303")):
        r.wall_door(P["door_brown"], room, x)
        r.hang(sign(number, pad=3), x, 7)
        r.lay(P["mat_olive"], x, 57)
    r.hang(P["picture_beach"], 88, 12)
    r.hang(P["picture_wave"], 172, 12)
    r.hang(P["picture_ship"], 260, 12)
    r.hang(sea_window(40, 28), 354, 11)
    # The story replaces this window and enables the passage at bedtime.
    r.door("Port_Silver_Mirror_Room",354,45,"below")
    r.arrivals.add("Port_Silver_Mirror_Room")
    r.stand(P["vending_drink"], 394, 72, depth=22)
    r.stand(P["plant_silver_big"], 84, 66, depth=14)
    r.stand(on_top(P["sideboard_small"], (P["table_lamp_red"], 7, 8)), 172, 64, depth=20)
    r.stand(on_top(P["sideboard_small"], (P["flowers_yellow"], 6, 9)), 260, 64, depth=20)
    r.stand(P["bin"], 392, 120, depth=12)
    r.spawn = (48, 82)
    for x in (88, 216, 344):
        r.light(x, 58)
    return r


# What is on comes from TV_Guide.gd.
TELLY = ("TV", "There's nothing on.")


def _bedroom(name, floor=(0, 28), wall=(22, 4)):
    r = Room(name, 14, 11, wall=wall, floor=floor)
    if name == "Port_Silver_Hotel_Room_Alexander":
        interior_art.study(r)
    if name == "Port_Silver_Hotel_Room_Olly_Ellie":
        interior_art.twins(r)
    if name == "Port_Silver_Hotel_Room":
        interior_art.travel(r)
    r.way_out("Port_Silver_Hotel_Corridor", mat=P["mat_blue"])
    r.hang(sea_window(44, 28), 112, 10)
    r.light(112, 60)
    r.light(60, 120, 1.2)
    return r


def room_301():
    r = _bedroom("Port_Silver_Hotel_Room")
    r.lay(P["rug_persian"], 108, 108)
    r.stand(P["bed_blue"], 176, 90, width=24)
    r.marker("Bed", 176, 72)
    r.stand(on_top(P["nightstand"], (P["table_lamp_blue"], 2, 10)), 148, 70, depth=16)
    r.stand(P["wardrobe"], 34, 74, depth=18)
    r.stand(on_top(P["sideboard"], (P["fruit"], 9, 11)), 72, 66, depth=16)
    r.stand(P["tv"], 34, 124, depth=20)
    r.signs.append(TELLY + (34, 134, 36, 24))
    r.stand(P["plant_small"], 28, 164)
    r.stand(on_top(P["table_small_yellow"], (P["phone_blue"], 3, 14)), 190, 152)
    r.put(P["chair_right"], 162, 126)

    r.hang(P["picture_beach"], 50, 12)
    r.hang(P["picture_sea"], 176, 14)
    return r


def room_302():
    r = _bedroom("Port_Silver_Hotel_Room_Olly_Ellie", wall=(22, 9))
    r.lay(P["rug_beige"], 112, 104)
    r.stand(P["bed_green"], 40, 92)
    r.stand(P["bed_yellow"], 184, 92)
    r.stand(on_top(P["nightstand"], (P["table_lamp_cream"], 2, 10)), 68, 70, depth=16)
    r.stand(on_top(P["nightstand"], (P["teddy"], 1, 10)), 156, 70, depth=16)
    r.stand(P["tv"], 112, 72, depth=20)
    r.signs.append(TELLY + (112, 82, 36, 24))
    r.hang(P["fish_picture"], 40, 14)

    r.stand(P["rods"], 30, 146, depth=18)
    r.stand(P["cool_blue"], 60, 150)
    r.stand(P["vanity"], 192, 146, depth=18)
    r.put(suitcase((206, 116, 150)), 152, 78)
    r.put(suitcase((74, 140, 96)), 60, 78)
    r.put(P["bait_yellow"], 28, 98)
    r.marker("Olly", 90, 100)
    r.marker("Ellie", 134, 100)
    r.marker("Visitor", 112, 126)
    return r


def room_303():
    r = _bedroom("Port_Silver_Hotel_Room_Alexander", wall=(11, 15))
    r.lay(P["rug_grey"], 112, 104)
    r.stand(P["bed_dark_blue"], 40, 92)
    r.stand(on_top(P["nightstand_pale"], (P["table_lamp_cream"], 2, 10)), 68, 70, depth=16)
    r.stand(P["bookcase"], 176, 72, depth=20)
    r.stand(P["globe"], 144, 66, depth=12)
    r.stand(on_top(P["table_red"], (P["books"], 5, 26)), 184, 136)
    interior_art.laptop(r)
    r.put(P["chair_right"], 150, 110)
    r.put(suitcase((44, 44, 60)), 26, 106)
    r.stand(P["wardrobe"], 34, 158, depth=18)
    r.hang(P["map_wall"], 44, 12)
    r.hang(P["clock_blue"], 146, 14)
    r.stand(P["plant_silver"], 200, 164)
    return r


ROOMS = {"Port_Silver_Hotel": lobby, "Port_Silver_Hotel_Corridor": corridor, "Port_Silver_Hotel_Room": room_301,
         "Port_Silver_Hotel_Room_Olly_Ellie": room_302, "Port_Silver_Hotel_Room_Alexander": room_303}
