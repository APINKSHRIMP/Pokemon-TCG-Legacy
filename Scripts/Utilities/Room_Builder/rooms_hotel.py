"""The Silver Quay: lobby, corridor and the three rooms on the third floor."""
import interior_art
from room_kit import Image, Room, TimberRoom, on_top, sea_window, sheet, sign, trim
from room_parts import suitcase
from room_props import P

WALL = (22, 12)


def inn(x0, y0, x1, y1):
    """A piece of Celeste Harbour's hotel sheet, in its own pixels."""
    return trim(sheet("half:Hotel_Bar_Interior").crop((x0, y0, x1, y1)))


def front_desk(w):
    """Celeste's reception desk at any width: both ends run back to the wall."""
    block = sheet("half:Hotel_Bar_Interior").crop((0, 176, 48, 230))
    bar = sheet("half:Hotel_Bar_Interior").crop((24, 240, 56, 262))
    front = block.height - bar.height
    out = Image.new("RGBA", (w, 54))
    for x in range(16, w - 16, 32):
        out.paste(bar.crop((0, 0, min(32, w - 16 - x), bar.height)), (x, front))
    for x, piece in ((0, block.crop((0, 0, 16, 54))), (w - 16, block.crop((32, 0, 48, 54)))):
        out.paste(piece, (x, 0))
    return out


def lobby():
    r = TimberRoom("Port_Silver_Hotel", 24, 17)
    plant = inn(144, 198, 160, 224)
    middle = r.w // 2
    mat = inn(10, 83, 38, 101)
    mat.putdata([(0, 0, 0, 0) if p[:3] == (0, 0, 0) else p for p in mat.getdata()])
    r.way_out("Port_Silver", trim(mat))
    # the front desk backs onto the wall, with the keys behind it
    r.hang(P["keys"].crop((0, 0, 30, P["keys"].height)), middle, 24)
    for x in (120, 264):
        r.hang(inn(160, 178, 192, 202), x, 23)
    r.stand(front_desk(96), middle, 98, depth=30)
    for side in (-1, 1):
        r.solid(middle + side * 40 - 8, 48, 16, 24)
    r.put(inn(50, 262, 64, 280), middle - 47, 60, over=True)
    r.marker("Reception_Desk", middle, 112)
    r.marker("Receptionist", middle, 60)
    book = trim(sheet("half:Starting_Areas_Interiors").crop((416, 32, 425, 41)))
    r.put(book, middle + 40 - book.width // 2, 78, over=True)
    r.marker("Guest_Book", middle + 38, 98)
    # the lift, first thing on the left
    r.wall_door(inn(0, 264, 36, 296), "Port_Silver_Hotel_Corridor", 60)
    r.lay(P["mat_red"], 60, 58)
    r.stand(plant, 30, 60, depth=12)
    r.stand(plant, 90, 60, depth=12)
    r.marker("Lift", 60, 68)
    r.marker("Guest_4", 98, 84)
    # the fire
    r.stand(inn(128, 50, 160, 112), 316, 64, depth=20)
    r.stand(plant, 288, 60, depth=12)
    r.stand(plant, 344, 60, depth=12)
    # breakfast
    table = on_top(inn(224, 146, 256, 180), (inn(50, 264, 64, 280), 9, 18))
    left, right = inn(208, 412, 223, 432), inn(225, 412, 240, 432)
    for y in (142, 224):
        r.stand(table, 316, y, tall=False)
        for base in (y - 14, y + 2):
            r.put(left, 281, base - left.height)
            r.put(right, 337, base - right.height)
        r.solid(281, y - 26, 12, 20)
        r.solid(339, y - 26, 12, 20)
    r.marker("Breakfast_Player", 288, 116)
    r.marker("Breakfast_Ellie", 344, 116)
    r.marker("Breakfast_Olly", 288, 132)
    r.marker("Breakfast_Alexander", 344, 132)
    r.marker("Guest_2", 288, 206)
    r.marker("Guest_3", 344, 206)
    # the lounge fills the corner
    r.lay(P["rug_blue"], 72, 216)
    r.stand(inn(224, 233, 256, 256), 72, 190, depth=23, tall=False)
    r.stand(inn(176, 250, 192, 288), 14, 238)
    r.stand(inn(224, 269, 256, 288), 72, 266)
    r.stand(inn(176, 370, 208, 396), 72, 228, tall=False)
    r.marker("Guest_1", 68, 178)
    # somebody hiding behind a pot plant
    r.stand(plant, middle - 32, r.h - 6, depth=12)
    r.stand(plant, middle + 32, r.h - 6, depth=12)
    r.marker("Mr_Smiht", middle - 32, r.h - 30)
    r.marker("Mum", middle - 40, 118)
    r.marker("Dad", middle + 40, 118)
    r.person("Rounders Player Desmond", 60, 132)
    r.person("Skier Anders", 238, 170)
    for x, y in ((60, 60), (middle, 80), (316, 90), (66, 196), (316, 200)):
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
