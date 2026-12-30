"""The EX League's airfield, in the south-west of the ring: hangars, terminal and control tower in one row along the back, the
apron with the two planes in front of them (the game puts those there itself: EX_Airfield.gd), a walk to watch from, the
runway, and the promenade and the sea below. One straight road runs from the hub down to the sea, past the turning to the city.
"""
import numpy as np
from PIL import ImageDraw

import map_southern_island as isl
import rocks
from city_kit import City, drawn, picture_of, shift
from map_ex_hub import INK, STREET, lantern, lay, lit, paint, rows_of, stall, standing
from room_kit import Image
from town_kit import ASPHALT, PAINT

W, H = 1504, 1056
DESERT_X, HUB_X, CITY_Y = 176, 1296, 612
BACK = 276                      # the foot of the buildings along the back
ROAD = 32                       # half of one
APRON = (212, 334, 1176, 540)
RUNWAY = (188, 696, 1236, 764)
WALK, PROMENADE = (590, 634), (818, 858)
COAST = 924
TAXIWAYS = (416, 1008)
## the planes' left top corners, 166 x 99 each, and an empty stand
RED, BLUE, FREE = (628, 392), (332, 392), (924, 392)
YELLOW = (236, 190, 74, 255)
NAVY, WHITE, PALE, GREY, SHADE = (44, 40, 88, 255), (246, 247, 252, 255), (214, 220, 236, 255), (182, 188, 208, 255), (142, 150, 178, 255)
SKY, BLUES, DARK = (134, 198, 246, 255), (92, 160, 226, 255), (50, 52, 84, 255)


def concrete():
    """Pale grey, with hardly a joint to be seen."""
    im = Image.new("RGBA", (64, 64), (184, 189, 197, 255))
    rng = np.random.default_rng(4)
    for _ in range(40):
        im.putpixel((int(rng.integers(1, 63)), int(rng.integers(1, 63))), (176, 181, 190, 255))
    d = ImageDraw.Draw(im)
    d.line((0, 0, 63, 0), fill=(174, 179, 188, 255))
    d.line((0, 0, 0, 63), fill=(174, 179, 188, 255))
    return im


