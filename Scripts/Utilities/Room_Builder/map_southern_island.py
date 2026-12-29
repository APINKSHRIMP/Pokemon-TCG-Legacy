"""Southern Island: one paved street from the ferry to the hill, with everything on it.

West to east: the dock, the card hut, the way up to Hapu's grove, the gift hut, the Kahuna stalls in front of the
lodge, the juice bar, and the steps up to Olivia. One path south to the bait hut and the fishing beach. The sunbeds
are in the south-east, and Nanu is as far from everybody as he can get."""
import math
import os

import numpy as np
from PIL import ImageDraw

from drawn import drawn
from map_silver_lake import noise, picture_of, rough, shift
from room_kit import PROJECT, SHEETS, Image, flip, sheet, trim
from town_kit import HOME, SHADOW, Town, art, ch, flower, neon, piece, prop, ramp, recolour, split_shadow, windows

COAST = [(262, 690), (272, 600), (318, 520), (352, 430), (420, 352), (520, 312), (640, 268), (770, 250), (880, 262), (960, 306), (1060, 322), (1170, 300),
         (1300, 282), (1440, 300), (1570, 322), (1668, 392), (1716, 480), (1764, 580), (1792, 690), (1764, 800), (1730, 880), (1722, 960), (1676, 1046),
         (1580, 1092), (1500, 1142), (1390, 1170), (1290, 1184), (1220, 1164), (1100, 1156), (940, 1156), (820, 1160), (770, 1140), (700, 1118),
         (610, 1118), (556, 1096), (500, 1052), (410, 1036), (340, 976), (320, 890), (276, 800)]
JUNGLE = [(356, 520), (396, 446), (460, 388), (554, 352), (658, 320), (764, 306), (836, 322), (872, 372), (872, 440), (862, 500), (846, 560), (806, 604),
          (740, 622), (650, 626), (560, 622), (470, 616), (396, 596), (362, 560)]
TERRACE = [(1236, 560), (1238, 480), (1262, 392), (1340, 344), (1580, 344), (1676, 396), (1722, 480), (1728, 590), (1700, 662), (1636, 692), (1500, 700), (1380, 700),
           (1290, 690), (1246, 644)]
HILL = [(1266, 540), (1268, 460), (1300, 392), (1360, 360), (1570, 360), (1652, 408), (1690, 490), (1690, 570), (1660, 616), (1596, 634), (1496, 640), (1384, 640),
        (1310, 634), (1276, 602)]
PEAK = [(1290, 420), (1300, 372), (1350, 336), (1430, 322), (1530, 330), (1610, 358), (1656, 414), (1650, 440), (1560, 456), (1438, 442), (1340, 456)]
TERRACE_FACE, HILL_FACE, PEAK_FACE = 18, 20, 32
STEPS = (1396, 1484)
ISLETS = [(150, 1100, 44, 20), (1896, 396, 56, 26), (1890, 1240, 34, 16)]
STREET = (752, 800)
# Paved, as rectangles on the tile grid: the street, up to the grove, up to the lodge, the stalls' square, down to the bait hut.
WAYS = [(288, 752, 1488, 800), (640, 608, 688, 752), (904, 656, 1232, 688), (1040, 688, 1088, 752), (1392, 728, 1488, 752), (944, 752, 1184, 896), (1040, 896, 1088, 1040), (832, 1040, 1088, 1088)]
DOCK = (64, 736, 304, 816)
FERRY = (176, 880)
BAIT_HUT = os.path.join(HOME, "Downloads", "fisherman_s_hut_tileset_by_aveontrainer_dhex5z8.png")
SAND, GRASS_RIM = ch(17, 34, 19, 36, False), (112, 158, 74)
ROCK, DIRT = ch(27, 27, 29, 29, False), ch(24, 26, 26, 28, False)
PAVING = ch(20, 42, 24, 46, False)
WOOD = ch(32, 4.6, 38, 9, False).crop((0, 1, 96, 70))
WET = (222, 208, 158)


def blob(t, points, grain, blur=9, by=0.3):
    im = Image.new("L", (t.w, t.h), 0)
    ImageDraw.Draw(im).polygon(points, fill=255)
    return rough(im, grain, blur, by)


