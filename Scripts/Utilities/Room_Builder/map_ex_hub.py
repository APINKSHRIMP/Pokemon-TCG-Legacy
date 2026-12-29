"""The EX League's hub: a round plaza with a moat round it, the Elite Hall at the top of the steps, the closed halls of the
last competition along the back, a gate in every corner with the start of its area behind it, and the runway by the sea.
"""
import math

import numpy as np
from PIL import ImageDraw

import map_southern_island as isl
import rocks
from city_kit import City, PAVING, drawn, lit_windows, picture_of, quay_wall, shift
from drawn import things
from map_goldridge import DIRT, cover, flowers, night_glow
from room_kit import Image
from town_kit import ASPHALT, PAINT, art, ch, recolour, soften

W, H, MID = 2240, 2080, 1120
INK = (52, 40, 48, 255)
CX, CY = MID, 1010
RX, RY = 268, 236                   # the island in the middle
MOAT = 62
SHORE = 1936
RUNWAY = (1728, 1852)
TERRACE = 500
AVENUE, SOUTH = CY, 1560
GATES = {"EX_Desert": (290, 900, 1), "EX_Camp": (1950, 900, 2), "EX_Space": (300, 1480, 3), "EX_City": (1940, 1480, 4)}
SAND = isl.SAND
CONCRETE = soften(drawn("34_quay_set", 12, 32, 32).convert("RGB").convert("RGBA"), 0.45)


def tile(n, size=64, soft=0.45):
    """One of the League's own floor tiles."""
    im = things("280_ex_ground_tiles")[n - 1]
    edge = im.width // 14
    im = im.crop((edge, edge, im.width - edge, im.height - edge)).resize((size, size), Image.BOX)
    return soften(im.convert("RGB").convert("RGBA"), soft)


