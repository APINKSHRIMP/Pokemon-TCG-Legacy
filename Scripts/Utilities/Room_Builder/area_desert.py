"""The EX League's desert: calm golden sand between red cliffs, the sea and high dunes. Straight sandstone roads join a handful of
places: the broken tower on its terrace in the middle, three tombs in the cliff behind it, the digging club's camp and its dig, the
oasis, the weather machines, the bazaar and the beach. Its three roads go to the plaza (east), to space (north, where the sand turns
to moon dust) and to the airfield (south, where it turns to grass). And the tombs from the inside.

    python area_desert.py        the loose pictures that the map's script and its movement use, into Image_Assets/Map_Objects
"""
import math
from pathlib import Path

import numpy as np
from PIL import ImageDraw, ImageFilter

import rocks
from city_kit import City, drawn, picture_of, shift
from drawn import WHERE, reduce
from halls import MATS, Hall
from map_ex_hub import INK
from map_goldridge import night_glow
from map_silver_lake import noise
from map_southern_island import SAND
from room_kit import T, Image, carpet, flip
from town_kit import art, ramp, recolour

ROOT = Path(__file__).resolve().parents[3]
COLS, ROWS = 88, 81
W, H = COLS * T, ROWS * T
CX = 704
TOWER = (CX, 548)
TOMB_BASE = 204
TOMBS = {"EX_Tomb_Steel": (504, TOMB_BASE), "EX_Tomb_Rock": (CX, TOMB_BASE), "EX_Tomb_Ice": (904, TOMB_BASE)}
PLAZA_ROAD = 544                    # how far down the road to the plaza leaves the map
SPACE_ROAD = AIR_ROAD = 1184        # the street in the east, from the top of the map to the bottom
TERRACE = (592, 432, 816, 608)
STEPS = 56
WALL = 18                           # how high the terrace is
# The roads and squares, in tiles: from column, from row, to column, to row.
SQUARE = (32, 24, 56, 42)
CAMP_SQUARE = (18, 27, 28, 36)
PAVED = (SQUARE, CAMP_SQUARE, (28, 13, 76, 16), (42, 16, 46, 24), (56, 32, COLS, 36), (28, 32, 32, 36), (42, 42, 46, 63), (14, 63, 76, 67), (72, 0, 76, ROWS))
# The cliffs, step by step from the front to the back; and how much taller than one tile each step's face is.
CLIFFS = (
    ((6, 0, 71, 6), (6, 0, 24, 9), (26, 0, 63, 8), (6, 0, 14, 12), (77, 0, COLS, 11), (81, 0, COLS, 25), (84, 0, COLS, 28), (84, 40, COLS, 65), (82, 43, COLS, 58)),
    ((6, 0, 20, 5), (28, 0, 60, 4), (22, 0, 66, 2), (6, 0, 11, 8), (79, 0, COLS, 7), (84, 0, COLS, 20), (85, 46, COLS, 55)),
    ((6, 0, 16, 1), (34, 0, 52, 1), (81, 0, COLS, 3), (86, 0, COLS, 14)))
FACES = (32, 16, 8)
OASIS = (960, 830, 118, 62)
URN = (368, 474)
SUN, FAN, RAIN = (944, 380), (1024, 380), (1104, 380)
PITS = tuple((x, y) for y in (700, 786, 872) for x in (240, 360, 480))
PIT = (72, 48)
FINDS, HELMETS = (616, 750), (616, 846)
STALLS = ((448, 1, "red"), (560, 7, "blue"), (848, 6, "red"), (960, 4, "blue"))
STREET_FEET = 1002                  # where everything along the north side of the bazaar street stands
SHADES, PARASOLS = (170, 470), ((150, 610), (150, 710), (150, 810))
CASTLE, BOAT = (148, 905), (150, 992)
FAN_SIZE = (66, 76)
SAND_TONES = ramp((0, (150, 110, 60)), (200, (226, 190, 120)), (232, (238, 206, 138)), (246, (247, 220, 156)), (255, (252, 230, 172)))
HIGH_TONES = ramp((0, (150, 96, 60)), (200, (226, 168, 110)), (232, (236, 186, 126)), (246, (244, 200, 142)), (255, (250, 212, 158)))
STONE_TONES = ramp((0, (120, 84, 52)), (150, (176, 134, 82)), (185, (212, 184, 136)), (205, (230, 208, 166)), (225, (244, 228, 192)), (255, (255, 246, 220)))
PALE_TONES = ramp((0, (120, 96, 72)), (150, (170, 142, 108)), (185, (218, 200, 168)), (205, (234, 220, 190)), (225, (246, 236, 210)), (255, (255, 250, 232)))
LIT, LEE, CREST, UNDER = (250, 226, 164, 255), (228, 188, 120, 255), (255, 240, 192, 255), (196, 148, 88, 255)
PLAN = "146_plan_desert"
CLOSE = 4
_cut = {}


# -- pieces ----------------------------------------------------------------------------------------------
def from_plan(x0, y0, x1, y1, wide, colours=36, cold=False):
    """A thing out of the drawn plan: whatever its dark outline holds together. The outline has gaps where two stones
    meet, so it is thickened for finding the outside and that is worn off again. `cold`: a thing with nothing warm in it."""
    key = (x0, y0, x1, y1, wide)
    if key not in _cut:
        px = np.array(Image.open("%s/%s.png" % (WHERE, PLAN)).convert("RGBA").crop((x0, y0, x1, y1)))
        rgb = px[:, :, :3].astype(int)
        dark = np.pad(rgb[:, :, 0] < rgb[:, :, 2] + 30 if cold else rgb.sum(axis=2) < 330, 8)
        thick = dark.copy()
        for dx in range(-CLOSE, CLOSE + 1):
            for dy in range(-CLOSE, CLOSE + 1):
                thick |= shift(dark, dx, dy)
        out = np.zeros_like(thick)
        out[0], out[-1], out[:, 0], out[:, -1] = True, True, True, True
        while True:
            more = (out | shift(out, 1, 0) | shift(out, -1, 0) | shift(out, 0, 1) | shift(out, 0, -1)) & ~thick
            more |= out
            if (more == out).all():
                break
            out = more
        grown = out.copy()
        for dx in range(-CLOSE, CLOSE + 1):
            for dy in range(-CLOSE, CLOSE + 1):
                grown |= shift(out, dx, dy)
        px[(grown & ~dark)[8:-8, 8:-8]] = 0
        im = Image.fromarray(px)
        im = biggest(im)
        _cut[key] = reduce(im, (wide, round(im.height * wide / im.width)), colours)
    return _cut[key].copy()


def biggest(im):
    """Only the largest of the separate things in a picture."""
    from drawn import _parts
    px = np.array(im)
    labels, boxes = _parts(px[:, :, 3] > 0)
    k = max(boxes, key=lambda b: (labels[b[1]] == b[0]).sum())[0]
    px[labels != k] = 0
    im = Image.fromarray(px)
    return im.crop(im.getbbox())


