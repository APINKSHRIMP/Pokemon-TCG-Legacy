"""The whole EX League on the phone: the plaza, the airfield and the four areas round it, joined by the roads between them.

    python phone_league.py        after building any of those maps

Writes Image_Assets/Map_Maps/EX_League.png and Map_Data/League_Map.json (where each map and each room is on it).
"""
import json
import math
import os
from multiprocessing import Pool

import room_props
room_props.load()

import area_airfield as air
import map_ex_hub as hub
import phone_camp
import phone_city
import phone_desert
import phone_maps
import phone_space
from phone_maps import BLUE, NAVY, ORANGE, RED, WHITE, Image, ImageDraw, Sheet, grown

HALF = 0.25
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../.."))
W, H = 1500, 1280                    # of the drawing; the picture is twice that
ROAD, ROAD_EDGE = (252, 238, 206), (72, 40, 48)
phone_maps.DRAWN.update({
    "plane": (BLUE, """
.....#.....
.....#.....
....###....
....###....
.#########.
###########
#...###...#
....###....
...#####...
..##.#.##.."""),
    "cup": (ORANGE, """
.#########.
##.#####.##
#..#####..#
##.#####.##
.#########.
...#####...
....###....
.....#.....
...#####...
...#####..."""),
})
## map -> where its left top corner lies
AT = {"EX_Space": (518, 24), "EX_Desert": (24, 300), "EX_Camp": (1014, 300), "EX_Hub": (532, 396), "EX_Airfield": (190, 830), "EX_City": (780, 830)}
NAMES = {"EX_Space": "Space Centre", "EX_Desert": "Desert", "EX_Camp": "Camp", "EX_Hub": "EX League", "EX_Airfield": "Airfield", "EX_City": "Old City"}
camp, city, desert = phone_camp.real, phone_city.real, phone_desert.real
## (map, its door in the world's px), and the same on the other side
ROADS = [(("EX_Hub", 0, 846), ("EX_Desert", desert.W, desert.PLAZA_ROAD)), (("EX_Hub", hub.W, 846), ("EX_Camp", 0, camp.HUB_ROAD)), (("EX_Hub", 880, 0), ("EX_Space", 1056, 1504)),
         (("EX_Hub", 470, hub.H), ("EX_Airfield", air.HUB_X, 0)), (("EX_Hub", 1290, hub.H), ("EX_City", 150, 0)), (("EX_Desert", desert.SPACE_ROAD, 0), ("EX_Space", 296, 1504)),
         (("EX_Camp", camp.SPACE_X, 0), ("EX_Space", 1812, 1504)), (("EX_Desert", desert.AIR_ROAD, desert.H), ("EX_Airfield", air.DESERT_X, 0)), (("EX_Camp", camp.CITY_X, camp.H), ("EX_City", city.CAMP_X, 0)),
         (("EX_Airfield", air.W, air.CITY_Y), ("EX_City", 0, city.AIR_ROAD))]


def shapes(town, s):
    return lambda name, least=110: Image.fromarray(town.phone[name].astype("uint8") * 255).resize((s.w, s.h), Image.BOX).point(lambda v: 255 * (v > least))


def plaza():
    t = hub.hub()
    s = Sheet("EX_Hub", round(hub.W * HALF), round(hub.H * HALF), HALF)
    shape = shapes(t, s)
    s.grass(Image.new("L", (s.w, s.h), 255))
    trees = Image.new("L", (s.w, s.h))
    ImageDraw.Draw(trees).rectangle((0, 0, s.w, 50), fill=255)
    ImageDraw.Draw(trees).polygon([(0, s.h), (0, 330), (40, 344), (80, 352), (80, s.h)], fill=255)
    ImageDraw.Draw(trees).polygon([(s.w, s.h), (s.w, 330), (410, 340), (400, s.h)], fill=255)
    s.forest(trees)
    s.sand(shape("sand"))
    s.tarmac(shape("slab"))
    s.im.paste(ROAD_EDGE, (0, 0), grown(shape("path"), 1))
    s.im.paste(ROAD, (0, 0), shape("path"))
    s.im.paste(NAVY, (0, 0), grown(shape("wet"), 1))
    s.im.paste((92, 176, 224), (0, 0), shape("wet"))
    s.d.rectangle((0, *s.at(hub.TERRACE), s.at(hub.MID - 120)[0], s.at(hub.TERRACE + 34)[0]), fill=(148, 156, 180), outline=NAVY)
    s.d.rectangle((s.at(hub.MID + 120)[0], *s.at(hub.TERRACE), s.w, s.at(hub.TERRACE + 34)[0]), fill=(148, 156, 180), outline=NAVY)
    s.icon("cup", hub.MID, 280, ("EX_Elite_Hall", "EX_Elite_Sidney", "EX_Elite_Phoebe", "EX_Elite_Glacia", "EX_Elite_Drake", "EX_Elite_Final"))
    for what, (x, base), rooms, paint in (("cards", hub.SHOPS[0], "EX_Card_Shop", None), ("bed", hub.SHOPS[1], ("EX_Hotel", "EX_Hotel_Room"), None), ("fork", hub.SHOPS[2], None, None), ("gift", hub.SHOPS[3], None, RED)):
        s.icon(what, x, base - 60, rooms, paint)
    return s


