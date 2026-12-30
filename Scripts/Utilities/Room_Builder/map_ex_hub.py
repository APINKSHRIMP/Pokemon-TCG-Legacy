"""The EX League's plaza, in the middle of the ring of maps. The left half is the right half in a mirror: the Elite Hall at
the top of the steps with the closed halls of the last competition beside it, a square with a ring of water in the middle,
two streets with the shops and stalls along them, and five gates: space beside the hall, the desert's on the left, the
camp's on the right, the airfield's and the old city's at the bottom.
"""
import math

import numpy as np
from PIL import ImageDraw

import rocks
from city_kit import City, drawn, lit_windows, picture_of, shift
from drawn import things
from map_goldridge import night_glow
from room_kit import Image
from town_kit import ch, flower, ramp, recolour, soften

W, H, MID = 1280, 1184, 640
INK = (52, 40, 48, 255)
BACK, TERRACE, WALL = 236, 316, 32          # the foot of the halls, the edge of their terrace, how high that is
CY = 600                                    # the middle of the square
ISLAND, MOAT, SQUARE = 136, 172, 232        # half as wide as each is; their corners are cut off
AVENUE = (CY - 36, CY + 36)
SOUTH = (868, 940)
SIDE = (60, 124)                            # the street along the left edge (and the right)
YARD = (500, 940, 780, 1092)
GATE_WIDE = 84
## map -> (middle, foot, which gate); the first three are walked through upwards, the last one downwards
GATES = {"EX_Desert": (92, 500, 1), "EX_Camp": (W - 92, 500, 2), "EX_Space": (452, BACK + 6, 3), "EX_City": (890, 1092, 4)}
AIRFIELD = (390, 1092)
## card shop, hotel, cafe, exchange
SHOPS = ((236, 560), (W - 236, 560), (236, 864), (W - 236, 864))
STALLS = (340, 412, W - 412, W - 340)
KIOSK, BOARD = (564, 1016), (716, 1016)
CONCRETE = soften(drawn("34_quay_set", 12, 32, 32).convert("RGB").convert("RGBA"), 0.45)
STREET = recolour(ch(21, 64, 23, 66, False), ramp((0, (120, 104, 90)), (140, (196, 178, 150)), (190, (232, 218, 190)), (255, (250, 242, 224))))
COBBLE = ch(4, 52, 8, 54, False)
KERB = ((120, 104, 92, 255), (250, 244, 226, 255), (226, 212, 186, 255))


def tile(n, size=64, soft=0.45):
    """One of the League's own floor tiles."""
    im = things("280_ex_ground_tiles")[n - 1]
    edge = im.width // 14
    im = im.crop((edge, edge, im.width - edge, im.height - edge)).resize((size, size), Image.BOX)
    return soften(im.convert("RGB").convert("RGBA"), soft)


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


def octagon(t, cx, cy, half, cut=1.42):
    ys, xs = np.indices((t.h, t.w))
    u, v = abs(xs - cx), abs(ys - cy)
    return (u < half) & (v < half) & (u + v < half * cut)


def blob(t, cx, cy, rx, ry, seed):
    return rocks.rough_shape(t, [(cx + rx * math.cos(k), cy + ry * math.sin(k)) for k in np.linspace(0, 6.28, 24)], 0.22, 7, seed)


def lit(t, sheet, n, wide, cx, base, night="", target=None, depth=None, size=(22, 14), colours=40):
    """A drawn building, glowing at night the way its night picture does."""
    im = drawn(sheet, n, wide, colours=colours)
    glow = night_glow(sheet, night, n, im.size) if night else lit_windows(im, t.rng, 0.8)
    t.ground.alpha_composite(Image.new("RGBA", (im.width - 4, 6), (40, 32, 64, 80)), (round(cx - im.width / 2) + 4, base - 3))
    t.build(im, cx, base, depth=depth or round(im.height * 0.62), inset=3, glow=glow)
    t.take(cx - im.width / 2 - 6, base - im.height - 2, cx + im.width / 2 + 6, base + 8)
    if target:
        t.door(target, cx, base - 6, "below", size)
    return im


def lantern(t, x, base):
    """The League's lamps: cream stone with a yellow window."""
    im = drawn("281_ex_decor", 3, 13)
    px = np.asarray(im).astype(int)
    glow = np.zeros(px.shape, dtype=np.uint8)
    glow[(px[:, :, 3] > 200) & (px[:, :, 0] > 210) & (px[:, :, 0] > px[:, :, 2] + 60)] = (255, 236, 160, 255)
    t.build(im, x, base, depth=8, inset=2, glow=Image.fromarray(glow))
    t.take(x - 9, base - 12, x + 9, base + 4)
    t.light(x, base - 14, 2.2, 0.62)


