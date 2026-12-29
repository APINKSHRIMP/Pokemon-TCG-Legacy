"""The phone's maps of Port Silver, its lake and Southern Island, drawn like WorldMap1: flat colours, one drawn pixel
is two, and an icon on everything worth finding.

    python -B phone_maps.py            writes the three pictures
    python -B phone_maps.py --look F   writes them to folder F instead

World_Map.gd needs to know where each indoor place's icon stands: the list is printed as it is drawn. Needs numpy.
"""
import math
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

from room_kit import PROJECT

FOLDER = PROJECT + "/Image_Assets/Map_Maps/"
OLD = Image.open(FOLDER + "WorldMap1.png").convert("RGB")
OLD = OLD.resize((OLD.width // 2, OLD.height // 2), Image.NEAREST)

NAVY, WHITE = (32, 40, 56), (248, 248, 248)
ORANGE, GREEN, PURPLE, TEAL, BLUE, RED, GOLD, CYAN, SLATE = (
    (240, 120, 48), (72, 176, 48), (144, 88, 216), (32, 168, 160), (56, 120, 240), (224, 64, 56), (224, 160, 0), (32, 184, 200), (112, 120, 152))
KEPT = {"trophy": (208, 379), "train": (492, 512), "tower": (528, 514), "hall": (345, 536), "cup": (400, 538), "rod": (138, 542), "sail": (17, 552),
        "home": (181, 576), "shop": (261, 576), "stall": (425, 576), "fish": (75, 497), "liner": (436, 740)}
DRAWN = {
    "gift": (ORANGE, """
...##.##...
..#..#..#..
...##.##...
###########
###########
...........
.####.####.
.####.####.
.####.####.
.####.####."""),
    "fork": (ORANGE, """
#.#.#...##.
#.#.#..###.
#.#.#..###.
#####..###.
.###...###.
..#....##..
..#.....#..
..#.....#..
..#.....#..
..#.....#.."""),
    "note": (PURPLE, """
....#######
....#######
....#.....#
....#.....#
....#.....#
....#.....#
..###...###
.####..####
.####..####
..##....##."""),
    "stick": (PURPLE, """
....###....
....###....
....###....
.....#.....
.....#...#.
.....#..###
.#########.
###########
###########
###########"""),
    "stage": (RED, """
###########
###########
####...####
###.....###
##.......##
##...#...##
#...###...#
#..#####..#
#...###...#
#.........#"""),
    "cards": (PURPLE, """
...######..
...#....#..
.####...#..
.#..#...#..
.#..#...#..
.#..#...#..
.#..#...#..
.#..#####..
.#....#....
.######...."""),
    "crane": (BLUE, """
#..........
#########..
#.#....#...
###....#...
.##....#...
.##...###..
.##...###..
.##........
####.......
#####......"""),
    "bike": (SLATE, """
...........
.......##..
........##.
..####.###.
.#########.
..#######..
.###.#.###.
#...###...#
#...#.#...#
.###...###."""),
    "anchor": (BLUE, """
....###....
....#.#....
....###....
.....#.....
...#####...
.....#.....
#....#....#
##...#...##
.####.####.
...#####..."""),
    "b": (RED, """
...##...##.
...##...##.
...##......
...######..
...#######.
...##...##.
...##...##.
...##...##.
...#######.
...######.."""),
    "bird": (GREEN, """
......###..
.....##.##.
.....######
#....####..
##..#####..
#########..
.########..
..######...
....#.#....
...##.##..."""),
    "leaf": (GREEN, """
.......####
....#######
...#####.##
..#####.###
..####.####
.####.####.
.###.#####.
.##.#####..
.#.####....
#.........."""),
    "jets": (BLUE, """
.....#.....
..#.###.#..
.#.#.#.#.#.
#..#.#.#..#
#....#....#
.....#.....
.....#.....
###########
.#########.
..#######.."""),
    "oars": (BLUE, """
#.........#
.#.......#.
..#.....#..
...#...#...
###########
###########
.#########.
..#######..
...........
##.##.##.##"""),
    "basket": (GREEN, """
...#####...
..#.....#..
.#.......#.
###########
#.#.#.#.#.#
.#.#.#.#.#.
#.#.#.#.#.#
.#.#.#.#.#.
.#########.
..#######.."""),
    "mind": (ORANGE, """
....###....
....###....
....###....
....###....
....###....
.....#.....
.....#.....
...........
....###....
....###...."""),
    "bed": (PURPLE, """
...........
#..........
#..........
#.###......
#.#########
#.#########
###########
#.........#
#.........#
..........."""),
}
HOUSE = """
...NNN...
..NRRRN..
.NRRRRRN.
NRRRRRRRN
NNNNNNNNN
.NWWWWWN.
.NWBWDWN.
.NWWWDWN.
.NNNNNNN."""


def shade(c, by):
    return tuple(int(v + (255 - v) * by) if by > 0 else int(v * (1 + by)) for v in c)


def grown(mask, by):
    return mask.filter(ImageFilter.MaxFilter(by * 2 + 1)) if by > 0 else mask.filter(ImageFilter.MinFilter(1 - by * 2))


def quilt(w, h, size=48, lap=10):
    """As much of WorldMap1's forest as asked for, cut and joined where the trees match best."""
    rng, old = random.Random(8), np.asarray(OLD.crop((4, 4, 196, 200))).astype(int)
    out = np.zeros((h + size, w + size, 3), int)

    def seam(diff):
        cost = diff.astype(float).copy()
        for i in range(1, len(cost)):
            before = np.pad(cost[i - 1], 1, constant_values=1e9)
            cost[i] += np.minimum(np.minimum(before[:-2], before[1:-1]), before[2:])
        at, cuts = int(cost[-1].argmin()), []
        for i in range(len(cost) - 1, -1, -1):
            cuts.append(at)
            if i:
                lo = max(0, at - 1)
                at = lo + int(cost[i - 1][lo:at + 2].argmin())
        return cuts[::-1]

    step = size - lap
    for y in range(0, h, step):
        for x in range(0, w, step):
            best = None
            for _ in range(60):
                sy, sx = rng.randrange(old.shape[0] - size), rng.randrange(old.shape[1] - size)
                piece = old[sy:sy + size, sx:sx + size]
                there = out[y:y + size, x:x + size]
                miss = (abs(piece[:, :lap] - there[:, :lap]).sum() if x else 0) + (abs(piece[:lap] - there[:lap]).sum() if y else 0)
                if best is None or miss < best[0]:
                    best = (miss, piece)
            piece, there = best[1], out[y:y + size, x:x + size]
            keep = np.zeros((size, size), bool)
            if x:
                for r, c in enumerate(seam(abs(piece[:, :lap] - there[:, :lap]).sum(2))):
                    keep[r, :c] = True
            if y:
                for c, r in enumerate(seam(abs(piece[:lap] - there[:lap]).sum(2).T)):
                    keep[:r, c] = True
            there[~keep] = piece[~keep]
    return Image.fromarray(out[:h, :w].astype("uint8"))


class Sheet:
    def __init__(self, name, w, h, scale):
        self.name, self.w, self.h, self.scale = name, w, h, scale
        self.im = Image.new("RGB", (w, h), (72, 128, 208))
        self.d = ImageDraw.Draw(self.im)
        self.rng = random.Random(name)
        for y in range(1, h, 4):
            for x in range(4 if y % 8 == 1 else 0, w, 8):
                self.d.line((x, y, x + 2, y), fill=(96, 152, 224))
        self.pins = []

    def at(self, *world):
        """World places to places on the sheet."""
        return tuple(round(v * self.scale) for v in world)

    def mask(self, *boxes):
        m = Image.new("L", (self.w, self.h))
        for box in boxes:
            x0, y0, x1, y1 = self.at(*box)
            ImageDraw.Draw(m).rectangle((x0, y0, x1 - 1, y1 - 1), fill=255)
        return m

    def shore(self, land, rim=(40, 88, 40)):
        """The pale water and the dark line round a piece of land."""
        self.im.paste((136, 192, 240), (0, 0), grown(land, 4))
        self.im.paste(rim, (0, 0), grown(land, 2))

    def grass(self, mask):
        self.im.paste((152, 208, 104), (0, 0), mask)
        tufts = Image.new("RGB", (self.w, self.h), (152, 208, 104))
        d = ImageDraw.Draw(tufts)
        for _ in range(self.w * self.h // 90):
            x, y = self.rng.randrange(self.w), self.rng.randrange(self.h)
            for i in range(self.rng.randrange(1, 4)):
                d.point([(x + i * 4, y + 1), (x + i * 4 + 1, y), (x + i * 4 + 2, y + 1)], fill=(104, 168, 64))
            if self.rng.random() < 0.3:
                d.point((x + 3, y), fill=(192, 236, 144))
        self.im.paste(tufts, (0, 0), ImageChops.multiply(mask, grown(mask, -1)))

    def paving(self, mask, colours=((196, 196, 188), (164, 164, 156), (216, 216, 208))):
        brick = Image.new("RGB", (self.w, self.h), colours[0])
        d = ImageDraw.Draw(brick)
        for i, y in enumerate(range(0, self.h, 4)):
            d.line((0, y, self.w, y), fill=colours[1])
            for x in range(0 if i % 2 else 3, self.w, 6):
                d.line((x, y, x, y + 3), fill=colours[1])
                d.point((x + 1, y + 1), fill=colours[2])
        self.im.paste(brick, (0, 0), mask)

    def sand(self, mask, colours=((248, 232, 160), (224, 200, 112))):
        dots = Image.new("RGB", (self.w, self.h), colours[0])
        d = ImageDraw.Draw(dots)
        for y in range(2, self.h, 4):
            d.point([(x, y) for x in range(1, self.w, 4)], fill=colours[1])
        self.im.paste(dots, (0, 0), mask)

    def forest(self, mask):
        self.im.paste((24, 80, 24), (0, 0), grown(mask, 1))
        self.im.paste(quilt(self.w, self.h), (0, 0), mask)

    def tarmac(self, mask):
        self.im.paste((64, 72, 80), (0, 0), mask)
        self.im.paste((168, 168, 184), (0, 0), grown(mask, -1))

    def track(self, mask):
        """A yellow path with its brown edges."""
        self.im.paste((112, 72, 24), (0, 0), grown(mask, 2))
        self.im.paste((248, 232, 136), (0, 0), mask)

    def wood(self, x0, y0, x1, y1):
        x0, y0, x1, y1 = self.at(x0, y0, x1, y1)
        self.d.rectangle((x0, y0, x1, y1), fill=(88, 56, 24))
        self.d.rectangle((x0 + 1, y0 + 1, x1 - 1, y1 - 1), fill=(200, 136, 72))

    def dashes(self, x0, y0, x1, y1):
        x0, y0, x1, y1 = self.at(x0, y0, x1, y1)
        across = x1 - x0 > y1 - y0
        for v in range(x0 if across else y0, (x1 if across else y1) - 1, 6):
            self.d.line((v, y0, v + 2, y0) if across else (x0, v, x0, v + 2), fill=(255, 255, 255))

    def rails(self, x0, x1, y):
        """A stretch of the railway from the big map."""
        x0, x1, y = self.at(x0, x1, y)
        strip = OLD.crop((12, 474, 300, 495))
        for x in range(x0, x1, 288):
            self.im.paste(strip.crop((0, 0, min(288, x1 - x), 21)), (x, y))

    def house(self, x, base, roof=(224, 88, 64)):
        x, base = self.at(x, base)
        ink = {"N": NAVY, "R": roof, "W": WHITE, "B": (120, 144, 184), "D": (160, 96, 48)}
        for r, row in enumerate(HOUSE.strip().splitlines()):
            for c, k in enumerate(row):
                if k in ink:
                    self.im.putpixel((x - 4 + c, base - 9 + r), ink[k])

    def icon(self, what, x, y, room=None, paint=None):
        """An icon over a place; `room` is the indoor map (or maps) it stands for."""
        x, y = self.at(x, y)
        if what in KEPT:
            px, py = KEPT[what]
            wide, high = {"train": (19, 19), "hall": (19, 19), "liner": (25, 17)}.get(what, (17, 17))
            tile = OLD.crop((px, py, px + wide, py + high))
            if paint is not None:
                body = tile.getpixel((2, 3))
                tile.putdata([paint if c == body else shade(paint, 0.5) if c not in (NAVY, WHITE) and sum(c) > sum(body) else
                              shade(paint, -0.32) if c not in (NAVY, WHITE) else c for c in tile.get_flattened_data()])
        else:
            colour, rows = DRAWN[what]
            wide, high, colour = 17, 17, paint or colour
            tile = Image.new("RGB", (17, 17), NAVY)
            d = ImageDraw.Draw(tile)
            d.rectangle((1, 1, 15, 15), fill=colour)
            d.line((2, 1, 14, 1), fill=shade(colour, 0.5))
            d.line((2, 15, 14, 15), fill=shade(colour, -0.32))
            for r, row in enumerate(rows.strip("\n").splitlines()):
                for c, k in enumerate(row):
                    if k == "#":
                        tile.putpixel((3 + c, 3 + r), WHITE)
        cut = Image.new("L", tile.size, 255)
        for c in ((0, 0), (wide - 1, 0), (0, high - 1), (wide - 1, high - 1)):
            cut.putpixel(c, 0)
        self.im.paste(tile, (x - wide // 2, y - high // 2), cut)
        for name in ([room] if isinstance(room, str) else room or []):
            self.pins.append((name, x * 2, y * 2))

    def save(self, folder):
        for i, colour in enumerate((NAVY, NAVY, WHITE, WHITE, NAVY)):
            self.d.rectangle((i, i, self.w - 1 - i, self.h - 1 - i), outline=colour)
        self.im.resize((self.w * 2, self.h * 2), Image.NEAREST).save(folder + self.name + ".png", optimize=True)
        for name, x, y in self.pins:
            print('\t"%s": ["%s", Vector2(%d, %d)],' % (name, self.name, x, y))


def city():
    import map_silver_city as real

    s = Sheet("Port_Silver", 512, 335, 512 / real.W)
    town = real.City("Port_Silver", real.W // 16, real.H // 16)
    real.shapes(town)

    def shape(*names):
        whole = np.logical_or.reduce([town.where[n] for n in names])
        return Image.fromarray(whole.astype("uint8") * 255).resize((s.w, s.h), Image.BOX).point(lambda v: 255 * (v > 100))
    land = shape("land")
    s.shore(land)
    s.sand(land)
    high = shape("high")
    s.im.paste((112, 72, 24), (0, 3), ImageChops.multiply(high, s.mask((2424, 0, real.W, real.H))))
    s.grass(high)
    s.forest(ImageChops.subtract(s.mask((0, 0, 1640, 330), (0, 330, 600, 640), (1764, 0, 2240, 330), (2840, 0, real.W, 480), (0, 1100, 540, 1530)), grown(shape("walk", "road"), 1)))
    s.paving(shape("walk", "slab"))
    road = shape("road")
    s.im.paste((64, 72, 80), (0, 0), road)
    s.im.paste((168, 168, 184), (0, 0), grown(road, -1))
    s.rails(0, 610, real.RAILS - 70)

    def pool(points, by=0):
        m = Image.new("L", s.im.size)
        ImageDraw.Draw(m).polygon([s.at(*p) for p in points], fill=255)
        s.im.paste((112, 72, 24), (0, 0), grown(m, 1))
        s.im.paste((72, 128, 208), (0, 0), m)
    pool(real.POOL)
    for x, y in ((2716, 1690), (2540, 1800), (2990, 1810), (3216, 1790), (3440, 1450), (2990, 1356)):
        pool([(x + 34 * math.cos(a), y + 24 * math.sin(a)) for a in np.linspace(0, 6.28, 14)])
    s.d.ellipse(s.at(1300, 670, 1540, 776), fill=(136, 192, 240), outline=(40, 88, 40))
    pink = (240, 152, 184)
    for y in (1010, 1080, 1320):
        for x in (real.AVENUE - 92, real.AVENUE + 92):
            u, v = s.at(x, y)
            s.d.ellipse((u - 4, v - 4, u + 4, v + 4), fill=pink, outline=NAVY)
    s.icon("jets", *real.FOUNTAIN)

    def block(x, base, wide, tall, fill=SLATE):
        s.d.rectangle(s.at(x - wide / 2, base - tall, x + wide / 2, base), fill=fill, outline=NAVY)
        a, p, b, q = s.at(x - wide / 2, base - tall, x + wide / 2, base)
        for v in range(p + 3, q - 1, 3):
            s.d.line((a + 2, v, b - 2, v), fill=CYAN)
    for x, base in ((2350, 376), (2610, 392), (2744, 410), (3096, 762), (3226, 762), (3356, 762)):
        block(x, base, 96, 190)
    for x in (716, 834, 1094, 1212):
        block(x, 560, 90, 110)
    for x in (2450, 2576):
        block(x, 1340, 96, 200)
    for x in (86, 222, 452, 620):
        s.d.rectangle(s.at(x - 58, 1590, x + 58, 1668), fill=(88, 131, 176), outline=NAVY)
    for x in (548, 1000, 1220):
        for i, c in enumerate((TEAL, RED, ORANGE)):
            s.d.rectangle(s.at(x - 80 + i * 54, 1780, x - 34 + i * 54, 1830), fill=c, outline=NAVY)
    s.icon("train", 340, 860, "Port_Silver_Station")
    s.icon("bed", 975, 750, ("Port_Silver_Hotel", "Port_Silver_Hotel_Corridor", "Port_Silver_Hotel_Room", "Port_Silver_Hotel_Room_Alexander", "Port_Silver_Hotel_Room_Olly_Ellie", "Port_Silver_Mirror_Room"))
    s.icon("hall", 1960, 780, "Port_Silver_Town_Hall")
    s.icon("home", 2480, 330, "Port_Silver_Flats")
    s.icon("shop", 870, 1100, "Port_Silver_Card_Mart")
    s.icon("stage", 1050, 1100)
    s.icon("cup", 1000, 1310, "Port_Silver_Food_Hall")
    s.icon("gift", 1250, 1310, "Port_Silver_Gift_Shop")
    s.icon("fork", 1420, 1310, "Port_Silver_Restaurant")
    s.icon("trophy", 1862, 1270, ("Neo_Tournament_Reception", "Neo_Tournament_Hall"), GOLD)
    s.icon("b", 2700, 1200)
    s.icon("note", 1400, 480)
    s.icon("leaf", 1950, 460)
    s.icon("crane", 330, 1900)
    s.icon("crane", 760, 1900)
    s.icon("anchor", 1066, 1640)
    s.icon("liner", 2150, 1960)
    s.icon("rod", 3120, 1550)
    s.icon("liner", 3090, 2180)
    return s


def lake():
    import map_silver_lake as m
    s = Sheet("Port_Silver_Lake", 512, 359, 0.16)
    s.forest(Image.new("L", s.im.size, 255))

    def ring(size, out=0):
        im = Image.new("L", s.im.size)
        ImageDraw.Draw(im).polygon([s.at(*m.on(size, a, out)) for a in range(0, 360, 3)], fill=255)
        return im
    s.grass(ring(m.WOODS, 6))
    clearing = Image.new("L", s.im.size)
    d = ImageDraw.Draw(clearing)
    d.polygon([s.at(*p) for p in ((1470, 1700), (1730, 1700), (1690, 2240), (1510, 2240))], fill=255)
    s.grass(clearing)
    way = Image.new("L", s.im.size)
    d = ImageDraw.Draw(way)
    points = [s.at(*m.on(m.PATH, a)) for a in range(0, 363, 3)]
    d.line(points, fill=255, width=5, joint="curve")
    d.line(s.at(1600, 1740, 1600, 2240), fill=255, width=5)
    s.track(way)
    water, stream = ring(m.SHORE), Image.new("L", s.im.size)
    ImageDraw.Draw(stream).line([s.at(*p) for p in m.STREAM], fill=255, width=6, joint="curve")
    wet = ImageChops.lighter(water, stream)
    fresh = Sheet("", s.w, s.h, 1).im
    s.im.paste((40, 88, 40), (0, 0), grown(wet, 1))
    s.im.paste((136, 192, 240), (0, 0), wet)
    s.im.paste(fresh, (0, 0), grown(wet, -2))
    for x, y, a, b in m.ISLANDS:
        isle = Image.new("L", s.im.size)
        ImageDraw.Draw(isle).ellipse(s.at(x - a, y - b, x + a, y + b), fill=255)
        s.shore(isle)
        s.grass(isle)
    s.wood(*m.DECK)
    s.wood(*m.JETTY)
    s.wood(2596, 964, 2694, 1040)
    s.icon("jets", 1600, 1090)
    s.icon("rod", 1584, 400)
    s.icon("oars", 560, 1090)
    for angle in (222,243,285,318):
        x,y=m.on(m.PATH,angle,52)
        s.d.rectangle(s.at(x-16,y-6,x+16,y+6),fill=(146,90,48),outline=NAVY)
    for angle in (121,129,137):
        x,y=m.on(m.PATH,angle)
        s.d.ellipse(s.at(x-14,y-8,x+14,y+8),fill=(112,166,214))
    s.icon("basket", 2030, 1776)
    s.icon("mind", 930, 1660)
    return s


def island():
    import map_southern_island as real

    s = Sheet("Southern_Island", 512, 384, 0.25)
    town = real.Island("Southern_Island", 128, 96, seed=9)
    real.shapes(town)

    def shape(*names):
        whole = np.logical_or.reduce([town.where[n] for n in names])
        return Image.fromarray(whole.astype("uint8") * 255).resize((s.w, s.h), Image.BOX).point(lambda v: 255 * (v > 127))

    s.shore(shape("land"), (200, 168, 104))
    s.sand(shape("land"))
    s.im.paste((232, 204, 128), (0, 0), shape("way"))
    grass = shape("jungle")
    s.im.paste((104, 168, 64), (0, 0), grown(grass, 1))
    s.grass(grass)
    for name, tall in (("terrace", 5), ("hill", 5), ("peak", 8)):
        top = shape(name)
        for by, colour in ((tall + 1, (112, 72, 24)), (tall, (176, 120, 72))):
            for k in range(by + 1):
                s.im.paste(colour, (0, k), top)
        s.im.paste((80, 136, 56), (0, 0), top)
        s.grass(grown(top, -1))
    s.forest(grown(shape("peak"), -3))
    for x, y in ((1440, 640), (1440, 706)):
        s.wood(x - 40, y - 8, x + 40, y + 22)
    s.wood(*real.DOCK)
    for x, y in ((424, 480), (490, 410), (536, 380), (600, 370), (728, 370), (792, 350), (840, 400), (840, 510), (392, 540), (328, 620), (424, 670), (952, 415), (1128, 380),
                 (1192, 425), (360, 940), (616, 890), (568, 1020), (936, 1115), (1176, 985), (1448, 875), (1576, 985), (1592, 780), (1688, 890), (1736, 780), (1884, 380), (160, 1090), (1896, 1230)):
        s.palm(x, y)
    for x, y, c in ((444, 870, RED), (532, 870, CYAN), (1344, 1005, CYAN), (1432, 1005, RED), (1520, 1005, CYAN), (1388, 1085, RED), (1476, 1085, CYAN)):
        s.d.ellipse(s.at(x-16,y-18,x+16,y+10),fill=c,outline=NAVY)
        s.d.line(s.at(x,y-16,x,y+10),fill=WHITE)
    s.icon("bed", 1064, 620, "Southern_Island_Lodge")
    s.icon("shop", 520, 710, "Southern_Island_Card_Hut")
    s.icon("fish", 858, 980, "Southern_Island_Bait_Hut")
    s.icon("gift", 790, 710, "Southern_Island_Gift_Hut")
    s.icon("cup", 1296, 850)
    s.icon("trophy", 1438, 552, paint=GOLD)
    s.icon("liner", 176, 890)
    return s


def palm(self, x, y):
    x, y = self.at(x, y)
    for i, row in enumerate((".DGD.GGD", "DGGGGDGG", "GD.BGG.D", "...B..G.", "..BB....", "..B.....")):
        for c, k in enumerate(row):
            if k != ".":
                self.im.putpixel((x - 4 + c, y - 6 + i), {"D": (24, 80, 24), "G": (72, 160, 64), "B": (112, 72, 24)}[k])


Sheet.palm = palm

def gold_harbour():
    from map_goldridge import LEVELS
    s=Sheet("Goldridge_Harbour",512,384,.16)
    s.shore(s.mask(*[(l,b-160,r,f) for l,r,b,f,_ in LEVELS],(1424,2040,1712,2320)))
    for l,r,b,f,stairs in LEVELS:
        s.d.rectangle(s.at(l,b-160,r,b),fill=(140,88,72),outline=NAVY)
        for v in range(b-150,b,25):
            s.d.line(s.at(l,v,r,v),fill=(194,138,84))
        s.paving(s.mask((l,b,r,f)),((214,184,150),(187,147,112),(236,216,184)))
    for l,r,b,f,stairs in LEVELS:
        for x in stairs:
            s.d.rectangle(s.at(x-48,f-8,x+48,f+170),fill=GOLD,outline=NAVY)
            for v in range(f,f+166,18):
                s.d.line(s.at(x-41,v,x+41,v),fill=WHITE)
    for x,y,n in ((1408,336,4),(522,738,5),(1330,748,4),(1844,736,3),(2360,744,4),
                  (390,1120,4),(2560,1130,4),(1450,1518,3),(1900,1540,6),(474,1896,3),(2336,1896,4)):
        for j in range(n):
            s.house(x+j*84,y,(TEAL,RED,SLATE)[(x+j//2)%3])
    s.d.rectangle(s.at(1424,2040,1712,2320),fill=(155,92,56),outline=NAVY)
    for x in (2066,2134):
        s.d.line(s.at(x,244,x+184,0),fill=NAVY,width=2)
    s.icon("crane",984,312)
    s.icon("tower",2100,320,paint=ORANGE)
    s.icon("bed",1104,1100,("Goldridge_Inn","Goldridge_Inn_Room"))
    s.icon("shop",1944,1100,"Goldridge_Card_Shop")
    s.icon("train",724,1500)
    s.icon("fish",948,1910)
    s.icon("stall",1920,1910)
    s.icon("liner",1856,2210)
    return s


def gold_ridge():
    s=Sheet("Goldridge_Ridge",480,320,.2)
    s.d.rectangle((0,0,480,320),fill=(200,226,244))
    for _ in range(80):
        u,v=s.rng.randrange(480),s.rng.randrange(320)
        s.d.ellipse((u-30,v-12,u+34,v+12),fill=WHITE)
    s.d.polygon([s.at(x,y) for x,y in ((160,784),(256,416),(592,340),(1160,360),(1490,498),(1890,352),
                 (2180,568),(2250,914),(2098,1190),(1580,1380),(1210,1302),(864,1380),(456,1296))],fill=(167,197,150),outline=NAVY)
    s.d.line([s.at(x,y) for x,y in ((374,736),(550,920),(1780,920),(2050,688))],fill=WHITE,width=14)
    s.d.line(s.at(1160,920,1160,1280),fill=WHITE,width=14)
    s.d.ellipse(s.at(944,602,1444,1108),fill=(218,226,215),outline=TEAL,width=2)
    s.d.ellipse(s.at(1454,518,1874,818),fill=CYAN,outline=NAVY)
    s.icon("tower",374,736,paint=ORANGE)
    s.icon("trophy",1664,780,"Goldridge_Arena")
    s.icon("stage",1190,740)
    s.icon("home",696,1150)
    s.icon("leaf",2040,684)
    return s


def gold_mine():
    s=Sheet("Goldridge_Mine",480,320,.4)
    s.d.rectangle((0,0,480,320),fill=(56,43,62))
    for box in ((100,480,500,708),(332,118,660,382),(715,352,1104,650),(811,96,1126,521)):
        s.d.rounded_rectangle(s.at(*box),24,fill=(150,118,90),outline=SLATE,width=4)
    for path in (((220,785),(220,552),(442,552),(442,278)),((562,226),(770,226),(770,508),(942,508)),
                 ((440,610),(828,610)),((230,518),(230,311),(368,311))):
        s.d.line([s.at(x,y) for x,y in path],fill=(150,118,90),width=39,joint="curve")
        s.d.line([s.at(x,y) for x,y in path],fill=GOLD,width=3)
    s.d.ellipse(s.at(836,114,1100,292),fill=BLUE,outline=CYAN,width=3)
    s.d.line([s.at(x,y) for x,y in ((1090,412),(974,445),(910,548),(849,580),(841,643))],fill=BLUE,width=12)
    s.icon("rod",968,288)
    s.icon("crane",220,732)
    s.icon("mind",517,165,paint=CYAN)
    return s


def gold_cliff():
    s=Sheet('Goldridge_Cliff',500,300,.25)
    for l,r,h in ((224,1824,1050),(138,1904,882),(54,1960,684),(410,1570,1114)):
        s.d.rectangle(s.at(l,0,r,h),fill=(147,99,79),outline=NAVY)
    s.d.rounded_rectangle(s.at(248,506,1776,940),18,fill=(168,192,180),outline=NAVY)
    s.d.rectangle(s.at(454,778,1484,1000),fill=(168,192,180))
    for x,y,w,h in ((544,668,110,58),(1520,808,96,46),(637,854,78,45),(1422,612,132,75)):
        s.d.ellipse(s.at(x-w,y-h,x+w,y+h),fill=CYAN,outline=TEAL)
    s.d.line(s.at(1420,0,1420,610),fill=CYAN,width=22)
    for x,r in ((1000,160),(814,94),(1186,94)):
        s.d.rounded_rectangle(s.at(x-r,560-r,x+r,716),round(r*.24),fill=TEAL,outline=WHITE,width=2)
    s.icon('fish',1000,680,('Goldridge_Aquarium','Goldridge_Aquarium_Tunnel'))
    s.icon('tower',356,630,paint=ORANGE)
    s.icon('cup',1660,708)
    return s


if __name__ == "__main__":
    folder = sys.argv[2].rstrip("/\\") + "/" if "--look" in sys.argv else FOLDER
    for make in (city, lake, island, gold_harbour, gold_ridge, gold_mine, gold_cliff):
        make().save(folder)
