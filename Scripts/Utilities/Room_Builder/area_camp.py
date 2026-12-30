"""The EX League's camp: the east of the island. One straight road runs from the plaza to the lighthouse. North of it lie the two
camps with a path, a chalk line and the snack stall between them: Team Magma on red ground under a small volcano, Team Aqua on
the grass by the lake, each with two rows of tents round its own fire. South of it is what everybody shares, and the wood.
"""
import math
import os
from contextlib import contextmanager

import numpy as np
from PIL import ImageDraw

import map_southern_island as isl
import rocks
from city_kit import City, drawn, picture_of, shift
from drawn import things
from map_ex_hub import INK, ellipse
from map_goldridge import DIRT, cover, flowers, night_glow
from room_kit import PROJECT, Image, flip
from rooms_camp import aqua_tent, magma_tent
from town_kit import prop as town_prop
from town_kit import recolour

W, H, MID = 1408, 1200, 720
CAMP, RED, BLUE, THINGS, CANYON = "20_camp", "72_red_base", "73_blue_base", "74_camp_things", "68_canyon_set"
LANTERNS, LAKE, FENCES, HIDEOUT, BEACH = "200_lamps", "36_lake_things", "94_fences", "75_hideout", "49_beach"
BLOSSOM, LILIES, TOWERS = "210_blossom_trees", "276_lilies", "207_towers"
HUB_ROAD, SPACE_X, CITY_X = 800, 208, 208       # where the roads to the plaza and to the neighbours leave the map
ROAD, LANE = 32, 24                             # half as wide as the main road, and as a path
BIG_TENTS, FIRES, SOUTH = 286, 492, 992         # the paths from west to east: to the leaders' tents, from fire to fire, through the shared camp
NORTH_END, HEADLAND = 236, 1200                 # where the path along the line begins, and where the main road ends
RED_LAND = (240, 0, MID, HUB_ROAD - ROAD)
YARD = 88                                       # how far a camp's fire place reaches to the left and right
RED_FIRE, BLUE_FIRE = MID - 200, MID + 200
SQUARE = (MID - 100, 912, MID + 100, 1064)
GLADE = (420, 960, 76, 48)
SECRET = (930, 176)                             # Team Rocket's desk in the wood
VOLCANO = [(340, 176, 88, 52), (340, 148, 64, 36), (340, 122, 42, 22)]      # its steps, lowest first
CRATER = (340, 116, 24, 9)
CLIFF = [(240, 0), (240, 64), (288, 64), (288, 48), (400, 48), (400, 64), (464, 64), (464, 80), (560, 80), (560, 64), (640, 64), (640, 80), (MID, 80), (MID, 0)]
LEDGE = 18
LAVA_X, HOT_TUB = 340, (340, 436, 32, 21)
LAVA_WIDE = 7
SAND = recolour(isl.SAND, lambda c: (c[0] * 0.98, c[1] * 0.92, c[2] * 0.78))
EARTH = recolour(DIRT, lambda c: (min(255, c[0] * 0.40 + 128), c[1] * 0.40 + 56, c[2] * 0.36 + 42))
PATH_EDGE, PATH_LIGHT = (164, 122, 76, 255), (246, 226, 174, 255)
RED_EDGE = (120, 62, 44, 255)
CHALK = (250, 248, 238, 255)
LAVA_RIM = ((74, 40, 40, 255), (255, 206, 92, 255))
CANVAS_GLOW = (255, 214, 132)
PETALS = ((255, 214, 228, 255), (248, 178, 204, 255))
# the lake's edge from north to south, in steps like a shore laid with tiles
SHORE = [(1136, 0), (1136, 80), (1152, 80), (1152, 208), (1136, 208), (1136, 352), (1152, 352), (1152, 560), (1168, 560), (1168, 640), (1200, 640), (1200, 688), (1280, 688), (1280, 848),
         (1216, 848), (1216, 880), (1168, 880), (1168, 1024), (1152, 1024), (1152, 1072), (1120, 1072), (1120, 1136), (1104, 1136), (1104, H)]
BEACH_BOX = (1008, 896)
DECKS = [(1120, 262, 1184, 310), (1176, 200, 1328, 326), (1264, 318, 1296, 388)]       # the boards over the water: the way on, the big one, the jetty
JETTY = (1136, 470, 1248, 516)
POND = (912, 890, 58, 34)
NEW_SEA = (1064, 1000, 26, 12)
STALL = (MID, 458)
LOUD = (1000, 604)


def red_stone(n, wide):
    return recolour(drawn(CANYON, n, wide), lambda c: (c[0] * 0.86 + 6, c[1] * 0.86 + 14, c[2] * 0.86 + 12))


@contextmanager
def red_rock():
    """The rock kit in the canyon's colours, with stones no bigger than a head."""
    before = dict(rocks._art)
    whole = red_stone(4, 62)
    rocks._art.clear()
    rocks._art["top"] = rocks._mirrored(whole.crop((8, 3, 54, 11)), True)
    rocks._art["face"] = rocks._mirrored(whole.crop((8, whole.height - LEDGE - 1, 54, whole.height - 1)).resize((46, rocks.STEP), Image.NEAREST))
    rocks._art["edge"] = whole.getpixel((31, whole.height - 1))
    yield
    rocks._art.clear()
    rocks._art.update(before)


def lava_tile():
    im = things("133_frames_lava")[3].crop((24, 24, 298, 150))
    one = im.resize((40, 18), Image.BOX)
    out = Image.new("RGBA", (80, 36))
    for x, part in ((0, one), (40, flip(one))):
        out.paste(part, (x, 0))
        out.paste(part.transpose(Image.FLIP_TOP_BOTTOM), (x, 18))
    return out.convert("RGB").convert("RGBA")