def bunting(t, *points):
    """Little flags on a string between two posts."""
    d = ImageDraw.Draw(t.over)
    colours = ((226, 74, 66), (250, 204, 74), (72, 132, 214), (92, 176, 98))
    for (x0, y0), (x1, y1) in points:
        n = max(3, round(math.hypot(x1 - x0, y1 - y0) / 9))
        spots = []
        for k in range(n + 1):
            u = k / n
            spots.append((x0 + (x1 - x0) * u, y0 + (y1 - y0) * u + 9 * (1 - (2 * u - 1) ** 2)))
        d.line(spots, fill=INK, width=1)
        for k, (x, y) in enumerate(spots[1:-1]):
            d.polygon([(x - 3, y), (x + 3, y), (x, y + 6)], fill=colours[k % 4] + (255,), outline=INK)
        for x, y in ((x0, y0), (x1, y1)):
            post = Image.new("RGBA", (4, 30))
            p = ImageDraw.Draw(post)
            p.rectangle((0, 2, 3, 29), fill=(244, 232, 204, 255), outline=INK)
            p.rectangle((0, 0, 3, 3), fill=(244, 196, 72, 255), outline=INK)
            t.build(post, x, y + 30, depth=6, inset=1)


def both(x):
    return x, 2 * MID - x


def streets(t):
    """Where people walk: all of it straight and square, but for the cut corners of the middle."""
    x0, x1 = SIDE
    boxes = [(x0, AVENUE[0], W - x0, AVENUE[1]), (x0, SOUTH[0], W - x0, SOUTH[1]), (MID - 48, TERRACE, MID + 48, SOUTH[1]), YARD]
    for side in (lambda a, b: (a, b), lambda a, b: (W - b, W - a)):
        left, right = side(x0, x1)
        boxes.append((left, 408, right, SOUTH[1]))
        left, right = side(-2, x1)
        boxes.append((left, 408, right, 456))
        left, right = side(AIRFIELD[0] - 34, AIRFIELD[0] + 34)
        boxes.append((left, SOUTH[0], right, H + 2))
    for x, base in SHOPS:
        boxes.append((x - 24, base - 4, x + 24, base + 14))
    high = [(60, BACK, W - 60, TERRACE + 2), (GATES["EX_Space"][0] - 34, -2, GATES["EX_Space"][0] + 34, TERRACE)]
    return t.drawing(*[("box", *b) for b in boxes]), t.drawing(*[("box", *b) for b in high])


def lay(t, mask, pic):
    """Paving with a kerb: a dark line, a light one, and a shaded one inside."""
    px, stone = np.array(t.ground), np.array(t.pattern(pic, t.w, t.h))
    px[mask] = stone[mask]
    for k in (3, 2, 1):
        ring = mask & ~(shift(mask, k, 0) & shift(mask, -k, 0) & shift(mask, 0, k) & shift(mask, 0, -k) & shift(mask, k - 1, k - 1) & shift(mask, 1 - k, k - 1) & shift(mask, k - 1, 1 - k) & shift(mask, 1 - k, 1 - k))
        px[ring] = KERB[k - 1]
    t.ground = Image.fromarray(px)


def terrace_wall(t):
    """White coping and grey brick, the stone of Celeste Harbour. Gives back where the face is."""
    strip = ch(36.5, 68.5, 38.5, 1133 / 16, False)
    face = t.pattern(strip, W, strip.height)
    t.ground.paste(face, (0, TERRACE - strip.height + WALL))
    t.ground.alpha_composite(Image.new("RGBA", (W, 5), (40, 32, 64, 80)), (0, TERRACE + WALL))
    ys = np.indices((H, W))[0]
    return (ys >= TERRACE - 4) & (ys < TERRACE + WALL)


