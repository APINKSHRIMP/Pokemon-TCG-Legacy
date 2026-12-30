"""Port Silver: a grey, built-up port city.

Every street is dead straight and every corner square. The railway comes in from the right on the white brick viaduct and
stops behind the station. The main street runs from edge to edge, closed at both ends; Quay Street goes off it round the
shops, the fountain, the Neo hall and the Bakushin tower. The flats stand on a lane in the north-west, the container port
lies along the bottom left, the ferry and the small boats in the middle, and the grey rock pool at the bottom right. From the fountain it is one straight walk between the
towers up to the lake. Whatever can be entered has a doormat and light in its door; everything else has its shutter down or stands behind a wall. In the south-east corner
they are still building.
"""
import math
from random import Random

import numpy as np
from PIL import ImageDraw

import map_southern_island as isl
import rocks
from city_blocks import TOWERS, doormat, kerb_wall, shop, shutter, tower, things, viaduct, wall, wall_down
from city_kit import HALF, PAVING, City, along, drawn, flip, lit_windows, noise, picture_of, quay_wall, shift
from planes import INK, RED as RED_STRIPE, plane
from room_kit import PROJECT, Image
from drawn import reduce
from town_kit import PAINT, _tree_art_cached, ch, recolour, soften, split_shadow

W, H = 3520, 2400
STREET, QUAY_STREET = 980, 1560                   # the middle of the two long streets
WEST, EAST = 572, 2955                            # and of the two that join them
MAIN = [(-80, STREET), (W + 80, STREET)]
QUAY = [(WEST, STREET), (WEST, QUAY_STREET), (EAST, QUAY_STREET), (EAST, STREET)]
LANE = [(1082, STREET), (1082, 600), (250, 600)]
DRIVE = [(1000, QUAY_STREET), (1000, 1670)]
KERB = 12                                         # how round the corners of the kerbs are
AXIS = 1760                                       # the lake path, the avenue and the fountain, all in one line
FOUNTAIN = (AXIS, 1268)
PORT = (0, 1632, 1560, 2080)
PROMENADE = 1780
SQUARE = (1604, 1068, 2324, 1490)
CAR_PARK = (2820, 806, 3490, 872)
LOWER = (1560, 1806, 2640, 1884)
PIER = (1990, 2054, 2270)                         # left, right, how far out
ROCKS = 2640                                      # from here on the coast is rock
STREET_EDGE = 1632                                # where the town ends above the port and the rocks
HARBOUR_OFFICE = 1098
SHORE = [(2636, 1600), (3580, 1600), (3580, 2216), (3004, 2216), (2972, 2178), (2716, 2178), (2636, 2098)]
POOL = (2804, 1788, 3268, 1968)                   # all square, with the same way round it on every side
RIM = 7                                           # its stone edge
LEDGE = (3432, 1684, 3580, 2064)
REACH, SINKS = 48, 60                             # how far from the water you can still cast
VIADUCT = (2480, 560)                             # its end, and its upper edge
CROSSINGS = [(0, x) for x in (890, 1530, AXIS, 2030, 2640)] + [(2, x) for x in (860, AXIS, 2115, 2600)]     # the street, and where: at the doors
WALL_NORTH, WALL_SOUTH = 1110, 1670           # the foot of the walls that turn their back on a street
SITE = (3044, 1404, 3520, 1632)                   # where they are still building

STATION, HOTEL, TOWN_HALL, FLATS = (2640, 884), (2030, 884), (1530, 884), (640, 526)
MART, FOOD, GIFTS, PIER_NINE, NEO, TOWER = (815, 1250), (815, 1478), (890, 884), (2510, 1732), (2115, 1478), (2600, 1446)
CONCRETE, ROCK = (168, 172, 180), (166, 172, 190)
BLUE, GREEN, RED = (92, 128, 190), (92, 150, 110), (196, 92, 80)


def shapes(t):
    t.start()
    w = t.where
    for points, half, dashes in ((MAIN, HALF, True), (QUAY, HALF, True), (LANE, 34, False), (DRIVE, 34, False)):
        t.road(points, half, 0, dashes)
    w["road"] |= t.drawing(("box", 2850, 872, 3400, 908), ("box", 3300, 872, 3372, STREET))
    w["road"] = rounded(w["road"], KERB)
    high = t.drawing(("box", 0, 0, W, STREET_EDGE), ("box", *PORT), ("box", PORT[2], STREET_EDGE, ROCKS, PROMENADE))
    t.concrete = t.drawing(("box", PORT[0], PORT[1] + 20, PORT[2], PORT[3]), ("box", *CAR_PARK))
    t.cobbled = t.drawing(("box", *SQUARE), ("box", PORT[2] + 1, STREET_EDGE, ROCKS, PROMENADE))
    w["slab"] |= t.concrete | t.cobbled
    w["walk"] |= t.drawing(("box", *LOWER), ("box", PIER[0], LOWER[3] - 4, PIER[1], PIER[2]))
    # the only grass: along the path to the lake
    green = t.drawing(("box", AXIS - 92, 0, AXIS - 33, 430), ("box", AXIS + 33, 0, AXIS + 92, 430))
    w["walk"] |= high & ~green
    stone = isl.blob(t, SHORE, noise(t, 46, 5), 9, 0.14)
    low = stone | t.drawing(("box", *LOWER), ("box", PIER[0], LOWER[3] - 4, PIER[1], PIER[2]))
    w.update(high=high, low=low & ~high, land=high | low, stone=stone & ~high & ~t.drawing(("box", LOWER[0], PROMENADE, LOWER[2], LOWER[3])), green=green)
    t.yards = t.drawing(("box", 0, 0, AXIS - 104, 540), ("box", 0, 540, 176, 880), ("box", 180, 684, 1014, 880), ("box", 1152, 540, AXIS - 104, 872),
                        ("box", AXIS + 104, 0, W, 560), ("box", AXIS + 104, 560, 2470, 872), ("box", 0, WALL_NORTH, 486, WALL_SOUTH), ("box", 3046, WALL_NORTH, W, STREET_EDGE),
                        ("box", 660, WALL_NORTH, 1590, 1240), ("box", 760, 1340, 1590, 1470), ("box", 2336, WALL_NORTH, 2860, 1430))


def spread(m, r):
    """Everything within r pixels of m; the edge of the map goes on beyond it."""
    wide = np.pad(m, r, mode="edge")
    out = np.zeros_like(wide)
    for dy in range(-r, r + 1):
        reach = math.isqrt(r * r - dy * dy)
        run = np.cumsum(np.pad(wide, ((0, 0), (reach + 1, reach))), axis=1, dtype=np.int32)
        out |= shift(run[:, 2 * reach + 1:] > run[:, :-2 * reach - 1], 0, dy)
    return out[r:-r, r:-r]


