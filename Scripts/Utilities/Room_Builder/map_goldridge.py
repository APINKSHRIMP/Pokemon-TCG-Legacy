"""Goldridge outdoors: the old mining town at the foot of the mountain, and the cold top of it, with nothing but a cable
car in between.

The bottom is four streets of dirt and paving, each on its own shelf and each a little shorter than the one below, over
a harbour with the aquarium in it. The higher the shelf, the less grass and the fewer pines. The top is dirt and rock
under thin snow: the arena, the lookout, and rock faces going down on every side.
"""
import math

import numpy as np
from PIL import ImageDraw, ImageFilter

import map_southern_island as isl
import rocks
from drawn import things
from city_kit import City, PAVING, drawn, night_glow, noise, picture_of, quay_wall, shift, slabs
from map_silver_lake import span
from room_kit import PROJECT, Image, beside
from tile_kit import PINES as FIRS, Kit
from town_kit import art, flower, recolour, soften

INK = (52, 40, 48, 255)
STAIR = 97
PINES = tuple("pine" + kind for kind in ("", "_broad", "_tall", "_wide", "_short", "_slim"))
FROSTED = tuple("frost" + kind for kind in ("", "_broad", "_tall", "_wide", "_short", "_slim"))


def snowy(c):
    """The light tips of a pine with snow on them."""
    light = c[0] * 0.3 + c[1] * 0.59 + c[2] * 0.11
    return tuple(min(255, v + 6) for v in (light * 0.55 + 118, light * 0.5 + 134, light * 0.4 + 166)) if c[1] * 1.12 >= c[0] and light > 96 else c


class Mountain(Kit):
    """Goldridge's pines are those of sheet 702, with snow on them at the top."""
    trees_of = {name: (FIRS, n % 5 + 1) for names in (PINES, FROSTED) for n, name in enumerate(names)}
    tint = {name: snowy for name in FROSTED}


DIRT = recolour(art("gen5tiles").crop((32, 4607, 64, 4639)), lambda c: (c[0] * 0.55 + 66, c[1] * 0.62 + 50, c[2] * 0.58 + 48))
ROCK = recolour(art("gen5tiles").crop((32, 16, 64, 48)), lambda c: (c[0] * 0.98, c[1] * 0.96, c[2] * 0.98))
SNOW = recolour(art("gen5tiles").crop((32, 1600, 64, 1632)), lambda c: (c[0] * 0.95, c[1] * 0.99 + 2, min(255, c[2] * 1.02)))


def share_of(where, grain, share):
    """The `share` of `where` in which `grain` is highest."""
    if share <= 0 or not where.any():
        return np.zeros_like(where)
    return where & (grain > np.quantile(grain[where], 1 - share))


def patchy(t, seed):
    """Big soft patches with a ragged edge."""
    return noise(t, 88, seed) + noise(t, 34, seed + 1) * 0.5 + noise(t, 9, seed + 2) * 0.16 + noise(t, 4, seed + 3) * 0.07


def cover(t, m, tile, rim=None, under=None):
    """Lay `tile` over m; rim: the colour of its edge, under: of the line of shadow south of it."""
    px = np.array(t.ground)
    flat = np.array(t.pattern(tile, t.w, t.h))
    px[m] = flat[m]
    if rim:
        px[rocks.edge_of(m)] = rim
    if under:
        px[shift(m, 0, 1) & ~m] = under
    t.ground = Image.fromarray(px)


def earth(t, where, seed):
    """Dirt with bare rock coming through it."""
    cover(t, where, DIRT)
    cover(t, share_of(where, patchy(t, seed), 0.36), ROCK, rim=(146, 120, 98, 255))


def green(t, parts, seed):
    """Grass in patches: [(where, how much of it)]. Gives back where it grew."""
    grain, grown = patchy(t, seed), np.zeros((t.h, t.w), dtype=bool)
    for where, share in parts:
        grown |= share_of(where, grain, share)
    t.fill("grass", 0, 0, t.w, t.h, picture_of(grown))
    px = np.array(t.ground)
    px[rocks.edge_of(grown)] = (132, 158, 92, 255)
    px[shift(grown, 0, 1) & ~grown] = (112, 92, 74, 255)
    t.ground = Image.fromarray(px)
    return grown


def snow(t, parts, seed):
    """Thin snow in patches: [(where, how much of it)]."""
    grain, lying = patchy(t, seed), np.zeros((t.h, t.w), dtype=bool)
    for where, share in parts:
        lying |= share_of(where, grain, share)
    cover(t, lying, SNOW, rim=(212, 220, 238, 255), under=(120, 106, 112, 255))
    return lying


def capped(im, deep=4, seed=1):
    """A thing with a little snow on whatever faces the sky."""
    px = np.array(im)
    solid = px[:, :, 3] > 200
    rng = np.random.default_rng(seed)
    wave = np.convolve(rng.random(im.width + 8), np.ones(5) / 5, "same")[4:im.width + 4]
    for x in range(im.width):
        ys = np.nonzero(solid[:, x])[0]
        if not len(ys) or ys[0] > im.height * 0.62:
            continue
        thick = max(1, round(deep * (0.45 + wave[x])))
        for k in range(1, thick + 1):
            y = ys[0] + k
            if y < im.height and solid[y, x]:
                px[y, x] = (246, 248, 254, 255) if k < thick else (196, 208, 232, 255)
    return Image.fromarray(px)


def lips(t, tops):
    """The light edge along the top of every rock face."""
    px = np.array(t.ground)
    for m in tops:
        px[m & ~shift(m, 0, -3) & shift(m, 0, -1)] = (206, 180, 150, 255)
    t.ground = Image.fromarray(px)


def snowy_lips(t, tops, seed):
    """White along the upper edge of every rock face."""
    px, grain = np.array(t.ground), noise(t, 14, seed)
    for m in tops:
        for k in range(7):
            line = m & ~shift(m, 0, -(k + 1)) & (grain > k * 0.26 - 1.0)
            px[line] = (244, 247, 253, 255) if k else (190, 202, 228, 255)
    t.ground = Image.fromarray(px)


def contour(cx, half, base, drop, bend, seed, close=0):
    """The front edge of a shelf: furthest out in the middle, drawing back to the sides like a line on a map of a hill.
    close: how sharply its two ends turn uphill, for a shelf narrower than the map."""
    def y(x):
        u = abs(x - cx) / half
        return max(1, base - drop * u * u - close * max(0, u - 0.72) ** 2 * 10 + bend * math.sin(x / 118 + seed) + bend * 0.5 * math.sin(x / 47 + seed * 2))
    return y


def above(edges, gap=44):
    """Each edge kept well clear of the one before it."""
    out = edges[:1]
    for e in edges[1:]:
        out.append(lambda x, e=e, last=out[-1]: max(1, min(e(x), last(x) - gap)))
    return out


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


