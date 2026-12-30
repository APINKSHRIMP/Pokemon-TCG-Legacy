"""The phone's picture of the EX League's camp: Image_Assets/Map_Maps/EX_Camp.png, 0.48 of a picture pixel for each world pixel.

    python Scripts/Utilities/Room_Builder/phone_camp.py
"""
import area_camp as real
from phone_maps import BLUE, DRAWN, FOLDER, GOLD, GREEN, ORANGE, RED, SLATE, Image, Sheet

SCALE = 0.24                    # of the sheet; it is saved at twice its size
DRAWN["tent"] = (RED, """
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
DRAWN["fire"] = (ORANGE, """
.....#.....
....##.....
....###....
..#.####...
..######.#.
.#########.
.####.####.
.###...###.
..##...##..
...........
###########""")

DRAWN["light"] = (RED, """
....###....
...#####...
...#.#.#...
...#####...
...........
...#####...
...#####...
...........
..#######..
..#######..
..#######..""")


def camp():
    town = real.camp()
    s = Sheet("EX_Camp", round(real.W * SCALE), round(real.H * SCALE), SCALE)

    def shape(mask, least=110):
        return Image.fromarray(mask.astype("uint8") * 255).resize((s.w, s.h), Image.BOX).point(lambda v: 255 * (v > least))
    p = town.phone
    s.shore(shape(~p["water"]))
    s.grass(shape(~p["water"]))
    s.forest(shape(town.thicket & ~p["water"]))
    s.track(shape(p["way"]))
    for box in (real.JETTY, real.JETTY_END):
        s.wood(*box)
    s.d.line([s.at(real.MID, real.CROSS), s.at(real.MID, real.ROAD - 20)], fill=(255, 255, 255))
    s.icon("tent", real.RED, 190, "EX_Camp_Magma_Tent", paint=RED)
    s.icon("tent", real.BLUE, 190, "EX_Camp_Aqua_Tent", paint=BLUE)
    s.icon("tent", real.MID, 190, paint=SLATE)
    for middle, colour in ((real.RED, RED), (real.BLUE, BLUE)):
        for dx in (-real.TENT_OUT, real.TENT_OUT):
            s.icon("tent", middle + dx, 390, paint=colour)
    s.icon("basket", real.RED, real.FIRES, paint=GOLD)
    s.icon("fire", real.BLUE, real.FIRES)
    s.icon("stall", real.MID, 350)
    s.icon("sail", 990, 350)
    s.icon("tent", 310, 650, paint=GREEN)
    s.icon("fire", real.MID, real.SOUTH)
    s.icon("light", real.LIGHTHOUSE[0], 500)
    return s


if __name__ == "__main__":
    camp().save(FOLDER)
