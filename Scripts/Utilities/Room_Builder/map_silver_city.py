"""Port Silver: six blocks across and three down, a fountain square in the middle, docks and rock pools along the front."""
import math
import town_kit
import silver_detail
import silver_streets as street

from PIL import ImageChops, ImageDraw, ImageFilter

from room_kit import LINE, PROJECT, T, Image, carpet, flip, letters
from town_kit import (ASPHALT, PAINT, Town, art, building, ch, flower, piece, prop, recolour, soften, split_shadow, whole_thing, windows)

COLS = {"A": (352, 784), "B": (880, 1440), "C": (1552, 2000), "D": (2096, 2528), "E": (2624, 3200), "F": (3312, 3744)}
ROWS = {1: (256, 496), 2: (592, 992), 3: (1088, 1488)}
FRONT = 1584                 # where the docks and the rock pools start
LAND = (352, 0, 3744, 1984)
SQUARE = (1872, 864, 2224, 1216)
WALK = (2000, 2096)          # the walk from the lake road to the docks


def cool(im, by=(0.985, 1.0, 1.045)):
    return recolour(im, lambda c: tuple(v * k for v, k in zip(c, by)))


def g4(x, y, w=48, h=48):
    return art("gen4").crop((x, y, x + w, y + h))


FLAG = soften(cool(ch(24, 44, 26, 46, False)), 0.55)
SLAB = g4(48, 16800)
ICE = g4(48, 16656)
LIGHT = cool(g4(0, 16752))
GOLD = ch(0, 50, 4, 54, False)
BRICK = ch(12, 46, 16, 50, False)
CRAZY = ch(4, 52, 7, 54, False)
SAND = ch(20, 42, 24, 46, False)
DIRT = ch(24, 26, 26, 28, False)
HEDGE = ch(50, 88, 53, 91, False)


