"""The EX League's camp: the east of the island, shaped like a ")". A chalk line comes in at the gate from the plaza, turns north
at the big corner and stops at a black tent. Team Magma has the dry red land behind it, with the volcano; Team Aqua has the green
side with the sea, and everything south of it that nobody wanted. The north end turns to moon dust, the south end to cherry trees.
"""
import math
import os
from contextlib import contextmanager

import numpy as np
from PIL import ImageDraw, ImageFilter

import map_southern_island as isl
import rocks
from city_kit import City, curve, drawn, noise, picture_of, shift
from drawn import things
from map_ex_hub import INK, blob, ellipse, paint
from map_goldridge import DIRT, cover, flowers, night_glow, stone_lantern
from map_silver_lake import rough
from room_kit import PROJECT, Image, flip
from rooms_camp import aqua_tent, magma_tent
from town_kit import prop as town_prop
from town_kit import recolour

W, H, MID = 1904, 1744, 1060
CAMP, RED, BLUE, THINGS, CANYON = "20_camp", "72_red_base", "73_blue_base", "74_camp_things", "68_canyon_set"
LANTERNS, LAKE, FENCES, BAGS, HIDEOUT, BEACH = "200_lamps", "36_lake_things", "94_fences", "199_luggage", "75_hideout", "49_beach"
BLOSSOM, LILIES, TOWERS, SPACE = "210_blossom_trees", "276_lilies", "207_towers", "77_space_base"
PLAZA = (MID, 850, 218, 148)
HALF_WAY = 62                           # half the width of the path along the line
CHALK = (250, 248, 238, 255)
NORTH_END, AVENUE = 330, 1250           # where the path along the line begins, and where it turns west to the gate
GATE_X, GATE = 250, 1188
HUB_ROAD = 1000
SPACE_X, CITY_X = 250, 330              # where the roads to the neighbours leave the map
CLIFF, STEP = 93, 62                    # how high the red ground is, and one step of the volcano
SAND = recolour(isl.SAND, lambda c: (c[0] * 0.99, c[1] * 0.93, c[2] * 0.80))
EARTH = recolour(DIRT, lambda c: (min(255, c[0] * 0.72 + 88), c[1] * 0.70 + 28, c[2] * 0.62 + 16))
LAVA_RIM = ((58, 40, 46, 255), (255, 206, 92, 255))
CANVAS_GLOW = ((255, 214, 132), (255, 236, 176))
PETALS = ((255, 214, 228, 255), (248, 178, 204, 255))
BACK_ROCKS = [(366, -40), (376, 200), (362, 340), (420, 414), (560, 420), (760, 424), (900, 420), (968, 404), (1000, 330), (1012, 250), (MID, 240), (MID, -40)]     # the high ground with the volcano and Magma's big tent
VOLCANO = ((662, 170, 176, 62), (662, 86, 100, 34))      # its steps, lowest first
CRATER = (662, 82, 70, 18)
WEST_ROCKS = [(110, -40), (130, 180), (160, 420), (190, 600), (232, 740), (200, 836), (-40, 836), (-40, -40)]
CAVE_ROCKS = [(340, 960), (420, 930), (520, 944), (552, 1000), (520, 1044), (400, 1050), (336, 1020)]
LAVA_RIVER = [(684, 90), (708, 140), (742, 210), (770, 280), (790, 350), (800, 420), (806, 500), (812, 560)]
HOT_TUB = (820, 588, 64, 46)
STEPS = 640
STREAM = [(1340, -20), (1322, 130), (1296, 230), (1310, 290), (1360, 312), (1470, 306)]
SHORE = [(1424, -40), (1412, 200), (1404, 300), (1384, 420), (1424, 540), (1500, 610), (1580, 680), (1640, 760), (1664, 870), (1650, 1000), (1676, 1100), (1650, 1180), (1700, 1226), (1784, 1262), (1802, 1340),
         (1720, 1404), (1610, 1440), (1530, 1520), (1440, 1610), (1350, 1800), (1950, 1800), (1950, -40)]
ISLETS = [(1560, 200, 60, 26), (1790, 120, 70, 30), (1690, 1610, 72, 30)]
POND = [(1120, 1500), (1170, 1458), (1270, 1450), (1340, 1482), (1346, 1534), (1270, 1570), (1170, 1562)]
SAND_BAY = [(1380, 1500), (1430, 1400), (1560, 1380), (1660, 1400), (1580, 1500), (1440, 1640), (1370, 1600)]
NEW_SEA = (1470, 1500, 40, 17)
DECKS = [(1410, 350, 1812, 560), (1330, 396, 1430, 462), (1660, 550, 1712, 690)]      # the boards over the water: the big one, the way on, the jetty
JETTY = (1630, 926, 1790, 970)
GLADE, YARD, LOST = (730, 1430, 166, 78), (1150, 226, 88, 56), (450, 1440, 66, 40)
CITY_ROAD = [(MID, AVENUE - 10), (1072, 1370), (1010, 1500), (860, 1580), (640, 1600), (460, 1610), (356, 1660), (CITY_X, 1790)]
WAYS = (([(STEPS, 500), (STEPS, 810)], 62),
        ([(860, 850), (700, 826), (560, 846), (400, 836), (320, 760), (300, 560), (292, 300), (264, 130), (SPACE_X, -30)], 62),
        ([(690, 830), (742, 960), (736, 1100), (720, AVENUE)], 54),
        ([(1260, 850), (1400, 838), (1500, 850), (1590, 900), (1650, 948)], 62),
        ([(1244, 850), (1244, 600), (1276, 470), (1360, 430)], 58),
        ([(1400, 838), (1404, 980), (1452, 1100), (1440, 1230), (1330, 1310), (1190, 1310), (1080, 1320)], 56),
        ([(1450, 1130), (1520, 1166), (1570, 1172)], 44),
        ([(1440, 1220), (1560, 1300), (1700, 1346)], 48),
        ([(1500, 1262), (1470, 1380), (1450, 1440)], 48),
        ([(MID, 450), (1140, 450), (1160, 380), (1150, 250)], 46),
        ([(760, AVENUE), (750, 1360)], 48), ([(750, 1480), (780, 1580)], 48),
        ([(450, AVENUE), (446, 1420)], 44),
        ([(1050, 1420), (1130, 1430), (1210, 1420)], 44),
        ([(-30, HUB_ROAD), (130, HUB_ROAD), (212, HUB_ROAD + 6), (GATE_X, HUB_ROAD + 50), (GATE_X, AVENUE)], 100),
        (CITY_ROAD, 84))


