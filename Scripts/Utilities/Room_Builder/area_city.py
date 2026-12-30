"""The EX League's old city: straight streets of wooden houses that stand wall to wall, canals with red bridges between rows of cherry
trees, a pagoda on its terrace, a bamboo grove, a pond garden, a market and a small quay whose gate stands in the sea.

Everything hangs on one line (AXIS): pagoda, steps, the old cherry tree, the bridge, the market with its noodle bar.
"""
import math

import numpy as np
from PIL import ImageDraw

import map_southern_island as isl
import rocks
from city_kit import City, drawn, noise, picture_of, quay_wall, shift
from map_ex_hub import CONCRETE, INK, blob, ellipse, paint
from map_goldridge import cover, night_glow
from room_kit import Image
from rooms_city import restaurant, theatre
from town_kit import ch, recolour, soften

W, H = 1440, 1264
OLD, MORE, RED, GARDEN, BRIDGES = "22_old_city", "80_old_city_more", "80b_old_city_more", "81_garden", "83_red_bridges"
NIGHT = {OLD: "107_night_old_city", MORE: "119_night_old_city_more"}
LAMPS, STALLS, FOOD, NOODLES = "200_lamps", "278_ex_stalls", "98_market", "233b"
BLOSSOMS, LILIES, BOATS, INSIDE = "210_blossom_trees", "276_lilies", "220_boats_more", "82_old_city_inside"

GATE_X, AXIS, QUAY_X, EAST_X, CAMP_X = 150, 608, 1110, 1350, 1190      # the lines from north to south
NORTH, MIDDLE, BANK, SOUTH = (336, 392), (516, 578), (684, 746), (848, 900)     # the streets from west to east
AIR_ROAD = 1162
ROW_A, ROW_B, ROW_C = 512, 680, 988            # where the houses' feet stand
STREAM_X, CANAL_Y, WATER = 940, 797, 42
TERRACE = (446, 150, 770, 292)
PAGODA = (AXIS, 240, 100)
GATE = (GATE_X, 196)
TREE = (AXIS, 664)
MARKET = (466, 900, 750, 1120)
POND, ISLE = (318, 1000, 106, 50), (318, 1000, 38, 24)
QUAY = (888, 988, 1340, 1060)
JETTY = (1088, 1056, 1132, 1116)
SEA_GATE = (QUAY_X, 1226)
SHRINE, BENCH = (1096, 164), (1290, 232)
GROVE = (972, -20, 1460, 326)
COAST = [(1500, 330), (1436, 400), (1424, 520), (1428, 640), (1418, 720), (1416, 860), (1400, 930), (1352, 984), (1340, 1000), (1340, 1040), (888, 1040), (884, 1090),
         (850, 1160), (800, 1212), (640, 1236), (440, 1230), (240, 1240), (80, 1234), (-60, 1242)]
PAPER, PAPER_LIT = (222, 78, 64, 255), (255, 176, 116, 255)
STONE_RIM, STONE_LIGHT = (136, 118, 102, 255), (246, 236, 216, 255)
KERB, KERB_DARK = (222, 214, 204, 255), (104, 94, 100, 255)
WARM = lambda c: (c[0] * 0.56 + 110, c[1] * 0.56 + 98, c[2] * 0.52 + 80)
PAVING = recolour(soften(ch(24, 44, 26, 46, False), 0.62), WARM)
POST_TO_POST = 38       # along a bamboo fence
WOODS = ("round_dark", "round")
# a roof's own blue in other colours: how bright, and which way it leans
ROOFS = {"slate": (0.92, 0.94, 0.98), "umber": (1.16, 0.90, 0.74), "moss": (0.88, 1.02, 0.84), "plum": (1.04, 0.84, 0.92)}


def tiled(im, roof):
    """The same house under tiles of another colour."""
    px = np.array(im)
    c = px[:, :, :3].astype(float)
    blue = (c[:, :, 2] > c[:, :, 0] + 10) & (px[:, :, 3] > 0)
    blue[round(im.height * 0.6) if im.height > im.width * 0.6 else im.height:] = False
    grey = c.mean(axis=2)
    for k, by in enumerate(ROOFS[roof]):
        px[:, :, k][blue] = np.clip(grey[blue] * by, 0, 255)
    return Image.fromarray(px)


def panes(im):
    """The paper windows and lanterns of a building that has no night picture: the cream in the lower part of it."""
    px = np.asarray(im).astype(int)
    r, g, b, a = (px[:, :, i] for i in range(4))
    pale = (a > 200) & (r > 226) & (g > 200) & (b > 150) & (r > b + 14)
    pale[:round(im.height * 0.3)] = False
    out = np.zeros(px.shape, dtype=np.uint8)
    out[pale] = (255, 226, 142, 255)
    return Image.fromarray(out)


