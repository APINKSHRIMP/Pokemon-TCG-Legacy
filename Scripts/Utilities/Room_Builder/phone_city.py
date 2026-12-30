"""The phone's picture of the EX League's old city: Image_Assets/Map_Maps/EX_City.png, 0.5 of a picture pixel for each world pixel.

    python Scripts/Utilities/Room_Builder/phone_city.py
"""
import numpy as np

import area_city as real
from phone_maps import BLUE, DRAWN, FOLDER, GOLD, NAVY, RED, SLATE, Image, Sheet, grown

SCALE = 0.25                    # of the sheet; it is saved at twice its size
CREAM, MOSS, CANAL, HILL_EDGE, LACQUER, PINK, ROOF = (244, 230, 200), (120, 190, 140), (92, 176, 240), (150, 160, 190), (222, 76, 66), (244, 150, 190), (92, 116, 176)
DRAWN["pagoda"] = (BLUE, """
.....#.....
....###....
.#########.
...#####...
...#.#.#...
.#########.
...#####...
###########
...#####...
...##.##...
..###.###..""")
DRAWN["blossom"] = (PINK, """
...#####...
..#######..
.#########.
###########
###########
.#########.
..###.###..
....###....
.....#.....
....###....
...#####...""")
DRAWN["mask"] = (RED, """
###.....###
####...####
###########
#..#####..#
#...###...#
###########
###########
.###...###.
.####.####.
..#######..
....###....""")
DRAWN["bowl"] = (GOLD, """
...#..#....
..#..#.....
...#..#....
...........
###########
###########
.#########.
.#########.
..#######..
...#####...
...#####...""")
DRAWN["sea_gate"] = (RED, """
#.........#
###########
.#########.
..#.....#..
.#########.
..#.....#..
..#.....#..
..#.....#..
..#.....#..
..#.....#..
.###...###.""")


def city():
    town = real.city()
    s = Sheet("EX_City", round(real.W * SCALE), round(real.H * SCALE), SCALE)

    def shape(mask, least=110):
        return Image.fromarray(mask.astype("uint8") * 255).resize((s.w, s.h), Image.BOX).point(lambda v: 255 * (v > least))
    p, (ys, xs) = town.phone, np.indices((real.H, real.W))
    s.shore(shape(p["land"]))
    s.grass(shape(p["land"]))
    s.im.paste(MOSS, (0, 0), shape(p["moss"]))
    s.sand(shape(p["beach"]))
    s.forest(shape(p["land"] & (ys < 300 + 30 * np.sin(xs / 40)) & (xs < 466) & ~((xs > 76) & (xs < 300))))
    s.forest(shape(p["moss"] & ~p["dirt"] & (ys < 520) & (xs > 1200)))
    for hill in (town.low, town.high):
        s.im.paste(HILL_EDGE, (0, 0), grown(shape(hill), 1))
        s.grass(shape(hill))
    s.track(shape(p["dirt"]))
    s.im.paste(NAVY, (0, 0), grown(shape(p["stone"] & ~p["water"]), 1))
    s.im.paste(CREAM, (0, 0), shape(p["stone"]))
    s.im.paste(NAVY, (0, 0), grown(shape(p["water"], 80), 1))
    s.im.paste(CANAL, (0, 0), shape(p["water"], 80))
    for x0, y0, x1, y1 in bridges():
        a, b = s.at(x0, y0), s.at(x1, y1)
        s.d.rectangle((*a, *b), fill=LACQUER, outline=NAVY)
    s.wood(*real.JETTY)
    for x, base in ((1256, 822), (1432, 822), (1610, 822), (104, 862), (82, 720), (350, 1410), (1246, 1240)):
        s.house(x, base, ROOF)
    s.icon("pagoda", real.PAGODA[0], 250)
    s.icon("mask", 552, 700, "EX_City_Theatre")
    s.icon("blossom", real.TREE[0], 720)
    s.icon("bowl", 980, 710, "EX_City_Restaurant")
    s.icon("bowl", 838, 1290, paint=SLATE)
    s.icon("stall", 700, 1140)
    s.icon("basket", 975, 1140, paint=GOLD)
    s.icon("sea_gate", real.SEA_GATE[0], real.SEA_GATE[1] - 50)
    s.icon("sail", 1290, 1400)
    s.icon("sea_gate", 206, 260, paint=SLATE)
    return s


def bridges():
    """Where the red bridges are, in world pixels."""
    across = [(real.STREAM_X, real.STREET - 2, 100), (real.STREAM_X, real.BANK, 100), (real.POND[0] - 138, real.POND[1], 140), (real.POND[0] + 138, real.POND[1], 140)]
    down = [(766, real.CANAL_Y), (1482, real.CANAL_Y)]
    return [(x - w // 2, y - 22, x + w // 2, y + 22) for x, y, w in across] + [(x - 28, y - 48, x + 28, y + 48) for x, y in down]


if __name__ == "__main__":
    city().save(FOLDER)