def rail(t, edge, x0, x1, gaps, lift=4, cold=False):
    """One unbroken railing that follows an edge, open where the stairs are."""
    whole = np.array(drawn("15_lookout", 2, 62) if not cold else capped(drawn("15_lookout", 2, 62), 3))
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


def boulders(t, *spots, cold=False):
    """Loose rock: (x, y, which of the brown ones, how wide)."""
    for x, y, n, wide in spots:
        im = drawn("99_rocks", n, wide)
        x0, x1 = round(x - wide / 2), round(x + wide / 2)
        if t.free(x0, y - im.height * 0.7, x1, y) and not t.face[round(y - im.height * 0.5):y, max(0, x0):x1].any():
            t.thing(capped(im, 5, x) if cold else im, x, y, depth=round(im.height * 0.6))


def heather(t, *spots):
    """Low bushes: (x, y, 1 purple or 2 white or 3 green)."""
    for x, y, kind in spots:
        im = drawn("59_mountain_plants", {1: 8, 2: 10, 3: 12}[kind], {1: 34, 2: 30, 3: 24}[kind])
        if t.free(x - 18, y - im.height, x + 18, y + 30):
            t.thing(im, x, y, depth=8)


def water(t, mask):
    """Still or running water let into the ground, with a bank."""
    t.fill("pond", 0, 0, t.w, t.h, picture_of(mask))
    px = np.array(t.ground)
    px[mask & ~shift(mask, 0, 6)] = (112, 84, 74, 255)
    px[mask & shift(mask, 0, 6) & ~shift(mask, 0, 8)] = (206, 236, 246, 255)
    px[rocks.edge_of(mask)] = (72, 58, 66, 255)
    t.ground = Image.fromarray(px)


def cable(t, points):
    """The car's two ropes over the pylons. Cable_Car.gd runs the cabins along the markers."""
    d = ImageDraw.Draw(t.over)
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        for off in (-7, 7):
            d.line((x0 + off, y0, x1 + off, y1), fill=INK, width=3)
            d.line((x0 + off, y0, x1 + off, y1), fill=(148, 150, 160, 255), width=1)
    for i, at in enumerate(points, 1):
        t.marker("Cable_Rope_%d" % i, *at)


def boarding_deck(im):
    """The station with its fence open in the middle and planks where the cabin stands."""
    d, h = ImageDraw.Draw(im), im.height
    left, right, top, front = 34, 102, h - 33, h - 6
    d.rectangle((left, top, right, front), fill=(222, 160, 98, 255))
    for i, y in enumerate(range(top + 4, front, 6)):
        d.line((left, y, right, y), fill=(196, 128, 72, 255))
        for x in range(left + 9 + i * 13 % 24, right, 24):
            d.line((x, y - 5, x, y - 1), fill=(204, 138, 80, 255))
    d.rectangle((left, front, right, h - 2), fill=(168, 98, 52, 255))
    d.line((left, front, right, front), fill=(238, 186, 124, 255))
    d.line((left, h - 1, right, h - 1), fill=INK)
    return im


def cable_station(t, n, cx, base):
    """The cable car's station: up the front into the open cabin, everything else is shut off."""
    lit(t, "58_cable_car", n, 136, cx, base, boarding_deck, solid=False)
    for side in (-1, 1):
        t.solid(cx + side * 40 - 26, base - 78, 52, 78)
    t.solid(cx - 14, base - 78, 28, 78 - DECK)
    t.marker("Cable_Cabin", cx, base)


def lit(t, sheet, n, wide, cx, base, change=None, **more):
    """A house whose windows shine at night. The panes are found on the full-size drawing, where they are still blue."""
    im, whole = drawn(sheet, n, wide) if change is None else change(drawn(sheet, n, wide)), np.asarray(things(sheet)[n - 1]).astype(int)
    r, g, b, a = (whole[:, :, i] for i in range(4))
    glass = (a > 200) & (b >= r + 4) & (g >= r) & (b > 190)
    glass = np.asarray(picture_of(glass).resize(im.size, Image.BOX)) > 128
    glow = np.zeros(glass.shape + (4,), dtype=np.uint8)
    glow[glass] = (255, 224, 140, 255)
    t.ground.alpha_composite(Image.new("RGBA", (im.width, 9), (40, 32, 64, 80)), (round(cx - im.width / 2) + 5, base - 5))
    t.build(im, cx, base, depth=round(im.height * 0.62), inset=3, glow=Image.fromarray(glow), **more)
    t.take(cx - im.width / 2 - 4, base - im.height - 2, cx + im.width / 2 + 4, base + 6)
    return im


def stone_lantern(t, x, base):
    """The lamps of the cold top: squat, of stone, with a warm window."""
    im = drawn("249b", 5, 19)
    px = np.asarray(im).astype(int)
    glow = np.zeros(px.shape, dtype=np.uint8)
    glow[(px[:, :, 3] > 200) & (px[:, :, 0] > 190) & (px[:, :, 0] > px[:, :, 2] + 70)] = (255, 232, 150, 255)
    t.build(im, x, base, depth=9, inset=4, glow=Image.fromarray(glow))
    t.take(x - 11, base - 14, x + 11, base + 3)
    t.light(x, base - im.height + 14, 2.3, 0.62)


def cold_house(t, n, cx, base):
    """A house of the top street. Its chimney's smoke is Living_Map's, so the drawn puffs come off."""
    whole = things("248b")[n - 1]
    k = 112 / whole.width
    lit(t, "248b", n, 112, cx, base, lambda im: crop_top(im, round(66 * k)))


def crop_top(im, rows):
    im.paste((0, 0, 0, 0), (0, 0, im.width, rows))
    return im


def firewood(t, x, base, cold=False):
    im = drawn("249b", 2, 34)
    t.thing(capped(im, 3, 4) if cold else im, x, base, depth=14)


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


def pines(t, x0, y0, x1, y1, chance, kinds=PINES, across=46, down=38, rounds=3):
    """rounds: how often the gaps are gone over again; the more, the closer they stand."""
    for _ in range(rounds):
        t.grow(kinds, x0, y0, x1, y1, across, down, chance * 0.72, keep=20, loose=17, tall=62 if rounds < 5 else 50)


# -- the bottom ----------------------------------------------------------------------------------------
W, H, MID = 2240, 2464, 1120
TALL = rocks.STEP * 2
# How far a passenger gets up onto the cable car's platform.
DECK = 30
SHEER = rocks.STEP * 4
QUAY = 2068
EDGES = [contour(MID, 1120, *e) for e in ((1612, 150, 7, 1.0), (1316, 170, 8, 2.1), (1020, 190, 8, 0.4), (724, 210, 8, 3.0))]
RANGE = [(250, 1990), (250, 1960), (420, 1880), (560, 1800)]          # how far each street goes
STAIRS = [(830, 1400), (1080, 1540), (720, 1500), (1100,)]
PEAKS = above([contour(MID, 1120, 356, 170, 14, 1.4), contour(1040, 1120, 186, 130, 14, 0.3), contour(1200, 1120, 24, 90, 12, 2.0)], 128)
CRAGS = [(0, 1352, 196, 92), (0, 742, 210, 96), (0, 440, 250, 110), (W, 1346, 190, 96), (W, 1044, 212, 96), (W, 742, 230, 96), (W, 440, 260, 110)]
STREAM = 1700
GREENERY = (0.46, 0.28, 0.16, 0.07)     # how much of each shelf is grass
TREES = (1.0, 0.84, 0.6, 0.42)