def water(t, moat):
    """The ring of water in its stone rim."""
    t.fill("pond", 0, 0, W, H, picture_of(moat))
    px = np.array(t.ground)
    around = np.zeros_like(moat)
    for k in range(1, 7):
        grown = moat.copy()
        for dx, dy in ((k, 0), (-k, 0), (0, k), (0, -k), (k - 1, k - 1), (1 - k, k - 1), (k - 1, 1 - k), (1 - k, 1 - k)):
            grown |= shift(moat, dx, dy)
        px[grown & ~moat & ~around] = {1: (112, 100, 96, 255), 5: (214, 202, 178, 255), 6: (112, 100, 96, 255)}.get(k, (250, 246, 232, 255))
        around |= grown & ~moat
    px[moat & ~shift(moat, 0, 7)] = (190, 178, 158, 255)
    px[moat & shift(moat, 0, 7) & ~shift(moat, 0, 8)] = (112, 100, 96, 255)
    px[moat & shift(moat, 0, 8) & ~shift(moat, 0, 10)] = (196, 232, 250, 255)
    t.ground = Image.fromarray(px)


def bridge(t, x0, y0, x1, y1, down):
    """Cream stone, with a gold ball on each corner."""
    deck = Image.new("RGBA", (x1 - x0, y1 - y0))
    deck.paste(t.pattern(STREET, deck.width, deck.height), (0, 0))
    d = ImageDraw.Draw(deck)
    for a in ((0, 0, 5, deck.height - 1), (deck.width - 6, 0, deck.width - 1, deck.height - 1)) if down else ((0, 0, deck.width - 1, 5), (0, deck.height - 6, deck.width - 1, deck.height - 1)):
        d.rectangle(a, fill=(250, 246, 232, 255), outline=(112, 100, 96, 255))
    t.ground.paste(deck, (x0, y0))
    for x in (x0 + 3, x1 - 3):
        for y in (y0 + 6, y1 + 1):
            ball = Image.new("RGBA", (10, 17))
            b = ImageDraw.Draw(ball)
            b.rectangle((1, 8, 8, 16), fill=(248, 238, 214, 255), outline=INK)
            b.ellipse((0, 0, 9, 9), fill=(246, 196, 70, 255), outline=INK)
            b.rectangle((3, 2, 4, 3), fill=(255, 238, 180, 255))
            t.build(ball, x, y, depth=7, inset=1)
    t.open.append((x0 + 8, y0 - 10, x1 - 8, y1 + 10) if down else (x0 - 10, y0 + 6, x1 + 10, y1 - 8))
    t.take(x0 - 8, y0 - 14, x1 + 8, y1 + 8)


