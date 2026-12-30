"""The space area on the phone, drawn from its real map: Image_Assets/Map_Maps/EX_Space.png.

    python phone_space.py       (in this folder)
"""
import room_props
room_props.load()

import area_space as real
import phone_maps
from phone_maps import BLUE, NAVY, RED, SLATE, TEAL, WHITE, Image, Sheet, grown

SCALE = 0.22     # of the drawing; the picture is twice that
SEA = ((44, 48, 124), (92, 100, 188))
SHORE, DUST, HIGH, LOW = (206, 208, 236), (188, 184, 206), (150, 146, 172), (164, 160, 186)
phone_maps.DRAWN.update({
    "rocket": (RED, """
.....#.....
....###....
....###....
...#####...
...##.##...
...##.##...
...#####...
.#.#####.#.
###########
##..###..##"""),
    "dish": (BLUE, """
.##......#.
.###....#..
.####..#...
.#####.....
..#####....
...#####...
....####...
....#..##..
...###.....
..#####...."""),
    "eye": (SLATE, """
...#####...
..#######..
.####.####.
####..#####
####.######
###########
###########
.#########.
.###...###.
.###...###."""),
})


def space():
    town = real.space()
    s = Sheet("EX_Space", round(real.W * SCALE), round(real.H * SCALE), SCALE)

    def shape(name):
        return Image.fromarray(town.phone[name].astype("uint8") * 255).resize((s.w, s.h), Image.BOX).point(lambda v: 255 * (v > 110))
    s.im.paste(SEA[0], (0, 0, s.w, s.h))
    for y in range(1, s.h, 4):
        for x in range(4 if y % 8 == 1 else 0, s.w, 8):
            s.d.line((x, y, x + 2, y), fill=SEA[1])
    top = s.at(0, real.HORIZON)[1]
    land = shape("land")
    s.im.paste(SHORE, (0, 0), grown(land, 4))
    s.im.paste(NAVY, (0, 0), grown(land, 2))
    s.im.paste(DUST, (0, 0), land)
    s.d.rectangle((0, 0, s.w, top - 1), fill=(28, 26, 72))
    for _ in range(90):
        s.d.point((s.rng.randrange(s.w), s.rng.randrange(top - 4)), fill=WHITE)
    s.d.line((0, top, s.w, top), fill=(150, 108, 184))
    for name, colour in (("low", LOW), ("sand", (244, 196, 142)), ("green", (150, 200, 130))):
        s.im.paste(colour, (0, 0), shape(name))
    for name, colour, rim in (("cliff", HIGH, 1), ("hill", HIGH, 1), ("garden", (88, 184, 172), 2), ("pool", SEA[0], 1), ("pad", (150, 156, 186), 1)):
        s.im.paste(NAVY, (0, 0), grown(shape(name), rim))
        s.im.paste(colour, (0, 0), shape(name))
    path = shape("path")
    s.im.paste(SLATE, (0, 0), grown(path, 1))
    s.im.paste((244, 242, 250), (0, 0), path)
    for x in real.DOMES + (real.HOUSE, real.AIRLOCK):
        dome(s, x, real.HOMES)
    x, y = real.METEORITE
    for dx, dy, wide in ((0, -36, 13), (-132, -50, 9), (132, -50, 9)):
        u, v = s.at(x + dx, y + dy)
        s.d.ellipse((u - wide, v - wide * 2 // 3, u + wide, v + wide * 2 // 3), fill=HIGH, outline=NAVY)
        s.d.ellipse((u - wide + 4, v - wide * 2 // 3 + 3, u + wide - 4, v + wide * 2 // 3 - 3), fill=(112, 110, 134))
    s.icon("rocket", real.ROCKET[0], real.ROCKET[1] - 60)
    s.icon("dish", real.DISHES[1][0], real.DISHES[1][1] - 30)
    s.icon("eye", real.OBSERVATORY[0], real.OBSERVATORY[1] - 40)
    s.icon("tower", real.CENTRE[0], real.CENTRE[1] - 50, "EX_Space_Centre")
    s.icon("leaf", real.BIG_CRYSTAL[0], real.BIG_CRYSTAL[1] - 26, paint=TEAL)
    s.icon("stall", real.STALL[0], real.STALL[1] - 40)
    return s


def dome(s, x, base):
    x, base = s.at(x, base)
    s.d.pieslice((x - 7, base - 12, x + 7, base + 4), 180, 360, fill=(248, 240, 232), outline=NAVY)
    s.d.rectangle((x - 7, base - 4, x + 7, base), fill=(248, 240, 232), outline=NAVY)
    s.d.line((x - 6, base - 4, x + 6, base - 4), fill=RED)
    s.d.rectangle((x - 1, base - 3, x + 1, base), fill=BLUE)


if __name__ == "__main__":
    drawing = space()
    drawing.save(phone_maps.FOLDER)
    print(drawing.w * 2, drawing.h * 2, drawing.pins)
