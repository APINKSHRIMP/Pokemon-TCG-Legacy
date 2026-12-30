"""The EX League's desert: golden sand between red cliffs and the sea, a broken tower on its rock in the middle, three tombs evenly
round it, a hot side in the west behind a gorge and a wet one in the east. Its three roads go to the plaza (east), to space (north, where
the sand turns to moon dust) and to the airfield (south, where it turns to grass). And the tombs from the inside.

    python area_desert.py        the loose pictures that the map's script and its movement use, into Image_Assets/Map_Objects
"""
import math
from pathlib import Path

import numpy as np
from PIL import ImageDraw

import map_southern_island as isl
import rocks
from city_kit import City, drawn, picture_of, shift
from drawn import WHERE, reduce, things
from halls import MATS, Hall
from map_ex_hub import INK, ellipse, lantern
from map_goldridge import night_glow
from map_silver_lake import noise
from map_southern_island import away
from room_kit import T, Image, carpet, flip

ROOT = Path(__file__).resolve().parents[3]
W, H = 1904, 1712
CX, CY = 1000, 850
TOWER = (CX, 822)
TOMBS = {"EX_Tomb_Rock": (CX, 440), "EX_Tomb_Steel": (590, 1290), "EX_Tomb_Ice": (1420, 1290)}
GATE = (1716, 1010)
PLAZA_ROAD = 1100          # how far down the road to the plaza leaves the map
SPACE_ROAD, AIR_ROAD = 1640, 1620
GORGE = [(360, 190), (346, 330), (366, 470), (330, 640), (350, 840), (330, 980), (250, 1090), (130, 1150), (-40, 1180)]
URN = (742, 618)
BRIDGE = (280, 416, 880)
OASIS = (1610, 640, 168, 92)
SPRING = (1742, 1490, 66, 32)
SUN, RAIN = (206, 560), (1690, 1290)
STEP = 40
SANDS = ((214, 152, 88), (232, 176, 104), (244, 194, 122), (251, 208, 140), (255, 224, 164))
STONE = (238, 214, 174)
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


def tower():
    return from_plan(655, 300, 880, 640, 168)


def tomb(name):
    box = {"EX_Tomb_Rock": (640, 24, 890, 246), "EX_Tomb_Steel": (200, 790, 420, 980), "EX_Tomb_Ice": (1106, 780, 1350, 984)}[name]
    return from_plan(*box, 142, cold=name == "EX_Tomb_Ice")


def red_face():
    """One step of the red cliffs: its scalloped lip, then the stones."""
    if "face" not in _cut:
        whole = things("68_canyon_set")[0]
        part = whole.crop((28, 98, whole.width - 28, whole.height - 6))
        small = reduce(part, (round(part.width * STEP / part.height), STEP), 14)
        out = Image.new("RGBA", (small.width * 2, STEP))
        out.paste(small, (0, 0))
        out.paste(flip(small), (small.width, 0))
        _cut["face"] = out
    return _cut["face"]


def cliff_top(t, seed):
    """The pale orange of the cliffs' tops, with lighter flecks."""
    grain = noise(t, 26, seed) + noise(t, 9, seed + 1) * 0.35
    out = np.zeros((t.h, t.w, 4), dtype=np.uint8)
    out[:] = (247, 190, 138, 255)
    out[grain > 0.62] = (255, 212, 160, 255)
    out[grain < -0.72] = (238, 174, 122, 255)
    return out


def cliff_grain(t):
    return noise(t, 7, 55)


def rim_of(m, by=1):
    """The edge of a shape, but not where the map cuts it off."""
    big = np.pad(m, by, mode="edge")
    return m & ~(shift(big, by, 0) & shift(big, -by, 0) & shift(big, 0, by) & shift(big, 0, -by))[by:-by, by:-by]


