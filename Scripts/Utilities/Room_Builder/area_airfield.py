"""The EX League's airfield, in the south-west of the ring: the terminal and the hangars along the back, the two planes on the
apron in front of them (the game puts those there itself: EX_Airfield.gd), the runway, and the sea and a lighthouse below.
The road in from the desert is still half sand, the one to the city has the first cherry trees on it.
"""
import math

import numpy as np
from PIL import ImageDraw

import map_southern_island as isl
import rocks
from city_kit import City, drawn, picture_of, shift
from map_ex_hub import CONCRETE, INK, SAND, blob, bunting, lantern, lit, paint, plaza_tile, stall, standing
from map_goldridge import cover, flowers, night_glow
from room_kit import Image
from town_kit import ASPHALT, PAINT

W, H = 1840, 1456
DESERT_X, HUB_X, CITY_Y = 250, 1500, 900
BACK = 392                      # the foot of the buildings along the back
APRON = (130, 428, 1610, 800)
RUNWAY = (1010, 1122)
COAST = 1330
## the planes' left top corners, 332 x 198 each
RED, BLUE = (900, 540), (380, 540)


def apron_marks(t):
    d = ImageDraw.Draw(t.ground)
    yellow = (246, 200, 84, 255)
    for x, y in (RED, BLUE):
        d.arc((x - 40, y + 20, x + 372, y + 236), 20, 160, fill=yellow, width=4)
        d.line((x + 166, y + 236, x + 166, RUNWAY[0]), fill=yellow, width=4)
        d.line((x + 81, y + 164, x + 81, y + 214), fill=PAINT, width=3)
        d.rectangle((x + 60, y + 214, x + 102, y + 240), outline=PAINT, width=3)
    for x in range(APRON[0] + 20, APRON[2] - 30, 36):
        d.rectangle((x, APRON[1] + 74, x + 18, APRON[1] + 77), fill=PAINT)


def runway(t, strip):
    px = np.array(t.ground)
    px[strip] = ASPHALT
    edge = strip & ~(shift(strip, 5, 0) & shift(strip, -5, 0) & shift(strip, 0, 5) & shift(strip, 0, -5))
    px[edge] = PAINT
    px[rocks.edge_of(strip)] = (64, 70, 80, 255)
    t.ground = Image.fromarray(px)
    d = ImageDraw.Draw(t.ground)
    y = sum(RUNWAY) // 2
    for x in range(460, W - 150, 70):
        d.rectangle((x, y - 3, x + 34, y + 3), fill=PAINT)
    for y in range(RUNWAY[0] + 14, RUNWAY[1] - 10, 14):
        d.rectangle((304, y, 366, y + 6), fill=PAINT)


def runway_lights(t):
    for x in range(300, W - 60, 120):
        for y in (RUNWAY[0] - 4, RUNWAY[1] + 14):
            if not t.free(x - 8, y - 12, x + 8, y + 2):
                continue
            light = Image.new("RGBA", (10, 12))
            d = ImageDraw.Draw(light)
            d.rectangle((3, 6, 6, 11), fill=(90, 96, 110, 255), outline=INK)
            d.ellipse((1, 0, 8, 7), fill=(110, 196, 240, 255), outline=INK)
            glow = Image.new("RGBA", (10, 12))
            ImageDraw.Draw(glow).ellipse((2, 1, 7, 6), fill=(150, 226, 255, 255))
            t.build(light, x, y, depth=6, inset=2, glow=glow)
            t.light(x, y - 6, 0.9, 0.5)


def windsock(t, x, base):
    im = Image.new("RGBA", (54, 64))
    d = ImageDraw.Draw(im)
    d.rectangle((3, 4, 6, 63), fill=(226, 230, 240, 255), outline=INK)
    d.ellipse((1, 0, 8, 7), fill=(246, 196, 70, 255), outline=INK)
    for k in range(5):
        x0, h = 7 + k * 9, 9 - k
        d.polygon([(x0, 14 - h + k), (x0 + 9, 14 - h + 1 + k), (x0 + 9, 14 + h - 1 + k), (x0, 14 + h + k)], fill=(226, 74, 66, 255) if k % 2 == 0 else (252, 248, 240, 255), outline=INK)
    t.build(im, x, base, depth=8, inset=2)
    t.take(x - 30, base - 60, x + 30, base + 4)


