"""Goldridge outdoors: a gold town that climbs a mountain from the sea to the mine, the aquarium's ledge above it and
the lookout on top.

The harbour town is five streets, each on its own shelf of the mountain and each a little shorter than the one below.
Stairs join them, one stream falls past all of them into the sea, the train stops half-way up, and the cable car
leaves from the top street. Everything above that is mountain.
"""
import math

import numpy as np
from PIL import ImageDraw

import map_southern_island as isl
import rocks
from drawn import things
from city_kit import City, PAVING, curve, drawn, flip, noise, picture_of, quay_wall, shift, slabs
from map_silver_lake import span
from room_kit import PROJECT, Image
from town_kit import flower, recolour

INK = (52, 40, 48, 255)
STAIR = 97


def contour(cx, half, base, drop, bend, seed, close=0):
    """The front edge of a shelf: furthest out in the middle, drawing back to the sides like a line on a map of a hill.
    close: how sharply its two ends turn uphill, for a shelf narrower than the map."""
    def y(x):
        u = abs(x - cx) / half
        return base - drop * u * u - close * max(0, u - 0.72) ** 2 * 10 + bend * math.sin(x / 118 + seed) + bend * 0.5 * math.sin(x / 47 + seed * 2)
    return y


def shelf(t, edge):
    """All ground north of an edge."""
    line = np.array([edge(x) for x in range(t.w)])
    return np.indices((t.h, t.w))[0] < line[None, :]


def band(t, edge, near, far, x0, x1):
    """A street along an edge, from `near` to `far` pixels behind it, with round ends."""
    pts = [(x, edge(x) - (near + far) / 2) for x in range(x0, x1 + 1, 6)]
    return t.drawing(("line", pts, far - near))


def pave(t, mask, tile=PAVING):
    px = np.array(t.ground)
    stone = np.array(t.pattern(tile, t.w, t.h))
    px[mask] = stone[mask]
    rim = rocks.edge_of(mask)
    px[rim] = (120, 122, 112, 255)
    t.ground = Image.fromarray(px)