def raise_red(t, top, tall=STEP, paint_top=True, shade=True):
    """`top` becomes high ground `tall` above what is south of it. Gives back where its face is."""
    px, face = np.array(t.ground), np.array(red_face())
    if paint_top:
        flat = cliff_top(t, 71)
        px[top] = flat[top]
    if shade:
        dark = (shift(top, 6, tall + 6) | shift(top, 0, tall + 5) | shift(top, 6, tall // 2)) & ~top
        px[dark] = np.round(px[dark] * 0.72 + np.array((96, 44, 60, 255)) * 0.28)
    done, steps = np.zeros_like(top), max(1, round(tall / STEP))
    for k in range(1, tall + 1):
        here = shift(top, 0, k) & ~top & ~done
        ys, xs = np.nonzero(here)
        band = min(steps - 1, (k - 1) * steps // tall)
        row = (k - 1 - band * tall // steps) * STEP // max(1, tall // steps)
        px[ys, xs] = face[min(STEP - 1, row), (xs + band * 53) % face.shape[1]]
        done |= here
    whole = top | done
    if paint_top:
        big = np.pad(whole, 8, mode="edge")
        sides = (~shift(big, 7, 0) | ~shift(big, -7, 0))[8:-8, 8:-8] & top
        px[rim_of(top, 5) & ~shift(done, 0, -5)] = (255, 222, 176, 255)
        px[sides] = (196, 62, 52, 255)
        px[sides & (cliff_grain(t) > 0.1)] = (222, 92, 66, 255)
        px[sides & (cliff_grain(t) < -0.45)] = (140, 34, 46, 255)
    px[rim_of(whole, 2)] = (66, 22, 38, 255)
    t.ground = Image.fromarray(px)
    return done


def slabs(t, seed):
    """The old road: long sandstone blocks, each its own shade."""
    out = Image.new("RGBA", (t.w, t.h), STONE + (255,))
    d, rng = ImageDraw.Draw(out), np.random.default_rng(seed)
    for row, y in enumerate(range(0, t.h, 14)):
        x = -int(rng.integers(0, 30))
        while x < t.w:
            wide, lift = int(rng.integers(22, 38)), int(rng.integers(-3, 4)) * 3
            c = tuple(int(v + lift) for v in STONE)
            d.rectangle((x, y, x + wide - 1, y + 13), fill=c + (255,))
            d.line((x, y + 13, x + wide - 1, y + 13), fill=(206, 176, 134, 255))
            d.line((x + wide - 1, y, x + wide - 1, y + 13), fill=(212, 184, 142, 255))
            d.line((x, y, x + wide - 2, y), fill=(248, 230, 196, 255))
            x += wide
    return np.array(out)


# -- the ground --------------------------------------------------------------------------------------------
def sand(t, dunes):
    """Golden sand, rising to dunes with a sharp crest where `dunes` (0 to 1) says so."""
    ys, xs = np.indices((t.h, t.w)).astype(float)
    big, mid, fine = noise(t, 120, 21), noise(t, 38, 22), noise(t, 5, 23)
    wave = (ys + xs * 0.34 + big * 46 + mid * 9) / 92
    k = wave - np.floor(wave)                                        # 0 just under a crest, 1 on the next one
    height = np.where(k < 0.16, -1.5 + k * 3.0, (k - 0.16) * 2.1 - 0.62) * dunes
    wide = np.where(k > 0.965, 0.9, 0) * (dunes > 0.35)
    ripple = np.sin((ys + np.sin(xs / 31) * 4 + mid * 7) / 3.1) * 0.10 * (0.4 + dunes)
    tone = 3.0 + height * 1.5 + wide + ripple + noise(t, 60, 24) * 0.20 + fine * 0.10
    pick = np.clip(np.round(tone), 0, 4).astype(int)
    out = np.zeros((t.h, t.w, 4), dtype=np.uint8)
    out[:, :, :3] = np.array(SANDS)[pick]
    out[:, :, 3] = 255
    return out


def edge_line(t, base, bumps, seed):
    """A cliff's front edge across the map: y for every x."""
    xs = np.arange(t.w)
    rng = np.random.default_rng(seed)
    y = np.full(t.w, float(base))
    for _ in range(7):
        y += np.sin(xs / rng.uniform(46, 190) + rng.uniform(0, 6)) * rng.uniform(3, 9)
    for x, drop, wide in bumps:
        y += drop * np.exp(-((xs - x) / wide) ** 2)
    return y


def oval(t, cx, cy, rx, ry, seed, by=0.2, bend=0.0):
    """A rough oval; `bend`: how far its outline wanders."""
    rng = np.random.default_rng(seed)
    turns = [(n, rng.uniform(0, 6.28), rng.uniform(0.5, 1.0) / n) for n in (2, 3, 5)]
    points = []
    for k in np.linspace(0, 6.28, 48):
        far = 1 + bend * sum(much * math.sin(n * k + start) for n, start, much in turns)
        points.append((cx + rx * far * math.cos(k), cy + ry * far * math.sin(k)))
    return rocks.rough_shape(t, points, by, 5, seed)


# Where the sand piles up: x, y, across, down, how much.
DUNES = ((200, 1420, 300, 200, 1.0), (520, 1560, 300, 120, 0.95), (220, 420, 150, 160, 0.6), (1060, 1600, 260, 110, 0.85), (1840, 1620, 150, 150, 0.7), (1560, 1010, 120, 90, 0.5), (1240, 330, 160, 70, 0.35))
# The mesas behind: x, y, across, down, seed.
MESAS = ((250, 60, 190, 96, 1), (620, 30, 240, 92, 2), (1010, 60, 190, 90, 3), (1380, 20, 170, 84, 4), (1850, 70, 130, 110, 5))
PEAKS = ((210, 10, 110, 60, 6), (560, -16, 130, 58, 7), (1040, 0, 104, 54, 8), (1360, -20, 100, 56, 9), (1880, 10, 90, 70, 10))
ROADS = (([(CX, 500), (CX, 700)], 58), ([(CX, 1080), (CX, 1420)], 60), ([(590, 1346), (780, 1372), (CX, 1384), (1220, 1372), (1420, 1346)], 54),
         ([(SPACE_ROAD, -20), (SPACE_ROAD - 8, 190), (1560, 330), (1400, 450), (1290, 600), (1230, 740)], 56), ([(1270, 890), (1500, 868), (1660, 890), (GATE[0], 950), (GATE[0], PLAZA_ROAD), (W + 20, PLAZA_ROAD)], 60),
         ([(GATE[0], PLAZA_ROAD), (1580, 1140), (1540, 1300), (1440, 1356)], 46), ([(1420, 1360), (1540, 1440), (AIR_ROAD, 1540), (AIR_ROAD, H + 20)], 56),
         ([(400, 880), (720, 886)], 50), ([(200, 660), (220, 800), (290, 880)], 46), ([(752, 760), (672, 690), (640, 640)], 48))
def smooth(v):
    v = np.clip(v, 0, 1)
    return v * v * (3 - 2 * v)


def terrain(t):
    ys, xs = np.indices((H, W))
    rough = noise(t, 24, 41) * 9 + noise(t, 7, 42) * 2.4
    shore = 74 + 250 * np.clip(np.abs(ys - 760) / 900, 0, 1) ** 2.4 + 9 * np.sin(ys / 61) + 6 * np.sin(ys / 23 + 1)
    land = xs + rough * 0.5 > shore
    back = ys + rough * 0.6 < edge_line(t, 158, ((560, -34, 110), (820, 26, 90), (1240, -30, 110), (W, 90, 120)), 1)[None, :]
    east = xs + rough > W - 34 - 14 * np.sin(ys / 67 + 1) - 120 * np.exp(-((ys - 880) / 70) ** 2) - 60 * np.exp(-((ys - 1250) / 90) ** 2)
    front = ys + rough > H - 40 - 14 * np.sin(xs / 71) - 40 * np.exp(-((xs - 800) / 150) ** 2) - 60 * np.exp(-((xs - 1860) / 110) ** 2)
    to_space = (np.abs(xs - SPACE_ROAD - 6 * np.sin(ys / 30)) < 66) & (ys < 400)
    to_air = (np.abs(xs - AIR_ROAD - 5 * np.sin(ys / 26)) < 74) & (ys > 1400)
    to_plaza = (ys > PLAZA_ROAD - 142) & (ys < PLAZA_ROAD + 52) & (xs > GATE[0])
    rim = (back | east | front) & land & ~to_space & ~to_air & ~to_plaza
    mesas = np.logical_or.reduce([oval(t, x, y, a, b, n, 0.3, 0.16) for x, y, a, b, n in MESAS]) & rim
    peaks = np.logical_or.reduce([oval(t, x, y, a, b, n, 0.3, 0.16) for x, y, a, b, n in PEAKS]) & mesas
    pool = oval(t, *OASIS, 13, 0.3, 0.16) | oval(t, *SPRING, 15, 0.3, 0.14)
    green = oval(t, OASIS[0] + 2, OASIS[1] + 10, OASIS[2] + 62, OASIS[3] + 58, 14, 0.4, 0.1) | oval(t, SPRING[0], SPRING[1] + 8, SPRING[2] + 54, SPRING[3] + 46, 16, 0.4, 0.1)
    green &= ~rim & ~shift(rim, 0, STEP * 2)
    piles = np.zeros((H, W))
    for x, y, rx, ry, much in DUNES:
        piles = np.maximum(piles, much * np.clip(1.35 - ((xs - x) / rx) ** 2 - ((ys - y) / ry) ** 2, 0, 1))
    px = sand(t, piles).astype(float)
    hot = smooth((420 - xs + noise(t, 60, 31) * 50) / 300)[:, :, None] * 0.2 * (ys < 1150)[:, :, None]
    damp = smooth(1.5 - np.hypot((xs - 1640) / 330, (ys - 1220) / 260))[:, :, None] * 0.24
    px[:, :, :3] = px[:, :, :3] * (1 - hot) + np.array((236, 136, 74)) * hot
    px[:, :, :3] = px[:, :, :3] * (1 - damp) + np.array((206, 186, 120)) * damp
    seaside(t, land, np.round(px).astype(np.uint8))
    ring = ellipse(t, CX, CY + 26, 292, 226) & ~ellipse(t, CX, CY + 22, 226, 164)
    roads = ring | t.drawing(*[("line", *r) for r in ROADS], *[("box", x - 84, base - 4, x + 84, base + 58) for x, base in TOMBS.values()])
    ragged = noise(t, 17, 61) + noise(t, 5, 62) * 0.5
    worn = roads & ~(rocks.edge_of(roads, 8) & (ragged > 0.12)) & ~(rocks.edge_of(roads, 3) & (ragged > -0.3)) & ~(ragged > 0.98)
    px = np.array(t.ground)
    px[shift(worn, 0, 2) & ~worn] = (222, 168, 104, 255)
    stone = slabs(t, 5)
    px[worn] = stone[worn]
    px[rocks.edge_of(worn)] = (196, 158, 112, 255)
    t.ground = Image.fromarray(px)
    meadow = meadow_of(t, xs, ys) & land & ~rim & ~worn
    water(t, pool, green)
    puddles(t)
    grow_over(t, meadow & ~green)
    faces = [raise_red(t, rim, STEP * 2)]
    hole = rocks.rough_shape(t, [(x - 38, y) for x, y in GORGE] + [(x + 38, y + 24) for x, y in reversed(GORGE)], 0.34, 5, 47) & ~rim & ~faces[0] & land
    chasm(t, hole)
    faces.append(raise_red(t, mesas, STEP * 2))
    faces.append(raise_red(t, peaks, STEP))
    t.mesa, t.crown = oval(t, CX, CY - 4, 186, 116, 7, 0.24, 0.05), oval(t, CX, CY - 32, 120, 62, 8, 0.24, 0.05)
    faces.append(raise_red(t, t.mesa, STEP))
    faces.append(raise_red(t, t.crown, STEP))
    moon_dust(t, land)
    t.rim, t.hole, t.pool, t.green_ring, t.piles, t.roads, t.land = rim, hole, pool, green, piles, roads, land
    t.face = np.logical_or.reduce(faces)
    t.grass = green & ~pool & ~t.face
    t.bare = land & ~(rim | t.face | hole | pool | green | roads | t.mesa | meadow)
    t.phone = {"land": land, "rim": rim, "mesas": mesas | t.mesa, "hole": hole, "pool": pool, "green": green | meadow, "road": roads, "crown": t.crown | peaks}


def seaside(t, land, dry):
    """The sea along the west, and a strip of paler sand with a wet edge where it stops."""
    t.where, t.shoals = {"land": land}, []
    isl.sea(t)
    px, far = np.array(t.ground), away(~land, 46)
    px[land] = dry[land]
    fade = np.clip(1.2 - far / 40, 0, 1)[:, :, None] * 0.5
    pale = np.round(px * (1 - fade) + np.array((255, 236, 190, 255)) * fade).astype(np.uint8)
    px[land] = pale[land]
    px[land & (far < 9)] = (222, 186, 128, 255)
    px[land & (far < 3)] = (190, 158, 112, 255)
    foam = ~land & shift(land, -4, 0)
    px[foam] = (236, 250, 252, 255)
    t.ground = Image.fromarray(px)


def meadow_of(t, xs, ys):
    """The grass that creeps in from the airfield: a few tufts first, then all of it."""
    near = 1 - np.hypot((xs - AIR_ROAD) / 330, (ys - H) / 190)
    return near * 2.4 + noise(t, 34, 81) * 0.7 + noise(t, 9, 82) * 0.3 > 0.75


def grow_over(t, mask):
    t.fill("grass", 0, 0, W, H, picture_of(mask))
    px = np.array(t.ground)
    px[rocks.edge_of(mask)] = (150, 156, 74, 255)
    px[shift(mask, 0, 2) & ~mask] = (206, 160, 98, 255)
    t.ground = Image.fromarray(px)


MOON = np.array((186, 190, 208))


def moon_dust(t, land):
    """Towards space the colour goes out of the sand and the cliffs."""
    ys, xs = np.indices((H, W))
    grey = smooth(1.35 - np.hypot((xs - SPACE_ROAD) / 260, ys / 250) + noise(t, 30, 83) * 0.16) * land * 0.92
    px = np.array(t.ground).astype(float)
    light = px[:, :, :3].mean(axis=2, keepdims=True) / 205
    k = grey[:, :, None]
    px[:, :, :3] = np.clip(px[:, :, :3] * (1 - k) + MOON * light * k, 0, 255)
    steps = 24
    px[:, :, :3] = np.where(k > 0.02, np.round(px[:, :, :3] / 255 * steps) * 255 / steps, px[:, :, :3])
    t.ground = Image.fromarray(np.round(px).astype(np.uint8))


def water(t, pool, green):
    t.fill("jungle", 0, 0, W, H, picture_of(green))
    px = np.array(t.ground)
    px[rocks.edge_of(green)] = (150, 156, 74, 255)
    px[shift(green, 0, 2) & ~green] = (206, 160, 98, 255)
    shore = np.logical_or.reduce([shift(pool, dx, dy) for dx, dy in ((12, 0), (-12, 0), (0, 12), (0, -10), (9, 9), (-9, 9), (9, -8), (-9, -8))])
    px[shore] = SANDS[4] + (255,)
    px[rocks.edge_of(shore)] = (222, 178, 108, 255)
    t.ground = Image.fromarray(px)
    fill_pool(t, pool, ("lagoon", "shallows", "reef"), (0, 14, 34))


def fill_pool(t, pool, waters, depths):
    far = away(~pool, max(depths) + 2)
    for name, deep in zip(waters, depths):
        t.fill(name, 0, 0, W, H, picture_of(pool & (far > deep)))
    px = np.array(t.ground)
    px[pool & ~shift(pool, 0, 4)] = (212, 250, 244, 255)
    px[rocks.edge_of(pool)] = (104, 146, 140, 255)
    t.ground = Image.fromarray(px)


PUDDLES = ((1580, 1226, 30, 11), (1690, 1330, 30, 11), (1760, 1236, 24, 9), (1600, 1370, 26, 10), (1772, 1390, 22, 9))
def puddles(t):
    wet = np.logical_or.reduce([oval(t, *p, 60 + i, 0.2, 0.14) for i, p in enumerate(PUDDLES)])
    px = np.array(t.ground)
    ring = np.logical_or.reduce([shift(wet, dx, dy) for dx, dy in ((5, 0), (-5, 0), (0, 4), (0, -3))])
    px[ring, :3] = np.round(px[ring, :3] * 0.62 + np.array((150, 122, 92)) * 0.38)
    t.ground = Image.fromarray(px)
    fill_pool(t, wet, ("lagoon",), (0,))


def chasm(t, hole):
    """The gorge: red walls going down into the dark."""
    px, face = np.array(t.ground), np.array(red_face()).astype(float)
    ys, xs = np.indices(hole.shape)
    deep = away(~hole, 30) + noise(t, 11, 92) * 5
    rock = face[(ys + (noise(t, 40, 91) * 16).astype(int)) % STEP, xs % face.shape[1]]
    below = np.zeros_like(hole)
    for k in range(1, STEP * 2 + 1):
        here = hole & shift(~hole, 0, k) & ~below
        rock[here] = face[(k - 1) % STEP, xs[here] % face.shape[1]]
        below |= here
    light = np.where(below, 0.96 - deep.clip(0, 30) / 30 * 0.18, np.where(deep < 9, 0.8, np.where(deep < 19, 0.52, 0.0)))[:, :, None]
    floor = np.where((noise(t, 26, 93) > 0.2)[:, :, None], (62, 18, 42), (50, 14, 38))
    rock[:, :, :3] = np.where(light > 0, rock[:, :, :3] * light + np.array((70, 18, 46)) * (1 - light), floor)
    px[hole] = np.round(rock[hole])
    ledge = hole & ~below & (deep >= 9) & (deep < 11) | hole & ~below & (deep >= 19) & (deep < 21)
    px[ledge] = (38, 10, 30, 255)
    px[rocks.edge_of(hole)] = (66, 22, 38, 255)
    lip = (shift(hole, 3, 0) | shift(hole, -3, 0) | shift(hole, 0, 3) | shift(hole, 0, -3)) & ~hole
    px[lip] = (255, 224, 178, 255)
    t.ground = Image.fromarray(px)


# -- what stands about --------------------------------------------------------------------------------------
NATURE, RUINS, CARAVAN, SKY, MINE, BEACH, OLD = "67_desert_nature", "217_ruins", "70_caravan", "71_sky_tower_inside", "252b", "49_beach", "19_desert"
# name -> (number on the nature sheet, width, depth)
PLANTS = {"cactus": (1, 46, 14), "bloom": (2, 38, 16), "ears": (3, 38, 14), "three": (4, 38, 16), "pole": (5, 28, 14), "twig": (6, 30, 8), "coral": (7, 34, 8), "tuft": (8, 28, 8),
          "ribs": (9, 46, 16), "skull": (10, 36, 14), "rock": (11, 58, 24), "rocks": (12, 44, 18), "pebbles": (13, 36, 14), "stone": (14, 34, 12), "bit": (15, 26, 10)}


def nature(t, *spots, keep=False):
    """(name, x, y): plants and stones where there is room for them."""
    for name, x, y in spots:
        n, wide, deep = PLANTS[name]
        im = drawn(NATURE, n, wide)
        if keep or t.free(x - wide / 2, y - deep, x + wide / 2, y + 2):
            t.ground.alpha_composite(shadow_of(wide), (round(x - wide / 2) + 4, y - 7))
            t.thing(im, x, y, depth=deep, solid=name not in ("tuft", "twig"))


def shadow_of(wide, tall=10):
    im = Image.new("RGBA", (wide + 4, tall))
    ImageDraw.Draw(im).ellipse((0, 0, wide, tall - 1), fill=(120, 60, 44, 70))
    return im


def put(t, sheet, n, wide, x, base, depth=None, glow=None, **more):
    im = drawn(sheet, n, wide)
    t.ground.alpha_composite(shadow_of(wide, 12), (round(x - wide / 2) + 5, base - 8))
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


def tent(t, n, wide, x, base, sheet=CARAVAN):
    im = drawn(sheet, n, wide)
    put(t, sheet, n, wide, x, base, depth=round(im.height * 0.46), glow=lit_inside(im, 0.3, 0.6, 0.7, 0.99))
    t.light(x, base - 16, 1.5, 0.5)


def brazier(t, x, base):
    im = drawn("249b", 1, 32)
    glow = warm(im)
    t.thing(im, x, base, depth=14, glow=glow)
    t.light(x, base - 24, 2.3, 0.7)


def big_things(t):
    im = tower()
    dark = lit_inside(im, 0.4, 0.75, 0.6, 0.95)
    t.build(im, *TOWER, depth=62, inset=14, glow=dark)
    t.take(TOWER[0] - 90, TOWER[1] - 246, TOWER[0] + 90, TOWER[1] + 4)
    t.light(TOWER[0], TOWER[1] - 10, 1.5, 0.55)
    t.read("Tower", "Forty-one steps up, and then no more tower. Somebody's put a cushion on the last one.", TOWER[0], TOWER[1] - 2, 60)
    for name, (x, base) in TOMBS.items():
        im = tomb(name)
        t.ground.alpha_composite(shadow_of(150, 16), (x - 70, base - 9))
        t.build(im, x, base, depth=66, inset=4)
        t.take(x - 76, base - im.height, x + 76, base + 60)
        t.door(name, x, base - 6, "below", (40, 14))
        for side in (-1, 1):
            brazier(t, x + side * 92, base + 14)
    for top in (t.mesa, t.crown):
        foot = int(np.nonzero(top[:, CX])[0].max()) + STEP + 6
        im = drawn("68_canyon_set", 13, 112)
        x, y = CX - 56, foot - im.height
        t.ground.alpha_composite(im, (x, y))
        for sx in (x, x + 112 - 28):
            t.solid(sx, y + 4, 28, im.height - 10)
        t.open.append((x + 28, y - 6, x + 112 - 28, foot + 8))
        t.take(x - 4, y - 10, x + 116, foot + 10)
    put(t, OLD, 7, 104, *SUN, depth=54, glow=warm(drawn(OLD, 7, 104), 0.5))
    put(t, OLD, 8, 104, *RAIN, depth=54, glow=warm(drawn(OLD, 8, 104), 0.5))
    for x, y in (SUN, RAIN):
        t.light(x, y - 22, 1.6, 0.6)
    t.read("Sun_Machine", "HIGH PRESSURE. It's got one button. The button's been pressed.", SUN[0], SUN[1] - 2, 80)
    t.read("Rain_Machine", "LOW PRESSURE. There's a bucket under it, and a queue of buckets.", RAIN[0], RAIN[1] - 2, 80)


def bridge(t):
    x0, x1, y = BRIDGE[0], BRIDGE[1], BRIDGE[2]
    im = drawn("37_bridges", 4, x1 - x0)
    y0 = y - im.height // 2
    t.ground.alpha_composite(im, (x0, y0))
    lane = (x0 - 8, y0 + 16, x1 + 8, y0 + im.height - 34)
    t.open.append(lane)
    t.take(x0 - 10, y0 - 10, x1 + 10, y0 + im.height + 6)
    for y in (lane[1] - 8, lane[3]):
        t.solid(x0, y, x1 - x0, 8)


def urn(big=36):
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
    """The digging club: tents, the fire, the table, and the urn on its stone where everybody can see it."""
    t.ground.alpha_composite(drawn(CARAVAN, 3, 92), (462, 470))
    tent(t, 1, 122, 504, 470)
    tent(t, 2, 88, 650, 418)
    tent(t, 2, 88, 750, 470)
    put(t, CARAVAN, 9, 66, 432, 606, depth=40)
    put(t, CARAVAN, 7, 62, 650, 560, depth=26)
    t.light(650, 546, 2.6, 0.8)
    put(t, CARAVAN, 10, 92, 520, 626, depth=36)
    plinth = drawn(RUINS, 9, 78)
    x, base = URN
    t.ground.alpha_composite(shadow_of(84, 12), (x - 32, base - 8))
    t.thing(plinth, x, base, depth=44)
    t.over.alpha_composite(urn(), (x - 18, base - 84))
    t.read("Tea_Urn", "The tea urn. It has its own stone, its own rug and its own lamp. The tombs share a torch.", x, base - 2, 80)
    for side in (-52, 52):
        lantern(t, x + side, base + 4)
    bunting(t, (x - 50, base - 68), (x + 50, base - 68))
    put(t, MINE, 10, 40, 578, 466, depth=16)
    put(t, CARAVAN, 6, 46, 812, 520, depth=18)
    put(t, MINE, 3, 44, 422, 488, depth=18)


def bunting(t, *ends):
    from map_ex_hub import bunting as flags
    flags(t, ends)


PITS = ((462, 806, 16, 100), (468, 1010, 16, 90), (586, 1080, 17, 66), (640, 988, 18, 50), (468, 1130, 17, 60))
def dig(t):
    """Holes, string round the important ones, and everything that came out of them on one table."""
    for x, y, n, wide in PITS:
        im = drawn(NATURE, n, wide)
        t.ground.alpha_composite(im, (x - im.width // 2, y - im.height))
        t.solid(x - wide / 2 + 7, y - im.height + 6, wide - 14, im.height - 16)
        t.take(x - wide / 2, y - im.height, x + wide / 2, y + 2)
    put(t, MINE, 8, 62, 566, 796, depth=22)
    put(t, MINE, 2, 50, 420, 700, depth=16)
    put(t, MINE, 7, 48, 548, 1000, depth=20)
    put(t, MINE, 11, 74, 660, 1096, depth=16)
    put(t, MINE, 4, 40, 402, 1060, depth=14)
    t.read("Finds", "Everything they've dug up, with labels. \"SPOON.\" \"SPOON?\" \"NOT A SPOON.\"", 566, 794, 66)
    t.read("Hole", "It's a hole. There's a smaller hole in it. That one's got a flag.", 462, 804, 80)


def ruins(t):
    for n, wide, x, base, depth in ((7, 118, 1226, 400, 26), (1, 92, 1130, 350, 30), (2, 92, 1340, 336, 24), (6, 86, 1150, 580, 30), (5, 48, 1190, 700, 22), (10, 40, 1470, 306, 20)):
        put(t, RUINS, n, wide, x, base, depth=depth)
    for sheet, n, wide, x, base in ((OLD, 1, 52, 1176, 470), (OLD, 2, 48, 1290, 474), (SKY, 6, 72, 1340, 660), (OLD, 1, 50, 1420, 380), (SKY, 2, 46, 1500, 450)):
        put(t, sheet, n, wide, x, base, depth=20)
    t.ground.alpha_composite(drawn(RUINS, 3, 70), (1191, 436))
    t.read("Old_Arch", "Two arches, three thousand years old. Somebody's hung their washing between them, so they still work.", 1226, 398, 90)


def court(t):
    """Where the tomb builders used to play cards, by the look of the floor."""
    x, base = COURT
    floor = drawn(OLD, 4, 118)
    t.ground.alpha_composite(shadow_of(122, 14), (x - 56, base - 10))
    t.thing(floor, x, base, depth=100)
    t.read("Court", "A stone table with a ring in the middle. The scores are scratched down the side. It's three thousand years, nil.", x, base - 2, 90)


def tables(t):
    """Two low tables with cushions, one on each side of the road south."""
    for side in (-1, 1):
        x = CX + side * 176
        t.ground.alpha_composite(drawn(CARAVAN, 3, 112), (x - 56, 1138))
        put(t, CARAVAN, 10, 92, x, 1200, depth=36)


def crater(t):
    """What came over from space, and stayed."""
    x, base = 1764, 410
    put(t, "21_space", 3, 112, x, base, depth=74, glow=green_glow(drawn("21_space", 3, 112)))
    t.light(x, base - 44, 1.5, 0.5)
    t.read("Crater", "It's a rock from space. Edgar's put a price on it. It's come a long way to be 4 pounds.", x, base - 2, 90)


def green_glow(im):
    """The stone in the crater, and the light round it."""
    px = np.asarray(im).astype(int)
    out = np.zeros(px.shape, dtype=np.uint8)
    stone = (px[:, :, 3] > 200) & (px[:, :, 1] > px[:, :, 0] + 12) & (px[:, :, 1] > px[:, :, 2] + 12)
    out[stone] = (150, 250, 150, 255)
    return Image.fromarray(out)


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


def oasis(t):
    x, y = OASIS[:2]
    for n, wide, dx, dy in ((20, 72, -206, -20), (21, 74, -186, 72), (20, 74, 200, -46), (21, 72, 214, 60), (20, 70, -84, -108), (21, 74, 70, -112), (20, 74, 50, 148), (21, 70, -96, 142), (20, 68, 158, 124)):
        palm(t, n, wide, x + dx, y + dy)
    t.ground.alpha_composite(duck(), (x - 40, y + 20))
    u, v = SPRING[:2]
    for n, wide, dx, dy in ((21, 66, -92, 10), (20, 70, 84, -14), (20, 62, 56, 66), (21, 64, -40, -44)):
        palm(t, n, wide, u + dx, v + dy)
    put(t, "15_lookout", 4, 44, u - 34, v + 74, depth=10)
    t.read("Spring", "A smaller oasis, for people who find the big one a bit much.", u - 34, v + 72, 60)
    put(t, BEACH, 3, 46, x - 150, y + 140, depth=10, inset=18)
    put(t, BEACH, 5, 26, x - 118, y + 154, depth=26)
    t.read("Oasis", "It's real. You can tell, because there's a duck on it that wants paying.", x, y + 96, 120)


def palm(t, n, wide, x, base):
    if t.free(x - 14, base - 12, x + 14, base + 4) and not t.rim[base, x] and not t.face[base, x]:
        t.ground.alpha_composite(shadow_of(44, 12), (x - 18, base - 8))
        t.thing(drawn(NATURE, n, wide), x, base, depth=12, inset=26)


def shade(t):
    """The seaside, and shade for rent: two pieces of it, with a rug each."""
    for x in (140, 238):
        t.ground.alpha_composite(drawn(CARAVAN, 3, 70), (x - 35, 722))
        t.ground.alpha_composite(Image.new("RGBA", (76, 40), (104, 48, 60, 70)), (x - 38, 724))
        t.build(drawn(CARAVAN, 5, 88), x, 720, depth=10, inset=4)
        t.take(x - 46, 650, x + 46, 772)
    t.read("Shade", "SHADE. Ten minutes for a coin. It moves, so you'll have to keep up with it.", 188, 718, 90)
    for i, (x, base) in enumerate(((122, 930), (206, 960), (146, 1050))):
        put(t, BEACH, 1 + i, 48, x, base, depth=10, inset=18)
        towel = drawn(BEACH, 6 + (i + 1) % 3, 24)
        t.ground.alpha_composite(towel, (x + 18, base - 12))
        t.take(x - 26, base - 60, x + 46, base + 30)
    put(t, BEACH, 5, 26, 262, 1000, depth=26)


def bazaar(t):
    tent(t, 6, 122, 830, 1540, OLD)
    put(t, "98_market", 7, 86, 960, 1524, depth=30)
    t.read("Rock_Stall", "Rocks, a crystal, and a different rock. \"ALL FOUND BY ME, ON THIS TABLE.\"", 960, 1522, 80)
    put(t, CARAVAN, 6, 50, 756, 1560, depth=18)
    t.ground.alpha_composite(drawn(CARAVAN, 4, 40), (882, 1552))
    put(t, "198_market_boxes", 9, 32, 1024, 1524, depth=14)
    put(t, CARAVAN, 9, 66, 716, 1500, depth=40)


def stranded(t):
    """A rowing boat, not quite far enough down the beach."""
    put(t, "36_lake_things", 5, 82, 330, 1400, depth=24)
    t.read("Boat", "A rowing boat. The oars are in. There's a tide table on the seat, with a lot of crossing out.", 330, 1398, 84)
    put(t, BEACH, 9, 46, 236, 1330, depth=20)
    put(t, NATURE, 9, 66, 470, 1500, depth=20)
    put(t, OLD, 1, 52, 400, 1290, depth=20)


def fan(turn=0.0):
    """The wind machine: a cage as tall as three people, on a trestle."""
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
    px = np.array(im.resize((112, 128), Image.LANCZOS))
    solid = px[:, :, 3] > 120
    out = Image.fromarray(px).convert("RGB").quantize(20, dither=Image.NONE).convert("RGBA")
    out.putalpha(picture_of(solid))
    return out


FAN = (1270, 1580)
def wind(t):
    x, base = FAN
    t.ground.alpha_composite(shadow_of(112, 16), (x - 50, base - 10))
    t.thing(fan(), x, base, depth=34)
    t.read("Wind_Machine", "The wind. It's got three speeds: ON, MORE, and SORRY.", x, base - 2, 90)


def gate(t):
    """The way in from the plaza: round the corner and through the big arch."""
    x, base = GATE
    im = drawn("18_gates", 1, 150)
    low = round(im.height * 0.62)
    x0, y0 = x - 75, base - im.height
    glow = night_glow("18_gates", "105_night_gates", 1, im.size)
    for to, night, a, b in ((t.ground, t.glow_ground, low, im.height), (t.over, t.glow_over, 0, low)):
        to.alpha_composite(im.crop((0, a, 150, b)), (x0, y0 + a))
        night.alpha_composite(glow.crop((0, a, 150, b)), (x0, y0 + a))
    for side in (-1, 1):
        t.solid(x + side * 57 - 19, base - 44, 38, 40)
        lantern(t, x + side * 92, base + 8)
    t.take(x - 84, y0, x + 84, base + 20)
    put(t, OLD, 3, 104, x - 132, base - 2, depth=24)
    t.door("EX_Hub", W - 10, PLAZA_ROAD, "left", (16, 84))
    t.door("EX_Space", SPACE_ROAD, 10, "below", (108, 16))
    t.door("EX_Airfield", AIR_ROAD, H - 10, "above", (120, 16))
    put(t, "131_frames_dish", 2, 66, SPACE_ROAD - 96, 306, depth=24)
    t.read("Dish", "A dish, pointed at the sky. It's picking up the shipping forecast.", SPACE_ROAD - 96, 304, 60)


def lamps(t):
    for a in np.linspace(0.32, 6.6, 10):
        u, v = CX + 308 * math.cos(a), CY + 32 + 242 * math.sin(a)
        if t.free(u - 9, v - 10, u + 9, v + 3) and not t.roads[round(v), round(u)]:
            lantern(t, round(u), round(v))
    for x, y in ((CX - 44, 560), (CX + 44, 560), (CX - 46, 1190), (CX + 46, 1190), (720, 1330), (1290, 1330), (840, 1420), (1130, 1420), (1330, 1420), (1560, 1500), (1690, 180), (1500, 360), (1370, 520),
                 (440, 850), (680, 846), (1480, 830), (1640, 850), (1800, 1060), (1600, 1180), (1800, 1330), (160, 600), (262, 830), (100, 830), (180, 1010), (420, 1340), (270, 1420), (560, 1420), (700, 1420), (1120, 1540), (1400, 1540),
                 (620, 700), (400, 560), (1180, 640), (1830, 700), (1390, 760), (1840, 1500), (620, 1150), (1520, 960), (300, 700)):
        if t.free(x - 9, y - 10, x + 9, y + 3):
            lantern(t, x, y)


def growing(t):
    """Cacti, bones and stones in families along the edges, never one alone in the middle of nothing."""
    nature(t, ("cactus", 130, 340), ("ears", 168, 366), ("pebbles", 110, 372), ("skull", 270, 420), ("bloom", 296, 444), ("rocks", 280, 640),
           ("rocks", 850, 330), ("cactus", 880, 370), ("tuft", 834, 350), ("bloom", 1076, 330), ("cactus", 1262, 1130), ("tuft", 1292, 1138), ("rock", 1530, 1060),
           ("cactus", 480, 1200), ("rock", 440, 1230), ("bloom", 712, 1230), ("coral", 744, 1244), ("three", 1290, 1220), ("bit", 1322, 1232), ("cactus", 1540, 1210), ("pole", 1820, 1250), ("rocks", 1800, 1290),
           ("cactus", 600, 1560), ("stone", 570, 1580), ("skull", 640, 1590), ("rocks", 1400, 1600), ("three", 1440, 1620), ("ears", 1130, 1610), ("rock", 1500, 1590), ("cactus", 380, 1560), ("coral", 350, 1500), ("rocks", 1810, 1060), ("ears", 1800, 860), ("rock", 1570, 160))
    for x, y in ((430, 80), (800, 70), (1200, 70), (1500, 80), (1780, 90), (320, 60), (700, 120)):
        if t.rim[y, x] and not t.face[y - 20:y + 4, x - 24:x + 24].any():
            nature(t, (t.rng.choice(("rock", "cactus", "rocks", "ears")), x, y), (t.rng.choice(("tuft", "bit", "pebbles")), x + 42, y + 12))
    for n, wide, x, y in ((20, 66, 1500, 1640), (21, 68, 1740, 1640), (20, 62, 1530, 1560), (21, 64, 1450, 1690), (20, 64, 1790, 1690)):
        palm(t, n, wide, x, y)


def walls(t):
    shut = t.rim | t.face | t.hole | t.pool | ~t.land
    for m, deep in ((t.mesa, 6), (t.crown, 6)):
        shut |= m & ~(shift(m, deep, 0) & shift(m, -deep, 0) & shift(m, 0, deep) & shift(m, 0, -4))
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    t.solid(0, H - 2, W, 14)
    t.solid(0, -12, W, 14)
    t.solid(W - 2, 0, 14, H)


DEBUG = (1836, 1152)
COURT = (1400, 1076)
SPOTS = ((216, 1020), (256, 640), (186, 1062), (1640, 1352), (1546, 1264), (1774, 1190), (500, 716), (284, 1330), (1084, 1150), (1226, 520),
         (1370, 474), (470, 1566), (1500, 842), (880, 528), (112, 850), (1560, 1404), (868, 636), (280, 500), (120, 460), (790, 742),
         (1210, 742), (884, 1096), (1120, 1096), (946, 914), (1262, 980), (1322, 1066), (1478, 1066), (424, 926), (560, 924), (1066, 624),
         (1556, 806), (1690, 812), (1676, 366), (1590, 400), (640, 1446), (1180, 1452), (1380, 1520), (1690, 1590))
MARKS = {"Dig_Leader": (640, 640), "Urn": (700, 652), "Camp": (620, 710), "Dig": (520, 836), "Tea": (794, 654), "Treasurer": (592, 590),
         "Wind": (1210, 1616), "Wind_2": (1170, 1606), "Weather": (CX, 1240), "Shade": (190, 760), "Sun": (136, 592), "Rain": (1762, 1318), "Stall": (1006, 1552), "Boat": (396, 1410),
         "Duck": (1430, 748), "Night": (940, 1200), "Stars": (1040, 912), "Rock_Front": (CX, 520), "Steel_Front": (590, 1370), "Tin_Home": (470, 640), "Tin_Dig": (616, 1080), "Tin_Rock": (CX + 36, 472)}
def marks(t):
    for i, at in enumerate(SPOTS, 1):
        t.marker("Spot_%d" % i, *at)
    for name, at in MARKS.items():
        t.marker(name, *at)


def desert():
    t = City("EX_Desert", W // 16, H // 16, seed=77)
    t.start()
    t.open = []
    terrain(t)
    t.spawn = (1840, PLAZA_ROAD)
    bridge(t)
    gate(t)
    big_things(t)
    camp(t)
    dig(t)
    ruins(t)
    court(t)
    tables(t)
    crater(t)
    oasis(t)
    shade(t)
    bazaar(t)
    stranded(t)
    wind(t)
    for x, y in (*SPOTS, *MARKS.values()):
        t.take(x - 14, y - 26, x + 14, y + 8)
    lamps(t)
    growing(t)
    walls(t)
    marks(t)
    t.person("MR.DEBUG", *DEBUG)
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
    k, w, h = 4, 50, 60
    im = Image.new("RGBA", (w * k, h * k))
    d = ImageDraw.Draw(im)

    def arch(by, colour):
        x0, y0, x1, y1, cut = by * k, by * k, (w - by) * k, h * k, (10 - by * 0.6) * k
        d.polygon([(x0, y1), (x0, y0 + cut), (x0 + cut, y0), (x1 - cut, y0), (x1, y0 + cut), (x1, y1)], fill=colour + (255,))
    for by, colour in ((0, (52, 40, 44)), (3, (40, 28, 40)), (8, (66, 42, 44)), (13, (104, 64, 46)), (18, (150, 98, 54))):
        arch(by, colour)
    d.polygon([(4 * k, h * k), (17 * k, 46 * k), (33 * k, 46 * k), (46 * k, h * k)], fill=(206, 158, 98, 255))
    out = im.resize((w, h), Image.LANCZOS)
    px = np.array(out)
    px[:, :, 3] = np.where(px[:, :, 3] > 120, 255, 0)
    return Image.fromarray(px)


def loose():
    where = ROOT / "Image_Assets/Map_Objects"
    open_door().save(where / "EX_Desert_Open_Door.png")
    drawn(LUGGAGE, 6, 20).save(where / "EX_Desert_Tin.png")
    strip = Image.new("RGBA", (112 * FAN_FRAMES, 128))
    for i in range(FAN_FRAMES):
        strip.paste(fan(i * math.pi / 2 / FAN_FRAMES), (112 * i, 0))
    strip.save(where / "Living/EX_Desert_Fan.png")


if __name__ == "__main__":
    import room_props
    room_props.load()
    loose()