def opening(im, least=24):
    """The dark way in of a tent or a cave, lit from inside."""
    px = np.asarray(im).astype(int)
    dark = (px[:, :, 3] > 200) & (px[:, :, :3].max(axis=2) < 34)
    core = dark & shift(dark, 1, 0) & shift(dark, -1, 0) & shift(dark, 0, 1) & shift(dark, 0, -1)
    ys, xs = np.nonzero(core)
    out = np.zeros(px.shape, dtype=np.uint8)
    if not len(ys):
        return Image.fromarray(out)
    middle = np.argmin((xs - im.width / 2) ** 2 + (ys - im.height * 0.76) ** 2)     # the way in, and not every other dark thing on it
    whole = np.zeros(core.shape, dtype=bool)
    whole[ys[middle], xs[middle]] = True
    size = 0
    while whole.sum() > size:
        size = whole.sum()
        whole |= (shift(whole, 1, 0) | shift(whole, -1, 0) | shift(whole, 0, 1) | shift(whole, 0, -1)) & core
    ys, xs = np.nonzero(whole)
    if len(ys) < least:
        return Image.fromarray(out)
    far = (ys - ys.min()) / max(1, np.ptp(ys))
    for i, (low, high) in enumerate(((150, 255), (84, 196), (44, 108))):
        out[ys, xs, i] = low + (high - low) * far
    out[ys, xs, 3] = 255
    return Image.fromarray(out)


def canvas(im):
    """A tent with somebody still up in it: the cloth itself shines."""
    px = np.asarray(im).astype(int)
    cloth = (px[:, :, 3] > 200) & (px[:, :, :3].max(axis=2) > 150)
    k = np.clip(px[:, :, :3].mean(axis=2) / 210, 0.45, 1)[:, :, None]
    out = np.zeros(px.shape, dtype=np.uint8)
    out[:, :, :3] = np.clip(px[:, :, :3] * 0.4 + np.array(CANVAS_GLOW) * 0.36 * k, 0, 255)
    out[:, :, 3] = 255
    out[~cloth] = 0
    shine = Image.fromarray(out)
    shine.alpha_composite(opening(im))
    return shine


def burning(im):
    """What of a drawn fire shines at night."""
    px = np.asarray(im).astype(int)
    hot = (px[:, :, 3] > 200) & (px[:, :, 0] > 214) & (px[:, :, 0] > px[:, :, 2] + 70)
    out = np.zeros(px.shape, dtype=np.uint8)
    out[hot] = np.asarray(im)[hot]
    return Image.fromarray(out)


def standing(t, im, cx, base, glow=None, target=None, size=(20, 12), depth=None):
    """A tent or a hut with its shadow and the room it needs."""
    t.ground.alpha_composite(Image.new("RGBA", (im.width - 6, 5), (40, 32, 64, 70)), (round(cx - im.width / 2) + 4, base - 3))
    t.build(im, cx, base, depth=depth or round(im.height * 0.5), inset=3, glow=glow or opening(im))
    t.take(cx - im.width / 2 - 4, base - im.height - 2, cx + im.width / 2 + 4, base + 10)
    if target:
        t.door(target, cx, base - 4, "below", size)


def lantern(t, x, base):
    """The camp's lamp: a wooden post with a little roof."""
    im = drawn(LANTERNS, 3, 16)
    px = np.asarray(im).astype(int)
    glow = np.zeros(px.shape, dtype=np.uint8)
    glow[(px[:, :, 3] > 200) & (px[:, :, 0] > 215) & (px[:, :, 1] > 170)] = (255, 236, 160, 255)
    t.build(im, x, base, depth=9, inset=5, glow=Image.fromarray(glow))
    t.take(x - 9, base - 12, x + 9, base + 4)
    t.light(x, base - 16, 1.9, 0.6)


def fire(t, x, base, wide, reach, energy=0.8):
    """A camp fire in a ring of stones."""
    im, stone = drawn(CAMP, 8, wide), drawn("99_rocks", 1, 10)
    a, b = wide * 0.72, wide * 0.4
    cy = base - 6
    ring = [(x + a * math.cos(k), cy + b * math.sin(k)) for k in np.linspace(0, 2 * math.pi, 15)[:-1]]
    ImageDraw.Draw(t.ground).ellipse((x - a, cy - b, x + a, cy + b), fill=(112, 82, 62, 255))
    for u, v in sorted(ring, key=lambda p: p[1]):
        t.ground.alpha_composite(stone, (round(u - 5), round(v - 5)))
    t.build(im, x, base, depth=round(im.height * 0.5), inset=0, glow=burning(im))
    t.solid(x - a - 3, cy - b, 2 * a + 6, 2 * b)
    t.take(x - a - 8, cy - b - 8, x + a + 8, cy + b + 8)
    t.light(x, base - 10, reach, energy)


def prop(t, sheet, n, wide, x, base, depth=None):
    im = drawn(sheet, n, wide)
    t.thing(im, x, base, depth=depth or max(8, round(im.height * 0.42)))


# -- the ground ----------------------------------------------------------------------------------------
def boxes(t, *what):
    return t.drawing(*[("box", x0, y0, x1 - 1, y1 - 1) for x0, y0, x1, y1 in what])


def eased(m):
    """The same shape with its corners just broken: three pixels off each."""
    for _ in range(3):
        across, down = shift(m, 1, 0) & shift(m, -1, 0), shift(m, 0, 1) & shift(m, 0, -1)
        m = m & (across | down)
    return m