def paper_lantern(im, glow, x, y):
    """A little lantern that hangs from the eaves: 7 wide, 10 tall, its string at (x, y)."""
    d, g = ImageDraw.Draw(im), ImageDraw.Draw(glow)
    d.line((x, y, x, y + 2), fill=INK)
    d.ellipse((x - 3, y + 2, x + 3, y + 10), fill=PAPER, outline=INK)
    d.line((x - 1, y + 4, x - 1, y + 8), fill=(246, 150, 120, 255))
    g.ellipse((x - 2, y + 3, x + 2, y + 9), fill=PAPER_LIT)


def thin(im):
    """An outline of one pixel where the sheet's is two: the outermost dark ones go if there is more dark behind them."""
    px = np.array(im)
    there = px[:, :, 3] > 0
    dark = there & (px[:, :, :3].max(axis=2) < 90)
    edge = np.zeros_like(dark)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        edge |= dark & ~shift(there, dx, dy) & shift(dark, -dx, -dy)
    px[edge] = 0
    return Image.fromarray(px)


class OldCity(City):
    """Whatever stands is put up at the end, from the back to the front."""

    def later(self, base, put, *what, **more):
        self.queue.append((base, put, what, more))

    def raise_all(self):
        for _, put, what, more in sorted(self.queue, key=lambda q: q[0]):
            put(*what, **more)