def rounded(m, r):
    """The same shape with every corner, inside and outside, r pixels round."""
    m = ~spread(~spread(m, r), r)
    return spread(~spread(~m, r), r)


def quiet(w, h, colour, seed, every=700):
    """Calm ground of one colour, with a small mark here and there."""
    rng = Random(seed)
    im = Image.new("RGBA", (w, h), colour + (255,))
    d = ImageDraw.Draw(im)
    dark, light = (tuple(round(v * k) for v in colour) + (255,) for k in (0.92, 1.05))
    for _ in range(w * h // every):
        x, y, long = rng.randrange(w), rng.randrange(h), rng.randint(2, 5)
        d.line((x, y, x + long, y), fill=dark)
        d.line((x + 1, y + 1, x + long + 1, y + 1), fill=light)
    return im


# -- buildings -----------------------------------------------------------------------------------------
KINDS = (("balconies", None), ("dark_round", None), ("vats", None), ("old_grey", None), ("glass", None), ("old_green", None), ("wave", None), ("dark", None), ("hoist", None),
         ("gardens", None), ("glass_round", None), ("old_red", None), ("white", None), ("dark_stepped", None), ("beacon", None), ("old_sand", None), ("leaning", None),
         ("tanks", None), ("round", "steel"), ("dark_twin", None), ("cream", "concrete"), ("stepped", None), ("office", "slate"))
NO_DOOR = ("vats", "hoist", "tanks", "beacon")
REDS = ("brick", "old_red", "tanks")


def skyline(t, x0, x1, base, room, least=0.7, wide=(104, 118), edge=False):
    """A row of shut towers from x0 to x1, at most `room` high, none like any other in sight. `edge`: rather the ones
    that have no door at all."""
    rng = Random(x0 * 31 + base)
    widths = []
    while sum(widths) + 7 * len(widths) + wide[0] <= x1 - x0:
        widths.append(min(rng.randint(*wide), x1 - x0 - sum(widths) - 7 * len(widths)))
    gap = (x1 - x0 - sum(widths)) / len(widths)
    x = x0 + gap / 2
    for w in widths:
        cx = x + w / 2

        def near(kind, family=()):
            return min([math.hypot(cx - u, (base - v) * 1.3) for k, u, v in t.placed if k == kind or k in family] + [900])
        kind, colour = max((k for k in KINDS if TOWERS[k[0]][2] or room > 250), key=lambda k: near(k[0]) + (rng.random() + (0.8 if edge and k[0] in NO_DOOR else 0)) * 150 - (400 if k[0] in REDS and near(k[0], REDS) < 330 else 0))
        t.stand(kind, cx, base, w, room * rng.uniform(least, 1), colour)
        x += w + gap


class Port(City):
    paving = recolour(PAVING, lambda c: (sum(c) / 3 * 0.93, sum(c) / 3 * 0.95, sum(c) / 3 * 1.0))
    cobbles = recolour(soften(ch(4, 52, 8, 54, False), 0.62), lambda c: tuple(min(v * 0.4 + sum(c) / 3 * 0.6 * k, 199 + 3 * i) - 8 for i, (v, k) in enumerate(zip(c, (0.96, 0.99, 1.05)))))

    def __init__(self, *size):
        super().__init__(*size)
        self.roofs = []          # (middle of the roof, its height on the map, base, width, height) of every building
        self.mats = []
        self.placed = []         # (kind, middle, base) of every tower

    def road(self, points, half=HALF, walk=0, dashes=True):
        """Straight pieces with square corners; each is a road of its own."""
        for i, ((x0, y0), (x1, y1)) in enumerate(zip(points, points[1:])):
            start, end = half * (i > 0), half * (i < len(points) - 2)
            dx, dy = (x1 > x0) - (x1 < x0), (y1 > y0) - (y1 < y0)
            u0, v0, u1, v1 = x0 - dx * start, y0 - dy * start, x1 + dx * end, y1 + dy * end
            across, down = half * (dy != 0), half * (dx != 0)
            self.where["road"] |= self.drawing(("box", min(u0, u1) - across, min(v0, v1) - down, max(u0, u1) + across, max(v0, v1) + down))
            self.roads.append(([p[:2] for p in along([(x0, y0), (x1, y1)], 8)] + [(x1, y1)], half, dashes))

    def junction(self, x, y, line, reach=64):
        """No dashes where another road comes in, nor on a crossing."""
        return super().junction(x, y, line, reach) or any(self.roads[n][0] is line and abs(x - at) < 34 for n, at in CROSSINGS)

    def street_lamp(self, x, base, *more):
        super().street_lamp(x, base, *more)
        self.take(x - 64, base - 46, x + 64, base + 30)

    def stand_up(self, im, cx, base, share=0.42, top=0.2, roof=0.12, glow=None):
        self.front(im, cx, base, path=0, glow=glow or lit_windows(im, self.rng, share, top, 84))
        self.roofs += [(round(cx), round(base - im.height * (1 - roof)), base, im.width, im.height)]

    def stand(self, kind, cx, base, wide, tall, colour=None, **more):
        """A tower nobody can go into."""
        if not TOWERS[kind][2]:                 # it can't be made lower, only smaller
            whole = things(TOWERS[kind][0])[TOWERS[kind][1] - 1]
            wide = min(wide, math.floor(tall * whole.width / whole.height))
        self.placed.append((kind, cx, base))
        self.stand_up(tower(kind, wide, tall, colour), cx, base, **more)

    def closed_shop(self, kind, cx, base, wide=140):
        """One of the small shops, shut: a light upstairs, and whatever hangs outside."""
        im = shop(kind, wide)
        self.stand_up(im, cx, base, glow=shop_glow(im, kind, lit_windows(im, self.rng, 0.5, 0.1, 214)))

    def open_shop(self, im, at, target, mat=BLUE, size=(30, 14), door=None, **more):
        """A place you can go into: its door is lit and has a mat in front of it."""
        self.front(im, *at, target=target, path=0, size=size, share=more.pop("share", 1), **more)
        self.roofs += [(round(at[0]), round(at[1] - im.height * 0.86), at[1], im.width, im.height)]
        glow = self.fronts[-1][4]
        if door:
            ImageDraw.Draw(glow).rectangle((im.width // 2 - door[0] // 2, im.height - door[1], im.width // 2 + door[0] // 2, im.height - 5), fill=(255, 226, 150, 255))
        self.mats.append((at, mat))
        self.take(at[0] - 40, at[1] - 4, at[0] + 40, at[1] + 60)


LIGHTS = {  # what shines on a shop, in shares of the picture
    "arcade": ((0.24, 0.20, 0.78, 0.44), (0.36, 0.70, 0.42, 0.87), (0.60, 0.70, 0.66, 0.87)), "noodles": ((0.09, 0.58, 0.19, 0.74), (0.82, 0.58, 0.92, 0.74)),
    "coffee": ((0.51, 0.65, 0.57, 0.74),), "bakery": ((0.72, 0.72, 0.86, 0.84),), "toys": ((0.10, 0.74, 0.31, 0.88), (0.68, 0.74, 0.89, 0.88), (0.41, 0.72, 0.59, 0.97), (0.10, 0.44, 0.90, 0.60)),
}


def shop_glow(im, kind, glow):
    """Lanterns, neon and the windows that are left on: their bright parts shine in their own colours."""
    px, out = np.asarray(im), np.array(glow)
    for x0, y0, x1, y1 in LIGHTS.get(kind, ()):
        part = (slice(round(y0 * im.height), round(y1 * im.height)), slice(round(x0 * im.width), round(x1 * im.width)))
        here = px[part]
        bright = (here[:, :, 3] > 200) & (here[:, :, :3].max(axis=2) > (205 if kind != "toys" else 120))
        out[part][bright] = here[bright]
    return Image.fromarray(out)


def buildings(t):
    # the doors that open, and what stands right beside them
    flats = tower("brick", 126, 306, shut=False)
    t.placed.append(("brick", *FLATS))
    t.open_shop(flats, FLATS, "Port_Silver_Flats", RED, door=(26, 21), share=0.6)
    toys = shop("toys", 142)
    t.open_shop(toys, GIFTS, "Port_Silver_Gift_Shop", GREEN, glow=shop_glow(toys, "toys", lit_windows(toys, t.rng, 0)))
    t.open_shop(drawn("204_public_buildings", 4, 172, colours=44), TOWN_HALL, "Port_Silver_Town_Hall", BLUE, door=(22, 22))
    t.open_shop(drawn("27b_hotel", 1, 252, colours=48), HOTEL, "Port_Silver_Hotel", RED, door=(24, 20))
    t.open_shop(drawn("238_station_front", 1, 308, colours=48), STATION, "Port_Silver_Station", BLUE, size=(44, 14), door=(94, 26))
    t.open_shop(card_mart(), MART, "Port_Silver_Card_Mart", BLUE, door=(24, 26))
    t.open_shop(drawn("07_city_buildings", 3, 156), FOOD, "Port_Silver_Food_Hall", GREEN)
    t.open_shop(drawn("08_tournament_hall", 1, 310), NEO, "Neo_Tournament_Reception", None, size=(40, 16), top=0.4)
    t.open_shop(drawn("07_city_buildings", 4, 158), PIER_NINE, "Port_Silver_Restaurant", BLUE, door=(26, 24))
    t.stand("dark_twin", *TOWER, 168, 424, share=0.55)
    # the main street, upper side
    t.closed_shop("bikes", 254, 884, 138)
    t.stand("old_grey", 378, 884, 98, 160)
    t.stand_up(drawn("204_public_buildings", 6, 138), 502, 884)
    t.stand("dark", 626, 884, 98, 166)
    t.closed_shop("books", 750, 884, 136)
    t.closed_shop("arcade", 1222, 884, 130)
    t.stand_up(shutter_of(drawn("27b_hotel", 3, 150), (0.38, 0.74, 0.62, 0.975)), 1364, 884)
    t.closed_shop("flowers", 2234, 884, 142)
    t.stand("wave", 2366, 884, 102, 168)
    # the shopping lane, both sides of it
    t.stand("old_sand", 704, 1250, 92, 146)
    t.stand("dark_round", 928, 1250, 98, 142)
    t.closed_shop("clothes", 1040, 1250, 108)
    t.stand_up(tower("terrace", 128), 1164, 1250)
    t.closed_shop("records", 1304, 1250)
    t.stand("vats", 1428, 1250, 98, 148)
    t.stand("round", 1536, 1250, 104, 140, "steel")
    t.stand("glass", 948, 1478, 98, 140)
    t.closed_shop("bakery", 1070, 1478)
    t.stand("old_green", 1192, 1478, 92, 142)
    t.closed_shop("noodles", 1312, 1478)
    t.stand("dark_stepped", 1438, 1478, 98, 146)
    t.stand("beacon", 1544, 1478, 96, 140)
    # the offices
    t.stand("glass_round", 2414, 1450, 118, 336)
    t.closed_shop("coffee", 2782, 1478)
    skyline(t, 2700, 2862, 1318, 206, wide=(76, 82))
    skyline(t, 2340, 2508, 1240, 128, wide=(76, 80))
    # a launderette among the flats
    t.closed_shop("laundry", 788, 526)
    t.stand("old_red", 788, 402, 104, 210)
    skyline(t, 8, 566, 526, 292)
    skyline(t, 868, 1140, 526, 292)
    # behind everything: towers all round
    skyline(t, 8, AXIS - 104, 292, 288, edge=True)
    skyline(t, AXIS + 106, W - 6, 292, 288, edge=True)
    skyline(t, 1160, AXIS - 104, 526, 240)
    skyline(t, 1160, AXIS - 104, 716, 190)
    skyline(t, AXIS + 106, 2470, 526, 215)
    skyline(t, AXIS + 106, 2470, 716, 190)
    skyline(t, 2486, W - 6, 526, 270, edge=True)
    skyline(t, 8, 168, 700, 170, wide=(76, 80), edge=True)
    skyline(t, 8, 168, 880, 160, wide=(76, 80), edge=True)
    skyline(t, 8, 482, 1352, 236, edge=True)
    skyline(t, 8, 482, 1626, 256, edge=True)
    skyline(t, 3052, W - 6, 1352, 236, edge=True)
    # the port's own
    for n, x in ((2, 212), (3, 420)):
        t.stand_up(drawn("35_warehouses", n, 128), x, 1786)
    t.stand_up(shutter_of(drawn("07_city_buildings", 1, 140), (0.37, 0.80, 0.63, 0.965)), HARBOUR_OFFICE, 1800)
    t.closed_shop("fish", 1240, 1800, 136)
    for n, x, wide in ((3, 48, 78), (3, 130, 78), (2, 502, 56), (1, 664, 104), (1, 780, 104)):
        im = drawn("237_industry", n, wide)
        t.stand_up(im, x, 1792, glow=Image.new("RGBA", im.size))


def shutter_of(im, box):
    x0, y0, x1, y1 = box
    return shutter(im, (x0 * im.width, y0 * im.height, x1 * im.width, y1 * im.height))


def back_walls(t):
    """The walls that buildings stand in front of."""
    wall(t, 180, 1012, 706)
    wall(t, 0, 490, WALL_NORTH, "low", (250,), 7)
    wall(t, 654, 1598, WALL_NORTH, "brick")
    wall(t, 734, 1598, 1368, "brick")
    wall(t, 2330, 2876, WALL_NORTH, "low")
    wall(t, 3040, W, WALL_NORTH, "low", (3282,), 7)
    wall(t, SITE[0], W, SITE[1])
    # the port's, open where the lorries go in
    wall(t, 0, 952, WALL_SOUTH)
    wall(t, 1048, PORT[2], WALL_SOUTH, gates=(1424,), gate=7)


def fences(t):
    """Everything else that stands between the street and what is private."""
    wall(t, 0, 176, 902)
    # the flats, behind brick and railings
    wall(t, 176, 572, 544, "brick", (300, 450))
    wall(t, 864, 1150, 544, "brick", (1006,))
    wall_down(t, 574, 470, 544)
    wall_down(t, 862, 470, 544)
    close_gaps(t, 526, 574, 862)
    wall_down(t, 176, 506, 902)
    wall_down(t, 1014, 668, 888)
    wall_down(t, 1150, 506, 888)
    # up to the lake
    for x in (AXIS - 98, AXIS + 98):
        wall_down(t, x, 8, 884)
    close_gaps(t, 884, 180, 1014)
    close_gaps(t, 884, 1154, AXIS - 98)
    close_gaps(t, 884, AXIS + 98, 2496)
    # south of the main street
    wall_down(t, 490, WALL_NORTH - 40, WALL_SOUTH)
    wall_down(t, 3040, WALL_NORTH - 40, SITE[1])
    for x in (654, 1598):
        wall_down(t, x, WALL_NORTH - 40, 1252)
    for x in (734, 1598):
        wall_down(t, x, 1330, 1480)
    close_gaps(t, 1250, 654, 1598)
    close_gaps(t, 1478, 734, 1598)
    # the offices
    for x in (2330, 2870):
        wall_down(t, x, WALL_NORTH - 40, 1480)
    for x in (2508, 2692):
        wall_down(t, x, 1400, 1480)
    wall(t, 2330, 2508, 1478, "low", (2414,))
    close_gaps(t, 1478, 2692, 2870)
    road_ends(t)


def road_ends(t):
    """The main street is shut at both ends: barriers right across it, and a hut for whoever minds them."""
    block, bar = drawn("235_road_ends", 1, 34), drawn("226_walls_gates", 9, 52)
    for x, side in ((22, 1), (W - 22, -1)):
        wall_down(t, x, 890, STREET - 38)
        wall_down(t, x, STREET + 42, WALL_NORTH)
        for y in (STREET - 14, STREET + 14, STREET + 42):
            t.ground.alpha_composite(block, (x - block.width // 2, y - block.height))
        t.solid(x - 17, STREET - 50, 34, 100)
        t.take(x - 20, STREET - 60, x + 20, STREET + 50)
        for y in (STREET - 12, STREET + 34):
            t.thing(flip(bar) if side < 0 else bar, x + side * 50, y, depth=12)
    hut(t, 72, 930)


def hut(t, x, base):
    im = drawn("226_walls_gates", 8, 58)
    t.build(im, x, base, depth=34, glow=lit_windows(im, t.rng, 1, 0.2, 150))
    t.take(x - 32, base - im.height, x + 32, base + 6)


def building_site(t):
    """A corner where the next tower goes up, behind its hoarding."""
    x0, y0, x1, y1 = SITE
    earth = soften(reduce(things("244_mountain_ground_tiles")[0], (48, 48), 12), 0.5)
    earth = recolour(earth, lambda c: tuple(sum(c) / 3 * 0.42 + v * 0.58 + 14 for v in c))
    t.pave(earth, x0 + 8, y0 + 3, x1, y1 - 8)
    wall(t, x0, x1, y1, "hoarding")
    wall_down(t, 3040, y0 - 42, y1, "hoarding")
    for n, x, base, wide in ((3, 3126, 1586, 112), (3, 3446, 1562, 104), (7, 3216, 1590, 58), (4, 3398, 1592, 44), (8, 3076, 1462, 24), (5, 3250, 1596, 14), (6, 3372, 1598, 12)):
        im = drawn("227_building_site", n, wide)
        t.thing(flip(im) if x > 3400 else im, x, base)
    crane = site_crane()
    t.build(crane, 3316, 1574, depth=40, inset=30)


def site_crane():
    """The small crane of the sheet with a taller mast."""
    im = things("227_building_site")[1]
    px = np.array(im)
    pink = (px[:, :, 0].astype(int) > px[:, :, 1] + 90) & (px[:, :, 2].astype(int) > px[:, :, 1] + 60)
    px[pink] = 0
    im = Image.fromarray(px)
    cell, more = (214, 302), 3                  # one cross of the mast, and how many to add
    tall = cell[1] - cell[0]
    out = Image.new("RGBA", (im.width, im.height + tall * more))
    mast = im.crop((88, cell[0], 215, cell[1]))
    out.paste(im.crop((0, 0, im.width, cell[0])), (0, 0))
    out.alpha_composite(im.crop((215, cell[0], im.width, cell[1])), (215, cell[0]))
    for k in range(more):
        out.paste(mast, (88, cell[0] + k * tall))
    out.alpha_composite(im.crop((0, cell[0], 215, im.height)), (0, cell[0] + more * tall))
    return reduce(out, (150, round(out.height * 150 / out.width)), 32)


def close_gaps(t, base, x0, x1):
    """Walls between the houses of a row, so that nobody gets behind them."""
    at = x0
    for left, right in sorted((cx - im.width / 2, cx + im.width / 2) for im, cx, b, _, _ in t.fronts if abs(b - base) < 9 and x0 - 20 < cx < x1 + 20) + [(x1, x1)]:
        if left - at > 3:
            wall(t, round(at) - 1, round(left) + 1, base - 4)
        at = max(at, right)


def card_mart():
    """A bright blue shop with three cards standing on its roof."""
    im = drawn("30_city_shops", 3, 116)
    px = im.load()
    roof = px[14, 36]
    for y in range(0, 52):
        for x in range(20, 96):
            r, g, b, a = px[x, y]
            if y < 24:
                px[x, y] = (0, 0, 0, 0)
            elif y < 52 and not (y > 46 and b < 120):
                px[x, y] = roof if y > 27 else (30, 28, 70, 255) if y == 24 else (176, 204, 240, 255)
    d = ImageDraw.Draw(im)
    for i, (x, lift, colour) in enumerate(((28, 4, (70, 130, 216)), (68, 4, (214, 76, 70)), (47, 0, (240, 188, 62)))):
        d.rounded_rectangle((x, 6 + lift, x + 21, 38 + lift), 2, fill=(248, 246, 236, 255), outline=(30, 28, 70, 255))
        d.rectangle((x + 3, 9 + lift, x + 18, 35 + lift), fill=colour + (255,))
        d.rectangle((x + 5, 12 + lift, x + 16, 21 + lift), fill=(250, 244, 220, 255))
        for y in (25, 29, 32):
            d.line((x + 5, y + lift, x + 15, y + lift), fill=tuple(round(v * 0.72) for v in colour) + (255,))
    return im


def land(t):
    """The sea, the streets, the closed yards, and the walls between high and low ground."""
    w = t.where
    isl.sea(t)
    t.fill("grass", 0, 0, t.w, t.h, picture_of(w["green"]))
    for k in ("walk", "slab", "road"):
        w[k] &= w["land"]
    w["walk"] &= ~w["stone"]
    paved = t.pattern(t.cobbles, t.w, t.h)
    paved.paste(quiet(t.w, t.h, CONCRETE, 3), (0, 0), picture_of(t.concrete))
    t.lay_streets(paved)
    border(t, t.cobbled & ~w["road"])
    px = np.array(t.ground)
    dim = t.yards & ~w["road"]
    px[dim, :3] = np.round(px[dim, :3] * np.array((0.83, 0.84, 0.87)))
    t.ground = Image.fromarray(px)
    xs = np.indices((t.h, t.w))[1]
    face = quay_wall(t, w["high"] & (xs < ROCKS), level=w["high"]) & ~w["high"]
    lower = t.drawing(("box", *LOWER), ("box", PIER[0], LOWER[3] - 4, PIER[1], PIER[2]))
    quay_wall(t, lower & (xs < ROCKS - 6), 24, w["low"])
    t.face = face
    t.grass = w["green"]
    for x in (1700, 2300):
        stairs(t, x)
    t.open = [(1660, PROMENADE - 14, 1740, LOWER[1] + 14), (2260, PROMENADE - 14, 2340, LOWER[1] + 14)]


def border(t, m):
    """A light stone edge round a square, where it meets the pavement."""
    px = np.array(t.ground)
    here = m & shift(t.hard, 6, 0) & shift(t.hard, -6, 0) & shift(t.hard, 0, 6) & shift(t.hard, 0, -6)
    for by, colour in ((5, (150, 156, 164, 255)), (4, (206, 210, 214, 255)), (1, (112, 118, 126, 255))):
        px[rocks.edge_of(m, by) & here] = colour
    t.ground = Image.fromarray(px)


def stairs(t, cx):
    """From the promenade down to the lower quay."""
    im = drawn("34_quay_set", 6, 96)
    t.ground.alpha_composite(im, (cx - 48, PROMENADE - 12))
    for x in (cx - 48, cx + 34):
        t.solid(x, PROMENADE - 8, 14, im.height - 8)
    t.take(cx - 50, PROMENADE - 30, cx + 50, LOWER[1] + 40)


def shore(t):
    """The rock pool: bare grey rock down to the water, one long ledge at the side, and room to stand and fish all round."""
    stone, side = t.where["stone"], np.indices((t.h, t.w))[1] >= ROCKS
    calm = np.array(quiet(t.w, t.h, ROCK, 9, 1100))

    def smooth(m, light=1.0):
        px = np.array(t.ground)
        inside = m & shift(m, 3, 0) & shift(m, -3, 0) & shift(m, 0, 3) & shift(m, 0, -3)
        px[inside, :3] = np.round(calm[inside, :3] * light)
        t.ground = Image.fromarray(px)
    t.face |= rocks.raise_rock(t, stone, 17, shade=False)
    smooth(stone)
    t.face |= rocks.raise_rock(t, t.where["high"] & side, rocks.STEP, paint_top=False) & stone
    t.shelf = rounded(t.drawing(("box", *LEDGE)), 20) & stone
    t.face |= rocks.raise_rock(t, t.shelf)
    smooth(t.shelf, 1.07)
    t.shelf_edges = t.shelf & ~(shift(t.shelf, 7, 0) & shift(t.shelf, -7, 0) & shift(t.shelf, 0, 5))
    t.open += [rocks.steps_up(t, 3478, LEDGE[3] + 38, 66), rocks.steps_up(t, 2740, STREET_EDGE + 38, 92), rocks.steps_up(t, 2970, STREET_EDGE + 38, 92)]
    big_pool(t)
    for n, x, base, wide in ((9, 2804, 2106, 44), (8, 3036, 2106, 52), (10, 3268, 2106, 42)):
        im = drawn("10_rock_pools", n, wide)
        t.ground.alpha_composite(im, (x - wide // 2, base - im.height))
        t.solid(x - wide / 2 + 3, base - im.height + 4, wide - 6, im.height - 10)
        t.take(x - wide / 2, base - im.height, x + wide / 2, base)
    for n, x, y, wide in ((4, 2668, 1700, 28), (6, 2690, 1706, 16), (4, 3412, 1700, 28), (6, 3390, 1706, 16), (5, 2700, 2128, 22), (7, 2718, 2134, 12), (5, 3376, 2176, 22), (7, 3358, 2182, 12),
                          (4, 3500, 1752, 30), (6, 3478, 1760, 17), (5, 3504, 1950, 24), (4, 2676, 1950, 26), (7, 2696, 1956, 13)):
        rocks.boulder(t, n, x, y, wide)
        t.take(x - wide / 2, y - wide * 0.7, x + wide / 2, y)
    for n, x, y in ((18, 2730, 1890), (19, 2920, 2130), (17, 3330, 2040), (14, 3180, 2090), (13, 3356, 1790)):      # what the sea has left
        t.ground.alpha_composite(drawn("49_beach", n, 12), (x, y))
    grey_rock(t)


def big_pool(t):
    """The one pool everybody fishes in, with nothing in it but water and fish: a stone edge, and a few rocks at its corners."""
    x0, y0, x1, y1 = POOL
    water = rounded(t.drawing(("box", *POOL)), 22)
    t.pools = rounded(t.drawing(("box", x0 - RIM, y0 - RIM, x1 + RIM, y1 + RIM)), 22 + RIM)
    t.fill("pool", 0, 0, t.w, t.h, picture_of(water))
    px = np.array(t.ground)
    px[t.pools & ~water] = (190, 197, 214, 255)
    px[(shift(water, 0, 3) | shift(water, 3, 0) | shift(water, -3, 0)) & ~water] = (146, 152, 172, 255)
    px[rocks.edge_of(t.pools)] = (58, 60, 82, 255)
    px[water & ~shift(water, 0, 5)] = (44, 104, 142, 255)
    px[water & shift(water, 0, 5) & ~shift(water, 0, 7)] = (160, 216, 232, 255)
    px[rocks.edge_of(water)] = (58, 60, 82, 255)
    t.ground = Image.fromarray(px)
    t.take(x0 - 60, y0 - 60, x1 + 60, y1 + 60)
    for x, inwards in ((x0 + 4, 1), (x1 - 4, -1)):
        for y, down in ((y0 + 8, 1), (y1 + 6, -1)):
            stones = [(5, 0, 0, 22), (6, 19, -5 * down, 17), (7, 34, -7 * down, 13), (6, -4, 15 * down, 16), (7, -5, 28 * down, 12)]
            for n, dx, dy, wide in sorted(stones, key=lambda stone: stone[2]):
                rocks.boulder(t, n, x + dx * inwards, y + dy, wide)


def grey_rock(t):
    """The drawn rocks are brown; here they are the grey of the harbour."""
    x0, y0 = ROCKS - 40, STREET_EDGE - 60
    here = t.where["stone"] | t.face | ~t.where["land"]
    for left, top, right, foot in t.open[2:]:
        here[round(top) - 6:round(foot), round(left) - 30:round(right) + 30] = True
    here = here[y0:, x0:]
    for im in (t.ground, t.over):
        px = np.array(im)
        part = px[y0:, x0:].astype(float)
        r, g, b = (part[:, :, i] for i in range(3))
        brown = here & (part[:, :, 3] > 0) & (r > b + 7) & (r < g + 70)
        v = (r * 0.36 + g * 0.5 + b * 0.14)[brown]
        part[brown, :3] = np.stack((v * 0.90 + 4, v * 0.95 + 5, v * 1.02 + 12), axis=1)
        px[y0:, x0:] = np.clip(np.round(part), 0, 255).astype(np.uint8)
        im.paste(Image.fromarray(px), (0, 0))


def port(t):
    """Cranes on the edge over the ship, containers where they can reach them, and room to drive between."""
    crane = drawn("1b_cranes", 1, 226)
    for x in (230, 560, 880):
        t.build(crane, x, 2070, depth=112, inset=8, solid=False)
        t.solid(x - 100, 1836, 204, 232)
        t.take(x - 116, 1670, x + 116, 2070)
    small = flip(drawn("1b_cranes", 2, 78))
    t.build(small, 1490, 2112, depth=90, inset=6)
    t.take(1440, 1910, 1540, 2120)
    red = drawn("1b_cranes", 3, 60)
    kinds = [red] + [recolour(red, by) for by in (lambda c: (c[2] * 0.9 + 10, c[0] * 0.55, c[0] * 0.95), lambda c: (c[0] * 0.55, c[0] * 0.72, c[2] * 0.9), lambda c: (c[0] * 1.02, c[0] * 0.82, c[2]))]
    for x, base, columns in ((395, 1880, (1,)), (395, 1960, (3,)), (720, 1880, (0,)), (720, 1960, (2,)), (74, 1880, (2, 0)), (1130, 1890, (1, 2, 0)), (1130, 1970, (3, 0, 1)), (1370, 1890, (2, 3)), (1370, 1970, (0, 2))):
        for i, k in enumerate(columns):
            u = x + (i - (len(columns) - 1) / 2) * 62
            t.build(kinds[k], u, base, depth=26, inset=1)
            if (i + base // 80) % 3 != 2:
                t.over.alpha_composite(kinds[(k + 1) % 4], (round(u - 30), base - 43 - 26))
            t.take(u - 32, base - 80, u + 32, base + 4)
    for n, x, base, wide in ((5, 556, 1812, 36), (7, 600, 1812, 30), (8, 1250, 2050, 30), (6, 1330, 1822, 34)):
        t.thing(drawn("35_warehouses", n, wide), x, base)
    t.thing(drawn("237_industry", 4, 78), 316, 1794, depth=20)
    t.thing(drawn("35_warehouses", 9, 32), 60, 1980, depth=24)
    # the barrier is up: whoever wants to can walk in, past the man in the hut
    for x in (958, 1042):
        t.thing(drawn("235_road_ends", 5, 26), x + (12 if x > 1000 else -12), WALL_SOUTH + 18, depth=10)
    hut(t, 938, 1744)
    for x in (52, 390, 720, 1010, 1130, 1250, 1360):
        t.thing(drawn("09_harbour_boats", 7, 15), x, 2074, depth=8)
    for x, y in ((316, 1840), (640, 1840), (1016, 1926), (1250, 1850), (1420, 1812), (395, 2030), (720, 2030), (1010, 2040), (1310, 2040), (1530, 1950)):
        t.street_lamp(x, y, True, 2.6, 0.62)
    # lorries wait in their own bays by the gate
    d = ImageDraw.Draw(t.ground)
    for i in range(5):
        d.rectangle((1310 + i * 58, 1700, 1312 + i * 58, 1790), fill=PAINT)
    for i, n in ((0, 8), (1, 7), (3, 8)):
        vehicle(t, n, 1340 + i * 58, 1788, 42)


def vehicle(t, n, x, base, wide=38):
    im = drawn("33_parking", n, wide)
    t.ground.alpha_composite(Image.new("RGBA", (wide - 2, 7), (40, 32, 64, 80)), (round(x - wide / 2) + 3, base - 4))
    t.thing(im, x, base, depth=round(im.height * 0.7))


def car_park(t):
    """Beside the station, under the arches of the line: the taxis and whoever came by car to catch a train."""
    d = ImageDraw.Draw(t.ground)
    bays = 9
    for i in range(bays + 1):
        d.rectangle((2852 + i * 52, 812, 2854 + i * 52, 868), fill=PAINT)
    for i, kind in ((0, 6), (1, 6), (2, 6), (4, 5), (5, 7), (7, 5)):
        vehicle(t, kind, 2852 + i * 52 + 27, 864)
    t.thing(drawn("33_parking", 4, 16), 3340, 850)
    t.take(2820, 800, 3490, 926)
    kerb_wall(t, 3376, W - 26, 926)
    kerb_wall(t, 2830, 3290, 926)
    t.thing(drawn("237_industry", 5, 66), 3440, 862, depth=26)


def pit(t, kind, x, y):
    """A street tree in its own square of earth."""
    im = _tree_art_cached()[kind][0]
    box = split_shadow(im)[0].getbbox()
    middle, foot = (box[0] + box[2]) / 2, box[3]
    x, y = round((x - middle) / 16) * 16 + middle, round((y - foot) / 16) * 16 + foot
    t.lawn(round(x) - 15, y - 13, round(x) + 15, y + 6, 3)
    t.plant(kind, x, y, 28)


def avenue(t):
    """Pink trees round the fountain and down to the sea."""
    fx, fy = FOUNTAIN
    im = drawn("11_fountains", 1, 158)
    t.build(im, fx, fy + im.height // 2 + 6, depth=im.height - 24, inset=8)
    t.solid(fx - 54, fy - 62, 108, 20)
    t.take(fx - 84, fy - 80, fx + 84, fy + 86)
    for y in (1128, 1196, 1356, 1424):
        for side in (-1, 1):
            pit(t, "pink", AXIS + side * 122, y)
    for y in (1112, 1440):
        for side in (-1, 1):
            t.street_lamp(AXIS + side * 78, y)
    for side in (-1, 1):
        t.thing(drawn("31_city_street", 3, 34), AXIS + side * 122, 1262, depth=10)
    for x in (AXIS - 122, AXIS + 122):
        pit(t, "pink", x, 1712)


def square(t):
    """The bandstand and the raised beds between the fountain and the Neo hall."""
    t.build(drawn("32_city_plaza", 3, 104), 2010, 1226, depth=60, inset=6)
    t.take(1950, 1100, 2070, 1236)
    from old_crops import crop
    for i, x0 in enumerate((2128, 2188, 2248)):
        for j, y0 in enumerate((1112, 1176)):
            t.lawn(x0 - 3, y0 - 3, x0 + 51, y0 + 47, 3)
            t.nine_dirt(x0, y0, x0 + 48, y0 + 48)
            crop(t, x0, y0, (i * 2 + j) % 5)
            t.solid(x0, y0, 48, 40)
            t.take(x0 - 4, y0 - 6, x0 + 52, y0 + 52)
    for x in (1936, 2094, 2312):
        t.street_lamp(x, 1250)
    t.thing(drawn("32_city_plaza", 4, 42), 1944, 1130)


def furniture(t):
    """What a street needs, where it needs it."""
    for n, x, y, wide in ((6, 1440, 906, 74), (5, 1300, 898, 15), (5, 1482, 1268, 15), (3, 2524, 906, 34), (3, 2756, 906, 34), (4, 2490, 906, 15), (9, 1954, 892, 30), (9, 2106, 892, 30),
                          (9, 1450, 892, 30), (9, 1610, 892, 30), (3, 928, 1268, 34), (3, 1164, 1268, 34), (4, 1226, 1268, 15), (3, 1428, 1268, 34), (9, 948, 1498, 30), (9, 1192, 1498, 30), (3, 1440, 1498, 34),
                          (3, 750, 902, 34), (9, 626, 900, 30), (3, 2366, 894, 34), (3, 1716, 1664, 34), (3, 1810, 1664, 34), (3, 2120, 1664, 34), (3, 2340, 1664, 34), (4, 1840, 1664, 15),
                          (10, 2160, 1664, 18), (9, 2424, 1746, 30), (9, 2596, 1746, 30), (3, 2538, 1490, 34), (3, 2662, 1490, 34), (3, 430, 562, 34), (3, 1006, 562, 34), (5, 716, 562, 15)):
        t.thing(drawn("31_city_street", n, wide), x, y, depth=12)
    t.thing(drawn("238_station_front", 6, 38), 2796, 900)
    for x in range(1600, 2420, 136):
        if abs(x - 1700) > 60 and abs(x - 2300) > 60:
            t.street_lamp(x, PROMENADE - 6)
    for i, y in enumerate(range(90, 860, 110)):
        t.street_lamp(AXIS + (-44 if i % 2 else 44), y)
    for x in (762, 980, 1262, 1372, 1590):
        t.street_lamp(x, 1270 if x != 1262 else 1338)
    for x, y in ((2446, 902), (592, 562), (688, 562), (2516, 1494), (2684, 1494), (3440, 936), (2690, 1640), (3010, 1640)):
        t.street_lamp(x, y)
    for x in (1600, 1900, 2420, 2610):
        t.street_lamp(x, LOWER[3] - 8)
    for x in (1640, 1780, 2090, 2190, 2320, 2500):
        t.thing(drawn("09_harbour_boats", 7, 15), x, LOWER[3] - 6, depth=8)
    for y in (1980, 2110, 2230):
        t.street_lamp(PIER[0] + 12, y)
    for x, y in ((690, 1484),):
        pit(t, "round", x, y)
    for at, colour in t.mats:
        if colour:
            t.ground.alpha_composite(doormat(colour), (at[0] - 18, at[1] + 1))


def railway(t):
    """In from the right, from Celeste Harbour, and the buffers behind the station."""
    x0, top = VIADUCT
    t.rail, _ = viaduct(t, x0, top, W)
    stop = drawn("57_mine_inside", 8, 34)
    for y in (top + 3 * 16, top + 6 * 16):
        t.ground.alpha_composite(stop, (x0 + 8, y - 6))


def seaplane():
    """The League's red plane, as big as at the airfield, on two floats."""
    im = plane(door_open=False)
    out = Image.new("RGBA", (im.width, im.height + 7))
    d = ImageDraw.Draw(out)
    for x0, x1, y, legs in ((30, 116, 69, True), (52, 98, 90, False)):
        for x in (x0 + 17, x1 - 15) if legs else ():
            d.line((x, y - 13, x, y), fill=INK, width=3)
            d.line((x, y - 13, x, y), fill=(206, 206, 220, 255))
        d.rounded_rectangle((x0, y - 1, x1, y + 8), 4, fill=(240, 240, 248, 255), outline=INK)
        d.line((x0 + 4, y + 4, x1 - 4, y + 4), fill=RED_STRIPE, width=2)
    out.alpha_composite(im)
    return out


def boats(t):
    """Everything afloat lies along something you can step off."""
    for n, x, wide in ((1, 1610, 66), (3, 1704, 96), (2, 1824, 104), (1, 1930, 62), (3, 2250, 96), (1, 2370, 66), (2, 2490, 100)):
        im = drawn("09_harbour_boats", n, wide)
        t.boat(im, x, LOWER[3] + 22 + im.height)
    train = PROJECT + "/Image_Assets/Map_Objects/Train/"
    gallop = Image.open(train + "Sea_Gallop.webp").convert("RGBA")
    x, base = PIER[1] + 10 + gallop.width // 2, 2260
    t.boat(gallop, x, base)
    t.extra["Boats/Moored"][2].alpha_composite(Image.open(train + "Sea_Gallop_Open_Lights.webp").convert("RGBA"), (x - gallop.width // 2, base - gallop.height))
    # the seaplane from the EX League, nose to the harbour wall
    t.boat(seaplane(), PIER[0] - 92, 2256)
    # the big one, under the cranes
    t.boat(drawn("1a_ship", 1, 720, colours=40), 500, 2356)
    for n, x, y in ((1, 2560, 2150), (4, 2480, 2300), (1, 1440, 2290)):
        t.boat(drawn("52_sea_things", n, 20), x, y)


def trees(t):
    for i, y in enumerate((74, 140, 206, 272, 338, 404)):
        for side in (-1, 1):
            t.plant("round" if i % 2 else "large", AXIS + side * 64, y, 24)
    for y in (490, 590, 690, 790):
        for side in (-1, 1):
            pit(t, "round", AXIS + side * 66, y)


MARKERS = {"Station_Front": (2640, 910), "Hotel_Front": (2030, 906), "Rock_Pool_Olly": (2996, 1756), "Rock_Pool_Ellie": (3076, 1756), "Rock_Pool_Player": (3036, 1756),
           "Docks_Alexander": (984, 1806), "Docks_Bill": (1028, 1806), "Boat_Arrival": (2024, 2210), "Boat_Captain": (2036, 2060), "Plane_Arrival": (PIER[0] + 44, 2236), "Plane_Pilot": (PIER[0] + 18, 2252), "Lake_Entrance": (AXIS, 96),
           "Burglar_Start": (AXIS, 914), "Burglar_Escape": (AXIS - 40, 800), "Tower_Front": (2600, 1470), "Silver_Meet": (AXIS, 1080),
           "Gang_1": (708, 1286), "Gang_2": (780, 1300), "Gang_3": (850, 1286), "Gang_4": (930, 1304), "Gang_5": (1010, 1288), "Gang_6": (1110, 1304),
           "Gang_7": (1210, 1286), "Gang_8": (1320, 1304), "Gang_9": (1400, 1286), "Gang_10": (1500, 1304),
           "Gang_Street_1": (660, 640), "Gang_Street_2": (2180, 900), "Gang_Street_3": (2760, 1500), "Gang_Street_4": (1000, 1840)}


def places(t):
    t.door("Port_Silver_Lake", AXIS, 26, "below", (56, 20))
    x0, y0, x1, y1 = POOL
    middle, wide = (x0 + x1) / 2, x1 - x0
    reach = y1 - y0 - SINKS                       # a cast to the side comes down lower than it was thrown
    side = y0 + reach / 2
    t.fishing += [("Fish_Down", middle, y0 - 24, wide, REACH), ("Fish_Up", middle, y1 + 24, wide, REACH),
                  ("Fish_Right", x0 - 24, side, REACH, reach), ("Fish_Left", x1 + 24, side, REACH, reach)]
    for name, at in MARKERS.items():
        t.marker(name, *at)
    for text in READ:
        t.read(*text)


READ = (
    ("Sign_Station", "Port Silver Station\nThe next train is on time. We're as surprised as you are.", 2730, 880, 60),
    ("Sign_Hotel", "Silver Quay Hotel\nBreakfast is from seven. The pool is on the roof, so please use the stairs and not the window.", 2106, 880, 50),
    ("Sign_Bus_Stop", "Buses to everywhere\nEvery ten minutes, or three at once every half an hour.", 1440, 900, 70),
    ("Sign_Flats", "Quayside Flats\nNo ball games. That means you, number nine.", 686, 522, 30),
    ("Sign_Card_Mart", "Port Silver Card Mart\nNew packs in! Please open them in the shop, because we like to watch.", 856, 1244, 36),
    ("Sign_Cinema", "Tonight: a very long film about a lighthouse. Tomorrow: the other half.", 1364, 878, 90),
    ("Sign_Town_Hall", "Town Hall\nPlease take a ticket. If the ticket machine's broken, please take a ticket to report it.", 1590, 878, 40),
    ("Sign_Neo_Cup", "Home of the Neo Cup\nNo running, no shouting and no bending the cards.", 2060, 1472, 40),
    ("Sign_Tower", "Bakushin\nAll visitors must sign the book. Has anybody seen the book?", 2600, 1442, 60),
    ("Sign_Food_Hall", "Food Hall\nSmell everything. Pay for some of it.", 866, 1472, 40),
    ("Sign_Bakery", "Bakery\nWe bake all night, so please buy a bun and keep us awake.", 1070, 1472, 60),
    ("Sign_Gifts", "Silver Gifts\nPresents for everybody you forgot about until now.", 930, 878, 30),
    ("Sign_Pier_Nine", "Pier Nine\nThere isn't a pier nine, and nobody's ever found the other eight.", 2562, 1726, 32),
    ("Sign_Harbour_Office", "Harbour Office\nPlease don't feed the cranes.", HARBOUR_OFFICE, 1794, 80),
    ("Sign_Bandstand", "Bandstand\nBrass band every Sunday. Peace and quiet every Monday.", 2010, 1220, 50),
    ("Sign_Allotments", "Silver Allotments\nWe've counted the strawberries.", 2212, 1220, 60),
)


def walls(t):
    """Where nobody can walk."""
    w = t.where
    shut = ~w["land"] | t.face | t.pools | t.shelf_edges
    lip = w["high"] & ~(shift(w["high"], 4, 0) & shift(w["high"], -4, 0) & shift(w["high"], 0, -6))
    shut |= lip & (np.indices((t.h, t.w))[1] > 8) & (np.indices((t.h, t.w))[1] < t.w - 8)
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    t.solid(-T_, 0, T_ + 6, H)
    t.solid(W - 6, 0, T_ + 6, H)
    t.solid(0, -T_, AXIS - 40, T_ + 40)
    t.solid(AXIS + 40, -T_, W, T_ + 40)


T_ = 16


def city():
    t = Port("Port_Silver", W // 16, H // 16)
    t.spawn = (2640, 914)
    shapes(t)
    buildings(t)
    land(t)
    railway(t)
    shore(t)
    back_walls(t)
    t.put_up()
    for n, x in CROSSINGS:
        t.zebra(n, x)
    fences(t)
    building_site(t)
    avenue(t)
    square(t)
    car_park(t)
    port(t)
    furniture(t)
    trees(t)
    t.light_streets()
    boats(t)
    places(t)
    walls(t)
    return t


MAPS = {"Port_Silver": city}
