"""The EX League's old city: a pagoda on its hill, a theatre and a restaurant round one enormous cherry tree, two canals with red
bridges, a bamboo wood, a garden with a pond, a night market and a harbour whose gate stands in the sea.
"""
import math

import numpy as np
from PIL import ImageDraw

import map_southern_island as isl
import rocks
from city_kit import City, drawn, noise, picture_of, quay_wall, shift
from drawn import things
from map_ex_hub import CONCRETE, INK, blob, ellipse, paint
from map_goldridge import DIRT, cover, night_glow
from map_silver_lake import rough
from room_kit import Image
from rooms_city import restaurant, theatre
from town_kit import recolour, soften

W, H = 1920, 1664
OLD, MORE, RED, GARDEN, BRIDGES = "22_old_city", "80_old_city_more", "80b_old_city_more", "81_garden", "83_red_bridges"
OLD_NIGHT, MORE_NIGHT = "107_night_old_city", "119_night_old_city_more"
LAMPS, STALLS, FOOD, NOODLES = "200_lamps", "278_ex_stalls", "98_market", "233b"
BLOSSOMS, LILIES, CAMP, BOATS, LAKE = "210_blossom_trees", "276_lilies", "74_camp_things", "220_boats_more", "36_lake_things"

GATE = (206, 318)
STREET, BANK = 588, 908                 # the two roads from west to east: under the hill, and along the canal
TREE = (766, 746)                       # the old cherry tree
STREAM_X, CANAL_Y, WATER = 1130, 986, 56
HILL = [(468, -40), (462, 180), (478, 330), (540, 430), (640, 474), (766, 484), (892, 474), (992, 430), (1052, 330), (1062, 180), (1056, -40)]
HILL_TOP = [(616, -40), (606, 160), (624, 280), (690, 338), (766, 348), (842, 338), (908, 280), (926, 160), (916, -40)]
STAIR = 92
PAGODA = (766, 334, 140)
COAST = [(1980, 760), (1880, 800), (1862, 900), (1836, 980), (1840, 1080), (1800, 1170), (1722, 1236), (1664, 1290), (1652, 1330), (1176, 1330), (1170, 1420), (1110, 1500),
         (980, 1556), (820, 1590), (640, 1604), (440, 1592), (240, 1604), (80, 1622), (-60, 1616)]
QUAY = (1172, 1130, 1652, 1330)
POND = (282, 1186, 206, 112)
ISLE = (282, 1186, 70, 46)
AIR_ROAD, CAMP_X = 1486, 1650
MARKET = (586, 1050, 1090, 1486)
BAMBOO_WAY = [(1444, STREET), (1436, 520), (1370, 462), (1286, 424), (1262, 350), (1310, 292), (1420, 282), (1520, 312), (1622, 300), (1668, 214), (CAMP_X, 90), (CAMP_X, -20)]
SHRINE = (1290, 190)
DEAD_END = [(1540, 316), (1600, 392), (1700, 424), (1800, 410)]
SEA_GATE = (1420, 1612)
JETTY = (1384, 1326, 1456, 1444)
STONE = ((226, 212, 184), (236, 223, 197), (216, 201, 172), (188, 170, 142))
SAND = recolour(isl.SAND, lambda c: (c[0] * 0.98, c[1] * 0.95, c[2] * 0.9))
PAPER, PAPER_LIT = ((250, 236, 200, 255), (226, 74, 66, 255), (250, 206, 96, 255)), ((255, 240, 184, 255), (255, 150, 104, 255), (255, 214, 110, 255))


def flags():
    """The city's paving: long pale slabs, every row a little out of step with the next."""
    im = Image.new("RGBA", (96, 48))
    d = ImageDraw.Draw(im)
    for j in range(4):
        x, k = -j * 17 % 24 - 24, j
        while x < 96:
            wide = (24, 32, 24, 16)[k % 4]
            d.rectangle((x, j * 12, x + wide - 1, j * 12 + 11), fill=STONE[(k * 2 + j) % 3] + (255,))
            d.line((x + wide - 1, j * 12, x + wide - 1, j * 12 + 11), fill=STONE[3] + (255,))
            d.line((x, j * 12, x + wide - 2, j * 12), fill=(244, 234, 212, 255))
            x, k = x + wide, k + 1
        d.line((0, j * 12 + 11, 95, j * 12 + 11), fill=STONE[3] + (255,))
    return soften(im, 0.72)


def cobbles():
    im = things("236b")[1]
    im = im.crop((12, 12, im.width - 12, im.height - 12)).resize((96, 96), Image.BOX).convert("RGB").convert("RGBA")
    return recolour(soften(im, 0.42), lambda c: (c[0] * 1.16 + 28, c[1] * 1.10 + 16, c[2] * 1.02 + 6))


def mask(t, points, seed=5, by=0.2):
    return isl.blob(t, points, noise(t, 40, seed), 7, by)


def panes(im):
    """The paper windows and lanterns of a building that has no night picture: the cream in the lower part of it."""
    px = np.asarray(im).astype(int)
    r, g, b, a = (px[:, :, i] for i in range(4))
    pale = (a > 200) & (r > 226) & (g > 200) & (b > 150) & (r > b + 14)
    pale[:round(im.height * 0.3)] = False
    out = np.zeros(px.shape, dtype=np.uint8)
    out[pale] = (255, 226, 142, 255)
    return Image.fromarray(out)