def rail(t, edge, x0, x1, gaps, lift=4):
    """One unbroken railing that follows an edge, open where the stairs are."""
    whole = np.array(drawn("15_lookout", 2, 62))
    h = whole.shape[0]
    runs = [x for x in range(x0, x1 - 57, 57) if not any(a - 34 < x + 28 < b + 34 for a, b in gaps)]
    for x in runs:
        im = whole if x + 57 not in runs else whole[:, :57]      # the last one keeps its second post
        wide = im.shape[1]
        ys = [round(edge(x + k)) for k in range(wide)]
        low = min(ys)
        out = np.zeros((h + max(ys) - low, wide, 4), dtype=np.uint8)
        for k, y in enumerate(ys):
            out[y - low:y - low + h, k] = im[:, k]
        t.build(Image.fromarray(out), x + wide // 2, max(ys) - lift, depth=9, inset=0)


def stairs(t, edge, cx, tall):
    foot = round(edge(cx)) + tall + 3
    box = rocks.steps_up(t, cx, foot, STAIR)
    t.open.append((box[0], edge(cx) - 26, box[2], box[3] + 6))
    t.take(cx - 56, edge(cx) - 30, cx + 56, foot + 110)
    return foot


def fall(t, x, y0, y1, wide, foam=True):
    """Falling water from y0 to y1."""
    im = drawn("56_waterfalls", 2, wide + 6)
    im = im.crop((3, 0, wide + 3, im.height - 2))
    lip, body = im.crop((0, 0, wide, im.height // 3)), im.crop((0, im.height // 3, wide, im.height))
    x0, y = round(x - wide / 2), round(y0)
    while y < y1:
        part = lip if y == round(y0) else body
        t.ground.alpha_composite(part.crop((0, 0, wide, max(1, min(part.height, round(y1) - y)))), (x0, y))
        y += part.height
    for u in (x0 - 1, x0 + wide):
        t.ground.paste((50, 92, 156, 255), (u, round(y0), u + 1, round(y1)))
    if foam:
        foot = drawn("56_waterfalls", 3, round(wide * 1.34))
        foot = foot.crop((0, foot.height - round(wide * 0.36), foot.width, foot.height))
        t.ground.alpha_composite(foot, (round(x - foot.width / 2), round(y1 - foot.height * 0.45)))


def heather(t, *spots):
    """Low bushes: (x, y, 1 purple or 2 white or 3 green)."""
    for x, y, kind in spots:
        im = drawn("59_mountain_plants", {1: 8, 2: 10, 3: 12}[kind], {1: 34, 2: 30, 3: 24}[kind])
        if t.free(x - 18, y - im.height, x + 18, y):
            t.thing(im, x, y, depth=8)


def water(t, mask):
    """Still or running water let into the ground, with a bank."""
    t.fill("pond", 0, 0, t.w, t.h, picture_of(mask))
    px = np.array(t.ground)
    px[mask & ~shift(mask, 0, 6)] = (112, 84, 74, 255)
    px[mask & shift(mask, 0, 6) & ~shift(mask, 0, 8)] = (206, 236, 246, 255)
    px[rocks.edge_of(mask)] = (72, 58, 66, 255)
    t.ground = Image.fromarray(px)


def cable(t, points, cabins=()):
    """The car's rope over the pylons, and a cabin on it."""
    d = ImageDraw.Draw(t.over)
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        for off in (-7, 7):
            d.line((x0 + off, y0, x1 + off, y1), fill=INK, width=3)
            d.line((x0 + off, y0, x1 + off, y1), fill=(148, 150, 160, 255), width=1)
    for x, y in cabins:
        im = drawn("58_cable_car", 4, 44)
        t.over.alpha_composite(im, (round(x - 22), round(y)))


def lit(t, sheet, n, wide, cx, base):
    """A house whose windows shine at night. The panes are found on the full-size drawing, where they are still blue."""
    im, whole = drawn(sheet, n, wide), np.asarray(things(sheet)[n - 1]).astype(int)
    r, g, b, a = (whole[:, :, i] for i in range(4))
    glass = (a > 200) & (b >= r + 4) & (g >= r) & (b > 190)
    glass = np.asarray(picture_of(glass).resize(im.size, Image.BOX)) > 128
    glow = np.zeros(glass.shape + (4,), dtype=np.uint8)
    glow[glass] = (255, 224, 140, 255)
    t.ground.alpha_composite(Image.new("RGBA", (im.width, 9), (40, 32, 64, 80)), (round(cx - im.width / 2) + 5, base - 5))
    t.build(im, cx, base, depth=round(im.height * 0.62), inset=3, glow=Image.fromarray(glow))
    t.take(cx - im.width / 2 - 4, base - im.height - 2, cx + im.width / 2 + 4, base + 6)
    return im


def cards_sign():
    """Three cards on a little board: what the shop sells, without a word."""
    im = Image.new("RGBA", (44, 30))
    d = ImageDraw.Draw(im)
    for x, lift, c in ((2, 4, (70, 130, 216)), (26, 4, (214, 76, 70)), (13, 0, (240, 188, 62))):
        d.rounded_rectangle((x, lift, x + 16, lift + 24), 2, fill=(248, 246, 236, 255), outline=INK)
        d.rectangle((x + 3, lift + 3, x + 13, lift + 21), fill=c + (255,))
        d.rectangle((x + 4, lift + 5, x + 12, lift + 12), fill=(250, 244, 220, 255))
    return im


def pan_sign():
    im = drawn("16_inn_and_mine", 10, 34)
    return recolour(im, lambda c: (min(255, c[0] * 1.45 + 30), c[1] * 1.15 + 14, c[2] * 0.45))


def compass(t, cx, cy):
    """Brass and slate, set into the square."""
    d = ImageDraw.Draw(t.ground)
    for r, c in ((62, (72, 66, 78)), (60, (206, 166, 84)), (55, (72, 66, 78)), (54, (228, 214, 184)), (40, (72, 66, 78)), (39, (112, 152, 170))):
        d.ellipse((cx - r, cy - r * 0.74, cx + r, cy + r * 0.74), fill=c + (255,))
    for k in range(8):
        a = k * math.pi / 4
        long = 50 if k % 2 == 0 else 28
        tip = (cx + long * math.cos(a), cy + long * 0.74 * math.sin(a))
        for side, c in ((1, (244, 226, 170)), (-1, (176, 118, 48))):
            b = a + side * math.pi / 8
            d.polygon([(cx, cy), tip, (cx + 13 * math.cos(b), cy + 13 * 0.74 * math.sin(b))], fill=c + (255,), outline=INK)
    d.ellipse((cx - 5, cy - 4, cx + 5, cy + 4), fill=(206, 84, 62, 255), outline=INK)


def flowers(t, *beds):
    for x, y, kind in beds:
        for _ in range(8):
            u, v = x + round(t.rng.gauss(0, 24)), y + round(t.rng.gauss(0, 10))
            if t.green(u, v, u + 16, v + 16) and t.free(u, v, u + 16, v + 16):
                t.ground.alpha_composite(flower(kind), (u, v))
                t.take(u, v, u + 14, v + 14)


def firs(t, x0, y0, x1, y1, chance=1.0):
    t.grow(("teal_fir",), x0, y0, x1, y1, 60, 54, chance, keep=27, loose=12)


# -- the harbour town ----------------------------------------------------------------------------------
W, H, MID = 2240, 2464, 1120
TALL = rocks.STEP * 2
QUAY = 2068
EDGES = [contour(MID, 1120, *e) for e in ((1772, 150, 7, 1.0), (1476, 170, 8, 2.1), (1180, 190, 8, 0.4), (884, 210, 8, 3.0))]
RANGE = [(250, 1990), (250, 1960), (420, 1880), (560, 1800)]          # how far each street goes
STAIRS = [(760, 1400), (1080, 1540), (720, 1500), (1100,)]
PEAKS = [contour(MID, 1120, 580, 200, 12, 1.4), contour(1120, 1500, 384, 180, 12, 0.3), contour(900, 720, 256, 60, 12, 2.0, 600), contour(880, 420, 130, 30, 10, 0.9, 500)]
STREAM = 1700


def houses(t, level, *row):
    """Houses along a street, each standing back from its edge: (where, which)."""
    for x, n in row:
        lit(t, "53_old_town_houses", n, 106, x, round(EDGES[level](x)) - 88)


def harbour():
    t = City("Goldridge_Harbour", W // 16, H // 16, seed=73)
    t.spawn = (MID, 1930)
    t.start()
    w, t.open = t.where, []
    tops = [shelf(t, e) for e in EDGES] + [shelf(t, p) for p in PEAKS]
    low = t.drawing(("box", 330, 1700, 1910, QUAY))
    w.update(high=tops[0], low=low, land=tops[0] | low | shift(tops[0], 0, TALL), islets=np.zeros_like(low))
    isl.sea(t)
    t.fill("grass", 0, 0, W, H, picture_of(tops[0]))
    streets = np.zeros_like(low)
    for level, (a, b) in enumerate(RANGE):
        streets |= band(t, EDGES[level], 12, 86, a, b)
        for x in STAIRS[level]:
            y = EDGES[level](x)
            under = y + TALL
            to = QUAY - 40 if level == 0 else EDGES[level - 1](x) - 50
            streets |= t.drawing(("box", x - 27, y - 40, x + 27, y), ("box", x - 27, under, x + 27, to)) & (tops[level - 1] if level else low)
    # the station's platform and the way up to the mine and the cable car
    streets |= t.drawing(("box", 190, 1290, 700, 1480)) & shift(tops[1], 0, -14)
    for x, y in ((800, 660), (1420, 664)):
        streets |= t.drawing(("box", x - 24, y - 6, x + 24, EDGES[3](x) - 40))
    pave(t, streets & tops[0])
    pave(t, low & ~tops[0], recolour(slabs(t.rng), lambda c: (c[0] * 1.05, c[1] * 1.06, c[2] * 0.9)))
    w["low_face"] = quay_wall(t, low & ~tops[0], 26, tops[0])
    faces = np.zeros_like(low)
    for i, m in enumerate(tops):        # the two highest are bare rock
        faces |= rocks.raise_rock(t, m, TALL, paint_top=i > 5) & ~m
    # the stream, and every fall it makes on the way down
    ys = np.arange(H)
    run = np.array([STREAM + 9 * math.sin(y / 70) for y in ys])
    line = np.abs(np.indices((H, W))[1] - run[:, None]) < 25
    water(t, line & tops[0] & ~faces & (np.indices((H, W))[0] < EDGES[0](STREAM)))
    for e in PEAKS[1::-1] + EDGES[::-1]:
        y = round(e(STREAM))
        fall(t, run[y], y - 3, y + TALL + 2, 54)
    t.stream = line & tops[0]
    t.take(STREAM - 44, 0, STREAM + 44, 1900)
    t.shelves = tops
    t.phone = {"steps": tops, "path": streets, "slab": low & ~tops[0], "wet": line & tops[0], "land": w["land"]}
    t.face = faces
    t.grass = tops[0] & ~streets & ~faces & ~line & ~tops[6]
    for level, xs in enumerate(STAIRS):
        for x in xs:
            stairs(t, EDGES[level], x, TALL)
    for level in range(1, 4):       # over the stream
        im = drawn("37_bridges", 1, 88)
        y = round(EDGES[level](STREAM)) - 76
        t.ground.alpha_composite(im, (round(run[y] - 44), y))
        t.open.append((STREAM - 44, y + 12, STREAM + 44, y + im.height - 14))
    y = round(EDGES[0](STREAM)) - 76
    im = drawn("37_bridges", 1, 88)
    t.ground.alpha_composite(im, (round(run[y] - 44), y))
    t.open.append((STREAM - 44, y + 12, STREAM + 44, y + im.height - 14))
    station(t)
    for level, (a, b) in enumerate(RANGE):
        rail(t, EDGES[level], a, b, [(x - 30, x + 30) for x in STAIRS[level]] + [(STREAM - 26, STREAM + 26)])
    # first street: the shop and the inn, side by side in the middle
    for n, x, sign, room, down in ((2, 940, pan_sign(), "Goldridge_Inn", 60), (1, 1190, cards_sign(), "Goldridge_Card_Shop", 44)):
        base = round(EDGES[0](x)) - 88
        im = lit(t, "54_old_town_shops", n, 130, x, base)
        t.over.alpha_composite(sign, (x - sign.width // 2, base - im.height + down))
        t.door(room, x, base - 6, "below")
        for side in (-1, 1):
            t.street_lamp(x + side * 80, base + 12)
    houses(t, 0, (320, 4 - 1), (450, 1), (580, 6), (1830, 5), (1944, 1))
    lit(t, "54_old_town_shops", 5, 146, 1610, round(EDGES[0](1610)) - 88)
    houses(t, 1, (790, 2), (920, 5), (1210, 1), (1330, 3), (1440, 6), (1800, 2), (1920, 5))
    houses(t, 2, (500, 5), (620, 1), (840, 6), (960, 2), (1220, 3), (1390, 5), (1800, 1))
    lit(t, "54_old_town_shops", 4, 128, 1090, round(EDGES[2](1090)) - 88)
    houses(t, 3, (620, 3), (950, 1), (1250, 2))
    top_street(t)
    quay(t)
    street_things(t)
    for x0, y0, x1, y1 in ((20, 60, W - 20, 560), (20, 620, 540, 900), (1840, 600, W - 20, 900), (20, 900, 400, 1230), (1900, 900, W - 20, 1240), (20, 1370, 220, 1660), (2000, 1280, W - 20, 1700), (1240, 600, 1640, 700)):
        firs(t, x0, y0, x1, y1)
    flowers(t, (700, 1640, 3), (1330, 1650, 5), (1060, 1330, 1), (1580, 1340, 3), (1330, 1030, 5), (760, 1010, 1), (1100, 730, 5), (1880, 1350, 1))
    walls(t)
    marks(t)
    return t


def station(t):
    """In from the west along the mountain, and no further than the buffers. The train is at the platform."""
    bar, stop = drawn("57_mine_inside", 1, 60), drawn("57_mine_inside", 8, 60)
    y = 1252
    t.ground.paste((150, 142, 134, 255), (0, y - 4, 690, y + bar.height + 6))
    d = ImageDraw.Draw(t.ground)
    for v in (y - 5, y + bar.height + 6):
        d.line((0, v, 690, v), fill=(112, 106, 100, 255))
    for x in range(0, 630, 52):
        t.ground.alpha_composite(bar.crop((4, 0, 56, bar.height)), (x, y))
    t.ground.alpha_composite(stop, (632, y))
    x = 180
    for n in (4, 2, 1):
        car = drawn("46_train", n, 148)
        t.over.alpha_composite(car, (x, y + 28 - car.height))
        x += 147
    t.solid(0, y - 26, 700, 56)
    t.take(0, y - 60, 700, y + 82)
    t.where["track"] = t.drawing(("box", 0, y - 30, 690, y + 36))
    t.door("Port_Silver_Station", 420, y + 40, "below", (54, 16))
    t.build(drawn("15_lookout", 4, 40), 290, 1312, depth=10)
    t.build(drawn("31_city_street", 4, 15), 326, 1312, depth=8)
    t.read("Platform", "\"PORT SILVER. 4 hours. Please stand behind the line. The other side of the line is a cliff.\"", 560, 1296, 60)
    for u in (240, 370, 500, 630):
        t.street_lamp(u, 1312)


def top_street(t):
    """The mine on the left, the cable car on the right."""
    mine = drawn("2_goldridge", 8, 128)
    base = 662
    t.build(mine, 800, base, depth=60, inset=4)
    t.take(730, 540, 870, 720)
    t.door("Goldridge_Mine", 800, base - 6, "below", (34, 14))
    for x, n in ((890, 5), (930, 5), (970, 5)):
        t.build(drawn("16_inn_and_mine", n, 36), x, base + 14, depth=14)
    t.take(868, 610, 992, 684)
    t.read("Minecarts", "Three old minecarts, full to the top with gold. A little sign says \"IT'S PAINT. SORRY.\"", 930, base + 10, 110)
    base = 668
    cable(t, [(1420, base - 92), (1530, 330), (1610, -10)], ((1575, 150),))
    pylon = drawn("58_cable_car", 2, 66)
    t.build(pylon, 1530, 330 + pylon.height - 8, depth=16)
    t.take(1480, 320, 1580, 440)
    t.take(1440, 420, 1510, 520)
    t.take(1530, 0, 1640, 320)
    lit(t, "58_cable_car", 1, 136, 1420, base)
    for side in (-1, 1):
        t.street_lamp(1420 + side * 84, base + 12)


def quay(t):
    """The square with the compass, two fish stalls, and the pier."""
    compass(t, MID, 1990)
    t.read("Compass", "It's a compass set into the stone. North is up the stairs. So is everything else.", MID, 1975, 60)
    for x, name, words in ((520, "Stalls", "\"GOLDRIDGE FISH. If it's still moving, it's not for sale.\""), (1580, "Stalls_2", "\"ROPE, BUCKETS, HATS. Also fish. Everybody here sells fish.\"")):
        lit(t, "54_old_town_shops", 3, 116, x, 1964)
        t.read(name, words, x, 1960, 80)
    for x, n, wide in ((640, 6, 36), (1690, 7, 34)):
        t.thing(drawn("35_warehouses", n, wide), x, 1962)
    for x in (400, 640, 900, 1010, 1230, 1500, 1720, 1860):
        t.thing(drawn("09_harbour_boats", 7, 15), x, QUAY - 8, depth=8)
    for x in (450, 720, 960, 1280, 1480, 1800):
        t.street_lamp(x, QUAY - 10)
    for x in (820, 1420):
        t.thing(drawn("15_lookout", 4, 40), x, QUAY - 12, depth=10)
    y0, y1 = QUAY - 8, 2352
    pier = span(6, 70, y1 - y0)
    t.ground.alpha_composite(pier, (MID - 35, y0))
    t.open.append((MID - 22, y0 - 6, MID + 22, y1 - 26))
    t.fishing.append(("Fish_Down", MID, y1 - 34, 56, 28))
    t.fishing.append(("Fish_Down_2", 600, QUAY - 20, 380, 30))
    train = PROJECT + "/Image_Assets/Map_Objects/Train/"
    gallop = Image.open(train + "Sea_Gallop.webp").convert("RGBA")
    x, base = MID + 35 + 8 + gallop.width // 2, 2330
    t.boat(gallop, x, base)
    t.extra["Boats/Moored"][2].alpha_composite(Image.open(train + "Sea_Gallop_Open_Lights.webp").convert("RGBA"), (x - gallop.width // 2, base - gallop.height))
    for n, x, wide in ((1, 430, 66), (3, 560, 96), (2, 720, 104), (1, 1700, 66), (3, 1820, 96)):
        im = drawn("09_harbour_boats", n, wide)
        t.boat(im, x, QUAY + 30 + im.height)


def street_things(t):
    """Lamps along every street, benches with a view, washing and the notice board."""
    for level, (a, b) in enumerate(RANGE):
        for x in range(a + 40, b, 190):
            y = round(EDGES[level](x)) - 74
            x = next((v for k in range(0, 72, 6) for v in (x + k, x - k) if t.free(v - 34, round(EDGES[level](v)) - 130, v + 34, round(EDGES[level](v)) - 70)), None)
            if x and abs(x - STREAM) > 60 and not (level == 1 and x < 700):
                y = round(EDGES[level](x)) - 74
                t.street_lamp(x, y)
    for level, x, name, words in ((3, 1290, "Cable_Bench", "There's a brass plate on the bench. \"For Arthur, who said he'd just sit down for a minute.\""),
                                  (2, 1120, "Terrace_Bench", "It's a good bench. You can see the whole harbour, and somebody's washing."),
                                  (0, 1070, "Inn_Bench", "Somebody's scratched \"REGISTERED TO DEREK\" into the bench. Underneath it says \"NOT ANY MORE\".")):
        y = round(EDGES[level](x)) - 24 if level else round(EDGES[0](x)) - 78
        t.thing(drawn("15_lookout", 4, 40), x, y, depth=10)
        t.read(name, words, x, y - 36, 60, 64)
    x = 940
    y = round(EDGES[3](x)) - 22
    t.read("Deck", "You can see all the way down to the sea from here. You can also see how many stairs there are.", x, y - 24, 90)
    t.thing(drawn("47_laundry_and_lobby", 6, 42), 1310, round(EDGES[0](1310)) - 84, depth=10)
    heather(t, *[(x, round(EDGES[level](x)) - up, k) for level, x, up, k in ((0, 700, 100, 1), (0, 1420, 104, 1), (0, 1460, 98, 3), (1, 1040, 104, 1), (1, 1080, 96, 2), (1, 1610, 100, 1), (2, 740, 110, 1), (2, 1500, 104, 1), (2, 1540, 98, 2),
                                                                              (3, 1110, 110, 1), (3, 1160, 104, 3), (3, 520, 100, 1), (3, 1560, 110, 1), (2, 1890, 100, 1), (0, 240, 100, 1), (0, 2040, 90, 1))])


def marks(t):
    front = lambda level, x, up=46: (x, round(EDGES[level](x)) - up)
    for name, at in {"Train_Arrival": (420, 1340), "Boat_Arrival": (MID, 2230), "Boat_Captain": (MID + 56, 2036), "Welcome": (MID, 1912), "Cable_Arrival": (1420, 716), "Cable_Operator": (1470, 684),
                     "Notice_Board": front(0, 1310, 72), "Shop_Queue_1": front(0, 1212, 74), "Shop_Queue_2": front(0, 1236, 66), "Shop_Queue_3": front(0, 1260, 58), "Shop_Queue_4": front(0, 1284, 48),
                     "View_Player": front(1, 1300, 40), "View_Olly": front(1, 1268, 46), "View_Ellie": front(1, 1332, 48), "View_Alexander": front(1, 1364, 40), "Fishing_Olly": (MID - 6, 2300)}.items():
        t.marker(name, *at)
    spots = [front(3, 700), front(3, 860), front(3, 1190), front(3, 1560), front(2, 480), front(2, 660), front(2, 1010), front(2, 1300), front(2, 1790), front(1, 720), front(1, 880),
             front(1, 1160), front(1, 1500), front(1, 1800), front(1, 1910), (520, 1346), front(0, 380), front(0, 620), front(0, 840), front(0, 1480), (440, 1990), (780, 1990), (1300, 1960), (1800, 1990)]
    for i, at in enumerate(spots, 1):
        t.marker("Spot_%d" % i, *at)
    t.person("MR.DEBUG", 1190, 1930)


def walls(t):
    w = t.where
    ground = w["low"] | t.shelves[0]
    shut = ~ground | t.face | t.stream | t.shelves[4]
    for m in t.shelves[:4]:
        shut |= m & ~(shift(m, 0, -8))
    shut |= w["low"] & ~t.shelves[0] & ~(shift(w["low"], 6, 0) & shift(w["low"], -6, 0) & shift(w["low"], 0, -8))
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)


# -- the aquarium's ledge ------------------------------------------------------------------------------
def cliff():
    cw, ch_ = 1600, 1200
    t = City("Goldridge_Cliff", cw // 16, ch_ // 16, seed=31)
    t.start()
    t.spawn = (780, 800)
    w, t.open = t.where, []
    edge, under = contour(780, 800, 1010, 120, 9, 0.7), contour(780, 800, 1140, 60, 9, 2.0)
    wall, peak = contour(780, 800, 306, 90, 12, 1.1), contour(680, 760, 118, 40, 10, 2.3, 500)
    sheer = rocks.STEP * 6
    top, lower, back, summit = (shelf(t, e) for e in (edge, under, wall, peak))
    t.fill("grass", 0, 0, cw, ch_)
    walk = band(t, edge, 14, 84, 210, 1310)
    streets = (t.drawing(("box", 250, 640, 1310, 740), ("box", 690, 640, 870, 960), ("round", 610, 770, 950, 1010)) | walk) & shift(top, 0, -14)
    pave(t, streets)
    faces = np.zeros_like(top)
    for m, tall in ((lower, TALL), (top, TALL), (back, sheer), (summit, TALL)):
        faces |= rocks.raise_rock(t, m, tall, paint_top=m is summit) & ~m
    t.phone = {"steps": [lower, top, back, summit], "path": streets}
    # the river comes over the wall, into a pool, and goes on over the edge
    x = 1410
    foot = round(wall(x)) + sheer
    pool = rocks.rough_shape(t, [(x + 112 * math.cos(a), foot + 66 + 76 * math.sin(a)) for a in np.linspace(0, 6.28, 18)], 0.3, 8, 3)
    out = t.drawing(("line", [(x, foot + 100), (x + 22, 700), (x - 6, 860), (x, 1200)], 46)) & (np.indices((ch_, cw))[0] > foot + 60)
    above = t.drawing(("box", x - 56, 0, x + 56, round(wall(x)) + 2)) & ~faces
    water(t, pool | (out & (top | lower) & ~faces) | above)
    fall(t, x, wall(x) - 4, foot + 34, 116)
    for e in (edge, under):
        fall(t, x - 3, e(x) - 3, e(x) + TALL + 2, 52)
    t.phone["wet"] = pool | out | above | t.drawing(("box", x - 56, 0, x + 56, foot + 40))
    t.take(x - 140, 0, x + 140, foot + 160)
    t.take(x - 44, foot, x + 60, ch_)
    lawn = ~streets & ~faces & ~pool & ~out & ~above
    t.grass = top & ~back & lawn
    rail(t, edge, 210, 1370, [])
    # the aquarium, with the sea standing up on its roof
    t.front(drawn("3_aquarium", 1, 372), 780, 652, target="Goldridge_Aquarium", path=0, size=(44, 14), share=1)
    t.put_up()
    for u in (520, 1040):
        t.thing(drawn("32_city_plaza", 6, 104), u, 672)
    # the cable car: up to the ridge from one side, down to the town from the other
    base = 654
    cable(t, [(340, base - 92), (300, 236), (262, -10)], ((276, 80),))
    cable(t, [(262, base - 74), (160, 960), (90, ch_ + 10)])
    pylon = drawn("58_cable_car", 2, 66)
    t.build(pylon, 300, 236 + pylon.height - 8, depth=16)
    t.build(pylon, 160, 960 + 10, depth=16)
    t.take(250, 100, 350, 340)
    t.take(100, 860, 210, 980)
    lit(t, "58_cable_car", 3, 136, 320, base)
    booth = drawn("61_aquarium_more", 1, 62)
    pink = recolour(booth, lambda c: (c[2], c[1] * 0.72 + 20, c[1] * 0.8 + 30) if c[2] > c[0] + 50 else c)
    t.thing(booth, 570, 772, depth=30)
    t.thing(pink, 1180, 772, depth=30)
    im = drawn("11_fountains", 2, 96)
    t.build(im, 780, 900, depth=im.height - 16, inset=6)
    t.take(720, 810, 840, 904)
    for u, v in ((420, 640), (640, 676), (920, 676), (1140, 640), (680, 850), (880, 850), (440, 752), (1060, 752), (380, 890), (560, 926), (1000, 926), (1200, 880)):
        t.street_lamp(u, v)
    for u in (480, 690, 870, 1080):
        t.thing(drawn("15_lookout", 4, 40), u, round(edge(u)) - 44, depth=10)
    t.thing(drawn("15_lookout", 3, 22), 780, round(edge(780)) - 26, depth=8)
    for ground, boxes in ((top & ~back, ((20, 470, 230, 930), (400, 500, 570, 600), (1000, 500, 1240, 600), (1530, 470, cw - 20, 900), (1240, 600, 1330, 620))), (back & ~summit, ((20, 40, 240, 230), (370, 60, 1300, 260), (1490, 30, cw - 20, 220))), (lower & ~top, ((20, 900, cw - 20, 1190),))):
        t.grass = ground & lawn
        for box in boxes:
            firs(t, *box)
    t.grass = top & ~back & lawn
    for spot in ((500, 850), (1080, 850)):
        t.plant("teal_round", *spot)
    heather(t, (430, 830, 1), (1150, 860, 1), (590, 810, 2), (980, 810, 2), (1270, 800, 1), (320, 800, 3), (400, 640, 1), (1260, 630, 1))
    flowers(t, (450, 800, 3), (1130, 820, 5), (560, 880, 1), (1010, 880, 1))
    t.read("Waterfall", "It takes nine seconds for the water to come down. You counted. It's ten if you blink.", x - 50, foot + 150, 120)
    t.read("Rail", "You look over the rail. That's a long way down. The rail feels quite old.", 600, round(edge(600)) - 30, 60)
    t.block(picture_of(~top | faces | back | pool | out | ~shift(top, 0, -10)), 8)
    for side in (-10, cw - 6):
        t.solid(side, 0, 16, ch_)
    for name, at in {"Cable_Arrival": (320, 706), "Cable_Operator": (376, 680), "Ticket_Seller": (524, 762), "Ice_Cream": (1134, 762)}.items():
        t.marker(name, *at)
    for i, at in enumerate(((420, 712), (1230, 620), (630, 860), (820, 934), (940, 790), (1100, 700), (1260, 870), (1290, 700), (370, 830)), 1):
        t.marker("Spot_%d" % i, *at)
    return t


# -- the top -------------------------------------------------------------------------------------------
def ridge():
    cw, ch_, lx = 1600, 1280, 833
    t = City("Goldridge_Ridge", cw // 16, ch_ // 16, seed=57)
    t.start()
    t.spawn = (lx, 760)
    w, t.open = t.where, []
    plain = contour(800, 800, 900, 230, 10, 0.5)

    def edge(x):        # the lookout is where the edge comes forward
        return plain(x) + 62 / (1 + (abs(x - lx) / 130) ** 6)
    downs = [contour(800, 800, 1250, 230, 10, 1.2), contour(800, 800, 1110, 220, 10, 2.6)]
    backs = [contour(860, 900, 430, 120, 12, 0.8, 40), contour(840, 660, 290, 50, 12, 2.4, 120), contour(860, 420, 160, 30, 10, 1.0, 150)]
    top = shelf(t, edge)
    tops = [shelf(t, e) for e in downs] + [top] + [shelf(t, e) for e in backs]
    t.fill("mid", 0, 0, cw, ch_)
    t.fill("grass", 0, 0, cw, ch_, picture_of(tops[0]))
    streets = t.drawing(("box", 270, 610, 1330, 690), ("box", 760, 640, 906, 860), ("round", 690, 760, 976, 1040), ("box", 1010, 580, 1330, 690), ("round", 1050, 750, 1250, 856), ("box", 1126, 680, 1174, 780)) & shift(top, 0, -14)
    pave(t, streets)
    faces = np.zeros_like(top)
    for i, m in enumerate(tops):
        faces |= rocks.raise_rock(t, m, TALL, paint_top=i > 3) & ~m
    t.phone = {"steps": tops, "path": streets, "wet": ~shift(tops[0], 0, TALL) & (np.indices((ch_, cw))[0] > 600)}
    lawn = ~streets & ~faces
    t.grass = top & ~tops[3] & lawn
    rail(t, edge, 634, 1040, [])
    # the arena, and the way down
    t.front(drawn("4_arena", 1, 330), 1150, 600, target="Goldridge_Arena", path=0, size=(44, 14), share=1)
    t.put_up()
    base = 624
    cable(t, [(284, base - 74), (190, 850), (110, ch_ + 10)], ((155, 1040),))
    pylon = drawn("58_cable_car", 2, 66)
    t.build(pylon, 190, 850 + pylon.height - 8, depth=16)
    lit(t, "58_cable_car", 3, 136, 340, base)
    t.take(130, 660, 260, 960)
    t.take(80, 960, 200, ch_)
    for u, name in ((lx - 74, "Telescope"), (lx + 74, "Telescope_2")):
        v = round(edge(u)) - 26
        t.build(drawn("15_lookout", 3, 22), u, v, depth=8)
        t.read(name, "It costs $1 to look through the telescope. It's pointing at the other telescope.", u, v - 8, 34)
    for u, v in ((430, 606), (610, 606), (790, 606), (970, 606), (1350, 624), (520, 704), (740, 720), (926, 720), (1080, 720), (1230, 720), (704, 850), (962, 850)):
        t.street_lamp(u, v)
    for u in (520, 700):
        t.thing(drawn("15_lookout", 4, 40), u, 604, depth=10)
    for u in (1000, 1300):
        t.thing(drawn("32_city_plaza", 5, 56), u, 644)
    for n, u, v, wide in ((13, 420, 780, 62), (14, 1330, 780, 44), (13, 1010, 256, 62), (13, 620, 262, 62)):
        t.thing(drawn("59_mountain_plants", n, wide), u, v)
    for ground, boxes in ((top & ~tops[3], ((30, 420, 240, 640), (420, 520, 940, 560), (1390, 470, cw - 20, 700), (420, 800, 620, 880), (1280, 800, 1400, 860))), (tops[3] & ~tops[4], ((40, 100, cw - 40, 420),)), (tops[1] & ~top, ((20, 700, cw - 20, 1100),)), (tops[0] & ~tops[1], ((20, 860, cw - 20, 1240),))):
        t.grass = ground & lawn
        for box in boxes:
            firs(t, *box)
    t.grass = top & ~tops[3] & lawn
    heather(t, (480, 760, 1), (640, 770, 2), (600, 790, 1), (1010, 800, 1), (1290, 760, 1), (460, 596, 1), (860, 590, 1), (900, 594, 3), (1420, 760, 1), (330, 740, 3))
    flowers(t, (540, 780, 3), (1030, 760, 5), (580, 850, 1), (1300, 820, 3))
    t.read("Stones", "It's an old standing stone, or it was, before it sat down. Somebody's carved a little square into it, with a picture in the top half. It looks a lot like a card.", 420, 780, 70)
    t.block(picture_of(~top | faces | tops[3] | ~shift(top, 0, -10)), 8)
    for side in (-10, cw - 6):
        t.solid(side, 0, 16, ch_)
    for name, at in {"Cable_Arrival": (340, 664), "Cable_Operator": (400, 652), "Lookout_Player": (816, 910), "Lookout_Olly": (784, 908), "Lookout_Ellie": (848, 910), "Lookout_Alexander": (880, 908),
                     "Giovanni": (1106, 800), "Silver": (1194, 800), "Card_Table": (1150, 790)}.items():
        t.marker(name, *at)
    t.build(drawn("66_battle_tables", 1, 48), 1150, 816, depth=20)
    for i, at in enumerate(((430, 660), (500, 640), (600, 660), (690, 640), (880, 640), (640, 730), (1030, 740), (1050, 660), (1240, 660), (1300, 680), (1380, 660), (470, 740), (560, 730), (752, 850), (914, 850), (1280, 720), (400, 700), (780, 780)), 1):
        t.marker("Spot_%d" % i, *at)
    for name, u, v in (("E-Card Registrar Xenia", 1070, 622), ("Points Clerk Isambard", 1232, 622), ("Arena Steward Marcelline", 1120, 640)):
        t.person(name, u, v)
    return t


# -- the mine ------------------------------------------------------------------------------------------
def tracks(t, *pieces):
    """Rails: (which way, x, y, how many). "h" goes right from x, "v" goes down from y, "turn" joins the track below to the one on the right."""
    sheet = {"h": drawn("57_mine_inside", 1, 48), "v": drawn("57_mine_inside", 2, 28), "turn": drawn("57_mine_inside", 3, 41), "stop": drawn("57_mine_inside", 8, 47)}
    for kind, x, y, n in pieces:
        im = sheet[kind]
        for i in range(n):
            t.ground.alpha_composite(im, (x + i * 46 if kind == "h" else x, y + i * (im.height - 1) if kind == "v" else y))


def lantern(t, x, y):
    im = drawn("16_inn_and_mine", 8, 24)
    t.build(im, x, y, depth=6, solid=False, glow=None)
    t.light(x, y + 6, 2.4, 0.75)


def portal(t, cx, base, wide=104):
    im = drawn("57_mine_inside", 9, wide)
    t.build(im, cx, base, depth=10, solid=False)
    for side in (-1, 1):
        t.solid(cx + side * (wide // 2 - 9) - 9, base - 10, 18, 10)


def mine():
    t = City("Goldridge_Mine", 75, 50, seed=125)
    t.start()
    t.spawn = (220, 700)
    t.open = []
    grain = noise(t, 46, 9) + noise(t, 18, 4) * 0.5
    halls = t.drawing(("round", 80, 400, 540, 760), ("round", 340, 60, 730, 370), ("round", 720, 90, 1140, 740), ("box", 172, 700, 268, 800),
                      ("line", [(440, 300), (430, 420), (420, 520)], 104), ("line", [(660, 230), (740, 250), (840, 260)], 130), ("line", [(460, 650), (640, 660), (820, 640)], 130))
    from PIL import ImageFilter
    soft = np.asarray(picture_of(halls).filter(ImageFilter.GaussianBlur(12)), dtype=np.float32) / 255
    cave = soft + grain * 0.10 > 0.5
    cave |= t.drawing(("box", 176, 720, 264, 800))
    stone = np.array(t.pattern(rocks.art()["top"], W, H).crop((0, 0, t.w, t.h))).astype(float)
    stone[:, :, :3] = stone[:, :, :3] * (0.50, 0.47, 0.50)
    px = stone.astype(np.uint8)
    t.ground = Image.fromarray(px)
    tall = rocks.STEP * 2
    face = rocks.raise_rock(t, ~cave, tall, paint_top=False)
    px = np.array(t.ground).astype(float)
    px[~cave] = (34, 29, 43, 255)
    px[face, :3] *= 0.88
    edge = rocks.edge_of(cave)
    px[edge] = (24, 20, 32, 255)
    rim = ~cave & (shift(cave, 0, 5) | shift(cave, 5, 0) | shift(cave, -5, 0) | shift(cave, 0, -5))
    px[rim] = (72, 58, 66, 255)
    t.ground = Image.fromarray(px.astype(np.uint8))
    floor = cave & ~face
    lake = rocks.rough_shape(t, [(985 + 118 * math.cos(a), 254 + 62 * math.sin(a)) for a in np.linspace(0, 6.28, 18)], 0.3, 8, 3) & floor
    run = t.drawing(("line", curve([(1030, 280), (1016, 400), (950, 490), (956, 590), (1010, 690), (1000, 800)]), 42)) & floor
    water(t, lake | run)
    dim = np.array(t.ground).astype(float)
    dim[lake | run, :3] *= (0.55, 0.72, 0.78)
    t.ground = Image.fromarray(dim.astype(np.uint8))
    t.fishing.append(("Fish_Up", 910, 322, 110, 26))
    t.phone = {"cave": cave, "wet": lake | run}
    tracks(t, ("v", 206, 690, 3), ("turn", 206, 650, 1), ("h", 246, 646, 10), ("stop", 706, 646, 1))
    for x, n in ((420, 5), (462, 6), (504, 5)):
        t.build(drawn("16_inn_and_mine", n, 38), x, 672, depth=14)
    portal(t, 220, 742)
    portal(t, 428, 470)
    for x, base, wide in ((520, 176, 74), (610, 190, 52), (1082, 420, 48)):
        t.build(drawn("26_crystal_island", 1, wide), x, base, depth=18)
        t.light(x, base - 18, 1.7, 0.5)
    for n, x, base, wide in ((13, 150, 530, 66), (14, 420, 214, 42), (13, 800, 250, 62), (15, 1090, 600, 28)):
        t.build(drawn("57_mine_inside", n, wide), x, base, depth=18)
    t.build(drawn("57_mine_inside", 18, 62), 350, 560, depth=20)
    for n, x, base in ((17, 300, 546), (16, 486, 326), (19, 120, 640), (19, 780, 470)):
        t.build(drawn("57_mine_inside", n, 34 if n != 19 else 28), x, base, depth=14)
    for x, y in ((250, 460), (370, 470), (470, 150), (670, 170), (860, 190), (1000, 160), (600, 632)):
        lantern(t, x, y)
    for x, y in ((900, 520), (1000, 260), (220, 690), (430, 380), (870, 660), (560, 280)):
        t.light(x, y, 2.6, 0.45)
    t.read("Crystals", "You can see about forty of yourself in the crystal. Thirty-nine of them are doing the same thing as you.", 520, 178, 70)
    t.read("Crystals_2", "The crystal's as clear as glass. Your reflection looks a little bit late.", 610, 192, 50)
    t.read("Cart", "This one's gravel. Somebody's put a bit of glitter on the top.", 462, 676, 40)
    t.read("Stream", "Something's shining in the stream. It's a bottle top. The one next to it is a bottle top as well.", 946, 560, 40)
    t.block(picture_of(~floor | lake | run), 8)
    t.solid(0, t.h - 12, t.w, 14)
    t.door("Goldridge_Harbour", 220, 780, "above", (84, 18))
    for name, at in {"Old_Miner": (340, 600), "Pan_Player": (892, 490), "Pan_Olly": (924, 492), "Pan_Ellie": (858, 490), "Crystal_Wall": (560, 214), "Lake_Shore": (910, 334)}.items():
        t.marker(name, *at)
    for i, at in enumerate(((180, 590), (330, 716), (230, 520), (420, 270), (600, 250), (700, 260), (850, 400), (890, 620), (760, 690)), 1):
        t.marker("Spot_%d" % i, *at)
    return t


MAPS = {"Goldridge_Mine": mine, "Goldridge_Harbour": harbour, "Goldridge_Cliff": cliff, "Goldridge_Ridge": ridge}
