"""The EX League's plaza, in the middle of the ring of maps: a round island in a moat, the Elite Hall at the top of the
steps, the closed halls of the last competition along the back, and five ways out: a gate to space beside the hall, the
desert's on the left, the camp's on the right, and at the bottom the arch to the airfield and the gate to the city.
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
from town_kit import soften

W, H, MID = 1760, 1600, 880
INK = (52, 40, 48, 255)
CX, CY = MID, 866
RX, RY = 244, 208                   # the island in the middle
MOAT = 52
TERRACE = 480
AVENUE, SOUTH = CY, 1296
## map -> (middle, foot, which gate); the first three are walked through upwards, the last two downwards
GATES = {"EX_Desert": (140, 806, 1), "EX_Camp": (1620, 806, 2), "EX_Space": (512, 420, 3), "EX_City": (1290, 1500, 4)}
AIRFIELD = (470, 1500)
## card shop, hotel, cafe, exchange
SHOPS = ((326, 770), (1434, 770), (330, 1170), (1430, 1170))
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


def hub():
    t = City("EX_Hub", W // 16, H // 16, seed=31)
    t.spawn = (MID, 1400)
    t.start()
    w, t.open = t.where, []
    ys, xs = np.indices((H, W))
    w.update(land=np.ones((H, W), bool))
    t.fill("grass", 0, 0, W, H)
    # what each gate leads to starts behind it
    desert = (blob(t, 110, 660, 170, 124, 3) | t.drawing(("box", 0, 560, 90, 800))) & (ys > TERRACE + 44)
    earth = (blob(t, 1650, 660, 170, 124, 9) | t.drawing(("box", W - 90, 560, W, 800))) & (ys > TERRACE + 44)
    moon = blob(t, 512, 280, 124, 100, 5) & (ys < 420)
    slab = blob(t, AIRFIELD[0], 1560, 150, 70, 7) & (ys > 1470)
    cover(t, desert, SAND, rim=(214, 186, 128, 255), under=(150, 128, 84, 255))
    cover(t, moon, CONCRETE, rim=(196, 202, 212, 255), under=(98, 104, 116, 255))
    cover(t, slab, CONCRETE, rim=(196, 202, 212, 255), under=(98, 104, 116, 255))
    cover(t, earth, DIRT, rim=(150, 122, 90, 255), under=(104, 92, 66, 255))
    # the high ground at the back
    terrace = ys < TERRACE
    way = t.drawing(("box", 100, 404, W - 100, TERRACE), ("box", MID - 240, 330, MID + 240, TERRACE), ("box", 466, 330, 558, TERRACE)) & terrace
    # the paths
    outer = ellipse(t, CX, CY, RX + MOAT + 84, RY + MOAT + 76)
    moat = ellipse(t, CX, CY, RX + MOAT, RY + MOAT) & ~ellipse(t, CX, CY, RX, RY)
    paths = outer | t.drawing(("box", 92, AVENUE - 44, W - 92, AVENUE + 44), ("box", MID - 60, TERRACE, MID + 60, 1420), ("box", 170, SOUTH - 44, W - 170, SOUTH + 44),
                              ("box", MID - 250, SOUTH + 30, MID + 250, 1460), ("box", AIRFIELD[0] - 48, SOUTH, AIRFIELD[0] + 48, H), ("box", 1290 - 48, SOUTH, 1290 + 48, H))
    for x, base in ((140, 806), (1620, 806)):
        paths |= t.drawing(("box", x - 46, base - 40, x + 46, base + 80))
    for x, base in SHOPS:
        paths |= t.drawing(("box", x - 40, base - 4, x + 40, AVENUE if base < AVENUE else SOUTH))
    paths &= ~moat & ~terrace
    paint(t, paths | way, plaza_tile())
    ring = ellipse(t, CX, CY, RX - 12, RY - 11) & ~ellipse(t, CX, CY, RX - 70, RY - 62)
    paint(t, ring, tile(1), rim=(180, 120, 104, 255))
    paint(t, ellipse(t, CX, CY, RX - 94, RY - 84), tile(3), rim=(186, 146, 80, 255))
    paint(t, t.drawing(("box", MID - 34, TERRACE + 56, MID + 34, CY - RY - MOAT - 22), ("box", MID - 34, CY + RY + MOAT + 22, MID + 34, 1440)), tile(2, 48), rim=(96, 128, 180, 255))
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
    t.paths = paths | way | outer
    t.grass = ~t.paths & ~moat & ~face & ~desert & ~moon & ~earth & ~slab
    t.hard_later = t.paths
    t.phone = {"path": paths | way, "land": w["land"], "sand": desert, "slab": moon | slab, "wet": moat, "green": t.grass}
    back_row(t)
    middle(t)
    around(t)
    ways_out(t)
    dressing(t)
    woods(t)
    walls(t)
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
    lit(t, "64_elite_hall", 1, 420, MID, 340, target="EX_Elite_Hall", size=(44, 14), colours=48)
    for side in (-1, 1):
        t.thing(drawn("64_elite_hall", 11, 58), MID + side * 250, 366, depth=30)
    for n, x, wide, name, words in (
            (1, 136, 104, "Tower", "It's shut. There's a note. \"The lift goes up. It has never said anything about down.\""),
            (2, 310, 168, "Pyramid", "It's shut, and dark. Somebody inside is saying \"Left. LEFT. Your other left.\""),
            (3, 1220, 128, "Palace", "It's shut. The Pokemon in here made all their own decisions. They decided to go home."),
            (5, 1402, 184, "Dome", "It's shut. You can hear one person clapping, a long way in.")):
        lit(t, "63_frontier_buildings", n, wide, x, 414, "118_night_frontier")
        t.read(name, words, x, 412, 70)
    snake = drawn("63_frontier_buildings", 4, 216)
    t.build(snake, 1612, 408, depth=60, glow=night_glow("63_frontier_buildings", "118_night_frontier", 4, snake.size))
    t.take(1500, 408 - snake.height - 6, 1724, 416)
    t.read("Pike", "It's shut. The queue goes in at the head and comes out at the tail. Nobody will say what's in the middle.", 1612, 406, 80)


def stall(t, n, x, base, name, words):
    im = drawn("278_ex_stalls", n, 70)
    t.thing(im, x, base, depth=34, glow=night_glow("278_ex_stalls", "298_night_ex_stalls", n, im.size))
    t.read(name, words, x, base - 2, 60)


def middle(t):
    """The gold ball on its stone, and the stalls round it."""
    ball = drawn("17_hub", 4, 132)
    core = drawn("17_hub", 4, 132).crop((46, 42, 86, 92))
    t.ground.alpha_composite(ball, (CX - 66, CY - 66))
    t.over.alpha_composite(core.crop((0, 0, 40, 20)), (CX - 20, CY - 24))
    t.solid(CX - 20, CY - 6, 40, 26)
    t.take(CX - 70, CY - 70, CX + 70, CY + 70)
    t.read("Gold_Ball", "A big gold ball. It says \"DO NOT TOUCH\". It's covered in handprints.", CX, CY + 18, 60)
    stall(t, 2, CX - 140, CY - 78, "Candyfloss", "Pink, white and blue candyfloss. The sign says \"SAME FLAVOUR. WE CHECKED.\"")
    stall(t, 3, CX + 140, CY - 78, "Dumplings", "Little round dumplings. \"ONE EACH\", it says, and under that, \"YOU KNOW WHO YOU ARE\".")
    stall(t, 7, CX - 144, CY + 110, "Darts", "You have to hit the target. The prizes are other targets.")
    stall(t, 8, CX + 144, CY + 110, "Raffle", "A raffle. First prize is a chair. Everybody wants the chair.")
    bunting(t, ((CX - 100, CY - 140), (CX - 58, CY - 156)), ((CX + 58, CY - 156), (CX + 100, CY - 140)))


def around(t):
    (x1, b1), (x2, b2), (x3, b3), (x4, b4) = SHOPS
    for n, wide, x, base, target in ((1, 152, x1, b1, "EX_Card_Shop"), (4, 154, x2, b2, "EX_Hotel")):
        lit(t, "62_hub_buildings", n, wide, x, base, "117_night_hub_buildings", target)
        for side in (-1, 1):
            lantern(t, x + side * 90, base + 10)
    lit(t, "62_hub_buildings", 3, 170, x3, b3, "117_night_hub_buildings")
    t.read("Cafe", "The cafe's full. It's always full. Everybody's waiting for somebody else to get up.", x3, b3 - 4, 80)
    lit(t, "62_hub_buildings", 2, 152, x4, b4, "117_night_hub_buildings")
    for x in (x3 - 94, x3 + 94, x4 - 90, x4 + 90):
        lantern(t, x, b3 + 14)
    booth = drawn("17_hub", 3, 128)
    t.thing(booth, MID - 172, 1408, depth=70, glow=night_glow("17_hub", "104_night_hub", 3, booth.size))
    stall(t, 1, 650, 1258, "Toffee_Apples", "Toffee apples. \"NOT RESPONSIBLE FOR TEETH.\"")
    stall(t, 5, 1110, 1258, "Goldeen", "Win a Goldeen! They look calm. They've all been won before.")
    stall(t, 4, 250, 1258, "Lanterns", "Paper lanterns. You're supposed to write a wish on one. This one says \"a bigger lantern\".")
    stall(t, 6, 1510, 1258, "Hoops", "You have to throw a hoop over a bottle. The bottle's bigger than the hoop.")


def standing(t, im, glow, x, base, legs, door):
    """Something the road goes through: its feet stand on the ground, its top over whoever walks under it."""
    low = round(im.height * 0.6)
    x0, y0 = round(x - im.width / 2), base - im.height
    t.ground.alpha_composite(im.crop((0, low, im.width, im.height)), (x0, y0 + low))
    t.over.alpha_composite(im.crop((0, 0, im.width, low)), (x0, y0))
    if glow is not None:
        t.glow_ground.alpha_composite(glow.crop((0, low, im.width, im.height)), (x0, y0 + low))
        t.glow_over.alpha_composite(glow.crop((0, 0, im.width, low)), (x0, y0))
    for side in (-1, 1):
        t.solid(x + side * legs - 18, base - 44, 36, 40)
    t.take(x - im.width / 2 - 8, y0 - 4, x + im.width / 2 + 8, base + 50)
    if door:
        t.door(door, x, base - 34, "below", (62, 16))
        t.solid(x - 40, base - 64, 80, 20)
    t.open.append((x - 36, base - 44, x + 36, base + 60))


def ways_out(t):
    for name, (x, base, n) in GATES.items():
        gate = drawn("18_gates", n, 138)
        standing(t, gate, night_glow("18_gates", "105_night_gates", n, gate.size), x, base, 53, name if n < 4 else None)
        for side in (-1, 1):
            lantern(t, x + side * 88, base + 8)
    standing(t, drawn("279_ex_gates", 2, 128), None, *AIRFIELD, 50, None)
    for x, name in ((AIRFIELD[0], "EX_Airfield"), (1290, "EX_City")):
        t.door(name, x, H - 14, "above", (92, 16))
        t.open.append((x - 44, 1440, x + 44, H))
    for side in (-1, 1):
        for k in range(3):
            t.thing(drawn("279_ex_gates", 6 + k, 28), AIRFIELD[0] + side * (92 + 34 * k), 1500, depth=8)
    d = lambda n, wide: drawn("67_desert_nature", n, wide)
    for n, wide, x, base in ((1, 44, 40, 620), (2, 40, 236, 690), (11, 56, 176, 606), (13, 38, 50, 740), (20, 58, 96, 580), (12, 36, 226, 600), (4, 36, 30, 700), (10, 32, 112, 654), (21, 58, 262, 640)):
        t.thing(d(n, wide), x, base, depth=14)
    c = lambda n, wide: drawn("74_camp_things", n, wide)
    for n, wide, x, base in ((6, 88, 1570, 634), (6, 88, 1704, 654), (9, 44, 1638, 664), (4, 56, 1712, 590), (11, 34, 1508, 700), (12, 34, 1716, 752), (3, 50, 1712, 712)):
        t.thing(c(n, wide), x, base, depth=18)
    t.light(1638, 650, 2.2, 0.7)
    s = lambda n, wide: drawn("77_space_base", n, wide)
    for n, wide, x, base in ((3, 70, 436, 250), (10, 58, 590, 240), (9, 42, 512, 216)):
        t.thing(s(n, wide), x, base, depth=26)
    for sheet, n, wide, x, base in (("80_old_city_more", 6, 116, 1424, 1520), ("22_old_city", 7, 62, 1382, 1420), ("22_old_city", 7, 62, 1196, 1440), ("22_old_city", 5, 20, 1206, 1530), ("22_old_city", 5, 20, 1372, 1540), ("22_old_city", 7, 66, 1530, 1530)):
        im = drawn(sheet, n, wide)
        t.thing(im, x, base, depth=round(im.height * 0.4))


def dressing(t):
    """Fountains, boards, flower boxes, benches, lamps: always in the same few places."""
    for side in (-1, 1):
        t.thing(drawn("281_ex_decor", 2, 72), MID + side * 170, 452, depth=26)
        t.thing(drawn("281_ex_decor", 7, 88), MID + side * 124, 1246, depth=20)
        t.thing(drawn("281_ex_decor", 4 if side < 0 else 9, 52), MID + side * 100, 570, depth=14)
        for dx, dy in ((328, -196), (328, 196), (196, -270), (196, 280)):
            lantern(t, CX + side * dx, CY + dy)
        for x in (330, 560, 690):
            lantern(t, MID + side * x, SOUTH + 60)
        for x in (470, 620):
            lantern(t, MID + side * x, AVENUE + 62)
        lantern(t, MID + side * 78, 540)
        lantern(t, MID + side * 122, 430)
        for x in (330, 520, 690):
            lantern(t, MID + side * x, 464)
    board = drawn("281_ex_decor", 1, 84)
    bx, by = MID + 176, 1408
    t.thing(board, bx, by, depth=16)
    for i, c in enumerate(((226, 74, 66), (250, 204, 74), (72, 132, 214), (92, 176, 98))):
        x = bx - 26 + i % 2 * 30
        y = by - board.height + 18 + i // 2 * 30
        ImageDraw.Draw(t.over).rounded_rectangle((x, y, x + 20, y + 22), 3, outline=c + (255,), width=2)
    t.read("Scoreboard", "The scoreboard. Four empty boxes, for four badges. Somebody's drawn it all by hand, and rubbed it out a lot.", bx, by - 2, 80)
    bench = drawn("15_lookout", 4, 44)
    for x, y in ((MID - 280, CY - 232), (MID + 280, CY - 232), (460, AVENUE + 62), (1300, AVENUE + 62), (640, 448), (1120, 448)):
        if t.free(x - 24, y - 20, x + 24, y + 4):
            t.thing(bench, x, y, depth=10)
    flowers(t, (440, 800, 3), (1320, 800, 5), (470, 1200, 5), (1290, 1200, 3), (740, 570, 3), (1020, 570, 5), (380, 1400, 1), (620, 1440, 3), (1130, 1400, 5), (200, 940, 1), (1560, 940, 3), (560, 620, 1), (1200, 620, 1))


def woods(t):
    """Trees close the edges and stand about on the lawns."""
    grass = t.grass
    ys, xs = np.indices((H, W))
    leafy = ("round", "round_dark", "oak", "oak_dark", "small", "small_dark")
    t.grass = grass & ((ys < 290) | (xs < 60) & (ys > 900) | (xs > W - 60) & (ys > 900) | (ys > 1440) & ((xs < 330) | ((xs > 610) & (xs < 1150)) | (xs > 1480)) | (ys > 1360) & ((xs < 200) | (xs > W - 180)))
    for _ in range(9):
        t.grow(leafy, 14, 50, W - 14, H - 4, 40, 32, 0.85, keep=16, loose=14, tall=38)
    t.grass = grass & (ys > 540) & (ys < 800) & (xs > 1480)
    for _ in range(3):
        t.grow(("oak", "oak_dark", "round_dark", "pine", "pine_broad"), 1490, 560, W - 14, 800, 54, 44, 0.8, keep=22, loose=12, tall=54)
    t.grass = grass & (ys > 1360) & (xs > 1100)
    for _ in range(3):
        t.grow(("blossom", "blossom", "pink_small", "round"), 1110, 1380, W - 30, H - 6, 52, 42, 0.7, keep=22, loose=12, tall=54)
    t.grass = grass
    t.grow(leafy, 250, 540, 700, 800, 110, 84, 0.5)
    t.grow(leafy, 1060, 540, 1500, 800, 110, 84, 0.5)
    t.grow(leafy, 90, 960, 560, 1240, 110, 84, 0.5)
    t.grow(leafy, 1200, 960, W - 90, 1240, 110, 84, 0.5)


def walls(t):
    shut = t.face | t.moat
    shut |= t.terrace & ~shift(t.terrace, 0, -8)
    ys, xs = np.indices((H, W))
    shut |= (ys < 150) | (xs < 24) | (xs > W - 24) | (ys > H - 60)
    # behind the gates is only there to be looked at
    for x0, y0, x1, y1 in ((0, 540, 296, 746), (1464, 540, W, 746), (380, 130, 640, 356)):
        shut[y0:y1, x0:x1] = True
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)


def marks(t):
    for name, at in {"From_Airfield": (470, 1370), "Welcome": (MID, 1390), "Scott": (MID - 172, 1430),
                     "Queue_1": (MID + 206, CY + 82), "Queue_2": (MID + 192, CY + 106), "Queue_3": (MID + 168, CY + 126), "Queue_4": (MID + 140, CY + 134), "Queue_5": (MID + 112, CY + 142), "Queue_End": (MID + 84, CY + 146),
                     "Scoreboard_Mark": (MID + 158, 1424), "Hall_Steps": (MID, TERRACE + 70), "Hall_Front": (MID, 400), "Meet": (MID, 1310)}.items():
        t.marker(name, *at)
    spots = [(330, 850), (440, 880), (700, 780), (700, 950), (1060, 780), (1060, 950), (1320, 880), (1440, 850), (220, 880), (1540, 880), (790, 800), (970, 800), (790, 940), (960, 950), (250, 1290), (360, 1310), (470, 1290),
             (570, 1310), (1190, 1310), (1290, 1290), (1400, 1310), (1510, 1290), (800, 620), (960, 620), (214, 454), (400, 446), (1290, 446), (1500, 440), (780, 430), (980, 430), (820, 1430), (960, 1430), (600, 1330), (1160, 1330),
             (520, 700), (1240, 700), (520, 1040), (1240, 1040), (730, 1180), (1030, 1180), (820, 1364), (950, 1370)]
    for i, at in enumerate(spots, 1):
        t.marker("Spot_%d" % i, *at)
    t.person("MR.DEBUG", MID + 90, 1360)


MAPS = {"EX_Hub": hub}
