"""Southern Island: a beach all the way round, a jungle, a hill and a handful of huts. The doors, the markers and the
islanders keep the spots the story knows them by."""
import math
import os

import numpy as np
from PIL import ImageDraw, ImageFilter

from map_silver_lake import noise, picture_of, planks, rough, shift
from room_kit import PROJECT, SHEETS, Image, flip, shade, trim
from town_kit import HOME, OTHER_COLOURS, SHADOW, Town, art, ch, flower, neon, piece, prop, ramp, recolour, sign, split_shadow, windows

COAST = [(262, 690), (272, 600), (318, 520), (352, 430), (420, 352), (520, 312), (640, 268), (770, 250), (880, 262), (960, 306), (1060, 322), (1170, 300),
         (1300, 282), (1440, 300), (1570, 322), (1668, 392), (1716, 480), (1764, 580), (1792, 690), (1764, 800), (1730, 880), (1722, 960), (1676, 1046),
         (1580, 1092), (1500, 1142), (1390, 1170), (1290, 1184), (1220, 1164), (1100, 1156), (940, 1156), (820, 1160), (770, 1140), (700, 1118),
         (610, 1118), (556, 1096), (500, 1052), (410, 1036), (340, 976), (320, 890), (276, 800)]
JUNGLE = [(350, 528), (400, 454), (460, 392), (554, 354), (658, 318), (770, 300), (852, 310), (892, 356), (876, 420), (862, 480), (826, 540), (806, 604),
          (752, 642), (690, 664), (600, 664), (520, 636), (440, 634), (380, 604)]
CLEARING = [(634, 516, 122, 74), (744, 452, 58, 44), (470, 566, 64, 40), (690, 584, 92, 56), (600, 620, 90, 44)]
TERRACE = [(1236, 560), (1238, 480), (1262, 392), (1340, 344), (1580, 344), (1676, 396), (1722, 480), (1728, 590), (1700, 662), (1636, 692), (1500, 700), (1380, 700),
           (1290, 690), (1246, 644)]
HILL = [(1266, 540), (1268, 460), (1300, 392), (1360, 360), (1570, 360), (1652, 408), (1690, 490), (1690, 570), (1660, 616), (1596, 634), (1496, 640), (1384, 640),
        (1310, 634), (1276, 602)]
PEAK = [(1290, 420), (1300, 372), (1350, 336), (1430, 322), (1530, 330), (1610, 358), (1656, 414), (1650, 440), (1560, 456), (1438, 442), (1340, 456)]
TERRACE_FACE, HILL_FACE, PEAK_FACE = 18, 20, 32
STEPS = (1396, 1484)
ISLETS = [(150, 960, 44, 20), (1896, 396, 56, 26), (1890, 1240, 34, 16)]
WAYS = [((682, 1110), (690, 1010), (742, 912), (836, 852), (1020, 836)), ((1020, 836), (1172, 806), (1204, 700), (1180, 650), (1040, 646)),
        ((836, 852), (740, 856), (620, 846), (560, 944), (472, 946)), ((1020, 836), (1220, 836), (1330, 884), (1408, 876)),
        ((1204, 740), (1320, 712), (1440, 676)), ((836, 852), (812, 740), (760, 690), (690, 650)), ((1020, 836), (1016, 930), (1020, 1010), (1020, 1130))]
DECK = (836, 1132, 1204, 1172)
PIER = (614, 1092, 750, 1312)
BAIT_HUT = os.path.join(HOME, "Downloads", "fisherman_s_hut_tileset_by_aveontrainer_dhex5z8.png")
SAND, GRASS_RIM, EARTH = ch(17, 34, 19, 36, False), (112, 158, 74), (206, 170, 116)
ROCK = ch(27, 27, 29, 29, False)
FOAM, WET = (238, 250, 248), (222, 208, 158)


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
    for way in WAYS:
        d.line(curve(way), fill=255, width=34, joint="curve")
    d.ellipse((930, 796, 1112, 872), fill=255)
    way = rough(im, fine, 5, 0.24)
    im = Image.new("L", (t.w, t.h), 0)
    d = ImageDraw.Draw(im)
    for x, y, a, b in CLEARING:
        d.ellipse((x - a, y - b, x + a, y + b), fill=255)
    clearing = rough(im, coarse, 8, 0.3)
    jungle = blob(t, JUNGLE, coarse, 9, 0.34)
    im = Image.new("L", (t.w, t.h), 0)
    d = ImageDraw.Draw(im)
    d.ellipse((1326, 500, 1552, 620), fill=255)
    d.rectangle((STEPS[0] + 6, 590, STEPS[1] - 6, 720), fill=255)
    d.line(curve(((708, 700), (690, 640), (664, 580), (636, 536), (634, 470))), fill=255, width=26, joint="curve")
    d.ellipse((594, 476, 676, 532), fill=255)
    worn = rough(im, fine, 6, 0.24) & (terrace | jungle) & ~peak
    t.where = {"land": land | terrace | islets, "islets": islets, "terrace": terrace, "hill": hill, "peak": peak, "way": way & land & ~terrace,
               "jungle": jungle & land, "clearing": clearing & jungle, "worn": worn}
    t.busy = np.zeros((t.h, t.w), dtype=bool)


def curve(points, steps=14):
    """A smooth line through the points."""
    out = []
    p = [points[0]] + list(points) + [points[-1]]
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        for i in range(steps):
            k = i / steps
            out.append(tuple(0.5 * (2 * b[n] + (c[n] - a[n]) * k + (2 * a[n] - 5 * b[n] + 4 * c[n] - d[n]) * k * k + (3 * b[n] - a[n] - 3 * c[n] + d[n]) * k ** 3) for n in (0, 1)))
    return out + [points[-1]]