def airfield():
    t = City("EX_Airfield", W // 16, H // 16, seed=53)
    t.spawn = (HUB_X, 120)
    t.start()
    w, t.open = t.where, []
    ys, xs = np.indices((H, W))
    coast = COAST + 9 * np.sin(xs / 90) + 6 * np.sin(xs / 37 + 1)
    left = np.interp(ys, [210, 270, 330, 420], [-30, 16, 46, 62]) + 9 * np.sin(ys / 80) + 5 * np.sin(ys / 31)
    corner = (xs < 330) & (ys > 1060) & (((330 - xs) / 268) ** 2 + ((ys - 1060) / 270) ** 2 > 1)
    land = (ys < coast) & (xs > left) & ~corner
    w.update(land=land)
    isl.sea(t)
    t.fill("grass", 0, 0, W, H, picture_of(land))
    inland = land.copy()
    for k in (12, 24, 36):
        inland &= shift(land, 0, -k) & (shift(land, k, 0) | (xs < k)) & (shift(land, k, -k) | (xs < k))
    beach = land & ~inland & (ys > 244)
    paint(t, beach, SAND, rim=(196, 170, 112, 255), light=(238, 218, 164, 255))
    desert = blob(t, DESERT_X - 30, 60, 240, 150, 3) & (ys < 260)
    cover(t, desert, SAND, rim=(214, 186, 128, 255), under=(150, 128, 84, 255))
    apron = t.drawing(("box", *APRON))
    strip = (ys > RUNWAY[0]) & (ys < RUNWAY[1]) & (xs > 280)
    taxi = t.drawing(*[("box", x + 120, APRON[3] - 4, x + 212, RUNWAY[0] + 4) for x, _ in (RED, BLUE)])
    paths = t.drawing(("box", DESERT_X - 46, 150, DESERT_X + 46, 460), ("box", HUB_X - 50, 0, HUB_X + 50, 470), ("box", DESERT_X - 46, BACK - 4, HUB_X + 50, APRON[1] + 10), ("box", APRON[2] - 6, CITY_Y - 150, 1700, CITY_Y - 60),
                      ("box", 1612, CITY_Y - 150, 1700, CITY_Y + 42), ("box", 1612, CITY_Y - 42, W, CITY_Y + 42), ("box", 1612, CITY_Y, 1700, RUNWAY[0]), ("box", 1612, RUNWAY[1], 1700, 1236), ("box", 420, 1160, 1700, 1236))
    paint(t, paths & land, plaza_tile())
    paint(t, apron | taxi, CONCRETE, rim=(98, 104, 116, 255), light=(206, 212, 222, 255))
    runway(t, strip)
    apron_marks(t)
    t.paths = paths | apron | taxi | strip
    t.grass = inland & ~t.paths & ~desert
    t.hard_later = t.paths
    t.phone = {"path": paths, "land": land, "sand": beach | desert, "slab": apron | strip | taxi, "wet": ~land, "green": t.grass}
    buildings(t)
    on_the_apron(t)
    ways_out(t)
    by_the_sea(t)
    runway_lights(t)
    woods(t)
    shut = ~land | (ys > coast - 14) | (ys < 24) | (xs < 24) | (xs > W - 6)
    for x0, y0, x1, y1 in t.open:
        shut[max(0, round(y0)):round(y1), max(0, round(x0)):round(x1)] = False
    t.block(picture_of(shut), 8)
    t.fishing.append(("Fish_Down", 1000, COAST - 24, 1100, 26))
    marks(t)
    return t


def buildings(t):
    lit(t, "208_stations", 4, 316, 880, BACK, colours=44)
    t.read("Terminal", "The terminal. There's one gate, one desk and one chair, and somebody's asleep in the chair.", 880, BACK - 2, 90)
    lit(t, "207_towers", 3, 96, 1104, BACK)
    t.read("Tower", "The control tower. A voice is coming out of it. \"I can SEE you, Orville. I'm waving. Look up.\"", 1104, BACK - 2, 60)
    for n, x, wide, name, words in (
            (1, 420, 170, "Hangar_1", "Hangar one. It's full of deckchairs."),
            (3, 624, 176, "Hangar_2", "Hangar two. There's a plane in there under a very big blanket. It's snoring. That's probably a person."),
            (2, 1300, 170, "Hangar_3", "Hangar three. \"LOST LUGGAGE\". It's stacked to the roof, and most of it is umbrellas.")):
        lit(t, "35_warehouses", n, wide, x, BACK, "113_night_warehouses")
        t.read(name, words, x, BACK - 2, 80)
    for x in (320, 524, 726, 1040, 1200, 1400):
        lantern(t, x, BACK + 12)


def on_the_apron(t):
    for sheet, n, wide, x, base, depth in (
            ("199_luggage", 8, 26, 770, 446, 8), ("199_luggage", 8, 26, 990, 446, 8), ("199_luggage", 1, 22, 1254, 432, 7), ("199_luggage", 2, 22, 1282, 440, 7), ("199_luggage", 5, 22, 1310, 430, 7), ("199_luggage", 4, 20, 1336, 438, 7),
            ("238_station_front", 6, 46, 1340, 590, 12), ("238_station_front", 6, 46, 1420, 626, 12), ("237_industry", 7, 36, 1500, 600, 16), ("237_industry", 6, 84, 1530, 730, 24), ("35_warehouses", 6, 48, 1400, 750, 14),
            ("237_industry", 1, 62, 196, 520, 20), ("35_warehouses", 7, 44, 266, 520, 12), ("35_warehouses", 5, 44, 190, 640, 12), ("35_warehouses", 9, 32, 256, 680, 14), ("35_warehouses", 8, 32, 200, 720, 8), ("226_walls_gates", 9, 56, 1590, 470, 8)):
        im = drawn(sheet, n, wide)
        t.thing(im, x, base, depth=depth)
    t.read("Luggage", "A pile of suitcases. The one at the bottom has a label. \"FRAGILE. SORRY.\"", 1296, 438, 80)
    t.read("Fuel", "A big round tank. \"FUEL OR SOUP\". One of the words will have to be crossed out one day.", 196, 518, 60)
    for x, y in (RED, BLUE):
        t.take(x - 30, y - 10, x + 350, y + 246)
        t.solid(x + 6, y + 94, 320, 28)
        t.solid(x + 112, y + 118, 74, 40)
        t.solid(x + 140, y + 150, 60, 44)
        t.solid(x + 60, y + 118, 8, 40)
        t.solid(x + 94, y + 118, 8, 40)
        t.solid(x + 66, y + 118, 30, 10)
    stall(t, 1, 700, 902, "Runway_Snacks", "Toffee apples and tea. \"PLEASE DO NOT FEED THE PILOTS\".")
    stall(t, 4, 1190, 902, "Lanterns", "Paper lanterns. They used to be the runway lights.")
    bunting(t, ((748, 826), (840, 842)), ((1052, 842), (1142, 826)))
    for x in (300, 420, 800, 1090, 1290, 1420, 1570):
        lantern(t, x, 850)
    windsock(t, 470, 966)
    bench = drawn("238_station_front", 3, 46)
    for x, y in ((330, 930), (400, 930), (890, 940), (960, 940), (1330, 930), (1400, 930)):
        t.thing(bench, x, y, depth=10)
    t.read("Spotters", "Plane spotters' benches. Somebody's scratched the score into one. \"PLANES 2. BIRDS 611.\"", 960, 938, 110)


def ways_out(t):
    t.door("EX_Desert", DESERT_X, 8, "below", (92, 14))
    t.door("EX_Hub", HUB_X, 8, "below", (100, 14))
    t.door("EX_City", W - 8, CITY_Y, "left", (14, 84))
    t.open += [(DESERT_X - 42, 0, DESERT_X + 42, 60), (HUB_X - 46, 0, HUB_X + 46, 60), (W - 60, CITY_Y - 40, W, CITY_Y + 40)]
    standing(t, drawn("279_ex_gates", 1, 132), None, HUB_X, 250, 52, None)
    for side in (-1, 1):
        for k in range(3):
            t.thing(drawn("279_ex_gates", 6 + k, 28), HUB_X + side * (96 + 34 * k), 250, depth=8)
        lantern(t, HUB_X + side * 70, 100)
        lantern(t, HUB_X + side * 70, 340)
        lantern(t, DESERT_X + side * 66, 300)
    for n, wide, x, base in ((1, 44, 150, 118), (2, 40, 350, 150), (11, 56, 110, 190), (13, 38, 390, 90), (20, 58, 60, 100), (12, 36, 170, 220), (4, 36, 330, 220), (21, 58, 440, 150)):
        t.thing(drawn("67_desert_nature", n, wide), x, base, depth=14)
    for sheet, n, wide, x, base in (("22_old_city", 5, 20, 1730, 846), ("22_old_city", 5, 20, 1730, 962), ("22_old_city", 7, 62, 1790, 836), ("22_old_city", 7, 62, 1782, 990), ("22_old_city", 7, 58, 1716, 700)):
        im = drawn(sheet, n, wide)
        t.thing(im, x, base, depth=round(im.height * 0.4))


def by_the_sea(t):
    lit(t, "207_towers", 1, 104, 160, 1196)
    t.read("Lighthouse", "A lighthouse. It's switched off when a plane's coming, because the pilots keep following it.", 160, 1194, 60)
    t.light(160, 1086, 3.4, 0.7)
    for i, x in enumerate((470, 640, 930, 1240, 1430)):
        t.thing(drawn("15_lookout", 4, 44), x, 1262, depth=10)
        lantern(t, x + 60, 1254)
    stall(t, 5, 790, 1262, "Goldeen", "\"WIN A GOLDEEN\". There's only one left. It's doing very well.")
    beach = ("palm_mid", "palm_low", "palm_tall")
    for x in range(380, W - 40, 150):
        u = x + t.rng.randint(-34, 34)
        if t.free(u - 26, 1268, u + 26, 1316):
            t.plant(t.rng.choice(beach), u, 1312)
    flowers(t, (330, 1210, 3), (1760, 1180, 5), (440, 980, 1), (1220, 980, 3), (1500, 960, 5))


def woods(t):
    grass = t.grass
    ys, xs = np.indices((H, W))
    leafy = ("round", "round_dark", "oak", "oak_dark", "small", "small_dark")
    t.grass = grass & (((ys < 250) & (xs > 420)) | (xs > 1640) & (ys < 640) | (xs < 130) & (ys > 330) & (ys < 960))
    for _ in range(9):
        t.grow(leafy, 14, 44, W - 14, 960, 40, 32, 0.85, keep=16, loose=14, tall=38)
    t.grass = grass & (xs > 1690)
    for _ in range(3):
        t.grow(("blossom", "blossom", "pink_small", "round"), 1690, 640, W - 14, 1240, 52, 44, 0.75, keep=22, loose=12, tall=54)
    t.grass = grass
    t.grow(leafy, 130, 830, 330, 1000, 90, 60, 0.6)
    t.grow(leafy, 1230, 830, 1600, 1000, 120, 70, 0.4)
    t.grow(("small", "small_dark", "round"), 130, 250, 1400, 330, 60, 40, 0.5)


def marks(t):
    for name, at in {"Plane_Arrival": (RED[0] + 81, RED[1] + 184), "Pilot": (RED[0] + 40, RED[1] + 188), "Pilot_2": (BLUE[0] + 40, BLUE[1] + 188), "Plane_Red": RED, "Plane_Blue": BLUE,
                     "Welcome": (900, 830), "Scott": (1010, 850), "Lamp_Man": (1480, 990), "Take_Off": (1500, 1066), "Lookout": (960, 960)}.items():
        t.marker(name, *at)
    spots = [(820, 430), (930, 430), (560, 424), (1180, 440), (1400, 470), (1500, 520), (1360, 660), (1470, 680), (300, 440), (320, 620), (330, 760), (800, 720), (1290, 540), (1270, 760), (620, 860), (760, 926), (1130, 930), (1250, 930),
             (365, 950), (925, 962), (1370, 952), (1655, 800), (1655, 960), (1500, 180), (1500, 380), (250, 180), (250, 330), (540, 1200), (700, 1200), (860, 1200), (1010, 1200), (1160, 1200), (1330, 1200), (1500, 1200), (1655, 1190), (300, 1200)]
    for i, at in enumerate(spots, 1):
        t.marker("Spot_%d" % i, *at)


MAPS = {"EX_Airfield": airfield}