def paths(t):
    top, low = HUB_ROAD - ROAD, HUB_ROAD + ROAD
    way = boxes(t, (0, top, HEADLAND, low), (SPACE_X - ROAD, 0, SPACE_X + ROAD, H), (MID - ROAD, NORTH_END, MID + ROAD, SQUARE[1] + 8),
                (SPACE_X, BIG_TENTS - LANE, 1136, BIG_TENTS + LANE), (RED_FIRE, FIRES - LANE, 1152, FIRES + LANE),
                (RED_FIRE - YARD, FIRES - 48, RED_FIRE + YARD, FIRES + 48), (BLUE_FIRE - YARD, FIRES - 48, BLUE_FIRE + YARD, FIRES + 48),
                (MID - 60, FIRES - 64, MID + 60, FIRES + 56), SQUARE, (SPACE_X, SOUTH - LANE, 1010, SOUTH + LANE),
                (GLADE[0] - GLADE[2], GLADE[1] - 24, GLADE[0] + GLADE[2], SOUTH + LANE), (SECRET[0] - 16, SECRET[1], SECRET[0] + 16, BIG_TENTS),
                (SECRET[0] - 52, SECRET[1] - 16, SECRET[0] + 52, SECRET[1] + 32))
    return eased(way)


def camp():
    t = City("EX_Camp", W // 16, H // 16, seed=17)
    t.start()
    t.spawn, t.open = (HUB_ROAD // 2, HUB_ROAD), []
    lake = eased(eased(t.drawing(("shape", SHORE + [(W, H), (W, 0)]))))
    land = ~lake
    pond = ellipse(t, *POND)
    t.where.update(land=land)
    isl.sea(t)
    t.fill("grass", 0, 0, W, H, picture_of(land))
    red = boxes(t, RED_LAND)
    cover(t, red, EARTH)
    shore(t, lake, pond)
    high, face = t.drawing(("shape", CLIFF)), np.zeros((H, W), dtype=bool)
    cone = np.zeros((H, W), dtype=bool)
    with red_rock():
        face |= rocks.raise_rock(t, high, LEDGE)
        face |= rocks.raise_rock(t, high & shift(high, 0, -24), LEDGE)
        for step in VOLCANO:
            top = ellipse(t, *step)
            cone |= top
            face |= rocks.raise_rock(t, top, LEDGE)
    way = paths(t) & land & ~pond
    lay_path(t, way)
    molten(t, ellipse(t, *CRATER) | boxes(t, (LAVA_X - LAVA_WIDE, CRATER[1], LAVA_X + LAVA_WIDE, HOT_TUB[1])) | ellipse(t, *HOT_TUB))
    chalk(t)
    t.lake, t.high, t.cone, t.face, t.way = lake, high, cone, face, way
    t.hard_later = way
    t.grass = land & ~red & ~way & ~pond & ~t.sand
    t.phone = {"land": land, "red": red, "rock": high | cone, "face": face, "way": way, "lava": t.lava, "pond": pond, "sand": t.sand & ~way}
    t.busy |= way
    boards(t)
    between(t)
    magma(t)
    aqua(t)
    rockets(t)
    headland(t)
    shared(t)
    ends(t)
    lamps(t)
    fences(t)
    strips()
    woods(t)
    walls(t, pond)
    marks(t)
    t.person("MR.DEBUG", 160, 852)
    return t


def shore(t, lake, pond):
    """A narrow beach along the lake, a broad one in the south, and every edge of the water in two clean lines."""
    land = ~lake
    wide = boxes(t, (*BEACH_BOX, W, 1072))
    sand = land & (isl.away(lake, 12) < 12) | land & eased(wide)
    ring = ellipse(t, POND[0], POND[1], POND[2] + 7, POND[3] + 6)
    t.fill("lagoon", 0, 0, W, H, picture_of(pond))
    px, grain = np.array(t.ground), np.array(t.pattern(SAND, W, H))
    for m, water in ((sand, lake), (ring & ~pond, pond)):
        px[m] = grain[m]
        px[rocks.edge_of(m) & ~shift(water, 1, 0) & ~shift(water, -1, 0) & ~shift(water, 0, 1) & ~shift(water, 0, -1)] = PATH_EDGE
        wet = m & (shift(water, 2, 0) | shift(water, -2, 0) | shift(water, 0, 2) | shift(water, 0, -2))
        px[wet] = (206, 178, 124, 255)
        foam = water & (shift(m, 2, 0) | shift(m, -2, 0) | shift(m, 0, 2) | shift(m, 0, -2))
        px[foam] = (226, 246, 248, 255)
        px[water & shift(m, 0, 1)] = (120, 150, 150, 255)
    t.ground = Image.fromarray(px)
    t.sand = sand


def lay_path(t, way):
    px, grain = np.array(t.ground), np.array(t.pattern(SAND, W, H))
    px[way] = grain[way]
    px[rocks.edge_of(way, 2)] = PATH_LIGHT
    px[rocks.edge_of(way)] = PATH_EDGE
    border = np.zeros((H, W), dtype=bool)
    border[:RED_LAND[3], MID:MID + 2] = True        # north of the black tent there's no path to keep the red from the green
    px[border & (np.asarray(t.ground)[:, :, 1] > 130) & ~way] = RED_EDGE
    t.ground = Image.fromarray(px)


def molten(t, lava):
    """Lava runs out of the crater, straight down over the steps, under the path and into the hot tub."""
    pat, px = np.array(t.pattern(lava_tile(), W, H)), np.array(t.ground)
    banks = (shift(lava, 3, 0) | shift(lava, -3, 0) | shift(lava, 0, 3) | shift(lava, 0, -3)) & ~lava
    px[banks] = np.array(t.pattern(dark_stone(), W, H))[banks]
    px[rocks.edge_of(banks | lava)] = LAVA_RIM[0]
    px[lava] = pat[lava]
    px[rocks.edge_of(lava)] = LAVA_RIM[1]
    glow = np.zeros(px.shape, dtype=np.uint8)
    bridge = boxes(t, (LAVA_X - 16, BIG_TENTS - LANE, LAVA_X + 16, BIG_TENTS + LANE))
    glow[lava & ~bridge] = px[lava & ~bridge]
    t.ground = Image.fromarray(px)
    t.glow_ground.alpha_composite(Image.fromarray(glow))
    t.lava = lava
    planks(t, (LAVA_X - 16, BIG_TENTS - LANE, LAVA_X + 16, BIG_TENTS + LANE), upright=True)
    x, y, a, b = HOT_TUB
    t.solid(x - 12, VOLCANO[0][1], 24, BIG_TENTS - LANE - VOLCANO[0][1] - 6)
    t.solid(x - 12, BIG_TENTS + LANE + 6, 24, y - BIG_TENTS - LANE)
    t.solid(x - a - 4, y - b - 2, 2 * a + 8, 2 * b)
    t.take(x - 18, 60, x + 18, y)
    t.take(x - a - 8, y - b - 8, x + a + 8, y + b + 10)
    for v, scale in ((CRATER[1], 2.6), (226, 1.4), (370, 1.4), (y, 2.4)):
        t.light(x, v, scale, 0.5)


def dark_stone():
    """A small dark speckle for the banks of the lava."""
    im = Image.new("RGBA", (12, 12), (96, 72, 74, 255))
    d = ImageDraw.Draw(im)
    for x, y in ((0, 0), (6, 2), (3, 6), (9, 8)):
        d.rectangle((x, y, x + 3, y + 1), fill=(126, 98, 98, 255))
    return im


def chalk(t):
    """One line, drawn by somebody walking backwards with a stick of chalk."""
    d = ImageDraw.Draw(t.ground)
    for n, y in enumerate(range(NORTH_END + 4, HUB_ROAD - ROAD - 3, 3)):
        x = round(MID + 0.8 * math.sin(n / 9) + 0.6 * math.sin(n / 3.1))
        if n % 19 != 7:
            d.rectangle((x - 1, y, x + 1, y + 2), fill=CHALK)


# -- wood over the water ---------------------------------------------------------------------------------
def planks(t, box, upright=False, posts=False):
    """Boards with a dark rim, and a front edge where there's water under it."""
    x0, y0, x1, y1 = box
    d = ImageDraw.Draw(t.ground)
    if posts:
        for x in range(x0 + 6, x1 - 2, 30):
            d.rectangle((x - 2, y1, x + 2, y1 + 11), fill=(122, 78, 50, 255), outline=INK)
        d.rectangle((x0, y1 - 1, x1 - 1, y1 + 4), fill=(150, 98, 58, 255), outline=INK)
    d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=(204, 150, 92, 255))
    for k in range(0, (x1 - x0) if upright else (y1 - y0), 8):
        line = (x0 + k, y0, x0 + k, y1 - 1) if upright else (x0, y0 + k, x1 - 1, y0 + k)
        shine = (x0 + k + 1, y0, x0 + k + 1, y1 - 1) if upright else (x0, y0 + k + 1, x1 - 1, y0 + k + 1)
        d.line(line, fill=(160, 108, 64, 255))
        d.line(shine, fill=(224, 176, 116, 255))
    d.rectangle((x0, y0, x1 - 1, y1 - 1), outline=INK)


def boards(t):
    t.deck = np.zeros((H, W), dtype=bool)
    for box in [DECKS[1], DECKS[2], DECKS[0], JETTY]:
        planks(t, box, posts=True)
        t.deck |= boxes(t, box)
        t.take(box[0] - 4, box[1] - 24, box[2] + 4, box[3] + 14)
    d = ImageDraw.Draw(t.ground)
    d.rectangle((DECKS[1][0], DECKS[0][1] + 1, DECKS[1][0] + 7, DECKS[0][3] - 2), fill=(204, 150, 92, 255))      # where one runs into the next there's no rim
    d.rectangle((DECKS[2][0] + 1, DECKS[1][3] - 2, DECKS[2][2] - 2, DECKS[1][3] + 5), fill=(204, 150, 92, 255))
    x0, y0, x1, y1 = DECKS[1]
    rail(t, FENCES, 21, 40, x0, x1, y0 + 8)
    rail(t, FENCES, 21, 40, x0, DECKS[2][0], y1)
    rail(t, FENCES, 21, 40, DECKS[2][2], x1, y1)
    rail(t, FENCES, 21, 40, JETTY[0] + 32, JETTY[2], JETTY[1] + 8)


def rail(t, sheet, n, wide, x0, x1, base):
    """A fence from x0 to x1: each piece's last post is the next one's first, the pieces drawn a little together to fit."""
    whole = drawn(sheet, n, wide)
    post = max(4, round(wide * 0.14))
    count = max(1, round((x1 - x0 - post) / (wide - post)))
    step = (x1 - x0 - post) / count
    im = drawn(sheet, n, round(step) + post, whole.height)
    for k in range(count):
        t.build(im, x0 + round(step * k) + im.width / 2, base, depth=8, inset=0)
    t.take(x0 - 2, base - whole.height, x1 + 2, base + 3)


# -- along the line --------------------------------------------------------------------------------------
def between(t):
    """What belongs to both sides or to neither: the black tent, the stall, the washing and the gate."""
    standing(t, drawn(CAMP, 3, 60), MID, NORTH_END)
    t.read("Black_Tent", "A black tent, exactly on the line. Both sides say it belongs to the other side. Somebody inside is doing sums.", MID, NORTH_END, 44)
    stall = stall_on_the_line()
    x, base = STALL
    t.ground.alpha_composite(Image.new("RGBA", (stall.width - 6, 5), (40, 32, 64, 70)), (x - stall.width // 2 + 4, base - 3))
    t.build(stall, x, base, depth=24, inset=2, glow=night_glow("278_ex_stalls", "298_night_ex_stalls", 1, stall.size))
    t.take(x - 30, base - 60, x + 30, base + 8)
    t.light(x, base - 16, 1.6, 0.6)
    washing(t)
    gate(t)


def stall_on_the_line():
    """Half of its roof is red and half of it's blue, and it was the only way anybody would agree to it."""
    red, blue = (drawn("98_market", n, 54) for n in (6, 2))
    out, half, roof = red.copy(), red.width // 2, round(red.height * 0.47)
    out.paste(blue.crop((half, 0, blue.width, roof)), (half, 0))
    return out


def washing(t):
    """One washing line across the chalk line. Each side keeps to its own half, but for one sock."""
    base, reach = 592, 60
    y = base - 30
    d = ImageDraw.Draw(t.over)
    sag = lambda x: y + 5 * (1 - ((x - MID) / reach) ** 2)
    d.line([(x, sag(x)) for x in range(MID - reach, MID + reach + 1, 4)], fill=INK, width=1)
    red, blue = (206, 70, 60, 255), (70, 126, 208, 255)
    for dx, kind in ((-48, "top"), (-33, "sock"), (-18, "towel"), (18, "top"), (33, "sock"), (48, "towel")):
        hang(d, kind, MID + dx, round(sag(MID + dx)), red if dx < 0 or dx == 33 else blue)
    for side in (-1, 1):
        pole = Image.new("RGBA", (5, 32))
        p = ImageDraw.Draw(pole)
        p.rectangle((0, 0, 4, 31), fill=(186, 128, 78, 255), outline=INK)
        t.build(pole, MID + side * reach, base, depth=6, inset=0)
        t.take(MID + side * reach - 6, y - 4, MID + side * reach + 6, base + 4)
    t.read("Washing_Line", "A washing line. Red on the red side, blue on the blue side, and one red sock that's changed its mind.", MID - reach, base, 34)


def hang(d, kind, x, y, body):
    if kind == "towel":
        d.rectangle((x - 6, y, x + 6, y + 13), fill=body, outline=INK)
        d.line((x - 5, y + 10, x + 5, y + 10), fill=(250, 244, 226, 255))
    elif kind == "sock":
        d.polygon([(x - 2, y), (x + 1, y), (x + 1, y + 5), (x + 4, y + 8), (x - 2, y + 8)], fill=body, outline=INK)
    else:
        d.polygon([(x - 4, y), (x + 4, y), (x + 8, y + 4), (x + 5, y + 7), (x + 5, y + 13), (x - 5, y + 13), (x - 5, y + 7), (x - 8, y + 4)], fill=body, outline=INK)


def gate(t):
    """The way in to the two camps, from the main road."""
    im, base = drawn("18_gates", 2, 104), HUB_ROAD - ROAD + 2
    x0, y0, low = MID - im.width // 2, base - im.height, round(im.height * 0.62)
    glow = night_glow("18_gates", "105_night_gates", 2, im.size)
    t.ground.alpha_composite(im.crop((0, low, im.width, im.height)), (x0, y0 + low))
    t.over.alpha_composite(im.crop((0, 0, im.width, low)), (x0, y0))
    t.glow_over.alpha_composite(glow.crop((0, 0, im.width, low)), (x0, y0))
    for side in (-1, 1):
        t.solid(MID + side * 38 - 14, base - 26, 28, 22)
    t.take(x0, y0 - 4, x0 + im.width, base + 6)


# -- the two camps, laid out alike -----------------------------------------------------------------------
def tents(t, n, middle, awake=None):
    """Two rows of three, one behind the fire and one in front of it."""
    im = drawn(CAMP, n, 52)
    for base in (400, LOUD[1]):
        for dx in (-80, 0, 80):
            shine = canvas(im) if (middle + dx, base) == awake else None
            standing(t, im, middle + dx, base, glow=shine)


def seats(t, x, y, n):
    for dx in (-54, 54):
        t.thing(drawn(LANTERNS, n, 28), x + dx, y, depth=10)


def magma(t):
    standing(t, drawn(CAMP, 4, 104), RED_FIRE + 20, 246, target="EX_Camp_Magma_Tent", size=(28, 12))
    for x in (RED_FIRE - 44, RED_FIRE + 84):
        im = drawn(RED, 5, 13)
        t.build(im, x, 246, depth=9, inset=1, glow=burning(im))
        t.take(x - 9, 232, x + 9, 250)
        t.light(x, 232, 1.6, 0.6)
    t.read("Volcano", "Team Magma's volcano. It's asleep. Somebody's left it a blanket and a \"SHH\" sign.", 290, 238, 60, 20)
    x, y, _, b = HOT_TUB
    t.read("Hot_Tub", "Team Magma's hot tub. It's 900 degrees. There's a rubber duck in it. There was.", x, y + b + 2, 60)
    tents(t, 1, RED_FIRE)
    for i, y in enumerate(range(346, 650, 22)):       # loose rock between the camp and the ring road
        n, wide = ((2, 30), (11, 26), (16, 26))[i % 3]
        im = red_stone(n, wide)
        standing(t, im, 260 + (i % 2) * 4, y, glow=Image.new("RGBA", im.size), depth=im.height - 5)
    pot = drawn(THINGS, 9, 42)
    t.build(pot, RED_FIRE, FIRES + 8, depth=20, inset=3, glow=burning(pot))
    t.take(RED_FIRE - 24, FIRES - 30, RED_FIRE + 24, FIRES + 12)
    t.light(RED_FIRE, FIRES - 4, 2.8, 0.8)
    seats(t, RED_FIRE, FIRES + 4, 9)
    t.read("Saucepan", "A saucepan of beans. \"PROPERTY OF MAXIE\", it says on the handle. Under that, in blue, \"IS IT?\"", RED_FIRE, FIRES + 8, 44)
    row = 706
    standing(t, drawn(CAMP, 6, 76), 310, row)
    t.read("Red_Cave", "Team Magma's secret hideout. It's a broom cupboard. There are two brooms, and a rota.", 310, row, 40)
    standing(t, drawn(THINGS, 6, 64), 420, row)
    for x in (494, 520):
        prop(t, THINGS, 7, 17, x, row, 8)
    prop(t, THINGS, 10, 38, 580, row, 14)


def aqua(t):
    standing(t, drawn(CAMP, 5, 104), 1252, 276, target="EX_Camp_Aqua_Tent", size=(28, 12))
    tents(t, 2, BLUE_FIRE, LOUD)
    t.light(LOUD[0], LOUD[1] - 14, 1.8, 0.55)
    t.read("Loud_Tent", "Somebody in there is trying to get to sleep by counting Mareep. Out loud. They've lost one, and they've gone back for it.", LOUD[0], LOUD[1], 40)
    fire(t, BLUE_FIRE, FIRES + 8, 24, 2.8)
    seats(t, BLUE_FIRE, FIRES + 4, 12)
    t.build(drawn(BLUE, 12, 44), 1100, 448, depth=26, inset=2)
    t.take(1072, 400, 1128, 456)
    t.read("Bath", "A bath, out in the open. \"ARCHIE'S\", it says on the side. Under that, in red, \"HALF ARCHIE'S\".", 1100, 448, 46)
    row = 706
    prop(t, THINGS, 10, 38, 860, row, 14)
    for x in (920, 946):
        prop(t, THINGS, 8, 17, x, row, 8)
    standing(t, blue_store(), 1020, row)
    standing(t, drawn(CAMP, 7, 76), 1130, row)
    t.read("Blue_Cave", "Team Aqua's secret hideout. It leaks. They're thrilled.", 1130, row, 40)
    t.boat(drawn(CAMP, 9, 84), 1352, 384)
    t.boat(drawn(LAKE, 5, 42), 1226, 546, "Moored_2")
    t.read("Submarine", "Team Aqua's submarine. It's a pedalo. There's a bell on the handlebars.", 1282, 352, 26)


def blue_store():
    """The store tent with blue sides."""
    return recolour(drawn(THINGS, 6, 64), lambda c: (c[2] * 0.7, c[1] * 1.5 + 20, min(255, c[0] * 1.12)) if c[0] > c[1] * 2.2 and c[0] > 110 else c)


def rockets(t):
    """A clearing in the wood where nobody is meant to look. There's a path to it, with a lamp."""
    x, y = SECRET
    desk = drawn(HIDEOUT, 4, 62)
    standing(t, desk, x, y - 2, glow=Image.new("RGBA", desk.size))
    lantern(t, x + 42, y - 8)
    t.read("Boardroom", "A desk, in a wood. There's a bell on it, and a bowl of mints. This is what the nine percent pays for.", x, y - 4, 56)


def headland(t):
    """The lighthouse at the end of the main road, and the beach. The stripes at the top are Magma's, the stripes at the bottom Aqua's."""
    im = drawn(TOWERS, 1, 66)
    px = np.array(im)
    low = px[round(im.height * 0.5):]
    stripe = (low[..., 3] > 200) & (low[..., 0] > 150) & (low[..., 0] > low[..., 2] * 1.7)
    low[stripe] = np.stack([low[..., 2] * 0.8, low[..., 1] * 0.6 + 70, np.minimum(255, low[..., 0] * 1.02), low[..., 3]], axis=-1).astype("uint8")[stripe]
    glow, lamp = np.zeros_like(px), px[:round(im.height * 0.42)].astype(int)
    glow[:len(lamp)][(lamp[..., 3] > 200) & (lamp[..., 2] > lamp[..., 0] + 40)] = (255, 232, 140, 255)
    x, base = 1210, HUB_ROAD - ROAD - 2
    standing(t, Image.fromarray(px), x, base, glow=Image.fromarray(glow), depth=34)
    t.light(x, base - im.height * 0.72, 3.4, 0.45)
    t.read("Lighthouse", "A lighthouse. Magma painted the top half and Aqua painted the bottom half. They both say that theirs is the half that works.", x, base, 40)
    x, y, a, b = NEW_SEA
    hole = ellipse(t, x, y, a, b)
    t.fill("lagoon", 0, 0, W, H, picture_of(hole))
    px = np.array(t.ground)
    px[rocks.edge_of(hole, 2)] = (226, 246, 248, 255)
    px[rocks.edge_of(hole)] = PATH_EDGE
    t.ground = Image.fromarray(px)
    t.solid(x - a, y - b + 3, 2 * a, 2 * b - 6)
    t.take(x - a - 6, y - b - 6, x + a + 6, y + b + 6)
    t.read("New_Sea", "A hole with water in it. It's Team Aqua's new sea. They've been carrying it over in a bucket since March.", x, y + b, 46)
    for u in (1056, 1106):
        prop(t, BEACH, 3, 32, u, 940, 8)
        prop(t, BEACH, 5, 17, u + 22, 944, 12)


# -- the shared camp -------------------------------------------------------------------------------------
def shared(t):
    """The big fire everybody uses, the scouts to the west of it and the pond to the east."""
    cy = SOUTH
    fire(t, MID, cy + 2, 40, 4.2, 0.95)
    for side in (-1, 1):
        t.thing(town_prop("log"), MID + side * 58, cy, depth=9)
    x, y, a, _ = GLADE
    green = recolour(drawn(CAMP, 1, 52), lambda c: (c[0] * 0.44, c[0] * 0.62 + 20, c[2] * 0.7) if c[0] > c[1] * 1.6 and c[0] > 80 else c)
    for dx in (-72, 0, 72):
        standing(t, green, x + dx, y - 34)
    fire(t, x, y + 12, 22, 2.4, 0.7)
    prop(t, THINGS, 10, 38, x + 130, y - 32, 14)
    t.read("Knots", "A table of knots, with their names. The last one's called \"HELP\".", x + 130, y - 32, 40)
    x, y, a, b = POND
    for n, wide, u, v in ((1, 20, x - 34, y + 10), (3, 20, x + 38, y - 4)):
        t.ground.alpha_composite(drawn(LILIES, n, wide), (u - wide // 2, v - 6))
    t.boat(drawn(LILIES, 10, 36), x + 22, y + 22, "Moored_3")
    heap = ellipse(t, x - 12, y - 6, 17, 8)
    cover(t, heap, EARTH, rim=RED_EDGE)
    t.thing(drawn(THINGS, 11, 20), x - 10, y - 5, depth=5)
    t.take(x - a - 12, y - b - 10, x + a + 12, y + b + 12)
    t.read("New_Land", "A heap of earth in a pond, with a red flag on it. It's Team Magma's new land. So far, it's got room for one foot.", x, y + b + 4, 60)
    x, y = 290, 908
    t.thing(drawn("48_palms", 7, 52), x, y, depth=18)
    t.read("Big_Bush", "A bush. It's a really big one. You can see how it happened.", x, y, 44)


def ends(t):
    """Right at the ways out, something of the neighbours' has already blown over."""
    stone = lambda n, wide: recolour(drawn(CANYON, n, wide), lambda c: (sum(c) * 0.29 + 14, sum(c) * 0.29 + 12, sum(c) * 0.30 + 30))
    for x, y, n, wide in ((156, 30, 2, 30), (158, 58, 11, 24)):
        im = stone(n, wide)
        standing(t, im, x, y, glow=Image.new("RGBA", im.size), depth=im.height - 4)
    t.read("Moon_Dust", "Moon dust. It gets blown over from next door. Team Magma has counted it, and they say that it's land.", 158, 58, 36)
    big, small = drawn(BLOSSOM, 1, 50), drawn(BLOSSOM, 5, 40)
    for x, y, im in ((152, 1112, small), (150, 1160, big), (264, 1112, small), (266, 1160, big)):
        t.thing(im, x, y, depth=10)
        t.take(x - im.width / 2, y - im.height, x + im.width / 2, y + 6)
    d = ImageDraw.Draw(t.ground)
    for _ in range(46):
        x, y = t.rng.randint(180, 236), t.rng.randint(1100, H - 4)
        d.rectangle((x, y, x + 1, y + x % 2), fill=PETALS[(x + y) % 2])
    t.read("First_Blossom", "The first cherry tree. It's got two labels on it. One's red and one's blue, and they both say \"NOT OURS\".", 264, 1112, 40)
    t.door("EX_Space", SPACE_X, 8, "below", (60, 14))
    t.door("EX_City", CITY_X, H - 8, "above", (60, 14))
    t.door("EX_Hub", 8, HUB_ROAD, "right", (14, 60))


def lamps(t):
    """In even steps along every way, on both sides of the line alike."""
    for x in (60, 330, 480, 630, 810, 960, 1110):
        lantern(t, x, HUB_ROAD + ROAD + 16)
    for y in (160, 400, 560, 700):
        lantern(t, SPACE_X - ROAD - 12, y)
    for y in (900, 1060):
        lantern(t, CITY_X - ROAD - 12, y)
    for side in (-1, 1):
        for y in (400, 652):
            lantern(t, MID + side * (ROAD + 12), y)
        lantern(t, MID + side * 112, SQUARE[1] + 4)
        lantern(t, MID + side * 112, SQUARE[3] - 6)
    lantern(t, 1108, 256)


FLAGS = ((MID - 84, HUB_ROAD - ROAD), (MID + 62, HUB_ROAD - ROAD))      # where their poles stand; Living_Maps/EX_Camp.json has the flags
FLAG, BUBBLE = (30, 32), (20, 13)
FLAG_FOOT = 8          # so much of a flag's pole somebody can stand in front of


def fences(t):
    """Along the main road, from the ring road to the gate and from the gate to the blue cave."""
    base = HUB_ROAD - ROAD - 4
    rail(t, FENCES, 6, 40, 246, MID - 96, base)
    rail(t, FENCES, 6, 40, MID + 96, 1160, base)
    for x, y in FLAGS:
        t.solid(x - 5, y - 8, 10, 8)
        t.take(x - 14, y - 32, x + 14, y + 4)


def strips():
    """The moving pictures that Living_Maps/EX_Camp.json puts in: a flag for each side, in two parts, and a bubble in the lava."""
    for colour, sheet in (("Red", "128_frames_flag_red"), ("Blue", "129_frames_flag_blue")):
        strip = Image.new("RGBA", (FLAG[0] * 4, FLAG[1]))
        for i in range(4):
            im = drawn(sheet, i + 1, 26)
            strip.alpha_composite(im, (i * FLAG[0] + 2, FLAG[1] - im.height))
        for part, box in (("Top", (0, 0, strip.width, FLAG[1] - FLAG_FOOT)), ("Foot", (0, FLAG[1] - FLAG_FOOT, strip.width, FLAG[1]))):
            save_strip(strip.crop(box), "Flag_%s_%s" % (colour, part))
    strip = Image.new("RGBA", (BUBBLE[0] * 4, BUBBLE[1]))
    for i, im in enumerate(things("133_frames_lava")[:4]):
        w, h = im.size
        px = np.array(im.crop((round(w * 0.1), round(h * 0.4), round(w * 0.78), round(h * 0.97))).resize(BUBBLE, Image.BOX).convert("RGBA"))
        px[..., 3] = np.where(px[..., 1] > 138, 255, 0)
        strip.paste(Image.fromarray(px), (i * BUBBLE[0], 0))
    save_strip(strip, "Bubble")


def save_strip(strip, name):
    strip.save(os.path.join(PROJECT, "Image_Assets/Map_Objects/Living", "EX_Camp_%s.png" % name), optimize=True)


# -- the wood --------------------------------------------------------------------------------------------
# belts of trees: x0, y0, x1, y1 of where their feet stand
BELTS = [(-8, 16, 130, 744), (-8, 872, 130, 1240), (752, 16, 1112, 112), (752, 144, 840, 232), (1016, 144, 1112, 200), (296, 1128, 1080, 1240)]
PINE, STEP_X, STEP_Y = ("pine", "pine_broad"), 32, 32


def woods(t):
    """Rows of pines, each row set between the trees of the one behind it."""
    t.thicket = np.zeros((H, W), dtype=bool)
    for x0, y0, x1, y1 in BELTS:
        for j, y in enumerate(range(y0, y1 + 1, STEP_Y)):
            for i, x in enumerate(range(x0 + (j % 2) * STEP_X // 2, x1 + 1 - (j // 2 % 3 == 1) * STEP_X, STEP_X)):
                if (j or i // 3 % 3 != 1 or y0 < 100) and t.free(x - 12, y - 10, x + 12, y + 2):
                    t.tree(PINE[(i + j) % 2], x, y, solid=False)
        t.thicket |= boxes(t, (max(0, x0 - 14), max(0, y0 - 40), x1 + 14, min(H, y1 + 2)))
        t.take(x0 - 14, y0 - 40, x1 + 14, y1 + 4)
    for x, y in ((1040, 896), (1000, 896), (600, 896), (560, 896), (560, 1066), (880, 1066)):
        if t.free(x - 14, y - 30, x + 14, y + 2):
            t.plant("oak", x, y, 14)
    flowers(t, (820, 330, 3), (1060, 340, 5), (820, 650, 5), (1080, 650, 3), (980, 1050, 1), (560, 1050, 1))


def walls(t, pond):
    shut = t.lake & ~t.deck | pond | t.high | t.face | t.cone | t.thicket
    t.block(picture_of(shut & ~t.way), 8)
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)
    for x, y in ((SPACE_X, 0), (CITY_X, H - 16)):
        t.solid(0, y, x - ROAD, 16)
        t.solid(x + ROAD, y, W - x - ROAD, 16)
    t.fishing.append(("Fish_Right", JETTY[2] - 8, (JETTY[1] + JETTY[3]) / 2, 20, 26))


def marks(t):
    for name, at in {"Gate": (MID, HUB_ROAD), "Welcome": (320, HUB_ROAD), "Stall": (MID + 42, 456), "Stall_Front": (MID, 484), "Line": (MID, 620), "Meet": (MID, SOUTH + 42), "Black_Tent_Front": (MID, 262),
                     "Archie": (1252, 304), "Maxie": (RED_FIRE + 20, 272), "Red_Giver": (400, HUB_ROAD - 16), "Blue_Giver": (400, HUB_ROAD + 16),
                     "Boss_Giovanni": (MID, 318), "Boss_Archie": (MID + 34, 340), "Boss_Maxie": (MID - 34, 340), "Pan": (RED_FIRE, FIRES + 26), "Tub": (1100, 470), "Loud": (LOUD[0], LOUD[1] + 22)}.items():
        t.marker(name, *at)
    for name, at in PEOPLE.items():
        t.marker(name, *at)


# where everybody stands: r is Magma's half, b is Aqua's, l is along the line and the main road, s is the south, k are Team Rocket's places
PEOPLE = {"r1": (440, 784), "r2": (560, 660), "r3": (456, 520), "r4": (584, 520), "r5": (430, 262), "r6": (508, 730), "r7": (440, 634), "r8": (280, 300),
          "b1": (440, 818), "b2": (1060, 300), "b3": (1130, 530), "b4": (1206, 298), "b5": (1130, 734), "b6": (860, 634), "b7": (934, 730), "b8": (1280, 352),
          "l1": (676, 520), "l2": (764, 520), "l3": (640, 480), "l4": (856, 520), "l5": (650, 940), "l6": (790, 940), "l7": (640, 680), "l8": (800, 680), "l9": (640, 1030), "l10": (984, 520),
          "l11": (540, 786), "l12": (600, 816), "l13": (840, 786), "l14": (940, 816), "l15": (1060, 786),
          "s1": (372, 966), "s2": (468, 966), "s3": (390, 1002), "s4": (450, 1002), "s5": (290, 936), "s6": (850, 976), "s7": (1170, 800), "s8": (1110, 980), "s9": (580, 992), "s10": (890, 1004), "s11": (520, 1030),
          "s12": (222, 1040), "s13": (208, 920), "s14": (590, 912), "s15": (972, 950), "s16": (1226, 816), "s16b": (1050, 1046),
          "k1": (904, 204), "k2": (956, 204), "k3": (900, 284), "k4": (674, 452), "fire": (794, 1018), "tent": (584, 730)}


MAPS = {"EX_Camp": camp, "EX_Camp_Aqua_Tent": aqua_tent, "EX_Camp_Magma_Tent": magma_tent}