def house(t, sheet, n, wide, x, base, target=None, night="", size=(26, 14), depth=None):
    im = drawn(sheet, n, wide, colours=36)
    t.ground.alpha_composite(Image.new("RGBA", (im.width - 6, 8), (40, 32, 64, 80)), (round(x - im.width / 2) + 6, base - 4))
    glow = night_glow(sheet, night, n, im.size) if night else panes(im)
    t.build(im, x, base, depth=depth or round(im.height * 0.55), inset=3, glow=glow)
    t.take(x - wide / 2 - 6, base - im.height, x + wide / 2 + 6, base + 14)
    t.light(x, base - 6, 2.6, 0.55)
    if target:
        t.door(target, x, base - 6, "below", size)


def prop(t, sheet, n, wide, x, base, depth=None, **more):
    im = drawn(sheet, n, wide)
    t.thing(im, x, base, depth=depth or max(8, round(im.height * 0.42)), **more)


def lamp(t, x, base, n=4, wide=19):
    """4 the stone lantern, 5 a paper one on a post."""
    im = drawn(LAMPS, n, wide)
    px = np.asarray(im).astype(int)
    glass = (px[:, :, 3] > 200) & (px[:, :, 0] > 225) & (px[:, :, 1] > 190) & (px[:, :, 0] > px[:, :, 2] + 20)
    glow = np.zeros(px.shape, dtype=np.uint8)
    glow[glass] = (255, 234, 156, 255)
    t.build(im, x, base, depth=9, inset=3, glow=Image.fromarray(glow))
    t.take(x - 11, base - 14, x + 11, base + 4)
    t.light(x + (5 if n == 5 else 0), base - 16, 2.4, 0.62)


def paper_lanterns(t, x0, y0, x1, y1, sag=14, posts=True):
    """A string of little paper lanterns between two posts."""
    d, g = ImageDraw.Draw(t.over), ImageDraw.Draw(t.glow_over)
    n = max(3, round(math.hypot(x1 - x0, y1 - y0) / 17))
    spots = [(x0 + (x1 - x0) * k / n, y0 + (y1 - y0) * k / n + sag * (1 - (2 * k / n - 1) ** 2)) for k in range(n + 1)]
    d.line(spots, fill=INK, width=1)
    for k, (x, y) in enumerate(spots[1:-1]):
        box = (round(x) - 4, round(y) + 2, round(x) + 4, round(y) + 11)
        d.ellipse(box, fill=PAPER[k % 3], outline=INK)
        d.line((box[0] + 2, box[1] + 5, box[2] - 2, box[1] + 5), fill=(190, 150, 96, 255))
        g.ellipse((box[0] + 1, box[1] + 1, box[2] - 1, box[3] - 1), fill=PAPER_LIT[k % 3])
    t.light((x0 + x1) / 2, (y0 + y1) / 2 + sag, 2.6, 0.5)
    for x, y in ((x0, y0), (x1, y1)) if posts else ():
        post = Image.new("RGBA", (7, 48))
        p = ImageDraw.Draw(post)
        p.rectangle((1, 2, 5, 47), fill=(158, 84, 52, 255), outline=INK)
        p.line((2, 4, 2, 45), fill=(202, 124, 78, 255))
        p.rectangle((0, 0, 6, 4), fill=(206, 204, 214, 255), outline=INK)
        t.build(post, x, y + 46, depth=7, inset=1)
        t.take(x - 6, y + 30, x + 6, y + 50)


def table(t, x, base, n=9):
    """A low table to play at. Two people fit, one on each side."""
    im = drawn(LAMPS, n, 46)
    t.thing(im, x, base, depth=16)