def city():
    t = OldCity("EX_City", W // 16, H // 16, seed=23)
    t.start()
    t.spawn, t.open, t.queue = (GATE_X, 70), [], []
    lay_ground(t)
    terrace(t)
    way_in(t)
    houses(t)
    old_tree(t)
    canals(t)
    bamboo(t)
    garden(t)
    market(t)
    harbour(t)
    woods(t)
    t.raise_all()
    walls(t)
    ways_out(t)
    marks(t)
    t.lights = gathered(t.lights)
    t.person("MR.DEBUG", EAST_X + 8, 420)
    return t


def gathered(lights, near=84):
    """Lamps that stand close together share one light: a piece of the map can only take 15 of them."""
    groups = []
    for light in sorted(lights, key=lambda k: -k[2]):
        home = next((g for g in groups if math.hypot(g[0][0] - light[0], g[0][1] - light[1]) < near), None)
        home.append(light) if home else groups.append([light])
    return [(sum(k[0] for k in g) / len(g), sum(k[1] for k in g) / len(g), min(2.5, g[0][2] + 0.1 * (len(g) - 1)), min(0.8, g[0][3] + 0.05 * (len(g) - 1))) for g in groups]


# -- the ground ------------------------------------------------------------------------------------------
def lay_ground(t):
    quay = t.drawing(("box", *QUAY))
    sea = isl.blob(t, COAST + [(-60, H + 60), (W + 60, H + 60)], noise(t, 46, 5), 6, 0.14)
    sea = (sea | t.drawing(("box", QUAY[0], QUAY[3] + 1, QUAY[2], H))) & ~quay
    half = WATER // 2
    canal = t.drawing(("box", STREAM_X - half, 0, STREAM_X + half, CANAL_Y), ("box", 0, CANAL_Y - half, W, CANAL_Y + half)) & ~sea
    pond = blob(t, *POND, 12) & ~blob(t, *ISLE, 4)
    land = ~sea
    t.where.update(land=land)
    isl.sea(t)
    t.fill("grass", 0, 0, W, H, picture_of(land))
    moss = t.drawing(("box", *GROVE)) & land & ~canal
    t.fill("moss", 0, 0, W, H, picture_of(moss))
    beach = land & (isl.away(sea, 16) < 11 + noise(t, 20, 9) * 2) & ~quay & ~canal
    paint(t, beach, isl.SAND, rim=(188, 162, 112, 255), light=(240, 222, 172, 255))
    ways = [("box", x0, y0, x1, y1) for x0, y0, x1, y1 in (
        (GATE_X - 28, 0, GATE_X + 28, AIR_ROAD), (GATE_X - 28, *_across(NORTH, 1378)), (GATE_X - 28, *_across(MIDDLE, 1378)), (GATE_X - 28, *_across(BANK, 1378)),
        (GATE_X - 28, *_across(SOUTH, 1340)), (EAST_X - 28, NORTH[0], EAST_X + 28, BANK[1]), (AXIS - 32, 300, AXIS + 32, 540), (534, 540, 682, 720), (AXIS - 32, 740, AXIS + 32, 860),
        (CAMP_X - 40, 0, CAMP_X + 40, 350), (QUAY_X - 32, 740, QUAY_X + 32, 1000), (0, AIR_ROAD - 26, 750, AIR_ROAD + 26), (740, 1000, 900, 1044), (AXIS - 32, 1100, AXIS + 32, 1150),
        (GATE_X, 978, 220, 1022), (416, 978, 480, 1022), (SHRINE[0] - 52, 166, CAMP_X, 214), (CAMP_X, 230, BENCH[0] + 44, 276), (48, 520, GATE_X, 572))]
    ways.append(("box", *MARKET))
    stone = t.drawing(*ways) & land & ~canal & ~pond
    paint(t, stone | quay, PAVING, rim=STONE_RIM, light=STONE_LIGHT)
    t.face = quay_wall(t, quay, 14)
    water(t, canal | pond)
    t.canal, t.pond, t.sea, t.stone, t.beach, t.moss, t.quay = canal, pond, sea, stone, beach, moss, quay
    t.phone = {"land": land, "stone": stone | quay, "beach": beach, "moss": moss, "water": canal | pond}


def _across(street, x1):
    return street[0], x1, street[1]


def water(t, wet):
    """Canals and the pond: a stone kerb all round, and on the far side the wall that goes down to the water."""
    t.fill("pond", 0, 0, W, H, picture_of(wet))
    px = np.array(t.ground)
    brick = np.array(t.pattern(drawn(BRIDGES, 10, 80).crop((6, 12, 74, 21)), W, 9))
    for k in range(9):
        row = wet & ~shift(wet, 0, k + 1) & (shift(wet, 0, k) if k else wet)
        row[:10] = False                # the stream comes from beyond the edge
        ys, xs = np.nonzero(row)
        px[ys, xs] = brick[k, xs]
    line = wet & ~shift(wet, 0, 10) & shift(wet, 0, 9)
    line[:10] = False
    px[line] = (190, 228, 246, 255)
    sea = ~t.where["land"]
    dry = ~(sea | shift(sea, -5, 0) | shift(sea, 5, 0))
    for k in range(4, 0, -1):
        ring = (shift(wet, k, 0) | shift(wet, -k, 0) | shift(wet, 0, k) | shift(wet, 0, -k)) & ~wet & dry
        px[ring] = KERB if 1 < k < 4 else KERB_DARK
    t.ground = Image.fromarray(px)


# -- what stands -----------------------------------------------------------------------------------------
def house(t, sheet, n, wide, x, base, target=None, roof=None, lanterns=True, size=(18, 14), depth=None):
    im = drawn(sheet, n, wide, colours=36)
    glow = night_glow(sheet, NIGHT[sheet], n, im.size) if sheet in NIGHT else panes(im)
    if roof:
        im = tiled(im, roof)
    if lanterns:
        for side in (-1, 1):
            paper_lantern(im, glow, im.width // 2 + side * round(wide * 0.2), round(im.height * 0.56))

    def put():
        t.ground.alpha_composite(Image.new("RGBA", (im.width - 6, 5), (40, 32, 64, 80)), (round(x - im.width / 2) + 5, base - 2))
        t.build(im, x, base, depth=depth or round(im.height * 0.55), inset=1, glow=glow)
    t.later(base, put)
    t.light(x, base - 6, 2.0, 0.5)
    if target:
        t.door(target, x, base - 6, "below", size)


def prop(t, sheet, n, wide, x, base, depth=None, **more):
    im = drawn(sheet, n, wide)
    t.later(base, t.build, im, x, base, depth=depth or max(6, round(im.height * 0.42)), **more)


def lamp(t, x, base):
    """The stone lantern."""
    im = drawn(LAMPS, 4, 12)
    px = np.asarray(im).astype(int)
    glass = (px[:, :, 3] > 200) & (px[:, :, 0] > 215) & (px[:, :, 1] > 180) & (px[:, :, 0] > px[:, :, 2] + 20)
    glow = np.zeros(px.shape, dtype=np.uint8)
    glow[glass] = (255, 234, 156, 255)
    t.later(base, t.build, im, x, base, depth=7, inset=1, glow=Image.fromarray(glow))
    t.light(x, base - 14, 1.8, 0.55)


def cherry(t, x, base, wide=44):
    prop(t, BLOSSOMS, 1, wide, x, base, 8, inset=wide // 2 - 6)


def fence(t, x0, x1, base):
    """Bamboo, all the way from x0 to x1."""
    part = drawn(OLD, 9, 42)
    n = max(1, (x1 - x0 - 4) // POST_TO_POST)
    whole = Image.new("RGBA", (n * POST_TO_POST + 4, part.height))
    for k in range(n):
        whole.alpha_composite(part, (k * POST_TO_POST, 0))
    t.later(base, t.build, whole, (x0 + x1) / 2, base, depth=10, inset=0)


def table(t, x, base):
    """A low table to play at, one person on each side."""
    prop(t, LAMPS, 9, 30, x, base, 12)


# -- bridges ---------------------------------------------------------------------------------------------
def bridge_down(t, x, y=CANAL_Y, wide=66, tall=92):
    im = thin(drawn(BRIDGES, 3, wide, tall))
    x0, y0 = x - wide // 2, y - tall // 2
    t.ground.alpha_composite(im, (x0, y0))
    for side in (x0, x0 + wide - 11):
        t.solid(side, y0 + 4, 11, tall - 10)
    t.open.append((x0 + 11, y0 - 12, x0 + wide - 11, y0 + tall + 10))


def bridge_across(t, x, y, wide=72, tall=62, arched=False):
    """People go over it from left to right, behind its near railing."""
    im = thin(drawn(BRIDGES, 2 if arched else 1, wide, tall))
    x0, y0, rail = x - wide // 2, y - tall // 2, round(tall * 0.62)
    t.ground.alpha_composite(im, (x0, y0))
    t.over.alpha_composite(im.crop((0, rail, wide, tall)), (x0, y0 + rail))
    t.solid(x0, y0, wide, round(tall * 0.26))
    t.solid(x0, y0 + round(tall * 0.86), wide, round(tall * 0.12))
    t.open.append((x0 - 12, y0 + round(tall * 0.24), x0 + wide + 12, y0 + round(tall * 0.88)))


BY_BRIDGE = 66          # how far the first tree stands from the middle of a bridge


def canals(t):
    """The bridges, and the cherry trees in their rows on both banks."""
    for street in (NORTH, MIDDLE, BANK):
        bridge_across(t, STREAM_X, sum(street) // 2)
    for x in (GATE_X, AXIS, QUAY_X):
        bridge_down(t, x)
    for x0, x1 in ((GATE_X, AXIS), (AXIS, STREAM_X), (STREAM_X, QUAY_X), (QUAY_X, 1446), (-40, GATE_X)):
        first = 50 if x0 == STREAM_X else BY_BRIDGE
        n = (x1 - x0 - first - BY_BRIDGE) // 44
        for k in range(n + 1):
            x = x0 + first + (x1 - x0 - first - BY_BRIDGE) * k / max(1, n)
            cherry(t, round(x), CANAL_Y - WATER // 2 - 7)
            if x1 != STREAM_X or x < STREAM_X - 20:
                cherry(t, round(x), CANAL_Y + WATER // 2 + 25)
    for x in (GATE_X, AXIS, QUAY_X):
        for side in (-1, 1):
            lamp(t, x + side * 40, BANK[1] + 4)
            lamp(t, x + side * 40, SOUTH[0] + 4)
    for y0, y1 in ((60, 320), (NORTH[1] + 40, 505), (MIDDLE[1] + 46, 676)):
        for y in range(y0, y1, 46):
            cherry(t, STREAM_X - WATER // 2 - 20, y, 40)


# -- the places ------------------------------------------------------------------------------------------
def terrace(t):
    """The pagoda's own square of stone, two steps higher than everything else."""
    x0, y0, x1, y1 = TERRACE
    top = t.drawing(("box", x0, y0, x1, y1))
    paint(t, top, PAVING, rim=STONE_RIM, light=STONE_LIGHT)
    t.face |= quay_wall(t, top, 16)
    t.top = top
    steps = drawn("95_paths", 6, 68, 34)
    t.ground.alpha_composite(steps, (AXIS - 34, y1 - 8))
    for side in (AXIS - 34, AXIS + 24):
        t.solid(side, y1 - 6, 10, 28)
    t.open.append((AXIS - 24, y1 - 16, AXIS + 24, y1 + 40))
    house(t, OLD, 1, PAGODA[2], AXIS, PAGODA[1], lanterns=False, depth=48)
    t.read("Pagoda", "The pagoda has five floors. The stairs only go up to the fourth. The fifth is for the view, from outside.", AXIS, PAGODA[1], 44)
    for side in (-1, 1):
        lamp(t, AXIS + side * 44, y1 - 12)
        lamp(t, AXIS + side * 44, NORTH[0] - 2)
        prop(t, GARDEN, 10, 34, AXIS + side * 76, 236, 8)
        cherry(t, AXIS + side * 132, 222, 56)
        for k in range(3):
            prop(t, GARDEN, 15, 22, AXIS + side * (68 + k * 40), y1 + 32, 8)


def way_in(t):
    """The gate from the plaza, a lawn for picnics, and the little temple with its raked sand."""
    x, base = GATE
    im = drawn(MORE, 4, 108, colours=36)
    x0, y0, low = x - 54, base - im.height, round(im.height * 0.62)
    glow = night_glow(MORE, NIGHT[MORE], 4, im.size)
    for picture, at in ((im, t.ground), (glow, t.glow_ground)):
        at.alpha_composite(picture.crop((0, low, im.width, im.height)), (x0, y0 + low))
    for picture, at in ((im, t.over), (glow, t.glow_over)):
        at.alpha_composite(picture.crop((0, 0, im.width, low)), (x0, y0))
    for side in (-1, 1):
        t.solid(x + side * 40 - 14, base - 26, 28, 22)
        lamp(t, x + side * 66, base + 6)
    house(t, MORE, 5, 62, 74, 514, lanterns=False, depth=40)
    t.read("Temple", "You ring the bell. Somebody a long way off shouts \"IT'S OPEN\".", 74, 514, 34)
    sand = drawn(GARDEN, 19, 84)
    t.build(sand, 68, 624, depth=sand.height - 4, over=False)
    t.read("Raked_Sand", "Sand, raked into perfect circles. There's one footprint, right in the middle. It's yours. You don't know how.", 68, 624, 74)
    prop(t, GARDEN, 22, 22, 28, 516, 10)
    for x, y in ((258, 272), (358, 292)):
        mat = drawn(INSIDE, 2, 40)
        t.ground.alpha_composite(mat, (x - 20, y - mat.height // 2))
        prop(t, INSIDE, 16, 13, x, y + 4, 6)
    for x, y in ((258, 232), (308, 232), (358, 232), (408, 232)):
        cherry(t, x, y)


def houses(t):
    """The rows. Each turns its face to the street in front of it and its bamboo fence to the one behind."""
    wide = 86
    for x, sheet, n, roof in ((233, OLD, 2, None), (320, MORE, 1, None), (407, MORE, 6, "umber"), (775, OLD, 2, "umber"), (862, MORE, 3, None),
                              (1016, MORE, 6, None), (1102, OLD, 2, "slate"), (1188, MORE, 2, "plum"), (1274, OLD, 2, None)):
        house(t, sheet, n, wide, x, ROW_A, roof=roof, lanterns=n in (1, 2, 3) and sheet == OLD)
    house(t, RED, 2, 122, 514, ROW_A, "EX_City_Theatre", lanterns=False, size=(26, 14), depth=62)
    house(t, RED, 6, 88, 688, ROW_A, "EX_City_Restaurant", lanterns=False)
    for x, sheet, n, roof in ((233, RED, 1, None), (320, OLD, 2, "slate"), (407, MORE, 3, "umber"), (492, OLD, 2, None), (728, MORE, 2, None), (816, OLD, 2, "umber"),
                              (1016, MORE, 1, None), (1102, RED, 3, None), (1188, MORE, 6, "slate"), (1274, OLD, 2, "umber")):
        house(t, sheet, n, wide, x, ROW_B, roof=roof, lanterns=sheet == OLD)
    for x0, x1 in ((190, 574), (642, 900), (972, 1318)):
        fence(t, x0, x1, NORTH[1] + 34)
    for x0, x1 in ((190, 530), (686, 900), (972, 1318)):
        fence(t, x0, x1, MIDDLE[1] + 18)
    t.read("Tea_House", "\"TEA\", it says. Then \"NO COFFEE\". Then, smaller, \"PLEASE STOP ASKING HAROLD\".", 233, ROW_B, 40)
    t.read("Baths", "The baths. \"HOT\", \"HOTTER\" and \"PLEASE KNOCK\".", 1102, ROW_B, 40)
    t.read("Lantern_Maker", "Lanterns for every occasion. \"Birthday\", \"Festival\", \"Couldn't Find the Switch\".", 1188, ROW_B, 50)
    for x in (1058, 1232):
        table(t, x, 716)


def old_tree(t):
    """It was here before the theatre and the restaurant, so the street goes round it."""
    x, base = TREE
    bed = ellipse(t, x, base - 6, 34, 18)
    t.fill("grass", 0, 0, W, H, picture_of(bed))
    px = np.array(t.ground)
    for k in range(5, 0, -1):
        ring = (shift(bed, k, 0) | shift(bed, -k, 0) | shift(bed, 0, k) | shift(bed, 0, -k)) & ~bed
        px[ring] = KERB if 1 < k < 5 else KERB_DARK
    t.ground = Image.fromarray(px)
    t.later(base + 2, t.build, thin(drawn(BLOSSOMS, 1, 112)), x, base + 2, depth=20, inset=38)
    t.solid(x - 37, base - 24, 74, 36)
    t.read("Old_Tree", "The tree's 900 years old. There's a card stuck in it, right at the top. Nobody says whose.", x, base + 12, 60)


def bamboo(t):
    """One straight path through a wood so thick that it's always evening. A shrine on one side, a bench on the other."""
    house(t, RED, 5, 44, *SHRINE, lanterns=False, depth=30)
    t.read("Small_Shrine", "A very small shrine. Somebody's left a sandwich, and somebody else has left a note asking whose sandwich it is.", *SHRINE, 34)
    prop(t, NOODLES, 5, 28, *BENCH, 9)
    t.read("Bench", "A bench at the end of the path. It looks at some bamboo. The bamboo looks back.", *BENCH, 34)
    for x, y in ((SHRINE[0] - 34, SHRINE[1] + 2), (SHRINE[0] + 34, SHRINE[1] + 2), (CAMP_X - 48, 330), (CAMP_X + 48, 330)):
        lamp(t, x, y)
    clear = t.stone | t.drawing(("box", SHRINE[0] - 48, SHRINE[1] - 34, SHRINE[0] + 48, SHRINE[1] + 6), ("box", BENCH[0] - 24, BENCH[1] - 12, BENCH[0] + 24, BENCH[1] + 6))
    wood = t.moss & ~clear
    t.grove = wood
    canes = [recolour(soften(drawn(GARDEN, n, wide), 0.74), lambda c: (c[0] * 0.80, c[1] * 0.96, c[2] * 1.05 + 8)) for n, wide in ((8, 24), (7, 30))]
    for j, y in enumerate(range(8, 326, 14)):
        for x in range(GROVE[0] + 8 + (j % 2) * 10, W + 12, 20):
            u, v = x + t.rng.randint(-2, 2), y + t.rng.randint(-2, 2)
            if y > 90 or abs(u - CAMP_X) > 120:
                a, b = max(0, u - 11), min(W, u + 11)
                if wood[max(0, v - 5):v + 1, a:b].all() and wood[max(0, v - 20), a:b].all():
                    im = canes[bool((j + x // 20) % 3)]
                    t.later(v, t.build, im, u, v, depth=8, solid=False)


def garden(t):
    """A pond with an island in it, maples that have mixed up their seasons, and a hut for looking at both."""
    x, y, rx, _ = POND
    for side in (-1, 1):
        bridge_across(t, x + side * 72, y, 84, 58, True)
    t.open.append((x - 34, y - 14, x + 34, y + 16))
    prop(t, GARDEN, 10, 30, x, y - 12, 7, solid=False)
    for n, wide, u, v in ((2, 26, 266, 968), (3, 26, 372, 1036), (1, 24, 276, 1040), (3, 24, 366, 966)):
        t.ground.alpha_composite(drawn(LILIES, n, wide), (u - wide // 2, v - 8))
    for n, u, v in ((5, 214, 950), (6, 422, 950), (6, 214, 1072), (5, 422, 1072), (5, 258, 938), (6, 378, 938)):
        prop(t, GARDEN, n, 40, u, v, 8, inset=14)
    fence(t, 190, 452, 916)
    house(t, RED, 1, 84, x, 1126, lanterns=False, depth=44)
    fence(t, 190, x - 42, 1130)
    fence(t, x + 42, 452, 1130)
    t.read("Garden_Hut", "The hut's for looking at the pond in silence. Four people are inside, arguing about whose turn it is to be silent.", x, 1126, 40)


def noodle_bar(wide):
    """The bar's front under a roof like everybody else's."""
    front = drawn(NOODLES, 1, wide, colours=36)
    front = front.crop((0, round(front.height * 0.40), wide, front.height))
    roof = drawn(OLD, 2, wide + 4, colours=36)
    roof = tiled(roof.crop((0, 0, roof.width, round(roof.height * 0.54))), "umber")
    out = Image.new("RGBA", (roof.width, roof.height + front.height - 2))
    out.alpha_composite(front, (2, roof.height - 2))
    out.alpha_composite(roof)
    return out


def market(t):
    """Stalls in two rows with a noodle bar in the middle."""
    row = ((STALLS, 1, AXIS - 112, "Apples", "Toffee apples. \"One of them's an onion. Good luck.\""), (STALLS, 4, AXIS - 60, None, None),
           (STALLS, 5, AXIS + 60, "Goldfish", "A tank of goldfish. If you win one, you have to come and visit it."), (STALLS, 3, AXIS + 112, None, None),
           (FOOD, 6, AXIS - 112, None, None), (FOOD, 8, AXIS + 112, None, None))
    for i, (sheet, n, x, name, words) in enumerate(row):
        base = 952 if i < 4 else 1040
        prop(t, sheet, n, 46, x, base, 24)
        t.light(x, base - 12, 1.6, 0.45)
        if name:
            t.read(name, words, x, base, 40)
    bar = noodle_bar(92)
    t.later(1040, t.build, bar, AXIS, 1040, depth=42, inset=1, glow=panes(bar))
    t.light(AXIS, 1040, 2.6, 0.6)
    t.read("Noodle_Bar", "The noodle bar. There's one star on the door. It's a sticker. It was there when they moved in.", AXIS, 1040, 44)
    for x in (AXIS - 92, AXIS, AXIS + 92):
        table(t, x, 1100)


def harbour(t):
    """The quay, its boats, and the red gate that has stood in the sea since the day somebody read the plan upside down."""
    x0, y0, x1, y1 = JETTY
    deck = t.pattern(drawn("95_paths", 10, 60).crop((4, 1, 56, 22)), x1 - x0, y1 - y0)
    d = ImageDraw.Draw(t.ground)
    for y in range(y0 + 22, y1 + 1, 36):
        for x in (x0 + 2, x1 - 3):
            d.rectangle((x - 3, y - 2, x + 3, y + 12), fill=(122, 76, 48, 255), outline=INK)
    t.ground.paste(deck, (x0, y0))
    d.rectangle((x0, y1, x1 - 1, y1 + 5), fill=(150, 94, 56, 255), outline=INK)
    d.rectangle((x0, y0, x1 - 1, y1), outline=INK)
    t.jetty = t.drawing(("box", x0, y0 - 8, x1 - 1, y1))
    t.open.append((x0 + 2, y0 - 20, x1 - 2, y1 - 2))
    t.fishing.append(("Fish_Down", (x0 + x1) / 2, y1 - 8, x1 - x0 - 10, 20))
    x, base = SEA_GATE
    im = drawn(RED, 4, 108, colours=36)
    t.layer("Sea_Gate", -1).alpha_composite(im, (x - 54, base - im.height))
    feet = ImageDraw.Draw(t.extra["Sea_Gate"][1])
    for foot in (-37, -20, 20, 37):
        feet.arc((x + foot - 9, base - 5, x + foot + 9, base + 2), 10, 170, fill=(214, 244, 248, 255), width=1)
    t.extra["Sea_Gate"][2].alpha_composite(panes(im), (x - 54, base - im.height))
    t.light(x, base - 40, 2.6, 0.55)
    t.read("Sea_Gate", "A gate, in the sea. You could walk through it, if you were a fish. The fish go round.", (x0 + x1) / 2, y1 - 34, 40)
    for u, sheet, n, roof in ((936, OLD, 2, "slate"), (1023, RED, 3, None), (1197, OLD, 2, "umber")):
        house(t, sheet, n, 86, u, ROW_C, roof=roof, lanterns=sheet == OLD)
    prop(t, FOOD, 5, 46, 1290, ROW_C + 4, 24)
    t.light(1290, ROW_C - 8, 1.6, 0.45)
    t.read("Fish_Stall", "Fresh fish. It's so fresh that one of them's looking at the prices.", 1290, ROW_C + 4, 40)
    fence(t, 893, 1066, SOUTH[1] + 14)
    fence(t, 1154, 1330, SOUTH[1] + 14)
    for n, wide, u, v in ((1, 44, 958, 1126), (6, 24, 1016, 1112), (2, 54, 1212, 1128), (3, 50, 1310, 1130)):
        t.boat(drawn(BOATS, n, wide), u, v, "Moored_%d" % n)


def woods(t):
    """What closes the city in: old trees to the north, the west and along the beach."""
    t.wood = np.zeros((H, W), dtype=bool)
    for x0, y0, x1, y1, behind in ((0, 0, 112, 230, True), (188, 0, 900, 140, True), (188, 140, 438, 208, True), (778, 140, 900, 300, True), (0, 230, 112, 396, True),
                                   (0, 700, 112, 744, True), (0, 850, 112, 1126, True), (762, 912, 880, 990, True), (762, 1056, 876, 1130, True), (0, 1198, 780, 1206, False)):
        belt(t, x0, y0, x1, y1, behind)
    for x0, x1 in ((CAMP_X - 128, CAMP_X - 40), (CAMP_X + 44, CAMP_X + 134)):
        belt(t, x0, 0, x1, 60, True, ("pine", "pine_tall"))
    for y in range(372, 700, 46):
        cherry(t, 1398, y)
    for n, wide, x, y in ((2, 24, 1394, 760), (1, 18, 1380, 764), (3, 36, 1382, 912), (2, 24, 1362, 960)):
        prop(t, "99_rocks", n, wide, x, y)


def belt(t, x0, y0, x1, y1, behind, kinds=WOODS):
    t.wood |= t.drawing(("box", x0, y0, x1, y1))
    for j, y in enumerate(range(y0 + 14, y1 + 10, 22)):
        for i, x in enumerate(range(x0 + 14 + (j % 2) * 16, x1 - 8, 32)):
            if t.where["land"][min(H - 1, y), min(W - 1, x)] and not t.beach[min(H - 1, y), min(W - 1, x)]:
                t.tree(kinds[(i * 3 + j * 5) % 7 == 0], x, y, behind)


def ways_out(t):
    t.door("EX_Hub", GATE_X, 8, "below", (56, 14))
    t.door("EX_Camp", CAMP_X, 8, "below", (80, 14))
    t.door("EX_Airfield", 8, AIR_ROAD, "right", (14, 52))
    cover(t, t.stone & t.drawing(("box", 0, AIR_ROAD - 40, 40, AIR_ROAD + 40)), CONCRETE, rim=(150, 154, 164, 255))


def walls(t):
    ys, xs = np.indices((H, W))
    shut = t.sea & ~t.jetty | t.canal | t.pond | t.face | t.grove | t.wood
    shut |= t.top & ~shift(t.top, 0, -8) | t.top & (ys < PAGODA[1] - 40)
    shut |= rocks.edge_of(t.top, 6)
    shut |= t.beach | (xs > 1384) & (ys < 760) | (ys > AIR_ROAD + 28) & (xs < 890)
    shut &= ~t.drawing(("box", GATE_X - 28, 0, GATE_X + 28, 240))
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)


def marks(t):
    spots = [(228, 274), (288, 274), (328, 294), (388, 294), (128, 440), (74, 544),                    # picnic, avenue, temple
             (68, 652), (470, 550), (748, 550), (546, 700), (670, 700), (790, 562),                     # sand, round the tree
             (484, 262), (732, 262), (536, 196), (680, 196), (536, 270), (680, 270),                     # the terrace
             (1034, 710), (1082, 710), (1208, 710), (1256, 710), (1150, 540), (1366, 560),               # the tea row
             (1064, 194), (1128, 194), (1220, 96), (1262, 262), (1220, 170), (1160, 290),                # the bamboo
             (302, 1002), (336, 1002), (242, 1060), (384, 1066), (420, 1090), (240, 1160),                # the garden
             (AXIS - 86, 980), (AXIS + 86, 980), (AXIS - 66, 1010), (AXIS + 72, 1010), (AXIS, 920),       # the market
             (1030, 1038), (1166, 1010), (1190, 1038), (1300, 1034), (1110, 1096), (1228, 1038), (940, 1038), (1262, 1014), (420, 1160), (1366, 872)]
    for i, at in enumerate(spots, 1):
        t.marker("Spot_%d" % i, *at)
    sisters = {"Umeko": (AXIS - 116, 1094), "Sayo": (AXIS - 68, 1094), "Kikyo": (AXIS - 24, 1094), "Azami": (AXIS + 68, 1094), "Hagi": (AXIS + 116, 1094)}
    more = {"Gate": (GATE_X, 256), "Square": (AXIS, 700), "Restaurant": (688, 530), "Noodles": (AXIS, 1062), "Cook": (AXIS - 36, 1054), "Whisper": (AXIS, 698), "Quay": (QUAY_X, 1010),
            "Theatre": (514, 530), "Gate_Side": (198, 220), "Eevee": (704, 706), "Lamps": (880, 548), "Fish": (AXIS + 22, 944), "Early": (470, 706), "Boats": (984, 1038), "Raker": (118, 600)}
    for name, at in {**sisters, **more}.items():
        t.marker(name, *at)


MAPS = {"EX_City": city, "EX_City_Theatre": theatre, "EX_City_Restaurant": restaurant}