def airfield():
    t = air.airfield()
    s = Sheet("EX_Airfield", round(air.W * HALF), round(air.H * HALF), HALF)
    shape = shapes(t, s)
    s.shore(shape("land"))
    s.grass(shape("land"))
    s.sand(shape("sand"))
    trees = Image.new("L", (s.w, s.h))
    ImageDraw.Draw(trees).polygon([(116, 0), (354, 0), (350, 40), (300, 52), (120, 50)], fill=255)
    ImageDraw.Draw(trees).polygon([(400, 0), (s.w, 0), (s.w, 160), (420, 150), (408, 80)], fill=255)
    s.forest(trees)
    s.im.paste(ROAD_EDGE, (0, 0), grown(shape("path"), 1))
    s.im.paste(ROAD, (0, 0), shape("path"))
    s.tarmac(shape("slab"))
    y = s.at(sum(air.RUNWAY) / 2)[0]
    for x in range(110, s.w - 12, 12):
        s.d.line((x, y, x + 6, y), fill=WHITE)
    s.icon("plane", air.RED[0] + 166, air.RED[1] + 110, paint=RED)
    s.icon("plane", air.BLUE[0] + 166, air.BLUE[1] + 110)
    s.icon("home", 880, 330)
    return s


def dots(d, a, b):
    """A road over the water, stone by stone."""
    far = math.dist(a, b)
    n = max(1, round(far / 13))
    for i in range(n + 1):
        x, y = (a[k] + (b[k] - a[k]) * i / n for k in (0, 1))
        d.ellipse((x - 5, y - 4, x + 5, y + 4), fill=ROAD, outline=ROAD_EDGE)


def door(sheet, at, x, y):
    return at[0] + min(x * sheet.scale, sheet.w), at[1] + min(y * sheet.scale, sheet.h)


def one(job):
    name, draw = job
    s = draw()
    return name, s.im, s.scale, s.pins


def join(picture, notes, size, at, names, roads, draws, written_by):
    """Every map of a region on one picture (`picture`.png in Map_Maps) and where each map and room lies on it (Map_Data/`notes`)."""
    sheets = {}
    with Pool(3) as pool:
        for name, im, scale, pins in pool.imap_unordered(one, draws.items()):
            sheets[name] = Sheet(name, *im.size, scale)
            sheets[name].im.paste(im)
            sheets[name].pins = pins
    big = Sheet(picture, *size, 1.0)
    places, rooms = {}, {}
    for (a, ax, ay), (b, bx, by) in roads:
        dots(big.d, door(sheets[a], at[a], ax, ay), door(sheets[b], at[b], bx, by))
    for name, s in sheets.items():
        x, y = at[name]
        for i, colour in enumerate((NAVY, WHITE, NAVY)):
            s.d.rounded_rectangle((i, i, s.w - 1 - i, s.h - 1 - i), 12 - i, outline=colour)
        cut = Image.new("L", (s.w, s.h))
        ImageDraw.Draw(cut).rounded_rectangle((0, 0, s.w - 1, s.h - 1), 12, fill=255)
        big.im.paste((44, 92, 172), (x + 4, y + 6), cut)
        big.im.paste(s.im, (x, y), cut)
        places[name] = {"name": names[name], "label": [x * 2 + s.w, (y + s.h) * 2 - 6], "scale": round(s.scale * 2, 4), "offset": [x * 2, y * 2]}
        rooms.update({room: [u + x * 2, v + y * 2] for room, u, v in s.pins if room not in at})
    big.save(ROOT + "/Image_Assets/Map_Maps/")
    with open(ROOT + "/Map_Data/" + notes, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"_help": "Written by Scripts/Utilities/Room_Builder/" + written_by, "places": places, "rooms": rooms}, f, indent="\t")


if __name__ == "__main__":
    join("EX_League", "League_Map.json", (W, H), AT, NAMES, ROADS, {"EX_Space": phone_space.space, "EX_Desert": phone_desert.desert, "EX_Camp": phone_camp.camp, "EX_City": phone_city.city, "EX_Hub": plaza, "EX_Airfield": airfield}, "phone_league.py")