# -- the ground ------------------------------------------------------------------------------------------
def city():
    t = City("EX_City", W // 16, H // 16, seed=23)
    t.start()
    t.spawn, t.open = (150, 70), []
    lay_ground(t)
    hill(t)
    gate_and_temple(t)
    square(t)
    tea_row(t)
    bamboo(t)
    garden(t)
    market(t)
    harbour(t)
    exits(t)
    edges(t)
    walls(t)
    marks(t)
    t.lights = gathered(t.lights)
    t.person("MR.DEBUG", 1800, 690)
    return t


def gathered(lights, near=84):
    """Lamps that stand close together share one light: a piece of the map can only take 15 of them."""
    groups = []
    for light in sorted(lights, key=lambda k: -k[2]):
        home = next((g for g in groups if math.hypot(g[0][0] - light[0], g[0][1] - light[1]) < near), None)
        home.append(light) if home else groups.append([light])
    return [(sum(k[0] for k in g) / len(g), sum(k[1] for k in g) / len(g), min(2.5, g[0][2] + 0.1 * (len(g) - 1)), min(0.8, g[0][3] + 0.05 * (len(g) - 1))) for g in groups]


def lay_ground(t):
    w = t.where
    ys, xs = np.indices((H, W))
    sea = isl.blob(t, COAST + [(-60, H + 60), (W + 60, H + 60)], noise(t, 46, 5), 8, 0.18)
    quay = t.drawing(("box", *QUAY))
    sea = (sea | t.drawing(("box", QUAY[0], QUAY[3] + 1, QUAY[2], H))) & ~quay
    canal = t.drawing(("box", STREAM_X - WATER // 2, 0, STREAM_X + WATER // 2, CANAL_Y), ("box", 440, CANAL_Y - WATER // 2, W, CANAL_Y + WATER // 2),
                      ("line", [(300, 1110), (350, 1030), (420, CANAL_Y), (470, CANAL_Y)], WATER)) & ~sea
    pond = blob(t, *POND, 12) & ~blob(t, *ISLE, 4)
    t.canal, t.pond, t.sea = canal, pond, sea
    land = ~sea
    w.update(land=land)
    isl.sea(t)
    t.fill("grass", 0, 0, W, H, picture_of(land))
    # moss under the bamboo and round the pond
    moss = (mask(t, [(1168, -40), (1168, 520), (1500, 540), (1900, 540), (1960, -40)], 7) | mask(t, [(-40, 1010), (560, 1010), (566, 1430), (-40, 1430)], 8)) & land & ~canal
    t.fill("moss", 0, 0, W, H, picture_of(moss))
    px = np.array(t.ground)
    px[rocks.edge_of(moss)] = (92, 136, 78, 255)
    t.ground = Image.fromarray(px)
    beach = land & (isl.away(sea, 26) < 20 + noise(t, 20, 9) * 5) & ~quay
    paint(t, beach, SAND, rim=(188, 162, 112, 255), light=(240, 222, 172, 255))
    # side paths of trodden earth
    dirt = t.drawing(("line", BAMBOO_WAY[1:], 50), ("line", DEAD_END, 34), ("line", [(1310, 296), (1296, 220)], 44), ("round", 1220, 176, 1366, 262),
                     ("line", [(80, 960), (56, 1080), (54, 1240), (96, 1360), (170, 1420)], 40), ("line", [(520, 1060), (534, 1190), (516, 1330), (440, 1440)], 40),
                     ("line", [(50, 1186), (120, 1186)], 40), ("line", [(450, 1186), (540, 1186)], 40),
                     ("line", [(1700, 900), (1740, 1080), (1700, 1160), (1640, 1200)], 40))
    dirt = rough(picture_of(dirt), noise(t, 13, 3), 4, 0.16) & land & ~canal & ~pond
    cover(t, dirt, SAND, rim=(172, 146, 100, 255), under=(96, 112, 66, 255))
    # the streets
    stone = t.drawing(("box", 96, 0, 204, 200), ("line", [(150, 150), (GATE[0], 260)], 106), ("box", GATE[0] - 50, 240, GATE[0] + 50, BANK),
                      ("box", GATE[0] - 50, STREET - 44, 1770, STREET + 36), ("box", 1706, STREET, 1770, BANK), ("box", 60, BANK - 42, 1790, CANAL_Y - WATER // 2),
                      ("box", 452, STREET - 40, 1076, BANK), ("box", *MARKET), ("box", 716, CANAL_Y, 816, 1080), ("box", 1070, 1186, 1200, 1262),
                      ("box", 1434, CANAL_Y, 1530, 1140), ("box", 0, AIR_ROAD - 42, 600, AIR_ROAD + 42), ("box", 560, 1440, 650, AIR_ROAD + 42))
    stone |= t.drawing(("line", [(1444, STREET), (1436, 524)], 70))
    stone &= land & ~canal & ~pond
    paint(t, stone & ~quay, flags(), rim=(142, 122, 98, 255), light=(246, 236, 214, 255))
    round_tree = ellipse(t, TREE[0], TREE[1] - 6, 196, 128)
    paint(t, round_tree, cobbles(), rim=(150, 130, 112, 255), light=(244, 234, 212, 255))
    paint(t, t.drawing(("box", MARKET[0] + 40, MARKET[1] + 46, MARKET[2] - 40, MARKET[3] - 40)), cobbles(), rim=(150, 130, 112, 255), light=(244, 234, 212, 255))
    paint(t, quay, cobbles(), rim=(120, 112, 112, 255), light=(222, 218, 212, 255))
    t.face = quay_wall(t, quay, 24)
    water(t, canal | pond)
    t.stone, t.dirt, t.beach, t.moss, t.quay = stone, dirt, beach, moss, quay
    t.grass = land & ~stone & ~dirt & ~beach & ~canal & ~pond & ~quay & ~t.face & ~shift(canal, 0, -8) & ~shift(canal, 0, 8) & ~round_tree
    t.phone = {"land": land, "stone": stone | round_tree | quay, "dirt": dirt, "beach": beach, "moss": moss, "water": canal | pond}


def water(t, wet):
    """Canals and the pond: a stone kerb all round, and on the far side the wall that goes down to the water."""
    t.fill("pond", 0, 0, W, H, picture_of(wet))
    px = np.array(t.ground)
    brick = np.array(t.pattern(recolour(drawn(BRIDGES, 10, 80).crop((6, 12, 74, 24)), lambda c: (c[0] * 1.05, c[1], c[2] * 0.98)), W, 12))
    top = wet & ~shift(wet, 0, 12)
    for k in range(12):
        row = wet & ~shift(wet, 0, k + 1) & (shift(wet, 0, k) if k else wet)
        ys, xs = np.nonzero(row)
        px[ys, xs] = brick[k, xs]
    px[shift(top, 0, 12) & wet & ~top & ~shift(wet, 0, 14)] = (206, 236, 250, 255)
    for k in range(6, 0, -1):
        ring = (shift(wet, k, 0) | shift(wet, -k, 0) | shift(wet, 0, k) | shift(wet, 0, -k)) & ~wet & ~t.sea
        px[ring] = (232, 226, 218, 255) if 1 < k < 6 else (104, 90, 92, 255)
    t.ground = Image.fromarray(px)


# -- bridges ---------------------------------------------------------------------------------------------
def bridge_down(t, x, y=CANAL_Y, wide=88, tall=112):
    im = drawn(BRIDGES, 3, wide, tall)
    x0, y0 = x - wide // 2, y - tall // 2
    t.ground.alpha_composite(im, (x0, y0))
    for side in (x0, x0 + wide - 15):
        t.solid(side, y0 + 6, 15, tall - 16)
    t.open.append((x0 + 14, y0 - 12, x0 + wide - 14, y0 + tall + 10))
    t.take(x0 - 4, y0 - 20, x0 + wide + 4, y0 + tall + 14)


def bridge_across(t, x, y, wide=112, tall=88, arched=False):
    """People go over it from left to right, behind its near railing."""
    im = drawn(BRIDGES, 2 if arched else 1, wide, tall)
    x0, y0, rail = x - wide // 2, y - tall // 2, round(tall * 0.6)
    t.ground.alpha_composite(im, (x0, y0))
    t.over.alpha_composite(im.crop((0, rail, wide, tall)), (x0, y0 + rail))
    t.solid(x0, y0, wide, round(tall * 0.36))
    t.solid(x0, y0 + round(tall * 0.78), wide, round(tall * 0.2))
    t.open.append((x0 - 12, y0 + round(tall * 0.3), x0 + wide + 12, y0 + round(tall * 0.8)))
    t.take(x0 - 10, y0 - 6, x0 + wide + 10, y0 + tall + 6)


# -- the places ------------------------------------------------------------------------------------------
def hill(t):
    low, high = mask(t, HILL, 11, 0.12), mask(t, HILL_TOP, 12, 0.12)
    t.fill("grass", 0, 0, W, H, picture_of(low))
    t.face |= quay_wall(t, low, 30)
    t.face |= quay_wall(t, high, 28)
    t.low, t.high = low, high
    t.grass |= low
    t.grass &= ~t.face
    x = PAGODA[0]
    way = (t.drawing(("box", x - 34, 356, x + 34, 480), ("round", x - 98, 296, x + 98, 372)) & high) | t.drawing(("box", x - 34, 378, x + 34, 482), ("line", [(560, 412), (640, 432), (892, 432), (972, 412)], 34)) & low & ~high & ~t.face
    paint(t, way, flags(), rim=(142, 122, 98, 255), light=(246, 236, 214, 255))
    t.grass &= ~way
    for top, foot in ((340, 384), (474, 522)):
        im = drawn("95_paths", 6, STAIR, foot - top)
        t.ground.alpha_composite(im, (x - STAIR // 2, top))
        for side in (x - STAIR // 2, x + STAIR // 2 - 14):
            t.solid(side, top + 4, 14, foot - top - 6)
        t.open.append((x - STAIR // 2 + 13, top - 14, x + STAIR // 2 - 13, foot + 8))
        t.take(x - 56, top - 10, x + 56, foot + 20)
    t.take(x - 40, 340, x + 40, 520)
    house(t, OLD, 1, PAGODA[2], x, PAGODA[1], night=OLD_NIGHT, depth=70)
    t.read("Pagoda", "The pagoda has five floors. The stairs only go up to the fourth. The fifth is for the view, from outside.", x, PAGODA[1], 50)
    for side in (-1, 1):
        lamp(t, x + side * 88, 330)
        lamp(t, x + side * 62, 410)
        lamp(t, x + side * 64, 536)
        prop(t, GARDEN, 10, 54, x + side * 120, 300, 14)
        prop(t, BLOSSOMS, 1, 92, x + side * 216, 340, 16)
        prop(t, BLOSSOMS, 5, 58, x + side * 262, 210, 12)
        prop(t, GARDEN, 11, 32, x + side * 244, 404, 12)
        prop(t, GARDEN, 14, 36, x + side * 158, 464, 10)


def gate_and_temple(t):
    """The way in from the plaza, and a small temple with sand that is raked all day."""
    x, base = GATE
    im = drawn(MORE, 4, 156, colours=36)
    x0, y0, low = x - 78, base - im.height, round(im.height * 0.62)
    glow = night_glow(MORE, MORE_NIGHT, 4, im.size)
    t.ground.alpha_composite(im.crop((0, low, im.width, im.height)), (x0, y0 + low))
    t.over.alpha_composite(im.crop((0, 0, im.width, low)), (x0, y0))
    t.glow_ground.alpha_composite(glow.crop((0, low, im.width, im.height)), (x0, y0 + low))
    t.glow_over.alpha_composite(glow.crop((0, 0, im.width, low)), (x0, y0))
    for side in (-1, 1):
        t.solid(x + side * 58 - 20, base - 40, 40, 34)
        lamp(t, x + side * 98, base + 14)
        lamp(t, x + side * 66, 470)
        lamp(t, x + side * 66, 700)
        t.plant("blossom", x + side * 96, 408)
    t.take(x0 - 4, y0, x0 + im.width + 4, base + 10)
    house(t, MORE, 5, 100, 82, 720, night=MORE_NIGHT, depth=66)
    t.read("Temple", "You ring the bell. Somebody a long way off shouts \"IT'S OPEN\".", 82, 720, 46)
    zen = drawn(GARDEN, 19, 128)
    t.build(zen, 354, 772, depth=zen.height - 6, over=False)
    t.take(286, 700, 420, 780)
    t.read("Raked_Sand", "Sand, raked into perfect circles. There's one footprint, right in the middle. It's yours. You don't know how.", 354, 772, 110)
    prop(t, GARDEN, 3, 82, 96, 566, 14)
    prop(t, GARDEN, 22, 34, 146, 756, 16)
    prop(t, GARDEN, 9, 74, 398, 846, 16)
    prop(t, GARDEN, 11, 30, 300, 836, 11)
    house(t, RED, 1, 128, 104, 862)
    for x, y in ((318, 470), (414, 506)):
        mat = drawn("82_old_city_inside", 2, 58)
        t.ground.alpha_composite(mat, (x - 29, y - mat.height // 2))
        tray = drawn("82_old_city_inside", 16, 20)
        t.thing(tray, x, y + 6, depth=8)
        t.take(x - 52, y - 28, x + 52, y + 26)
    t.open.append((256, 424, 466, 544))
    t.read("Tea_House", "\"TEA\", it says. Then \"NO COFFEE\". Then, smaller, \"PLEASE STOP ASKING HAROLD\".", 104, 862, 50)


def square(t):
    """The theatre, the restaurant, and the tree that was here before either of them."""
    x, base = TREE
    bed = ellipse(t, x, base - 6, 66, 36)
    t.fill("grass", 0, 0, W, H, picture_of(bed))
    px = np.array(t.ground)
    for k in range(6, 0, -1):
        ring = (shift(bed, k, 0) | shift(bed, -k, 0) | shift(bed, 0, k) | shift(bed, 0, -k)) & ~bed
        px[ring] = (232, 226, 218, 255) if 1 < k < 6 else (104, 90, 92, 255)
    t.ground = Image.fromarray(px)
    tree = drawn(BLOSSOMS, 1, 166, colours=36)
    t.build(tree, x, base + 12, depth=34, inset=54)
    t.solid(x - 66, base - 34, 132, 54)
    t.take(x - 84, base - 150, x + 84, base + 44)
    t.read("Old_Tree", "The tree's 900 years old. There's a card stuck in it, right at the top. Nobody says whose.", x, base + 26, 80)
    house(t, RED, 2, 184, 552, 790, "EX_City_Theatre", size=(36, 14), depth=96)
    house(t, RED, 6, 128, 980, 786, "EX_City_Restaurant", depth=70)
    for side in (-1, 1):
        lamp(t, 552 + side * 104, 806, 5, 24)
        lamp(t, 980 + side * 76, 802, 5, 24)
    paper_lanterns(t, 640, 624, 700, 604)
    paper_lanterns(t, 836, 604, 896, 624)
    prop(t, NOODLES, 4, 46, 470, 662, 14)
    prop(t, NOODLES, 4, 46, 1054, 662, 14)


def tea_row(t):
    """East of the stream: a tea house, the baths and a lantern maker along the water."""
    house(t, MORE, 1, 138, 1256, 822, night=MORE_NIGHT, depth=66)
    house(t, MORE, 3, 138, 1432, 822, night=MORE_NIGHT, depth=70)
    house(t, MORE, 6, 142, 1610, 822, night=MORE_NIGHT, depth=62)
    t.read("Baths", "The baths. \"HOT\", \"HOTTER\" and \"PLEASE KNOCK\".", 1432, 822, 50)
    t.read("Lantern_Maker", "Lanterns for every occasion. \"Birthday\", \"Festival\", \"Couldn't Find the Switch\".", 1610, 822, 70)
    for x in (1182, 1344, 1522, 1700):
        lamp(t, x, 838, 5, 24)
    for x, n in ((1190, 4), (1344, 4), (1522, 8), (1700, 4)):
        prop(t, GARDEN, n, 52 if n == 4 else 44, x, 706 if n == 4 else 712, 12)
    for x in (1344, 1522):
        table(t, x, 902)


def bamboo(t):
    """The wood where the path can't make up its mind, a small shrine, and the way on to the camp."""
    house(t, RED, 5, 78, SHRINE[0], SHRINE[1], depth=50)
    t.read("Small_Shrine", "A very small shrine. Somebody's left a sandwich, and somebody else has left a note asking whose sandwich it is.", SHRINE[0], SHRINE[1], 40)
    for side in (-1, 1):
        lamp(t, SHRINE[0] + side * 54, SHRINE[1] + 12)
    bench = drawn(NOODLES, 5, 42)
    t.thing(bench, 1806, 392, depth=12)
    lamp(t, 1846, 398)
    t.read("Bench", "A bench at the end of the path. It looks at some bamboo. The bamboo looks back.", 1806, 392, 44)
    for x, y in ((1488, 524), (1330, 480), (1226, 392), (1396, 252), (1560, 344), (1590, 256)):
        lamp(t, x, y)
    keep = isl.away(t.dirt | t.stone, 34) < 13
    space = t.grass & ~keep
    ys, xs = np.indices((H, W))
    t.grass = space & (xs > 1172) & (ys < 540)
    for _ in range(9):
        clumps(t, 1186, 60, 1900, 536)
    t.grass = space


def clumps(t, x0, y0, x1, y1):
    """Bamboo, thick and in no order."""
    for y in range(y0, y1, 26):
        for x in range(x0, x1, 34):
            u, v = x + t.rng.randint(-14, 14), y + t.rng.randint(-10, 10)
            far = math.hypot(u - CAMP_X, v * 1.1) < 220
            if far:
                continue
            wide = t.rng.choice((44, 48, 34))
            if t.green(u - 12, v - 8, u + 12, v + 3) and t.free(u - 15, v - 20, u + 15, v + 3):
                t.build(drawn(GARDEN, 8 if wide == 34 else 7, wide), u, v, depth=9, inset=wide // 2 - 8)
                t.take(u - 15, v - 20, u + 15, v + 3)


def garden(t):
    """A pond with an island in it, maples that have mixed up their seasons, and a hut for looking at both."""
    x, y, rx, _ = POND
    bridge_across(t, x - 138, y, 158, 92, True)
    bridge_across(t, x + 138, y, 158, 92, True)
    prop(t, GARDEN, 9, 66, x, y - 18, 14)
    prop(t, OLD, 5, 18, x + 42, y - 14, 9)
    for n, wide, u, v in ((2, 44, 190, 1128), (3, 44, 236, 1262), (1, 40, 340, 1266), (3, 40, 392, 1120), (1, 38, 160, 1236)):
        t.ground.alpha_composite(drawn(LILIES, n, wide), (u - wide // 2, v - 14))
    for n, u, v in ((5, 82, 1118), (4, 420, 1286), (5, 150, 1310), (4, 232, 1084)):
        prop(t, LILIES, n, 38, u, v, 8)
    for n, wide, u, v in ((5, 72, 132, 1072), (6, 68, 500, 1118), (5, 74, 210, 1376), (6, 66, 20, 1330), (5, 70, 470, 1290), (6, 66, 22, 1100)):
        prop(t, GARDEN, n, wide, u, v, 13)
    house(t, RED, 1, 128, 350, 1410)
    t.read("Garden_Hut", "The hut's for looking at the pond in silence. Four people are inside, arguing about whose turn it is to be silent.", 350, 1410, 50)
    small = drawn(GARDEN, 20, 92)
    t.build(small, 118, 1408 + 6, depth=small.height - 6, over=False)
    t.take(68, 1350, 168, 1420)
    for u, v in ((88, 1020), (546, 1080), (546, 1270), (76, 1290), (270, 1430), (430, 1430)):
        lamp(t, u, v)
    for u, v in ((546, 1370), (250, 1340)):
        prop(t, GARDEN, 11, 30, u, v, 11)


def market(t):
    """Stalls in two rows with a noodle bar at the end, and everything hung with lanterns."""
    x0, y0, x1, y1 = MARKET
    row = (("278", 1, x0 + 78, "Apples", "Toffee apples. \"One of them's an onion. Good luck.\""), ("278", 4, x0 + 172, None, None), ("278", 5, x1 - 172, "Goldfish", "A tank of goldfish. If you win one, you have to come and visit it."),
           ("278", 3, x1 - 78, None, None))
    for _, n, x, name, words in row:
        stall(t, STALLS, n, x, 1170)
        if name:
            t.read(name, words, x, 1168, 60)
    for n, x in ((6, x0 + 78), (8, x1 - 78)):
        stall(t, FOOD, n, x, 1330)
    bar = drawn(NOODLES, 1, 150, colours=36)
    t.ground.alpha_composite(Image.new("RGBA", (144, 8), (40, 32, 64, 80)), (838 - 70, 1346 - 4))
    t.build(bar, 838, 1346, depth=66, inset=3, glow=panes(bar))
    t.take(756, 1230, 920, 1360)
    t.light(838, 1340, 3.0, 0.65)
    t.read("Noodle_Bar", "The noodle bar. There's one star on the door. It's a sticker. It was there when they moved in.", 838, 1346, 70)
    for x in (x0 + 16, x1 - 16):
        for y in (1230, 1400):
            lamp(t, x, y, 5, 24)
    for a, b, y in ((x0 + 26, 712, 1056), (820, x1 - 26, 1056), (x0 + 40, 756, 1212), (920, x1 - 40, 1212)):
        paper_lanterns(t, a, y, b, y)
    paper_lanterns(t, 756, 1212, 920, 1212, posts=False)
    for x in (706, 838, 970):
        table(t, x, 1444, 9)


def stall(t, sheet, n, x, base):
    im = drawn(sheet, n, 74)
    t.thing(im, x, base, depth=36)
    t.light(x, base - 16, 1.8, 0.5)


def harbour(t):
    """The quay, its boats, and the red gate that has stood in the sea since the day somebody read the plan upside down."""
    x0, y0, x1, y1 = JETTY
    deck = t.pattern(drawn("95_paths", 10, 96).crop((6, 1, 90, 34)), x1 - x0, y1 - y0)
    d = ImageDraw.Draw(t.ground)
    for y in range(y0 + 30, y1 + 1, 40):
        for x in (x0 + 4, x1 - 5):
            d.rectangle((x - 4, y - 4, x + 4, y + 20), fill=(122, 76, 48, 255), outline=INK)
    t.ground.paste(deck, (x0, y0))
    d.rectangle((x0, y1, x1 - 1, y1 + 8), fill=(150, 94, 56, 255), outline=INK)
    d.rectangle((x0, y0, x1 - 1, y1), outline=INK)
    t.jetty = t.drawing(("box", x0, y0 - 8, x1 - 1, y1))
    t.take(x0 - 6, y0 - 60, x1 + 6, y1 + 10)
    t.open.append((x0 + 4, y0 - 20, x1 - 4, y1 - 2))
    t.fishing.append(("Fish_Down", (x0 + x1) / 2, y1 - 8, x1 - x0 - 16, 20))
    x, base = SEA_GATE
    im = drawn(RED, 4, 176, colours=36)
    t.layer("Sea_Gate", -1).alpha_composite(im, (x - 88, base - im.height))
    feet = ImageDraw.Draw(t.extra["Sea_Gate"][1])
    for foot in (-61, -32, 32, 61):
        feet.arc((x + foot - 15, base - 9, x + foot + 15, base + 2), 10, 170, fill=(214, 244, 248, 255), width=2)
    t.extra["Sea_Gate"][2].alpha_composite(panes(im), (x - 88, base - im.height))
    t.light(x, base - 60, 3.4, 0.6)
    t.read("Sea_Gate", "A gate, in the sea. You could walk through it, if you were a fish. The fish go round.", (x0 + x1) / 2, y1 - 36, 60)
    house(t, RED, 3, 132, 1246, 1240, depth=66)
    stall(t, FOOD, 5, 1606, 1238)
    t.read("Fish_Stall", "Fresh fish. It's so fresh that one of them's looking at the prices.", 1606, 1236, 60)
    for n, wide, u, v in ((1, 74, 1276, 1424), (6, 40, 1340, 1408), (2, 92, 1560, 1440)):
        t.boat(drawn(BOATS, n, wide), u, v, "Moored_%d" % n)
    t.boat(drawn(BOATS, 3, 84), 1846, 1330, "Moored_3")
    skerry = drawn(LAKE, 10, 112)
    t.build(skerry, 1716, 1500, depth=60)
    t.tree("pine_broad", 1706, 1462)
    for u in (1190, 1330, 1510, 1636):
        lamp(t, u, 1310)
    for u, v in ((1509, 1196), (1385, 1196)):
        table(t, u, v, 11)
    for n, u, v in ((1, 1196, 1160), (3, 1636, 1160)):
        prop(t, "198_market_boxes", n, 30, u, v, 12)


def exits(t):
    t.door("EX_Hub", 150, 8, "below", (104, 14))
    t.door("EX_Camp", CAMP_X, 8, "below", (84, 14))
    t.door("EX_Airfield", 8, AIR_ROAD, "right", (14, 80))
    # the camp begins before it begins
    earth = blob(t, CAMP_X, 6, 190, 170, 9) & ~t.canal
    cover(t, earth & ~t.dirt, DIRT, rim=(150, 122, 90, 255), under=(104, 92, 66, 255))
    t.grass &= ~earth
    for x, y, kind in ((1520, 74, "pine_tall"), (1572, 62, "pine"), (1540, 120, "pine_broad"), (1732, 70, "pine"), (1790, 60, "pine_tall"), (1764, 118, "pine_broad"), (1822, 104, "pine")):
        t.tree(kind, x, y)
        t.take(x - 14, y - 16, x + 14, y + 2)
    for x, y, n in ((CAMP_X - 78, 150, 3), (CAMP_X + 84, 150, 3)):
        prop(t, CAMP, n, 56, x, y, 12)
    lamp(t, CAMP_X - 52, 120, 3, 18)
    lamp(t, CAMP_X + 52, 120, 3, 18)
    # and so does the runway
    ys, xs = np.indices((H, W))
    slab = t.stone & (xs < 130 + 16 * np.sin(ys / 9)) & (ys > 1400)
    cover(t, slab, CONCRETE, rim=(150, 154, 164, 255))
    for x in (30, 80, 130):
        for y in (AIR_ROAD - 50, AIR_ROAD + 60):
            runway_light(t, x, y)


def runway_light(t, x, y):
    light, glow = Image.new("RGBA", (10, 12)), Image.new("RGBA", (10, 12))
    d = ImageDraw.Draw(light)
    d.rectangle((3, 6, 6, 11), fill=(90, 96, 110, 255), outline=INK)
    d.ellipse((1, 0, 8, 7), fill=(110, 196, 240, 255), outline=INK)
    ImageDraw.Draw(glow).ellipse((2, 1, 7, 6), fill=(150, 226, 255, 255))
    t.build(light, x, y, depth=6, inset=2, glow=glow)
    t.take(x - 6, y - 8, x + 6, y + 2)
    t.light(x, y - 6, 0.9, 0.5)


def edges(t):
    """What closes the city in: old woods towards the plaza and behind the hill, pines and rocks along the sea."""
    bridge_across(t, STREAM_X, STREET - 2)
    bridge_across(t, STREAM_X, BANK)
    for x in (766, 1482):
        bridge_down(t, x)
    ys, xs = np.indices((H, W))
    whole = t.grass & ~(isl.away(t.stone, 20) < 9)
    leafy, pink = ("oak", "oak_dark", "round_dark", "round"), ("blossom", "blossom", "pink", "pink_small")
    t.grass = whole & ((ys < 300) & (xs < 480) & ~t.low | (xs < 60) & (ys < 520))
    for _ in range(9):
        t.grow(leafy + pink[:2], 16, 40, 470, 520, 44, 34, 0.8, keep=17, loose=15, tall=36)
    t.grass = whole & t.low & (ys < 260)
    for _ in range(6):
        t.grow(("oak_dark", "pine", "pine_broad", "round_dark", "blossom"), 480, 30, 1050, 250, 44, 34, 0.8, keep=18, loose=14, tall=40)
    t.grass = whole & (xs > 1062) & (xs < 1096) & (ys < 330)
    for _ in range(3):
        t.grow(("pine", "pine_tall", "pink_small", "round_dark"), 1070, 40, 1092, 320, 24, 52, 0.9, keep=9, loose=4, tall=40)
    t.grass = whole & (xs > 1480) & (ys < 260)
    for _ in range(4):
        t.grow(("pine", "pine_tall", "pine_broad", "oak"), 1500, 40, 1900, 250, 44, 34, 0.8, keep=18, loose=14, tall=44)
    t.grass = whole
    for x0, y0, x1, y1 in ((250, 380, 450, 520), (1170, 670, 1690, 690), (300, 660, 450, 700), (1800, 560, 1880, 780)):
        t.grow(pink, x0, y0, x1, y1, 74, 58, 0.9, keep=24, loose=8, tall=46)
    for x in range(640, 1110, 44):
        t.grow(("pine", "pine_wide", "pine_short", "oak"), x, 1516, x, 1590, 60, 34, 1.0, keep=18, loose=10, tall=34)
    for x in range(20, 620, 52):
        t.grow(("pine", "pine_wide", "pine_short", "pink_small"), x, 1570, x, 1606, 60, 36, 1.0, keep=20, loose=8, tall=22)
    for x0, y0, x1, y1 in ((1110, 1072, 1160, 1170), (1112, 1290, 1160, 1440), (1560, 1076, 1700, 1126), (1210, 1076, 1410, 1126), (300, 470, 460, 540), (860, 1040, 1080, 1044)):
        t.grow(pink, x0, y0, x1, y1, 62, 54, 1.0, keep=22, loose=6, tall=44)
    for n, wide, x, y in ((2, 56, 1858, 836), (3, 84, 1866, 900), (1, 32, 1828, 930), (2, 54, 1814, 1110), (1, 34, 1780, 1160), (2, 50, 1716, 1236), (1, 30, 1684, 1262)):
        prop(t, "99_rocks", n, wide, x, y, None)


def walls(t):
    ys, xs = np.indices((H, W))
    shut = t.sea & ~t.jetty | t.canal | t.pond | t.face
    shut |= t.low & ~shift(t.low, 0, -8) | t.high & ~shift(t.high, 0, -8)
    shut |= t.low & ~t.high & (ys < 360) | t.high & (ys < 286)
    away = ~(isl.away(t.stone | t.dirt | t.quay, 60) < 46)
    shut |= away & ((ys < 540) & (xs > 1168) | (ys < 540) & (xs < 470) | (xs > 1740) & (ys < 1000))
    shut |= (xs > 1040) & (xs < 1110) & (ys < 300)
    shut |= (ys > 1572) | t.beach & (isl.away(t.sea, 14) < 9)
    way_out = t.drawing(("box", 100, 0, 200, 230), ("box", CAMP_X - 40, 0, CAMP_X + 40, 160))
    shut |= (ys < 200) & (xs < 470) & ~way_out | (ys < 130) & (xs > 1168) & ~way_out
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)


def marks(t):
    spots = [(290, 462), (350, 466), (386, 498), (444, 498), (154, 520), (178, 716),                    # picnic, avenue, temple
             (312, 800), (656, 706), (876, 706), (662, 832), (872, 832), (766, 858),                       # sand, round the tree
             (596, 412), (936, 412), (708, 446), (824, 446), (640, 384), (892, 384),                       # the hill
             (1304, 892), (1384, 892), (1482, 892), (1562, 892), (1250, 636), (1660, 640),                 # the tea row
             (1254, 238), (1330, 238), (1482, 296), (1716, 408), (1620, 296), (1296, 392),                 # the bamboo
             (262, 1200), (304, 1204), (42, 1162), (528, 1300), (400, 1432), (196, 1440),                  # the garden
             (712, 1192), (964, 1192), (724, 1290), (950, 1290), (838, 1110),                              # the market
             (1346, 1186), (1424, 1186), (1472, 1186), (1546, 1186), (1404, 1420), (1436, 1386), (1256, 1290), (1604, 1290), (320, 1484), (1740, 1050)]
    for i, at in enumerate(spots, 1):
        t.marker("Spot_%d" % i, *at)
    sisters = {"Umeko": (674, 1434), "Sayo": (738, 1434), "Kikyo": (806, 1434), "Azami": (938, 1434), "Hagi": (1002, 1434)}
    more = {"Gate": (206, 400), "Square": (766, 880), "Restaurant": (980, 806), "Noodles": (838, 1384), "Cook": (800, 1362), "Whisper": (766, 806), "Quay": (1420, 1270),
            "Theatre": (552, 812), "Gate_Side": (262, 356), "Eevee": (720, 790), "Harbour_Side": (1210, 1270), "Lamps": (1070, 690), "Fish": (872, 1196), "Early": (570, 900), "Boats": (1352, 1300), "Raker": (438, 742)}
    for name, at in {**sisters, **more}.items():
        t.marker(name, *at)


MAPS = {"EX_City": city, "EX_City_Theatre": theatre, "EX_City_Restaurant": restaurant}
