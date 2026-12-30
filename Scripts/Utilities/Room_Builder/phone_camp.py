"""The phone's picture of the EX League's camp: Image_Assets/Map_Maps/EX_Camp.png, 0.48 of a picture pixel for each world pixel.

    python Scripts/Utilities/Room_Builder/phone_camp.py
"""
import numpy as np

import area_camp as real
from phone_maps import BLUE, DRAWN, FOLDER, GOLD, GREEN, NAVY, ORANGE, RED, SLATE, Image, Sheet, grown

SCALE = 0.24                    # of the sheet; it is saved at twice its size
RED_EARTH, RED_ROCK, RED_FACE = (222, 146, 100), (246, 200, 158), (178, 66, 58)
LAVA, LAVA_EDGE = (248, 128, 32), (72, 52, 56)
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
    p, (ys, xs) = town.phone, np.indices((real.H, real.W))
    s.shore(shape(p["land"]))
    s.grass(shape(p["land"]))
    s.im.paste(RED_EARTH, (0, 0), shape(p["red"]))
    s.im.paste(NAVY, (0, 0), grown(shape(p["rock"] | p["face"]), 1))
    s.im.paste(RED_FACE, (0, 0), shape(p["face"]))
    s.im.paste(RED_ROCK, (0, 0), shape(p["rock"]))
    s.sand(shape(p["sand"]))
    s.forest(shape(p["land"] & ~p["way"] & ~p["sand"] & ~p["red"] & ~p["rock"] & (ys > 1000) & (xs < 1300) & ((xs < 210) | (ys > 1500 + 22 * np.sin(xs / 90)))))
    s.forest(shape(p["land"] & ~p["way"] & ~p["sand"] & (ys < 270) & (xs > real.MID) & (xs < 1290)))
    s.track(shape(p["way"]))
    s.im.paste(LAVA_EDGE, (0, 0), grown(shape(p["lava"], 80), 2))
    s.im.paste(LAVA, (0, 0), shape(p["lava"], 80))
    s.wood(real.STEPS - 40, 420, real.STEPS + 40, 510)
    for box in real.DECKS + [real.JETTY]:
        s.wood(*box)
    s.d.line([s.at(*q) for q in ((real.MID, real.NORTH_END + 90), (real.MID, real.AVENUE - 60), (real.MID - 60, real.AVENUE), (real.GATE_X, real.AVENUE))], fill=(255, 255, 255))
    s.icon("tent", 474, 310, "EX_Camp_Magma_Tent", paint=RED)
    s.icon("tent", 1690, 440, "EX_Camp_Aqua_Tent", paint=BLUE)
    s.icon("tent", 450, 690, paint=RED)
    s.icon("tent", 1370, 690, paint=BLUE)
    s.icon("tent", real.MID, 370, paint=SLATE)
    s.icon("tent", 620, 1410, paint=GREEN)
    s.icon("stall", real.MID, 640)
    s.icon("fire", real.MID, 850)
    s.icon("basket", 620, 930, paint=GOLD)
    s.icon("jets", 1520, 970)
    s.icon("sail", 1804, 640)
    s.icon("light", 1726, 1280)
    return s


if __name__ == "__main__":
    camp().save(FOLDER)
