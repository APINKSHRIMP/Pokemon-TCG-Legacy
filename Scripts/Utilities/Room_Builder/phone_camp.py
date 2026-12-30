"""The phone's picture of the EX League's camp: Image_Assets/Map_Maps/EX_Camp.png, 0.48 of a picture pixel for each world pixel.

    python Scripts/Utilities/Room_Builder/phone_camp.py
"""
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
    p = town.phone
    dry = p["land"] & ~p["pond"]
    s.shore(shape(dry))
    s.grass(shape(dry))
    s.im.paste(RED_EARTH, (0, 0), shape(p["red"]))
    s.im.paste(NAVY, (0, 0), grown(shape(p["rock"] | p["face"]), 1))
    s.im.paste(RED_FACE, (0, 0), shape(p["face"]))
    s.im.paste(RED_ROCK, (0, 0), shape(p["rock"]))
    s.sand(shape(p["sand"]))
    s.forest(shape(town.thicket & p["land"]))
    s.track(shape(p["way"]))
    s.im.paste(LAVA_EDGE, (0, 0), grown(shape(p["lava"], 70), 1))
    s.im.paste(LAVA, (0, 0), shape(p["lava"], 70))
    s.wood(real.LAVA_X - 20, real.BIG_TENTS - real.LANE, real.LAVA_X + 20, real.BIG_TENTS + real.LANE)
    for box in real.DECKS + [real.JETTY]:
        s.wood(*box)
    s.d.line([s.at(real.MID, real.NORTH_END + 20), s.at(real.MID, real.HUB_ROAD - real.ROAD)], fill=(255, 255, 255))
    s.icon("tent", real.RED_FIRE + 20, 214, "EX_Camp_Magma_Tent", paint=RED)
    s.icon("tent", 1252, 244, "EX_Camp_Aqua_Tent", paint=BLUE)
    s.icon("tent", real.MID, 210, paint=SLATE)
    for middle, colour in ((real.RED_FIRE, RED), (real.BLUE_FIRE, BLUE)):
        for dx in (-64, 64):
            s.icon("tent", middle + dx, 380, paint=colour)
            s.icon("tent", middle + dx, 590, paint=colour)
    s.icon("basket", real.RED_FIRE, real.FIRES, paint=GOLD)
    s.icon("fire", real.BLUE_FIRE, real.FIRES)
    s.icon("stall", real.MID, 440)
    s.icon("jets", 1100, 430)
    s.icon("sail", 1352, 370)
    s.icon("tent", 420, 910, paint=GREEN)
    s.icon("fire", real.MID, real.SOUTH)
    s.icon("light", 1210, 730)
    return s


if __name__ == "__main__":
    camp().save(FOLDER)