def streets(t):
    x0, y0, x1, y1 = LAND
    t.fill("deep", 0, 0, t.w, t.h)
    t.ground.paste(ASPHALT, (x0, y0, x1, y1))
    for a, b in COLS.values():
        for p, q in ROWS.values():
            t.pavement(silver_detail.masonry(list(COLS.values()).index((a,b)), list(ROWS.values()).index((p,q))), a, p, b, q)
    cols, rows = list(COLS.values()), list(ROWS.values())
    gaps_x = [(cols[i][1], cols[i + 1][0]) for i in range(5)]
    gaps_y = [(rows[0][1], rows[1][0]), (rows[1][1], rows[2][0]), (rows[2][1], FRONT)]
    for a, b in gaps_y:
        for c0, c1 in cols:
            t.dashes(c0 + 40, (a + b) // 2 - 1, c1 - 40, (a + b) // 2 + 2)
            for x in (c0 + 6, c1 - 34):
                if LAND[0] + 40 < x < LAND[2] - 60 and not WALK[0] - 60 < x < WALK[1] + 20:
                    t.crossing(x, a + 2, x + 28, b - 2, across=False)
    for a, b in gaps_y:
        for x in (LAND[0], LAND[2] - 40):
            t.ground.paste((160, 176, 184, 255), (x, a - 12, x + 40, b + 12))
            t.pave(FLAG, x + (0 if x == LAND[0] else 4), a - 12, x + (36 if x == LAND[0] else 40), b + 12)
    for a, b in gaps_x:
        if a == WALK[0]:
            continue
        for r0, r1 in rows:
            t.dashes((a + b) // 2 - 1, r0 + 40, (a + b) // 2 + 2, r1 - 40)
            for y in (r0 + 6, r1 - 34):
                if y > 270:
                    t.crossing(a + 2, y, b - 2, y + 28)


def tramway(t):
    """One line, one tram: it runs the length of the front and back again."""
    x0, x1 = 424, 3670
    for y in (1514, 1529):
        for dy, colour in ((-1, (66, 72, 82, 255)), (0, (176, 186, 198, 255)), (1, (128, 138, 152, 255)), (2, (66, 72, 82, 255))):
            t.ground.paste(colour, (x0, y + dy, x1, y + dy + 1))
    for x in (x0 - 8, x1 - 2):
        stop = Image.new("RGBA", (10, 28))
        d = ImageDraw.Draw(stop)
        d.rectangle((0, 0, 9, 27), fill=(206, 62, 58, 255), outline=LINE)
        for y in (6, 16):
            d.rectangle((1, y, 8, y + 4), fill=(248, 244, 232, 255))
        t.build(stop, x + 5, 1536, depth=22, inset=0)
    im, lit = tram()
    t.build(im, 2330, 1538, depth=26, glow=lit)
    shelter(t, 2432, 1500, (38, 98, 112))
    t.read("Sign_Tram_Stop", "Tram Stop\nOne line, one tram. If it isn't moving, the driver's having his lunch.", 2424, 1488, 60)


def tram():
    """Two cars with a bellows between them, facing right: (the tram, what glows at night)."""
    w, h = 184, 66
    im, lit = Image.new("RGBA", (w + 6, h)), Image.new("RGBA", (w + 6, h))
    d, g = ImageDraw.Draw(im), ImageDraw.Draw(lit)
    teal, dark_teal, cream, roof, shade = (44, 122, 132, 255), (30, 88, 100, 255), (248, 240, 216, 255), (222, 227, 233, 255), (190, 198, 208, 255)
    glass, navy, shine = (78, 104, 136, 255), (46, 56, 84, 255), (158, 190, 214, 255)
    d.line((82, 10, 92, 1, 104, 1), fill=(60, 64, 78, 255))      # what it drinks its electricity with
    d.line((92, 1, 100, 10), fill=(60, 64, 78, 255))
    d.line((86, 0, 108, 0), fill=(120, 126, 140, 255))
    d.rounded_rectangle((0, 9, w - 6, 34), 5, fill=roof, outline=LINE)
    d.rectangle((3, 26, w - 10, 32), fill=shade)
    for x in range(12, w - 24, 30):
        if not 76 < x + 8 < 108:
            d.rectangle((x, 14, x + 16, 21), fill=shade, outline=(156, 164, 178, 255))
    d.polygon(((0, 32), (w - 10, 32), (w - 1, 44), (w - 1, 58), (0, 58)), fill=teal, outline=LINE)
    d.rectangle((1, 33, w - 14, 47), fill=cream)
    d.rectangle((1, 53, w - 2, 57), fill=dark_teal)
    for x in range(5, w - 24, 15):
        if 74 < x + 6 < 106:
            continue
        d.rectangle((x, 35, x + 11, 45), fill=navy)
        d.rectangle((x + 1, 36, x + 10, 44), fill=glass)
        d.line((x + 3, 43, x + 8, 37), fill=shine)
        g.rectangle((x + 1, 36, x + 10, 44), fill=(255, 226, 150, 255))
    for x in (50, 125):                                            # doors
        d.rectangle((x, 34, x + 15, 57), fill=navy)
        for k in (1, 8):
            d.rectangle((x + k, 35, x + k + 6, 56), fill=glass)
            d.line((x + k + 1, 48, x + k + 5, 40), fill=shine)
            g.rectangle((x + k, 35, x + k + 6, 56), fill=(255, 232, 170, 255))
    d.rectangle((82, 10, 97, 57), fill=(58, 64, 80, 255), outline=LINE)      # the bellows
    for x in range(84, 97, 3):
        d.line((x, 11, x, 56), fill=(84, 92, 110, 255))
    d.polygon(((w - 21, 33), (w - 11, 33), (w - 3, 45), (w - 21, 45)), fill=navy)
    d.polygon(((w - 19, 35), (w - 12, 35), (w - 6, 43), (w - 19, 43)), fill=(112, 146, 180, 255))
    d.line((w - 17, 42, w - 12, 36), fill=(200, 224, 238, 255))
    d.rectangle((w - 5, 49, w - 3, 51), fill=(255, 240, 180, 255))
    g.rectangle((w - 5, 49, w - 3, 51), fill=(255, 244, 200, 255))
    d.rectangle((4, 58, w - 6, 62), fill=(52, 58, 72, 255))
    for x in (18, 34, 60, 112, 144, 160):
        d.ellipse((x, 57, x + 8, 64), fill=(38, 42, 54, 255), outline=(20, 22, 30, 255))
        d.point((x + 4, 60), fill=(130, 138, 152, 255))
    out = Image.new("RGBA", im.size)
    ImageDraw.Draw(out).rectangle((6, 58, w + 5, 65), fill=(40, 32, 64, 80))
    out.alpha_composite(im)
    return out, lit


def edges(t):
    """The woods behind the city, the sea walls and their railings."""
    x0, _, x1, y1 = LAND
    t.fill("meadow", x0, 0, WALK[0] - 4, 236)
    t.fill("meadow", WALK[1] + 4, 0, x1, 236)
    kinds = ["round_dark", "large_dark", "bottle", "root", "round", "large", "small_dark", "olive"]
    from random import Random
    r = Random(88)
    d = ImageDraw.Draw(t.ground)
    for left, right in ((370, 1970), (2126, 3724)):
        def trail(x):
            return round(132 + 39*math.sin(x/103) + 11*math.cos(x/41))
        points = [(x, trail(x)) for x in range(left, right, 3)]
        for width, colour in ((21, '#79964d'), (17, '#c8ad72'), (12, '#e2c68c')):
            d.line(points, colour, width)
        for x,y in points:
            v = y+r.choice((-1,1))*r.randrange(5,22)
            d.line((x,v,x+2,v),r.choice(('#a59458','#e7dd90','#88ae54')))
        for row in range(7):
            x = left+r.randrange(30)
            while x < right:
                y = row*33+r.randrange(14,36)
                if not -8 < y-trail(x) < 49 and all((x-u)**2+2*(y-v)**2>79**2 for u,v in ((740,90),(1510,145),(2610,170),(3360,80))):
                    kind = r.choice(kinds[:3] if math.sin(x/87)>0.4 else kinds[3:])
                    t.tree(kind,x,y,solid=False)
                x += r.randint(29,49)
    for x,y in ((740,90),(1510,145),(2610,170),(3360,80)):
        tufts(t,x-48,y-26,x+48,y+24,26)
    for a, b in ((x0, WALK[0] - 4), (WALK[1] + 4, x1)):
        t.hedge(a, 232, b, 256)
        t.solid(a, 0, b - a, 250)
    for y in (60, 140, 220):
        for x in (WALK[0] + 6, WALK[1] - 6):
            t.lamp(x, y)
    # sea walls: a stone rim, and a face on the side that looks south
    rim = [(74, 82, 96, 255), (222, 228, 232, 255), (190, 198, 206, 255), (150, 160, 172, 255)]
    for i, colour in enumerate(rim):
        t.ground.paste(colour, (x0 + i, 240, x0 + i + 1, y1))
        t.ground.paste(colour, (x1 - i - 1, 240, x1 - i, y1))
    face = [(232, 236, 240, 255)] * 4 + [(74, 82, 96, 255)] + [(150, 160, 172, 255)] * 14 + [(112, 122, 138, 255)] * 5
    for i, colour in enumerate(face):
        t.ground.paste(colour, (x0, y1 - 4 + i, x1, y1 - 3 + i))
    d = ImageDraw.Draw(t.ground)
    for j, y in enumerate((y1 + 1, y1 + 8)):
        for x in range(x0 + (j % 2) * 12, x1, 24):
            d.rectangle((x, y, x + 22, y + 5), outline=(132, 142, 156, 255), fill=(158, 168, 180, 255))
    d.line((x0, y1 + 20, x1 - 1, y1 + 20), fill=(196, 226, 240, 255))
    silver_detail.quay(t)
    side = ch(31, 24, 32, 26, False)
    for y in range(256, 1968, 32):
        t.ground.alpha_composite(side, (x0 - 2, y))
        t.ground.alpha_composite(side, (x1 - 14, y))
    t.solid(x0 - 16, 240, 24, y1 - 240)
    t.solid(x1 - 8, 240, 24, y1 - 240)
    t.solid(x0, y1 - 18, x1 - x0, 24)


def walk(t):
    """The walk: from the lake road, through the fountain square, down to the docks."""
    a, b = WALK
    for y0, y1 in ((0, 496), (592, SQUARE[1] + 8), (SQUARE[3] - 8, 1488)):
        t.ground.paste((120, 136, 144, 255), (a - 2, y0, b + 2, y1))
        t.nine(ICE, a, y0, b, y1)
    for y0, y1 in ((496, 592), (1488, 1584)):
        t.ground.paste(ASPHALT, (a, y0 + 4, b, y1 - 4))
        t.crossing(a, y0 + 4, b, y1 - 4, across=False)
    for y in (640, 736, 832):
        for x, side in ((a - 26, 1), (b + 26, -1)):
            t.tree("pink", x, y)
    for y in (1280, 1376, 1472):
        for x in (a - 26, b + 26):
            t.tree("pink", x, y)
    for y in (690, 786, 1330, 1426):
        t.lamp(a + 6, y)
        t.lamp(b - 6, y)


def square(t):
    x0, y0, x1, y1 = SQUARE
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    t.pavement(CRAZY, x0, y0, x1, y1, 16)
    d = ImageDraw.Draw(t.ground)
    for r, colour in ((136, (104, 112, 124, 255)), (134, (214, 220, 226, 255)), (130, (150, 160, 172, 255))):
        d.ellipse((cx - r, cy - r, cx + r - 1, cy + r - 1), fill=colour)
    ring = Image.new("L", (256, 256), 0)
    ImageDraw.Draw(ring).ellipse((0, 0, 255, 255), fill=255)
    ice = t.pattern(ICE.crop((16, 16, 32, 32)), 256, 256)
    t.ground.paste(ice, (cx - 128, cy - 128), ring)
    for r, colour in ((92, (150, 160, 172, 255)), (90, (232, 236, 240, 255)), (87, (150, 160, 172, 255))):
        d.ellipse((cx - r, cy - r, cx + r - 1, cy + r - 1), fill=colour)
    ring = Image.new("L", (172, 172), 0)
    ImageDraw.Draw(ring).ellipse((0, 0, 171, 171), fill=255)
    t.ground.paste(t.pattern(LIGHT.crop((16, 16, 32, 32)), 172, 172), (cx - 86, cy - 86), ring)
    t.build(building("fountain"), cx, cy + 50, depth=70, inset=10)
    for dx in (-88, 88):
        t.set("planter", cx + dx, y1 - 14, depth=18)
        t.set("bench_iron", cx + dx, y0 + 34, depth=12)
    for dx in (-160, 160):
        t.set("hedge_down", cx + dx, cy + 34, depth=60)
    for dx in (-150, 150):
        t.lamp(cx + dx, y0 + 60, "lamp")
        t.lamp(cx + dx, y1 - 14, "lamp")


def shop(t, name, cx, base, label=None, up=40, board=(38, 98, 112, 255), depth=None):
    silver_detail.frontage(t,name,cx,base,building(name).width)
    im = building(name).copy()
    # Keep the landmarks and replace their outsized or foreshortened doors.
    entry = {"station": (0, 43, 65), "arena": (-1, 20, 47), "club": (-28, 9, 36),
             "restaurant": (0, 12, 33), "theatre": (0, 17, 28), "harbour_office": (0, 16, 35)}
    if name in entry:
        dx, rise, span = entry[name]
        d = ImageDraw.Draw(im)
        x, y = im.width//2 + dx, im.height-rise
        street.panel(d, x-span//2, y-29, span, 29, "#435269", LINE)
        street.door(d, x, y, name in ("arena", "station", "restaurant"))
    glow = windows(im, t.rng)
    if name in town_kit.NEON:
        glow.alpha_composite(town_kit.neon(im))
    t.build(im, cx, base, depth, glow=glow)
    if label:
        t.sign(label, cx, base - up, board, over=up > (depth or building(name).height * 0.55))


def bed(t, x0, y0, x1, y1, kinds, step=16):
    """A flower bed: dug earth with a stone edge, planted in rows."""
    t.ground.paste((120, 124, 116, 255), (x0, y0), t.rounded(x1 - x0, y1 - y0, 4))
    t.ground.paste((214, 212, 200, 255), (x0 + 1, y0 + 1), t.rounded(x1 - x0 - 2, y1 - y0 - 2, 3))
    t.ground.paste((112, 88, 68, 255), (x0 + 3, y0 + 3), t.rounded(x1 - x0 - 6, y1 - y0 - 6, 2))
    i = 0
    many = max(1, (x1 - x0 - 6) // step)
    first = (x0 + x1) // 2 - (many - 1) * step // 2
    for y in range(y0 + 16, y1 - 1, 11):
        for x in range(first, first + many * step, step):
            im = flower(kinds[i % len(kinds)])
            t.ground.alpha_composite(im, (round(x - im.width / 2), y - im.height + 2))
            i += 1
    t.solid(x0 + 2, y0 + 4, x1 - x0 - 4, y1 - y0 - 10)


def tufts(t, x0, y0, x1, y1, n, kinds=(0, 3, 4, 5, 9, 10)):
    """A few wild flowers in the grass."""
    for _ in range(n):
        im = flower(t.rng.choice(kinds))
        t.ground.alpha_composite(im, (t.rng.randrange(x0, max(x0 + 1, x1 - 16)), t.rng.randrange(y0, max(y0 + 1, y1 - 14))))


def path(t, tile, x0, y0, x1, y1):
    t.ground.paste((150, 152, 144, 255), (x0 - 1, y0, x1 + 1, y1))
    t.pave(tile, x0, y0, x1, y1)


def pond(t, cx, cy, rx, ry, water="pond"):
    """A round garden pond with a stone rim."""
    d = ImageDraw.Draw(t.ground)
    for grow, colour in ((6, (92, 100, 104, 255)), (5, (214, 218, 214, 255)), (2, (150, 158, 160, 255)), (0, (44, 92, 122, 255))):
        d.ellipse((cx - rx - grow, cy - ry - grow, cx + rx + grow, cy + ry + grow), fill=colour)
    mask = Image.new("L", (rx * 2 + 1, ry * 2 - 3), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, rx * 2, ry * 2 - 4), fill=255)
    t.fill(water, cx - rx, cy - ry + 4, cx + rx + 1, cy + ry + 1, mask)
    t.solid(cx - rx - 4, cy - ry * 0.7, rx * 2 + 8, ry * 1.4)
    t.solid(cx - rx * 0.7, cy - ry - 2, rx * 1.4, ry * 2)


def homes(t):
    """Matching terraces flank the park and the allotments."""
    street.row(t, 414, 5, 0)
    street.row(t, 960, 6, 2)
    t.set("post_ball", 476, 458, depth=10)

    # C: the bird park
    t.lawn(1568, 264, 1984, 440)
    tufts(t, 1580, 280, 1970, 420, 16)
    path(t, LIGHT.crop((16, 16, 32, 32)), 1700, 380, 1732, 441)
    pond(t, 1716, 344, 74, 30)
    for x, y, name in ((1668, 340, "lily"), (1750, 356, "lily_blue"), (1704, 330, "pads"), (1770, 338, "lily"), (1690, 360, "pads")):
        t.ground.alpha_composite(prop(name), (x, y))
    for x, y, name in ((1592, 320, "oak"), (1600, 420, "round"), (1840, 330, "plaza"), (1944, 330, "oak_dark"), (1950, 424, "pink_small"),
                       (1880, 420, "pink_small"), (1648, 296, "fir"), (1790, 292, "round_dark")):
        t.tree(name, x, y)
    for x in (1640, 1792):
        t.set("bench", x, 418, depth=10)
    t.set("bird_statue", 1916, 392, depth=16)
    t.set("bin_red", 1666, 418, depth=8)

    # D: the glasshouse and the allotments
    t.lawn(2112, 264, 2516, 440)
    path(t, LIGHT.crop((16, 16, 32, 32)), 2168, 430, 2196, 441)
    t.house("glasshouse", 2182, 434)
    for i, x0 in enumerate((2262, 2322, 2382, 2442)):
        for j, y0 in enumerate((282, 348)):
            t.nine_dirt(x0, y0, x0 + 48, y0 + 48)
            crop(t, x0, y0, (i + j * 4) % 6)
    t.set("scooter", 2478, 432, depth=9)
    t.set("bin_green", 2256, 430, depth=9)
    for x in (2120, 2500):
        t.tree("round", x, 300)
    street.boundary(t, 2112, 2516, 444, [2182, 2400])
    street.row(t, 2712, 6, 1)
    street.row(t, 3368, 5, 2)


def crop(t, x0, y0, kind):
    """What grows in one allotment."""
    if kind == 0:
        t.build(prop("sunflowers"), x0 + 24, y0 + 46, depth=10, solid=False)
    elif kind == 1:
        for y in (16, 30, 44):
            for x in (8, 22, 36):
                t.ground.alpha_composite(strawberry(), (x0 + x - 2, y0 + y - 10))
    elif kind == 2:
        for y in (18, 34):
            t.build(ch(25, 32, 27, 34), x0 + 24, y0 + y + 10, depth=8, solid=False)
    elif kind == 3:
        for y in (14, 28, 42):
            for x in (6, 20, 34):
                t.ground.alpha_composite(ch(8, 21, 9, 22), (x0 + x - 1, y0 + y - 10))
    elif kind == 4:
        for y in (16, 32, 46):
            for x in range(4, 44, 14):
                t.ground.alpha_composite(flower(6 + (x + y) % 5), (x0 + x - 2, y0 + y - 14))
    else:
        t.build(prop("topiary_tall"), x0 + 14, y0 + 40, depth=8, solid=False)
        t.build(prop("topiary_leaf"), x0 + 34, y0 + 40, depth=8, solid=False)
    t.solid(x0 + 4, y0 + 4, 40, 34)


def strawberry():
    im = Image.new("RGBA", (13, 11))
    d = ImageDraw.Draw(im)
    d.ellipse((0, 1, 12, 9), fill=(58, 128, 62, 255))
    d.ellipse((1, 1, 9, 6), fill=(92, 172, 84, 255))
    for x, y in ((2, 5), (7, 3), (9, 7)):
        im.paste((214, 48, 56, 255), (x, y, x + 2, y + 3))
        im.putpixel((x, y), (255, 170, 150, 255))
    return im


def middle(t):
    """The flats, the hotel, the card mart, the town hall, the arena and the Bakushin tower."""
    # A: flats round a playground
    t.lawn(384, 606, 768, 668)
    street.row(t, 452, 3, 0, flats=True)
    t.sign("FLATS", 578, 836, over=True)
    t.door("Port_Silver_Flats", 578, 876, "below", (42, 16))
    t.flat(building("sandpit"), 704, 638)
    for x, name in ((400, "round"), (460, "pink_small"), (540, "round_dark"), (600, "round")):
        t.tree(name, x, 656)
    t.set("bench", 500, 660, depth=10)
    bed(t, 384, 930, 520, 958, (0, 9, 10, 5))
    t.set("bench", 560, 956, depth=10)
    t.lamp(692, 962)

    # B: the Silver Quay hotel, its roof pool wing and its garden
    t.lawn(896, 606, 1424, 660)
    for i, x in enumerate(range(916, 1424, 56)):
        t.tree(("palm", "round")[i % 2], x, 650)
    path(t, GOLD.crop((16, 16, 48, 48)), 1140, 886, 1228, 988)
    t.flat(carpet(34, 96, (166, 40, 60, 255)), 1184, 940)
    street.hotel(t)
    t.door("Port_Silver_Hotel", 1184, 882, "below", (42, 16))
    for x in (1150, 1218):
        t.set("topiary_tall", x, 904, depth=9)
        t.lamp(x + (-14 if x < 1184 else 14), 984)
    for x in (1090, 1106, 1262, 1278):
        t.set("pot", x, 902, depth=8)
    bed(t, 900, 930, 992, 958, (4, 6, 9))
    t.set("bench", 1064, 956, depth=10)
    bus_stop(t, 1392, 958)

    # C: the card mart and its car park
    t.nine(g4(0, 16704), 1568, 608, 1856, 704)
    for x in range(1600, 1856, 72):
        t.ground.paste(PAINT, (x + 34, 616, x + 36, 668))
    for x, car in ((1598, "car_teal"), (1670, "car_white"), (1814, "car_gold")):
        t.set(car, x, 662, depth=24)
    t.nine(g4(0, 16704), 1568, 700, 1656, 882)
    for y, car in ((742, "car_gold"), (806, "car_white")):
        t.set(car, 1608, y, depth=24)
        t.ground.paste(PAINT, (1576, y+8, 1648, y+10))
    street.market(t, 1735, 885, "SILVER CARDS", "#256685", True)
    t.door("Port_Silver_Card_Mart", 1735, 877, "below", (42, 16))
    t.set("banner_b", 1674, 900, depth=8)
    t.set("banner_b", 1800, 900, depth=8)
    bed(t, 1570, 902, 1642, 928, (1, 5))
    t.set("bench", 1838, 906, depth=10)

    # D: the town hall, the museum and the clerks' garden
    t.lawn(2136, 606, 2512, 668)
    for x, name in ((2156, "round"), (2216, "topiary_tall"), (2360, "topiary_tall"), (2424, "round_dark"), (2492, "round")):
        t.tree(name, x, 656) if not name.startswith("topiary") else t.set(name, x, 654, depth=9)
    t.set("bench", 2272, 660, depth=10)
    path(t, SAND.crop((16, 16, 48, 48)), 2286, 880, 2342, 988)
    street.civic(t, 2314, 883)
    street.civic(t, 2456, 880, museum=True)
    t.door("Port_Silver_Town_Hall", 2314, 875, "below", (42, 16))
    bed(t, 2352, 906, 2404, 932, (0, 7))
    bed(t, 2232, 906, 2276, 932, (0, 7))
    easel(t, 2236, 968)
    for x in (2388, 2458):
        t.build(taxi(), x, 1036, depth=26)

    # E: the arena, home of the Neo Cup
    street.booth(t, 2710)
    shop(t, "arena", 2901, 866)
    street.booth(t, 3100)
    t.sign("NEO CUP", 2900, 786, (132, 34, 58, 255), over=True)
    t.door("Neo_Tournament_Reception", 2900, 858, "below", (42, 16))
    path(t, BRICK.crop((16, 16, 48, 48)), 2856, 868, 2944, 988)
    for x in (2800, 3002):
        t.set("banner_moon", x, 906, depth=8)
    tent(t, 2846, 950)
    for x in (2648, 2664, 2752, 3060, 3164, 3180):
        t.set("pot", x, 900, depth=8)
    t.ground.paste((236, 232, 214, 255), (2972, 912, 3000, 934))
    t.ground.paste((250, 248, 236, 255), (2974, 914, 2998, 932))
    t.set("cone", 3012, 938, depth=7)
    t.set("cone", 2960, 938, depth=7)
    t.lamp(3134, 966, light=False)
    t.lamp(2640, 966)
    t.lamp(2820, 984)
    t.lawn(2640, 606, 2760, 700)
    t.lawn(3040, 660, 3184, 740)
    for x, y, name in ((2664, 660, "round"), (2726, 688, "pink_small"), (3066, 726, "round_dark"), (3150, 726, "round")):
        t.tree(name, x, y)
    t.build(taxi(), 3160, 584, depth=26)

    # F: the Bakushin tower
    tower(t, 3497, 900)


def shelter(t, cx, base, post_colour):
    """A glass shelter and a post with a timetable."""
    im = Image.new("RGBA", (62, 34))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 61, 7), fill=(38, 98, 112, 255), outline=LINE)
    d.rectangle((1, 1, 60, 2), fill=(96, 170, 184, 255))
    for x in (2, 29, 57):
        d.rectangle((x, 8, x + 2, 33), fill=(92, 104, 120, 255), outline=None)
    d.rectangle((5, 10, 28, 24), fill=(176, 214, 228, 150))
    d.rectangle((32, 10, 56, 24), fill=(176, 214, 228, 150))
    d.line((8, 22, 16, 12), fill=(236, 248, 252, 200))
    d.line((36, 22, 44, 12), fill=(236, 248, 252, 200))
    d.rectangle((6, 25, 55, 27), fill=(214, 178, 110, 255), outline=(120, 92, 60, 255))
    t.build(im, cx - 34, base - 14, depth=12)
    post = Image.new("RGBA", (13, 32))
    d = ImageDraw.Draw(post)
    d.rectangle((5, 10, 7, 31), fill=(92, 104, 120, 255), outline=LINE)
    d.ellipse((0, 0, 12, 12), fill=post_colour + (255,), outline=LINE)
    d.rectangle((3, 5, 9, 7), fill=(255, 246, 214, 255))
    t.build(post, cx + 14, base - 8, depth=8)


def bus_stop(t, cx, base):
    """Three buses at once."""
    shelter(t, cx, base, (222, 62, 62))
    for i, paint in enumerate(((206, 62, 58), (62, 128, 196), (84, 158, 96))):
        t.build(bus(paint), 1090 + i * 124, 1050, depth=30)


def bus(paint):
    """A town bus facing right, made from the delivery van's cab and wheels."""
    van = prop("truck")
    w = 116
    im = Image.new("RGBA", (w + 4, van.height))
    im.alpha_composite(van.crop((0, 0, 38, van.height)), (0, 0))
    side = van.crop((50, 0, 51, van.height))
    for x in range(38, w - 12):
        im.paste(side, (x, 0))
    im.paste(van.crop((78, 0, 94, van.height)), (w - 12, 0))
    for x in (30, w - 34):
        im.alpha_composite(van.crop((62, 60, 78, 68)), (x, 60))
    im = recolour(im, lambda c: _coach(c, paint))
    d = ImageDraw.Draw(im)
    navy, glass, shine = (56, 64, 96, 255), (74, 96, 128, 255), (150, 178, 206, 255)
    for x in range(40, w - 14, 14):
        d.rectangle((x, 35, x + 11, 45), fill=navy)
        d.rectangle((x + 1, 36, x + 10, 44), fill=glass)
        d.line((x + 3, 43, x + 8, 37), fill=shine)
    d.rectangle((54, 35, 65, 56), fill=navy)
    d.rectangle((55, 36, 59, 55), fill=glass)
    d.rectangle((60, 36, 64, 55), fill=glass)
    d.line((60, 36, 60, 55), fill=navy)
    d.rectangle((20, 28, 36, 32), fill=(40, 44, 56, 255))
    d.line((23, 30, 33, 30), fill=(255, 206, 92, 255))
    for x in range(48, w - 14, 22):
        d.rectangle((x, 12, x + 12, 20), outline=(168, 170, 178, 255))
    thing, dim = split_shadow(im)
    thing = flip(thing.crop((0, 0, w + 1, im.height)))
    out = Image.new("RGBA", (w + 6, im.height))
    out.alpha_composite(dim, (2, 0))
    out.alpha_composite(thing, (0, 0))
    return out


def _coach(c, paint):
    """White bodywork takes the bus's colour below the windows and stays pale on the roof; the red stripe turns cream."""
    r, g, b = c
    if r > 150 and g < 80:
        return 250, 240, 214
    if max(c) - min(c) < 14 and 180 < r < 200:
        return paint
    return c


_taxi = []


def taxi():
    if not _taxi:
        _taxi.append(Image.open("%s/Image_Assets/Map_Objects/Bakushin_Taxi.png" % PROJECT).convert("RGBA"))
    return _taxi[0]


def easel(t, cx, base):
    im = Image.new("RGBA", (20, 27))
    d = ImageDraw.Draw(im)
    for x0, x1 in ((9, 2), (9, 16)):
        d.line((x0, 2, x1, 26), fill=(120, 84, 52, 255), width=2)
    d.rectangle((2, 4, 17, 17), fill=(250, 248, 240, 255), outline=(92, 64, 44, 255))
    d.ellipse((6, 7, 13, 12), fill=(116, 196, 228, 255))
    d.rectangle((5, 12, 14, 14), fill=(150, 152, 160, 255))
    d.line((2, 18, 17, 18), fill=(92, 64, 44, 255), width=2)
    t.build(im, cx, base, depth=8)


def tent(t, cx, base):
    """First in the queue."""
    im = Image.new("RGBA", (40, 28))
    d = ImageDraw.Draw(im)
    d.polygon(((19, 0), (0, 27), (39, 27)), fill=(214, 92, 60, 255), outline=LINE)
    d.polygon(((19, 1), (2, 26), (14, 26)), fill=(236, 128, 84, 255))
    d.polygon(((19, 6), (13, 26), (26, 26)), fill=(70, 42, 52, 255))
    d.line((19, 0, 13, 27), fill=(255, 214, 160, 255))
    d.line((0, 27, 39, 27), fill=LINE)
    t.build(im, cx, base, depth=12)
    small = im.resize((20, 14), Image.NEAREST)
    t.build(small, cx - 34, base + 2, depth=8)


def tower(t, cx, base):
    """Bakushin's tower: dark glass, nine floors of it, with the red b at the top."""
    w, h = 208, 364
    im, lit = Image.new("RGBA", (w, h)), Image.new("RGBA", (w, h))
    d, g = ImageDraw.Draw(im), ImageDraw.Draw(lit)
    dark, steel, pale, glass = (30, 34, 46, 255), (74, 82, 98, 255), (128, 138, 154, 255), (44, 58, 80, 255)
    # roof with its rim, a landing pad and the lift house
    d.rectangle((14, 0, w - 15, 64), fill=dark, outline=(14, 16, 24, 255))
    d.rectangle((16, 2, w - 17, 62), fill=pale)
    d.rectangle((20, 6, w - 21, 58), fill=(92, 98, 110, 255), outline=(60, 66, 80, 255))
    for y in range(10, 58, 8):
        for x in range(24, w - 24, 8):
            if (x + y) % 16 == 2:
                d.point((x, y), fill=(108, 114, 126, 255))
    d.ellipse((30, 10, 84, 54), fill=(80, 86, 98, 255), outline=(236, 214, 120, 255))
    d.ellipse((33, 13, 81, 51), outline=(236, 214, 120, 255))
    for x in (47, 63):
        d.rectangle((x, 22, x + 3, 42), fill=(240, 240, 232, 255))
    d.rectangle((47, 30, 66, 33), fill=(240, 240, 232, 255))
    d.rectangle((112, 12, 172, 44), fill=steel, outline=LINE)
    d.rectangle((114, 14, 170, 30), fill=pale)
    for x in range(118, 168, 9):
        d.rectangle((x, 33, x + 5, 41), fill=dark)
    d.rectangle((178, 14, 180, 52), fill=(210, 214, 222, 255), outline=LINE)
    d.rectangle((177, 12, 181, 15), fill=(226, 60, 56, 255))
    # the face
    d.rectangle((6, 64, w - 7, h - 1), fill=dark, outline=(14, 16, 24, 255))
    d.rectangle((8, 66, w - 9, 70), fill=steel)
    rng = t.rng
    for floor in range(8):
        y = 76 + floor * 32
        d.rectangle((8, y + 24, w - 9, y + 26), fill=steel)
        for i in range(14):
            x = 12 + i * 13 + (2 if i > 6 else 0)
            if floor < 2 and 5 <= i <= 8:
                continue
            tone = rng.choice((glass, glass, (52, 68, 92, 255), (38, 50, 70, 255)))
            d.rectangle((x, y, x + 10, y + 21), fill=tone)
            if (i + floor) % 5 == 0:
                d.line((x + 2, y + 15, x + 8, y + 1), fill=(112, 134, 164, 255))
            elif (i + floor) % 5 == 1:
                d.line((x + 1, y + 4, x + 4, y + 1), fill=(112, 134, 164, 255))
            if rng.random() < 0.42:
                g.rectangle((x, y, x + 10, y + 21), fill=rng.choice(((250, 214, 120, 255), (244, 200, 104, 255), (255, 228, 150, 255))))
    for x in (8, 101, w - 13):
        d.rectangle((x, 70, x + 4, h - 26), fill=steel)
        d.line((x, 70, x, h - 26), fill=pale)
    # the b
    bx, by = 74, 74
    d.rectangle((bx, by, bx + 58, by + 66), fill=(16, 18, 28, 255), outline=pale)
    for layer, on, colours in ((d, True, ((196, 34, 40, 255), (240, 92, 84, 255), (142, 20, 32, 255))), (g, False, ((255, 84, 76, 255), (255, 170, 150, 255), (220, 40, 44, 255)))):
        red, high, low = colours
        layer.rounded_rectangle((bx + 12, by + 8, bx + 22, by + 58), 3, fill=red)
        layer.rounded_rectangle((bx + 12, by + 26, bx + 46, by + 58), 9, fill=red)
        layer.rounded_rectangle((bx + 23, by + 36, bx + 36, by + 48), 4, fill=(16, 18, 28, 255))
        layer.line((bx + 14, by + 9, bx + 14, by + 54), fill=high, width=2)
        layer.line((bx + 26, by + 27, bx + 40, by + 27), fill=high)
        layer.line((bx + 18, by + 57, bx + 40, by + 57), fill=low, width=2)
        layer.ellipse((bx + 38, by + 9, bx + 47, by + 18), fill=red)
        layer.ellipse((bx + 40, by + 10, bx + 43, by + 13), fill=high)
    # the ground floor
    d.rectangle((6, h - 30, w - 7, h - 1), fill=(52, 58, 72, 255), outline=(14, 16, 24, 255))
    for x in list(range(14, 74, 20)) + list(range(136, 196, 20)):
        d.rectangle((x, h - 24, x + 15, h - 6), fill=glass, outline=(14, 16, 24, 255))
        d.line((x + 3, h - 9, x + 11, h - 21), fill=(112, 134, 164, 255))
        g.rectangle((x + 1, h - 23, x + 14, h - 7), fill=(255, 226, 150, 255))
    d.rectangle((76, h - 34, 131, h - 27), fill=(166, 30, 40, 255), outline=(60, 12, 22, 255))
    d.line((77, h - 33, 130, h - 33), fill=(236, 92, 84, 255))
    d.rectangle((82, h - 29, 125, h - 1), fill=(20, 22, 32, 255), outline=(14, 16, 24, 255))
    for x in (84, 105):
        d.rectangle((x, h - 28, x + 18, h - 2), fill=(58, 76, 104, 255), outline=pale)
        d.line((x + 3, h - 6, x + 14, h - 20), fill=(146, 170, 200, 255))
        g.rectangle((x + 1, h - 23, x + 17, h - 3), fill=(255, 236, 180, 255))
    words = letters("BAKUSHIN", (255, 246, 214, 255))
    im.alpha_composite(words, (104 - words.width // 2, h - 45))
    shadow = Image.new("RGBA", (w + 24, h))
    ImageDraw.Draw(shadow).polygon(((w - 8, 80), (w + 16, 104), (w + 16, h - 1), (w - 8, h - 1)), fill=(40, 32, 64, 70))
    t.ground.alpha_composite(shadow, (cx - w // 2, base - h))
    path(t, SLAB.crop((16, 16, 32, 32)), 3400, base - 4, 3594, 988)
    t.build(im, cx, base, depth=96, glow=lit)
    for x in (3410, 3584):
        t.set("topiary_tall", x, 926, depth=9)
        t.lamp(x + (-18 if x < cx else 18), 984)
    t.lawn(3328, 760, 3384, 900)
    t.lawn(3612, 760, 3728, 900)
    for x, y, name in ((3356, 830, "round_dark"), (3356, 890, "round"), (3640, 830, "round"), (3696, 820, "round_dark"), (3640, 892, "pink_small"), (3700, 890, "round")):
        t.tree(name, x, y)


def viaduct(t, x0, x1, top):
    """The railway comes in over the sea on Celeste's stone arches. One track, its walls 112 apart, posts and all."""
    deck = t.layer("Bridge", 8)
    strip = ch(37, 43, 44, 51, False)
    rail = ch(32, 21, 38, 23, False)
    y = top - 6
    for x in range(x0 // 112 * 112, x1, 112):
        for sy0, sy1, dy in ((0, 48, 0), (48, 80, 48), (80, 128, 80)):
            deck.alpha_composite(strip.crop((0, sy0, min(112, x1 - x), sy1)), (max(0, x), y + dy)) if x >= 0 else None
    for x in range(0, x1 - 8, 96):
        deck.alpha_composite(rail.crop((0, 0, min(96, x1 - 8 - x), 32)), (x, y + 48))
    if x1 < t.w:
        d = ImageDraw.Draw(deck)
        d.rectangle((x1 - 18, y + 40, x1 - 1, y + 96), fill=(196, 198, 200, 255), outline=(70, 74, 82, 255))
        d.rectangle((x1 - 15, y + 43, x1 - 12, y + 93), fill=(228, 230, 232, 255))
        d.rectangle((x1 - 26, y + 52, x1 - 19, y + 58), fill=(196, 60, 52, 255), outline=(70, 40, 44, 255))
        d.rectangle((x1 - 26, y + 70, x1 - 19, y + 76), fill=(196, 60, 52, 255), outline=(70, 40, 44, 255))
    return y + 112


def arches(t, x0, x1, y, openings, solid=True):
    """The wall under the track from y down, with an arch at each (left, tiles wide, what is behind it)."""
    deck = t.layer("Bridge", 8)
    face = Image.new("RGBA", (x1 - x0, 48))
    for x in range(0, x1 - x0, T):
        face.paste(ch(28, 68, 29, 69, False).crop((0, 8, T, T)), (x, 0))
        face.paste(ch(28, 69, 29, 70, False), (x, 8))
        face.paste(ch(28, 69, 29, 70, False), (x, 24))
        face.paste(ch(28, 70, 29, 71, False).crop((0, 8, T, T)), (x, 40))
    piers = []
    at = x0
    for left, wide, behind in openings:
        gap = arch_hole(wide)
        mx = left - x0
        shown = Image.new("RGBA", gap.size)
        if behind is not None:
            shown.alpha_composite(behind.crop((0, 0) + gap.size))
        ring, hole = arch_ring(wide), arch_hole(wide)
        face.paste((0, 0, 0, 0), (mx, 48 - hole.height), hole)
        if behind is not None:
            inside = Image.new("RGBA", hole.size)
            inside.paste(behind.crop((0, 0) + hole.size), (0, 0), hole)
            face.alpha_composite(inside, (mx, 48 - hole.height))
            t.extra["Bridge"][2].alpha_composite(windows(inside, t.rng, 1, 0), (left, y + 48 - hole.height))
        else:
            piers.append((at, left + 8))
            at = left + wide * T - 8
            t.ground.paste((40, 32, 64, 255), (left + 8, y + 4), hole.resize((wide * T - 16, 44)).point(lambda v: v * 70 // 255))
        face.alpha_composite(ring, (mx, 48 - ring.height))
    piers.append((at, x1))
    deck.alpha_composite(face, (x0, y))
    if solid:
        for a, b in piers:
            t.solid(a, y - 104, b - a, 142)


_arch = {}


def arch_ring(wide):
    """Celeste's arch, as wide as asked for: its two sides and its top stretched between them."""
    if ("ring", wide) not in _arch:
        im = Image.new("RGBA", (wide * T, 40))
        im.alpha_composite(ch(0, 67, 2, 69.5, False), (0, 0))
        im.alpha_composite(ch(3, 67, 5, 69.5, False), (wide * T - 32, 0))
        for i in range(2, wide - 2):
            im.alpha_composite(ch(2, 67, 3, 69.5, False), (i * T, 0))
        _arch["ring", wide] = im
    return _arch["ring", wide]


def arch_hole(wide):
    """The see-through part of it, as a mask."""
    if ("hole", wide) not in _arch:
        ring = arch_ring(wide)
        w, h = ring.size
        px = ring.load()
        mask = Image.new("L", (w, h), 0)
        to = mask.load()
        stack = [(w // 2, h - 4)]
        while stack:
            x, y = stack.pop()
            if 0 <= x < w and 0 <= y < h and not to[x, y] and px[x, y][3] < 200:
                to[x, y] = 255
                stack += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
        for x in range(w):
            for y in range(h):
                if to[x, y] and px[x, y][3]:
                    px[x, y] = (0, 0, 0, 0)
        _arch["hole", wide] = mask
    return _arch["hole", wide]


def arch_shop(wide, wood, awning):
    """A little shop in an arch: a door, a window and an awning, warm inside at night."""
    w = wide * T
    im = Image.new("RGBA", (w, 40), wood + (255,))
    d = ImageDraw.Draw(im)
    for x in range(0, w, 6):
        d.line((x, 0, x, 39), fill=tuple(int(v * 0.84) for v in wood) + (255,))
    d.rectangle((14, 18, 25, 39), fill=(66, 46, 44, 255), outline=(40, 30, 36, 255))
    d.rectangle((16, 20, 23, 28), fill=(214, 226, 248, 255))
    d.point((23, 31), fill=(244, 206, 96, 255))
    d.rectangle((31, 20, w - 16, 32), fill=(214, 226, 248, 255), outline=(40, 30, 36, 255))
    d.line((w // 2 + 8, 20, w // 2 + 8, 32), fill=(40, 30, 36, 255))
    for i, x in enumerate(range(10, w - 10, 6)):
        d.rectangle((x, 11, x + 5, 17), fill=awning if i % 2 else (250, 246, 234, 255))
    d.line((10, 18, w - 11, 18), fill=(40, 30, 36, 255))
    return im


def lower(t):
    """The arches and the car park under them, the station, the food hall, the gift shop, Pier Nine and the theatre."""
    # the railway
    foot = viaduct(t, 0, 1312, 1094)
    arches(t, 0, 352, foot, [(x, 5, None) for x in (4, 92, 180, 268)], solid=False)
    arches(t, 352, 784, foot, [(376, 5, None), (472, 5, None), (568, 5, None), (664, 5, None)])
    arches(t, 784, 880, foot, [(784, 6, None)])
    shops = [(888, 5, arch_shop(5, (150, 104, 74), (196, 62, 58, 255))), (984, 5, arch_shop(5, (104, 128, 120), (62, 120, 170, 255)))]
    arches(t, 880, 1312, foot, shops)
    base = foot + 48

    # A: the car park under the arches, where the bikers are
    t.ground.paste((72, 78, 88, 255), (360, base - 6, 776, 1480))
    t.ground.paste((94, 98, 106, 255), (362, base - 6, 774, 1478))
    for x in range(396, 770, 46):
        for y0, y1 in ((1408, 1474),):
            t.ground.paste((196, 200, 204, 255), (x, y0, x + 2, y1))
    t.ground.paste((196, 200, 204, 255), (396, 1474, 766, 1476))
    stains(t, 370, 1250, 766, 1470, 9)
    bikes = [(0, 0), (0, 32), (0, 64), (88, 0), (88, 32), (88, 64), (216, 0), (216, 32), (216, 64)]
    for i, x in enumerate(range(418, 760, 46)):
        bx, by = bikes[(i * 4) % 9]
        t.build(piece("bikes", bx, by, bx + 40, by + 32), x, 1456, depth=10)
    for x, y, i in ((750, 1296, 5), (750, 1318, 1), (750, 1340, 6)):
        bx, by = bikes[i]
        t.build(piece("bikes", bx, by, bx + 40, by + 32), x, y, depth=10)
    for x, name in ((372, "bin"), (384, "bin_green")):
        t.set(name, x, 1400, depth=9)
    t.build(burger_van(), 418, 1322, depth=26)
    t.lamp(764, 1404)

    # B: the station at the end of the line, with the arch shops beside it
    path(t, SLAB.crop((16, 16, 32, 32)), 1100, 1380, 1268, 1484)
    shop(t, "station", 1184, 1389)
    t.sign("PORT SILVER", 1184, 1296, over=True)
    shelter(t, 1384, 1382, (222, 62, 62))
    for x in (1328, 1398):
        t.build(taxi(), x, 1450, depth=26)
    t.door("Port_Silver_Station", 1184, 1381, "below", (42, 16))
    t.lawn(896, 1300, 1064, 1360)
    for x, name in ((924, "round"), (984, "pink_small"), (1040, "round_dark")):
        t.tree(name, x, 1350)
    t.lawn(1326, 1104, 1428, 1240)
    for x, y, name in ((1352, 1160, "round"), (1404, 1160, "round_dark"), (1378, 1226, "pink_small")):
        t.tree(name, x, y)
    t.set("bench", 936, 1392, depth=10)
    t.set("bench", 1024, 1392, depth=10)
    bed(t, 896, 1420, 976, 1446, (1, 5, 9))
    for x in (1092, 1276):
        t.lamp(x, 1478)
    t.set("bin_red", 1064, 1392, depth=8)
    t.set("post_ball", 1316, 1400, depth=10)

    # C: the food hall and its stalls, the bakery, the arcade
    path(t, HERRING_STONE, 1660, 1380, 1796, 1484)
    street.market(t, 1728, 1389, "FOOD HALL", "#28685d", True)
    t.door("Port_Silver_Food_Hall", 1728, 1381, "below", (42, 16))
    street.market(t, 1876, 1389, "BAKERY", "#a04c38")
    t.set("stall_red", 1602, 1384, depth=26)
    t.set("stall_blue", 1620, 1260, depth=24)
    t.set("stall_pink", 1620, 1180, depth=24)
    for x, name in ((1564, "crate"), (1580, "crates_brown"), (1660, "crate_brown"), (1646, "box_orange")):
        t.set(name, x, 1270, depth=9)
    street.market(t, 1796, 1180, "ARCADE", "#613978")
    claw_machine(t, 1888, 1176)
    t.set("bench", 1700, 1260, depth=10)
    for x, y, name in ((1750, 1258, "round"), (1880, 1262, "round_dark")):
        t.tree(name, x, y)

    # D: the gift shop, a bandstand and the greengrocer
    t.lawn(2264, 1104, 2516, 1262)
    street.bandstand(t)
    path(t, LIGHT.crop((16, 16, 32, 32)), 2380, 1250, 2412, 1264)
    for x, y, name in ((2286, 1150, "round"), (2500, 1140, "round_dark"), (2290, 1250, "pink_small"), (2500, 1250, "pink_small")):
        t.tree(name, x, y)
    path(t, SAND.crop((16, 16, 48, 48)), 2276, 1380, 2332, 1484)
    street.market(t, 2304, 1389, "GIFTS", "#a2495e", True)
    street.market(t, 2452, 1389, "GREENGROCER", "#407459")
    t.door("Port_Silver_Gift_Shop", 2304, 1381, "below", (42, 16))
    for x, name in ((2404, "box_red"), (2417, "box_orange"), (2494, "crate"), (2510, "crates_brown")):
        t.set(name, x, 1396, depth=8)
    t.set("bench", 2220, 1392, depth=10)

    # E: a court, the club, Pier Nine and the evening garden
    court(t, 2648, 1108)
    t.lawn(2824, 1108, 3184, 1176)
    for x, name in ((2846, "round"), (2910, "pink_small"), (2976, "round_dark"), (3040, "pink_small"), (3104, "round"), (3164, "round_dark")):
        t.tree(name, x, 1166)
    shop(t, "club", 2712, 1384, "CLUB UMBREON", 70, (52, 28, 92, 255))
    shop(t, "restaurant", 2874, 1361, "PIER NINE", 92, (110, 40, 44, 255))
    t.lawn(2984, 1204, 3184, 1384)
    for x in (3008, 3080, 3152):
        t.tree("round_dark", x, 1288)
        t.set("bench", x, 1362, depth=10)
    for x in (2988, 3176):
        t.lamp(x, 1380)
    t.door("Port_Silver_Restaurant", 2874, 1353, "below", (42, 16))
    for x in (2806, 2942):
        t.set("table_yellow", x, 1440, depth=12)
        t.set("umbrella", x, 1430, depth=2, solid=False)
        t.set("chair_left", x - 24, 1440, depth=8, solid=False)
        t.set("chair_right", x + 24, 1440, depth=8, solid=False)
    for x in (2990, 3050):
        t.set("table_grey", x, 1434, depth=12)
    t.lamp(2664, 1474)
    t.lamp(3108, 1474)

    # F: the topiary garden and the theatre
    t.lawn(3480, 1100, 3728, 1172)
    for i, x in enumerate(range(3500, 3720, 38)):
        t.set(("topiary_leaf", "topiary_tall", "topiary")[i % 3], x, 1140, depth=9)
    t.hedge(3500, 1146, 3560, 1168)
    t.hedge(3590, 1146, 3660, 1168)
    t.hedge(3680, 1146, 3716, 1168)
    t.solid(3490, 1140, 230, 26)
    shop(t, "theatre", 3404, 1384)
    t.sign("THEATRE", 3404, 1308, (20, 84, 66, 255), over=True)
    path(t, BRICK.crop((16, 16, 48, 48)), 3376, 1384, 3432, 1484)
    t.lawn(3490, 1300, 3728, 1390)
    for x, y, name in ((3520, 1378, "round"), (3580, 1370, "round_dark"), (3640, 1380, "pink_small"), (3700, 1374, "round")):
        t.tree(name, x, y)
    for x in (3350, 3458):
        t.lamp(x, 1474)
    t.set("bench", 3550, 1420, depth=10)
    bed(t, 3640, 1410, 3724, 1436, (0, 9, 7))


HERRING_STONE = g4(0, 16752).crop((16, 16, 32, 32))


def stains(t, x0, y0, x1, y1, n):
    """Oil on the tarmac."""
    for _ in range(n):
        w = t.rng.randrange(10, 26)
        im = Image.new("RGBA", (w, w // 2))
        ImageDraw.Draw(im).ellipse((0, 0, w - 1, w // 2 - 1), fill=(40, 42, 54, 70))
        t.ground.alpha_composite(im, (t.rng.randrange(x0, x1 - w), t.rng.randrange(y0, y1 - w)))


def burger_van():
    """The van that feeds the bikers: the delivery van with its side open."""
    im = prop("truck").copy()
    d = ImageDraw.Draw(im)
    d.rectangle((44, 34, 86, 50), fill=(66, 46, 44, 255), outline=(56, 64, 96, 255))
    d.rectangle((46, 36, 84, 44), fill=(250, 214, 130, 255))
    for i, x in enumerate(range(42, 88, 6)):
        d.rectangle((x, 28, x + 5, 35), fill=(206, 62, 58, 255) if i % 2 else (250, 246, 234, 255))
    d.line((42, 36, 88, 36), fill=(110, 40, 44, 255))
    d.rectangle((42, 51, 88, 53), fill=(226, 226, 230, 255), outline=(92, 98, 116, 255))
    d.ellipse((50, 6, 74, 24), fill=(226, 160, 84, 255), outline=(120, 74, 40, 255))
    d.rectangle((49, 14, 75, 16), fill=(120, 190, 84, 255))
    d.rectangle((49, 17, 75, 19), fill=(120, 60, 44, 255))
    for x, y in ((56, 9), (63, 8), (68, 11)):
        d.point((x, y), fill=(255, 238, 196, 255))
    return im


def claw_machine(t, cx, base):
    im, lit = Image.new("RGBA", (18, 32)), Image.new("RGBA", (18, 32))
    d, g = ImageDraw.Draw(im), ImageDraw.Draw(lit)
    d.rectangle((0, 0, 17, 31), fill=(226, 74, 120, 255), outline=LINE)
    d.rectangle((1, 1, 16, 4), fill=(255, 214, 92, 255))
    d.rectangle((2, 6, 15, 20), fill=(150, 206, 232, 255), outline=(110, 40, 70, 255))
    d.line((8, 7, 8, 11), fill=(92, 98, 116, 255))
    d.line((6, 13, 8, 11), fill=(92, 98, 116, 255))
    d.line((10, 13, 8, 11), fill=(92, 98, 116, 255))
    for x, colour in ((3, (250, 206, 82, 255)), (6, (232, 96, 92, 255)), (9, (112, 180, 104, 255)), (12, (150, 112, 206, 255))):
        d.rectangle((x, 17, x + 2, 19), fill=colour)
    d.rectangle((3, 23, 7, 25), fill=(40, 40, 56, 255))
    d.rectangle((10, 23, 14, 28), fill=(40, 40, 56, 255))
    g.rectangle((1, 1, 16, 4), fill=(255, 230, 140, 255))
    g.rectangle((3, 7, 14, 16), fill=(190, 236, 250, 255))
    t.build(im, cx, base, depth=12, inset=0, glow=lit)
    t.light(cx, base - 8, 1.0, 0.4)


def court(t, x, y):
    """A basketball court on a corner of the block."""
    w, h = 152, 104
    im = Image.new("RGBA", (w, h), (196, 108, 74, 255))
    d = ImageDraw.Draw(im)
    for i in range(0, w, 2):
        d.point((i, (i * 37) % h), fill=(184, 96, 66, 255))
        d.point((i, (i * 61 + 17) % h), fill=(208, 122, 86, 255))
    white = (244, 236, 222, 255)
    d.rectangle((0, 0, w - 1, h - 1), outline=(92, 98, 104, 255))
    d.rectangle((4, 4, w - 5, h - 5), outline=white, width=2)
    d.line((w // 2, 5, w // 2, h - 6), fill=white, width=2)
    d.ellipse((w // 2 - 17, h // 2 - 17, w // 2 + 17, h // 2 + 17), outline=white, width=2)
    for side in (0, 1):
        x0 = 5 if not side else w - 36
        d.rectangle((x0, h // 2 - 16, x0 + 30, h // 2 + 16), fill=(74, 118, 168, 255), outline=white, width=2)
        d.arc((x0 + 14 if not side else x0 - 16, h // 2 - 15, x0 + 46 if not side else x0 + 16, h // 2 + 15), -90 if not side else 90, 90 if not side else 270, fill=white, width=2)
    t.ground.alpha_composite(im, (x, y))
    hoop = Image.new("RGBA", (22, 44))
    d = ImageDraw.Draw(hoop)
    d.rectangle((1, 0, 5, 18), fill=(244, 246, 250, 255), outline=LINE)
    d.rectangle((3, 18, 5, 43), fill=(92, 104, 120, 255), outline=LINE)
    d.ellipse((6, 11, 17, 15), outline=(226, 96, 52, 255), width=2)
    for x0 in (8, 11, 14):
        d.line((x0, 15, x0 + (1 if x0 < 11 else 0 if x0 == 11 else -1), 22), fill=(230, 232, 236, 255))
    t.build(hoop, x + 8, y + h // 2 + 14, depth=7, inset=2)
    t.build(flip(hoop), x + w - 8, y + h // 2 + 14, depth=7, inset=2)


# -- the front ---------------------------------------------------------------------------------------
_concrete = []


def concrete(t):
    """Big poured slabs, a little worn."""
    if not _concrete:
        im = Image.new("RGBA", (64, 64), (172, 176, 178, 255))
        d = ImageDraw.Draw(im)
        for _ in range(110):
            x, y = t.rng.randrange(64), t.rng.randrange(64)
            d.line((x, y, x + t.rng.randrange(3), y), fill=t.rng.choice(((166, 170, 172, 255), (178, 182, 184, 255), (168, 172, 176, 255))))
        for i in (0, 32):
            for j in (0, 32):
                d.rectangle((i, j, i + 31, j), fill=(148, 152, 156, 255))
                d.rectangle((i, j, i, j + 31), fill=(148, 152, 156, 255))
                d.line((i + 1, j + 1, i + 31, j + 1), fill=(186, 190, 192, 255))
                d.line((i + 1, j + 1, i + 1, j + 31), fill=(186, 190, 192, 255))
        _concrete.append(im)
    return _concrete[0]


CONTAINERS = {"blue": 18171, "red": 18219, "orange": 18267, "green": 18315}


def container(colour, frosty=False):
    y = CONTAINERS[colour]
    return g4(49 if frosty else 1, y, 47, 37)


def stack(t, x, base, columns):
    """Containers, a list of colours from the ground up for each column."""
    im = Image.new("RGBA", (47 * len(columns), 37 + 25 * (max(len(c) for c in columns) - 1)))
    for i, colours in enumerate(columns):
        for j, colour in enumerate(colours):
            im.alpha_composite(container(colour), (i * 47, im.height - 37 - j * 25))
    t.build(im, x, base, depth=24, inset=1)


def bollard():
    im = Image.new("RGBA", (12, 15))
    d = ImageDraw.Draw(im)
    d.rectangle((3, 4, 8, 13), fill=(66, 72, 88, 255), outline=(34, 38, 52, 255))
    d.ellipse((1, 0, 10, 6), fill=(104, 112, 130, 255), outline=(34, 38, 52, 255))
    d.line((4, 2, 7, 2), fill=(170, 178, 194, 255))
    d.line((5, 7, 5, 11), fill=(120, 128, 146, 255))
    return im


def docks(t):
    """Warehouses, cranes and containers, with the water right there."""
    x0, x1, y0, y1 = LAND[0] + 4, 2300, FRONT, LAND[3] - 4
    t.ground.paste((74, 82, 96, 255), (x0, y0 - 2, x1, y0 + 2))
    t.ground.paste((222, 228, 232, 255), (x0, y0, x1, y0 + 3))
    t.pave(concrete(t), x0, y0 + 3, x1, y1)
    silver_detail.quay(t)
    side = ch(31, 24, 32, 26, False)
    for y in range(FRONT, 1968, 32):
        t.ground.alpha_composite(side, (LAND[0] - 2, y))
    # lines to keep behind, and the crane's rails
    for x in range(x0 + 20, x1 - 10, 24):
        t.ground.paste((232, 192, 72, 255), (x, 1948, x + 16, 1951))
    for y in (1908, 1922):
        t.ground.paste((112, 118, 128, 255), (420, y, 1040, y + 3))
        t.ground.paste((206, 210, 216, 255), (420, y, 1040, y + 1))
    stains(t, 380, 1770, 2280, 1900, 26)
    for x in range(400, 2300, 118):
        t.build(bollard(), x, 1968, depth=7, inset=1)

    shop(t, "warehouse", 452, 1744)
    stack(t, 806, 1700, (("green",), ("blue",)))
    shop(t, "warehouse", 984, 1744)
    t.build(building("crane"), 702, 1802, depth=20, inset=60)
    t.set("crate", 652, 1908, depth=10)
    t.set("crates_brown", 372 + 24, 1770, depth=10)
    t.set("crate_tall", 412, 1772, depth=10)
    t.build(g4(1, 17031, 123, 105), 1172, 1822, depth=30)
    stack(t, 1176, 1700, (("blue", "red"), ("green", "orange"), ("red",)))
    stack(t, 1384, 1700, (("orange", "blue"), ("red", "green", "blue"), ("green", "red")))
    shop(t, "harbour_office", 1560, 1750)
    t.sign("HARBOUR OFFICE", 1560, 1700, over=True)
    t.build(prop("truck_open"), 1692, 1744, depth=26)
    stack(t, 1850, 1700, (("green", "orange", "red"), ("blue", "green"), ("orange", "red"), ("red", "blue", "green")))
    stack(t, 1850, 1790, (("red", "blue"), ("green",), ("blue", "orange"), ("orange",)))
    shop(t, "warehouse", 2040, 1744)
    shop(t, "warehouse", 2192, 1744)
    t.sign("FISH MARKET", 2192, 1684, over=True)
    for x, name in ((2104, "crate"), (2120, "crate_tall"), (2136, "crates_brown"), (2256, "crate"), (2272, "crate_brown")):
        t.set(name, x, 1752, depth=9)
    t.set("banner_fish", 2246, 1790, depth=8)
    t.set("bench", 2060, 1790, depth=10)
    for x in (440, 760, 1080, 1480, 1780, 2090):
        t.lamp(x, 1944)


def blob(t, x0, y0, x1, y1, rough=5, r=40, flat_top=False):
    """An uneven shape inside a box, as a mask the size of the box."""
    w, h = x1 - x0, y1 - y0
    waves = [(k, t.rng.uniform(0, 6.3), a) for k, a in ((3, 1.0), (5, 0.9), (8, 0.6), (13, 0.4))]
    mask = Image.new("L", (w, h), 0)
    px = mask.load()
    r = min(r, w // 2 - 1, h // 2 - 1)
    for y in range(h):
        for x in range(w):
            dx = max(r - x, x - (w - 1 - r), 0)
            dy = max(r - y, y - (h - 1 - r), 0)
            far = math.hypot(dx, dy) if dx and dy else max(dx, dy)
            angle = math.atan2((y - h / 2) / h, (x - w / 2) / w)
            edge = rough * (1 + 0.45 * sum(math.sin(k * angle + p) * a for k, p, a in waves))
            if flat_top and y < h / 2:
                edge = edge * 0.3 + 1.5
            edge = max(edge, 2)
            if far <= r - edge:
                px[x, y] = 255
    return mask


def shrink(mask, by):
    return mask.filter(ImageFilter.MinFilter(by * 2 + 1))


def moved(mask, dx, dy):
    out = Image.new("L", mask.size, 0)
    out.paste(mask, (dx, dy))
    return out


ROCK = {"line": (70, 74, 90, 255), "dark": (112, 118, 132, 255), "mid": (150, 156, 168, 255), "light": (212, 216, 224, 255)}


def rock_pool(t, x0, y0, x1, y1, rough=5, r=40, flat_top=False, solid=True, water="pool"):
    """A pool in the rocks: a pale lip, a shaded wall on the far side and clear water."""
    mask = blob(t, x0, y0, x1, y1, rough, r, flat_top)
    t.ground.paste(ROCK["light"], (x0, y0), mask)
    inner = shrink(mask, 2)
    t.ground.paste(ROCK["line"], (x0, y0), inner)
    hole = shrink(mask, 3)
    t.ground.paste(ROCK["dark"], (x0, y0), hole)
    wet = ImageChops.multiply(hole, moved(hole, 0, 7))
    t.fill(water, x0, y0, x1, y1, wet)
    edge = ImageChops.subtract(wet, ImageChops.multiply(wet, moved(wet, 0, 2)))
    t.ground.paste((206, 238, 248, 255), (x0, y0), edge)
    if solid:
        w, h = x1 - x0, y1 - y0
        k = min(r, h // 2, w // 2) * 0.45
        t.solid(x0 + 6, y0 + k, w - 12, h - 2 * k)
        t.solid(x0 + k, y0 + 6, w - 2 * k, h - 14)
    return mask


def starfish(colour):
    im = Image.new("RGBA", (9, 9))
    dark = tuple(int(v * 0.7) for v in colour) + (255,)
    for x, y in ((4, 0), (4, 1), (3, 2), (4, 2), (5, 2), (0, 3), (1, 3), (2, 3), (3, 3), (4, 3), (5, 3), (6, 3), (7, 3), (8, 3), (1, 4), (2, 4), (3, 4), (4, 4), (5, 4),
                 (6, 4), (7, 4), (2, 5), (3, 5), (4, 5), (5, 5), (6, 5), (2, 6), (3, 6), (5, 6), (6, 6), (1, 7), (2, 7), (6, 7), (7, 7), (1, 8), (7, 8)):
        im.putpixel((x, y), colour + (255,) if y < 5 else dark)
    im.putpixel((4, 3), (255, 240, 220, 255))
    return im


def pools(t):
    """The rock pools: a shelf of grey rock with the tide left in it, below a promenade."""
    x0, x1 = 2300, LAND[2] - 4
    t.pavement(FLAG, x0, FRONT, x1 + 4, 1632, 8)
    t.pavement(FLAG, x0, FRONT, 2424, LAND[3] - 4, 8)
    centre = ch(19, 10, 21, 12, False)
    shelf = Image.new("L", (x1 - 2408 - 6, 372), 0)
    px = shelf.load()
    for x in range(shelf.width):
        top = 10 + round(3 * math.sin(x * 0.035) + 3 * math.sin(x * 0.011 + 2) + 2 * math.sin(x * 0.09))
        for y in range(top, shelf.height):
            px[x, y] = 255
    t.ground.paste(ROCK["line"], (2408, 1614), shelf)
    t.ground.paste(ROCK["light"], (2408, 1615), shelf.crop((0, 0, shelf.width, 368)))
    t.pave(centre, 2408, 1618, 2408 + shelf.width, 1980, shelf.crop((0, 0, shelf.width, 362)))
    # the shelf breaks off into the sea instead of ending in a wall
    edge = ch(18, 9, 22, 13, False)
    t.fill("deep", 2424, 1984, x1 + 24, 2016)
    t.fill("deep", x1 - 12, 1636, x1 + 24, 1984)
    for i, x in enumerate(range(2416, x1 - 12, 16)):
        dip = (0, 2, 1, 3, 1, 0, 2)[i % 7]
        cell = edge.crop((16 + (i % 2) * 16, 44, 32 + (i % 2) * 16, 64))
        t.ground.paste(ROCK["mid"], (x, 1966, x + 16, 1968 + dip))
        t.ground.alpha_composite(cell, (x, 1964 + dip))
        t.ground.paste((196, 226, 240, 255), (x, 1985 + dip, x + 16, 1986 + dip))
    for i, y in enumerate(range(1636, 1968, 16)):
        t.ground.alpha_composite(edge.crop((44, 16 + (i % 2) * 16, 64, 32 + (i % 2) * 16)), (x1 - 20, y))
    t.ground.alpha_composite(edge.crop((44, 44, 64, 64)), (x1 - 20, 1964))
    # cracks and worn patches
    for _ in range(26):
        x, y, w = t.rng.randrange(2430, x1 - 120), t.rng.randrange(1650, 1930), t.rng.randrange(36, 96)
        worn = blob(t, x, y, x + w, y + w // 2, 4, 20)
        t.ground.paste(t.rng.choice(((176, 180, 190, 255), (198, 202, 210, 255), (170, 182, 172, 255))), (x, y), worn.point(lambda v: v * 90 // 255))
    for _ in range(120):
        x, y = t.rng.randrange(2420, x1 - 40), t.rng.randrange(1640, 1960)
        im = Image.new("RGBA", (26, 10))
        d = ImageDraw.Draw(im)
        a, b = t.rng.randrange(2, 8), t.rng.randrange(2, 8)
        d.line((0, a, 9, b, 17, a, 25, b), fill=t.rng.choice(((140, 146, 158, 255), (150, 156, 168, 255), (196, 200, 208, 255))))
        t.ground.alpha_composite(im, (x, y))
    foam = rock_pool(t, 2584, 1836, 2738, 1930, 6, 40)
    rock_pool(t, 2476, 1716, 2648, 1806, 6, 40)
    rock_pool(t, 2672, 1692, 2764, 1748, 5, 26)
    rock_pool(t, 2446, 1846, 2546, 1920, 6, 34)
    rock_pool(t, 2859, 1732, 3369, 1930, 5, 56, flat_top=True)
    rock_pool(t, 3552, 1722, 3714, 1806, 6, 40)
    rock_pool(t, 3452, 1842, 3622, 1926, 6, 40)
    rock_pool(t, 3410, 1744, 3500, 1800, 5, 26)
    # a foam party for one
    bubbles = Image.new("RGBA", foam.size)
    d = ImageDraw.Draw(bubbles)
    for _ in range(46):
        x, y, r = t.rng.randrange(26, 126), t.rng.randrange(24, 74), t.rng.choice((3, 4, 5, 6, 8))
        d.ellipse((x - r, y - r, x + r, y + r), fill=(238, 248, 254, 255), outline=(188, 214, 236, 255))
        d.point((x - r // 2, y - r // 2), fill=(255, 255, 255, 255))
    t.ground.paste(bubbles, (2584, 1836), bubbles)
    t.build(prop("balloons"), 2750, 1848, depth=8, solid=False)
    # islands, weed, shells
    for x, y, name in ((3010, 1846, "rock_dark"), (3240, 1872, "rock_grey"), (3130, 1800, "rock_dark"), (2540, 1770, "rock_grey"), (3640, 1776, "rock_dark")):
        t.build(prop(name), x, y, depth=8, solid=False)
    for x, y, name in ((2460, 1700, "rock_big"), (2800, 1790, "rock_dark"), (2806, 1946, "rock_grey"), (3400, 1850, "rock_grey"), (3700, 1650, "rock_big"),
                       (3520, 1700, "rock_grey"), (2570, 1944, "rock_dark"), (3680, 1890, "rock_big"), (3720, 1950, "rock_dark"), (2430, 1950, "rock_dark")):
        t.set(name, x, y, depth=12)
    for x, y, c in ((2660, 1690, (236, 132, 72)), (2830, 1760, (214, 92, 132)), (3392, 1760, (236, 132, 72)), (3530, 1830, (214, 92, 132)), (2560, 1826, (240, 190, 90)),
                    (3330, 1680, (240, 190, 90)), (2930, 1950, (214, 92, 132)), (3260, 1952, (236, 132, 72)), (3650, 1836, (236, 132, 72))):
        t.ground.alpha_composite(starfish(c), (x, y))
    t.post("Sign_Rock_Pools", "Silver Rock Pools\nIf you pick something up, put it back. The Krabby live by the same rule.", 2436, 1660)
    # the way down from the street, and somewhere to sit
    t.lamp(2388, 1712)
    t.lamp(2338, 1900)
    t.set("bench", 2360, 1790, depth=10)
    for x in range(2470, 3720, 200):
        t.lamp(x, 1618)
    for x in (2560, 2960, 3160, 3560):
        t.set("bench", x, 1612, depth=10)
    t.set("bin_red", 2920, 1612, depth=8)


def harbour(t):
    """Everything afloat. Boats keep a tile apart, or they would rock as one."""
    def ship(x0, y0, x1, y1):
        return whole_thing(piece("boats", x0, y0, x1, y1), 0.2, fill=False)
    cargo, empty = ship(3, 4, 132, 71), ship(3, 173, 132, 240)
    red, red_left = ship(153, 684, 282, 753), ship(150, 755, 282, 825)
    purple = ship(101, 826, 282, 894)
    ferry, cream, motor = ship(3, 1845, 170, 1940), ship(3, 1104, 240, 1237), ship(146, 968, 267, 1025)
    sails = [ship(85, 2071, 127, 2107), ship(0, 2113, 42, 2150), ship(0, 2156, 42, 2192), ship(0, 2241, 42, 2291)]
    masts = [ship(214, 2200, 281, 2263), ship(209, 2264, 275, 2326)]
    rowing, tender = ship(0, 1788, 66, 1823), ship(12, 2356, 80, 2388)
    for im, x, base in (
        (cargo,476,2100), (red,684,2134), (rowing,842,2058),
        (ferry,1220,2116), (tender,1352,2068), (cream,1660,2220),
        (sails[0],2110,2060), (masts[0],2196,2130), (sails[2],2290,2055),
        (sails[1],2250,2240), (prop("yacht_blue"),2420,2130),
        (prop("yacht_gold"),3220,2130), (sails[3],3360,2060),
        (red_left,3580,2280), (prop("yacht_left"),180,360),
        (sails[2],90,470), (masts[1],250,500), (prop("yacht_up"),284,1040),
        (masts[0],108,1590), (tender,252,1650), (cargo,140,1840),
        (prop("yacht_up"),3808,420), (sails[1],3930,380),
        (prop("yacht_right"),3960,560), (cream,3950,1260),
        (sails[2],3810,1330), (masts[1],3990,1400), (motor,3910,1900)):
        t.boat(im,x,base)


def readable(t):
    """What the boards and signs say."""
    for name, text, cx, base, w in (
        ("Sign_Station", "Port Silver Station\nThe next train is on time. We're as surprised as you are.", 1184, 1389, 150),
        ("Sign_Hotel", "Silver Quay Hotel\nBreakfast is from seven. The pool is on the roof next door, so please use the stairs and not the window.", 1184, 888, 110),
        ("Sign_Bus_Stop", "Buses to everywhere\nEvery ten minutes, or three at once every half an hour.", 1392, 946, 70),
        ("Sign_Flats", "Quayside Flats\nNo ball games. That means you, number nine.", 601, 882, 80),
        ("Sign_Card_Mart", "Port Silver Card Mart\nNew packs in! Please open them in the shop, because we like to watch.", 1735, 884, 110),
        ("Sign_Town_Hall", "Town Hall\nPlease take a ticket. If the ticket machine's broken, please take a ticket to report it.", 2317, 882, 110),
        ("Sign_Museum", "Card Museum\nClosed until we find the key. We think it's in the museum.", 2456, 878, 90),
        ("Sign_Neo_Cup", "Home of the Neo Cup\nNo running, no shouting and no bending the cards.", 2901, 866, 130),
        ("Sign_Tower", "Bakushin\nAll visitors must sign the book. Has anybody seen the book?", 3497, 898, 120),
        ("Sign_Arches", "The Arches\nBike repairs on the left, hot tea on the right. Please don't mix them up.", 966, 1246, 150),
        ("Sign_Burger_Van", "Burgers\nSmall, medium or are you sure?", 424, 1322, 70),
        ("Sign_Food_Hall", "Food Hall\nSmell everything. Pay for some of it.", 1728, 1388, 110),
        ("Sign_Bakery", "Bakery\nWe bake all night, so please buy a bun and keep us awake.", 1872, 1384, 70),
        ("Sign_Arcade", "Arcade\nOut of order: the racing game, the photo booth and the front door.", 1790, 1178, 70),
        ("Sign_Claw", "A keyring is wedged against the glass. It's a really good keyring.", 1888, 1174, 18),
        ("Sign_Gifts", "Silver Gifts\nPresents for everybody you forgot about until now.", 2304, 1389, 120),
        ("Sign_Bandstand", "Bandstand\nBrass band every Sunday. Peace and quiet every Monday.", 2396, 1258, 90),
        ("Sign_Club", "Club Umbreon\nWe open when it gets dark and close when it stops.", 2716, 1384, 110),
        ("Sign_Pier_Nine", "Pier Nine\nThere isn't a pier, and nobody's ever found the other eight.", 2874, 1360, 90),
        ("Sign_Theatre", "Theatre\nTonight: a very long play about a lighthouse. Tomorrow: the other half.", 3404, 1384, 90),
        ("Sign_Harbour_Office", "Harbour Office\nPlease don't feed the cranes.", 1560, 1748, 100),
        ("Sign_Fish_Market", "Fish Market\nFresh this morning. Please don't ask us in the afternoon.", 2192, 1744, 80),
    ):
        t.read(name, text, cx, base, w)
    t.post("Sign_Bird_Park", "Bird Park\nPlease don't feed the birds. They've had four breakfasts.", 1748, 452)
    t.post("Sign_Allotments", "Silver Allotments\nWe've counted the strawberries.", 2236, 452)


def places(t):
    """Doors, fishing and every spot the story needs."""
    t.door("Port_Silver_Lake", 2048, 266, "below", (96, 20))
    gate = prop("gate")
    x, y = t.build(gate, 2048, 304, depth=20, solid=False)
    t.solid(x, 288, 16, 12)
    t.solid(x + gate.width - 20, 288, 16, 12)
    t.solid(1990, 226, 116, 20)
    t.fishing.append(("Fish_Down", 3114, 1715, 410, 29))
    for name, x, y in (("Station_Front", 1184, 1422), ("Hotel_Front", 1184, 920), ("Rock_Pool_Olly", 3070, 1717), ("Rock_Pool_Ellie", 3158, 1717),
                       ("Rock_Pool_Player", 3114, 1717), ("Docks_Alexander", 1667, 1840), ("Docks_Bill", 1711, 1840), ("Lake_Entrance", 2048, 352),
                       ("Burglar_Start", 1800, 470), ("Burglar_Escape", 2256, 476), ("Tower_Front", 3497, 930), ("Silver_Meet", 1765, 957),
                       ("Gang_1", 493, 1265), ("Gang_2", 592, 1274), ("Gang_3", 701, 1267), ("Gang_4", 542, 1326), ("Gang_5", 657, 1328), ("Gang_6", 478, 1376),
                       ("Gang_7", 600, 1380), ("Gang_8", 708, 1374), ("Gang_9", 546, 1412), ("Gang_10", 658, 1410),
                       ("Gang_Street_1", 873, 703), ("Gang_Street_2", 2400, 712), ("Gang_Street_3", 3402, 1210), ("Gang_Street_4", 736, 1818)):
        t.marker(name, x, y)
    t.person("Tourist With A Map", 1978, 482)
    t.person("School Kid Harvey", 2486, 1446)
    t.set("sign_green", 1978, 452, depth=8, inset=8)


def city():
    t = Town("Port_Silver", 256, 160)
    t.spawn = (1184, 1422)
    streets(t)
    silver_detail.kerbs(t,COLS.values(),ROWS.values())
    cycleway(t)
    edges(t)
    walk(t)
    square(t)
    homes(t)
    middle(t)
    lower(t)
    docks(t)
    neighbourhoods(t)
    pools(t)
    silver_detail.tide(t)
    harbour(t)
    tramway(t)
    readable(t)
    silver_detail.overhead(t)
    places(t)
    return t


MAPS = {"Port_Silver": city}

def cycleway(t):
    from random import Random
    r = Random(202)
    d = ImageDraw.Draw(t.ground)
    for a,b in COLS.values():
        x0,x1 = a+40,b-40
        d.rectangle((x0,569,x1,587),'#427d79')
        d.line((x0,569,x1,569),'#c9d9cc',2)
        for x in range(x0+36,x1-32,128):
            for u in (x,x+12):
                d.ellipse((u-4,578,u+4,585),outline='#eee9cd')
            d.line((x,581,x+4,575,x+7,581,x,581,x+10,576,x+12,581),'#eee9cd')
            d.line((x+8,574,x+11,574),'#eee9cd')
            d.line((x+22,575,x+27,579,x+22,583),'#eee9cd',2)
        for _ in range(64):
            x,y=r.randint(x0,x1-19),r.choice((515,531,556,582,1014,1030,1062))+r.randint(-3,3)
            d.line((x,y,x+r.randint(2,18),y),r.choice(('#536f71','#688b80') if y>575 and y<590 else ('#535c69','#69727e')))
    for x,y,c in ((514,537,'navy'),(593,537,'red'),(1350,535,'teal'),(2410,535,'white'),
                  (3050,534,'blue'),(3540,535,'dark'),(3610,535,'gold'),
                  (452,1030,'white'),(955,1031,'teal'),(2680,1030,'navy'),(3150,1031,'red')):
        t.set('car_'+c,x,y,depth=21)


def delivery():
    im = Image.new('RGBA',(68,44))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((1,35,67,43),4,(30,35,54,85))
    d.polygon([(2,35),(2,19),(11,7),(27,7),(27,36)],'#36878d',LINE)
    d.polygon([(4,20),(12,10),(22,10),(22,20)],'#364760',LINE)
    d.line((7,18,13,11,20,11),'#96d6df',2)
    d.rectangle((25,2,65,36),'#e5dfc9',LINE)
    d.rectangle((26,3,64,10),'#fff9df')
    d.rectangle((26,26,64,32),'#30808a')
    d.rectangle((2,25,6,28),'#ffe999')
    d.line((17,23,21,23),LINE,2)
    d.polygon([(36,17),(45,21),(55,17),(51,24),(40,24)],'#275469')
    d.polygon([(45,11),(45,19),(37,16)],'#d47140')
    for x in (13,54):
        d.ellipse((x-6,29,x+6,41),'#292b3b')
        d.ellipse((x-3,32,x+3,38),'#9cabb5',LINE)
    return im


def neighbourhoods(t):
    for x,y in ((734,968),(1596,973),(2704,1464)):
        for u in (x-12,x+12):
            t.build(piece('bikes',0,0,40,32),u,y,depth=9)
    for x,y in ((394,968),(1530+37,946),(1846,960),(2958,1380),(3510,1280),(3700,1280),(560,1810),(942,1810)):
        t.lamp(x,y,reach=1.8,energy=.65)
    for x,y in ((578,836),(1735,824),(2874,1276),(3404,1316),(2712,1320)):
        t.light(x,y,1.3,.48)
    t.set('bench',626,963,depth=10)
    t.set('bin_green',518,965,depth=8)
    t.set('topiary_leaf',1820,957,depth=9)
    for x in (2990,3050):
        for dx,side in ((-20,'left'),(20,'right')):
            t.set('chair_'+side,x+dx,1436,depth=8)
    bed(t,3110,1412,3178,1440,(4,5,8))
    bed(t,3000,1306,3166,1336,(4,6,7))
    t.lawn(3508,1220,3708,1270)
    for x in (3530,3686):
        t.tree('pink_small',x,1260)
    bed(t,3560,1230,3656,1258,(1,4,9))
    for x in (3576,3642):
        t.set('bench',x,1292,depth=10)
    t.set('bench',3680,1466,depth=10)
    bed(t,3334,1120,3450,1150,(0,3,5))
    for x,y in ((497,1815),(954,1864),(2480,1034)):
        t.build(delivery(),x,y,depth=19)
    for x,y in ((397,1854),(582,1668),(803,1836),(1040,1796)):
        for dx,dy,key in ((0,0,'crates_brown'),(28,3,'crate_tall'),(13,16,'crate')):
            t.set(key,x+dx,y+dy,depth=11)
    stack(t,560,1884,(('blue',),('orange',)))
