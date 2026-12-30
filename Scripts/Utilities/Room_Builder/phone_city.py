"""The phone's picture of the EX League's old city: Image_Assets/Map_Maps/EX_City.png, 0.5 of a picture pixel for each world pixel.

    python Scripts/Utilities/Room_Builder/phone_city.py
"""
import area_city as real
from phone_maps import BLUE, DRAWN, FOLDER, GOLD, NAVY, RED, SLATE, Image, Sheet, grown

SCALE = 0.25                    # of the sheet; it is saved at twice its size
CREAM, MOSS, CANAL, LACQUER, PINK, ROOF = (244, 230, 200), (120, 190, 140), (92, 176, 240), (222, 76, 66), (244, 150, 190), (92, 116, 176)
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
    s.grass(Image.new("L", (s.w, s.h), 255))
    s.sand(shape(p["sand"]))
    s.forest(shape(town.forest))
    s.im.paste(MOSS, (0, 0), shape(town.grove))
    s.im.paste(NAVY, (0, 0), grown(shape(p["way"] & ~p["water"]), 1))
    s.im.paste(CREAM, (0, 0), shape(p["way"]))
    s.im.paste(NAVY, (0, 0), grown(shape(p["water"], 80), 1))
    s.im.paste(CANAL, (0, 0), shape(p["water"], 80))
    middle = (real.CANAL[0] + real.CANAL[2]) // 2
    for y in (real.NORTH, real.MIDDLE, real.SOUTH):
        s.d.rectangle((*s.at(middle - 36, y - 20), *s.at(middle + 36, y + 20)), fill=LACQUER, outline=NAVY)
    for box in (real.JETTY, real.JETTY_END):
        s.wood(*box)
    for x, base in ((250, real.ROW_A), (250, real.ROW_B), (366, real.ROW_B), (544, real.ROW_B), (790, real.ROW_B), (926, real.ROW_B)):
        s.house(x, base, ROOF)
    s.icon("pagoda", real.PAGODA[0], 170)
    s.icon("mask", real.THEATRE[0], 180, "EX_City_Theatre")
    s.icon("blossom", *real.TREE)
    s.icon("bowl", real.RESTAURANT[0], 190, "EX_City_Restaurant")
    s.icon("bowl", real.NOODLES[0], 650, paint=SLATE)
    s.icon("sea_gate", *real.SEA_GATE)
    s.icon("sail", 790, 836)
    s.icon("sea_gate", real.WEST, 130, paint=SLATE)
    return s


if __name__ == "__main__":
    city().save(FOLDER)
