"""The phone's picture of Holon's forest: Image_Assets/Map_Maps/Holon_Mirage_Forest.png, 0.48 of a picture pixel for each world pixel.

    python Scripts/Utilities/Room_Builder/phone_forest.py
"""
import numpy as np

import area_forest as real
from phone_maps import BLUE, DRAWN, FOLDER, GOLD, GREEN, NAVY, ORANGE, RED, SLATE, Image, Sheet, grown

SCALE = 0.24                    # of the sheet; it is saved at twice its size
WOOD, LAWN = (74, 128, 84), (150, 190, 92)
WATER, MUD, CONCRETE, PINK = (150, 206, 238), (150, 112, 78), (204, 206, 196), (240, 164, 206)
TREE_RIM, TREE = (40, 84, 58), (112, 156, 58)
SIZES = (118, 78)               # half the width and height of the Power Tree's crown
DRAWN["plane"] = (BLUE, """
.....#.....
....###....
....###....
....###....
..#######..
###########
##..###..##
....###....
....###....
...#####...
..##.#.##..""")
DRAWN["stone"] = (SLATE, """
....###....
...#####...
..##.#.##..
..#.###.#..
..##.#.##..
..#######..
.##.###.##.
.#########.
.#########.
###########
###########""")
DRAWN["stump"] = (ORANGE, """
...........
..#######..
.#.......#.
.#..###..#.
.#.......#.
..#######..
..#######..
..#######..
.#########.
###.###.###
##...#...##""")
DRAWN["hollow"] = (GREEN, """
...#####...
..#######..
.#########.
###########
###########
.###...###.
..##...##..
..##...##..
..##...##..
.###...###.
###.....###""")
DRAWN["cave"] = (SLATE, """
...........
....###....
..#######..
.#########.
.###...###.
####...####
###.....###
###.....###
###.....###
###.....###
###.....###""")
DRAWN["tent"] = (GREEN, """
.....#.....
....###....
....###....
...#####...
...##.##...
..###.###..
..##...##..
.###...###.
.##.....##.
###.....###
###.....###""")
DRAWN["cart"] = (RED, """
...........
...##.##...
..#######..
###########
.#########.
.#########.
..#######..
..#######..
...........
..##...##..
..##...##..""")


def forest():
    wood = real.forest()
    s = Sheet("Holon_Mirage_Forest", round(real.W * SCALE), round(real.H * SCALE), SCALE)
    p = wood.phone

    def shape(mask, least=110):
        return Image.fromarray(mask.astype("uint8") * 255).resize((s.w, s.h), Image.BOX).point(lambda v: 255 * (v > least))
    everywhere = np.ones((real.H, real.W), dtype=bool)
    s.grass(shape(everywhere))
    s.im.paste(WOOD, (0, 0), shape(everywhere))
    s.im.paste(LAWN, (0, 0), shape(p["open"]))
    s.forest(shape(~p["open"] & ~p["pink"] & ~p["pond"] & ~p["mud"]))
    s.im.paste(PINK, (0, 0), shape(p["pink"]))
    s.im.paste(MUD, (0, 0), shape(p["mud"]))
    s.im.paste(NAVY, (0, 0), grown(shape(p["pond"]), 1))
    s.im.paste(WATER, (0, 0), shape(p["pond"]))
    s.track(shape(p["path"]))
    s.im.paste(NAVY, (0, 0), grown(shape(p["strip"]), 1))
    s.im.paste(CONCRETE, (0, 0), shape(p["strip"]))
    x, y = real.CROWN
    for colour, more in ((TREE_RIM, 8), (TREE, 0)):
        s.d.ellipse(s.at(x - SIZES[0] - more, y - 40 - SIZES[1] - more) + s.at(x + SIZES[0] + more, y - 40 + SIZES[1] + more), fill=colour)
    s.d.line([s.at(*q) for q in real.TRACK], fill=NAVY)
    s.icon("plane", 224, 1706)
    s.icon("stump", 960, 1290)
    s.icon("stone", 320, 850)
    s.icon("hollow", 548, 440)
    s.icon("cave", 930, 270)
    s.icon("tent", 1476, 296)
    s.icon("cart", 1500, 1310)
    s.icon("basket", 800, 1600, paint=GOLD)
    return s


if __name__ == "__main__":
    forest().save(FOLDER)
