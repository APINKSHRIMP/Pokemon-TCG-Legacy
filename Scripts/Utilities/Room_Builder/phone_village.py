"""The phone's pictures of Holon and its lake: Image_Assets/Map_Maps/Holon_Village.png and Holon_Lake.png, 0.48 of a
picture pixel for each world pixel.

    python Scripts/Utilities/Room_Builder/phone_village.py
"""
import numpy as np

import area_lake as water
import area_village as real
import phone_space  # noqa: F401  (adds the dish and the eye to the icons)
from phone_maps import BLUE, DRAWN, FOLDER, GOLD, GREEN, NAVY, ORANGE, PURPLE, RED, SLATE, Image, Sheet, grown

SCALE = 0.24                    # of the sheet; it is saved at twice its size
CLIFF, COURT, ROOF = (150, 110, 84), (150, 196, 214), (92, 140, 170)
CANAL, STONE, STONE_RIM = (112, 200, 240), (250, 238, 214), (180, 120, 132)
AQUA, AQUA_DARK = (92, 188, 184), (36, 116, 128)
SAGE, SILVER, SPIKES, SPIKE_LIGHT, WOOD = (184, 206, 148), (174, 204, 214), (150, 116, 206), (206, 182, 240), (206, 154, 100)
FIR, FIR_DARK, PATH = (104, 158, 120), (46, 92, 84), (238, 204, 154)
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
    s.grass(Image.new("L", (s.w, s.h), 255))
    s.im.paste(CLIFF, (0, 0), flat(s, p["face"]))
    s.forest(flat(s, t.forest))
    outlined(s, flat(s, p["way"]), STONE, STONE_RIM)
    outlined(s, flat(s, p["water"]), CANAL, NAVY)
    for x0, y0, x1, y1 in t.open[1:]:
        s.d.rectangle(s.at(x0, y0) + s.at(x1, y1), fill=WOOD, outline=NAVY)
    s.d.rectangle(s.at(*real.COURT[:2]) + s.at(*real.COURT[2:]), fill=COURT, outline=STONE_RIM)
    for row in (real.NORTH_ROW, real.FARM_ROW, real.EAST_ROW, real.SOUTH_ROW):
        for x, *_ in row:
            s.house(x, real.BASES[row][0], ROOF)
    s.icon("transmitter", real.CX, real.CY - 20)
    s.icon("flask", real.LAB_AT[0], real.LAB_AT[1] - 40, "Holon_Lab")
    s.icon("eye", real.OBSERVATORY[0], real.OBSERVATORY[1] - 60)
    s.icon("bed", real.GUEST[0], real.GUEST[1] - 40, "Holon_Guest_House")
    s.icon("cards", real.SHOP[0], real.SHOP[1] - 40, "Holon_Card_Shop")
    s.icon("delta", *real.CIRCLE)
    s.icon("apple", 1140, 710)
    s.icon("dish", 1272, 990, paint=SLATE)
    return s


def lake():
    t = water.lake()
    p = t.phone
    s = Sheet("Holon_Lake", round(water.W * SCALE), round(water.H * SCALE), SCALE)
    s.im.paste(SAGE, (0, 0, s.w, s.h))
    trees(s, t, FIR, FIR_DARK)
    outlined(s, flat(s, p["way"], 90), PATH, FIR_DARK)
    outlined(s, flat(s, p["water"]), SILVER, NAVY)
    for x, y in t.crystals:
        u, v = s.at(x, y)
        s.d.polygon(((u - 5, v), (u, v - 15), (u + 5, v)), fill=SPIKES, outline=NAVY)
        s.d.polygon(((u - 3, v - 1), (u - 1, v - 12), (u, v - 1)), fill=SPIKE_LIGHT)
    outlined(s, flat(s, p["decks"]), WOOD, NAVY)
    s.icon("orb", water.ISLE[0], water.ISLE[1] - 14)
    s.icon("sail", water.FERRY_AT[0] + 20, water.FERRY_AT[1] - 10)
    s.icon("oars", water.BOATHOUSE[0], water.BOATHOUSE[1] - 40)
    s.icon("home", water.HOLIDAY[0], water.HOLIDAY[1] - 40, paint=BLUE)
    s.icon("fork", water.TEA_HOUSE[0], water.TEA_HOUSE[1] - 40)
    s.icon("rod", *water.FISH[:2])
    return s


if __name__ == "__main__":
    for sheet in (village(), lake()):
        sheet.save(FOLDER)