def sea(t):
    """Four blues, darker the further out."""
    w = t.where
    shoal = Image.new("L", (t.w, t.h), 0)
    ImageDraw.Draw(shoal).ellipse((1846, 960, 1926, 1000), fill=255)
    small = np.asarray(picture_of(w["land"] | (np.asarray(shoal) > 0)).resize((t.w // 4, t.h // 4), Image.BOX), dtype=np.float32) > 127
    far = Image.fromarray(away(small, 48).astype(np.float32)).resize((t.w, t.h), Image.BICUBIC)
    far = np.asarray(far) * 4 + noise(t, 40, 8) * 13 + noise(t, 15, 9) * 4
    dots = (np.indices((t.h, t.w)).sum(0) // 2) % 2 == 0
    t.fill("ocean", 0, 0, t.w, t.h)
    for name, reach in (("reef", 142), ("shallows", 84), ("lagoon", 36)):
        t.fill(name, 0, 0, t.w, t.h, picture_of((far < reach) | (far < reach + 7) & dots))


def ground(t):
    w = t.where
    land, terrace, way, jungle, clearing = (w[k] for k in ("land", "terrace", "way", "jungle", "clearing"))
    sea(t)
    px = np.array(t.ground)

    def paint(m, colour):
        px[m] = tuple(colour) + (255,)

    specks = np.random.default_rng(12).random((t.h, t.w))
    # the beach: rippled in places, wet along the edge
    plain = np.array(t.pattern(SAND, t.w, t.h))
    flat = noise(t, 64, 14) + specks * 0.12 > 0.02
    plain[flat] = (246, 244, 208, 255)
    plain[flat & (specks < 0.02)] = (238, 231, 186, 255)
    plain[flat & (specks > 0.99)] = (252, 252, 226, 255)
    px[land] = plain[land]
    out = away(~land, 12) + noise(t, 9, 16) * 1.2
    paint(land & (out < 8), (236, 226, 178))
    paint(land & (out < 5), WET)
    paint(land & (out < 1.6), (204, 190, 146))
    # trodden sand
    paint(way, (230, 214, 164))
    paint(way & (specks < 0.05), (216, 196, 144))
    paint(way & (specks > 0.96), (240, 228, 184))
    edge = way & ~(shift(way, 1, 0) & shift(way, -1, 0) & shift(way, 0, 1) & shift(way, 0, -1))
    paint(edge & (noise(t, 5, 17) > -0.2), (214, 196, 146))
    t.ground = Image.fromarray(px)
    # the jungle floor, dark where the trees stand close
    t.fill("jungle", 0, 0, t.w, t.h, picture_of(jungle | terrace))
    deep = jungle & ~clearing & (np.asarray(picture_of(jungle & ~clearing).filter(ImageFilter.GaussianBlur(9)), dtype=np.float32) / 255 + noise(t, 10, 18) * 0.2 > 0.76)
    t.fill("jungle_dark", 0, 0, t.w, t.h, picture_of(deep))
    w["deep"] = deep
    px = np.array(t.ground)
    rim = (shift(jungle, 1, 0) | shift(jungle, -1, 0) | shift(jungle, 0, 1) | shift(jungle, 0, -1)) & ~jungle & land
    paint(rim, GRASS_RIM)
    paint(shift(jungle, 0, 2) & ~jungle & ~rim & land, (216, 206, 156))
    earth = w["worn"]
    paint(earth, EARTH)
    paint(earth & (specks < 0.05), shade(EARTH, 0.9)[:3])
    paint(earth & (specks > 0.95), shade(EARTH, 1.08)[:3])
    paint((shift(earth, 1, 0) | shift(earth, -1, 0) | shift(earth, 0, 1) | shift(earth, 0, -1)) & ~earth & (terrace | jungle), GRASS_RIM)
    t.ground = Image.fromarray(px)
    for name, tall in (("terrace", TERRACE_FACE), ("hill", HILL_FACE), ("peak", PEAK_FACE)):
        cliff(t, w[name], tall)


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
    """Log steps up both banks to where Olivia waits."""
    x0, x1 = STEPS
    d = ImageDraw.Draw(t.ground)
    t.stairs = []
    for name, tall in (("terrace", TERRACE_FACE), ("hill", HILL_FACE)):
        ys = [np.nonzero(t.where[name][:, x])[0].max() for x in range(x0, x1)]
        top, foot = min(ys) - 5, max(ys) + tall + 5
        d.rectangle((x0 + 2, foot, x1 + 1, foot + 3), fill=(150, 118, 84, 255))
        steps = max(3, round((foot - top) / 6))
        for i in range(steps):
            y0, y1 = round(top + (foot - top) * i / steps), round(top + (foot - top) * (i + 1) / steps)
            d.rectangle((x0, y0, x1, y1), fill=(226, 192, 142, 255))
            d.line((x0, y0, x1, y0), fill=(240, 212, 168, 255))
            d.rectangle((x0, y1 - 2, x1, y1 - 1), fill=(152, 104, 68, 255))
            d.line((x0, y1, x1, y1), fill=(92, 58, 44, 255))
            for x in range(x0 + 9 + i * 5 % 7, x1, 17):
                d.point((x, y0 + 2), fill=(200, 162, 112, 255))
        for x in (x0 - 5, x1):
            d.rectangle((x, top - 3, x + 5, foot), fill=(92, 58, 44, 255))
            d.rectangle((x + 1, top - 2, x + 4, foot - 1), fill=(172, 122, 80, 255))
            d.line((x + 1, top - 2, x + 1, foot - 1), fill=(210, 162, 112, 255))
            d.rectangle((x + 1, top - 2, x + 4, top - 1), fill=(226, 192, 142, 255))
        t.stairs.append((x0 + 1, top - 2, x1, foot + 2))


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


def huts(t):
    """The lodge with its guest huts, the card hut, the gift hut and the bait hut."""
    def put(im, cx, base, wall, name, text, lit=1, inset=6):
        x, y = t.build(im, cx, base, depth=wall + 8, solid=False, glow=windows(split_shadow(im)[0], t.rng, lit, 0.55))
        t.solid(x + inset, base - 52, im.width - inset * 2 - 8, 52 - wall)
        taken(t, x - 4, y, x + im.width + 4, base + 14)
        if name:
            t.read(name, text, cx, base - 4, 60, 16)
        return x, y

    # the lodge stands on its own wooden terrace
    x0, y0, x1, y1 = 940, 566, 1140, 638
    t.ground.alpha_composite(Image.new("RGBA", (x1 - x0, 4), SHADOW), (x0 + 3, y1))
    t.ground.alpha_composite(terrace(x1 - x0, y1 - y0), (x0, y0))
    taken(t, x0, y0, x1, y1)
    lodge = art("alola_town").crop((186, 664, 345, 768))
    x, y = t.build(lodge, 1040 + 2, 622 + 16, depth=30, solid=False, glow=windows(split_shadow(lodge)[0], t.rng, 1, 0.6))
    t.solid(966, 568, 146, 44)
    for cx in (962, 1118):
        thing(t, al(27, 324, 53, 352), cx, 634, depth=9, inset=6)
    put(hut(), 1183, 566, 16, "Sign_Guest_One", "Guest Hut One\nPlease don't knock. They've been on holiday since Tuesday and they haven't got up yet.")
    put(hut(turned=True), 900, 486, 16, "Sign_Guest_Two", "Guest Hut Two\nThere's a wet towel on the rail and sand coming out from under the door.")
    put(hut(thatch=lambda c: (c[0] * 0.92, c[1] * 1.10, c[2] * 0.9)), 627, 832, 16, None, "")
    put(hut(CORAL, lambda c: (c[0] * 1.0, c[1] * 0.86, c[2] * 1.25), turned=True), 1401, 863, 16, None, "")
    # the bait hut
    f = Image.open(BAIT_HUT).convert("RGBA")
    im = f.crop((78, 26, 250, 194))
    x, y = 408, 768
    body, dim = split_shadow(im)
    t.ground.alpha_composite(dim, (x, y))
    t.ground.alpha_composite(body.crop((0, 118, im.width, im.height)), (x, y + 118))
    t.over.alpha_composite(body.crop((0, 0, im.width, 118)), (x, y))
    glow = windows(body, t.rng, 1, 0.4)
    t.glow_over.alpha_composite(glow.crop((0, 0, im.width, 118)), (x, y))
    t.solid(412, 842, 120, 82)
    taken(t, 404, 768, 580, 944)


def terrace(w, h):
    """Pale planks with a rail along the back."""
    f = Image.open(BAIT_HUT).convert("RGBA").crop((98, 349, 256, 400))
    out = Image.new("RGBA", (w, h), (80, 60, 48, 255))
    row = Image.new("RGBA", (w, 48))
    for x in range(0, w, 150):
        row.paste(f.crop((3, 2, 153, 50)), (x, 0))
    for y in range(0, h, 48):
        out.paste(row, (0, y))
    d = ImageDraw.Draw(out)
    d.rectangle((0, 0, w - 1, h - 1), outline=(80, 60, 48, 255))
    d.rectangle((1, h - 5, w - 2, h - 2), fill=(150, 112, 74, 255))
    d.line((1, h - 6, w - 2, h - 6), fill=(110, 80, 56, 255))
    return out


def thatched_stall(w):
    """A long counter under a thatched roof: (what is behind the keepers, what is in front of them)."""
    alola = art("alola_town")
    h = 104
    back, front = Image.new("RGBA", (w, h)), Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(back)
    # the mat wall and the boards the keepers stand on
    d.rectangle((6, 26, w - 7, 62), fill=(188, 146, 96, 255))
    for x in range(6, w - 6, 5):
        d.line((x, 26, x, 62), fill=(158, 116, 74, 255))
    for y in (40, 54):
        d.line((6, y, w - 7, y), fill=(214, 176, 122, 255))
        d.line((6, y + 1, w - 7, y + 1), fill=(132, 94, 62, 255))
    d.rectangle((6, 26, w - 7, 36), fill=(110, 78, 54, 255))
    d.line((6, 62, w - 7, 62), fill=(80, 54, 42, 255))
    d.rectangle((6, 63, w - 7, 86), fill=(214, 184, 134, 255))
    for y in range(66, 86, 5):
        d.line((6, y, w - 7, y), fill=(186, 152, 106, 255))
    d.rectangle((6, 63, w - 7, 66), fill=(168, 134, 94, 255))
    # the counter
    table = alola.crop((242, 176, 270, 207))
    for y0, y1, y in ((0, 1, 85), (11, 16, 86), (16, 31, 89)):
        for x in range(8, w - 8, 20):
            back.paste(table.crop((4, y0, 24, y1)), (x, y))
        back.paste(table.crop((0, y0, 4, y1)), (4, y))
        back.paste(table.crop((24, y0, 28, y1)), (w - 8, y))
    back.paste((0, 0, 0, 0), (w - 4, 0, w, h))
    # the roof and its posts
    d = ImageDraw.Draw(front)
    wing = alola.crop((302, 699, 326, 730))
    for x in (1, w - 7, w // 2 - 3):
        d.rectangle((x, 30, x + 5, h - 1 if x != w // 2 - 3 else 60), fill=(58, 38, 32, 255))
        d.rectangle((x + 1, 30, x + 3, h - 2 if x != w // 2 - 3 else 60), fill=(122, 84, 58, 255))
        d.line((x + 1, 30, x + 1, h - 2 if x != w // 2 - 3 else 60), fill=(158, 114, 78, 255))
    for x in range(0, w, 24):
        front.paste(wing, (x, 0))
    d.rectangle((0, 0, w - 1, 0), fill=(32, 32, 32, 255))
    for x in (0, w - 1):
        d.line((x, 0, x, 30), fill=(32, 32, 32, 255))
    d.rectangle((0, 31, w - 1, 31), fill=(32, 32, 32, 255))
    for x in range(2, w - 2, 4):
        d.line((x, 31, x + 1, 32), fill=(110, 58, 26, 255))
    return back, front


def stall(t):
    """Where Keoni takes names and Leilani hands out the prizes."""
    x0, x1, base = 938, 1102, 794
    back, front = thatched_stall(x1 - x0)
    y0 = base - back.height
    t.ground.alpha_composite(Image.new("RGBA", (x1 - x0, 6), SHADOW), (x0 + 4, base))
    t.ground.alpha_composite(back, (x0, y0))
    t.over.alpha_composite(front, (x0, y0))
    # on the wall: the list of names, and the three prizes
    d = ImageDraw.Draw(t.ground)
    d.rectangle((952, 740, 966, 754), fill=(246, 240, 220, 255), outline=(80, 54, 42, 255))
    for y in (743, 746, 749):
        d.line((954, y, 954 + (9, 6, 10)[(y - 743) // 3], y), fill=(120, 110, 110, 255))
    for x, colour in ((1072, (84, 150, 206)), (1082, (236, 190, 70)), (1090, (206, 84, 92))):
        d.rectangle((x - 3, 742, x + 3, 752), fill=colour + (255,), outline=(60, 44, 40, 255))
        d.line((x - 2, 743, x + 1, 743), fill=shade(colour, 1.3))
    board = sign("KAHUNA CHALLENGE", (150, 52, 44, 255))
    t.over.alpha_composite(board, (1020 - board.width // 2, y0 + 5))
    for text, cx in (("SIGN UP", 980), ("POINTS", 1058)):
        board = sign(text, (104, 72, 50, 255))
        t.over.alpha_composite(board, (cx - board.width // 2, y0 + 30))
    # things on the counter
    for im, x in ((prop("pot"), 948), (piece_of_fruit(), 1020), (prop("pot"), 1092)):
        t.over.alpha_composite(im, (x - im.width // 2, base - 13 - im.height))
    t.solid(942, 716, 156, 17)
    t.solid(942, 728, 7, 55)
    t.solid(1091, 728, 7, 55)
    t.solid(942, 782, 156, 10)
    taken(t, x0 - 4, y0 - 4, x1 + 6, base + 40)
    for x, name in ((915, "umbrella"), (1124, "umbrella_red")):
        thing(t, prop(name), x, 802, depth=16, inset=7)
    t.read("Sign_Kiosk", "Kahuna Challenge\nThree Kahunas, best of three each. Bring a deck, and a hat if you burn easily.", 1020, base - 2, 26, 24)


def piece_of_fruit():
    """A pineapple."""
    out = Image.new("RGBA", (9, 14))
    d = ImageDraw.Draw(out)
    d.ellipse((0, 5, 8, 13), fill=(226, 160, 48, 255), outline=(110, 66, 30, 255))
    for x, y in ((3, 7), (5, 7), (2, 9), (4, 9), (6, 9), (3, 11), (5, 11)):
        out.putpixel((x, y), (168, 104, 36, 255))
    for x0, x1 in ((4, 0), (4, 2), (4, 4), (4, 6), (4, 8)):
        d.line((x0, 5, x1, 1 if x1 in (0, 8) else 0), fill=(62, 134, 62, 255))
    d.line((4, 5, 4, 1), fill=(112, 186, 84, 255))
    return out


def deck_and_pier(t):
    """The long fishing deck, the pier and the ship."""
    x0, y0, x1, y1 = PIER
    wood = ch(32, 4.6, 38, 9, False).crop((0, 1, 96, 70))
    t.ground.alpha_composite(Image.new("RGBA", (x1 - x0 - 4, 12), (20, 60, 90, 90)), (x0 + 5, y1))
    boards = planks(wood, x1 - x0, 64)
    for y in range(y0, y1 - 16, 64):
        t.ground.alpha_composite(boards.crop((0, 0, x1 - x0, min(64, y1 - 16 - y))), (x0, y))
    t.ground.alpha_composite(planks(wood, x1 - x0, 24, foot=8), (x0, y1 - 24))
    for x in (x0 + 4, x1 - 4):
        for y in (1150, 1206, 1262, 1314):
            post(t, x, y)
        t.solid(x - 8, 1108, 16, y1 - 1096)
    t.solid(x0, y1 - 8, x1 - x0, 16)
    taken(t, x0 - 8, y0 - 40, x1 + 8, y1 + 20)
    t.images.append(("Sea_Gallop", "res://Image_Assets/Map_Objects/SeaGallopSmallRight.png", 500, 1244, 3.105, -1))
    x0, y0, x1, y1 = DECK
    t.ground.alpha_composite(Image.new("RGBA", (x1 - x0 - 6, 10), (20, 60, 90, 90)), (x0 + 4, y1))
    for x in range(x0 + 10, x1, 90):
        d = ImageDraw.Draw(t.ground)
        d.rectangle((x, y1, x + 6, y1 + 12), fill=(92, 62, 46, 255))
        d.rectangle((x + 1, y1, x + 3, y1 + 11), fill=(130, 92, 66, 255))
        d.line((x - 3, y1 + 13, x + 9, y1 + 13), fill=FOAM + (255,))
    floor = planks(wood, x1 - x0, y1 - y0, foot=8)
    t.ground.alpha_composite(floor, (x0, y0))
    taken(t, x0 - 8, y0 - 20, x1 + 8, y1 + 20)
    f = Image.open(BAIT_HUT).convert("RGBA")
    rope, bucket = trim(f.crop((0, 122, 34, 160))), trim(f.crop((0, 186, 34, 220)))
    for im, x, y in ((bucket, 852, 1156), (rope, 1186, 1150)):
        thing(t, im, x, y, depth=8, inset=3)
    t.board("Sign_Fishing", "Fishing Deck\nIf it looks at you funny, put it back.", 816, 1128)
    t.fishing.append(("Fish_Down", 1020, 1156, 368, 28))


def post(t, x, foot):
    """A mooring post: its top hides nobody."""
    d = ImageDraw.Draw(t.ground)
    d.rectangle((x - 4, foot - 15, x + 3, foot), fill=(74, 48, 40, 255))
    d.rectangle((x - 3, foot - 14, x + 2, foot - 1), fill=(138, 98, 68, 255))
    d.line((x - 3, foot - 10, x - 3, foot - 1), fill=(172, 128, 90, 255))
    d.rectangle((x - 3, foot - 14, x + 2, foot - 11), fill=(214, 176, 126, 255))
    d.rectangle((x - 4, foot - 7, x + 3, foot - 5), fill=(226, 214, 184, 255))


def hilltop(t):
    """Olivia's stage, with the carved posts and their sails behind it, and the view."""
    stage = al(33, 378, 191, 456)
    body, dim = split_shadow(art("alola_town").crop((20, 366, 204, 476)))
    t.ground.alpha_composite(dim, (1438 - 92, 556 - 51))
    t.flat(stage, 1438, 556)
    taken(t, 1350, 510, 1526, 600)
    for im, x, y in ((al(474, 269, 550, 303), 1438, 506), (al(467, 309, 505, 351), 1334, 520), (al(518, 309, 557, 351), 1542, 520)):
        thing(t, im, x, y, depth=12)
    thing(t, al(566, 286, 602, 335), 1586, 548, depth=18, inset=5)
    for x in (1372, 1508):
        thing(t, al(286, 208, 312, 255), x, 716, depth=8, inset=8)
    # Seren's tent, such as it is
    d = ImageDraw.Draw(t.ground)
    d.polygon([(1290, 566), (1296, 552), (1308, 556), (1318, 546), (1330, 556), (1326, 572), (1304, 576)], fill=SHADOW)
    d.polygon([(1288, 562), (1294, 548), (1306, 552), (1316, 542), (1326, 554), (1322, 570), (1300, 573)], fill=(224, 120, 60, 255), outline=(110, 52, 36, 255))
    d.line((1294, 549, 1301, 572), fill=(250, 170, 104, 255))
    d.line((1306, 553, 1311, 571), fill=(182, 84, 48, 255))
    d.line((1316, 543, 1318, 569), fill=(250, 170, 104, 255))
    taken(t, 1284, 540, 1332, 580)
    # a bench and something to look through
    thing(t, ch(43, 13, 44, 16), 1652, 560, depth=8, inset=2)
    thing(t, prop("bench"), 1614, 596, depth=10)
    t.read("Sign_View", "You can see the whole island from up here. Somebody's waving. It isn't at you.", 1652, 556, 34, 24)
    for x, y in ((1290, 500), (1662, 604), (1276, 600)):
        thing(t, prop("rock"), x, y, depth=12)
    t.board("Sign_Hills", "The Hills\nKahuna Olivia's at the top. It isn't far. It only feels it.", 1360, 742, True)


def grove(t):
    """The jungle: a wall of trees round Hapu's clearing, and what the clearing's for."""
    w = t.where
    for im, x, y, depth in ((al(144, 177, 176, 255), 634, 456, 16), (al(66, 205, 95, 255), 586, 462, 10), (al(97, 208, 127, 255), 682, 462, 10)):
        thing(t, im, x, y, depth=depth, inset=4)
    t.read("Sign_Shrine", "It's very old and very serious. Somebody's left it a sandwich.", 634, 452, 40, 16)
    for x, y in ((668, 688), (726, 688)):
        thing(t, al(31, 176, 49, 207), x, y, depth=12)
    t.board("Sign_Jungle", "The Jungle\nKahuna Hapu's in here somewhere. Follow the shouting.", 780, 700, True)
    hammock(t, 744, 420)
    # Isobel's tomatoes and Branwen's flowers
    bed = prop("seedlings")
    thing(t, bed, 756, 590, depth=16)
    for i, (dx, dy) in enumerate(((-24, -14), (-15, -18), (-6, -13), (4, -17), (14, -12), (23, -16))):
        d = ImageDraw.Draw(t.over if dy < -15 else t.ground)
        d.ellipse((756 + dx - 2, 590 + dy - 2, 756 + dx + 2, 590 + dy + 2), fill=(222, 62, 48, 255), outline=(120, 28, 34, 255))
        d.point((756 + dx - 1, 590 + dy - 1), fill=(255, 190, 170, 255))
    for i, (x, y) in enumerate(((548, 640), (596, 648), (640, 636))):
        im = ch(20, 51, 22.95, 53) if i % 2 else ch(24, 51, 26.95, 53)
        thing(t, im, x, y + 8, depth=12, over=False)
    for x, y in ((612, 700), (571, 694), (640, 690), (548, 684)):
        t.flat(flower(t.rng.choice((1, 5, 9))), x, y)
    # the wall of trees
    kinds = ("palm_tall", "root", "palm_mid", "bottle", "cloud", "palm_tall", "round_dark", "root", "palm_mid", "olive")
    grass = w["jungle"] & ~w["clearing"]
    keep = [(634, 506), (730, 437), (474, 562), (699, 563), (592, 663), (564, 588), (930, 335)]
    for row, base in enumerate(range(316, 660, 26)):
        x = 340 + (row % 2) * 19
        while x < 910:
            bx, by = x + t.rng.randrange(-5, 6), base + t.rng.randrange(-5, 6)
            x += t.rng.choice((34, 38, 42))
            if not grass[by - 4, min(bx, t.w - 1)] or not grass[max(0, by - 10):by + 3, bx - 13:bx + 13].all() or not free(t, bx - 16, by - 34, bx + 16, by + 4):
                continue
            if any(abs(px - bx) < 40 and -16 < by - py < 66 for px, py in keep):
                continue
            t.tree(t.rng.choice(kinds), bx, by, solid=not w["deep"][by, bx])
    ferns = [ch(25, 30, 26, 32), ch(26, 30, 27, 32), ch(23, 29, 24, 30), ch(24, 29, 25, 30), ch(7, 23, 10, 25.8)]
    rim = w["jungle"] & (~shift(w["clearing"], 7, 0) | ~shift(w["clearing"], -7, 0) | ~shift(w["clearing"], 0, 9)) & w["clearing"]
    ys, xs = np.nonzero(rim)
    for i in t.rng.sample(range(len(xs)), 150):
        x, y = int(xs[i]), int(ys[i])
        im = t.rng.choice(ferns)
        if free(t, x - 10, y - 14, x + 10, y + 4) and not any(abs(px - x) < 34 and abs(py - y) < 34 for px, py in keep):
            thing(t, im, x, y, depth=8, solid=False, over=False)


def hammock(t, cx, base):
    """Slung between two palms."""
    for side in (-1, 1):
        t.tree("palm_mid", cx + side * 30, base + 8)
        taken(t, cx + side * 30 - 12, base - 40, cx + side * 30 + 12, base + 12)
    im = Image.new("RGBA", (56, 24))
    d = ImageDraw.Draw(im)
    top = [(6 + i, 6 + round(6 * math.sin(i / 43 * math.pi))) for i in range(44)]
    low = [(6 + i, 8 + round(13 * math.sin(i / 43 * math.pi))) for i in range(44)]
    for i, (a, b) in enumerate(zip(top, low)):
        d.line((a, b), fill=((206, 76, 66, 255), (246, 238, 214, 255))[(i // 5) % 2])
        d.point(a, fill=(92, 50, 46, 255))
        d.point(b, fill=(92, 50, 46, 255))
    d.line((0, 1, 6, 7), fill=(118, 92, 66, 255))
    d.line((55, 1, 49, 7), fill=(118, 92, 66, 255))
    t.ground.alpha_composite(Image.new("RGBA", (36, 4), SHADOW), (cx - 18, base + 4))
    t.ground.alpha_composite(im, (cx - 28, base - 24))
    t.solid(cx - 24, base - 14, 48, 10)
    taken(t, cx - 40, base - 40, cx + 40, base + 10)


def surfboard(colour, stripe):
    out = Image.new("RGBA", (10, 32))
    d = ImageDraw.Draw(out)
    d.ellipse((0, 0, 9, 22), fill=(54, 44, 56, 255))
    d.rectangle((0, 11, 9, 28), fill=(54, 44, 56, 255))
    d.ellipse((1, 1, 8, 21), fill=colour)
    d.rectangle((1, 11, 8, 27), fill=colour)
    d.rectangle((4, 3, 5, 27), fill=stripe)
    d.line((2, 8, 2, 25), fill=shade(colour, 1.2))
    d.rectangle((0, 27, 9, 31), fill=(222, 208, 158, 255))
    d.line((1, 27, 8, 27), fill=(196, 176, 128, 255))
    return out


def easel():
    """Emlyn's picture of the pool."""
    out = Image.new("RGBA", (20, 26))
    d = ImageDraw.Draw(out)
    for x0, x1 in ((4, 1), (15, 18)):
        d.line((x0, 14, x1, 25), fill=(92, 58, 44, 255), width=2)
    d.rectangle((9, 0, 10, 24), fill=(120, 80, 56, 255))
    d.rectangle((1, 2, 18, 17), fill=(70, 50, 46, 255))
    d.rectangle((2, 3, 17, 16), fill=(250, 246, 234, 255))
    d.rectangle((3, 9, 16, 14), fill=(96, 196, 212, 255))
    d.rectangle((3, 4, 16, 7), fill=(176, 222, 240, 255))
    d.ellipse((12, 4, 15, 7), fill=(250, 214, 92, 255))
    d.line((3, 8, 16, 8), fill=(238, 220, 160, 255))
    d.point((6, 11), fill=(224, 84, 72, 255))
    return out


def ice_creams():
    """A freezer on wheels with a parasol over it."""
    out = Image.new("RGBA", (36, 46))
    shade_ = prop("umbrella_red")
    d = ImageDraw.Draw(out)
    d.rectangle((3, 26, 32, 42), fill=(70, 60, 78, 255))
    d.rectangle((4, 27, 31, 41), fill=(250, 248, 244, 255))
    d.rectangle((4, 27, 31, 29), fill=(196, 226, 238, 255))
    d.rectangle((4, 34, 31, 36), fill=(244, 150, 172, 255))
    d.rectangle((4, 40, 31, 41), fill=(206, 200, 208, 255))
    for x in (8, 27):
        d.ellipse((x - 3, 39, x + 3, 45), fill=(70, 60, 78, 255))
        d.ellipse((x - 1, 41, x + 1, 43), fill=(190, 190, 200, 255))
    for x, colour in ((10, (244, 190, 206, 255)), (17, (250, 236, 190, 255)), (24, (164, 118, 84, 255))):
        d.ellipse((x - 2, 23, x + 2, 27), fill=colour, outline=(110, 84, 92, 255))
    d.rectangle((17, 14, 18, 26), fill=(200, 200, 208, 255))
    out.alpha_composite(shade_.crop((0, 0, shade_.width, 28)), ((36 - shade_.width) // 2, 0))
    return out


def swimming_pool():
    im = art("gen5").crop((61, 6552, 133, 6626))
    px = im.load()
    water = Image.new("RGBA", im.size)
    tile = recolour(ch(24, 46, 26, 48, False), OTHER_COLOURS["shallows"])
    for x in range(0, im.width, 32):
        for y in range(0, im.height, 32):
            water.paste(tile, (x, y))
    seen, stack = set(), [(36, 44)]
    first = px[36, 44]
    while stack:
        x, y = stack.pop()
        if (x, y) in seen or not (0 <= x < im.width and 0 <= y < im.height) or sum(abs(a - b) for a, b in zip(px[x, y][:3], first[:3])) > 26:
            continue
        seen.add((x, y))
        stack += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    for x, y in seen:
        px[x, y] = water.getpixel((x, y)) if (x, y - 3) in seen else (62, 150, 176, 255)
    return trim(im)


def beach(t):
    """What people brought with them, and what the tide did."""
    land = t.where["land"]
    # the lodge's pool, with Eira's loungers by the other hut
    thing(t, swimming_pool(), 886, 592, depth=60, inset=4)
    thing(t, easel(), 820, 604, depth=8, inset=5)
    red, orange, lilac = ch(47, 14.7, 48, 17), ch(48, 14.7, 49, 17), ch(49, 14.7, 50, 17)
    for im, x, y in ((lilac, 1212, 606), (red, 1164, 612), (orange, 1000, 1046), (lilac, 1390, 1070), (red, 1410, 1072), (orange, 1300, 1112), (red, 330, 780), (lilac, 1700, 760)):
        thing(t, im, x, y, depth=18, inset=1)
    for name, x, y in (("umbrella", 1070, 1048), ("umbrella_red", 1436, 1060), ("umbrella", 354, 772), ("umbrella_red", 1672, 748), ("umbrella", 1330, 1106)):
        thing(t, prop(name), x, y, depth=12, inset=8)
    # Elin's ice creams, and the gift hut's boards
    thing(t, ice_creams(), 770, 776, depth=16, inset=3)
    for x, y, colour, stripe in ((1462, 852, (92, 182, 206, 255), (250, 246, 230, 255)), (1475, 855, (246, 196, 84, 255), (206, 84, 66, 255)), (1488, 852, (232, 128, 140, 255), (250, 246, 230, 255))):
        thing(t, surfboard(colour, stripe), x, y, depth=8, inset=1)
    t.board("Sign_Gifts", "Salt & Shell\nEverything's made on the island, apart from the things that aren't.", 1350, 872)
    t.board("Sign_Cards", "Island Cards\nThe best box is behind the counter. You'll know when it's yours.", 684, 846)
    for im, x, y in ((ch(23, 109.6, 25, 111), 566, 832), (prop("crate_brown"), 590, 826)):
        thing(t, im, x, y, depth=9, inset=2)
    # by the bait hut: the boat, the nets and the catch
    f = Image.open(BAIT_HUT).convert("RGBA")
    boat, net, line = (trim(f.crop(box)) for box in ((160, 250, 256, 320), (0, 58, 32, 96), (72, 284, 118, 316)))
    thing(t, boat, 596, 934, depth=24, inset=6)
    for im, x, y in ((net, 552, 962), (net, 398, 936), (prop("crate"), 382, 918), (prop("crate_tall"), 396, 914)):
        thing(t, im, x, y, depth=9, inset=3)
    for x in (326, 372):
        d = ImageDraw.Draw(t.ground)
        d.rectangle((x - 2, 836, x + 1, 866), fill=(92, 62, 46, 255))
        d.line((x - 1, 837, x - 1, 865), fill=(158, 114, 78, 255))
        t.solid(x - 3, 860, 6, 6)
    t.ground.alpha_composite(line, (349 - line.width // 2, 838))
    taken(t, 320, 830, 380, 870)
    t.board("Sign_Bait", "Hook & Line\nBait, rods and advice. The advice is free.", 548, 990)
    # the way in
    bunting = ch(14, 99, 23, 103, False)
    bunting.paste((0, 0, 0, 0), (20, 40, 124, 64))
    bunting = trim(bunting)
    x, y = 682 - bunting.width // 2, 1082 - bunting.height
    t.over.alpha_composite(bunting, (x, y))
    for side in (-1, 1):
        t.solid(682 + side * (bunting.width // 2 - 7) - 5, 1072, 10, 8)
    taken(t, x, y, x + bunting.width, 1090)
    t.board("Sign_Welcome", "Welcome to Southern Island\nPlease take your shoes off. Everybody does in the end.", 792, 1088, True)
    # further along
    thing(t, ch(17, 36, 19, 38), 1236, 1092, depth=20, inset=3)
    t.read("Sign_Castle", "Somebody's written KEEP OUT on the drawbridge. It's four inches wide.", 1236, 1090, 34, 22)
    thing(t, prop("log"), 1104, 1080, depth=9)
    thing(t, prop("log"), 944, 1082, depth=9)
    fire(t, 1132, 1040)
    t.board("Sign_Nanu", "Quiet Beach\nPlease don't wake Nanu unless it's for a match. He'll say it isn't a good time. It never is.", 930, 1112)
    d = ImageDraw.Draw(t.ground)                       # Cai's lunch
    d.rectangle((760, 1050, 770, 1057), fill=(150, 160, 176, 255), outline=(66, 66, 84, 255))
    d.line((761, 1051, 769, 1051), fill=(222, 230, 238, 255))
    d.rectangle((764, 1047, 766, 1049), outline=(66, 66, 84, 255))
    taken(t, 754, 1042, 776, 1062)
    for x, y, colour in ((1344, 1024, (230, 92, 84)), (1262, 1030, (92, 170, 214)), (842, 1096, (244, 196, 84)), (1610, 1000, (230, 92, 84))):      # rings to float in
        d.ellipse((x - 7, y - 5, x + 7, y + 5), fill=colour + (255,), outline=(74, 56, 62, 255))
        d.ellipse((x - 3, y - 2, x + 3, y + 2), fill=(236, 226, 178, 255), outline=(74, 56, 62, 255))
        for a, b in ((-6, -1), (5, -1), (0, -4), (0, 4)):
            d.point((x + a, y + b), fill=(250, 246, 234, 255))
        taken(t, x - 10, y - 8, x + 10, y + 8)
    towels(t)
    d.polygon([(566, 300), (570, 296), (577, 303), (573, 307)], fill=(126, 190, 160, 255), outline=(54, 96, 88, 255))      # and a letter for whoever finds it
    d.rectangle((563, 294, 567, 298), fill=(190, 146, 98, 255), outline=(92, 62, 46, 255))
    d.line((570, 300, 574, 304), fill=(250, 246, 230, 255))
    t.read("Sign_Bottle", "There's a message in the bottle. It says \"Please send biscuits\". It's dated last Tuesday.", 570, 290, 36, 26)
    taken(t, 552, 284, 590, 318)
    # rocks in the shallows, and the big one everybody asks about
    pink, grey = ch(34, 10, 36, 12), ch(42, 8, 44, 10)
    for im, x, y in ((pink, 236, 1010), (grey, 214, 560), (pink, 508, 1130), (grey, 1612, 1226), (pink, 1800, 940), (grey, 1826, 580), (pink, 1130, 262), (grey, 470, 250), (pink, 1000, 286), (grey, 1490, 262), (pink, 1398, 1240)):
        if not land[y - 26:y + 4, x - 18:x + 18].any():
            t.build(im, x, y, depth=12, solid=False)
    t.build(ch(50, 0, 56, 8), 1886, 1010, depth=20, solid=False)
    t.board("Sign_Rock", "The Rock\nThere's a very long story about it. It turns out to be a rock.", 1690, 918)
    swim_line(t)


def towels(t):
    for x, y, a, b in ((1352, 1086, (92, 170, 214), (240, 244, 246)), (1470, 1040, (236, 150, 84), (252, 232, 196)), (300, 700, (206, 98, 132), (250, 226, 232)), (1716, 700, (108, 176, 120), (236, 246, 220)),
                       (1080, 1100, (150, 120, 200), (232, 224, 246))):
        im = Image.new("RGBA", (16, 28))
        d = ImageDraw.Draw(im)
        d.rectangle((0, 0, 15, 27), fill=a + (255,), outline=shade(a, 0.6))
        for i in range(4, 26, 6):
            d.rectangle((1, i, 14, i + 1), fill=b + (255,))
        t.flat(im, x, y)
        taken(t, x - 9, y - 15, x + 9, y + 15)


def fire(t, x, y):
    """Stones round what's left of last night's fire."""
    d = ImageDraw.Draw(t.ground)
    d.ellipse((x - 9, y - 6, x + 9, y + 6), fill=(92, 80, 78, 255))
    d.line((x - 6, y + 2, x + 6, y - 3), fill=(54, 40, 40, 255), width=2)
    d.line((x - 6, y - 3, x + 6, y + 2), fill=(74, 52, 46, 255), width=2)
    for a in range(0, 360, 40):
        px, py = x + 11 * math.cos(math.radians(a)), y + 7 * math.sin(math.radians(a))
        d.ellipse((px - 3, py - 2, px + 3, py + 3), fill=(168, 160, 156, 255), outline=(84, 76, 84, 255))
        d.point((px - 1, py - 1), fill=(214, 208, 200, 255))
    t.solid(x - 12, y - 8, 24, 12)
    taken(t, x - 18, y - 16, x + 18, y + 14)


def swim_line(t):
    """Floats on a rope: as far out as Rhys lets anybody go."""
    d = ImageDraw.Draw(t.ground)
    points = curve(((1300, 1196), (1330, 1232), (1420, 1246), (1530, 1216), (1610, 1150), (1640, 1090)), 8)
    d.line(points, fill=(236, 246, 244, 255), width=1)
    for i, (x, y) in enumerate(points[1:-1]):
        colour = ((224, 84, 72), (250, 246, 236))[i % 2]
        d.ellipse((x - 3, y - 2, x + 3, y + 3), fill=colour + (255,), outline=shade(colour, 0.55))
        d.line((x - 3, y + 4, x + 3, y + 4), fill=(200, 240, 236, 255))


def lamps(t):
    """Lanterns along the paths, lit from tea time."""
    left = art("alola_town").crop((33, 30, 63, 80))
    glow = neon(left, 200, 110)
    for x, y, turned in ((770, 1000, 1), (636, 1000, 0), (772, 880, 0), (900, 892, 1), (1156, 884, 0), (1246, 806, 1), (1056, 960, 1), (984, 960, 0), (1236, 690, 0), (1154, 742, 1), (862, 742, 1), (738, 706, 1), (560, 880, 1),
                         (1300, 836, 0), (668, 648, 0), (1352, 620, 0), (1532, 620, 1), (836, 640, 0), (742, 1160, 1), (742, 1296, 1), (622, 1160, 0)):
        im, lit = (flip(left), flip(glow)) if turned else (left, glow)
        x0, y0 = t.build(im, x, y, depth=8, inset=11, glow=lit)
        taken(t, x0 - 2, y0 + 16, x0 + im.width + 2, y + 4)
        t.light(x + (-5 if turned else 5), y - 16, 1.7, 0.46)
    for x, y in ((1040, 602), (620, 808), (1408, 839), (472, 910), (980, 770), (1058, 770)):
        t.light(x, y, 1.5, 0.4)


def shaded_palm(t, name, x, y, solid=True):
    """A palm with the shadow of its crown beside it."""
    im = Image.new("RGBA", (40, 14))
    d = ImageDraw.Draw(im)
    d.ellipse((2, 2, 37, 11), fill=(40, 32, 64, 44))
    d.ellipse((8, 0, 28, 13), fill=(40, 32, 64, 44))
    reach = {"palm_tall": 34, "palm_mid": 24, "palm_low": 14}[name]
    t.ground.alpha_composite(im, (round(x + reach - 8), round(y - 8)))
    t.tree(name, x, y, solid=solid)
    taken(t, x - 14, y - 20, x + 14, y + 6)


def palms(t):
    """Palms along the beach in twos and threes, a few by the huts, and the ones on the hill."""
    w = t.where
    for x, y, name in ((956, 556, "palm_tall"), (1126, 548, "palm_tall"), (1238, 566, "palm_mid"), (846, 500, "palm_mid"), (556, 806, "palm_tall"), (716, 806, "palm_mid"), (1452, 800, "palm_mid"),
                       (516, 1010, "palm_mid"), (396, 846, "palm_tall"), (876, 1064, "palm_tall"), (900, 1072, "palm_low"), (1096, 1024, "palm_tall"), (1184, 1050, "palm_low"), (836, 960, "palm_mid"), (1120, 960, "palm_low"),
                       (1380, 986, "palm_tall"), (1406, 994, "palm_mid"), (1540, 960, "palm_mid"), (1230, 948, "palm_mid"), (1650, 848, "palm_tall"), (1676, 856, "palm_low"), (1748, 640, "palm_mid"), (1556, 1066, "palm_tall"),
                       (1500, 868, "palm_low"), (1036, 420, "palm_tall"), (1062, 428, "palm_mid"), (1160, 388, "palm_tall"), (980, 380, "palm_mid"), (1100, 480, "palm_low"), (1212, 420, "palm_mid"), (318, 640, "palm_tall"),
                       (344, 648, "palm_low"), (300, 840, "palm_mid"), (420, 720, "palm_tall"), (446, 728, "palm_mid"), (502, 740, "palm_low"), (390, 990, "palm_mid"), (460, 1010, "palm_low"), (850, 700, "palm_low"),
                       (1290, 748, "palm_mid"), (1590, 760, "palm_tall"), (1616, 768, "palm_mid"), (1196, 1118, "palm_mid")):
        if free(t, x - 12, y - 14, x + 12, y + 4):
            shaded_palm(t, name, x, y)
    for x, y, name in ((150, 966, "palm_tall"), (170, 970, "palm_low"), (1884, 402, "palm_tall"), (1910, 408, "palm_mid"), (1866, 408, "palm_low"), (1890, 1246, "palm_mid")):
        shaded_palm(t, name, x, y, solid=False)
    # the top of the hill nobody can get to
    top = w["peak"]
    kinds = ("palm_tall", "round_dark", "palm_mid", "cloud", "root", "palm_tall", "olive", "bottle")
    for row, base in enumerate(range(352, 452, 24)):
        x = 1300 + (row % 2) * 20
        while x < 1660:
            bx, by = x + t.rng.randrange(-6, 7), base + t.rng.randrange(-4, 5)
            x += t.rng.choice((36, 42, 48))
            if top[max(0, by - 12):by + 8, bx - 16:bx + 16].all():
                t.tree(t.rng.choice(kinds), bx, by, solid=False)


def growing(t):
    """Grass and flowers where it's green; shells, dune grass and what the sea left where it isn't."""
    w = t.where
    for x, y, bw, bh in t.solids:
        taken(t, x - bw / 2 - 5, y - bh / 2 - 8, x + bw / 2 + 5, y + bh / 2 + 6)
    for x, y in [p[:2] for p in PEOPLE] + [m[1:3] for m in t.markers]:
        taken(t, x - 16, y - 20, x + 16, y + 14)
    green = (w["jungle"] & ~w["deep"] | w["terrace"] & ~w["face"]) & ~w["worn"] & ~t.busy
    green &= shift(green, 6, 0) & shift(green, -6, 0) & shift(green, 0, 6) & shift(green, 0, -6)
    spots = [(x, y) for y in range(0, t.h - 16, 16) for x in range(0, t.w - 16, 16) if green[y + 1:y + 15, x + 1:x + 15].all()]
    t.rng.shuffle(spots)
    left = set(spots)
    for x, y in spots[:30]:
        colours = t.rng.choice(((1, 5, 9), (2, 6, 9), (10, 9, 0), (6, 1, 2)))
        for dx, dy in ((0, 0), (16, 0), (0, 16), (-16, 0)):
            if (x + dx, y + dy) in left and t.rng.random() < 0.7:
                left.discard((x + dx, y + dy))
                t.ground.alpha_composite(flower(t.rng.choice(colours)), (x + dx, y + dy))
    tuft, star = ch(20, 47, 21, 48, False), [ch(24, 29, 25, 30, False), ch(25, 29, 26, 30, False)]
    for i, at in enumerate(s for s in spots if s in left):
        if i % 6 == 0:
            t.ground.alpha_composite(tuft, at)
        elif i % 23 == 3:
            t.ground.alpha_composite(t.rng.choice(star), at)
    sand = w["land"] & ~w["islets"] & ~w["jungle"] & ~w["terrace"] & ~w["way"] & ~w["face"] & ~t.busy
    inland = sand & (away(~w["land"], 14) >= 14)
    dune = [ch(19, 36, 20, 37), ch(20, 36, 21, 37), ch(19, 37, 20, 38)]
    finds = [ch(10, 25, 11, 26), ch(10, 24, 11, 25), shell((244, 196, 176)), shell((236, 226, 240)), starfish((232, 118, 84)), starfish((222, 96, 124)), pebble(), pebble()]
    ys, xs = np.nonzero(inland)
    picks = t.rng.sample(range(len(xs)), 900)
    count = {"dune": 0, "find": 0}
    for i in picks:
        x, y = int(xs[i]), int(ys[i])
        kind = "dune" if t.rng.random() < 0.42 else "find"
        if count[kind] >= {"dune": 46, "find": 62}[kind] or not inland[max(0, y - 9):y + 9, max(0, x - 10):x + 10].all():
            continue
        count[kind] += 1
        inland[max(0, y - 30):y + 30, max(0, x - 34):x + 34] = False
        if kind == "dune":
            for dx, dy in ((0, 0), (13, 5), (-11, 7))[:t.rng.choice((1, 2, 3))]:
                if sand[y + dy - 4:y + dy + 6, x + dx - 8:x + dx + 8].all():
                    t.flat(t.rng.choice(dune), x + dx, y + dy)
        else:
            t.flat(t.rng.choice(finds), x, y)


def shell(colour):
    out = Image.new("RGBA", (8, 7))
    d = ImageDraw.Draw(out)
    d.polygon([(0, 3), (2, 0), (5, 0), (7, 3), (4, 6), (3, 6)], fill=colour + (255,), outline=shade(colour, 0.6))
    for x in (2, 5):
        d.line((x, 1, 3 + x // 5, 5), fill=shade(colour, 0.8))
    return out


def starfish(colour):
    out = Image.new("RGBA", (9, 9))
    for x, y in ((4, 0), (4, 1), (3, 2), (5, 2), (0, 3), (1, 3), (2, 3), (6, 3), (7, 3), (8, 3), (1, 4), (7, 4), (2, 5), (6, 5), (1, 6), (7, 6), (1, 7), (4, 6), (3, 7), (7, 7), (5, 7)):
        out.putpixel((x, y), shade(colour, 0.62))
    for x, y in ((4, 2), (3, 3), (4, 3), (5, 3), (2, 4), (3, 4), (4, 4), (5, 4), (6, 4), (3, 5), (4, 5), (5, 5), (2, 6), (3, 6), (5, 6), (6, 6)):
        out.putpixel((x, y), colour + (255,))
    out.putpixel((4, 3), shade(colour, 1.18))
    return out


def pebble():
    out = Image.new("RGBA", (13, 7))
    d = ImageDraw.Draw(out)
    d.ellipse((0, 1, 7, 6), fill=(186, 176, 164, 255), outline=(124, 112, 108, 255))
    d.line((2, 2, 4, 2), fill=(222, 214, 200, 255))
    d.ellipse((8, 3, 12, 6), fill=(172, 160, 150, 255), outline=(124, 112, 108, 255))
    return out


PEOPLE = [(846, 599), (730, 437), (1335, 560), (1176, 612), (699, 563), (741, 1051), (474, 562), (1148, 804), (592, 663), (1174, 1104), (892, 1016), (613, 973), (1196, 697),
          (1513, 739), (1293, 995), (799, 789), (1224, 879), (1570, 899), (564, 588), (1515, 543), (918, 956), (1230, 476), (728, 987), (817, 811), (930, 335)]
MARKERS = (("Boat_Arrival", 682, 1190), ("Boat_Captain", 648, 1244), ("Kiosk", 980, 765), ("Points_Shop", 1058, 765), ("Kahuna_Nanu", 1024, 1040), ("Kahuna_Hapu", 634, 506),
           ("Kahuna_Olivia", 1438, 546), ("Fishing_Player", 1024, 1156), ("Fishing_Olly", 980, 1156), ("Fishing_Ellie", 1068, 1156))


def walls(t):
    """Where nobody can walk: the sea, the banks, the thick of the jungle and the top of the hill."""
    w = t.where
    shut = ~w["land"] | w["islets"] | w["face"] | w["peak"]
    for name in ("terrace", "hill"):
        top = w[name]
        shut |= top & ~(shift(top, 5, 0) & shift(top, -5, 0) & shift(top, 0, 5) & shift(top, 0, -3))
    shut |= w["deep"] & shift(w["deep"], 10, 0) & shift(w["deep"], -10, 0) & shift(w["deep"], 0, -12)
    for x0, y0, x1, y1 in t.stairs + [(DECK[0] + 2, DECK[1], DECK[2] - 2, DECK[3]), (PIER[0] + 4, PIER[1], PIER[2] - 4, PIER[3] - 8)]:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    for target, x, y in (("Lodge", 1040, 623), ("Card_Hut", 620, 829), ("Gift_Hut", 1408, 860), ("Bait_Hut", 472, 931)):
        t.door("Southern_Island_" + target, x, y, "below", (34, 12))


class Island(Town):
    def board(self, name, text, cx, base, big=False):
        """A wooden sign on a branch, to walk up to."""
        im = al(352, 34, 400, 79) if big else al(416, 48, 448, 78)
        thing(self, im, cx, base, depth=8, inset=im.width // 2 - 6)
        self.read(name, text, cx, base - 4, 38, 22)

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
    for name, x, y in MARKERS:
        t.marker(name, x, y)
    shapes(t)
    ground(t)
    t.bare = t.ground.copy()
    stairs(t)
    huts(t)
    stall(t)
    deck_and_pier(t)
    hilltop(t)
    grove(t)
    beach(t)
    lamps(t)
    palms(t)
    growing(t)
    walls(t)
    t.spawn = (682, 1190)
    return t


MAPS = {"Southern_Island": island}