def biggest(im):
    """Only the largest of the separate things in a picture."""
    from drawn import _parts
    px = np.array(im)
    labels, boxes = _parts(px[:, :, 3] > 0)
    k = max(boxes, key=lambda b: (labels[b[1]] == b[0]).sum())[0]
    px[labels != k] = 0
    im = Image.fromarray(px)
    return im.crop(im.getbbox())


def tower():
    return from_plan(655, 300, 880, 640, 104)


def tomb(name):
    box = {"EX_Tomb_Rock": (640, 24, 890, 246), "EX_Tomb_Steel": (200, 790, 420, 980), "EX_Tomb_Ice": (1106, 780, 1350, 984)}[name]
    return from_plan(*box, 96, cold=name == "EX_Tomb_Ice")


def halved(im):
    return im.resize((im.width // 2, im.height // 2), Image.NEAREST)


def cells(*boxes):
    out = np.zeros((ROWS, COLS), dtype=bool)
    for x0, y0, x1, y1 in boxes:
        out[y0:y1, x0:x1] = True
    return out


def tiled(block, inner, grid, middle=True, taller=0):
    """A shape laid with its own edges: `block` is three by three tiles, `inner` two by two with the inside corners.
    taller: how much is let into the lowest row of a cliff, so that its face is higher. Gives back the picture."""
    out = Image.new("RGBA", (W, H + taller))
    big = np.pad(grid, 1, mode="edge")
    for r, c in zip(*np.nonzero(grid)):
        n, s, w, e = big[r, c + 1], big[r + 2, c + 1], big[r + 1, c], big[r + 1, c + 2]
        i, j = (0 if not w else 2 if not e else 1), (0 if not n else 2 if not s else 1)
        im = block.crop((i * T, j * T, i * T + T, j * T + T))
        if i == j == 1:
            if not middle:
                im = Image.new("RGBA", (T, T))
            for di, dj in ((0, 0), (1, 0), (0, 1), (1, 1)):
                if not big[r + 2 - 2 * dj, c + 2 - 2 * di]:
                    corner = inner.crop((di * T, dj * T, di * T + T, dj * T + T))
                    quarter = (T // 2 * (1 - di), T // 2 * (1 - dj))
                    box = (*quarter, quarter[0] + T // 2, quarter[1] + T // 2)
                    im.paste(corner.crop(box), box[:2])
        if j == 2 and taller:
            px = np.array(im)
            im = Image.fromarray(px[list(range(13)) + [5 + k % 8 for k in range(taller)] + [13, 14, 15]])
        out.paste(im, (c * T, r * T))
    return out.crop((0, 0, W, H))


# -- the ground --------------------------------------------------------------------------------------------
SHORE = ((0, 5), (17, 6), (25, 7), (33, 6), (47, 7), (58, 6), (64, 7), (69, 8), (74, 10), (78, 12))


def coast(off=0.0, slip=0):
    """The land from the shore on, with the corners of its steps cut and rounded; `off` tiles further out."""
    points, last = [], None
    for row, col in SHORE:
        x, y = (col - off) * T, (row + slip) * T
        if last is not None:
            points += [(last, y - T), (x, y)]
        else:
            points.append((x, -T))
        last = x
    im = Image.new("L", (W, H))
    ImageDraw.Draw(im).polygon(points + [(last, H + T), (W + T, H + T), (W + T, -T)], fill=255)
    return np.asarray(im.filter(ImageFilter.GaussianBlur(3))) > 127


def lay(t, colour, mask):
    px = np.array(t.ground)
    px[mask] = colour
    t.ground = Image.fromarray(px)


def ground(t):
    """The sea in four flat steps, the wet line of the shore, and the sand."""
    land = coast()
    t.fill("ocean", 0, 0, W, H)
    for name, off, slip in (("reef", 3.6, 3), ("shallows", 2.2, 1), ("lagoon", 1.0, 0)):
        t.fill(name, 0, 0, W, H, picture_of(coast(off, slip)))
    t.ground.paste(t.pattern(recolour(SAND.convert("RGBA"), SAND_TONES), W, H), (0, 0), picture_of(land))
    lay(t, (232, 248, 250, 255), ~land & shift(land, -2, 0))
    lay(t, (214, 176, 112, 255), land & ~shift(land, 5, 0))
    lay(t, (184, 142, 88, 255), land & ~shift(land, 2, 0))
    return land


def dune_line(t, x0, x1, y, tall, thick):
    """The crest of a low dune across open sand: light along the top, its steep side in the shade underneath."""
    xs = np.arange(W)
    u = np.clip((xs - x0) / (x1 - x0), 0, 1)
    crest = y - tall * np.sin(u * math.pi) ** 1.3 + 5 * np.sin(u * 6.28)
    deep = thick * np.sin(u * math.pi) ** 0.8 * (1 - 0.35 * u)
    ys = np.arange(H)[:, None]
    along = (xs > x0) & (xs < x1) & (deep >= 2)
    lay(t, LEE, (ys >= crest) & (ys < crest + deep) & along)
    lay(t, (238, 204, 136, 255), (ys >= crest + deep) & (ys < crest + deep * 1.35) & along)
    lay(t, CREST, (ys >= crest - 2) & (ys < crest) & along)


def dune(t, left, peak, right, foot):
    """One high dune: its windward side in the light, its lee side in the shade, a sharp ridge between them."""
    (x0, y0), (px, py), (x1, y1) = left, peak, right
    xs, ys = np.arange(W), np.arange(H)[:, None]
    up, down = np.clip((xs - x0) / (px - x0), 0, 1), np.clip((xs - px) / (x1 - px), 0, 1)
    top = np.where(xs <= px, y0 + (py - y0) * np.sin(up * math.pi / 2) ** 1.5, py + (y1 - py) * (1 - np.cos(down * math.pi / 2)) ** 0.9)
    body = (ys >= top) & (xs >= x0) & (xs <= x1)
    fall = np.clip((np.arange(H) - py) / (foot - py), 0, 1)
    ridge = (px + (x1 - px) * 0.16 * np.sin(fall * 6.28) + (x1 - px) * 0.34 * fall)[:, None]
    light = np.array(t.pattern(recolour(SAND.convert("RGBA"), lambda c: tuple(v + 4 for v in SAND_TONES(c))), W, H))
    ground = np.array(t.ground)
    ground[body] = light[body]
    ground[body & (xs > ridge)] = LEE
    ground[body & (xs > ridge) & (xs < ridge + 7)] = (214, 170, 104, 255)
    ground[body & (xs <= ridge) & (xs > ridge - 3)] = CREST
    ground[(ys >= top) & (ys < top + 3) & (xs >= x0) & (xs <= x1)] = CREST
    ground[(ys >= top - 1) & (ys < top) & (xs >= x0) & (xs <= x1)] = UNDER
    t.ground = Image.fromarray(ground)
    return body


# Each high dune of the south edge, from the back to the front: where it starts, its top, where it ends, how far down its ridge runs.
DUNES = (((150, 1262), (300, 1168), (470, 1258), 1330), ((560, 1270), (760, 1176), (930, 1262), 1330), ((880, 1266), (1010, 1190), (1130, 1262), 1320),
         ((380, 1290), (560, 1200), (740, 1290), 1340), ((180, 1330), (420, 1236), (600, 1330), 1350), ((690, 1330), (890, 1226), (1080, 1330), 1350))
DUNE_LINES = ((250, 400, 1130, 14, 9), (330, 500, 1152, 12, 8), (800, 960, 1118, 14, 9), (890, 1060, 1142, 12, 8), (800, 900, 330, 10, 7), (1240, 1330, 730, 10, 7), (1230, 1312, 754, 8, 6),
              (590, 650, 330, 8, 6), (1226, 1290, 1000, 8, 6))


def cliffs(t, land):
    block, inner = art("gen4").crop((48, 9328, 96, 9376)), art("gen4").crop((96, 9344, 128, 9376))
    high = t.pattern(recolour(SAND.convert("RGBA"), HIGH_TONES), W, H)
    shut = np.zeros((H, W), dtype=bool)
    t.levels = []
    for boxes, taller in zip(CLIFFS, FACES):
        grid = cells(*boxes)
        rim = tiled(block, inner, grid, False, taller)
        top = grid.repeat(T, 0).repeat(T, 1)
        body = np.asarray(rim)[:, :, 3] > 200
        inside = top & ~body & ~outside(top, body)
        whole = body | inside
        shade = (shift(whole, 0, 5) | shift(whole, 4, 4)) & ~whole
        px = np.array(t.ground)
        px[shade] = np.round(px[shade] * 0.76 + np.array((96, 44, 60, 255)) * 0.24)
        t.ground = Image.fromarray(px)
        t.ground.paste(high, (0, 0), picture_of(whole))
        t.ground.paste(rim, (0, 0), picture_of(body))
        shut |= whole
        t.levels.append(whole)
    return shut


def outside(top, body):
    """What of a shape's own tiles lies beyond its drawn edge."""
    out = ~top
    while True:
        more = out | (shift(out, 1, 0) | shift(out, -1, 0) | shift(out, 0, 1) | shift(out, 0, -1)) & ~body & top
        if (more == out).all():
            return out
        out = more


def roads(t):
    """Straight roads of sandstone with a kerb of border stones."""
    sheet = art("gen5tiles")
    block, inner = (recolour(halved(sheet.crop(box)), STONE_TONES) for box in ((0, 4992, 96, 5088), (0, 5088, 64, 5152)))
    grid = cells(*PAVED)
    pic = tiled(block, inner, grid)
    paved = grid.repeat(T, 0).repeat(T, 1)
    lay(t, (204, 164, 104, 255), shift(paved, 0, 3) & ~paved)
    t.ground.paste(pic, (0, 0), pic)
    return paved


def terrace(t):
    """The low square terrace under the tower, with steps in front and a broken column on each corner."""
    x0, y0, x1, y1 = TERRACE
    t.ground.alpha_composite(Image.new("RGBA", (x1 - x0 + 6, y1 - y0 + WALL + 4), (96, 56, 48, 80)), (x0, y0 + 4))
    sheet = art("gen5tiles")
    block = recolour(halved(sheet.crop((0, 4992, 96, 5088))), PALE_TONES)
    for y in range(y0, y1, T):
        for x in range(x0, x1, T):
            i, j = (0 if x == x0 else 2 if x + T == x1 else 1), (0 if y == y0 else 2 if y + T == y1 else 1)
            t.ground.paste(block.crop((i * T, j * T, i * T + T, j * T + T)), (x, y))
    t.ground.paste(masonry(x1 - x0, WALL, (206, 184, 146), 22, 9, 3), (x0, y1))
    d = ImageDraw.Draw(t.ground)
    d.rectangle((x0, y0, x1 - 1, y1 + WALL - 1), outline=(112, 84, 62, 255))
    left = CX - STEPS // 2
    for k in range(5):
        y = y1 - 4 + k * 6
        d.rectangle((left, y, left + STEPS - 1, y + 5), fill=(246, 236, 210, 255))
        d.rectangle((left, y + 4, left + STEPS - 1, y + 5), fill=(190, 164, 126, 255))
    for x in (left - 5, left + STEPS):
        d.rectangle((x, y1 - 6, x + 4, y1 + WALL + 8), fill=(228, 210, 176, 255), outline=(112, 84, 62, 255))
    for box in ((x0 - 2, y0 - 2, x1 - x0 + 4, 6), (x0 - 2, y0, 6, y1 - y0 + WALL), (x1 - 4, y0, 6, y1 - y0 + WALL), (x0, y1, left - x0, WALL), (left + STEPS, y1, x1 - left - STEPS, WALL)):
        t.solid(*box)
    for x, y, n in ((x0 + 20, y0 + 30, 2), (x1 - 20, y0 + 30, 1), (x0 + 20, y1 - 8, 1), (x1 - 20, y1 - 8, 2)):
        put(t, OLD, n, 26, x, y, depth=12)
    im = tower()
    dark = lit_inside(im, 0.4, 0.75, 0.6, 0.95)
    t.build(im, *TOWER, depth=36, inset=8, glow=dark)
    t.take(x0, y0 - 40, x1, y1 + WALL + 12)
    t.light(TOWER[0], TOWER[1] - 8, 1.2, 0.5)
    t.read("Tower", "Forty-one steps up, and then no more tower. Somebody's put a cushion on the last one.", TOWER[0], TOWER[1] - 2, 44)


def patches(t, seed, near, rough=0.34):
    """Rough patches where `near` is high, with hard edges and nothing smaller than a footprint."""
    grain = Image.fromarray(((near + noise(t, 26, seed) * rough > 0) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(4))
    return np.asarray(grain) > 127


def meadow(t, land):
    """The grass that comes in from the airfield."""
    ys, xs = np.indices((H, W))
    m = patches(t, 81, 1 - np.hypot((xs - 1290) / 210, (ys - H - 20) / 190)) & land
    t.fill("grass", 0, 0, W, H, picture_of(m))
    lay(t, (120, 160, 84, 255), rocks.edge_of(m, 1))
    lay(t, (206, 164, 102, 255), shift(m, 0, 2) & ~m)
    return m


def moon_dust(t):
    """Towards space the colour goes out of the sand, the cliffs and the road: first in patches, then altogether."""
    ys, xs = np.indices((H, W))
    px = np.array(t.ground).astype(float)
    light = px[:, :, :3].mean(axis=2, keepdims=True) / 205
    far = np.hypot((xs - SPACE_ROAD) / 1.15, ys)
    for seed, reach, much in ((83, 236, 0.4), (84, 206, 0.35), (85, 150, 0.4)):
        m = patches(t, seed, 1 - far / reach, 0.09)
        px[m, :3] = px[m, :3] * (1 - much) + (np.array((190, 190, 212)) * light)[m] * much
    t.ground = Image.fromarray(np.round(np.clip(px, 0, 255)).astype(np.uint8))


# -- what stands about --------------------------------------------------------------------------------------
NATURE, RUINS, CARAVAN, MINE, BEACH, OLD = "67_desert_nature", "217_ruins", "70_caravan", "252b", "49_beach", "19_desert"
# name -> (number on the nature sheet, width, depth)
PLANTS = {"cactus": (1, 26, 9), "bloom": (2, 20, 9), "ears": (3, 20, 8), "three": (4, 22, 9), "rock": (11, 28, 13), "rocks": (12, 24, 11), "stone": (14, 18, 7)}


def shadow_of(wide, tall=8):
    im = Image.new("RGBA", (wide + 2, tall))
    ImageDraw.Draw(im).ellipse((0, 0, wide, tall - 1), fill=(110, 60, 48, 76))
    return im


def nature(t, *spots):
    for name, x, y in spots:
        n, wide, deep = PLANTS[name]
        put(t, NATURE, n, wide, x, y, depth=deep)


def put(t, sheet, n, wide, x, base, depth=None, glow=None, **more):
    im = drawn(sheet, n, wide)
    t.ground.alpha_composite(shadow_of(wide), (round(x - wide / 2) + 3, base - 6))
    t.thing(im, x, base, depth=depth, glow=glow, **more)
    return im


def warm(im, y0=0.0):
    """The yellow lights of a drawn machine."""
    px = np.asarray(im).astype(int)
    lamp = (px[:, :, 3] > 200) & (px[:, :, 0] > 200) & (px[:, :, 1] > 110) & (px[:, :, 2] < 90)
    lamp[:round(im.height * y0)] = False
    out = np.zeros(px.shape, dtype=np.uint8)
    out[lamp] = (255, 220, 120, 255)
    return Image.fromarray(out)


def lit_inside(im, x0, y0, x1, y1):
    """The dark doorway of a tent with a lamp on behind it; the box in shares of the picture."""
    px = np.asarray(im).astype(int)
    out = np.zeros(px.shape, dtype=np.uint8)
    box = np.zeros(px.shape[:2], dtype=bool)
    box[round(im.height * y0):round(im.height * y1), round(im.width * x0):round(im.width * x1)] = True
    inside = box & (px[:, :, 3] > 200) & (px[:, :, :3].sum(axis=2) < 300) & (px[:, :, :3].sum(axis=2) > 110)
    out[inside] = (255, 206, 112, 255)
    return Image.fromarray(out)


def lamp(t, x, base):
    """The League's lamps: cream stone with a yellow window."""
    im = drawn("281_ex_decor", 8, 14)
    t.build(im, x, base, depth=7, inset=2, glow=warm_window(im))
    t.take(x - 9, base - 12, x + 9, base + 4)
    t.light(x, base - 14, 1.7, 0.62)


def warm_window(im):
    px = np.asarray(im).astype(int)
    glow = np.zeros(px.shape, dtype=np.uint8)
    glow[(px[:, :, 3] > 200) & (px[:, :, 0] > 210) & (px[:, :, 0] > px[:, :, 2] + 60)] = (255, 236, 160, 255)
    return Image.fromarray(glow)


def brazier(t, x, base):
    im = drawn("249b", 1, 20)
    t.thing(im, x, base, depth=9, glow=warm(im))


def tomb_row(t):
    """The three tombs side by side in the foot of the cliff, each with a fire on both sides of its door."""
    for name, (x, base) in TOMBS.items():
        im = tomb(name)
        t.ground.alpha_composite(shadow_of(100, 12), (x - 48, base - 7))
        t.build(im, x, base, depth=44, inset=3)
        t.take(x - 60, base - im.height, x + 60, base + 40)
        t.door(name, x, base - 5, "below", (26, 12))
        t.light(x, base - 6, 2.4, 0.7)
        for side in (-1, 1):
            brazier(t, x + side * 62, base + 2)


def tent(t, n, wide, x, base):
    im = drawn(CARAVAN, n, wide)
    put(t, CARAVAN, n, wide, x, base, depth=round(im.height * 0.46), glow=lit_inside(im, 0.3, 0.6, 0.7, 0.99))


def urn(big=24):
    """The digging club's tea urn: brass, two handles, one tap."""
    k = 8
    im = Image.new("RGBA", (36 * k, 48 * k))
    d = ImageDraw.Draw(im)
    gold, light, dark = (232, 176, 62, 255), (255, 226, 132, 255), (176, 112, 40, 255)

    def oval(x0, y0, x1, y1, fill, edge=INK, wide=2):
        d.ellipse((x0 * k, y0 * k, x1 * k, y1 * k), fill=fill, outline=edge, width=wide * k)

    def box(x0, y0, x1, y1, fill):
        d.rounded_rectangle((x0 * k, y0 * k, x1 * k, y1 * k), 2 * k, fill=fill, outline=INK, width=2 * k)
    for x in (1, 25):
        oval(x, 15, x + 10, 27, (0, 0, 0, 0), INK, 4)
        d.arc(((x + 1) * k, 16 * k, (x + 9) * k, 26 * k), 0, 360, fill=gold, width=2 * k)
    box(9, 40, 27, 47, dark)
    box(6, 10, 30, 42, gold)
    d.rectangle((9 * k, 13 * k, 13 * k, 39 * k), fill=light)
    d.rectangle((24 * k, 13 * k, 28 * k, 39 * k), fill=dark)
    d.rectangle((8 * k, 17 * k, 28 * k, 19 * k), fill=dark)
    oval(8, 4, 28, 15, gold)
    oval(15, 0, 21, 6, light)
    box(15, 30, 21, 36, (120, 124, 140, 255))
    small = im.resize((big, round(48 * big / 36)), Image.LANCZOS)
    px = np.array(small)
    px[:, :, 3] = np.where(px[:, :, 3] > 120, 255, 0)
    return Image.fromarray(px)


def camp(t):
    """The digging club: five tents in a row, and in front of them the urn on its stone where everybody can see it, with the kettle on
    one side and the table on the other."""
    for x, n, wide in ((224, 2, 50), (292, 2, 50), (368, 1, 76), (444, 2, 50), (512, 2, 50)):
        tent(t, n, wide, x, 352)
    for x in (258, 368, 478):
        t.light(x, 342, 1.6, 0.5)
    x, base = URN
    t.ground.alpha_composite(shadow_of(54, 10), (x - 25, base - 7))
    t.thing(drawn(RUINS, 9, 50), x, base, depth=28)
    t.over.alpha_composite(urn(), (x - 12, base - 54))
    t.read("Tea_Urn", "The tea urn. It has its own stone, its own square and its own lamps. The tombs share a torch.", x, base - 2, 54)
    for side in (-1, 1):
        lamp(t, x + side * 40, base)
    put(t, CARAVAN, 7, 36, 250, 440, depth=16)
    t.light(250, 430, 2.2, 0.7)
    put(t, CARAVAN, 10, 56, 478, 440, depth=24)


def dig(t):
    """Nine squares in three rows, each with a string round it, and at the end of the rows the table with everything that came out."""
    d = ImageDraw.Draw(t.ground)
    wide, tall = PIT
    for k, (x, y) in enumerate(PITS):
        d.rectangle((x - 3, y - 3, x + wide + 2, y + tall + 2), fill=(252, 232, 176, 255), outline=(206, 164, 100, 255))
        floor = (186, 136, 84, 255) if k % 2 else (178, 128, 78, 255)
        d.rectangle((x, y, x + wide - 1, y + tall - 1), fill=floor, outline=(120, 78, 50, 255))
        for i, c in enumerate(((112, 70, 46, 255), (134, 88, 56, 255), (152, 104, 64, 255))):
            d.rectangle((x + 1, y + 1 + i * 3, x + wide - 2, y + 3 + i * 3), fill=c)
        d.rectangle((x + 1, y + 1, x + 3, y + tall - 2), fill=(146, 98, 62, 255))
        for i in range(9):
            u, v = x + 8 + t.rng.randrange(wide - 16), y + 14 + t.rng.randrange(tall - 22)
            d.rectangle((u, v, u + 2, v), fill=(206, 160, 104, 255) if i % 2 else (154, 108, 66, 255))
        t.solid(x, y + 2, wide, tall - 6)
        t.take(x - 8, y - 8, x + wide + 8, y + tall + 8)
    for k, n, wide_, dx, dy in ((1, 9, 34, 36, 38), (3, 1, 34, 38, 40), (8, 10, 24, 36, 40)):
        x, y = PITS[k]
        sheet = RUINS if n == 1 else NATURE
        im = drawn(sheet, n, wide_)
        t.ground.alpha_composite(im, (x + dx - wide_ // 2, y + dy - im.height))
    for x, y in PITS:
        rope(t, x - 7, y - 7, x + wide + 6, y + tall + 7)
    put(t, MINE, 8, 44, *FINDS, depth=16)
    put(t, MINE, 11, 48, *HELMETS, depth=10)
    t.read("Finds", "Everything they've dug up, with labels. \"SPOON.\" \"SPOON?\" \"NOT A SPOON.\"", FINDS[0], FINDS[1] - 2, 46)
    t.read("Hole", "It's a hole. There's a smaller hole in it. That one's got a flag.", PITS[4][0] + wide / 2, PITS[4][1] + tall + 6, 60)


def rope(t, x0, y0, x1, y1):
    d = ImageDraw.Draw(t.ground)
    for y in (y0, y1):
        d.line((x0, y - 5, x1, y - 5), fill=(250, 246, 230, 255))
        d.line((x0, y - 4, x1, y - 4), fill=(150, 100, 66, 255))
    for x in (x0, x1):
        d.line((x, y0 - 5, x, y1 - 5), fill=(250, 246, 230, 255))
        d.line((x + 1, y0 - 5, x + 1, y1 - 5), fill=(150, 100, 66, 255))
    for x in (x0, (x0 + x1) // 2, x1):
        for y in (y0, y1):
            d.rectangle((x - 1, y - 8, x + 2, y + 1), fill=(176, 116, 66, 255), outline=(84, 50, 40, 255))
            d.point((x, y - 7), fill=(232, 184, 120, 255))


def machines(t):
    """The weather in a row: sun, wind and rain. The rain has made five puddles, for hopping."""
    for n, (x, base) in ((7, SUN), (8, RAIN)):
        im = drawn(OLD, n, 62)
        put(t, OLD, n, 62, x, base, depth=32, glow=warm(im, 0.5))
        t.light(x, base - 14, 1.3, 0.55)
    x, base = FAN
    t.ground.alpha_composite(shadow_of(66, 10), (x - 30, base - 7))
    t.thing(fan(), x, base, depth=20)
    t.read("Sun_Machine", "HIGH PRESSURE. It's got one button. The button's been pressed.", SUN[0], SUN[1] - 2, 50)
    t.read("Rain_Machine", "LOW PRESSURE. There's a bucket under it, and a queue of buckets.", RAIN[0], RAIN[1] - 2, 50)
    t.read("Wind_Machine", "The wind. It's got three speeds: ON, MORE, and SORRY.", x, base - 2, 56)
    d = ImageDraw.Draw(t.ground)
    for u, v in PUDDLES:
        d.ellipse((u - 13, v - 6, u + 13, v + 7), fill=(206, 164, 104, 255))
        d.ellipse((u - 11, v - 5, u + 11, v + 5), fill=(112, 196, 222, 255), outline=(70, 128, 160, 255))
        d.line((u - 5, v - 2, u + 1, v - 2), fill=(226, 248, 252, 255))
        t.take(u - 14, v - 8, u + 14, v + 8)


PUDDLES = ((1040, 436), (1066, 426), (1066, 446), (1092, 436), (1118, 436))


def duck():
    """Gerald, seen from the side that he prefers."""
    im = Image.new("RGBA", (18, 15))
    d = ImageDraw.Draw(im)
    d.ellipse((1, 6, 13, 13), fill=(250, 246, 232, 255), outline=INK)
    d.ellipse((9, 1, 16, 8), fill=(250, 246, 232, 255), outline=INK)
    d.rectangle((11, 7, 12, 8), fill=(250, 246, 232, 255))
    d.rectangle((16, 5, 17, 6), fill=(246, 160, 50, 255))
    d.point((13, 4), fill=INK)
    d.line((4, 9, 8, 10), fill=(196, 190, 172, 255))
    d.line((0, 14, 15, 14), fill=(214, 240, 246, 255))
    return im


def oasis(t, land):
    """A pool with a clean edge in a ring of grass, and palms all round it."""
    x, y, rx, ry = OASIS
    pool, green = pond(x, y, rx, ry), pond(x, y + 6, rx + 44, ry + 42)
    t.fill("jungle", 0, 0, W, H, picture_of(green))
    lay(t, (112, 146, 72, 255), rocks.edge_of(green, 1))
    lay(t, (206, 164, 102, 255), shift(green, 0, 3) & ~green)
    shore = pond(x, y + 1, rx + 9, ry + 9)
    lay(t, (252, 232, 176, 255), shore)
    lay(t, (206, 164, 102, 255), rocks.edge_of(shore, 1))
    t.fill("shallows", 0, 0, W, H, picture_of(pool))
    t.fill("reef", 0, 0, W, H, picture_of(pond(x, y + 5, rx - 26, ry - 22)))
    lay(t, (62, 140, 164, 255), pool & ~shift(pool, 0, 4))
    lay(t, (196, 240, 240, 255), pool & shift(pool, 0, 4) & ~shift(pool, 0, 6))
    lay(t, (84, 116, 112, 255), rocks.edge_of(pool, 1))
    t.take(x - rx - 12, y - ry - 12, x + rx + 12, y + ry + 12)
    for dx, dy, name in ((-140, -34, "palm_tall"), (-96, -78, "palm_mid"), (-32, -86, "palm_tall"), (34, -86, "palm_mid"), (98, -78, "palm_tall"), (142, -34, "palm_mid"),
                         (-146, 40, "palm_mid"), (148, 40, "palm_tall"), (-112, 88, "palm_low"), (114, 88, "palm_low")):
        t.tree(name, x + dx, y + dy)
        t.take(x + dx - 14, y + dy - 14, x + dx + 14, y + dy + 4)
    t.ground.alpha_composite(duck(), (x - 24, y - 2))
    t.read("Oasis", "It's real. You can tell, because there's a duck on it that wants paying.", x, y + ry + 4, 100)
    return pool, green


def pond(x, y, rx, ry):
    """A round shape made of steps, the way it's drawn on tiles."""
    im = Image.new("L", (W, H))
    d = ImageDraw.Draw(im)
    for v in range(-ry, ry, 8):
        k = (abs(v + 4) / ry) ** 2.6
        wide = round(rx * (1 - k) ** (1 / 2.6) / 8) * 8 if k < 1 else 0
        if wide:
            d.rectangle((x - wide, y + v, x + wide - 1, y + v + 7), fill=255)
    return np.asarray(im.filter(ImageFilter.GaussianBlur(3.2))) > 127


def bazaar(t):
    """Four stalls on the north side of the street, two on each side of the road from the tower."""
    for x, n, _ in STALLS:
        put(t, "98_market", n, 48, x, STREET_FEET, depth=18)
    t.read("Rock_Stall", "Rocks, a crystal, and a different rock. \"ALL FOUND BY ME, ON THIS TABLE.\"", STALLS[1][0], STREET_FEET - 2, 46)
    for x in (504, 904):
        t.ground.alpha_composite(drawn(CARAVAN, 3, 50), (x - 25, STREET_FEET - 32))
        t.take(x - 26, STREET_FEET - 34, x + 26, STREET_FEET + 2)


def beach(t):
    """Shade for rent, three parasols in a row, a sandcastle and a boat."""
    x, base = SHADES
    t.ground.alpha_composite(drawn(CARAVAN, 3, 44), (x - 22, base - 10))
    t.ground.alpha_composite(Image.new("RGBA", (48, 26), (104, 48, 60, 70)), (x - 24, base - 10))
    t.build(drawn(CARAVAN, 5, 56), x, base - 6, depth=8, inset=3)
    t.take(x - 30, base - 60, x + 30, base + 24)
    t.read("Shade", "SHADE. Ten minutes for a coin. It moves, so you'll have to keep up with it.", x, base - 8, 54)
    for i, (x, base) in enumerate(PARASOLS):
        put(t, BEACH, (1, 3, 1)[i], 34, x, base, depth=8, inset=12)
        put(t, BEACH, 5, 17, x + 28, base + 4, depth=22)
    put(t, BEACH, 9, 34, *CASTLE, depth=16)
    put(t, "36_lake_things", 5, 56, *BOAT, depth=18)
    t.read("Boat", "A rowing boat. The oars are in. There's a tide table on the seat, with a lot of crossing out.", BOAT[0], BOAT[1] - 2, 60)


def fan(turn=0.0):
    """The wind machine: a cage a good deal taller than a person, on a trestle."""
    k = 6
    im = Image.new("RGBA", (112 * k, 128 * k))
    d = ImageDraw.Draw(im)
    red, deep, steel, pale = (222, 74, 62, 255), (160, 44, 48, 255), (150, 160, 178, 255), (226, 232, 240, 255)
    for x0, x1 in ((34, 14), (78, 98)):
        d.line((x0 * k, 88 * k, x1 * k, 124 * k), fill=INK, width=9 * k)
        d.line((x0 * k, 88 * k, x1 * k, 123 * k), fill=deep, width=5 * k)
    d.rounded_rectangle((6 * k, 118 * k, 106 * k, 127 * k), 3 * k, fill=red, outline=INK, width=2 * k)
    d.ellipse((6 * k, 2 * k, 106 * k, 102 * k), fill=red, outline=INK, width=2 * k)
    d.ellipse((13 * k, 9 * k, 99 * k, 95 * k), fill=(74, 82, 106, 255), outline=INK, width=2 * k)
    for i in range(4):
        a = turn + i * math.pi / 2
        blade = [(56 + r * math.cos(a + b), 52 + r * math.sin(a + b)) for r, b in ((6, 0), (24, -0.34), (39, -0.28), (39, 0.24), (22, 0.12))]
        d.polygon([(x * k, y * k) for x, y in blade], fill=pale)
        d.line([(x * k, y * k) for x, y in blade + blade[:1]], fill=(116, 126, 148, 255), width=k)
    for r in (40, 27, 14):
        d.ellipse(((56 - r) * k, (52 - r) * k, (56 + r) * k, (52 + r) * k), outline=steel, width=k)
    for i in range(12):
        a = i * math.pi / 6
        d.line(((56 + 8 * math.cos(a)) * k, (52 + 8 * math.sin(a)) * k, (56 + 42 * math.cos(a)) * k, (52 + 42 * math.sin(a)) * k), fill=steel, width=k)
    d.ellipse((47 * k, 43 * k, 65 * k, 61 * k), fill=(250, 200, 70, 255), outline=INK, width=2 * k)
    px = np.array(im.resize(FAN_SIZE, Image.LANCZOS))
    solid = px[:, :, 3] > 120
    out = Image.fromarray(px).convert("RGB").quantize(20, dither=Image.NONE).convert("RGBA")
    out.putalpha(picture_of(solid))
    return out


def ways_out(t):
    """Two great columns where the road from the plaza comes in, an old arch over the road to space, and the doors."""
    for y in (PLAZA_ROAD - 38, PLAZA_ROAD + 62):
        put(t, OLD, 2, 34, 1304, y, depth=18)
        lamp(t, 1338, y)
    im = drawn(RUINS, 2, 122)
    x, base = SPACE_ROAD, 196
    low = round(im.height * 0.6)
    x0, y0 = x - im.width // 2, base - im.height
    t.ground.alpha_composite(im.crop((0, low, im.width, im.height)), (x0, y0 + low))
    t.over.alpha_composite(im.crop((0, 0, im.width, low)), (x0, y0))
    for side in (-1, 1):
        t.solid(x + side * 45 - 15, base - 26, 30, 24)
    t.take(x0, y0, x0 + im.width, base + 4)
    t.read("Old_Arch", "An arch, three thousand years old. There used to be a wall on each side of it. It's much happier now.", x - 45, base - 2, 34)
    t.door("EX_Hub", W - 10, PLAZA_ROAD, "left", (16, 60))
    t.door("EX_Space", SPACE_ROAD, 10, "below", (60, 16))
    t.door("EX_Airfield", AIR_ROAD, H - 10, "above", (60, 16))


LAMPS = tuple((x, 268) for x in (640, 768, 1096)) + tuple((x, y) for y in (416, 654) for x in (524, 884)) + tuple((x, 504) for x in (960, 1104)) \
    + tuple((x, y) for y in (740, 860) for x in (662, 746)) + tuple((x, 1084) for x in (320, 464, 608, 800, 944, 1088)) \
    + tuple((1226, y) for y in (300, 440, 660, 800, 940, 1100, 1220)) + ((286, 604), (450, 604), (236, 1000))


def growing(t):
    """Small families of cactus and rock along the edges, palms where the grass begins."""
    nature(t, ("cactus", 252, 1118), ("bloom", 230, 1126), ("ears", 276, 1128), ("rock", 1080, 240), ("stone", 1056, 246), ("cactus", 1282, 330), ("three", 1262, 340), ("rock", 1300, 344),
           ("cactus", 1300, 850), ("bloom", 1278, 858), ("rocks", 1306, 872), ("rock", 622, 1130), ("cactus", 646, 1122), ("stone", 600, 1136), ("cactus", 156, 330), ("rocks", 178, 338))
    for x, y in ((1262, 1168), (1300, 1150), (1342, 1160), (1384, 1146), (1280, 1206), (1322, 1200), (1364, 1204), (1400, 1194), (1258, 1246), (1300, 1244), (1344, 1246), (1386, 1240), (1276, 1284), (1320, 1286), (1366, 1284), (1402, 1282),
                 (1130, 1258), (1112, 1290)):
        t.tree(("palm_tall", "palm_mid")[(x // 7 + y) % 2], x, y)


# -- who stands where -----------------------------------------------------------------------------------------
DEBUG = (1376, 620)
SPOTS = {1: (206, 616), 2: (216, 716), 3: (120, 640), 4: (1126, 408), 5: (1074, 470), 6: (1132, 470), 7: (336, 772), 8: (196, 900), 9: (604, 240), 10: (1130, 232),
         11: (976, 470), 12: (420, 1130), 13: (790, 770), 14: (1000, 240), 15: (206, 816), 16: (1040, 478), 17: (216, 768), 18: (120, 760), 19: (290, 1144), 20: (636, 524),
         21: (420, 1032), 22: (556, 600), 23: (584, 930), 24: (650, 654), 25: (852, 560), 26: (504, 1022), 27: (872, 240), 28: (456, 772), 29: (456, 858), 30: (764, 590),
         31: (914, 928), 32: (1040, 928), 33: (1244, 232), 34: (218, 500), 35: (1184, 700), 36: (944, 440), 37: (850, 1044), 38: (1138, 880)}
MARKS = {"Dig_Leader": (336, 526), "Urn": (326, 508), "Camp": (368, 548), "Dig": (580, 766), "Tea": (424, 500), "Treasurer": (278, 478),
         "Wind": (1000, 408), "Wind_2": (1024, 500), "Weather": (CX, 716), "Shade": (212, 460), "Sun": (916, 404), "Rain": (1140, 372), "Stall": (596, 1016), "Boat": (206, 1040),
         "Duck": (882, 928), "Night": (746, 940), "Stars": (756, 654), "Rock_Front": (CX, 246), "Steel_Front": (504, 246), "Tin_Home": (306, 462), "Tin_Dig": (584, 850), "Tin_Rock": (CX + 24, 214)}


def marks(t):
    for i, at in SPOTS.items():
        t.marker("Spot_%d" % i, *at)
    for name, at in MARKS.items():
        t.marker(name, *at)


def desert():
    t = City("EX_Desert", COLS, ROWS, seed=77)
    t.start()
    land = ground(t)
    for line in DUNE_LINES:
        dune_line(t, *line)
    grass = meadow(t, land)
    high = np.logical_or.reduce([dune(t, *d) for d in DUNES]) & land
    paved = roads(t)
    rock = cliffs(t, land)
    pool, green = oasis(t, land)
    moon_dust(t)
    t.spawn = (W - 60, PLAZA_ROAD + 8)
    tomb_row(t)
    terrace(t)
    camp(t)
    dig(t)
    machines(t)
    bazaar(t)
    beach(t)
    ways_out(t)
    for x, y in LAMPS:
        lamp(t, x, y)
    growing(t)
    t.block(picture_of(rock | high | pool | ~land), 8)
    t.solid(1240, 1140, W - 1240, H - 1140)
    t.solid(1096, 1246, 48, H - 1246)
    t.solid(0, H - 2, W, 14)
    t.solid(0, -12, W, 14)
    t.solid(W - 2, 0, 14, H)
    marks(t)
    t.person("MR.DEBUG", *DEBUG)
    t.phone = {"land": land, "rim": t.levels[0], "mesas": t.levels[1], "crown": t.levels[2], "pool": pool, "green": green | grass, "road": paved, "dunes": high}
    return t


# -- the tombs ------------------------------------------------------------------------------------------------
TOMB, LARDER, KITCHEN, LUGGAGE, BOXES, ICE = "69_tombs_inside", "180_shelves_food", "42_kitchen", "199_luggage", "198_market_boxes", "90_ice"


def masonry(w, h, colour, wide, tall, seed, spread=5):
    """Big stones in one colour, each a shade of its own."""
    rng = np.random.default_rng(seed)
    im = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(im)
    for row, y in enumerate(range(0, h, tall)):
        x = -int(rng.integers(0, wide)) if row % 2 else 0
        while x < w:
            long, lift = int(rng.integers(wide - 6, wide + 9)), int(rng.integers(-spread, spread + 1))
            c = tuple(max(0, min(255, v + lift)) for v in colour)
            d.rectangle((x, y, x + long, y + tall), fill=c + (255,))
            d.line((x + 1, y + 1, x + long - 1, y + 1), fill=tuple(min(255, v + 16) for v in c) + (255,))
            d.line((x, y + tall - 1, x + long, y + tall - 1), fill=tuple(round(v * 0.8) for v in c) + (255,))
            d.line((x, y, x, y + tall), fill=tuple(round(v * 0.8) for v in c) + (255,))
            x += long
    return im


def torch(r, x, y):
    r.hang(drawn(TOMB, 3, 20), x, y)
    r.light(x, y + 12)


def read(r, name, text, cx, base, wide):
    """Something in a room to walk up to and read."""
    r.signs.append((name, text, cx, base + 14, wide, 22))


def tomb_room(name, wall, floor, orb, cloth):
    """The part that all three have: tall walls, torches, a stone box in the middle and an orb on each side."""
    r = Hall(name, 30, 22, "cream", "stone", wall_rows=4)
    mid = r.w // 2
    r.ground.paste(masonry(r.w - 10, r.wall - T, wall, 34, 16, 3), (5, T))
    r.ground.paste(masonry(r.w - 10, r.h - r.wall, floor, 32, 24, 4, 3), (5, r.wall))
    d = ImageDraw.Draw(r.ground)
    d.rectangle((5, r.wall - 7, r.w - 6, r.wall - 1), fill=tuple(round(v * 0.66) for v in wall) + (255,))
    d.rectangle((5, r.wall - 8, r.w - 6, r.wall - 8), fill=INK)
    d.rectangle((5, r.wall, r.w - 6, r.wall + 5), fill=tuple(round(v * 0.78) for v in floor) + (255,))
    r.way_out("EX_Desert", MATS["gold"])
    r.lay(carpet(44, r.h - 190, cloth + (255,)), mid, 190 + (r.h - 190) // 2 - 8)
    slab = drawn(TOMB, 8, 84)
    r.stand(slab, mid, r.wall + 30, depth=34, tall=False)
    read(r, "Slab", SLABS[name], mid, r.wall + 28, 80)
    for x in (mid - 60, mid + 60, 124, r.w - 124):
        torch(r, x, 26)
    for x in (mid - 78, mid + 78):
        r.stand(drawn(TOMB, orb, 58), x, 176, depth=34, tall=False)
        r.light(x, 140)
    r.marker("Keeper", mid, 158)
    r.marker("Player_Stands", mid, 204)
    r.light(mid, 150)
    r.light(mid, 270)
    return r, mid


SLABS = {"EX_Tomb_Rock": "Seven dots in a row. It's a very old message. Obadiah says that it's where the shelf used to be.",
         "EX_Tomb_Ice": "Seven dots, very old and very cold. There's an eighth one. That's chewing gum.",
         "EX_Tomb_Steel": "Seven dots. Ferdinand's hung a tea towel hook in the middle one."}


def rock_tomb():
    r, mid = tomb_room("EX_Tomb_Rock", (196, 142, 92), (222, 180, 130), 13, (170, 74, 48))
    for n, x in ((1, 36), (2, 84), (4, r.w - 36)):
        r.stand(drawn(LARDER, n, 42), x, r.wall + 34, depth=20)
    r.stand(drawn(MINE, 3, 54), r.w - 88, r.wall + 34, depth=20)
    r.stand(drawn(TOMB, 1, 88), 74, 252, depth=38, tall=False)
    read(r, "Stone_Box", "A great stone box with a carved lid. There's a note on it. \"CHEESE. DO NOT DISTURB.\"", 74, 250, 84)
    r.stand(drawn(TOMB, 12, 56), r.w - 52, 236, depth=22, tall=False)
    r.stand(drawn(CARAVAN, 6, 46), r.w - 104, 252, depth=18, tall=False)
    r.stand(drawn(TOMB, 9, 64), r.w - 46, 318, depth=26, tall=False)
    r.stand(drawn(MINE, 10, 48), 40, 316, depth=20, tall=False)
    r.stand(drawn(BOXES, 6, 32), 84, 320, depth=16, tall=False)
    spots(r, ((150, 236), (330, 240), (150, 300), (178, 180), (330, 306)))
    return r


def ice_tomb():
    r, mid = tomb_room("EX_Tomb_Ice", (132, 176, 212), (190, 218, 236), 14, (52, 104, 172))
    for x in (34, 84, 152, r.w - 152, r.w - 84, r.w - 34):
        r.hang(drawn(ICE, 20, 40), x, T)
    for x, n, wide in ((40, 12, 58), (r.w - 40, 13, 46)):
        r.stand(drawn(ICE, n, wide), x, r.wall + 30, depth=22, tall=False)
    r.stand(drawn(TOMB, 10, 62), 98, r.wall + 34, depth=24, tall=False)
    r.stand(drawn(TOMB, 10, 50), r.w - 92, r.wall + 32, depth=20, tall=False)
    r.stand(drawn(TOMB, 2, 88), 74, 252, depth=38, tall=False)
    for i in range(3):
        r.put(drawn(LARDER, 21, 13), 48 + i * 17, 200)
    read(r, "Stone_Box", "A great stone box, thousands of years old. It's full of milk. One of them's got \"FERDINAND'S\" on it, twice.", 74, 250, 84)
    r.stand(drawn(BOXES, 3, 46), r.w - 50, 236, depth=24, tall=False)
    r.stand(drawn(BOXES, 11, 34), r.w - 96, 240, depth=16, tall=False)
    r.stand(drawn(ICE, 12, 60), r.w - 44, 320, depth=24, tall=False)
    r.stand(drawn(ICE, 19, 50), 44, 318, depth=16, tall=False)
    spots(r, ((150, 236), (330, 240), (150, 300), (178, 180), (330, 306)))
    return r


def steel_tomb():
    r, mid = tomb_room("EX_Tomb_Steel", (118, 124, 142), (168, 174, 188), 15, (66, 74, 98))
    for n, x in ((3, 36), (3, 84), (3, r.w - 36)):
        r.stand(drawn(LARDER, n, 42), x, r.wall + 34, depth=20)
    r.stand(drawn(KITCHEN, 5, 46), r.w - 86, r.wall + 34, depth=20)
    read(r, "Fridge", "A fridge. In a tomb. It's not plugged in. It doesn't seem to mind.", r.w - 86, r.wall + 32, 44)
    r.stand(drawn(TOMB, 1, 88), 74, 252, depth=38, tall=False)
    for i, (n, x, y) in enumerate(((5, 46, 200), (6, 74, 200), (5, 60, 184))):
        r.put(drawn(LUGGAGE, n, 25), x, y)
    read(r, "Stone_Box", "Biscuit tins. They've all got sewing things in, except the one that says \"SEWING THINGS\".", 74, 250, 84)
    r.stand(drawn(TOMB, 11, 58), r.w - 52, 236, depth=20, tall=False)
    r.stand(drawn(TOMB, 11, 46), r.w - 106, 244, depth=18, tall=False)
    r.stand(drawn(TOMB, 11, 58), r.w - 44, 316, depth=20, tall=False)
    r.stand(drawn("49_beach", 5, 26), 40, 320, depth=30, tall=False)
    spots(r, ((150, 236), (330, 240), (150, 300), (178, 180), (330, 306)))
    return r


def spots(r, places):
    for i, at in enumerate(places, 1):
        r.marker("Spot_%d" % i, *at)


MAPS = {"EX_Desert": desert, "EX_Tomb_Rock": rock_tomb, "EX_Tomb_Ice": ice_tomb, "EX_Tomb_Steel": steel_tomb}


# -- loose pictures -------------------------------------------------------------------------------------------
FAN_FRAMES = 6


def open_door():
    """A tomb's doorway with the door out of the way and a lamp on somewhere inside; it goes over the door in the picture."""
    k, w, h = 6, 33, 40
    im = Image.new("RGBA", (w * k, h * k))
    d = ImageDraw.Draw(im)

    def arch(by, colour):
        x0, y0, x1, y1, cut = by * k, by * k, (w - by) * k, h * k, (7 - by * 0.6) * k
        d.polygon([(x0, y1), (x0, y0 + cut), (x0 + cut, y0), (x1 - cut, y0), (x1, y0 + cut), (x1, y1)], fill=colour + (255,))
    for by, colour in ((0, (52, 40, 44)), (2, (40, 28, 40)), (5, (66, 42, 44)), (8, (104, 64, 46)), (11, (150, 98, 54))):
        arch(by, colour)
    d.polygon([(3 * k, h * k), (11 * k, 31 * k), (22 * k, 31 * k), (30 * k, h * k)], fill=(206, 158, 98, 255))
    out = im.resize((w, h), Image.LANCZOS)
    px = np.array(out)
    px[:, :, 3] = np.where(px[:, :, 3] > 120, 255, 0)
    return Image.fromarray(px)


def loose():
    where = ROOT / "Image_Assets/Map_Objects"
    open_door().save(where / "EX_Desert_Open_Door.png")
    drawn(LUGGAGE, 6, 14).save(where / "EX_Desert_Tin.png")
    strip = Image.new("RGBA", (FAN_SIZE[0] * FAN_FRAMES, FAN_SIZE[1]))
    for i in range(FAN_FRAMES):
        strip.paste(fan(i * math.pi / 2 / FAN_FRAMES), (FAN_SIZE[0] * i, 0))
    strip.save(where / "Living/EX_Desert_Fan.png")


if __name__ == "__main__":
    import room_props
    room_props.load()
    loose()