@contextmanager
def red_rock():
    """The rock kit in the canyon's colours: the two sheets are laid out alike."""
    grey = rocks.CLIFFS
    rocks.CLIFFS = CANYON
    rocks._art.clear()
    yield
    rocks.CLIFFS = grey
    rocks._art.clear()


def lava_tile():
    im = things("133_frames_lava")[3].crop((24, 24, 298, 150))
    one = im.resize((68, 32), Image.BOX)
    out = Image.new("RGBA", (136, 64))
    for x, part in ((0, one), (68, flip(one))):
        out.paste(part, (x, 0))
        out.paste(part.transpose(Image.FLIP_TOP_BOTTOM), (x, 32))
    return out.convert("RGB").convert("RGBA")


def opening(im, least=90):
    """The dark way in of a tent or a cave, lit from inside."""
    px = np.asarray(im).astype(int)
    dark = (px[:, :, 3] > 200) & (px[:, :, :3].max(axis=2) < 34)
    core = dark & shift(dark, 3, 0) & shift(dark, -3, 0) & shift(dark, 0, 3) & shift(dark, 0, -3)
    ys, xs = np.nonzero(core)
    out = np.zeros(px.shape, dtype=np.uint8)
    if not len(ys):
        return Image.fromarray(out)
    middle = np.argmin((xs - im.width / 2) ** 2 + (ys - im.height * 0.72) ** 2)     # the way in, and not every other dark thing on it
    whole = np.zeros(core.shape, dtype=bool)
    whole[ys[middle], xs[middle]] = True
    size = 0
    while whole.sum() > size:
        size = whole.sum()
        whole |= (shift(whole, 1, 0) | shift(whole, -1, 0) | shift(whole, 0, 1) | shift(whole, 0, -1)) & core
    for _ in range(4):
        whole |= (shift(whole, 1, 0) | shift(whole, -1, 0) | shift(whole, 0, 1) | shift(whole, 0, -1)) & dark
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
    out = np.zeros(px.shape, dtype=np.uint8)
    k = np.clip(px[:, :, :3].mean(axis=2) / 210, 0.45, 1)[:, :, None]
    out[:, :, :3] = np.clip(px[:, :, :3] * 0.45 + np.array(CANVAS_GLOW[0]) * 0.6 * k, 0, 255)
    out[:, :, 3] = 255 * cloth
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


def dimmer(im, share):
    im = im.copy()
    im.putalpha(im.getchannel("A").point(lambda a: round(a * share)))
    return im


def standing(t, im, cx, base, glow=None, target=None, size=(26, 14), depth=None):
    """A tent or a hut with its shadow and the room it needs."""
    t.ground.alpha_composite(Image.new("RGBA", (im.width - 6, 8), (40, 32, 64, 80)), (round(cx - im.width / 2) + 5, base - 4))
    t.build(im, cx, base, depth=depth or round(im.height * 0.5), inset=4, glow=glow or opening(im))
    t.take(cx - im.width / 2 - 6, base - im.height - 2, cx + im.width / 2 + 6, base + 14)
    if target:
        t.door(target, cx, base - 4, "below", size)


def lantern(t, x, base):
    """The camp's lamp: a wooden post with a little roof."""
    im = drawn(LANTERNS, 3, 18)
    px = np.asarray(im).astype(int)
    glass = (px[:, :, 3] > 200) & (px[:, :, 0] > 225) & (px[:, :, 1] > 190)
    glow = np.zeros(px.shape, dtype=np.uint8)
    glow[glass] = (255, 236, 160, 255)
    t.build(im, x, base, depth=9, inset=4, glow=Image.fromarray(glow))
    t.take(x - 11, base - 14, x + 11, base + 4)
    t.light(x, base - 16, 2.2, 0.66)


def brazier(t, x, base):
    im = drawn(RED, 5, 20)
    t.build(im, x, base, depth=11, inset=2, glow=burning(im))
    t.take(x - 12, base - 16, x + 12, base + 4)
    t.light(x, base - 22, 2.2, 0.66)


def pot(t, x, base, wide=54):
    im = drawn(THINGS, 9, wide)
    t.build(im, x, base, depth=26, inset=4, glow=burning(im))
    t.take(x - wide / 2 - 4, base - 34, x + wide / 2 + 4, base + 6)
    t.light(x, base - 12, 2.6, 0.7)


def prop(t, sheet, n, wide, x, base, depth=None):
    im = drawn(sheet, n, wide)
    t.thing(im, x, base, depth=depth or max(8, round(im.height * 0.42)))