def hangar(wide, tall, inside):
    """A round roof and two big sliding doors, half open."""
    im = Image.new("RGBA", (wide, tall))
    d = ImageDraw.Draw(im)
    eaves, last = 40, wide - 1
    d.ellipse((0, 0, last, eaves * 2), fill=NAVY)
    d.rectangle((0, eaves, last, tall - 1), fill=NAVY)
    d.ellipse((1, 1, last - 1, eaves * 2 - 1), fill=WHITE)
    d.rectangle((1, eaves, last - 1, tall - 2), fill=PALE)
    d.ellipse((6, 7, last - 6, eaves * 2 - 1), fill=NAVY)
    d.ellipse((7, 8, last - 7, eaves * 2 - 2), fill=SKY)
    arch = Image.new("L", im.size)
    ImageDraw.Draw(arch).ellipse((7, 8, last - 7, eaves * 2 - 2), fill=255)
    ribs = Image.new("RGBA", im.size)
    r = ImageDraw.Draw(ribs)
    for x in range(wide // 2 % 10, wide, 10):
        r.line((x, 0, x, eaves), fill=BLUES)
    r.rectangle((0, eaves - 7, wide, eaves), fill=BLUES)
    im.paste(ribs, (0, 0), Image.composite(ribs.getchannel("A"), Image.new("L", im.size), arch))
    x0, x1, top = 13, last - 13, eaves
    d.rectangle((1, top, last - 1, tall - 2), fill=PALE)
    d.rectangle((0, top - 3, last, top + 3), fill=NAVY)
    d.rectangle((1, top - 2, last - 1, top + 2), fill=WHITE)
    d.rectangle((1, tall - 6, last - 1, tall - 2), fill=SHADE)
    d.rectangle((x0 - 1, top + 4, x1 + 1, tall - 2), fill=NAVY)
    d.rectangle((x0, top + 4, x1, tall - 2), fill=DARK)
    d.rectangle((x0, tall - 10, x1, tall - 2), fill=(84, 88, 120, 255))
    inside(d, (x0 + x1) // 2, tall - 4)
    leaf = (x1 - x0) // 4
    for a in (x0, x1 - leaf):
        d.rectangle((a, top + 4, a + leaf, tall - 2), fill=GREY, outline=NAVY)
        for x in range(a + 6, a + leaf - 2, 6):
            d.line((x, top + 6, x, tall - 4), fill=SHADE)
        d.rectangle((a + 4, top + 9, a + leaf - 4, top + 15), fill=SKY, outline=NAVY)
    return im


def deckchairs(d, x, foot):
    for k, c in enumerate(((226, 84, 76, 255), (250, 204, 84, 255), (96, 176, 226, 255))):
        for row in range(2):
            u, v = x - 21 + k * 15, foot - 3 - row * 11
            d.polygon([(u, v - 10), (u + 4, v - 10), (u + 10, v - 2), (u + 6, v - 2)], fill=c, outline=INK)
            d.line((u + 9, v - 7, u + 1, v), fill=(226, 190, 140, 255))


def blanket(d, x, foot):
    """Something the shape of a plane, asleep."""
    d.polygon([(x - 32, foot - 3), (x - 29, foot - 14), (x - 14, foot - 19), (x + 12, foot - 18), (x + 21, foot - 30), (x + 27, foot - 30), (x + 31, foot - 3)], fill=(206, 96, 96, 255), outline=INK)
    for k in range(-24, 28, 8):
        d.line((x + k, foot - 12, x + k - 2, foot - 4), fill=(170, 70, 80, 255))
    for k in range(-26, 30, 12):
        d.rectangle((x + k, foot - 10, x + k + 2, foot - 8), fill=(250, 224, 160, 255))


def tower():
    """A glass room on a tall white leg."""
    im = Image.new("RGBA", (54, 136))
    d = ImageDraw.Draw(im)
    d.line((27, 2, 27, 20), fill=NAVY, width=3)
    d.ellipse((24, 0, 30, 6), fill=(226, 74, 66, 255), outline=NAVY)
    d.rectangle((16, 50, 38, 118), fill=WHITE, outline=NAVY)
    d.rectangle((31, 51, 37, 117), fill=PALE)
    for y in (60, 78):
        d.rectangle((17, y, 37, y + 7), fill=(226, 84, 76, 255))
        d.rectangle((31, y, 37, y + 7), fill=(190, 60, 64, 255))
    d.rectangle((8, 106, 46, 135), fill=PALE, outline=NAVY)
    d.rectangle((9, 107, 45, 110), fill=WHITE)
    d.rectangle((9, 130, 45, 134), fill=SHADE)
    d.rectangle((19, 113, 35, 134), fill=WHITE, outline=NAVY)
    d.rectangle((21, 115, 33, 134), fill=(60, 176, 224, 255), outline=NAVY)
    d.line((27, 116, 27, 133), fill=NAVY)
    d.polygon([(3, 26), (51, 26), (43, 48), (11, 48)], fill=(72, 180, 230, 255), outline=NAVY)
    d.polygon([(8, 28), (18, 28), (19, 38), (11, 38)], fill=(156, 220, 246, 255))
    for a, b in ((19, 21), (35, 33)):
        d.line((a, 27, b, 47), fill=NAVY)
    d.rectangle((9, 47, 45, 52), fill=WHITE, outline=NAVY)
    d.rectangle((0, 18, 53, 26), fill=WHITE, outline=NAVY)
    d.line((1, 25, 52, 25), fill=SHADE)
    return im


def shining(im, box):
    """The glass of a drawn picture, lit."""
    px, out = np.asarray(im).astype(int), np.zeros((im.height, im.width, 4), dtype=np.uint8)
    out[(px[:, :, 2] > px[:, :, 0] + 70) & (px[:, :, 2] > 200)] = (255, 232, 156, 255)
    keep = np.zeros((im.height, im.width), dtype=bool)
    keep[box[1]:box[3], box[0]:box[2]] = True
    out[~keep] = 0
    return Image.fromarray(out)


def apron_marks(t):
    d = ImageDraw.Draw(t.ground)
    line = 520
    d.rectangle((TAXIWAYS[0], line, FREE[0] + 84, line + 2), fill=YELLOW)
    for x in TAXIWAYS:
        d.rectangle((x - 1, line, x + 1, RUNWAY[1] - 6), fill=YELLOW)
        d.rectangle((x - 22, RUNWAY[1] - 12, x + 22, RUNWAY[1] - 10), fill=YELLOW)
    for x, y in (RED, BLUE, FREE):
        x0, y0, x1, y1 = x - 14, y - 12, x + 180, y + 110
        for u, v, a, b in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
            d.rectangle((min(u, u + a * 18), v, max(u, u + a * 18), v + 1), fill=PAINT)
            d.rectangle((u, min(v, v + b * 18), u + 1, max(v, v + b * 18)), fill=PAINT)
        d.rectangle((x + 83, y + 100, x + 85, line), fill=YELLOW)


def runway(t, strip):
    px = np.array(t.ground)
    px[strip] = ASPHALT
    px[strip & ~(shift(strip, 0, 5) & shift(strip, 0, -5))] = PAINT
    px[strip & ~(shift(strip, 0, 3) & shift(strip, 0, -3))] = ASPHALT
    px[rocks.edge_of(strip)] = (64, 70, 80, 255)
    t.ground = Image.fromarray(px)
    d = ImageDraw.Draw(t.ground)
    x0, y0, x1, y1 = RUNWAY
    middle = (y0 + y1) // 2
    for x in range(x0 + 118, x1 - 120, 48):
        d.rectangle((x, middle - 1, x + 24, middle + 1), fill=PAINT)
    for side in (x0 + 12, x1 - 46):
        for y in range(y0 + 10, y1 - 10, 8):
            d.rectangle((side, y, side + 34, y + 3), fill=PAINT)
    for side in (x0 + 74, x1 - 98):
        for y in (middle - 17, middle + 12):
            d.rectangle((side, y, side + 24, y + 5), fill=PAINT)


def runway_lights(t):
    x0, y0, x1, y1 = RUNWAY
    for x in range(x0 + 8, x1, 88):
        for y in (y0 - 4, y1 + 10):
            if min(abs(x - u) for u in TAXIWAYS) < 40 and y < y0:
                continue
            light, glow = Image.new("RGBA", (6, 8)), Image.new("RGBA", (6, 8))
            d = ImageDraw.Draw(light)
            d.rectangle((1, 5, 4, 7), fill=(90, 96, 110, 255))
            d.rectangle((0, 0, 5, 5), fill=(120, 206, 246, 255), outline=INK)
            ImageDraw.Draw(glow).rectangle((1, 1, 4, 4), fill=(160, 230, 255, 255))
            t.build(light, x, y, depth=5, inset=1, glow=glow)


def windsock(t, x, base):
    im = Image.new("RGBA", (36, 46))
    d = ImageDraw.Draw(im)
    d.rectangle((1, 2, 3, 45), fill=(226, 230, 240, 255), outline=INK)
    for k in range(5):
        x0, h = 4 + k * 6, 6 - k * 2 // 3
        d.polygon([(x0, 9 - h + k), (x0 + 6, 9 - h + 1 + k), (x0 + 6, 9 + h - 1 + k), (x0, 9 + h + k)], fill=(226, 74, 66, 255) if k % 2 == 0 else (252, 248, 240, 255), outline=INK)
    t.build(im, x, base, depth=7, inset=14)
    t.take(x - 20, base - 44, x + 20, base + 4)


def airfield():
    t = City("EX_Airfield", W // 16, H // 16, seed=53)
    t.spawn = (HUB_X, 100)
    t.start()
    t.open = []
    ys, xs = np.indices((H, W))
    coast = COAST + np.round(5 * np.sin(xs / 90) + 3 * np.sin(xs / 37 + 1))
    left = 34 + np.round(5 * np.sin(ys / 70))
    corner = (xs < 190) & (ys > 770) & (((190 - xs) / 160) ** 2 + ((ys - 770) / 158) ** 2 > 1)
    land = (ys < coast) & (xs > left) & ~corner
    t.where.update(land=land)
    isl.sea(t)
    t.fill("grass", 0, 0, W, H, picture_of(land))
    inland = land.copy()
    for k in (9, 18, 27):
        inland &= shift(land, 0, -k) & (shift(land, k, 0) | (xs < k)) & (shift(land, k, -k) | (xs < k))
    beach = land & ~inland
    paint(t, beach, isl.SAND, rim=(196, 170, 112, 255), light=(246, 230, 182, 255))
    apron = t.drawing(("box", *APRON), *[("box", x - 26, APRON[3] - 4, x + 26, RUNWAY[1] + 2) for x in TAXIWAYS])
    strip = t.drawing(("box", *RUNWAY))
    paths = t.drawing(("box", DESERT_X - ROAD, -2, DESERT_X + ROAD, APRON[1]), ("box", HUB_X - ROAD, -2, HUB_X + ROAD, PROMENADE[1]), ("box", DESERT_X - ROAD, BACK - 2, HUB_X + ROAD, APRON[1]),
                      ("box", HUB_X - ROAD, CITY_Y - ROAD, W + 2, CITY_Y + ROAD), ("box", APRON[0], WALK[0], HUB_X, WALK[1]), ("box", 212, PROMENADE[0], HUB_X + ROAD, PROMENADE[1])) & land
    lay(t, paths, STREET)
    paint(t, apron & ~paths, concrete(), rim=(104, 110, 124, 255), light=(214, 218, 226, 255))
    d = ImageDraw.Draw(t.ground)
    runway(t, strip)
    apron_marks(t)
    for x in TAXIWAYS:              # where the walk crosses
        t.ground.paste((184, 189, 197, 255), (x - 26, WALK[0] - 1, x + 27, WALK[1] + 2))
        for y in range(WALK[0] + 2, WALK[1] - 4, 10):
            d = ImageDraw.Draw(t.ground)
            d.rectangle((x - 24, y, x + 24, y + 4), fill=PAINT)
    t.paths = paths | apron | strip
    t.grass = inland & ~t.paths
    t.hard_later = t.paths
    t.phone = {"path": paths, "land": land, "sand": beach, "slab": apron | strip, "wet": ~land, "green": t.grass}
    buildings(t)
    on_the_apron(t)
    ways_out(t)
    beside_the_runway(t)
    by_the_sea(t)
    runway_lights(t)
    woods(t)
    shut = ~land | (ys > coast - 10) | (xs < 48) | (ys < BACK - 30) | (xs > HUB_X + ROAD + 24)
    for x0, y0, x1, y1 in t.open:
        shut[max(0, round(y0)):round(y1), max(0, round(x0)):round(x1)] = False
    t.block(picture_of(shut), 8)
    t.fishing.append(("Fish_Down", 740, COAST - 18, 1000, 22))
    marks(t)
    return t


def put(t, im, x, glow):
    t.ground.alpha_composite(Image.new("RGBA", (im.width - 4, 6), (40, 32, 64, 80)), (round(x - im.width / 2) + 4, BACK - 3))
    t.build(im, x, BACK, depth=round(im.height * 0.6), inset=2, glow=glow)
    t.take(x - im.width / 2 - 4, BACK - im.height - 2, x + im.width / 2 + 4, BACK + 6)


def buildings(t):
    for x, inside, name, words in ((310, deckchairs, "Hangar_1", "Hangar one. It's full of deckchairs."),
                                   (474, blanket, "Hangar_2", "Hangar two. There's a plane in there under a very big blanket. It's snoring. That's probably a person.")):
        im = hangar(148, 98, inside)
        put(t, im, x, shining(im, (0, 46, 148, 98)))
        t.read(name, words, x, BACK - 2, 70)
    terminal = drawn("208_stations", 4, 212, colours=48)
    put(t, terminal, 694, shining(terminal, (0, terminal.height * 2 // 5, 212, terminal.height)))
    t.read("Terminal", "The terminal. There's one gate, one desk and one chair, and somebody's asleep in the chair.", 694, BACK - 2, 60)
    leg = tower()
    put(t, leg, 856, shining(leg, (0, 26, 54, 50)))
    t.light(856, BACK - 96, 1.6, 0.6)
    t.read("Tower", "The control tower. A voice is coming out of it. \"I can SEE you, Orville. I'm waving. Look up.\"", 856, BACK - 2, 40)
    lit(t, "35_warehouses", 2, 116, 980, BACK, "113_night_warehouses")
    t.read("Hangar_3", "Hangar three. \"LOST LUGGAGE\". It's stacked to the roof, and most of it is umbrellas.", 980, BACK - 2, 60)
    for x in (226, 392, 566, 812, 906, 1060, 1180):
        lantern(t, x, BACK + 6)


def on_the_apron(t):
    for sheet, n, wide, x, base, depth in (
            ("199_luggage", 1, 14, 1086, 272, 6), ("199_luggage", 2, 14, 1104, 274, 6), ("199_luggage", 5, 14, 1122, 271, 6), ("199_luggage", 4, 13, 1139, 274, 6),
            ("237_industry", 1, 40, 242, 400, 14), ("35_warehouses", 7, 26, 242, 434, 10), ("35_warehouses", 7, 26, 242, 464, 10),
            ("237_industry", 6, 50, 1142, 470, 16), ("237_industry", 6, 50, 1142, 508, 16), ("237_industry", 7, 24, 1142, 400, 10),
            ("238_station_front", 6, 28, 860, 372, 8), ("238_station_front", 6, 28, 892, 372, 8)):
        t.thing(drawn(sheet, n, wide), x, base, depth=depth)
    t.read("Luggage", "A pile of suitcases. The one at the bottom has a label. \"FRAGILE. SORRY.\"", 1112, 272, 64)
    t.read("Fuel", "A big round tank. \"FUEL OR SOUP\". One of the words will have to be crossed out one day.", 242, 398, 40)
    for x, y in (RED, BLUE):
        t.take(x - 14, y - 12, x + 180, y + 120)
        for box in ((3, 47, 160, 14), (56, 59, 37, 20), (70, 75, 30, 22), (30, 59, 4, 20), (47, 59, 4, 20), (33, 59, 15, 5)):
            t.solid(x + box[0], y + box[1], *box[2:])


def bench(t, x, base):
    t.thing(drawn("238_station_front", 3, 28), x, base, depth=8)


def beside_the_runway(t):
    stall(t, 1, 560, WALK[0] - 2, "Runway_Snacks", "Toffee apples and tea. \"PLEASE DO NOT FEED THE PILOTS\".")
    stall(t, 4, 764, WALK[0] - 2, "Lanterns", "Paper lanterns. They used to be the runway lights.")
    for x in (236, 336, 500, 824, 940, 1090, 1220):
        lantern(t, x, WALK[0] - 4)
    for x in (270, 310, 640, 684, 1090, 1130):
        bench(t, x, WALK[1] + 22)
    t.read("Spotters", "Plane spotters' benches. Somebody's scratched the score into one. \"PLANES 2. BIRDS 611.\"", 662, WALK[1] + 20, 76)
    windsock(t, 236, 684)


def ways_out(t):
    t.door("EX_Desert", DESERT_X, 8, "below", (60, 14))
    t.door("EX_Hub", HUB_X, 8, "below", (60, 14))
    t.door("EX_City", W - 8, CITY_Y, "left", (14, 60))
    t.open += [(DESERT_X - 28, 0, DESERT_X + 28, BACK), (HUB_X - 28, 0, HUB_X + 28, BACK), (HUB_X, CITY_Y - 28, W, CITY_Y + 28)]
    standing(t, drawn("279_ex_gates", 1, 84), None, HUB_X, 180, 32, None)
    for x in (-46, 46):
        lantern(t, HUB_X + x, 236)
        lantern(t, DESERT_X + x, 236)
        lantern(t, DESERT_X + x, 110)
    for x in (1400, 1470):
        for y in (CITY_Y - 40, CITY_Y + 88):
            t.plant("blossom", x, y)
    lantern(t, 1366, CITY_Y - 38)
    lantern(t, 1366, CITY_Y + 54)


def by_the_sea(t):
    lit(t, "207_towers", 1, 60, 128, 858)
    t.read("Lighthouse", "A lighthouse. It's switched off when a plane's coming, because the pilots keep following it.", 128, 856, 50)
    t.light(128, 780, 2.6, 0.7)
    base = PROMENADE[1] + 20
    for x in range(270, 1200, 180):
        bench(t, x, base)
        lantern(t, x + 90, base)
    stall(t, 5, 720 - 36, PROMENADE[0] - 2, "Goldeen", "\"WIN A GOLDEEN\". There's only one left. It's doing very well.")
    for x in range(224, 1330, 60):
        if t.free(x - 14, base - 12, x + 14, base + 10):
            t.plant("palm_mid", x, base + 12, keep=10)


def woods(t):
    leafy = ("round", "round_dark")
    rows_of(t, leafy, 84, 20, DESERT_X - 48, 110)
    rows_of(t, leafy, DESERT_X + 48, 20, HUB_X - 48, 140)
    rows_of(t, leafy, HUB_X + 52, 20, W - 4, CITY_Y - 74)
    rows_of(t, leafy, HUB_X + 52, CITY_Y + 124, W - 4, COAST - 40)
    rows_of(t, leafy, 88, 230, 130, 700, across=40)


def marks(t):
    for name, at in {"Plane_Arrival": (RED[0] + 40, RED[1] + 92), "Pilot": (RED[0] + 16, RED[1] + 94), "Pilot_2": (BLUE[0] + 16, BLUE[1] + 94), "Plane_Red": RED, "Plane_Blue": BLUE,
                     "Welcome": (668, 562), "Scott": (724, 612), "Lamp_Man": (1200, 676)}.items():
        t.marker(name, *at)
    spots = [(566, 300), (760, 304), (656, 302), (1160, 304), (888, 304), (1040, 306), (980, 306), (1000, 360), (610, 304), (300, 360),
             (1008, 440), (1108, 398), (520, 440), (840, 440), (280, 500), (500, 608), (270, 670), (812, 606), (940, 670), (610, 672),
             (768, 672), (1110, 672), (330, 306), (HUB_X, 306), (1240, 306), (DESERT_X, 220), (HUB_X, 480), (HUB_X, 560), (330, 836), (440, 836),
             (560, 836), (820, 836), (930, 880), (1040, 836), (1180, 836), (HUB_X, 730)]
    for i, at in enumerate(spots, 1):
        t.marker("Spot_%d" % i, *at)


MAPS = {"EX_Airfield": airfield}