def hub():
    t = City("EX_Hub", W // 16, H // 16, seed=31)
    t.spawn = (MID, 1060)
    t.start()
    t.open = []
    ys, xs = np.indices((H, W))
    t.where.update(land=np.ones((H, W), bool))
    t.fill("grass", 0, 0, W, H)
    low, high = streets(t)
    square, moat, island = octagon(t, MID, CY, SQUARE), octagon(t, MID, CY, MOAT) & ~octagon(t, MID, CY, ISLAND), octagon(t, MID, CY, ISLAND)
    yard = t.drawing(("box", *YARD))
    lay(t, low | square, STREET)
    lay(t, high, STREET)
    for part in (square, yard):
        stone = part & ~rocks.edge_of(part, 3)
        cobbles = np.array(t.pattern(COBBLE, W, H))
        px = np.array(t.ground)
        px[stone] = cobbles[stone]
        t.ground = Image.fromarray(px)
    carpet = t.drawing(("box", MID - 20, BACK + 2, MID + 20, TERRACE), ("box", MID - 20, CY + SQUARE + 4, MID + 20, SOUTH[1] - 4))
    paint(t, carpet, tile(2, 40), rim=(96, 128, 180, 255))
    face = terrace_wall(t)
    water(t, moat)
    reach = MOAT + 8
    for y0, y1 in ((CY - reach, CY - ISLAND + 8), (CY + ISLAND - 8, CY + reach)):
        bridge(t, MID - 36, y0, MID + 36, y1, True)
    for x0, x1 in ((MID - reach, MID - ISLAND + 8), (MID + ISLAND - 8, MID + reach)):
        bridge(t, x0, CY - 34, x1, CY + 34, False)
    steps = drawn("64_elite_hall", 2, 140)
    t.ground.alpha_composite(steps, (MID - 70, TERRACE - 8))
    t.open.append((MID - 56, TERRACE - 20, MID + 56, TERRACE + WALL + 12))
    for side in (-1, 1):
        t.solid(MID + side * 64 - 8, TERRACE - 4, 16, WALL + 8)
    t.take(MID - 76, TERRACE - 20, MID + 76, TERRACE + 48)
    t.paths = low | high | square
    t.grass = ~t.paths & ~face
    t.hard_later = t.paths
    t.phone = {"path": low | high, "land": t.where["land"], "wet": moat, "green": t.grass, "square": (square & ~moat) | yard}
    back_row(t)
    middle(t)
    along_the_streets(t)
    ways_out(t)
    gardens(t)
    lamps(t)
    woods(t)
    walls(t, face, moat)
    marks(t)
    return t


def back_row(t):
    """The Elite Hall, and the halls that were already here: shut, but too good to take down."""
    lit(t, "64_elite_hall", 1, 224, MID, BACK, target="EX_Elite_Hall", size=(34, 14), colours=48)
    for n, x, wide, name, words in (
            (2, 212, 108, "Pyramid", "It's shut, and dark. Somebody inside is saying \"Left. LEFT. Your other left.\""),
            (1, 340, 66, "Tower", "It's shut. There's a note. \"The lift goes up. It has never said anything about down.\""),
            (3, 828, 82, "Palace", "It's shut. The Pokemon in here made all their own decisions. They decided to go home."),
            (5, 946, 108, "Dome", "It's shut. You can hear one person clapping, a long way in."),
            (4, 1090, 138, "Pike", "It's shut. The queue goes in at the head and comes out at the tail. Nobody will say what's in the middle.")):
        lit(t, "63_frontier_buildings", n, wide, x, BACK, "118_night_frontier")
        t.read(name, words, x if n != 4 else x - 48, BACK - 2, 40)


def stall(t, n, x, base, name, words):
    im = drawn("278_ex_stalls", n, 48)
    t.thing(im, x, base, depth=22, glow=night_glow("278_ex_stalls", "298_night_ex_stalls", n, im.size))
    t.read(name, words, x, base - 2, 40)


def middle(t):
    """The gold ball on its stone, and four stalls in two rows beside it."""
    ball = drawn("17_hub", 4, 84)
    x0, y0 = MID - 42, CY - ball.height // 2
    t.ground.alpha_composite(ball, (x0, y0))
    t.over.alpha_composite(ball.crop((28, 24, 56, 40)), (x0 + 28, y0 + 24))
    t.solid(MID - 14, CY - 6, 28, 18)
    t.take(MID - 46, CY - 46, MID + 46, CY + 46)
    t.read("Gold_Ball", "A big gold ball. It says \"DO NOT TOUCH\". It's covered in handprints.", MID, CY + 12, 40)
    stall(t, 2, MID - 82, CY - 46, "Candyfloss", "Pink, white and blue candyfloss. The sign says \"SAME FLAVOUR. WE CHECKED.\"")
    stall(t, 3, MID + 82, CY - 46, "Dumplings", "Little round dumplings. \"ONE EACH\", it says, and under that, \"YOU KNOW WHO YOU ARE\".")
    stall(t, 7, MID - 82, CY + 84, "Darts", "You have to hit the target. The prizes are other targets.")
    stall(t, 8, MID + 82, CY + 84, "Raffle", "A raffle. First prize is a chair. Everybody wants the chair.")

    bunting(t, ((MID - 54, CY - 128), (MID + 54, CY - 128)), ((MID - 54, CY + 92), (MID + 54, CY + 92)))


def along_the_streets(t):
    (x1, b1), (x2, b2), (x3, b3), (x4, b4) = SHOPS
    lit(t, "62_hub_buildings", 1, 96, x1, b1, "117_night_hub_buildings", "EX_Card_Shop")
    lit(t, "62_hub_buildings", 4, 108, x2, b2, "117_night_hub_buildings", "EX_Hotel")
    lit(t, "62_hub_buildings", 3, 104, x3, b3, "117_night_hub_buildings")
    t.read("Cafe", "The cafe's full. It's always full. Everybody's waiting for somebody else to get up.", x3, b3 - 4, 60)
    lit(t, "62_hub_buildings", 2, 96, x4, b4, "117_night_hub_buildings")
    for x, n, name, words in zip(STALLS, (4, 1, 5, 6), ("Lanterns", "Toffee_Apples", "Goldeen", "Hoops"), (
            "Paper lanterns. You're supposed to write a wish on one. This one says \"a bigger lantern\".", "Toffee apples. \"NOT RESPONSIBLE FOR TEETH.\"",
            "Win a Goldeen! They look calm. They've all been won before.", "You have to throw a hoop over a bottle. The bottle's bigger than the hoop.")):
        stall(t, n, x, SOUTH[0] - 4, name, words)
    booth = drawn("17_hub", 3, 84)
    t.thing(booth, *KIOSK, depth=52, glow=night_glow("17_hub", "104_night_hub", 3, booth.size))
    board = drawn("281_ex_decor", 1, 56)
    bx, by = BOARD
    t.thing(board, bx, by, depth=14)
    for i, c in enumerate(((226, 74, 66), (250, 204, 74), (72, 132, 214), (92, 176, 98))):
        x, y = bx - 17 + i % 2 * 19, by - board.height + 12 + i // 2 * 20
        ImageDraw.Draw(t.over).rounded_rectangle((x, y, x + 14, y + 15), 2, outline=c + (255,), width=1)
    t.read("Scoreboard", "The scoreboard. Four empty boxes, for four badges. Somebody's drawn it all by hand, and rubbed it out a lot.", bx, by - 2, 50)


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
        t.solid(x + side * legs - 10, base - 28, 20, 26)
    t.take(x - im.width / 2 - 6, y0 - 4, x + im.width / 2 + 6, base + 30)
    if door:
        t.door(door, x, base - 24, "below", (40, 14))
        t.solid(x - 28, base - 48, 56, 16)
    t.open.append((x - 24, base - 32, x + 24, base + 40))


def ways_out(t):
    for name, (x, base, n) in GATES.items():
        gate = drawn("18_gates", n, GATE_WIDE, colours=48)
        standing(t, gate, night_glow("18_gates", "105_night_gates", n, gate.size), x, base, 33, name if n < 4 else None)
    standing(t, drawn("279_ex_gates", 1, GATE_WIDE), None, *AIRFIELD, 32, None)
    for x, name in ((AIRFIELD[0], "EX_Airfield"), (GATES["EX_City"][0], "EX_City")):
        t.door(name, x, H - 14, "above", (62, 16))
        t.open.append((x - 30, 1040, x + 30, H))


def bed(t, x0, y0, columns, rows, kinds):
    """Flowers in rows in a stone frame."""
    x1, y1 = x0 + columns * 16 + 8, y0 + rows * 16 + 8
    t.ground.alpha_composite(Image.new("RGBA", (x1 - x0, 4), (40, 32, 64, 80)), (x0 + 2, y1 - 1))
    t.ground.paste((112, 100, 96, 255), (x0, y0, x1, y1))
    t.ground.paste((250, 246, 232, 255), (x0 + 1, y0 + 1, x1 - 1, y1 - 1))
    t.ground.paste((112, 100, 96, 255), (x0 + 3, y0 + 3, x1 - 3, y1 - 3))
    t.ground.paste((112, 82, 60, 255), (x0 + 4, y0 + 4, x1 - 4, y1 - 4))
    for j in range(rows):
        for i in range(columns):
            t.ground.alpha_composite(flower(kinds[(i + j) % len(kinds)]), (x0 + 4 + i * 16, y0 + 4 + j * 16))
    t.solid(x0, y0 + 4, x1 - x0, y1 - y0 - 6)
    t.take(x0 - 4, y0 - 4, x1 + 4, y1 + 4)


def gardens(t):
    """The same beds, hedges, benches and fountains on either side."""
    bench = drawn("275_castle_garden", 10, 30)
    mixed = (0, 4, 1, 7)
    for side in (-1, 1):
        at = lambda dx: MID + side * dx
        kinds = mixed[::-side]
        for dx in (404, 292):
            bed(t, at(dx) - 44, 692, 5, 2, kinds)
            t.thing(bench, at(dx), AVENUE[1] + 22, depth=9)
        bed(t, at(404) - 44, 988, 5, 2, kinds)
        bed(t, at(296) - 28, 478, 3, 2, kinds)
        for x0, x1, y in ((132, 184, 536), (290, 400, 536), (132, 400, 670), (132, 316, 962)):
            low, high = sorted((at(MID - x0), at(MID - x1)))
            t.hedge(low, y, high, y + 14)
            t.solid(low, y + 2, high - low, 8)
            t.take(low - 2, y - 2, high + 2, y + 18)
        t.thing(drawn("281_ex_decor", 2, 44), at(84), BACK + 52, depth=16)
        t.thing(drawn("281_ex_decor", 7, 52), at(112), SOUTH[0] - 10, depth=12)
        t.thing(bench, at(172), SOUTH[1] + 40, depth=9)
    for x in (YARD[0] + 18, YARD[2] - 18):
        t.thing(drawn("281_ex_decor", 4, 30), x, YARD[3] - 8, depth=10)


def lamps(t):
    lower = AVENUE[1] + 20
    for spots, y in (((148, 276, 396), TERRACE - 8), ((MID - 92,), TERRACE + WALL + 18), ((MID - 60,), SOUTH[0] - 8), ((164, 292), lower), ((164, 336, 456), SOUTH[1] + 20),
                     ((AIRFIELD[0] - 48,), 1008), ((MID - 218,), CY - 66), ((MID - 218,), CY + 86), ((MID - 118,), CY - 6), ((SIDE[1] + 14,), 500), ((SIDE[1] + 14,), 760)):
        for x in spots:
            lantern(t, x, y)
            lantern(t, 2 * MID - x, y)


def rows_of(t, kinds, x0, y0, x1, y1, across=32, down=26):
    """A belt of trees standing in rows, each row between the trees of the last."""
    for j, y in enumerate(range(y0, y1 + 1, down)):
        for i, x in enumerate(range(x0 + (across // 2 if j % 2 else 0), x1 + 1, across)):
            if t.green(max(1, x - 12), max(1, y - 10), min(t.w - 1, x + 12), min(t.h - 1, y + 2)) and t.free(max(1, x - 14), max(1, y - 34), min(t.w - 1, x + 14), min(t.h - 1, y + 2)):
                t.tree(kinds[(i + j) % len(kinds)], x, y)


def woods(t):
    leafy = ("round", "round_dark")
    rows_of(t, leafy, 8, 20, W - 8, 112)
    for x0, x1 in ((8, 44), (W - 44, W - 8)):
        rows_of(t, leafy, x0, 124, x1, 306)
        rows_of(t, leafy, x0, 380, x1, 400)
        rows_of(t, leafy, x0, 490, x1, H + 8)
    for x0, x1 in ((8, 340), (440, 840), (W - 340, W - 8)):
        rows_of(t, leafy, x0, 1150, x1, H + 12)
    for x in range(160, 400, 32):
        for u in both(x):
            t.plant("round", u, 398, keep=12)
    for gate, kind in (("EX_Desert", "palm_mid"), ("EX_Camp", "pine_short")):
        x, base, _ = GATES[gate]
        t.plant(kind, x + (64 if x < MID else -64), base - 28)
    for dx in (-72, 72):
        t.plant("blossom", GATES["EX_City"][0] + dx, 1076)


def walls(t, face, moat):
    ys, xs = np.indices((H, W))
    shut = face | moat | (ys < BACK - 30) | (xs < 52) | (xs > W - 52) | (ys > 1104)
    shut |= (ys > TERRACE) & (ys < 456) & ((xs < 124) | (xs > W - 124))
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)


def marks(t):
    for name, at in {"From_Airfield": (AIRFIELD[0], 980), "Welcome": (MID, 1050), "Scott": (KIOSK[0], 1040),
                     **{"Queue_%d" % k: (1040 - 28 * k, CY + 14) for k in range(1, 6)}, "Queue_End": (872, CY + 14),
                     "Scoreboard_Mark": (BOARD[0], 1044), "Hall_Steps": (MID, TERRACE + 56), "Hall_Front": (MID, BACK + 40), "Meet": (MID, 960)}.items():
        t.marker(name, *at)
    spots = [(180, 266), (308, 266), (384, 266), (872, 266), (994, 266), (1156, 266),                                          # the terrace
             (508, 296), (772, 296), (300, 580), (364, 610), (160, 590), (1120, 590),                                           # and the avenue
             (MID - 200, 520), (MID + 200, 520), (MID - 200, 690), (MID + 200, 690), (MID - 100, 578), (MID + 100, 578), (MID - 76, 700), (MID + 76, 700),
             (92, 660), (92, 780), (W - 92, 660), (W - 92, 780), (150, 904), (300, 918), (376, 890), (470, 904), (810, 904), (904, 890), (980, 918), (1130, 904),
             (AIRFIELD[0] + 20, 960), (870, 960), (YARD[0] + 48, 1062), (YARD[2] - 48, 1062), (MID - 100, 420), (MID + 100, 420)]
    for i, at in enumerate(spots, 1):
        t.marker("Spot_%d" % i, *at)
    t.person("MR.DEBUG", W - 92, 850)


MAPS = {"EX_Hub": hub}