# -- the ground ----------------------------------------------------------------------------------------
def camp():
    t = City("EX_Camp", W // 16, H // 16, seed=17)
    t.start()
    t.spawn, t.open = (330, AVENUE), []
    w = t.where
    ys, xs = np.indices((H, W))
    coarse = noise(t, 46, 5)
    lake = isl.blob(t, SHORE, coarse, 9, 0.3) | isl.blob(t, POND, coarse, 7, 0.24)
    for x, y, a, b in ISLETS:
        lake &= ~isl.blob(t, [(x + a * math.cos(k), y + b * math.sin(k)) for k in np.linspace(0, 6.28, 20)], coarse, 5, 0.25)
    lake |= t.drawing(("line", STREAM, 66)) | blob(t, *NEW_SEA, 2)
    land = ~lake
    w.update(land=land)
    isl.sea(t)
    t.fill("grass", 0, 0, W, H, picture_of(land))
    bank = land & (isl.away(lake, 16) < 11 + noise(t, 20, 9) * 3) | land & isl.blob(t, SAND_BAY, coarse, 9, 0.3)
    paint(t, bank, SAND, rim=(188, 154, 92, 255), light=(242, 220, 162, 255))
    red = land & (xs < MID) & (ys < AVENUE) & ~((xs < GATE_X) & (ys > HUB_ROAD))
    cover(t, red, EARTH)
    high = isl.blob(t, BACK_ROCKS + [(MID, -40)], coarse, 8, 0.16) & (xs < MID) | isl.blob(t, WEST_ROCKS, coarse, 8, 0.16) | isl.blob(t, CAVE_ROCKS, coarse, 7, 0.2)
    lava = lava_pool(t)
    with red_rock():
        face = rocks.raise_rock(t, high, CLIFF)
        cone = np.zeros((H, W), dtype=bool)
        for k, step in enumerate(VOLCANO):
            top = blob(t, *step, 11 + k)
            cone |= top
            face |= rocks.raise_rock(t, top, STEP)
        foot = max(np.nonzero(face[:700, STEPS])[0]) + 4
        t.open.append(rocks.steps_up(t, STEPS, foot, 156))
        t.take(STEPS - 78, foot - CLIFF - 40, STEPS + 78, foot + 40)
    t.face = face
    molten(t, lava)
    ways = [("line", points, wide) for points, wide in WAYS]
    way = ellipse(t, *PLAZA) | t.drawing(("box", MID - HALF_WAY, NORTH_END, MID + HALF_WAY, AVENUE), ("box", GATE_X - 30, AVENUE - HALF_WAY, MID, AVENUE + HALF_WAY), ("round", MID - HALF_WAY, AVENUE - HALF_WAY, MID + HALF_WAY, AVENUE + HALF_WAY), *ways)
    for spot in (GLADE, YARD, LOST):
        way |= blob(t, *spot, 5)
    rock = high | t.face | cone
    way = rough(picture_of(way), noise(t, 13, 3), 4, 0.16) & land & ~rock
    paint(t, way, SAND, rim=(172, 128, 78, 255), light=(246, 224, 168, 255))
    chalk(t)
    moon_dust(t, coarse)
    t.lake, t.high, t.cone, t.way, t.red = lake, high, cone, way, red
    t.hard_later = way
    green = land & ~red & ~way & ~rock & ~lava
    t.grass = green & ~bank
    t.phone = {"land": land, "red": red, "rock": high | cone, "face": t.face, "way": way, "lava": lava, "lake": lake, "sand": bank & ~way}
    t.take(MID - HALF_WAY - 12, NORTH_END, MID + HALF_WAY + 12, AVENUE + HALF_WAY)
    t.take(GATE_X, AVENUE - HALF_WAY - 10, MID, AVENUE + HALF_WAY + 10)
    t.take(STEPS - 40, 500, STEPS + 40, 840)
    boards(t)
    middle(t)
    magma(t)
    rocket_yard(t)
    aqua(t)
    lighthouse(t)
    bay(t)
    scouts(t)
    pond(t)
    lost(t)
    ends(t)
    gate(t)
    dressing(t)
    woods(t)
    walls(t)
    marks(t)
    t.person("MR.DEBUG", 280, 1296)
    return t


def near(mask, reach):
    """Everything within about `reach` of the mask."""
    small = picture_of(mask).resize((W // 8, H // 8), Image.BOX).point(lambda v: 255 * (v > 20))
    return np.asarray(small.filter(ImageFilter.MaxFilter(2 * round(reach / 8) + 1)).resize((W, H), Image.NEAREST)) > 0


def lava_pool(t):
    return blob(t, *HOT_TUB, 4) | t.drawing(("line", curve(LAVA_RIVER), 42)) | blob(t, *CRATER, 6)


def grey(c):
    """Any colour as the moon would have it: its own light, a little blue."""
    light = 0.36 * c[0] + 0.5 * c[1] + 0.14 * c[2]
    return light * 0.92 + 8, light * 0.92 + 6, light * 0.98 + 24


def moon_dust(t, coarse):
    """Towards the road to Space the red goes out of everything, a patch at a time."""
    ys, xs = np.indices((H, W))
    dust = (xs < 364) & (ys < 190 + coarse * 70 + noise(t, 15, 21) * 40)
    px, dull = np.array(t.ground), np.array(recolour(t.ground, grey))
    px[dust] = dull[dust]
    t.ground = Image.fromarray(px)
    t.moon = dust


def molten(t, lava):
    """Lava runs from the crater over the edge of the rocks and stands in a pool of black stones."""
    pat = np.array(t.pattern(lava_tile(), t.w, t.h))
    px = np.array(t.ground)
    px[lava] = pat[lava]
    for m, c in ((rocks.edge_of(lava, 3), LAVA_RIM[1]), (rocks.edge_of(lava), LAVA_RIM[0])):
        px[m] = c
    t.ground = Image.fromarray(px)
    ys, xs = np.nonzero(rocks.edge_of(lava))
    last = []
    edge = BACK_ROCKS[5][1]
    for x, y in sorted(zip(xs.tolist(), ys.tolist()), key=lambda p: p[1]):
        if y > 116 and not edge - 4 < y < edge + CLIFF - 12 and all((x - a) ** 2 + ((y - b) * 1.3) ** 2 > 24 ** 2 for a, b in last):
            last.append((x, y))
            im = drawn("99_rocks", 1 if (x + y) % 3 else 2, 32 if (x + y) % 3 else 36)
            dark = recolour(im, lambda c: (c[0] * 0.66, c[1] * 0.58, c[2] * 0.62))
            t.ground.alpha_composite(dark, (x - 16, y - 16))
    now, glow = np.array(t.ground), np.zeros(px.shape, dtype=np.uint8)
    bare = lava & (now == px).all(axis=2)       # what the stones leave of it
    glow[bare] = px[bare]
    t.glow_ground.alpha_composite(Image.fromarray(glow))
    x, y, a, b = HOT_TUB
    t.solid(x - a - 12, 520, 2 * a + 24, y + b + 14 - 520)
    t.solid(752, 260, 68, 170)
    t.take(744, 250, 900, y + b + 18)
    for x, y, scale in ((662, 82, 4.2), (760, 260, 2.4), (x, y, 3.4)):
        t.light(x, y, scale, 0.5)


def chalk(t):
    """One line, drawn by somebody walking backwards with a stick of chalk, round the corner and all."""
    d = ImageDraw.Draw(t.ground)
    corner = [(MID - 110 + 110 * math.cos(k), AVENUE - 110 + 110 * math.sin(k)) for k in np.linspace(0, math.pi / 2, 12)]
    points = [(MID, NORTH_END + 24)] + corner + [(GATE_X + 4, AVENUE)]
    n = 0
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        long = math.hypot(x1 - x0, y1 - y0)
        for k in range(0, round(long), 3):
            n += 1
            wave = 1.4 * math.sin(n / 19) + 0.8 * math.sin(n / 6.3)
            dx, dy = (x1 - x0) / long, (y1 - y0) / long
            x, y = round(x0 + dx * k - dy * wave), round(y0 + dy * k + dx * wave)
            if n % 23 != 7:
                d.rectangle((x - 2, y - 2, x + 1, y + 1), fill=CHALK)
            if n % 5 == 0:
                t.ground.putpixel((x + round(dy * 4), y + round(dx * 4)), (246, 238, 214, 255))


# -- wood over the water ---------------------------------------------------------------------------------
def boards(t):
    """Decks on posts: planks, a front edge, and rope along the sides."""
    plank = drawn("95_paths", 10, 96).crop((6, 1, 90, 34))
    t.deck = np.zeros((H, W), dtype=bool)
    d = ImageDraw.Draw(t.ground)
    for x0, y0, x1, y1 in DECKS + [JETTY]:
        t.deck[y0:y1, x0:x1] = True
        for x in list(range(x0 + 8, x1 - 8, 48)) + [x1 - 10]:
            d.rectangle((x - 5, y1 - 4, x + 5, y1 + 22), fill=(122, 76, 48, 255), outline=INK)
            d.line((x - 2, y1 + 8, x - 2, y1 + 21), fill=(166, 110, 68, 255))
            t.ground.alpha_composite(Image.new("RGBA", (18, 4), (190, 236, 246, 200)), (x - 9, y1 + 20))
    pat = np.array(t.pattern(plank, W, H))
    px = np.array(t.ground)
    px[t.deck] = pat[t.deck]
    front = shift(t.deck, 0, 9) & ~t.deck
    px[front] = (150, 94, 56, 255)
    px[shift(t.deck, 0, 9) & ~shift(t.deck, 0, 8)] = INK
    px[shift(t.deck, 0, 1) & ~t.deck] = (98, 58, 40, 255)
    px[rocks.edge_of(t.deck)] = INK
    t.ground = Image.fromarray(px)
    x0, y0, x1, y1 = DECKS[0]
    rope(t, x0 + 60, x1, y0 + 14)
    rope(t, x0 + 10, 1656, y1 + 2)
    rope(t, 1716, x1, y1 + 2)
    for y in range(y0 + 50, y1 - 8, 44):
        post(t, x1 - 4, y)
    rope(t, JETTY[0] + 60, JETTY[2], JETTY[1] + 12)
    t.take(1310, 330, 1830, 580)
    t.take(1644, 540, 1730, 710)
    t.take(1610, 900, 1804, 1000)


def rope(t, x0, x1, base):
    im = drawn(FENCES, 21, 62)
    n = max(1, round((x1 - x0 - 62) / 51)) + 1       # each piece's last post is the next one's first
    step = (x1 - x0 - 62) / (n - 1)
    for k in range(n):
        t.build(im, x0 + 31 + round(step * k), base, depth=9, inset=0)


def post(t, x, base):
    im = drawn(FENCES, 21, 62).crop((0, 0, 11, 20))
    t.build(im, x, base, depth=9, inset=0)


# -- the middle ------------------------------------------------------------------------------------------
def middle(t):
    """The fire everybody shares, the stall on the line, and the tent nobody owns up to."""
    cx, cy, _, _ = PLAZA
    fire = drawn(CAMP, 8, 62)
    stones = drawn("99_rocks", 1, 17)
    ring = [(cx + 44 * math.cos(k), cy + 6 + 27 * math.sin(k)) for k in np.linspace(0, 2 * math.pi, 15)[:-1]]
    t.ground.paste((96, 66, 52, 255), (cx - 44, cy - 21), t.rounded(88, 54, 26))
    for x, y in sorted(ring, key=lambda p: p[1]):
        t.ground.alpha_composite(stones, (round(x - 8), round(y - 8)))
    t.build(fire, cx, cy + 20, depth=30, inset=0, glow=burning(fire))
    t.solid(cx - 50, cy - 18, 100, 42)
    t.light(cx, cy, 5.0, 0.95)
    t.take(cx - 60, cy - 60, cx + 60, cy + 44)
    for side in (-1, 1):
        for dx, dy in ((84, -26), (92, 34)):
            t.thing(town_prop("log"), cx + side * dx, cy + dy, depth=10)
        t.thing(drawn(LANTERNS, 9 if side < 0 else 12, 52), cx + side * 150, cy + 26, depth=15)
        lantern(t, cx + side * 190, cy - 84)
        lantern(t, cx + side * 190, cy + 104)
    stall = stall_on_the_line()
    glow = night_glow("278_ex_stalls", "298_night_ex_stalls", 1, stall.size)
    t.build(stall, MID, 680, depth=30, inset=2, glow=glow)
    t.take(MID - 60, 600, MID + 60, 692)
    t.light(MID, 660, 1.8, 0.6)
    tent = drawn(CAMP, 3, 108)
    standing(t, tent, MID, 410)
    t.read("Black_Tent", "A black tent, exactly on the line. Both sides say it belongs to the other side. Somebody inside is doing sums.", MID, 412, 60)


def stall_on_the_line():
    """Half of its roof is red and half of it's blue, and it was the only way anybody would agree to it."""
    red, blue = (drawn("98_market", n, 92) for n in (6, 2))
    out = red.copy()
    half = red.width // 2
    roof = round(red.height * 0.47)
    out.paste(blue.crop((half, 0, blue.width, roof)), (half, 0))
    return out


# -- the two halves --------------------------------------------------------------------------------------
def magma(t):
    standing(t, drawn(CAMP, 4, 170), 474, 356, target="EX_Camp_Magma_Tent", size=(40, 14))
    for x in (582, 720):
        brazier(t, x, 380)
    standing(t, drawn(RED, 1, 150), 898, 366)
    t.read("Volcano", "Team Magma's volcano. It's asleep. Somebody's left it a blanket and a \"SHH\" sign.", 650, 298, 90)
    boiler = drawn(RED, 4, 84)
    standing(t, boiler, 942, 560, glow=Image.new("RGBA", boiler.size))
    t.thing(drawn(THINGS, 4, 66), 910, 706, depth=30)
    for x, base_y in ((408, 640), (512, 700), (408, 750)):
        standing(t, drawn(CAMP, 1, 84), x, base_y)
    pot(t, 620, 950)
    t.read("Saucepan", "A saucepan of beans. \"PROPERTY OF MAXIE\", it says on the handle. Under that, in blue, \"IS IT?\"", 620, 952, 60)
    for x in (560, 680):
        t.thing(drawn(LANTERNS, 9, 42), x, 926, depth=12)
    standing(t, drawn(THINGS, 6, 104), 880, 1130)
    prop(t, RED, 7, 26, 950, 1128, 12)
    for x, base_y in ((612, 1096), (656, 1108)):
        prop(t, THINGS, 7, 26, x, base_y, 9)
    prop(t, THINGS, 10, 58, 830, 960, 16)
    prop(t, THINGS, 1, 54, 740, 716, 22)
    x, foot = 440, 1142
    standing(t, drawn(CAMP, 6, 124), x, foot)
    t.read("Red_Cave", "Team Magma's secret hideout. It's a broom cupboard. There are two brooms, and a rota.", x, foot, 60)
    for x, base_y in ((590, 580), (690, 580), (590, 780), (350, 540), (350, 880), (786, 900), (700, 1100), (244, 640), (244, 400)):
        lantern(t, x, base_y)
    for x, base_y, n in ((458, 656, 4), (562, 714, 2)):
        prop(t, BAGS, n, 18, x, base_y, 8)
    x, y, _, b = HOT_TUB
    t.read("Hot_Tub", "Team Magma's hot tub. It's 900 degrees. There's a rubber duck in it. There was.", x, y + b + 18, 90)


def rocket_yard(t):
    """A clearing in the wood where nobody is meant to look. There's a path to it, with lamps."""
    x, y, _, _ = YARD
    desk = drawn(HIDEOUT, 4, 104)
    standing(t, desk, x, y - 10, glow=Image.new("RGBA", desk.size))
    prop(t, HIDEOUT, 17, 34, x + 70, y + 10, 16)
    prop(t, BAGS, 4, 24, x - 66, y + 10, 10)
    lantern(t, x + 66, y + 74)
    t.read("Boardroom", "A desk, in a wood. There's a bell on it, and a bowl of mints. This is what the nine percent pays for.", x, y - 8, 90)


def aqua(t):
    standing(t, drawn(CAMP, 5, 176), 1690, 500, target="EX_Camp_Aqua_Tent", size=(40, 14))
    standing(t, drawn(BLUE, 2, 156), 1500, 476)
    for x, base_y in ((1588, 520), (1790, 520), (1424, 540)):
        lantern(t, x, base_y)
    t.build(drawn(BLUE, 1, 130), 1300, 232, depth=54)
    t.take(1230, 150, 1370, 250)
    t.thing(drawn(THINGS, 5, 66), 1210 - 40, 706, depth=30)
    for x, base_y in ((1334, 640), (1440, 680), (1344, 764)):
        im = drawn(CAMP, 2, 84)
        standing(t, im, x, base_y, glow=dimmer(canvas(im), 0.5) if x == 1440 else None)
    t.light(1440, 660, 2.6, 0.6)
    t.read("Loud_Tent", "Somebody in there is trying to get to sleep by counting Mareep. Out loud. They've lost one, and they've gone back for it.", 1440, 682, 60)
    standing(t, recolour_store(), 1254, 1130)
    prop(t, BLUE, 9, 26, 1184, 1128, 12)
    t.build(drawn(BLUE, 12, 62), 1520, 990, depth=36, inset=3)
    t.take(1480, 940, 1560, 1000)
    t.read("Bath", "A bath, out in the open. \"ARCHIE'S\", it says on the side. Under that, in red, \"HALF ARCHIE'S\".", 1520, 990, 66)
    prop(t, THINGS, 2, 54, 1530, 790, 22)
    for x, base_y in ((1340, 1060), (1378, 1072)):
        prop(t, THINGS, 8, 26, x, base_y, 9)
    prop(t, THINGS, 10, 58, 1312, 960, 16)
    standing(t, drawn(CAMP, 7, 124), 1580, 1156)
    t.read("Blue_Cave", "Team Aqua's secret hideout. It leaks. They're thrilled.", 1580, 1156, 60)
    prop(t, BLUE, 8, 28, 1610, 870, 11)
    for x, base_y in ((1490, 800), (1450, 960), (1360, 960), (1390, 1200), (1330, 1366), (1530, 1236), (1640, 1290)):
        lantern(t, x, base_y)
    for x, base_y, n in ((1386, 654, 3), (1396, 778, 1)):
        prop(t, BAGS, n, 18, x, base_y, 8)
    prop(t, BLUE, 11, 40, 1770, 404, 16)
    t.boat(drawn(CAMP, 9, 140), 1804, 668)
    t.boat(drawn(LAKE, 5, 70), 1740, 1030, "Moored_2")
    t.boat(drawn(LAKE, 6, 66), 1800, 880, "Moored_3")
    t.read("Submarine", "Team Aqua's submarine. It's a pedalo. There's a bell on the handlebars.", 1686, 650, 44)


def lighthouse(t):
    """The stripes at the top are Magma's and the stripes at the bottom are Aqua's."""
    im = drawn(TOWERS, 1, 100)
    px = np.array(im)
    low = px[round(im.height * 0.5):]
    stripe = (low[..., 3] > 200) & (low[..., 0] > 150) & (low[..., 0] > low[..., 2] * 1.7)
    low[stripe] = np.stack([low[..., 2] * 0.8, low[..., 1] * 0.6 + 70, np.minimum(255, low[..., 0] * 1.02), low[..., 3]], axis=-1).astype("uint8")[stripe]
    glow = np.zeros_like(px)
    lamp = px[:round(im.height * 0.42)]
    glass = (lamp[..., 3] > 200) & (lamp[..., 2] > lamp[..., 0] + 40)
    glow[:len(lamp)][glass] = (255, 232, 140, 255)
    x, base = 1726, 1328
    standing(t, Image.fromarray(px), x, base, glow=Image.fromarray(glow))
    t.light(x, base - im.height * 0.72, 5.0, 0.9)
    t.read("Lighthouse", "A lighthouse. Magma painted the top half and Aqua painted the bottom half. They both say that theirs is the half that works.", x, base, 60)


def bay(t):
    """The beach, and the sea that Team Aqua has made so far."""
    x, y, a, b = NEW_SEA
    t.solid(x - a, y - b + 4, 2 * a, 2 * b - 8)
    t.take(x - a - 12, y - b - 12, x + a + 12, y + b + 12)
    t.read("New_Sea", "A hole with water in it. It's Team Aqua's new sea. They've been carrying it over in a bucket since March.", x, y + b, 70)
    for n, wide, u, base, depth in ((3, 50, 1546, 1436, 12), (5, 28, 1584, 1448, 16), (9, 46, 1404, 1480, 16)):
        prop(t, BEACH, n, wide, u, base, depth)
    lantern(t, 1504, 1440)


def scouts(t):
    """Twelve scouts and three tents."""
    x, y, _, _ = GLADE
    green = recolour(drawn(THINGS, 6, 96), lambda c: (c[0] * 0.44, c[0] * 0.62 + 20, c[2] * 0.7) if c[0] > c[1] * 1.9 and c[0] > 100 else c)
    for u, v in ((x - 100, y - 44), (x + 106, y - 44), (x - 146, y + 40)):
        standing(t, green, u, v)
    fire = drawn(CAMP, 8, 38)
    t.build(fire, x, y + 10, depth=16, inset=2, glow=burning(fire))
    t.take(x - 30, y - 30, x + 30, y + 20)
    t.light(x, y, 3.2, 0.8)
    for dx in (-56, 56):
        t.thing(town_prop("log"), x + dx, y + 4, depth=10)
    prop(t, THINGS, 10, 54, x + 142, y + 34, 16)
    lantern(t, x + 90, y + 76)
    t.read("Knots", "A table of knots, with their names. The last one's called \"HELP\".", x + 142, y + 36, 56)


def pond(t):
    """The quiet corner: lilies, a swan, and the first new land that Team Magma has made."""
    for n, wide, x, y in ((1, 38, 1160, 1530), (3, 38, 1310, 1510), (2, 34, 1236, 1556)):
        t.ground.alpha_composite(drawn(LILIES, n, wide), (x - wide // 2, y - 14))
    for n, x, y in ((4, 1112, 1530), (5, 1352, 1500), (4, 1330, 1572), (6, 1160, 1576)):
        prop(t, LILIES, n, 32, x, y, 8)
    t.boat(drawn(LILIES, 10, 66), 1276, 1536, "Moored_4")
    x, y = 1206, 1500
    heap = blob(t, x, y, 32, 14, 3)
    cover(t, heap, EARTH)
    px = np.array(t.ground)
    px[rocks.edge_of(heap)] = (110, 52, 40, 255)
    t.ground = Image.fromarray(px)
    t.thing(drawn(THINGS, 11, 34), x, y + 2, depth=6)
    t.read("New_Land", "A heap of earth in a pond, with a red flag on it. It's Team Magma's new land. So far, it's got room for one foot.", x, 1438, 90)
    lantern(t, 1120, 1408)


def lost(t):
    x, y, _, _ = LOST
    t.thing(drawn("48_palms", 7, 96), x - 8, y - 22, depth=26)
    t.read("Big_Bush", "A bush. It's a really big one. You can see how it happened.", x - 8, y - 20, 80)
    lantern(t, x + 54, y + 22)


def ends(t):
    """The last stretch of the roads to the neighbours: something of theirs has already blown over."""
    for x, y, n, wide in ((196, 60, 1, 56), (324, 80, 1, 60), (334, 190, 2, 44), (190, 160, 2, 44)):
        im = recolour(drawn(CANYON, 11 if n == 1 else 16, wide), grey)
        standing(t, im, x, y, glow=Image.new("RGBA", im.size), depth=im.height - 8)
    t.read("Moon_Dust", "Moon dust. It gets blown over from next door. Team Magma has counted it, and they say that it's land.", 324, 82, 60)
    lantern(t, 212, 230)
    big, small = drawn(BLOSSOM, 1, 92), drawn(BLOSSOM, 5, 60)
    for x, y, im in ((240, 1600, big), (270, 1700, big), (424, 1700, big), (516, 1690, small), (400, 1550, small), (590, 1664, small), (180, 1680, small)):
        t.thing(im, x, y, depth=14)
        t.take(x - im.width / 2, y - im.height, x + im.width / 2, y + 6)
    d = ImageDraw.Draw(t.ground)
    for _ in range(420):
        x, y = t.rng.randint(180, 640), t.rng.randint(1500, H - 4)
        if t.rng.random() < (y - 1470) / (H - 1470):
            d.rectangle((x, y, x + 1, y + (x % 2)), fill=PETALS[(x + y) % 2])
    stone_lantern(t, 398, 1640)
    t.read("First_Blossom", "The first cherry tree. It's got two labels on it. One's red and one's blue, and they both say \"NOT OURS\".", 424, 1702, 60)
    t.door("EX_Space", SPACE_X, 8, "below", (96, 14))
    t.door("EX_City", CITY_X, H - 10, "above", (110, 14))


def gate(t):
    """The big gate to the plaza. The road comes in from the left and turns down through it."""
    im = drawn("18_gates", 2, 150)
    x0, y0, low = GATE_X - 75, GATE - im.height, round(im.height * 0.62)
    glow = night_glow("18_gates", "105_night_gates", 2, im.size)
    t.ground.alpha_composite(im.crop((0, low, im.width, im.height)), (x0, y0 + low))
    t.over.alpha_composite(im.crop((0, 0, im.width, low)), (x0, y0))
    t.glow_over.alpha_composite(glow.crop((0, 0, im.width, low)), (x0, y0))
    for side in (-1, 1):
        t.solid(GATE_X + side * 57 - 19, GATE - 44, 38, 40)
    t.thing(drawn(THINGS, 3, 66), GATE_X - 108, GATE - 4, depth=12)
    for x, y in ((40, HUB_ROAD - 54), (130, HUB_ROAD + 72)):
        lantern(t, x, y)
    t.take(x0, y0 - 6, x0 + 150, GATE + 8)
    t.door("EX_Hub", 8, HUB_ROAD, "right", (14, 92))


def dressing(t):
    """What goes along the line, on both sides of it alike: nobody would have it any other way."""
    edge = HALF_WAY + 22
    for side in (-1, 1):
        lantern(t, MID + side * edge, 604)
        lantern(t, MID + side * edge, 1160)
    for x in (560, 800):
        lantern(t, x, AVENUE - HALF_WAY - 8)
    for x in (380, 560, 1000):
        lantern(t, x, AVENUE + HALF_WAY + 26)
    for x, y in FLAGS:
        t.solid(x - 6, y - 8, 12, 10)
        t.take(x - 20, y - 40, x + 20, y + 4)
    pennants(t)
    washing(t)
    left_rocks(t)
    strips()
    flowers(t, (1160, 520, 1), (1320, 550, 3), (1120, 1110, 3), (1480, 900, 5), (1230, 1240, 5), (900, 1360, 1), (960, 1420, 3), (590, 1500, 5), (1110, 1590, 1), (560, 1380, 3), (1360, 1300, 1), (1600, 1230, 3))


def recolour_store():
    """The store tent with blue sides."""
    im = drawn(THINGS, 6, 104)
    return recolour(im, lambda c: (c[2] * 0.7, c[1] * 1.5 + 20, min(255, c[0] * 1.12)) if c[0] > c[1] * 2.2 and c[0] > 110 else c)


FLAGS = ((336, AVENUE - HALF_WAY - 6), (330, AVENUE + HALF_WAY + 30), (MID - 118, 1108), (MID + 84, 1108))      # where their poles stand; Living_Maps/EX_Camp.json has the flags
FLAG, BUBBLE = (44, 46), (34, 24)
FLAG_FOOT = 10          # so much of a flag's pole somebody can stand in front of


def strips():
    """The moving pictures that Living_Maps/EX_Camp.json puts in: a flag for each side, in two parts, and a bubble in the lava."""
    for colour, sheet in (("Red", "128_frames_flag_red"), ("Blue", "129_frames_flag_blue")):
        strip = Image.new("RGBA", (FLAG[0] * 4, FLAG[1]))
        for i in range(4):
            im = drawn(sheet, i + 1, 40)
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


def pennants(t):
    """Red flags on the red side, blue ones on the blue side, on one string they had to buy together."""
    cx, cy, _, _ = PLAZA
    d = ImageDraw.Draw(t.over)
    for x0, y0, x1, y1 in ((cx - 190, cy - 118, cx - 52, cy - 210), (cx + 52, cy - 210, cx + 190, cy - 118)):
        n = 12
        pts = [(x0 + (x1 - x0) * k / n, y0 + (y1 - y0) * k / n + 18 * (1 - (2 * k / n - 1) ** 2)) for k in range(n + 1)]
        d.line(pts, fill=INK, width=1)
        c = (222, 66, 58, 255) if x0 < cx else (62, 124, 222, 255)
        for k, (x, y) in enumerate(pts[1:-1]):
            d.polygon([(x - 4, y), (x + 4, y), (x, y + 9)], fill=c if k % 2 else (250, 240, 214, 255), outline=INK)


def washing(t):
    """One washing line across the chalk line. Each side keeps to its own half, but for one sock."""
    y, reach = 1026, 156
    d = ImageDraw.Draw(t.over)
    sag = lambda x: y + 11 * (1 - ((x - MID) / reach) ** 2)
    d.line([(x, sag(x)) for x in range(MID - reach, MID + reach + 1, 6)], fill=INK, width=1)
    red, blue = ((220, 66, 58, 255), (166, 40, 44, 255)), ((66, 128, 226, 255), (40, 84, 170, 255))
    for k, (dx, kind) in enumerate(((-132, "top"), (-106, "sock"), (-94, "sock"), (-70, "top"), (-40, "towel"), (40, "top"), (66, "towel"), (92, "sock"), (106, "sock"), (134, "top"))):
        x = MID + dx
        body, shade = red if dx < 0 or dx == 92 else blue
        hang(d, kind, x, round(sag(x)), body, shade)
    for side in (-1, 1):
        pole = Image.new("RGBA", (7, 46))
        p = ImageDraw.Draw(pole)
        p.rectangle((1, 2, 5, 45), fill=(176, 116, 68, 255), outline=INK)
        p.line((2, 4, 2, 43), fill=(214, 158, 104, 255))
        p.rectangle((0, 0, 6, 4), fill=(226, 176, 120, 255), outline=INK)
        t.build(pole, MID + side * reach, y + 44, depth=7, inset=1)
        t.take(MID + side * reach - 8, y - 4, MID + side * reach + 8, y + 48)
    t.read("Washing_Line", "A washing line. Red on the red side, blue on the blue side, and one red sock that's changed its mind.", MID - reach, y + 42, 50)


def hang(d, kind, x, y, body, shade):
    if kind == "towel":
        d.rectangle((x - 9, y, x + 9, y + 20), fill=body, outline=INK)
        for k in (4, 16):
            d.line((x - 8, y + k, x + 8, y + k), fill=(250, 244, 226, 255))
    elif kind == "sock":
        d.polygon([(x - 3, y), (x + 2, y), (x + 2, y + 8), (x + 6, y + 12), (x + 2, y + 14), (x - 3, y + 11)], fill=body, outline=INK)
    else:
        d.polygon([(x - 6, y), (x + 6, y), (x + 13, y + 6), (x + 10, y + 11), (x + 7, y + 8), (x + 7, y + 20), (x - 7, y + 20), (x - 7, y + 8), (x - 10, y + 11), (x - 13, y + 6)], fill=body, outline=INK)
        d.line((x - 6, y + 17, x + 6, y + 17), fill=shade)
        d.polygon([(x - 3, y + 1), (x + 3, y + 1), (x, y + 6)], fill=shade)


def left_rocks(t):
    """A wall of big loose rocks where the high ground on the left comes down, grey where the moon dust lies."""
    edge = lambda y: np.interp(y, [p[1] for p in WEST_ROCKS[:5]], [p[0] for p in WEST_ROCKS[:5]])
    for i, y in enumerate(range(70, 820, 38)):
        n, wide = ((2, 76), (16, 64), (11, 52), (2, 70), (3, 48), (16, 60))[i % 6]
        im = drawn(CANYON, n, wide)
        if y < 200:
            im = recolour(im, grey)
        x = round(edge(y)) - 10 + (i * 29) % 26
        t.ground.alpha_composite(Image.new("RGBA", (im.width - 6, 8), (40, 32, 64, 80)), (round(x - wide / 2) + 5, y - 4))
        t.build(im, x, y, over=False, depth=im.height - 8, inset=2)
        t.take(0, y - im.height, x + wide / 2, y + 4)


# where trees stand so thick that nobody gets through: whatever of these isn't close to a path
FORESTS = ([(-40, 1050), (190, 1050), (190, 1290), (560, 1290), (600, 1420), (560, 1560), (400, 1560), (300, 1590), (270, 1800), (-40, 1800)],
           [(300, 1050), (336, 1060), (380, 1150), (380, 1180), (300, 1180)],
           [(MID, -40), (1410, -40), (1400, 380), (1330, 380), (1240, 470), (1160, 400), (MID, 380)],
           [(400, 1800), (440, 1660), (860, 1630), (1060, 1540), (1110, 1600), (1340, 1610), (1330, 1800)],
           [(840, 1290), (990, 1290), (1000, 1450), (900, 1530), (890, 1400)],
           [(1110, 1130), (1370, 1150), (1390, 1220), (1310, 1270), (1110, 1270)],
           [(1200, 1350), (1420, 1350), (1410, 1420), (1370, 1440), (1240, 1410)])
PATHSIDE = 40


def woods(t):
    pines = ("pine", "pine_broad", "pine_tall", "pine_wide", "pine_short", "pine_slim")
    leafy = ("oak", "oak_dark", "round_dark", "round")
    whole = t.grass
    forest = t.drawing(*[("shape", points) for points in FORESTS]) & whole
    t.thicket = forest & ~near(t.way | t.deck, PATHSIDE)
    t.grass = forest
    for i, y in enumerate(range(40, 300, 34)):       # where the rocks stop and the wood begins
        t.tree(("pine_wide", "oak", "pine", "pine_broad")[i % 4], MID + 6 + i % 3 * 9, y)
        t.take(MID - 10, y - 30, MID + 34, y + 4)
    for _ in range(8):
        t.grow(pines + leafy[:2], 10, 1060, 1500, H + 30, 46, 36, 0.8, keep=18, loose=16, tall=42)
        t.grow(pines + leafy, MID, 20, 1420, 480, 46, 36, 0.8, keep=18, loose=16, tall=42)
    t.grass = whole
    for x, y, a, b in ISLETS:
        for dx, dy in ((-24, 4), (18, 10), (0, -8)):
            t.tree("pine_short" if dx else "pine_slim", x + dx, y + dy)
    for x, y in ((1170, 560), (1400, 560), (1500, 700), (1590, 780), (1200, 960), (1620, 1240), (1700, 1390), (1420, 1330), (600, 1540), (560, 1330), (960, 1560), (1100, 1640)):
        t.grow(leafy, x, y, x, y, 200, 200, 1.0, keep=20, loose=6, tall=50)


def walls(t):
    ys, xs = np.indices((H, W))
    plateau = t.high & (xs > 340) & (ys < 440)
    shut = t.lake & ~t.deck | t.high & ~plateau | t.face | t.thicket | t.cone
    shut |= plateau & (~shift(t.high, 0, -8) | (ys < 200))      # not over its edge, and not behind the volcano
    for x0, y0, x1, y1 in t.open:
        shut[round(y0) - 12:round(y1) + 4, round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)
    for x0, x1 in ((0, SPACE_X - 50), (SPACE_X + 50, W)):
        t.solid(x0, 0, x1 - x0, 16)
    for x0, x1 in ((0, CITY_X - 58), (CITY_X + 58, W)):
        t.solid(x0, H - 16, x1 - x0, 16)
    t.fishing.append(("Fish_Right", JETTY[2] - 10, (JETTY[1] + JETTY[3]) / 2, 20, 30))


def marks(t):
    for name, at in {"Gate": (GATE_X, 1216), "Welcome": (400, AVENUE), "Stall": (MID + 64, 672), "Stall_Front": (MID, 714), "Line": (MID, 1116), "Meet": (MID, 970), "Black_Tent_Front": (MID, 454),
                     "Archie": (1690, 532), "Maxie": (474, 388), "Red_Giver": (440, AVENUE - 34), "Blue_Giver": (440, AVENUE + 34),
                     "Boss_Giovanni": (MID, 486), "Boss_Archie": (MID + 46, 506), "Boss_Maxie": (MID - 46, 506), "Pan": (620, 976), "Tub": (1520, 1016), "Loud": (1440, 712)}.items():
        t.marker(name, *at)
    for name, at in PEOPLE.items():
        t.marker(name, *at)


# where everybody stands: r is Magma's half, b is Aqua's, l is along the line, s is the south, k are Team Rocket's places
PEOPLE = {"r1": (440, 1210), "r2": (590, 680), "r3": (560, 966), "r4": (802, 684), "r5": (640, 372), "r6": (780, 1100), "r7": (510, 800), "r8": (330, 440),
          "b1": (440, 1290), "b2": (1300, 440), "b3": (1590, 940), "b4": (1600, 514), "b5": (1500, 1140), "b6": (1290, 810), "b7": (1420, 920), "b8": (1686, 604),
          "l1": (1010, 562), "l2": (1110, 562), "l3": (930, 800), "l4": (1200, 890), "l5": (950, 920), "l6": (1160, 940), "l7": (1024, 1190), "l8": (1100, 1200), "l9": (880, 850), "l10": (1240, 760),
          "l11": (620, 1222), "l12": (740, 1284), "l13": (860, 1222), "l14": (960, 1284), "l15": (560, 1284),
          "s1": (650, 1470), "s2": (782, 1492), "s3": (690, 1500), "s4": (780, 1386), "s5": (480, 1448), "s6": (1200, 1424), "s7": (1650, 1360), "s8": (1540, 1476), "s9": (1010, 1420), "s10": (860, 1550), "s11": (700, 1620),
          "s12": (540, 1590), "s13": (360, 1600), "s14": (1360, 1240), "s15": (1160, 1290), "s16": (1600, 1334), "s16b": (1424, 1540),
          "k1": (1128, 308), "k2": (1190, 268), "k3": (1134, 340), "k4": (1144, 446), "fire": (MID + 70, 910), "tent": (930, 1010)}


MAPS = {"EX_Camp": camp, "EX_Camp_Aqua_Tent": aqua_tent, "EX_Camp_Magma_Tent": magma_tent}
