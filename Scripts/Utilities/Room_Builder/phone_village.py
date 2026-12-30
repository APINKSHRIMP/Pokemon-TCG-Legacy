"""The phone's pictures of Holon and its lake: Image_Assets/Map_Maps/Holon_Village.png and Holon_Lake.png, 0.48 of a
picture pixel for each world pixel.

    python Scripts/Utilities/Room_Builder/phone_village.py
"""
import numpy as np

import area_village as real
import phone_space  # noqa: F401  (adds the dish and the eye to the icons)
from phone_maps import BLUE, DRAWN, FOLDER, GOLD, GREEN, NAVY, ORANGE, PURPLE, RED, SLATE, Image, Sheet, grown

SCALE = 0.24                    # of the sheet; it is saved at twice its size
PINK, HILL, CLIFF, WHEAT, WHEAT_ROW = (222, 186, 198), (232, 204, 214), (126, 96, 168), (84, 136, 216), (60, 100, 180)
CANAL, STONE, STONE_RIM = (112, 200, 240), (250, 238, 214), (180, 120, 132)
AQUA, AQUA_DARK = (92, 188, 184), (36, 116, 128)
SAGE, SILVER, SPIKES, SPIKE_LIGHT, WOOD = (168, 208, 190), (190, 212, 226), (92, 114, 176), (158, 178, 224), (190, 172, 156)
FIR, FIR_DARK, GRAVEL = (110, 156, 164), (54, 88, 118), (236, 238, 238)
DRAWN["transmitter"] = (GOLD, """
##.......##
#..#####..#
#.#.###.#.#
#...###...#
.#..###..#.
....###....
...#####...
...#####...
..#######..
..###.###..
.####.####.""")
DRAWN["delta"] = (SLATE, """
.....#.....
....###....
....###....
...##.##...
...##.##...
..##.#.##..
..##...##..
.##.....##.
.##.....##.
###########
###########""")
DRAWN["wheat"] = (BLUE, """
.....#.....
...#.#.#...
...##.##...
.#..###..#.
.##..#..##.
..###.###..
....###....
.....#.....
.....#.....
.....#.....
.....#.....""")
DRAWN["apple"] = (PURPLE, """
.....##....
....##.....
.####.####.
###########
#..########
#.#########
###########
###########
.#########.
..#######..
...##.##...""")
DRAWN["flask"] = (GREEN, """
...#####...
....#.#....
....#.#....
....#.#....
...##.##...
...#...#...
..##...##..
..#######..
.#########.
.#########.
..#######..""")
DRAWN["orb"] = (BLUE, """
...........
....###....
..#######..
.##..#####.
.#..######.
.#.#######.
.#########.
..#######..
....###....
#.........#
.#########.""")
DRAWN["hush"] = (PURPLE, """
....###....
...#####...
..#######..
..#.###.#..
..#######..
..###.###..
...##.##...
....#.#....
...##.##...
..###.###..
.####.####.""")


def flat(s, mask, least=110):
    return Image.fromarray(mask.astype("uint8") * 255).resize((s.w, s.h), Image.BOX).point(lambda v: 255 * (v > least))


def trees(s, t, light, dark):
    """The woods as rounds of one colour, every one where there is a tree."""
    inside = np.zeros((t.h, t.w), dtype=bool)
    grass = t.thicket
    inside[grass] = True
    for i, (x, y) in enumerate((x, y) for y in range(10, t.h, 44) for x in range(10 + (y // 44 % 2) * 24, t.w, 48)):
        if inside[y, x]:
            u, v = s.at(x, y)
            s.d.ellipse((u - 6, v - 6, u + 6, v + 6), fill=dark)
            s.d.ellipse((u - 5, v - 5, u + 4, v + 3), fill=light)


def outlined(s, mask, colour, rim, by=1):
    s.im.paste(rim, (0, 0), grown(mask, by))
    s.im.paste(colour, (0, 0), mask)


def village():
    t = real.village()
    p = t.phone
    s = Sheet("Holon_Village", round(real.W * SCALE), round(real.H * SCALE), SCALE)
    s.im.paste(PINK, (0, 0, s.w, s.h))
    s.im.paste(HILL, (0, 0), flat(s, p["high"]))
    s.im.paste(CLIFF, (0, 0), flat(s, p["face"]))
    trees(s, t, AQUA, AQUA_DARK)
    outlined(s, flat(s, p["way"]), STONE, STONE_RIM)
    outlined(s, flat(s, p["water"]), CANAL, NAVY)
    for x0, y0, x1, y1 in t.open[1:]:
        s.d.rectangle(s.at(x0, y0) + s.at(x1, y1), fill=STONE)
    outlined(s, flat(s, p["fields"]), WHEAT, NAVY)
    for x0, y0, x1, y1 in real.FIELDS:
        for y in range(y0 + 42, y1 - 6, 40):
            s.d.line(s.at(x0 + 6, y) + s.at(x1 - 8, y), fill=WHEAT_ROW)
    x, y, a, b = real.CIRCLE
    s.d.ellipse(s.at(x - a, y - b) + s.at(x + a, y + b), fill=STONE, outline=RED, width=2)
    s.icon("transmitter", real.CX, real.CY - 20)
    s.icon("flask", real.LAB_AT[0], real.LAB_AT[1] - 60, "Holon_Lab")
    s.icon("eye", real.OBSERVATORY[0], real.OBSERVATORY[1] - 60)
    s.icon("bed", real.GUEST[0], real.GUEST[1] - 50, "Holon_Guest_House")
    s.icon("cards", real.SHOP[0], real.SHOP[1] - 50, "Holon_Card_Shop")
    s.icon("delta", x, y)
    s.icon("wheat", 216, 747)
    s.icon("apple", 1140, 710)
    s.icon("dish", 1272, 1000, paint=SLATE)
    return s


def lake():
    t = real.lake()
    p = t.phone
    s = Sheet("Holon_Lake", round(real.LW * SCALE), round(real.LH * SCALE), SCALE)
    s.im.paste(SAGE, (0, 0, s.w, s.h))
    trees(s, t, FIR, FIR_DARK)
    outlined(s, flat(s, p["way"]), GRAVEL, FIR)
    outlined(s, flat(s, p["water"]), SILVER, NAVY)
    s.im.paste(SPIKES, (0, 0), flat(s, p["high"]))
    for x, y in t.crystals[::3]:
        u, v = s.at(x, y)
        s.d.polygon(((u - 6, v), (u, v - 20), (u + 6, v)), fill=SPIKES, outline=NAVY)
        s.d.polygon(((u - 4, v - 1), (u - 1, v - 16), (u, v - 1)), fill=SPIKE_LIGHT)
    outlined(s, flat(s, p["decks"]), WOOD, NAVY)
    s.icon("orb", real.ISLE_AT[0], real.ISLE_AT[1] - 10)
    s.icon("sail", real.FERRY_AT[0] + 10, real.FERRY_AT[1] - 40)
    s.icon("oars", 930, 1060)
    s.icon("hush", 476, 560)
    s.icon("fork", 1208, 560)
    s.icon("rod", *real.FISH_UP[:2])
    return s


if __name__ == "__main__":
    for sheet in (village(), lake()):
        sheet.save(FOLDER)
