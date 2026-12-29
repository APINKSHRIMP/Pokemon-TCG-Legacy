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

    s = Sheet("Port_Silver", 512, 349, 512 / real.W)
    town = real.Port("Port_Silver", real.W // 16, real.H // 16)
    real.shapes(town)
    town.where["land"][real.PROMENADE:real.LOWER[1], real.LOWER[0]:real.LOWER[2]] = True

    def shape(*names):
        whole = np.logical_or.reduce([town.where[n] for n in names])
        return Image.fromarray(whole.astype("uint8") * 255).resize((s.w, s.h), Image.BOX).point(lambda v: 255 * (v > 100))
    s.shore(shape("land"))
    s.im.paste((150, 156, 168), (0, 0), shape("land"))
    s.im.paste((128, 134, 148), (0, 0), Image.fromarray(town.yards.astype("uint8") * 255).resize((s.w, s.h), Image.BOX))
    s.im.paste((112, 118, 132), (0, 0), shape("stone"))
    s.grass(shape("green"))
    s.paving(shape("slab"))
    road = shape("road")
    s.im.paste((64, 72, 80), (0, 0), road)
    s.im.paste((168, 168, 184), (0, 0), grown(road, -1))
    x0, top = real.VIADUCT
    a, b, c, d = s.at(x0, top, real.W, top + 240)
    s.d.rectangle((a, b, c, d), fill=(236, 236, 230), outline=NAVY)
    s.rails(x0, real.W, top + 90)

    def pool(points):
        m = Image.new("L", s.im.size)
        ImageDraw.Draw(m).polygon([s.at(*p) for p in points], fill=255)
        s.im.paste(NAVY, (0, 0), grown(m, 1))
        s.im.paste((72, 128, 208), (0, 0), m)
    pool(real.POOL)
    for x, y in ((2756, 1820), (2830, 1984), (2990, 2100), (3190, 2116), (3330, 2060)):
        pool([(x + 40 * math.cos(a), y + 28 * math.sin(a)) for a in np.linspace(0, 6.28, 14)])
    pink = (240, 152, 184)
    for y in (1128, 1400):
        for x in (real.AXIS - 122, real.AXIS + 122):
            u, v = s.at(x, y)
            s.d.ellipse((u - 4, v - 4, u + 4, v + 4), fill=pink, outline=NAVY)
    s.icon("jets", *real.FOUNTAIN)

    def block(x, base, wide, tall, fill=SLATE):
        a, p, b, q = s.at(x - wide / 2, base - tall, x + wide / 2, base)
        s.d.rectangle((a, p, b, q), fill=fill, outline=NAVY)
        for v in range(round(p) + 3, round(q) - 1, 3):
            s.d.line((a + 2, v, b - 2, v), fill=CYAN)
    greys = (SLATE, (120, 132, 156), (96, 104, 124))
    for n, (first, last, base, tall) in enumerate(((70, 1620, 280, 210), (1930, 3480, 280, 210), (240, 560, 530, 170), (740, 1130, 530, 170), (1230, 1620, 700, 130),
                                                   (1930, 2420, 690, 150), (2560, 3480, 545, 170), (70, 440, 1350, 190), (70, 440, 1610, 190), (3110, 3460, 1350, 190))):
        for k, x in enumerate(range(first, last, 116)):
            block(x, base, 84, tall - 34 * ((k + n) % 3), greys[(k * 2 + n) % 3])
    block(real.TOWER[0], real.TOWER[1], 130, 330)
    for x in (2412, 2782):
        block(x, 1446, 84, 250, greys[1])
    for x, base in ((378, 880), (626, 880), (2366, 880), (704, 1250), (928, 1250), (1164, 1250), (1428, 1250), (1536, 1250), (948, 1478), (1192, 1478), (1438, 1478), (1544, 1478)):
        block(x, base, 84, 110, greys[(x // 10) % 3])
    # the small shops, each with the colour of its own roof
    for x, base, roof in ((254, 880, (136, 132, 164)), (750, 880, RED), (1222, 880, (120, 88, 184)), (2234, 880, RED), (1040, 1250, (96, 108, 156)), (1304, 1250, (96, 108, 156)),
                          (1070, 1478, ORANGE), (1312, 1478, ORANGE), (2782, 1470, ORANGE), (788, 526, (96, 108, 156)), (1240, 1790, (96, 128, 172))):
        s.d.rectangle(s.at(x - 50, base - 80, x + 50, base), fill=(168, 112, 72), outline=NAVY)
        s.d.rectangle(s.at(x - 58, base - 92, x + 58, base - 40), fill=roof, outline=NAVY)
    s.d.rectangle(s.at(*real.SITE), fill=(140, 122, 108), outline=NAVY)
    for x in (212, 420):
        s.d.rectangle(s.at(x - 52, 1710, x + 52, 1786), fill=(88, 131, 176), outline=NAVY)
    for x in (48, 130, 664, 780):
        s.d.ellipse(s.at(x - 40, 1700, x + 40, 1786), fill=(228, 226, 224), outline=NAVY)
    for x in (1080, 1330):
        for i, c in enumerate((TEAL, RED, ORANGE)):
            s.d.rectangle(s.at(x - 80 + i * 54, 1900, x - 34 + i * 54, 1950), fill=c, outline=NAVY)
    s.icon("train", 2640, 850, "Port_Silver_Station")
    s.icon("bed", 2030, 850, ("Port_Silver_Hotel", "Port_Silver_Hotel_Corridor", "Port_Silver_Hotel_Room", "Port_Silver_Hotel_Room_Alexander", "Port_Silver_Hotel_Room_Olly_Ellie", "Port_Silver_Mirror_Room"))
    s.icon("hall", 1530, 850, "Port_Silver_Town_Hall")
    s.icon("home", 640, 480, "Port_Silver_Flats")
    s.icon("shop", 830, 1210, "Port_Silver_Card_Mart")
    s.icon("cup", 830, 1430, "Port_Silver_Food_Hall")
    s.icon("gift", 890, 850, "Port_Silver_Gift_Shop")
    s.icon("fork", 2510, 1720, "Port_Silver_Restaurant")
    s.icon("trophy", 2115, 1420, ("Neo_Tournament_Reception", "Neo_Tournament_Hall"), GOLD)
    s.icon("b", 2600, 1230)
    s.icon("note", 2010, 1180)
    s.icon("leaf", 2212, 1180)
    s.icon("crane", 230, 1960)
    s.icon("crane", 560, 1960)
    s.icon("crane", 880, 1960)
    s.icon("crane", 3300, 1510)
    s.icon("anchor", real.HARBOUR_OFFICE, 1760)
    s.icon("liner", 480, 2230)
    s.icon("liner", 2160, 2170)
    s.icon("rod", 3124, 1740)
    return s


def lake():
    import map_silver_lake as m

    s = Sheet("Port_Silver_Lake", 512, 352, 0.2)
    town = m.Town("Port_Silver_Lake", m.W // 16, m.H // 16, seed=5)
    m.shapes(town)

    def shape(*names):
        whole = np.logical_or.reduce([town.where[n] for n in names])
        return Image.fromarray(whole.astype("uint8") * 255).resize((s.w, s.h), Image.BOX).point(lambda v: 255 * (v > 110))
    s.forest(Image.new("L", s.im.size, 255))
    s.grass(shape("open"))
    s.track(shape("path"))
    wet = shape("lake", "land", "stream")
    fresh = Sheet("", s.w, s.h, 1).im
    s.im.paste((40, 88, 40), (0, 0), grown(wet, 1))
    s.im.paste((136, 192, 240), (0, 0), wet)
    s.im.paste(fresh, (0, 0), grown(wet, -2))
    isle = shape("land")
    s.shore(isle)
    s.grass(isle)
    x, y0, y1 = m.PIER
    s.wood(x - 22, y0, x + 22, y1)
    s.wood(*m.JETTY)
    x = m.CX + m.PATH[0]
    s.wood(x - 34, m.CY - 34, x + 34, m.CY + 34)
    s.icon("jets", *m.FOUNTAIN)
    s.icon("rod", m.PIER[0], m.PIER[2])
    s.icon("oars", 720, 780)
    s.icon("basket", *m.PICNIC)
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

DIRT, CRAG, LYING = (204, 168, 124), (164, 128, 108), (240, 246, 255)


def mountain(name, scale):
    """The bottom or the top of Goldridge: its shelves one above the other in dirt and rock, with whatever lies or grows on them."""
    import map_goldridge as real

    town = real.MAPS[name]()
    s = Sheet(name, round(town.w * scale), round(town.h * scale), scale)
    cold = "snow" in town.phone

    def shape(mask, least=110):
        return Image.fromarray(mask.astype("uint8") * 255).resize((s.w, s.h), Image.BOX).point(lambda v: 255 * (v > least))
    if "land" in town.phone:
        s.shore(shape(town.phone["land"]))
        s.im.paste(DIRT, (0, 0), shape(town.phone["slab"]))
    else:
        s.im.paste(DIRT, (0, 0, s.w, s.h))
    tall = max(3, round(real.TALL * scale * 0.6))
    for step, colour in [(m, DIRT) for m in town.phone["steps"]] + [(town.phone["crags"], CRAG)]:
        top = shape(step)
        for by, side in ((tall + 1, (88, 60, 48)), (tall, (140, 100, 80))):
            for k in range(by + 1):
                s.im.paste(side, (0, k), top)
        s.im.paste(colour, (0, 0), top)
        s.im.paste((248, 252, 255) if cold else (232, 204, 164), (0, 0), ImageChops.subtract(top, grown(top, -1)))
    walls = Image.new("L", (s.w, s.h), 0)
    for step in town.phone["steps"] + [town.phone["crags"]]:
        top = shape(step)
        under = Image.new("L", (s.w, s.h), 0)
        for k in range(tall + 2):
            under.paste(255, (0, k), top)
        walls = ImageChops.subtract(ImageChops.lighter(walls, under), top)
    if cold:
        s.im.paste(LYING, (0, 0), ImageChops.subtract(shape(town.phone["snow"]), walls))
    else:
        s.grass(ImageChops.subtract(shape(town.phone["green"]), walls))
    s.paving(shape(town.phone["path"]))
    if "wet" in town.phone:
        s.im.paste((88, 160, 232), (0, 0), shape(town.phone["wet"]))
    for tree in town.trees:
        s.fir(tree[1] * 16 + 24, tree[2] * 16 + 40, cold)
    return s


def fir(self, x, y, cold=False):
    x, y = self.at(x, y)
    for i, row in enumerate(("..G..", ".GGG.", "..G..", ".GGG.", "GGGGG", "..B..")):
        for c, k in enumerate(row):
            if k != "." and 0 <= x - 2 + c < self.w and 0 <= y - 4 + i < self.h:
                self.im.putpixel((x - 2 + c, y - 4 + i), {"G": (208, 230, 240) if cold and i in (0, 1, 3) else (24, 96, 80), "B": (112, 72, 24)}[k])


Sheet.fir = fir


def rope(s, *points):
    s.d.line([s.at(*p) for p in points], fill=NAVY, width=1)


def gold_harbour():
    from map_goldridge import EDGES, MID, QUAY, STREAM

    s = mountain("Goldridge_Harbour", 0.2)
    for level, row in enumerate(((320, 450, 580, 1610, 1830, 1944), (790, 920, 1210, 1330, 1440, 1800, 1920), (500, 620, 840, 960, 1090, 1220, 1390, 1800), (620, 950, 1250))):
        for i, x in enumerate(row):
            s.house(x - 34, EDGES[level](x) - 150, (TEAL, RED, SLATE)[(i + level) % 3])
    s.wood(MID - 35, QUAY, MID + 35, 2352)
    s.rails(0, 690, 1096)
    rope(s, (1420, 470), (1530, 240), (1610, 0))
    s.icon("crane", 800, 460)
    s.icon("tower", 1420, 460, paint=ORANGE)
    s.icon("bed", 940, 1470, ("Goldridge_Inn", "Goldridge_Inn_Room"))
    s.icon("shop", 1190, 1470, "Goldridge_Card_Shop")
    s.icon("train", 420, 1104)
    s.icon("fish", 530, 1830, ("Goldridge_Aquarium", "Goldridge_Aquarium_Tunnel"))
    s.icon("stall", 1284, 1800)
    s.icon("cup", 740, 1950)
    s.icon("rod", MID, 2330)
    s.icon("liner", 1290, 2260)
    return s


def gold_ridge():
    s = mountain("Goldridge_Ridge", 0.25)
    rope(s, (284, 550), (190, 850), (110, 1280))
    for x in (520, 724):
        s.house(x - 34, 540, SLATE)
    s.icon("tower", 340, 570, paint=ORANGE)
    s.icon("trophy", 1150, 530, "Goldridge_Arena")
    s.icon("stage", 1150, 800)
    s.icon("leaf", 833, 880)
    return s


def gold_mine():
    import map_goldridge as real

    town = real.mine()
    s = Sheet("Goldridge_Mine", 480, 320, 0.4)

    def shape(mask):
        return Image.fromarray(mask.astype("uint8") * 255).resize((s.w, s.h), Image.BOX).point(lambda v: 255 * (v > 110))
    s.im.paste((56, 43, 62), (0, 0, s.w, s.h))
    cave = shape(town.phone["cave"])
    s.im.paste(SLATE, (0, 0), grown(cave, 2))
    s.im.paste((150, 118, 90), (0, 0), cave)
    s.d.line([s.at(*p) for p in real.TRACK], fill=GOLD, width=3)
    s.icon("crane", 930, 380)
    s.icon("mind", 560, 165, paint=CYAN)
    return s


if __name__ == "__main__":
    folder = sys.argv[2].rstrip("/\\") + "/" if "--look" in sys.argv else FOLDER
    names = [a for a in sys.argv[1:] if a in globals()]
    for make in [globals()[n] for n in names] or (city, lake, island, gold_harbour, gold_ridge, gold_mine):
        make().save(folder)