def away(mask, reach):
    """How far each spot is from `mask`, up to `reach` pixels."""
    out = np.where(mask, 0.0, float(reach))
    steps = {}
    for dy in range(-reach, reach + 1):
        for dx in range(-reach, reach + 1):
            if 0 < dx * dx + dy * dy <= reach * reach:
                steps.setdefault(math.hypot(dx, dy), []).append((dx, dy))
    rim = mask & ~(shift(mask, 1, 0) & shift(mask, -1, 0) & shift(mask, 0, 1) & shift(mask, 0, -1))
    for far in sorted(steps, reverse=True):
        for dx, dy in steps[far]:
            out[shift(rim, dx, dy) & ~mask] = far
    return out


def shapes(t):
    """Where everything is, as arrays of yes and no."""
    fine, coarse = noise(t, 13, 3), noise(t, 46, 5)
    land = blob(t, COAST, coarse, 10, 0.34)
    peak = blob(t, PEAK, coarse, 7, 0.24)
    hill = blob(t, HILL, coarse, 7, 0.24) | peak
    terrace = blob(t, TERRACE, coarse, 7, 0.24) | hill
    im = Image.new("L", (t.w, t.h), 0)
    d = ImageDraw.Draw(im)
    for x, y, a, b in ISLETS:
        d.ellipse((x - a, y - b, x + a, y + b), fill=255)
    islets = rough(im, coarse, 7, 0.3)
    im = Image.new("L", (t.w, t.h), 0)
    d = ImageDraw.Draw(im)
    for x0, y0, x1, y1 in WAYS:
        d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=255)
    way = np.asarray(im) > 0
    jungle = blob(t, JUNGLE, coarse, 9, 0.34)
    im = Image.new("L", (t.w, t.h), 0)
    d = ImageDraw.Draw(im)
    d.ellipse((1326, 500, 1552, 620), fill=255)
    d.rectangle((STEPS[0] + 6, 590, STEPS[1] - 6, 720), fill=255)
    d.rectangle((644, 500, 683, 612), fill=255)
    d.ellipse((596, 442, 732, 530), fill=255)
    worn = rough(im, fine, 6, 0.24) & (terrace | jungle) & ~peak & ~way
    t.where = {"land": land | terrace | islets, "islets": islets, "terrace": terrace, "hill": hill, "peak": peak, "way": way & land,
               "jungle": jungle & land, "worn": worn}
    t.busy = np.zeros((t.h, t.w), dtype=bool)