def plaza_tile():
    """The cream of the League's paths: the light part of its own tiles."""
    im = Image.new("RGBA", (32, 32), (236, 224, 200, 255))
    d = ImageDraw.Draw(im)
    for y in range(0, 32, 16):
        off = 0 if y % 32 == 0 else 8
        for x in range(-16, 32, 16):
            shade = (240, 229, 207, 255) if (x // 16 + y // 16) % 2 else (232, 219, 193, 255)
            d.rectangle((x + off, y, x + off + 15, y + 15), fill=shade)
            d.line((x + off, y + 15, x + off + 15, y + 15), fill=(212, 197, 170, 255))
            d.line((x + off + 15, y, x + off + 15, y + 15), fill=(220, 206, 180, 255))
    return im


def paint(t, mask, pic, rim=(150, 132, 112, 255), light=(250, 242, 224, 255)):
    px, stone = np.array(t.ground), np.array(t.pattern(pic, t.w, t.h))
    px[mask] = stone[mask]
    inner = mask & ~(shift(mask, 3, 0) & shift(mask, -3, 0) & shift(mask, 0, 3) & shift(mask, 0, -3))
    px[inner] = light
    px[rocks.edge_of(mask)] = rim
    t.ground = Image.fromarray(px)


def ellipse(t, cx, cy, rx, ry):
    ys, xs = np.indices((t.h, t.w))
    return ((xs - cx) / rx) ** 2 + ((ys - cy) / ry) ** 2 < 1


def blob(t, cx, cy, rx, ry, seed):
    return rocks.rough_shape(t, [(cx + rx * math.cos(k), cy + ry * math.sin(k)) for k in np.linspace(0, 6.28, 24)], 0.22, 7, seed)


def lit(t, sheet, n, wide, cx, base, night="", target=None, depth=None, size=(30, 14), colours=40):
    """A drawn building, glowing at night the way its night picture does."""
    im = drawn(sheet, n, wide, colours=colours)
    glow = night_glow(sheet, night, n, im.size) if night else lit_windows(im, t.rng, 0.8)
    t.ground.alpha_composite(Image.new("RGBA", (im.width, 9), (40, 32, 64, 80)), (round(cx - im.width / 2) + 5, base - 5))
    t.build(im, cx, base, depth=depth or round(im.height * 0.62), inset=3, glow=glow)
    t.take(cx - im.width / 2 - 6, base - im.height - 2, cx + im.width / 2 + 6, base + 8)
    if target:
        t.door(target, cx, base - 6, "below", size)
    return im


def lantern(t, x, base):
    """The League's lamps: cream stone with a yellow window."""
    im = drawn("281_ex_decor", 8, 17)
    px = np.asarray(im).astype(int)
    glow = np.zeros(px.shape, dtype=np.uint8)
    glow[(px[:, :, 3] > 200) & (px[:, :, 0] > 210) & (px[:, :, 0] > px[:, :, 2] + 60)] = (255, 236, 160, 255)
    t.build(im, x, base, depth=9, inset=3, glow=Image.fromarray(glow))
    t.take(x - 11, base - 14, x + 11, base + 4)
    t.light(x, base - 14, 2.4, 0.62)


def bunting(t, *points):
    """Little flags on a string between two posts."""
    d = ImageDraw.Draw(t.over)
    colours = ((226, 74, 66), (250, 204, 74), (72, 132, 214), (92, 176, 98))
    for (x0, y0), (x1, y1) in points:
        n = max(3, round(math.hypot(x1 - x0, y1 - y0) / 13))
        spots = []
        for k in range(n + 1):
            u = k / n
            spots.append((x0 + (x1 - x0) * u, y0 + (y1 - y0) * u + 14 * (1 - (2 * u - 1) ** 2)))
        d.line(spots, fill=INK, width=1)
        for k, (x, y) in enumerate(spots[1:-1]):
            d.polygon([(x - 4, y), (x + 4, y), (x, y + 9)], fill=colours[k % 4] + (255,), outline=INK)
        for x, y in ((x0, y0), (x1, y1)):
            post = Image.new("RGBA", (6, 38))
            p = ImageDraw.Draw(post)
            p.rectangle((1, 3, 4, 37), fill=(244, 232, 204, 255), outline=INK)
            p.ellipse((0, 0, 5, 5), fill=(244, 196, 72, 255), outline=INK)
            t.build(post, x, y + 38, depth=6, inset=1)


def plane(floats=False):
    """A little white aeroplane with a blue stripe, seen from the side it's boarded from; with `floats` it lands on water."""
    k = 8
    im = Image.new("RGBA", (212 * k, 104 * k))
    d = ImageDraw.Draw(im)

    def shape(pts, fill, edge=INK):
        pts = [(x * k, y * k) for x, y in pts]
        d.polygon(pts, fill=fill)
        d.line(pts + pts[:2], fill=edge, width=k * 2, joint="curve")

    def oval(x0, y0, x1, y1, fill, edge=INK):
        d.ellipse((x0 * k, y0 * k, x1 * k, y1 * k), fill=fill, outline=edge, width=k * 2)
    white, shade, blue, dark = (248, 248, 250, 255), (204, 212, 228, 255), (58, 118, 206, 255), (40, 84, 160, 255)
    shape([(84, 32), (112, 32), (100, 12), (90, 10)], shade)                                    # the far wing
    shape([(176, 38), (206, 6), (196, 4), (184, 6), (160, 34)], blue)                            # the tail fin
    body = [(12, 50), (18, 38), (34, 30), (60, 27), (150, 28), (184, 34), (204, 40), (206, 46), (180, 58), (140, 66), (60, 68), (28, 64), (14, 58)]
    shape(body, white)
    d.polygon([(x * k, y * k) for x, y in [(14, 56), (60, 55), (150, 53), (204, 45), (180, 57), (140, 65), (60, 67), (28, 63)]], fill=shade)
    d.line([(x * k, y * k) for x, y in [(13, 52), (60, 50), (150, 48), (203, 43)]], fill=blue, width=k * 4)
    shape([(24, 42), (34, 33), (48, 31), (48, 42)], (96, 184, 226, 255))
    for x in range(58, 150, 13):
        if x != 84:
            d.rounded_rectangle((x * k, 34 * k, (x + 7) * k, 43 * k), 2 * k, fill=(96, 184, 226, 255), outline=INK, width=k)
    d.rounded_rectangle((82 * k, 32 * k, 95 * k, 62 * k), 3 * k, fill=(232, 238, 248, 255), outline=INK, width=k * 2)
    d.ellipse((91 * k, 47 * k, 93 * k, 49 * k), fill=INK)
    shape([(176, 44), (208, 50), (210, 54), (184, 52)], blue)                                   # the tailplane
    shape([(104, 56), (150, 56), (170, 90), (158, 94), (142, 92)], white)                        # the near wing
    d.line([(108 * k, 58 * k), (150 * k, 91 * k)], fill=blue, width=k * 3)
    oval(110, 62, 130, 72, dark)
    if floats:
        for x in (44, 116):
            d.line((x * k, 64 * k, (x + 6) * k, 82 * k), fill=INK, width=k * 3)
        shape([(8, 82), (20, 78), (140, 78), (158, 84), (140, 95), (22, 95)], shade)
        d.line([(12 * k, 85 * k), (152 * k, 85 * k)], fill=blue, width=k * 3)
    for x in () if floats else (34, 118):
        d.line((x * k, 64 * k, x * k, 80 * k), fill=INK, width=k * 3)
        oval(x - 7, 76, x + 7, 90, (60, 60, 72, 255))
        oval(x - 2, 81, x + 2, 85, shade)
    oval(6, 48, 15, 58, (226, 74, 66, 255))
    d.ellipse((6 * k, 28 * k, 11 * k, 78 * k), fill=(120, 130, 150, 150), outline=(80, 90, 110, 200), width=k)
    small = im.resize((212, 104), Image.LANCZOS)
    px = np.array(small)
    px[:, :, 3] = np.where(px[:, :, 3] > 120, 255, 0)
    return Image.fromarray(px).convert("RGB").quantize(28, dither=Image.NONE).convert("RGBA"), px[:, :, 3]


def plane_picture(floats=False):
    im, alpha = plane(floats)
    im.putalpha(Image.fromarray(alpha))
    return im


def hub():
    t = City("EX_Hub", W // 16, H // 16, seed=31)
    t.spawn = (MID, 1700)
    t.start()
    w, t.open = t.where, []
    ys, xs = np.indices((H, W))
    coast = SHORE + np.array([10 * math.sin(x / 90) + 6 * math.sin(x / 37 + 1) for x in range(W)])
    land = ys < coast[None, :]
    w.update(land=land)
    isl.sea(t)
    t.fill("grass", 0, 0, W, H, picture_of(land))
    beach = land & (ys > coast[None, :] - 44 - 8 * np.sin(xs / 61))
    paint(t, beach, SAND, rim=(196, 170, 112, 255), light=(238, 218, 164, 255))
    # what each gate leads to starts behind it
    zones = {"desert": blob(t, 200, 720, 290, 190, 3), "space": blob(t, 200, 1292, 270, 178, 5)}
    zones["desert"] |= t.drawing(("box", 0, 560, 160, 900)) & land
    zones["space"] |= t.drawing(("box", 0, 1180, 130, 1440)) & land
    zones["desert"] &= ys > TERRACE + 44
    cover(t, zones["desert"], SAND, rim=(214, 186, 128, 255), under=(150, 128, 84, 255))
    cover(t, zones["space"], CONCRETE, rim=(196, 202, 212, 255), under=(98, 104, 116, 255))
    earth = blob(t, 1980, 720, 210, 128, 9)
    cover(t, earth, DIRT, rim=(150, 122, 90, 255), under=(104, 92, 66, 255))
    # the high ground at the back
    terrace = ys < TERRACE
    way = t.drawing(("box", 200, 418, 2040, TERRACE), ("box", MID - 260, 300, MID + 260, TERRACE)) & terrace
    # the paths
    outer = ellipse(t, CX, CY, RX + MOAT + 92, RY + MOAT + 84)
    moat = ellipse(t, CX, CY, RX + MOAT, RY + MOAT) & ~ellipse(t, CX, CY, RX, RY)
    island = ellipse(t, CX, CY, RX, RY)
    paths = outer | t.drawing(("box", 260, AVENUE - 44, 1980, AVENUE + 44), ("box", MID - 60, TERRACE, MID + 60, 1700), ("box", 252, SOUTH - 44, 1988, SOUTH + 44), ("box", MID - 250, SOUTH + 40, MID + 250, 1716))
    for x, base, _ in GATES.values():
        paths |= t.drawing(("box", x - 46, base - 40, x + 46, base + 80))
    for x, base in ((640, 838), (1600, 838)):
        paths |= t.drawing(("box", x - 40, base - 4, x + 40, AVENUE))
    for x, base in ((660, 1408), (1580, 1408)):
        paths |= t.drawing(("box", x - 40, base - 4, x + 40, SOUTH))
    paths &= ~moat & land & ~terrace
    paint(t, paths | way, plaza_tile())
    ring = ellipse(t, CX, CY, RX - 12, RY - 11) & ~ellipse(t, CX, CY, RX - 74, RY - 66)
    paint(t, ring, tile(1), rim=(180, 120, 104, 255))
    paint(t, ellipse(t, CX, CY, RX - 98, RY - 88), tile(3), rim=(186, 146, 80, 255))
    paint(t, t.drawing(("box", MID - 34, TERRACE + 60, MID + 34, CY - RY - MOAT - 26), ("box", MID - 34, CY + RY + MOAT + 26, MID + 34, 1704)), tile(2, 48), rim=(96, 128, 180, 255))
    # the runway
    px = np.array(t.ground)
    strip = (ys > RUNWAY[0]) & (ys < RUNWAY[1]) & (xs > 90) & (xs < W - 90)
    px[strip] = ASPHALT
    edge = strip & ~(shift(strip, 5, 0) & shift(strip, -5, 0) & shift(strip, 0, 5) & shift(strip, 0, -5))
    px[edge] = PAINT
    px[rocks.edge_of(strip)] = (64, 70, 80, 255)
    t.ground = Image.fromarray(px)
    d = ImageDraw.Draw(t.ground)
    for x in list(range(330, MID - 170, 70)) + list(range(MID + 170, W - 330, 70)):
        d.rectangle((x, 1787, x + 34, 1792), fill=PAINT)
    for x in (120, W - 176):
        for y in range(RUNWAY[0] + 14, RUNWAY[1] - 14, 14):
            d.rectangle((x, y, x + 56, y + 6), fill=PAINT)
    # the water round the island and its bridges
    t.fill("pond", 0, 0, W, H, picture_of(moat))
    px = np.array(t.ground)
    px[moat & ~shift(moat, 0, 9)] = (196, 182, 156, 255)
    px[moat & shift(moat, 0, 9) & ~shift(moat, 0, 11)] = (214, 238, 248, 255)
    for k in range(1, 6):
        px[(shift(moat, k, 0) | shift(moat, -k, 0) | shift(moat, 0, k) | shift(moat, 0, -k)) & ~moat] = (244, 236, 216, 255) if k > 1 else (120, 104, 92, 255)
    t.ground = Image.fromarray(px)
    for x0, y0, x1, y1 in ((MID - 46, CY - RY - MOAT - 8, MID + 46, CY - RY + 8), (MID - 46, CY + RY - 8, MID + 46, CY + RY + MOAT + 8)):
        bridge(t, x0, y0, x1, y1, True)
    for x0, x1 in ((CX - RX - MOAT - 8, CX - RX + 8), (CX + RX - 8, CX + RX + MOAT + 8)):
        bridge(t, x0, AVENUE - 44, x1, AVENUE + 44, False)
    # the wall of the terrace and the steps up
    face = quay_wall(t, terrace, 30)
    steps = drawn("64_elite_hall", 2, 236, 62)
    t.ground.alpha_composite(steps, (MID - 118, TERRACE - 20))
    t.open.append((MID - 96, TERRACE - 30, MID + 96, TERRACE + 48))
    t.take(MID - 130, TERRACE - 30, MID + 130, TERRACE + 60)
    t.face, t.moat, t.terrace = face, moat, terrace
    t.paths = paths | way | outer | strip
    t.grass = land & ~t.paths & ~moat & ~face & ~beach & ~zones["desert"] & ~zones["space"] & ~earth
    t.hard_later = t.paths
    t.phone = {"path": paths | way, "land": land, "sand": beach | zones["desert"], "slab": zones["space"] | strip, "wet": moat, "green": t.grass}
    back_row(t)
    middle(t)
    around(t)
    areas(t, zones)
    runway(t)
    dressing(t)
    woods(t)
    walls(t, land)
    marks(t)
    return t


def bridge(t, x0, y0, x1, y1, down):
    """Cream stone, with a gold ball on each corner."""
    deck = Image.new("RGBA", (x1 - x0, y1 - y0))
    deck.paste(t.pattern(plaza_tile(), deck.width, deck.height), (0, 0))
    d = ImageDraw.Draw(deck)
    for a in ((0, 0, 7, deck.height - 1), (deck.width - 8, 0, deck.width - 1, deck.height - 1)) if down else ((0, 0, deck.width - 1, 7), (0, deck.height - 8, deck.width - 1, deck.height - 1)):
        d.rectangle(a, fill=(250, 244, 226, 255), outline=(112, 96, 88, 255))
    t.ground.paste(deck, (x0, y0))
    for x in (x0 + 4, x1 - 4):
        for y in (y0 + 4, y1 + 2):
            ball = Image.new("RGBA", (14, 24))
            b = ImageDraw.Draw(ball)
            b.rectangle((2, 11, 11, 23), fill=(248, 238, 214, 255), outline=INK)
            b.ellipse((1, 0, 12, 12), fill=(246, 196, 70, 255), outline=INK)
            b.ellipse((4, 3, 7, 6), fill=(255, 238, 180, 255))
            t.build(ball, x, y + 4, depth=8, inset=2)
    t.open.append((x0 + 10, y0 - 10, x1 - 10, y1 + 10) if down else (x0 - 10, y0 + 6, x1 + 10, y1 - 10))
    t.take(x0 - 10, y0 - 20, x1 + 10, y1 + 10)


def back_row(t):
    """The Elite Hall, and the halls that were already here: shut, but too good to take down."""
    lit(t, "64_elite_hall", 1, 436, MID, 352, target="EX_Elite_Hall", size=(44, 14), colours=48)
    for side in (-1, 1):
        t.thing(drawn("64_elite_hall", 11, 62), MID + side * 262, 372, depth=30)
    for n, x, wide, name, words in (
            (1, 330, 108, "Tower", "It's shut. There's a note. \"The lift goes up. It has never said anything about down.\""),
            (2, 560, 176, "Pyramid", "It's shut, and dark. Somebody inside is saying \"Left. LEFT. Your other left.\""),
            (3, 1660, 134, "Palace", "It's shut. The Pokemon in here made all their own decisions. They decided to go home."),
            (5, 1910, 190, "Dome", "It's shut. You can hear one person clapping, a long way in.")):
        lit(t, "63_frontier_buildings", n, wide, x, 430, "118_night_frontier")
        t.read(name, words, x, 428, 70)
    snake = drawn("63_frontier_buildings", 4, 250)
    t.build(snake, 1600, 236, depth=70, glow=night_glow("63_frontier_buildings", "118_night_frontier", 4, snake.size))
    t.take(1470, 120, 1730, 246)


def middle(t):
    """The gold ball on its stone, and the stalls round it."""
    ball = drawn("17_hub", 4, 132)
    core = drawn("17_hub", 4, 132).crop((46, 42, 86, 92))
    t.ground.alpha_composite(ball, (CX - 66, CY - 66))
    t.over.alpha_composite(core.crop((0, 0, 40, 20)), (CX - 20, CY - 24))
    t.solid(CX - 20, CY - 6, 40, 26)
    t.take(CX - 70, CY - 70, CX + 70, CY + 70)
    t.read("Gold_Ball", "A big gold ball. It says \"DO NOT TOUCH\". It's covered in handprints.", CX, CY + 18, 60)
    for n, x, base, name, words in (
            (2, CX - 150, CY - 92, "Candyfloss", "Pink, white and blue candyfloss. The sign says \"SAME FLAVOUR. WE CHECKED.\""),
            (3, CX + 150, CY - 92, "Dumplings", "Little round dumplings. \"ONE EACH\", it says, and under that, \"YOU KNOW WHO YOU ARE\"."),
            (7, CX - 160, CY + 122, "Darts", "You have to hit the target. The prizes are other targets."),
            (8, CX + 160, CY + 122, "Raffle", "A raffle. First prize is a chair. Everybody wants the chair.")):
        t.thing(drawn("278_ex_stalls", n, 70), x, base, depth=34, glow=night_glow("278_ex_stalls", "298_night_ex_stalls", n, drawn("278_ex_stalls", n, 70).size))
        t.read(name, words, x, base - 2, 60)
    bunting(t, ((CX - 108, CY - 158), (CX - 62, CY - 176)), ((CX + 62, CY - 176), (CX + 108, CY - 158)))


def around(t):
    for sheet, n, wide, x, base, target in (("62_hub_buildings", 1, 156, 640, 838, "EX_Card_Shop"), ("62_hub_buildings", 4, 158, 1600, 838, "EX_Hotel")):
        lit(t, sheet, n, wide, x, base, "117_night_hub_buildings", target)
        for side in (-1, 1):
            lantern(t, x + side * 94, base + 10)
    cafe = lit(t, "62_hub_buildings", 3, 176, 660, 1408, "117_night_hub_buildings")
    t.read("Cafe", "The cafe's full. It's always full. Everybody's waiting for somebody else to get up.", 660, 1404, 80)
    lit(t, "62_hub_buildings", 2, 156, 1580, 1408, "117_night_hub_buildings")
    booth = drawn("17_hub", 3, 132)
    t.thing(booth, MID - 176, 1648, depth=70, glow=night_glow("17_hub", "104_night_hub", 3, booth.size))
    for x in (570, 750, 1490, 1670):
        lantern(t, x, 1424)


def areas(t, zones):
    for name, (x, base, n) in GATES.items():
        gate = drawn("18_gates", n, 142)
        x0, y0 = round(x - gate.width / 2), base - gate.height
        glow = night_glow("18_gates", "105_night_gates", n, gate.size)
        low = round(gate.height * 0.62)
        t.ground.alpha_composite(gate.crop((0, low, gate.width, gate.height)), (x0, y0 + low))
        t.over.alpha_composite(gate.crop((0, 0, gate.width, low)), (x0, y0))
        t.glow_ground.alpha_composite(glow.crop((0, low, gate.width, gate.height)), (x0, y0 + low))
        t.glow_over.alpha_composite(glow.crop((0, 0, gate.width, low)), (x0, y0))
        for side in (-1, 1):
            t.solid(x + side * 54 - 18, base - 44, 36, 40)
        t.solid(x - 40, base - 64, 80, 20)
        t.take(x - 80, base - gate.height - 4, x + 80, base + 60)
        t.door(name, x, base - 34, "below", (62, 16))
        t.open.append((x - 36, base - 44, x + 36, base + 60))
        for side in (-1, 1):
            lantern(t, x + side * 90, base + 8)
    d = lambda n, wide: drawn("67_desert_nature", n, wide)
    for n, wide, x, base in ((1, 44, 96, 660), (2, 40, 176, 800), (5, 32, 404, 760), (11, 58, 260, 690), (13, 40, 70, 830), (20, 62, 150, 640), (21, 62, 420, 660), (12, 40, 340, 640), (4, 38, 48, 740), (10, 34, 200, 720), (8, 30, 120, 740)):
        t.thing(d(n, wide), x, base, depth=14)
    t.take(20, 560, 470, 860)
    c = lambda n, wide: drawn("74_camp_things", n, wide)
    for n, wide, x, base in ((6, 92, 1830, 700), (6, 92, 2110, 720), (9, 46, 1970, 720), (4, 60, 2060, 640), (5, 60, 1880, 830), (11, 38, 1770, 760), (12, 38, 2170, 800), (3, 62, 2090, 836)):
        t.thing(c(n, wide), x, base, depth=18)
    t.light(1970, 706, 2.2, 0.7)
    s = lambda n, wide: drawn("77_space_base", n, wide)
    for n, wide, x, base in ((3, 74, 90, 1300), (4, 74, 390, 1330), (10, 62, 200, 1240), (8, 66, 96, 1400), (9, 44, 330, 1240)):
        t.thing(s(n, wide), x, base, depth=26)
    t.take(0, 1140, 460, 1440)
    o = lambda sheet, n, wide: drawn(sheet, n, wide)
    for sheet, n, wide, x, base in (("80_old_city_more", 1, 118, 2110, 1316), ("80_old_city_more", 6, 122, 1816, 1300), ("22_old_city", 1, 82, 1962, 1300), ("22_old_city", 7, 66, 2050, 1352), ("22_old_city", 7, 66, 1860, 1372),
                                    ("22_old_city", 7, 62, 2190, 1372), ("22_old_city", 5, 20, 1898, 1320), ("22_old_city", 5, 20, 2026, 1320)):
        im = o(sheet, n, wide)
        t.thing(im, x, base, depth=round(im.height * 0.4))


def runway(t):
    arch = drawn("279_ex_gates", 2, 128)
    base = 1716
    x0 = MID - 64
    low = round(arch.height * 0.5)
    t.ground.alpha_composite(arch.crop((0, low, 128, arch.height)), (x0, base - arch.height + low))
    t.over.alpha_composite(arch.crop((0, 0, 128, low)), (x0, base - arch.height))
    for side in (-1, 1):
        t.solid(MID + side * 50 - 12, base - 24, 24, 20)
    t.take(x0, base - arch.height, x0 + 128, base + 6)
    for side in (-1, 1):
        for k in range(3):
            t.thing(drawn("279_ex_gates", 6 + k, 28), MID + side * (110 + 44 * k), 1716, depth=8)
    im = plane_picture()
    x, base = MID + 176, 1836
    t.ground.alpha_composite(Image.new("RGBA", (170, 10), (30, 26, 48, 70)), (x - 88, base - 10))
    t.build(im, x, base, depth=34, inset=8)
    t.take(x - 110, base - 110, x + 110, base + 10)
    for x in range(140, W - 120, 160):
        for y in (RUNWAY[0] - 2, RUNWAY[1] + 12):
            if t.free(x - 8, y - 12, x + 8, y + 2):
                light = Image.new("RGBA", (10, 12))
                d = ImageDraw.Draw(light)
                d.rectangle((3, 6, 6, 11), fill=(90, 96, 110, 255), outline=INK)
                d.ellipse((1, 0, 8, 7), fill=(110, 196, 240, 255), outline=INK)
                glow = Image.new("RGBA", (10, 12))
                ImageDraw.Draw(glow).ellipse((2, 1, 7, 6), fill=(150, 226, 255, 255))
                t.build(light, x, y, depth=6, inset=2, glow=glow)
                t.light(x, y - 6, 0.9, 0.5)


def dressing(t):
    """Fountains, boards, flower boxes, benches, lamps: always in the same few places."""
    for side in (-1, 1):
        t.thing(drawn("281_ex_decor", 2, 76), MID + side * 176, 470, depth=26)
        t.thing(drawn("281_ex_decor", 7, 92), MID + side * 170, 1482, depth=20)
        for y in (640, 1440):
            t.thing(drawn("281_ex_decor", 4 if side < 0 else 9, 54), MID + side * 102, y, depth=14)
        for dx, dy in ((358, -210), (358, 214), (214, -300), (214, 316)):
            lantern(t, CX + side * dx, CY + dy)
        for x in (330, 470, 800):
            lantern(t, MID + side * x, SOUTH + 60)
        for x in (520, 700):
            lantern(t, MID + side * x, AVENUE - 56)
        for y in (560, 690):
            lantern(t, MID + side * 78, y)
        lantern(t, MID + side * 128, 448)
        for x in (440, 690, 900):
            lantern(t, MID + side * x, 482)
    board = drawn("281_ex_decor", 1, 84)
    t.thing(board, MID + 190, 1648, depth=16)
    for i, c in enumerate(((226, 74, 66), (250, 204, 74), (72, 132, 214), (92, 176, 98))):
        x = MID + 190 - 26 + i % 2 * 30
        y = 1648 - board.height + 18 + i // 2 * 30
        ImageDraw.Draw(t.over).rounded_rectangle((x, y, x + 20, y + 22), 3, outline=c + (255,), width=2)
    t.read("Scoreboard", "The scoreboard. Four empty boxes, for four badges. Somebody's drawn it all by hand, and rubbed it out a lot.", MID + 190, 1646, 80)
    bench = drawn("15_lookout", 4, 44)
    for x, y in ((MID - 300, CY - 268), (MID + 300, CY - 268), (480, AVENUE - 56), (1760, AVENUE - 56), (900, SOUTH - 58), (1340, SOUTH - 58), (820, 466), (1420, 466)):
        if t.free(x - 24, y - 20, x + 24, y + 4):
            t.thing(bench, x, y, depth=10)
    flowers(t, (520, 900, 3), (780, 900, 1), (1470, 900, 5), (1730, 900, 3), (540, 1470, 5), (780, 1470, 1), (1450, 1470, 3), (1700, 1470, 1), (860, 640, 3), (1380, 640, 5), (930, 700, 1), (1310, 700, 1), (480, 1640, 3), (720, 1660, 5), (1560, 1660, 1), (1800, 1640, 3))


def woods(t):
    """Trees close the edges and stand about on the lawns."""
    grass = t.grass
    ys, xs = np.indices((H, W))
    leafy = ("round", "round_dark", "oak", "oak_dark", "small", "small_dark")
    t.grass = grass & ((ys < 300) | (xs < 60) | (xs > W - 60))
    for _ in range(9):
        t.grow(leafy, 24, 60, W - 24, 1700, 42, 34, 0.8, keep=17, loose=16, tall=38)
    t.grass = grass & (ys > 560) & (ys < 860) & (xs > 1700)
    for _ in range(3):
        t.grow(("oak", "oak_dark", "round_dark", "pine", "pine_broad"), 1720, 600, W - 24, 860, 54, 44, 0.8, keep=22, loose=12, tall=54)
    t.grass = grass & (ys > 1140) & (ys < 1440) & (xs > 1700)
    for _ in range(3):
        t.grow(("blossom", "blossom", "pink_small", "round"), 1720, 1160, W - 24, 1440, 54, 44, 0.7, keep=22, loose=12, tall=54)
    t.grass = grass
    t.grow(leafy, 480, 560, 1000, 960, 120, 90, 0.5)
    t.grow(leafy, 1240, 560, 1720, 960, 120, 90, 0.5)
    t.grow(leafy, 480, 1080, 780, 1500, 120, 90, 0.5)
    t.grow(leafy, 1460, 1080, 1760, 1500, 120, 90, 0.5)
    t.grow(leafy, 60, 1630, 820, 1700, 90, 60, 0.6)
    t.grow(leafy, 1440, 1630, W - 60, 1700, 90, 60, 0.6)
    t.grow(("palm_tall", "palm_mid", "palm_low"), 60, 1880, W - 60, 1920, 170, 60, 0.8)
    beach = ("palm_mid", "palm_low", "palm_tall")
    for x in range(90, W - 60, 210):
        u = x + t.rng.randint(-40, 40)
        if t.free(u - 30, 1840, u + 30, 1912):
            t.plant(t.rng.choice(beach), u, 1908)


def walls(t, land):
    shut = ~land | t.face | t.moat
    shut |= t.terrace & ~shift(t.terrace, 0, -8)
    ys, xs = np.indices((H, W))
    shut |= (ys > SHORE - 14) | (ys < 150) | (xs < 28) | (xs > W - 28)
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    # behind the gates is only there to be looked at
    for x0, y0, x1, y1 in ((0, 540, 470, 838), (1730, 540, W, 838), (0, 1120, 470, 1420), (1730, 1120, W, 1420)):
        shut[y0:y1, x0:x1] = True
    t.block(picture_of(shut), 8)
    t.fishing.append(("Fish_Down", MID, SHORE - 22, 900, 26))
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)


def marks(t):
    for name, at in {"Plane_Arrival": (MID + 60, 1800), "Welcome": (MID, 1650), "Scott": (MID - 176, 1668), "Pilot": (MID + 66, 1840), "Pilot_2": (MID - 180, 1800),
                     "Queue_1": (MID + 214, CY + 146), "Queue_2": (MID + 190, CY + 178), "Queue_3": (MID + 160, CY + 164), "Queue_4": (MID + 130, CY + 158), "Queue_5": (MID + 100, CY + 150), "Queue_End": (MID + 72, CY + 140),
                     "Scoreboard_Mark": (MID + 170, 1660), "Hall_Steps": (MID, TERRACE + 74), "Hall_Front": (MID, 420), "Meet": (MID, 1470)}.items():
        t.marker(name, *at)
    spots = [(560, 990), (740, 1000), (900, 900), (900, 1120), (1340, 900), (1340, 1120), (1500, 1000), (1690, 990), (420, 1010), (1840, 1010), (1010, 940), (1230, 940), (1010, 1080), (1190, 1100), (420, 1560), (600, 1570), (760, 1560),
             (860, 1590), (1450, 1604), (1480, 1560), (1660, 1570), (1820, 1560), (1030, 690), (1210, 690), (460, 466), (780, 470), (1460, 470), (1760, 466), (1000, 460), (1240, 460), (1010, 1660), (1240, 1664), (700, 1690), (1500, 1690)]
    for i, at in enumerate(spots, 1):
        t.marker("Spot_%d" % i, *at)
    t.person("MR.DEBUG", MID + 90, 1630)


MAPS = {"EX_Hub": hub}
