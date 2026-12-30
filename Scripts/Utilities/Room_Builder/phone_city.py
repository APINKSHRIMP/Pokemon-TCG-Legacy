"""The phone's picture of the EX League's old city: Image_Assets/Map_Maps/EX_City.png, 0.5 of a picture pixel for each world pixel.

    python Scripts/Utilities/Room_Builder/phone_city.py
"""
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
    p = town.phone
    s.shore(shape(p["land"]))
    s.grass(shape(p["land"]))
    s.im.paste(MOSS, (0, 0), shape(p["moss"]))
    s.sand(shape(p["beach"]))
    s.forest(shape(town.wood & p["land"]))
    s.forest(shape(town.grove))
    s.im.paste(NAVY, (0, 0), grown(shape(p["stone"] & ~p["water"]), 1))
    s.im.paste(CREAM, (0, 0), shape(p["stone"]))
    s.im.paste(HILL_EDGE, (0, 0), grown(shape(town.top), 1))
    s.im.paste(CREAM, (0, 0), shape(town.top))
    s.im.paste(NAVY, (0, 0), grown(shape(p["water"], 80), 1))
    s.im.paste(CANAL, (0, 0), shape(p["water"], 80))
    for x0, y0, x1, y1 in bridges():
        s.d.rectangle((*s.at(x0, y0), *s.at(x1, y1)), fill=LACQUER, outline=NAVY)
    s.wood(*real.JETTY)
    for base, xs in ((real.ROW_A, (233, 320, 407, 775, 862, 1016, 1102, 1188, 1274)), (real.ROW_B, (233, 320, 407, 492, 728, 816, 1016, 1102, 1188, 1274)),
                     (real.ROW_C, (936, 1023, 1197)), (1126, (318,))):
        for x in xs:
            s.house(x, base, ROOF)
    s.icon("pagoda", real.AXIS, 200)
    s.icon("mask", 514, 470, "EX_City_Theatre")
    s.icon("blossom", real.AXIS, 625)
    s.icon("bowl", 688, 470, "EX_City_Restaurant")
    s.icon("bowl", real.AXIS, 1010, paint=SLATE)
    s.icon("stall", real.AXIS - 86, 930)
    s.icon("basket", real.AXIS + 86, 930, paint=GOLD)
    s.icon("sea_gate", real.SEA_GATE[0], real.SEA_GATE[1] - 40)
    s.icon("sail", 960, 1110)
    s.icon("sea_gate", real.GATE_X, 160, paint=SLATE)
    return s


def bridges():
    """Where the red bridges are, in world pixels."""
    across = [(real.STREAM_X, sum(street) // 2, 64) for street in (real.NORTH, real.MIDDLE, real.BANK)] + [(real.POND[0] + side * 72, real.POND[1], 76) for side in (-1, 1)]
    down = [(x, real.CANAL_Y) for x in (real.GATE_X, real.AXIS, real.QUAY_X)]
    return [(x - w // 2, y - 18, x + w // 2, y + 18) for x, y, w in across] + [(x - 22, y - 38, x + 22, y + 38) for x, y in down]


if __name__ == "__main__":
    city().save(FOLDER)