def sea(t):
    """Four blues, darker the further out."""
    w = t.where
    shoal = Image.new("L", (t.w, t.h), 0)
    for box in t.shoals:
        ImageDraw.Draw(shoal).ellipse(box, fill=255)
    small = np.asarray(picture_of(w["land"] | (np.asarray(shoal) > 0)).resize((t.w // 4, t.h // 4), Image.BOX), dtype=np.float32) > 127
    far = Image.fromarray(away(small, 48).astype(np.float32)).resize((t.w, t.h), Image.BICUBIC)
    far = np.asarray(far) * 4 + noise(t, 40, 8) * 13 + noise(t, 15, 9) * 4
    dots = (np.indices((t.h, t.w)).sum(0) // 2) % 2 == 0
    t.fill("ocean", 0, 0, t.w, t.h)
    for name, reach in (("reef", 142), ("shallows", 84), ("lagoon", 36)):
        t.fill(name, 0, 0, t.w, t.h, picture_of((far < reach) | (far < reach + 7) & dots))
    t.sea_only = t.ground.copy()


def ground(t):
    w = t.where
    land, terrace, way, jungle = (w[k] for k in ("land", "terrace", "way", "jungle"))
    sea(t)
    px = np.array(t.ground)

    def paint(m, colour):
        px[m] = tuple(colour) + (255,)

    beach = np.array(t.pattern(SAND, t.w, t.h))
    px[land] = beach[land]
    out = away(~land, 12) + noise(t, 9, 16) * 1.2
    paint(land & (out < 5), WET)
    paint(land & (out < 1.6), (204, 190, 146))
    t.ground = Image.fromarray(px)
    t.fill("jungle", 0, 0, t.w, t.h, picture_of(jungle | terrace))
    px = np.array(t.ground)
    paint((shift(jungle, 1, 0) | shift(jungle, -1, 0) | shift(jungle, 0, 1) | shift(jungle, 0, -1)) & ~jungle & land, GRASS_RIM)
    earth = w["worn"]
    dirt = np.array(t.pattern(DIRT, t.w, t.h))
    px[earth] = dirt[earth]
    paint((shift(earth, 1, 0) | shift(earth, -1, 0) | shift(earth, 0, 1) | shift(earth, 0, -1)) & ~earth & ~way & (terrace | jungle), GRASS_RIM)
    t.ground = Image.fromarray(px)
    for name, tall in (("terrace", TERRACE_FACE), ("hill", HILL_FACE), ("peak", PEAK_FACE)):
        cliff(t, w[name], tall)
    pave(t)


def pave(t):
    """The street and what leads off it, with the thin dark edge it has along the front at Celeste Harbour."""
    way = t.where["way"]
    px = np.array(t.ground)
    slab = np.array(t.pattern(PAVING.crop((16, 16, 48, 48)), t.w, t.h))
    px[way] = slab[way]
    inner = shift(way, 1, 0) & shift(way, -1, 0) & shift(way, 0, 1) & shift(way, 0, -1)
    px[way & ~inner] = (96, 80, 56, 255)
    t.ground = Image.fromarray(px)


def cliff(t, top, tall):
    """A bank of earth and stone along the lower edge of a piece of high ground."""
    px = np.array(t.ground)
    rock = np.array(ROCK)
    rows = list(range(31)) if tall >= 31 else list(range(tall // 2)) + list(range(31 - tall + tall // 2, 31))
    foot = shift(top, 0, len(rows)) & ~top
    shadow = (shift(top, 4, len(rows) + 5) | shift(top, 0, len(rows) + 3)) & ~top & ~foot
    px[shadow] = np.round(px[shadow] * 0.76 + np.array((40, 32, 64, 255)) * 0.24)
    done = np.zeros_like(top)
    for k, row in enumerate(rows, 1):
        here = shift(top, 0, k) & ~top & ~done
        ys, xs = np.nonzero(here)
        px[ys, xs] = rock[row, xs % 32]
        done |= here
    # the other sides are only an edge
    for k, colour in ((1, (84, 112, 52)), (2, (176, 208, 112))):
        inner = shift(top, k, 0) & shift(top, -k, 0) & shift(top, 0, k)
        outer = shift(top, k - 1, 0) & shift(top, 1 - k, 0) & shift(top, 0, k - 1)
        px[top & outer & ~inner] = colour + (255,)
    t.ground = Image.fromarray(px)
    t.where["face"] = t.where.get("face", np.zeros_like(top)) | done


def stairs(t):
    """Wooden steps up both banks to where Olivia waits."""
    x0, x1 = STEPS
    tile, tread = trim(ch(36, 0, 38.1, 3)), ch(42, 10, 44, 13)
    t.stairs = []
    for name, tall in (("terrace", TERRACE_FACE), ("hill", HILL_FACE)):
        ys = [np.nonzero(t.where[name][:, x])[0].max() for x in range(x0, x1)]
        top, foot = min(ys) - 6, max(ys) + tall + 4
        for y in range(top, foot):
            row = tile.crop((0, (y - top) % (tile.height - 4) + 2, tile.width, (y - top) % (tile.height - 4) + 3))
            for x in range(x0, x1, tread.width):
                t.ground.paste(tread.crop((0, (y - top) % 40 + 2, min(tread.width, x1 - x), (y - top) % 40 + 3)), (x, y))
            t.ground.paste(row.crop((0, 0, 7, 1)), (x0 - 7, y))
            t.ground.paste(row.crop((tile.width - 7, 0, tile.width, 1)), (x1, y))
        t.stairs.append((x0 + 1, top - 2, x1, foot + 2))
        t.solid(x0 - 7, top, 7, foot - top)
        t.solid(x1, top, 7, foot - top)


def taken(t, x0, y0, x1, y1):
    t.busy[max(0, round(y0)):round(y1), max(0, round(x0)):round(x1)] = True


def free(t, x0, y0, x1, y1):
    return not t.busy[max(0, round(y0)):round(y1), max(0, round(x0)):round(x1)].any()


def thing(t, im, cx, base, depth=None, **more):
    """Something that stands, and the room it needs."""
    x, y = t.build(im, cx, base, depth, **more)
    taken(t, x - 2, y + im.height * 0.4, x + im.width + 2, base + 6)


def al(x0, y0, x1, y1):
    """A piece of the Alola sheet."""
    return piece("alola_town", x0, y0, x1, y1)


def hut(door=None, thatch=None, turned=False):
    """The small thatched hut, with its own door and roof colours."""
    im = art("alola_town").crop((100, 664, 186, 768))
    body, dim = split_shadow(im)
    if door:
        part = body.crop((28, 72, 44, 89))
        body.paste(recolour(part, lambda c: door(c) if c[2] > c[0] + 20 and c[0] < 120 else c), (28, 72))
    if thatch:
        part = body.crop((0, 0, body.width, 64))
        body.paste(recolour(part, lambda c: thatch(c) if c[0] > c[2] * 1.7 and c[0] > 90 else c), (0, 0))
    if turned:
        body = flip(body)
    out = dim
    out.alpha_composite(body)
    return out


CORAL = ramp((0, (72, 24, 32)), (40, (110, 40, 44)), (70, (178, 72, 66)), (110, (226, 116, 96)), (255, (255, 190, 164)))


def put_hut(t, im, cx, base, wall=16, inset=6):
    x, y = t.build(im, cx, base, depth=wall + 8, solid=False, glow=windows(split_shadow(im)[0], t.rng, 1, 0.55))
    t.solid(x + inset, base - 52, im.width - inset * 2 - 8, 52 - wall)
    taken(t, x - 4, y, x + im.width + 4, base + 14)


def huts(t):
    """The two shops on the street, the lodge at the top of its path, a guest hut either side, and the bait hut on the beach."""
    put_hut(t, hut(thatch=lambda c: (c[0] * 0.92, c[1] * 1.10, c[2] * 0.9)), 520, 756)
    put_hut(t, hut(CORAL, lambda c: (c[0], c[1] * 0.86, c[2] * 1.25)), 790, 756)
    lodge = art("alola_town").crop((186, 664, 345, 768))
    t.build(lodge, 1066, 672, depth=30, solid=False, glow=windows(split_shadow(lodge)[0], t.rng, 1, 0.6))
    t.solid(990, 604, 146, 44)
    taken(t, 980, 568, 1150, 690)
    put_hut(t, hut(), 930, 662)
    put_hut(t, hut(), 1194, 662)
    f = Image.open(BAIT_HUT).convert("RGBA")
    im = f.crop((78, 26, 250, 194))
    x, y = 790, 880
    body, dim = split_shadow(im)
    t.ground.alpha_composite(dim, (x, y))
    t.ground.alpha_composite(body.crop((0, 118, im.width, im.height)), (x, y + 118))
    t.over.alpha_composite(body.crop((0, 0, im.width, 118)), (x, y))
    t.glow_over.alpha_composite(windows(body, t.rng, 1, 0.4).crop((0, 0, im.width, 118)), (x, y))
    t.solid(x + 4, y + 74, 120, 82)
    taken(t, x - 4, y, x + 172, y + 176)
    # its boat, and what goes in it
    boat, net, bucket = (trim(f.crop(box)) for box in ((160, 250, 256, 320), (0, 122, 34, 160), (0, 186, 34, 220)))
    thing(t, boat, 722, 1036, depth=24, inset=6)
    thing(t, net, 764, 1062, depth=9, inset=3)
    thing(t, bucket, 740, 1064, depth=9, inset=3)


def counter(w):
    """The slatted wooden counter, as long as it needs to be."""
    table = art("alola_town").crop((242, 176, 270, 207))
    out = Image.new("RGBA", (w, table.height))
    for x in range(4, w - 4, 20):
        out.paste(table.crop((4, 0, min(24, 4 + w - 4 - x), table.height)), (x, 0))
    out.paste(table.crop((0, 0, 4, table.height)), (0, 0))
    out.paste(table.crop((24, 0, 28, table.height)), (w - 4, 0))
    return out


def stalls(t):
    """Keoni takes names on the left of the square, Leilani has the prizes on the right."""
    for cx in (992, 1136):
        tent, dim = split_shadow(prop("stall_red"))
        x, base = cx - tent.width // 2, 846
        t.ground.alpha_composite(dim, (x, base - tent.height))
        t.over.alpha_composite(tent.crop((0, 0, tent.width, 42)), (x, base - tent.height))
        t.ground.alpha_composite(tent.crop((0, 42, tent.width, tent.height)), (x, base - tent.height + 42))
        desk = counter(tent.width - 14)
        t.ground.alpha_composite(desk.crop((0, 0, desk.width, 20)), (cx - desk.width // 2, base + 12))
        t.solid(x, base + 12, tent.width, 15)
        for side in (x, x + tent.width - 6):
            t.solid(side, base - 34, 6, 36)
        taken(t, x - 4, base - tent.height, x + tent.width + 4, base + 34)


def planks(w, h):
    """The dock's own boards: every row is one plank, right to its ends."""
    left, middle, right = WOOD.crop((0, 0, 8, 64)), WOOD.crop((8, 0, 72, 64)), WOOD.crop((WOOD.width - 8, 0, WOOD.width, 64))
    out = Image.new("RGBA", (w, h))
    for y in range(0, h, 64):
        for x in range(8, w - 8, 64):
            out.paste(middle.crop((0, 0, min(64, w - 8 - x), 64)), (x, y))
        out.paste(left, (0, y))
        out.paste(right, (w - 8, y))
    return out


def dock(t):
    """The dock on the west side, on its own legs, with the ferry alongside."""
    x0, y0, x1, y1 = DOCK
    leg = ch(32, 9, 33, 11)
    t.ground.alpha_composite(Image.new("RGBA", (x1 - x0 - 24, 10), (20, 60, 90, 90)), (x0 + 4, y1))
    for x in range(x0 + 14, x1 - 40, 72):
        t.ground.alpha_composite(leg, (x, y1 - 4))
    t.ground.alpha_composite(planks(x1 - x0, y1 - y0), (x0, y0))
    taken(t, x0 - 8, y0 - 20, x1 + 8, y1 + 20)
    t.images.append(("Sea_Gallop", "res://Image_Assets/Map_Objects/SeaGallopSmallRight.png", FERRY[0], FERRY[1], 3.105, -1))
    for name, x in (("crate_tall", 82), ("crates_brown", 100)):
        thing(t, prop(name), x, y0 + 26, depth=10, inset=1)


def hilltop(t):
    """Olivia's stage, the carved posts behind it, and a bench with the view."""
    stage = al(33, 378, 191, 456)
    _, dim = split_shadow(art("alola_town").crop((20, 366, 204, 476)))
    t.ground.alpha_composite(dim, (1438 - 92, 556 - 51))
    t.flat(stage, 1438, 556)
    taken(t, 1350, 510, 1526, 600)
    for im, x, y in ((al(474, 269, 550, 303), 1438, 506), (al(467, 309, 505, 351), 1334, 520), (al(518, 309, 557, 351), 1542, 520)):
        thing(t, im, x, y, depth=12)
    for x in (1368, 1512):
        thing(t, al(286, 208, 312, 255), x, 700, depth=8, inset=8)
    thing(t, prop("bench"), 1622, 580, depth=10)
    t.read("Bench_View", "You can see the whole island from up here. Somebody's waving. It isn't at you.", 1622, 580, 34, 24)


def grove(t):
    """Hapu's clearing in the palms: the shrine at the end of the path, and one hammock."""
    for im, x, y, depth in ((al(144, 177, 176, 255), 664, 462, 16), (al(66, 205, 95, 255), 612, 470, 10), (al(97, 208, 127, 255), 716, 470, 10)):
        thing(t, im, x, y, depth=depth, inset=4)
    t.read("Sign_Shrine", "It's very old and very serious. Somebody's left it a sandwich.", 664, 458, 40, 16)
    for x in (626, 702):
        thing(t, al(31, 176, 49, 207), x, 640, depth=12)
    # the hammock hangs between two palms
    for x in (762, 822):
        palm(t, "palm", x, 470)
    net = trim(ch(0, 24, 3, 25.5))
    t.ground.alpha_composite(net, (792 - net.width // 2, 446))
    t.solid(772, 452, 40, 12)
    taken(t, 740, 430, 846, 480)
    # Isobel's bed, and Branwen's flowers
    thing(t, prop("seedlings"), 482, 574, depth=16)
    for x, box in ((566, (24, 51, 26.95, 53)), (606, (20, 51, 22.95, 53))):
        thing(t, ch(*box), x, 602, depth=12, over=False)
    for x, y, name in ((664, 384, "palm_tall"), (604, 398, "palm_mid"), (724, 392, "palm_mid"), (544, 412, "palm_tall"), (788, 380, "palm_tall"), (844, 404, "palm_mid"),
                       (486, 444, "palm_mid"), (548, 482, "palm"), (430, 500, "palm_tall"), (392, 562, "palm_mid"), (490, 514, "palm_tall"),
                       (786, 556, "palm_tall"), (838, 520, "palm_mid"), (732, 604, "palm"), (438, 594, "palm")):
        palm(t, name, x, y)


def palm(t, name, x, y, solid=True):
    """A palm with the shadow it was drawn with, unless something is already there."""
    if free(t, x - 12, y - 14, x + 12, y + 4):
        t.tree(name, x, y, solid=solid)
        taken(t, x - 16, y - 24, x + 16, y + 8)


def beach(t):
    """The juice bar by the street, the sunbeds in the south-east, and a log for Nanu."""
    thing(t, prop("juice"), 1292, 872, depth=16, inset=4)
    for x in (1262, 1330):
        thing(t, prop("table_yellow"), x, 926, depth=14, inset=3)
        for side in (-1, 1):
            seat = ch(49, 32, 50, 33)
            thing(t, seat, x + side * 24, 922, depth=9, inset=2)
    bed = drawn("49_beach", 5, 18)
    for i, (x, y) in enumerate(((1344, 1036), (1432, 1036), (1520, 1036), (1388, 1112), (1476, 1112), (444, 900), (532, 900))):
        thing(t, drawn("49_beach", (3, 1)[i % 2], 32), x, y - 14, depth=10, inset=9)
        for side in (-1, 1):
            thing(t, bed, x + side * 24, y, depth=16, inset=1)
    thing(t, ch(17, 36, 19, 38), 1264, 1104, depth=20, inset=3)
    t.read("Sign_Castle", "Somebody's written KEEP OUT on the drawbridge. It's four inches wide.", 1264, 1102, 34, 22)
    thing(t, prop("log"), 1640, 936, depth=9)
    # rocks in the shallows, and the big one everybody asks about
    pink, grey = ch(34, 10, 36, 12), ch(42, 8, 44, 10)
    for im, x, y in ((grey, 420, 268), (pink, 1130, 250), (grey, 1612, 1226), (pink, 590, 1190), (grey, 1836, 640)):
        t.build(im, x, y, depth=12, solid=False)
    t.build(ch(50, 0, 56, 8), 1886, 1010, depth=20, solid=False)


def lamps(t):
    """One kind of lantern, along the paving, bright enough to walk home by."""
    left = art("alola_town").crop((33, 30, 63, 80))
    glow = neon(left, 200, 110)
    for x, y, turned in ((330, 744, 0), (610, 744, 0), (880, 744, 0), (1230, 744, 0), (1364, 744, 1), (1024, 730, 1), (1024, 960, 1), (1104, 1036, 0), (1230, 900, 0),
                         (1388, 652, 0), (1488, 652, 1), (616, 560, 0), (330, 850, 0)):
        im, lit = (flip(left), flip(glow)) if turned else (left, glow)
        if not free(t, x - 5, y - 6, x + 5, y + 2):
            print("lamp in the way", x, y)
        x0, y0 = t.build(im, x, y, depth=8, inset=11, glow=lit)
        taken(t, x0 - 2, y0 + 16, x0 + im.width + 2, y + 4)
        t.light(x + (-5 if turned else 5), y - 18, 2.4, 0.72)
    for x, y in ((1066, 650), (520, 740), (790, 740), (854, 1030), (992, 840), (1136, 840)):
        t.light(x, y, 1.6, 0.6)


def palms(t):
    """The beach's palms in ones and twos, the islets, and the top of the hill."""
    for x, y, name in ((960, 420, "palm_tall"), (1010, 440, "palm_mid"), (1126, 400, "palm_tall"), (1186, 450, "palm_mid"),
                       (330, 640, "palm_tall"), (420, 690, "palm_mid"), (360, 960, "palm_tall"), (408, 984, "palm_mid"), (610, 900, "palm_tall"), (660, 1000, "palm_mid"), (560, 1040, "palm_tall"),
                       (930, 1128, "palm_mid"), (1180, 1010, "palm_tall"), (1216, 1040, "palm_mid"), (1580, 1000, "palm_tall"), (1600, 800, "palm_tall"), (1650, 830, "palm_mid"),
                       (1690, 900, "palm_tall"), (1744, 720, "palm_mid"), (1450, 900, "palm_mid"), (1740, 800, "palm_tall")):
        palm(t, name, x, y)
    for x, y, name in ((130, 1104, "palm_tall"), (178, 1110, "palm_mid"), (1870, 402, "palm_mid"), (1918, 398, "palm_tall"), (1890, 1246, "palm_mid"),
                       (1336, 420, "palm_mid"), (1396, 400, "palm_tall"), (1460, 410, "palm_mid"), (1520, 396, "palm_tall"), (1580, 418, "palm_mid"), (1636, 428, "palm_tall")):
        t.tree(name, x, y, solid=False)


def growing(t):
    """Flowers in loose clumps where it's green, dune grass in a few places where it isn't."""
    w = t.where
    for x, y, bw, bh in t.solids:
        taken(t, x - bw / 2 - 5, y - bh / 2 - 8, x + bw / 2 + 5, y + bh / 2 + 6)
    for x, y in [p[1:3] for p in PEOPLE] + [m[1:3] for m in t.markers]:
        taken(t, x - 16, y - 20, x + 16, y + 14)
    green = (w["jungle"] | w["terrace"]) & ~w["face"] & ~w["worn"] & ~w["way"] & ~t.busy
    green &= shift(green, 10, 0) & shift(green, -10, 0) & shift(green, 0, 10) & shift(green, 0, -10)
    for cx, cy, kinds in ((560, 546, (1, 5)), (470, 480, (9, 1)), (760, 520, (2, 6)), (1300, 600, (5, 1, 9)), (1590, 610, (2, 0)), (1660, 500, (6, 9)), (1290, 470, (1, 2)), (1262, 560, (0, 5)),
                          (1560, 680, (5, 9)), (1340, 680, (2, 6))):
        laid = []
        for _ in range(60):
            x, y = round(cx + t.rng.gauss(0, 24)), round(cy + t.rng.gauss(0, 14))
            if len(laid) < 6 and green[y, x] and all(abs(x - a) > 13 or abs(y - b) > 11 for a, b in laid):
                laid.append((x, y))
                t.flat(flower(kinds[0] if t.rng.random() < 0.7 else t.rng.choice(kinds)), x, y)
    dune = [ch(19, 36, 20, 37), ch(20, 36, 21, 37), ch(19, 37, 20, 38)]
    for cx, cy in ((1080, 470), (380, 720), (640, 860), (460, 960), (1240, 980), (1560, 880), (1700, 780), (1640, 1010), (1000, 1100), (1740, 660)):
        for dx, dy in ((0, 0), (14, 6), (-13, 8))[:t.rng.choice((2, 3))]:
            if not t.busy[cy + dy - 5:cy + dy + 6, cx + dx - 8:cx + dx + 8].any():
                t.flat(t.rng.choice(dune), cx + dx, cy + dy)


PEOPLE = [("Islander Emlyn", 1070, 440), ("Islander Gethin", 752, 512), ("Islander Seren", 1300, 550), ("Islander Eira", 488, 890), ("Islander Isobel", 482, 596), ("Islander Cai", 600, 1126),
          ("Islander Mabli", 524, 520), ("Islander Eleri", 1180, 700), ("Islander Branwen", 586, 622), ("Islander Vaughan", 1150, 1178), ("Islander Ffion", 560, 1074), ("Islander Idris", 366, 716),
          ("Islander Osian", 1210, 820), ("Islander Nerys", 1560, 760), ("Islander Rhys", 1432, 1144), ("Islander Elin", 1330, 846), ("Islander Lowri", 1590, 606), ("Islander Wyn", 1514, 736)]
MARKERS = (("Boat_Arrival", 176, 780), ("Boat_Captain", 236, 762), ("Kiosk", 992, 843), ("Points_Shop", 1136, 843), ("Kahuna_Nanu", 1640, 960), ("Kahuna_Hapu", 664, 506),
           ("Kahuna_Olivia", 1438, 546), ("Fishing_Player", 1000, 1136), ("Fishing_Olly", 956, 1136), ("Fishing_Ellie", 1044, 1136))


def walls(t):
    """Where nobody can walk: the sea, the banks and the top of the hill."""
    w = t.where
    shut = ~w["land"] | w["islets"] | w["face"] | w["peak"]
    for name in ("terrace", "hill"):
        top = w[name]
        shut |= top & ~(shift(top, 5, 0) & shift(top, -5, 0) & shift(top, 0, 5) & shift(top, 0, -3))
    for x0, y0, x1, y1 in t.stairs + [(DOCK[0] + 4, DOCK[1], DOCK[2], DOCK[3] - 6)]:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    for target, x, y in (("Lodge", 1066, 657), ("Card_Hut", 513, 753), ("Gift_Hut", 783, 753), ("Bait_Hut", 854, 1043)):
        t.door("Southern_Island_" + target, x, y, "below", (34, 12))
    t.fishing.append(("Fish_Down", 1000, 1138, 320, 28))


class Island(Town):
    def save(self, across=64):
        super().save(across)
        self.surf().save(os.path.join(PROJECT, SHEETS, self.name + "_Surf.png"), optimize=True)

    def surf(self):
        """How far every spot is from the water's edge, for the waves (World_Time_Grade.gdshader), at half size.
        Red: 128 is the edge, 8 a pixel, more up the beach. Green: nothing lies on it."""
        land, reach = self.where["land"], 15
        far = np.where(land, away(~land, reach) - 0.5, 0.5 - away(land, reach))
        bare = (np.asarray(self.ground) == np.asarray(self.bare)).all(axis=2) & ~self.where["terrace"]
        out = np.zeros((self.h // 2, self.w // 2, 3), dtype=np.uint8)
        out[:, :, 0] = np.round(128 + far * 8).reshape(self.h // 2, 2, self.w // 2, 2).mean(axis=(1, 3))
        out[:, :, 1] = 255 * bare.reshape(self.h // 2, 2, self.w // 2, 2).all(axis=(1, 3))
        return Image.fromarray(out)


def island():
    t = Island("Southern_Island", 128, 96, seed=9)
    t.shoals = [(1846, 960, 1926, 1000)]
    for name, x, y in MARKERS:
        t.marker(name, x, y)
    for name, x, y in PEOPLE:
        t.person(name, x, y)
    shapes(t)
    ground(t)
    t.bare = t.ground.copy()
    stairs(t)
    huts(t)
    stalls(t)
    dock(t)
    hilltop(t)
    grove(t)
    beach(t)
    lamps(t)
    palms(t)
    growing(t)
    walls(t)
    t.spawn = (176, 780)
    return t


MAPS = {"Southern_Island": island}
