"""The phone's pictures of Holon's crystal island and crystal cave: Image_Assets/Map_Maps/Holon_Crystal_Island.png and
Holon_Crystal_Cave.png, 0.48 of a picture pixel for each world pixel.

    python Scripts/Utilities/Room_Builder/phone_crystal.py
"""
import numpy as np

import area_crystal as real
from phone_maps import BLUE, CYAN, DRAWN, FOLDER, GOLD, GREEN, NAVY, ORANGE, PURPLE, RED, SLATE, Image, Sheet, grown, shade
import phone_camp  # noqa: F401  its tent and fire icons

SCALE = 0.24                    # of the sheet; it is saved at twice its size
ROSE, ROSE_DOT = (248, 214, 208), (232, 176, 180)
VIOLET, VIOLET_FACE = (190, 164, 232), (112, 80, 168)
STONE, FLOOR, PATH, WATER = (56, 46, 88), (120, 112, 152), (214, 206, 232), (112, 200, 232)
HALL_COLOURS = {"green": (96, 176, 128), "blue": (104, 144, 224), "violet": (164, 112, 216), "rose": (216, 104, 152), "amber": (224, 168, 88)}
GEM_COLOURS = {"green": (112, 232, 120), "blue": (136, 192, 255), "violet": (206, 160, 255), "rose": (255, 144, 184), "amber": (255, 208, 88), "white": (236, 236, 255)}
DRAWN["gem"] = (PURPLE, """
.....#.....
....###....
....###....
.#..###....
###.###..#.
###.###.###
###.###.###
###.###.###
.##.###.##.
..#######..
...#####...""")
DRAWN["cave"] = (VIOLET_FACE, """
....###....
..#######..
.####.####.
.###...###.
###.....###
###.....###
##.......##
##.......##
##.......##
##.......##
##.......##""")
DRAWN["chair"] = (PURPLE, """
..#######..
..#######..
..#######..
..#######..
##.#####.##
##.......##
###########
###########
###########
.#.......#.
.#.......#.""")
DRAWN["bowl"] = (ORANGE, """
...#...#...
....#...#..
...#...#...
...........
###########
###########
.#########.
.#########.
..#######..
...#####...
..#######..""")


def sheet(name, wide, high):
    s = Sheet(name, round(wide * SCALE), round(high * SCALE), SCALE)

    def shape(mask, least=110):
        return Image.fromarray(mask.astype("uint8") * 255).resize((s.w, s.h), Image.BOX).point(lambda v: 255 * (v > least))
    return s, shape


def gem(s, x, y, colour, tall=7):
    """One crystal, or a small one beside a tall one."""
    x, y = s.at(x, y)
    for dx, h in ((0, tall), (4, tall - 3)):
        s.d.rectangle((x + dx - 2, y - h, x + dx + 2, y + 1), fill=NAVY)
        s.d.rectangle((x + dx - 1, y - h, x + dx + 1, y), fill=colour)
        s.d.line((x + dx - 1, y - h + 1, x + dx - 1, y - 1), fill=shade(colour, 0.6))


def island():
    t = real.island()
    s, shape = sheet("Holon_Crystal_Island", real.W, real.H)
    p = t.phone
    s.shore(shape(p["land"]), rim=(136, 80, 120))
    s.sand(shape(p["land"]), (ROSE, ROSE_DOT))
    s.grass(shape(p["grass"]))
    s.im.paste(NAVY, (0, 0), grown(shape(p["top"] | p["face"]), 1))
    s.im.paste(VIOLET_FACE, (0, 0), shape(p["face"]))
    s.im.paste(VIOLET, (0, 0), shape(p["top"]))
    s.track(shape(p["way"]))
    for box in real.BRIDGES + [real.MOUTH_BRIDGE] + real.BOARDWALK + real.JETTY:
        s.wood(*box)
    s.wood(real.MID - 34, 500, real.MID + 34, 600)
    for x, y, colour in ((760, 110, "violet"), (1010, 122, "blue"), (1216, 96, "violet"), (640, 84, "blue"), (490, 150, "blue"), (1416, 150, "violet"), (1690, 330, "blue"), (420, 1360, "blue"), (500, 1360, "violet")):
        gem(s, x, y, GEM_COLOURS[colour])
    for x, y in ((560, 460), (1330, 460), (240, 1100), (1230, 690), (640, 1330), (1660, 640), (1120, 1380)):
        s.palm(x, y)
    s.icon("cave", real.MID, 292, "Holon_Crystal_Cave")
    s.icon("cards", real.MID, 900)
    s.icon("basket", *real.STALL, paint=PURPLE)
    s.icon("leaf", 240, 850)
    s.icon("gem", real.STONE_CIRCLE[0], real.STONE_CIRCLE[1], paint=SLATE)
    s.icon("bowl", real.WARM_POOL[0], real.WARM_POOL[1], paint=CYAN)
    s.icon("fire", real.CAMP[0], real.CAMP[1])
    s.icon("sail", 560, 1610)
    return s


def cave():
    t = real.cave()
    s, shape = sheet("Holon_Crystal_Cave", real.CW, real.CH)
    p = t.phone
    s.im.paste(STONE, (0, 0, s.w, s.h))
    floor = shape(p["inside"])
    s.im.paste(NAVY, (0, 0), grown(floor, 2))
    ys, xs = np.indices((s.h, s.w)) / SCALE
    base = np.zeros((s.h, s.w, 3)) + FLOOR
    for name, colour in HALL_COLOURS.items():
        x, y, a, b = real.HALLS[name]
        near = np.clip(1.5 - np.hypot((xs - x) / a, (ys - y) / b), 0, 1)[:, :, None]
        near = np.round(near * 4) / 4
        base = base * (1 - near) + np.array(colour) * near
    s.im.paste(Image.fromarray(base.astype("uint8")), (0, 0), floor)
    s.im.paste((40, 34, 66), (0, 0), shape(p["face"] & p["inside"]))
    s.im.paste(PATH, (0, 0), shape(p["way"]))
    s.im.paste((32, 64, 120), (0, 0), grown(shape(p["lakes"]), 1))
    s.im.paste(WATER, (0, 0), shape(p["lakes"]))
    x, y, a, b = real.HOLE
    s.d.ellipse(s.at(x - a, y - b, x + a, y + b), fill=(152, 208, 104), outline=(40, 88, 40))
    for x0, y0, x1, y1 in real.GLASS:
        s.d.rectangle(s.at(x0, y0, x1, y1), fill=(216, 240, 255), outline=BLUE)
    for name in HALL_COLOURS:
        x, y, a, b = real.HALLS[name]
        for dx in (-0.62, 0.5):
            gem(s, x + dx * a, y - b * 0.42, GEM_COLOURS[name], 9)
    for x, y, colour in ((150, 130, "blue"), (330, 90, "blue"), (1500, 110, "rose"), (1700, 260, "rose"), (90, 960, "green"), (1730, 1000, "amber"), (400, 1500, "green"), (1420, 1500, "amber"), (640, 1240, "white"), (1130, 1240, "white")):
        gem(s, x, y, GEM_COLOURS[colour], 6)
    s.palm(real.CMID, 850)
    s.icon("chair", real.CMID, 230)
    s.icon("rod", 360, 650, paint=BLUE)
    s.icon("note", 1456, 640, paint=RED)
    s.icon("leaf", 380, 1250, paint=GREEN)
    s.icon("tent", 1476, 1240, paint=GOLD)
    s.icon("cave", real.CMID, 1550, "Holon_Crystal_Island")
    return s


if __name__ == "__main__":
    for make in (island, cave):
        make().save(FOLDER)