def houses(t, level, *row, sheet="53_old_town_houses", wide=106):
    """Houses along a street, each standing back from its edge: (where, which)."""
    for x, n in row:
        lit(t, sheet, n, wide, x, round(EDGES[level](x)) - 88)


def harbour():
    t = Mountain("Goldridge_Harbour", W // 16, H // 16, seed=73)
    t.spawn = (MID, 1930)
    t.start()
    w, t.open = t.where, []
    tops = [shelf(t, e) for e in EDGES] + [shelf(t, p) for p in PEAKS]
    ys, xs = np.indices((H, W))
    run = np.array([STREAM + 9 * math.sin(y / 70) for y in range(H)])
    line = np.abs(xs - run[:, None]) < 25
    canal = (np.abs(xs - STREAM) < 31) & (ys > EDGES[0](STREAM))
    low = t.drawing(("box", 176, 1500, 2064, QUAY)) & ~canal
    built = low & ~tops[0]
    w.update(high=tops[0], low=low, land=tops[0] | low | shift(tops[0], 0, TALL), islets=np.zeros_like(low))
    isl.sea(t)
    earth(t, tops[0] | low, 21)
    levels = [tops[i] & ~tops[i + 1] for i in range(4)]
    grown = green(t, [(built & (ys < 1980), 0.40)] + list(zip(levels, GREENERY)), 40)
    streets = np.zeros_like(low)
    for level, (a, b) in enumerate(RANGE):
        streets |= band(t, EDGES[level], 12, 86, a, b)
        for x in STAIRS[level]:
            y = EDGES[level](x)
            under = y + TALL
            to = QUAY - 40 if level == 0 else EDGES[level - 1](x) - 50
            streets |= t.drawing(("box", x - 27, y - 40, x + 27, y), ("box", x - 27, under, x + 27, to)) & (tops[level - 1] if level else low)
    # the station's platform, and the ways up to the mine and the cable car
    streets |= t.drawing(("box", 190, 1130, 700, 1320)) & shift(tops[1], 0, -14)
    for x in (800, 1420):
        streets |= t.drawing(("box", x - 24, 490, x + 24, EDGES[3](x) - 40))
    # down at the water: a promenade, the round square with the compass, and the aquarium's forecourt
    streets |= t.drawing(("box", 176, QUAY - 74, 2064, QUAY), ("round", MID - 280, 1836, MID + 280, 2150), ("box", 830, 1920, 1400, QUAY), ("box", 300, 1866, 760, QUAY)) & built
    pave(t, streets)
    w["low_face"] = quay_wall(t, built, 26, tops[0])
    rails(t, [(-20, 1106), (660, 1106)])
    faces = np.zeros_like(low)
    for i, m in enumerate(tops):
        faces |= rocks.raise_rock(t, m, SHEER if i > 3 else TALL, paint_top=False) & ~m
    lips(t, tops)
    crags = np.zeros_like(low)
    for i, (x, y, a, b) in enumerate(CRAGS):
        crags |= rocks.rough_shape(t, [(x + a * math.cos(k), y + b * math.sin(k)) for k in np.linspace(0, 6.28, 20)], 0.34, 9, 11 + i)
    cover(t, crags, ROCK)
    faces |= rocks.raise_rock(t, crags, TALL, paint_top=False)
    lips(t, [crags])
    # the stream, and every fall it makes on the way down
    water(t, line & tops[0] & ~faces & (ys < EDGES[0](STREAM)))
    for e, tall in [(p, SHEER) for p in PEAKS[::-1]] + [(e, TALL) for e in EDGES[::-1]]:
        y = round(e(STREAM))
        fall(t, run[max(0, y)], y - 3, y + tall + (8 if e is EDGES[0] else 2), 54)
    t.stream = line & tops[0]
    t.take(STREAM - 44, 0, STREAM + 44, QUAY)
    t.shelves, t.crags = tops, crags
    t.phone = {"steps": tops, "crags": crags, "green": grown, "path": streets, "slab": low & ~tops[0], "wet": line & tops[0], "land": w["land"]}
    t.face = faces
    open_ground = (tops[0] | built) & ~streets & ~faces & ~line
    t.grass = open_ground
    for level, row in enumerate(STAIRS):
        for x in row:
            stairs(t, EDGES[level], x, TALL)
    for level in range(4):       # over the stream
        cross(t, run, round(EDGES[level](STREAM)) - 76)
    cross(t, run, QUAY - 68)
    station(t)
    for level, (a, b) in enumerate(RANGE):
        rail(t, EDGES[level], a, b, [(x - 30, x + 30) for x in STAIRS[level]] + [(STREAM - 26, STREAM + 26)])
    # first street: the inn and the card shop, side by side in the middle
    for n, x, sign, room, down in ((2, 940, pan_sign(), "Goldridge_Inn", 60), (1, 1190, cards_sign(), "Goldridge_Card_Shop", 44)):
        base = round(EDGES[0](x)) - 88
        im = lit(t, "54_old_town_shops", n, 130, x, base)
        t.over.alpha_composite(sign, (x - sign.width // 2, base - im.height + down))
        t.door(room, x, base - 6, "below")
        for side in (-1, 1):
            t.street_lamp(x + side * 80, base + 12)
    houses(t, 0, (320, 3), (450, 1), (580, 6), (1830, 5), (1944, 1))
    lit(t, "54_old_town_shops", 5, 146, 1610, round(EDGES[0](1610)) - 88)
    houses(t, 1, (790, 2), (920, 5), (1210, 1), (1440, 6), (1920, 5))
    houses(t, 1, (1330, 2), (1800, 1), sheet="53b_old_town_houses", wide=104)
    houses(t, 2, (500, 5), (840, 6), (1220, 3), (1800, 1))
    houses(t, 2, (620, 6), (960, 3), (1390, 5), sheet="53b_old_town_houses", wide=108)
    lit(t, "54_old_town_shops", 4, 128, 1090, round(EDGES[2](1090)) - 88)
    houses(t, 3, (620, 5), (1250, 3), sheet="53b_old_town_houses", wide=110)
    houses(t, 3, (950, 1))
    top_street(t)
    waterfront(t)
    street_things(t)
    boulders(t, (110, 1560, 5, 60), (2150, 1540, 6, 92), (90, 1150, 4, 34), (470, 830, 5, 54), (2010, 820, 6, 88), (700, 560, 4, 32), (1610, 560, 5, 56), (1250, 640, 4, 30), (1960, 560, 6, 90),
             (430, 545, 6, 92), (1500, 660, 4, 30), (1010, 960, 4, 30), (350, 900, 4, 36), (1840, 1650, 4, 34), (2030, 1730, 5, 52), (232, 1760, 5, 50), (1560, 1720, 4, 34), (1290, 1245, 4, 30))
    lawns = [(20, 1236, W - 20, 1600), (20, 960, W - 20, 1300), (20, 660, W - 20, 1000), (20, 420, W - 20, 700)]
    for m, (x0, y0, x1, y1), chance, rounds in zip(levels, lawns, TREES, (7, 5, 3, 2)):
        t.grass = open_ground & m & ~crags
        pines(t, x0, y0 - 150, x1, y1, chance, rounds=rounds)
    t.grass = open_ground & built & (ys < QUAY - 90)
    pines(t, 190, 1600, 2050, 1970, 0.95, rounds=7)
    t.grass = tops[4] & ~faces & ~line
    pines(t, 20, 20, W - 20, 400, 0.3)
    t.grass = crags
    pines(t, 24, 340, W - 24, 1460, 0.8)
    t.grass = open_ground & ~crags
    old_wood(t)
    t.grass = open_ground & grown
    flowers(t, (700, 1480, 3), (1330, 1490, 5), (1060, 1170, 1), (1580, 1180, 3), (1880, 1190, 1), (1500, 1800, 5), (820, 1760, 3))
    walls(t)
    marks(t)
    return t


def cross(t, run, y):
    """A stone bridge over the stream."""
    im = drawn("37_bridges", 1, 88)
    t.ground.alpha_composite(im, (round(run[y] - 44), y))
    t.open.append((STREAM - 44, y + 8, STREAM + 44, y + im.height - 8))


def rails(t, points, dim=1.0):
    """One unbroken line of track along `points`, bent as they bend: the drawn straight piece laid along it."""
    from city_kit import along, curve
    bar = drawn("57_mine_inside", 1, 48).crop((1, 0, 47, 28))
    px, tile = np.array(t.ground), np.array(bar)
    if dim != 1:
        tile[:, :, :3] = tile[:, :, :3] * dim
    line = along(curve(points) if len(points) > 2 else points, 1)
    cx = np.array([p[0] for p in line])
    cy = np.array([p[1] for p in line])
    best = np.full((t.h, t.w), 1e9, dtype=np.float32)
    s_of, v_of = np.zeros((t.h, t.w), dtype=np.int32), np.zeros((t.h, t.w), dtype=np.int32)
    for i, (x, y, dx, dy) in enumerate(line):
        x0, x1, y0, y1 = max(0, int(x) - 22), min(t.w, int(x) + 23), max(0, int(y) - 22), min(t.h, int(y) + 23)
        if x0 >= x1 or y0 >= y1:
            continue
        v, u = np.mgrid[y0:y1, x0:x1]
        far = (u - x) ** 2 + (v - y) ** 2
        near = far < best[y0:y1, x0:x1]
        best[y0:y1, x0:x1][near] = far[near]
        s_of[y0:y1, x0:x1][near] = i
        v_of[y0:y1, x0:x1][near] = np.round((v - y) * dx - (u - x) * dy)[near]
    hit = (best < 380) & (np.abs(v_of) < 14)
    ys, xs = np.nonzero(hit)
    got = tile[np.clip(v_of[ys, xs] + 14, 0, 27), s_of[ys, xs] % 46]
    seen = got[:, 3] > 200
    px[ys[seen], xs[seen]] = got[seen]
    t.ground = Image.fromarray(px)
    return hit


def station(t):
    """In from the west along the mountain, and no further than the buffers. The train is at the platform."""
    stop = drawn("57_mine_inside", 8, 60)
    y = 1092
    t.ground.alpha_composite(stop, (632, y - 6))
    x = 180
    for n in (4, 2, 1):
        car = drawn("46_train", n, 148)
        t.over.alpha_composite(car, (x, y + 28 - car.height))
        x += 147
    t.solid(0, y - 26, 700, 56)
    t.take(0, y - 60, 700, y + 82)
    t.where["track"] = t.drawing(("box", 0, y - 30, 690, y + 36))
    t.door("Port_Silver_Station", 420, y + 40, "below", (54, 16))
    t.build(drawn("15_lookout", 4, 40), 290, y + 60, depth=10)
    t.build(drawn("31_city_street", 4, 15), 326, y + 60, depth=8)
    t.read("Platform", "\"PORT SILVER. 4 hours. Please stand behind the line. The other side of the line is a train.\"", 560, y + 44, 60)
    for u in (240, 370, 500, 630):
        t.street_lamp(u, y + 60)


def top_street(t):
    """The mine on the left, the cable car on the right."""
    mine = drawn("2_goldridge", 8, 128)
    base = 506
    t.build(mine, 800, base, depth=60, inset=4)
    t.take(730, 380, 870, 560)
    t.door("Goldridge_Mine", 800, base - 6, "below", (34, 14))
    for x, n in ((890, 5), (930, 5), (970, 5)):
        t.build(drawn("16_inn_and_mine", n, 36), x, base + 14, depth=14)
    t.take(868, 450, 992, 528)
    t.read("Minecarts", "Three old minecarts, full to the top with gold. A little sign says \"IT'S PAINT. SORRY.\"", 930, base + 10, 110)
    base = 510
    pylon = drawn("58_cable_car", 2, 66)
    head = 326 - pylon.height
    cable(t, [(1420, base - 92), (1530, head + 8), (1610, -10)])
    t.build(pylon, 1530, 326, depth=16)
    t.take(1480, head - 10, 1580, 336)
    t.take(1440, 260, 1510, 380)
    t.take(1530, 0, 1640, head)
    cable_station(t, 1, 1420, base)
    for side in (-1, 1):
        t.street_lamp(1420 + side * 84, base + 12)


def waterfront(t):
    """The aquarium on the left, the square with the compass and its two stalls in the middle, the pier in front."""
    base = 1880
    hall = drawn("251_aquarium_mountain", 1, 372, colours=44)
    t.front(hall, 530, base, target="Goldridge_Aquarium", path=0, size=(40, 14), glow=night_glow("251_aquarium_mountain", "296_night_aquarium_mountain", 1, hall.size))
    t.put_up()
    for side in (-1, 1):
        t.thing(drawn("251b", 9, 46), 530 + side * 78, base + 6, depth=14)
    booth = drawn("61_aquarium_more", 1, 62)
    pink = recolour(booth, lambda c: (c[2], c[1] * 0.72 + 20, c[1] * 0.8 + 30) if c[2] > c[0] + 50 else c)
    t.thing(booth, 344, 1966, depth=30)
    t.thing(pink, 716, 1966, depth=30)
    for u in (420, 640):
        t.street_lamp(u, 1912)
    compass(t, MID, 1962)
    t.read("Compass", "It's a compass set into the stone. North is up the stairs. So is everything else.", MID, 1947, 60)
    for x, name, words in ((956, "Stalls", "\"GOLDRIDGE FISH. If it's still moving, it's not for sale.\""), (1284, "Stalls_2", "\"ROPE, BUCKETS, HATS. Also fish. Everybody here sells fish.\"")):
        lit(t, "54_old_town_shops", 3, 112, x, 1850)
        t.read(name, words, x, 1846, 80)
    for x, n, wide in ((884, 6, 34), (1358, 7, 32)):
        t.thing(drawn("35_warehouses", n, wide), x, 1848)
    houses(t, 0)
    for x, n, base in ((1826, 4, 1806), (1960, 6, 1830)):
        lit(t, "53_old_town_houses", n, 106, x, base)
        way = t.drawing(("box", x - 13, base - 2, x + 13, QUAY - 70))
        pave(t, way)
        t.take(x - 18, base, x + 18, QUAY - 70)
    net = drawn("09_harbour_boats", 7, 15)
    for x in (230, 460, 600, 800, 1010, 1230, 1500, 1640, 1790, 1930):
        t.thing(net, x, QUAY - 8, depth=8)
    for x in (270, 800, 950, 1290, 1470, 1780, 2010):
        t.street_lamp(x, QUAY - 78)
    for x in (880, 1360, 1880):
        t.thing(drawn("15_lookout", 4, 40), x, QUAY - 76, depth=10)
    y0, y1 = QUAY - 8, 2352
    pier = span(6, 70, y1 - y0)
    t.ground.alpha_composite(pier, (MID - 35, y0))
    t.open.append((MID - 22, y0 - 6, MID + 22, y1 - 26))
    t.fishing.append(("Fish_Down", MID, y1 - 34, 56, 28))
    t.fishing.append(("Fish_Down_2", 600, QUAY - 20, 380, 30))
    t.fishing.append(("Fish_Down_3", 1450, QUAY - 20, 180, 30))
    train = PROJECT + "/Image_Assets/Map_Objects/Train/"
    gallop = Image.open(train + "Sea_Gallop.webp").convert("RGBA")
    x, base = MID + 35 + 8 + gallop.width // 2, 2330
    t.boat(gallop, x, base)
    t.extra["Boats/Moored"][2].alpha_composite(Image.open(train + "Sea_Gallop_Open_Lights.webp").convert("RGBA"), (x - gallop.width // 2, base - gallop.height))
    for n, x, wide in ((1, 300, 66), (3, 900, 96), (1, 1580, 66), (3, 1850, 96), (2, 1990, 104)):
        im = drawn("09_harbour_boats", n, wide)
        t.boat(im, x, QUAY + 30 + im.height)


def street_things(t):
    """Lamps along every street, benches with a view, washing and the notice board."""
    for level, (a, b) in enumerate(RANGE):
        for x in range(a + 40, b, 190):
            x = next((v for k in range(0, 72, 6) for v in (x + k, x - k) if t.free(v - 34, round(EDGES[level](v)) - 130, v + 34, round(EDGES[level](v)) - 70)), None)
            if x and abs(x - STREAM) > 60 and not (level == 1 and x < 700):
                t.street_lamp(x, round(EDGES[level](x)) - 74)
    for level, x, name, words in ((3, 1290, "Cable_Bench", "There's a brass plate on the bench. \"For Arthur, who said he'd just sit down for a minute.\""),
                                  (2, 1120, "Terrace_Bench", "It's a good bench. You can see the whole harbour, and somebody's washing."),
                                  (0, 1070, "Inn_Bench", "Somebody's scratched \"REGISTERED TO DEREK\" into the bench. Underneath it says \"NOT ANY MORE\".")):
        y = round(EDGES[level](x)) - 24 if level else round(EDGES[0](x)) - 78
        t.thing(drawn("15_lookout", 4, 40), x, y, depth=10)
        t.read(name, words, x, y - 36, 60, 64)
    x = 940
    y = round(EDGES[3](x)) - 22
    t.read("Deck", "You can see all the way down to the sea from here. You can also see how many stairs there are.", x, y - 24, 90)
    x, y = STREAM - 66, round(EDGES[0](STREAM)) + TALL + 40
    t.read("Waterfall", "It takes nine seconds for the water to come all the way down. You counted. It's ten if you blink.", x, y, 70)
    for level, x in ((0, 516), (0, 1888), (1, 1866), (2, 1154), (2, 1866), (3, 1016)):
        firewood(t, x, round(EDGES[level](x)) - 90)
    t.thing(drawn("47_laundry_and_lobby", 6, 42), 1310, round(EDGES[0](1310)) - 84, depth=10)
    heather(t, *[(x, round(EDGES[level](x)) - up, k) for level, x, up, k in ((0, 700, 100, 1), (0, 1420, 104, 1), (0, 1460, 98, 3), (0, 240, 100, 1), (0, 2040, 90, 1), (1, 1040, 104, 1), (1, 1610, 100, 1), (2, 740, 110, 3), (2, 1890, 100, 3))])


def marks(t):
    front = lambda level, x, up=46: (x, round(EDGES[level](x)) - up)
    for name, at in {"Train_Arrival": (420, 1180), "Boat_Arrival": (MID, 2230), "Boat_Captain": (MID + 56, 2036), "Welcome": (MID, 1912), "Cable_Arrival": (1420, 556), "Cable_Operator": (1470, 526), "Cable_Middle": (1350, 528),
                     "Ticket_Seller": (389, 1956), "Ice_Cream": (761, 1956),
                     "Notice_Board": front(0, 1310, 72), "Shop_Queue_1": front(0, 1212, 74), "Shop_Queue_2": front(0, 1236, 66), "Shop_Queue_3": front(0, 1260, 58), "Shop_Queue_4": front(0, 1284, 48),
                     "View_Player": front(1, 1300, 40), "View_Olly": front(1, 1268, 46), "View_Ellie": front(1, 1332, 48), "View_Alexander": front(1, 1364, 40), "Fishing_Olly": (MID - 6, 2300)}.items():
        t.marker(name, *at)
    spots = [front(3, 700), front(3, 860), front(3, 1190), front(3, 1560), front(2, 480), front(2, 660), front(2, 1010), front(2, 1300), front(2, 1790), front(1, 720), front(1, 880),
             front(1, 1160), front(1, 1500), front(1, 1800), front(1, 1910), (520, 1186), front(0, 380), front(0, 620), front(0, 900), front(0, 1480), (850, 2010), (1010, 1990), (1300, 1950), (1800, 2020),
             (1560, 2020), (430, 1990), (560, 1950), (650, 2020), (1440, 1990), (490, 2030), (1960, 2020)]
    for i, at in enumerate(spots, 1):
        t.marker("Spot_%d" % i, *at)
    t.person("MR.DEBUG", 1190, 1930)


def walls(t):
    w = t.where
    ground = w["low"] | t.shelves[0]
    shut = ~ground | t.face | t.stream | t.shelves[4] | t.crags
    for m in t.shelves[:4]:
        shut |= m & ~(shift(m, 0, -8))
    shut |= w["low"] & ~t.shelves[0] & ~(shift(w["low"], 6, 0) & shift(w["low"], -6, 0) & shift(w["low"], 0, -8))
    shut[:, :176] = shut[:, W - 176:] = True
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)


# -- the top -------------------------------------------------------------------------------------------
def cold(sheet, n, wide, deep=4):
    return capped(drawn(sheet, n, wide), deep, n)


def dull(im):
    """Dead wood that has been out in the weather."""
    return recolour(im, lambda c: c if c[2] > 190 else (c[0] * 0.66 + 22, c[1] * 0.74 + 24, c[2] * 0.8 + 26))


def old_wood(t):
    """What the miners left of the wood on the upper streets, and what grows there now."""
    for x, y, n, wide in ((520, 640, 5, 34), (560, 660, 6, 24), (1330, 620, 5, 34), (1840, 600, 6, 26), (1130, 560, 6, 24), (330, 800, 7, 52), (1500, 850, 5, 34), (1010, 830, 6, 24), (640, 800, 6, 24),
                          (1420, 1120, 6, 24), (1960, 880, 5, 34), (90, 690, 5, 34), (2130, 700, 7, 50)):
        im = recolour(drawn("243_pines_dead", n, wide), lambda c: (c[0] * 0.86 + 6, c[1] * 0.9 + 14, c[2] * 0.9 + 18))
        for off in (0, 24, -24, 48, -48, 72, -72):
            if t.green(x + off - wide / 2, y - 14, x + off + wide / 2, y + 2) and t.free(x + off - wide / 2 - 3, y - im.height, x + off + wide / 2 + 3, y + 5):
                t.thing(im, x + off, y, depth=12)
                break
    for _ in range(700):
        x, y, n = t.rng.randint(30, t.w - 30), t.rng.randint(420, 1500), t.rng.choice((11, 12, 12, 10))
        if t.rng.random() < y / 2200:
            continue
        im = drawn("243_pines_dead", n, {10: 30, 11: 22, 12: 15}[n])
        if t.green(x - 14, y - 10, x + 14, y + 2) and t.free(x - 26, y - 22, x + 26, y + 12):
            t.ground.alpha_composite(recolour(im, lambda c: (c[0] * 0.92, c[1] * 1.02, c[2] * 0.78)), (x - im.width // 2, y - im.height))
            t.take(x - 60, y - 50, x + 60, y + 40)


def arena_glow():
    """The round windows, the two lamps at the door, and the ring lit from inside."""
    im = drawn("250b", 2, 330, colours=44)
    px = np.asarray(im).astype(int)
    r, g, b, a = (px[:, :, i] for i in range(4))
    out = np.zeros(px.shape, dtype=np.uint8)
    low, aside = np.indices(r.shape)[0] > im.height * 0.72, np.abs(np.indices(r.shape)[1] - im.width // 2)
    out[(a > 200) & low & (aside > 60) & (b > r + 8) & (b > 120)] = (255, 224, 140, 255)
    out[(a > 200) & low & (aside < 52) & (r > 200) & (r > b + 60) & (g > 150)] = (255, 236, 168, 255)
    return Image.fromarray(out)


BRAZIERS = ((1014, 630), (1288, 630))


def ridge():
    cw, ch_, lx = 1600, 1280, 833
    t = Mountain("Goldridge_Ridge", cw // 16, ch_ // 16, seed=57)
    t.start()
    t.spawn = (lx, 760)
    t.open = []
    plain = contour(800, 800, 900, 230, 10, 0.5)

    def edge(x):        # the lookout is where the edge comes forward
        return plain(x) + 62 / (1 + (abs(x - lx) / 130) ** 6)
    downs = [contour(800, 800, *e) for e in ((1690, 260, 12, 0.2), (1500, 250, 12, 2.2), (1310, 240, 12, 1.2), (1100, 226, 12, 2.6))]
    backs = [contour(860, 900, 398, 90, 14, 0.8, 24), contour(840, 860, 230, 70, 14, 2.4, 40), contour(860, 700, 60, 40, 12, 1.0, 60)]
    top = shelf(t, edge)
    lower, higher = [shelf(t, e) for e in downs], [shelf(t, e) for e in backs]
    tops = lower + [top] + higher
    ys, xs = np.indices((ch_, cw))
    crags = np.zeros_like(top)
    for i, (x, y, a, b) in enumerate(((0, 520, 190, 110), (cw, 540, 170, 120), (0, 700, 120, 70), (cw, 690, 96, 60))):
        crags |= rocks.rough_shape(t, [(x + a * math.cos(k), y + b * math.sin(k)) for k in np.linspace(0, 6.28, 20)], 0.34, 9, 31 + i)
    all_of_it = np.ones_like(top)
    earth(t, all_of_it, 5)
    streets = t.drawing(("box", 270, 610, 1330, 690), ("box", 760, 640, 906, 860), ("round", 690, 760, 976, 1040), ("box", 1010, 580, 1330, 690), ("round", 1050, 750, 1250, 856), ("box", 1126, 680, 1174, 780)) & shift(top, 0, -14)
    here = top & ~higher[0] & ~streets
    lying = snow(t, [(here, 0.52), (higher[0] & ~higher[1], 0.66), (higher[1] & ~higher[2], 0.74), (higher[2], 0.82), (lower[3] & ~top, 0.44), (lower[2] & ~lower[3], 0.34), (lower[1] & ~lower[2], 0.24), (lower[0] & ~lower[1], 0.16)], 60)
    pave(t, streets)
    faces = np.zeros_like(top)
    for i, m in enumerate(tops):
        faces |= rocks.raise_rock(t, m, SHEER if m is not top or i < 4 else rocks.STEP * 3, paint_top=False) & ~m
    snowy_lips(t, tops, 9)
    earth(t, crags, 78)
    snow(t, [(crags, 0.7)], 90)
    faces |= rocks.raise_rock(t, crags, TALL, paint_top=False)
    snowy_lips(t, [crags], 12)
    haze(t, [(lower[2] & ~lower[3], 0.10), (lower[1] & ~lower[2], 0.20), (lower[0] & ~lower[1], 0.30)])
    t.phone = {"steps": tops, "crags": crags, "snow": lying, "path": streets}
    lawn = ~streets & ~faces & ~crags
    t.face = faces
    t.grass = top & ~higher[0] & lawn
    rail(t, edge, 634, 1040, [], cold=True)
    # the arena, and the way down
    t.front(drawn("250b", 2, 330, colours=44), 1150, 606, target="Goldridge_Arena", path=0, size=(44, 14), glow=arena_glow())
    t.put_up()
    cold_house(t, 2, 520, 596)
    cold_house(t, 1, 724, 596)
    base = 624
    pylon = cold("58_cable_car", 2, 66)
    cable(t, [(284, base - 74), (190, 858), (110, ch_ + 10)])
    t.build(pylon, 190, 850 + pylon.height - 8, depth=16)
    cable_station(t, 3, 340, base)
    snow_on_top(t, 340, base, drawn("58_cable_car", 3, 136), 8)
    t.take(130, 660, 260, 980)
    t.take(80, 960, 200, ch_)
    for u, name in ((lx - 74, "Telescope"), (lx + 74, "Telescope_2")):
        v = round(edge(u)) - 26
        t.build(cold("15_lookout", 3, 22, 3), u, v, depth=8)
        t.read(name, "It costs $1 to look through the telescope. It's pointing at the other telescope.", u, v - 8, 34)
    t.read("Rail", "You look over the rail. It's mountain all the way down. The rail feels quite old.", lx, round(edge(lx)) - 30, 60)
    for u, v in ((430, 606), (632, 606), (856, 606), (964, 606), (1350, 624), (520, 704), (740, 720), (926, 720), (1080, 720), (1230, 720), (704, 850), (962, 850)):
        stone_lantern(t, u, v)
    t.thing(cold("15_lookout", 4, 40, 3), 910, 604, depth=10)
    firewood(t, 596, 594, cold=True)
    t.thing(cold("249b", 3, 40, 2), 808, 598, depth=10)
    t.take(446, 712, 500, 790)
    for u, v in BRAZIERS:
        t.build(drawn("249_cold_things", 1, 24), u, v, depth=27)
        t.take(u - 14, v - 26, u + 14, v + 3)
        t.light(u, v - 22, 2.2, 0.7)
    for u, v, n, wide in ((458, 602, 14, 30), (958, 708, 14, 34), (708, 706, 10, 26)):
        t.thing(drawn("247b" if n == 14 else "247_snow_bits", n, wide), u, v, depth=8)
    for u, v, n, wide in ((1000, 800, 12, 50), (500, 806, 11, 56)):
        t.flat(drawn("247b", n, wide), u, v)
        t.take(u - wide // 2, v - 14, u + wide // 2, v + 14)
    t.take(264, 604, 1336, 712)
    fire = drawn("74_camp_things", 9, 42)
    t.thing(fire, 600, 760, depth=14)
    t.light(600, 750, 2.6, 0.8)
    t.read("Campfire", "Somebody's left the soup on. There's a note. \"HELP YOURSELF. IT'S MOSTLY SNOW.\"", 600, 760, 50)
    bark = lambda c: (c[1] + 70, c[1] + 76, c[1] + 92) if c[1] > c[0] + 6 else c
    t.thing(recolour(drawn("59_mountain_plants", 16, 58), bark), 556, 778)
    t.build(capped(recolour(drawn("59_mountain_plants", 13, 62), bark), 5), 420, 780, depth=26)
    t.take(385, 730, 455, 786)
    t.read("Stones", "It's an old standing stone, or it was, before it sat down. Somebody's carved a little square into it, with a picture in the top half. It looks a lot like a card.", 420, 780, 70)
    boulders(t, (1330, 780, 5, 56), (1400, 570, 6, 88), (470, 545, 4, 34), (270, 740, 4, 34), (1290, 850, 4, 32), (640, 545, 5, 50), (890, 480, 4, 34), (1010, 330, 5, 56), (620, 330, 6, 84), (1230, 340, 4, 32), (520, 830, 4, 30), cold=True)
    for u, v, n in ((660, 806, 2), (1306, 760, 4), (930, 560, 3)):
        t.thing(dull(cold("243_pines_dead", n, 40, 3)), u, v, depth=10)
    for ground, box, chance in ((top & ~higher[0], (30, 440, cw - 30, 880), 0.36), (higher[0] & ~higher[1], (30, 200, cw - 30, 420), 0.30), (higher[1] & ~higher[2], (30, 60, cw - 30, 250), 0.18),
                                (lower[3] & ~top, (20, 760, cw - 20, 1130), 0.5), (lower[2] & ~lower[3], (20, 900, cw - 20, 1290), 0.62), (lower[1] & ~lower[2], (20, 1000, cw - 20, 1290), 0.72)):
        t.grass = ground & lawn
        pines(t, *box, chance, kinds=FROSTED, across=60, down=50)
    t.block(picture_of(~top | faces | higher[0] | crags | ~shift(top, 0, -10)), 8)
    for side in (-10, cw - 6):
        t.solid(side, 0, 16, ch_)
    for name, at in {"Cable_Arrival": (340, 664), "Cable_Operator": (400, 652), "Lookout_Player": (816, 910), "Lookout_Olly": (784, 908), "Lookout_Ellie": (848, 910), "Lookout_Alexander": (880, 908),
                     "Giovanni": (1106, 800), "Silver": (1194, 800), "Card_Table": (1150, 790)}.items():
        t.marker(name, *at)
    t.build(drawn("66_battle_tables", 1, 48), 1150, 816, depth=20)
    for i, at in enumerate(((430, 660), (500, 640), (600, 660), (690, 640), (880, 640), (640, 730), (1030, 740), (1050, 660), (1240, 660), (1290, 684), (1322, 642), (470, 740), (556, 730), (752, 850), (914, 850), (1280, 720), (400, 700), (780, 780)), 1):
        t.marker("Spot_%d" % i, *at)
    for name, u, v in (("E-Card Registrar Xenia", 1070, 622), ("Points Clerk Isambard", 1232, 622), ("Arena Steward Marcelline", 1120, 640)):
        t.person(name, u, v)
    return t


def haze(t, parts):
    """The further down, the paler: cold air between here and there."""
    px = np.array(t.ground).astype(float)
    for m, by in parts:
        px[m, :3] = px[m, :3] * (1 - by) + np.array((176, 190, 214)) * by
    t.ground = Image.fromarray(px.astype(np.uint8))


def snow_on_top(t, cx, base, im, deep):
    """Snow on the roof of something that already stands there."""
    white = np.array(capped(im, deep, 5))
    white[(white == np.array(im)).all(axis=2)] = 0
    t.over.alpha_composite(Image.fromarray(white), (round(cx - im.width / 2), base - im.height))


# -- the mine ------------------------------------------------------------------------------------------
def lantern(t, x, y):
    im = drawn("16_inn_and_mine", 8, 24)
    t.build(im, x, y, depth=6, solid=False, glow=None)
    t.light(x, y + 6, 2.4, 0.75)


def portal(t, cx, base, wide=104):
    im = drawn("57_mine_inside", 9, wide)
    t.build(im, cx, base, depth=10, solid=False)
    for side in (-1, 1):
        t.solid(cx + side * (wide // 2 - 9) - 9, base - 10, 18, 10)


TRACK = [(220, 830), (220, 720), (222, 640), (300, 604), (420, 612), (600, 664), (760, 660), (880, 640), (930, 560), (930, 420), (930, 342)]


def mine():
    t = City("Goldridge_Mine", 75, 50, seed=125)
    t.start()
    t.spawn = (220, 700)
    t.open = []
    grain = noise(t, 46, 9) + noise(t, 18, 4) * 0.5
    halls = t.drawing(("round", 80, 400, 540, 760), ("round", 340, 60, 730, 370), ("round", 720, 90, 1140, 740), ("box", 172, 700, 268, 800),
                      ("line", [(440, 300), (430, 420), (420, 520)], 104), ("line", [(660, 230), (740, 250), (840, 260)], 130), ("line", [(460, 650), (640, 660), (820, 640)], 130))
    soft = np.asarray(picture_of(halls).filter(ImageFilter.GaussianBlur(12)), dtype=np.float32) / 255
    cave = soft + grain * 0.10 > 0.5
    cave |= t.drawing(("box", 176, 720, 264, 800))
    earth(t, np.ones_like(cave), 15)
    px = np.array(t.ground).astype(float)
    px[:, :, :3] *= (0.56, 0.54, 0.60)
    t.ground = Image.fromarray(px.astype(np.uint8))
    face = rocks.raise_rock(t, ~cave, TALL, paint_top=False)
    px = np.array(t.ground).astype(float)
    px[~cave] = (34, 29, 43, 255)
    px[face, :3] *= 0.88
    px[rocks.edge_of(cave)] = (24, 20, 32, 255)
    rim = ~cave & (shift(cave, 0, 5) | shift(cave, 5, 0) | shift(cave, -5, 0) | shift(cave, 0, -5))
    px[rim] = (72, 58, 66, 255)
    t.ground = Image.fromarray(px.astype(np.uint8))
    floor = cave & ~face
    t.phone = {"cave": cave}
    rails(t, TRACK, 0.86)
    stop = drawn("57_mine_inside", 10, 46).crop((0, 0, 46, 8))
    x, y = TRACK[-1]
    t.build(beside(stop), x, y + 3, depth=8)
    put = lambda sheet, n, x, base, wide, depth=None: t.build(drawn(sheet, n, wide), x, base, depth=depth or max(8, round(drawn(sheet, n, wide).height * 0.5)))
    # by the way in: where the day's work is planned, and what is taken along
    put("252b", 8, 146, 566, 54)
    put("252b", 11, 330, 474, 62, 16)
    put("252b", 2, 262, 482, 50, 16)
    put("252b", 1, 112, 634, 44, 16)
    put("252b", 10, 118, 690, 44)
    put("57_mine_inside", 18, 352, 548, 62)
    put("57_mine_inside", 17, 470, 556, 34, 12)
    portal(t, 220, 742)
    portal(t, 428, 470)
    portal(t, 640, 636, 112)
    # the crystal wall
    for n, x, base, wide in ((4, 470, 164, 56), (6, 398, 212, 44), (4, 546, 152, 78), (5, 622, 160, 56), (6, 690, 206, 46), (3, 704, 330, 40)):
        put("253b", n, x, base, wide, 18)
    t.light(550, 124, 2.8, 0.6)
    put("253b", 2, 372, 268, 38, 18)
    put("253b", 10, 410, 330, 26, 10)
    t.light(410, 318, 1.2, 0.4)
    # the far end, where the gold was, and what was lying behind it
    for x, base, wide, n in ((800, 214, 66, 13), (868, 172, 42, 14), (1086, 236, 40, 14), (1100, 420, 28, 15), (1106, 560, 30, 15)):
        put("57_mine_inside", n, x, base, wide, 18)
    put("253b", 8, 1000, 178, 84, 18)
    for x, base, n in ((990, 300, 16), (1040, 330, 17), (1070, 470, 17), (770, 560, 17)):
        put("57_mine_inside", n, x, base, 36, 14)
    put("253b", 5, 1066, 644, 50, 18)
    t.light(1066, 620, 1.7, 0.5)
    put("252b", 7, 776, 420, 52, 18)
    put("252b", 3, 770, 500, 48, 20)
    put("253b", 4, 1088, 378, 36, 14)
    put("252b", 5, 1034, 566, 52)
    put("253b", 9, 1100, 290, 28, 10)
    put("253b", 1, 944, 726, 50, 20)
    put("253b", 6, 1006, 706, 42, 16)
    put("253b", 2, 520, 736, 36, 16)
    put("57_mine_inside", 11, 940, 190, 24, 6)
    # the carts, on their rails
    for x, y, n, wide in ((548, 668, 10, 42), (600, 680, 10, 42), (930, 384, 9, 32)):
        t.build(drawn("254_rails_long", n, wide), x, y, depth=14)
    for x, y in ((250, 450), (370, 462), (470, 116), (662, 146), (842, 166), (912, 150), (560, 620), (720, 616)):
        lantern(t, x, y)
    for x, y in ((1060, 220), (910, 460), (220, 690), (430, 390), (1060, 500)):
        t.light(x, y, 2.6, 0.45)
    t.read("Crystals", "You can see about forty of yourself in the crystal. Thirty-nine of them are doing the same thing as you.", 540, 146, 70)
    t.read("Crystals_2", "The crystal's as clear as glass. Your reflection looks a little bit late.", 614, 152, 50)
    t.read("Cart", "This one's gravel. Somebody's put a bit of glitter on the top.", 600, 680, 40)
    t.read("Gravel", "Something's shining in the gravel. It's a bottle top. The one next to it is a bottle top as well.", 1040, 332, 40)
    t.read("Map_Table", "It's a map of the mine. Somebody's written \"GOLD?\" on it in forty-one places, and crossed out forty-one of them.", 150, 566, 50)
    t.block(picture_of(~floor), 8)
    t.solid(0, t.h - 12, t.w, 14)
    t.door("Goldridge_Harbour", 220, 780, "above", (84, 18))
    for name, at in {"Old_Miner": (330, 580), "Pan_Player": (1000, 360), "Pan_Olly": (1036, 368), "Pan_Ellie": (1012, 322), "Crystal_Wall": (560, 214)}.items():
        t.marker(name, *at)
    for i, at in enumerate(((180, 610), (330, 716), (230, 520), (420, 270), (600, 250), (700, 260), (850, 400), (850, 600), (760, 700)), 1):
        t.marker("Spot_%d" % i, *at)
    return t


MAPS = {"Goldridge_Mine": mine, "Goldridge_Harbour": harbour, "Goldridge_Ridge": ridge}
