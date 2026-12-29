"""The Silver Quay: lobby, corridor and the three rooms on the third floor."""
from room_kit import Image, Room, TimberRoom, on_top, sea_window, sheet, sign, trim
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


ROOMS = {"Port_Silver_Hotel": lobby}
