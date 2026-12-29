"""Port Silver Lake: a wide, quiet lake in grounds as well kept as a castle's, with a thick wood of firs all round them
and one path all the way round the water.

In from the south under the arch, between clipped hedges. The fishing pier is long and thin and comes down from the north shore, the boathouse
stands on its stilts in the west, the stream leaves under the bridge in the east and the picnic is on the grass by the arch.
"""
import math

import numpy as np
from PIL import ImageChops, ImageDraw, ImageFilter

from drawn import drawn
from room_kit import Image
from town_kit import T, Town, ch, flower, ramp, recolour

W, H = 2560, 1760
CX, CY = 1280, 800
SHORE, PATH, WOODS = (690, 420), (832, 540), (960, 650)        # half the width and height of each ring
WIDE = 28                                                      # half the path
STREAM = [(CX + 620, CY), (CX + 760, CY), (CX + 940, CY + 6), (CX + 1080, CY - 14), (W + 60, CY - 30)]
FOUNTAIN = (1280, 880)
ISLANDS = [(930, 700, 116, 54), (1640, 980, 92, 44)]
PIER = (1280, 292, 610)                                        # middle, top, how far out
JETTY = (590, 790, 660, 838)
PICNIC = (1660, 1452)

BEDS = (56, 124, 237, 303)                                     # flower beds, by their angle on the path
FISHING = (1160, 540, 1920, 800)                               # the lines and the fish that come to them

GRAVEL = recolour(ch(24, 26, 26, 28, False), ramp((0, (150, 148, 152)), (105, (166, 164, 168)), (124, (186, 184, 186)), (135, (200, 198, 198)), (150, (216, 215, 214))))
FOAM, SAND, WET, LIP = (208, 236, 238), (206, 200, 180), (170, 170, 158), (78, 130, 110)


def ring(size, wander=0.0, grow=0):
    """Points round the lake: an ellipse that wanders a little, or not at all."""
    out = []
    for i in range(720):
        a = i * math.pi / 360
        k = 1 + wander * (1.3 * math.sin(3 * a + 1.1) + math.sin(5 * a + 2.0) + 0.6 * math.sin(8 * a + 0.4))
        out.append((CX + (size[0] * k + grow) * math.cos(a), CY + (size[1] * k + grow) * math.sin(a)))
    return out


def on(size, degrees, out=0):
    """A spot on one of the rings, `out` pixels further from the lake. 0 is east, 90 south."""
    x, y = ring(size, 0.014 if size == SHORE else 0, out)[round(degrees * 2) % 720]
    return round(x), round(y)


def noise(t, cell, seed):
    rng = np.random.default_rng(seed)
    small = rng.random((t.h // cell + 3, t.w // cell + 3)) * 255
    im = Image.fromarray(small.astype("uint8")).resize((t.w + cell * 2, t.h + cell * 2), Image.BICUBIC).crop((0, 0, t.w, t.h))
    return np.asarray(im, dtype=np.float32) / 127.5 - 1


def rough(mask, grain, blur=5, by=0.2):
    """The same shape with an edge nobody drew with a ruler."""
    return np.asarray(mask.filter(ImageFilter.GaussianBlur(blur)), dtype=np.float32) / 255 + grain * by > 0.5


def shift(m, dx, dy):
    out = np.zeros_like(m)
    h, w = m.shape
    out[max(0, dy):h + min(0, dy), max(0, dx):w + min(0, dx)] = m[max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)]
    return out


def picture_of(m):
    return Image.fromarray((m * 255).astype("uint8"))


def shapes(t):
    """Where the water, the path and the open grass are, as arrays of yes and no."""
    blank = lambda: Image.new("L", (t.w, t.h), 0)
    coarse = noise(t, 44, 5)
    im = blank()
    ImageDraw.Draw(im).polygon(ring(SHORE, 0.014), fill=255)
    lake_ = rough(im, coarse, 9, 0.3)
    im = blank()
    for x, y, a, b in ISLANDS:
        ImageDraw.Draw(im).ellipse((x - a, y - b, x + a, y + b), fill=255)
    land = rough(im, coarse, 7, 0.3)
    im = blank()
    ImageDraw.Draw(im).line(STREAM, fill=255, width=46, joint="curve")
    stream = rough(im, noise(t, 30, 3), 6, 0.2) & ~lake_
    im = blank()
    d = ImageDraw.Draw(im)
    for size, colour in ((WIDE, 255), (-WIDE, 0)):
        d.ellipse((CX - PATH[0] - size, CY - PATH[1] - size, CX + PATH[0] + size, CY + PATH[1] + size), fill=colour)
    d.rectangle((CX - 34, CY + PATH[1] - 10, CX + 34, t.h), fill=255)
    d.rectangle((PIER[0] - 20, CY - PATH[1], PIER[0] + 20, PIER[1] + 10), fill=255)
    d.rectangle((CX - PATH[0], JETTY[1] + 6, JETTY[0] + 10, JETTY[3] - 4), fill=255)
    path = np.asarray(im) > 127
    im = blank()
    d = ImageDraw.Draw(im)
    d.polygon(ring(WOODS, 0.012), fill=255)
    d.ellipse((CX - 520, CY + 420, CX + 560, CY + 770), fill=255)
    d.rectangle((CX - 84, CY + 700, CX + 84, t.h), fill=255)
    open_ = rough(im, coarse, 8, 0.3)
    t.where = {"lake": lake_ & ~land, "land": land, "stream": stream, "path": path & ~stream & ~lake_, "open": open_}
    t.busy = np.zeros((t.h, t.w), dtype=bool)


def ground(t):
    w = t.where
    water = w["lake"] | w["stream"]
    t.fill("moss", 0, 0, t.w, t.h)
    px = np.array(t.ground)

    def paint(m, colour):
        px[m] = tuple(colour) + (255,)

    path = w["path"]
    inner = path & shift(path, 2, 0) & shift(path, -2, 0) & shift(path, 0, 2) & shift(path, 0, -2)
    edge = (shift(path, 1, 0) | shift(path, -1, 0) | shift(path, 0, 1) | shift(path, 0, -1)) & ~path
    px[path] = np.array(t.pattern(GRAVEL, t.w, t.h))[path]
    paint(path & ~inner, (172, 170, 172))
    paint(edge, (104, 150, 128))
    # the shore: sand to the sides and below, a bank of earth above
    for body in (w["lake"] | w["land"], w["stream"]):
        beach = np.zeros_like(body)
        for i in range(1, 10):
            beach |= shift(body, 0, i)
        for i in range(1, 7):
            beach |= shift(body, i, i // 2) | shift(body, -i, i // 2)
        rim = beach | shift(beach, 1, 0) | shift(beach, -1, 0) | shift(beach, 0, 1)
        dry = ~water & ~w["land"] & ~path
        paint(rim & dry, (120, 164, 138))
        paint(beach & dry, SAND)
        paint((shift(body, 0, 3) | shift(body, 2, 1) | shift(body, -2, 1)) & dry, WET)
    t.ground = Image.fromarray(px)
    near = np.asarray(picture_of(w["lake"]).filter(ImageFilter.GaussianBlur(20)), dtype=np.float32) / 255
    far = np.asarray(picture_of(w["lake"]).filter(ImageFilter.GaussianBlur(52)), dtype=np.float32) / 255
    grain = noise(t, 26, 11)
    t.fill("tarn_light", 0, 0, t.w, t.h, picture_of(water))
    t.fill("tarn_mid", 0, 0, t.w, t.h, picture_of(w["lake"] & (near + grain * 0.05 > 0.84)))
    t.fill("tarn", 0, 0, t.w, t.h, picture_of(w["lake"] & (far + grain * 0.06 > 0.9)))
    px = np.array(t.ground)
    paint(water & ~(shift(water, 1, 0) & shift(water, -1, 0) & shift(water, 0, -1) & shift(water, 0, 1)), FOAM)
    grain = noise(t, 6, 12)
    for top in (~water & ~w["land"], w["land"]):
        for k, colour in enumerate([LIP, (62, 104, 96), (138, 120, 102), (128, 110, 94), (120, 102, 88), (112, 94, 84), (102, 86, 80), (92, 78, 76), (74, 72, 84), FOAM], 1):
            row = shift(top, 0, k) & water & ~(shift(top, 0, k - 1) if k > 1 else np.zeros_like(top))
            paint(row & (grain > -0.5) if k == 10 else row, colour)
    t.ground = Image.fromarray(px)


def taken(t, x0, y0, x1, y1):
    t.busy[max(0, round(y0)):round(y1), max(0, round(x0)):round(x1)] = True


def free(t, x0, y0, x1, y1):
    return not t.busy[max(0, round(y0)):round(y1), max(0, round(x0)):round(x1)].any()


def span(n, wide, long, top=26, foot=24):
    """A drawn bridge or pier that runs away from you, as long as it needs to be."""
    im = drawn("37_bridges", n, wide)
    if long <= im.height:
        out = Image.new("RGBA", (im.width, long))
        out.paste(im.crop((0, 0, im.width, long - foot)), (0, 0))
        out.paste(im.crop((0, im.height - foot, im.width, im.height)), (0, long - foot))
        return out
    out = Image.new("RGBA", (im.width, long))
    y = 0
    out.paste(im.crop((0, 0, im.width, top)), (0, 0))
    y = top
    step = im.height - top - foot
    while y < long - foot:
        h = min(step, long - foot - y)
        out.paste(im.crop((0, top, im.width, top + h)), (0, y))
        y += h
    out.paste(im.crop((0, im.height - foot, im.width, im.height)), (0, long - foot))
    return out


def wood(t):
    """The fishing pier, the bridge the path crosses the stream by, and the boathouse with its jetty."""
    cx, y0, y1 = PIER
    im = span(6, 52, y1 - y0)
    t.ground.alpha_composite(Image.new("RGBA", (im.width - 8, im.height - 34), (20, 40, 70, 70)), (cx - im.width // 2 + 10, y0 + 40))
    t.ground.alpha_composite(im, (cx - im.width // 2, y0))
    t.pier = (cx - im.width // 2 + 11, y0 - 4, cx + im.width // 2 - 11, y1 - 26)
    taken(t, cx - 34, y0 - 10, cx + 34, y1 + 40)
    # the bridge lies square across the stream, as wide as the path
    x = CX + PATH[0]
    ys = np.nonzero(t.where["stream"][:, x - 30:x + 30].any(axis=1))[0]
    top, bottom = int(ys.min()) - 16, int(ys.max()) + 26
    im = span(5, WIDE * 2 + 20, bottom - top, 20, 20)
    t.ground.alpha_composite(im, (x - im.width // 2, top))
    t.bridge = (x - WIDE + 2, top - 6, x + WIDE - 2, bottom + 4)
    for side in (x - im.width // 2, x + WIDE - 1):
        t.solid(side, top + 4, 11, bottom - top - 8)
    taken(t, x - 50, top - 10, x + 50, bottom + 10)
    # the boathouse stands in the water on its stilts, its door on the jetty
    x0, jy0, x1, jy1 = JETTY
    planks = span(6, 46, x1 - x0 + 10).rotate(90, expand=True)
    t.ground.alpha_composite(planks, (x0 - 10, jy0 - 2))
    house = drawn("36_lake_things", 1, 112)
    t.build(house, x1 + 40, jy1 + 6, depth=70, inset=3)
    taken(t, x0 - 30, jy0 - 120, x1 + 110, jy1 + 40)
    t.read("Sign_Boats", "Boats for Hire\nShut. The man who minds them has gone for a row.", x1 - 6, jy1 - 34, 60)
    for n, x, base, wide in ((5, 806, 830, 58), (6, 812, 882, 54)):
        t.boat(drawn("36_lake_things", n, wide), x, base)
        taken(t, x - 40, base - 50, x + 40, base + 10)


def fountain(t):
    """Big, and standing in the lake: its foot is dark and wet and the water it drops makes rings."""
    cx, cy = FOUNTAIN
    d = ImageDraw.Draw(t.ground)
    for r, colour in ((150, (126, 186, 206)), (149, None), (136, (144, 200, 216)), (135, None)):
        if colour:
            for a in range(0, 360, 30):
                d.arc((cx - r, cy - r * 0.62 + 14, cx + r, cy + r * 0.62 + 14), a, a + 17, fill=colour + (255,), width=2)
    im = drawn("11_fountains", 1, 216)
    foot = Image.new("RGBA", im.size)
    foot.paste((36, 78, 116, 150), (0, 0), im.getchannel("A"))
    t.ground.alpha_composite(foot, (cx - im.width // 2, cy - im.height // 2 + 9))
    t.ground.alpha_composite(im, (cx - im.width // 2, cy - im.height // 2))
    taken(t, cx - 160, cy - 130, cx + 160, cy + 130)


def furniture(t):
    """The arch, the lamps, somewhere to sit and the picnic."""
    arch = drawn("36_lake_things", 9, 104)
    t.build(arch, CX, 1520, depth=14, solid=False)
    for side in (-1, 1):
        t.solid(CX + side * 44 - 8, 1504, 16, 14)
    taken(t, CX - 60, 1420, CX + 60, 1526)
    t.post("Sign_Lake", "Silver Lake\nOnce round takes ten minutes. Twenty if you've brought somebody who likes birds.", CX - 78, 1500)
    taken(t, CX - 100, 1470, CX - 56, 1510)
    from city_kit import City
    for x, y in ((CX - 52, 1640), (CX + 52, 1640), (CX - 52, 1400), (CX + 52, 1400)):
        City.street_lamp(t, x, y)
    for a in (18, 45, 66, 114, 135, 162, 198, 225, 248, 292, 315, 342):
        x, y = on(PATH, a, 40)
        City.street_lamp(t, x, y + 8)
    for a in (32, 148, 212, 328, 258, 282):
        x, y = on(PATH, a, 50)
        t.build(drawn("31_city_street", 3, 36), x, y + 4, depth=10)
        taken(t, x - 26, y - 24, x + 26, y + 10)
    x, y = on(PATH, 328, 50)
    t.build(drawn("31_city_street", 4, 15), x + 32, y + 2, depth=8)
    taken(t, x + 22, y - 28, x + 42, y + 6)
    t.post("Sign_Deck", "Fishing Pier\nPlease throw back anything bigger than you.", PIER[0] + 44, 312)
    t.post("Sign_Fountain", "The Silver Fountain\nOn from breakfast until bedtime. Stand downwind for a free wash.", *(v + 0 for v in on(SHORE, 82, 42)))
    t.post("Sign_Swim", "No Swimming\nThe water's freezing and the Magikarp stare.", *on(SHORE, 128, 42))
    x0, y0, x1, y1 = t.bridge
    t.post("Sign_Bridge", "Weak Bridge\nIt's doing its best.", x1 + 28, y1 + 24)
    x, y = PICNIC
    cloth = drawn("36_lake_things", 8, 66)
    t.ground.alpha_composite(cloth, (x - 33, y - cloth.height // 2))
    taken(t, x - 40, y - 34, x + 74, y + 34)
    t.person("Picnic Planner", x + 52, y + 4)
    for u, v in ((x + 150, y - 48), (x - 120, y + 10)):
        t.build(drawn("36_lake_things", 7, 46), u, v, depth=30, inset=2)
        taken(t, u - 30, v - 50, u + 30, v + 8)
    t.post("Sign_Picnic", "Picnic Area\nPlease take your crumbs home. The Psyduck don't share.", x - 58, y - 30)
    for name, x, y, w, h in t.signs and [(s[0], s[2], s[3], s[4], s[5]) for s in t.signs]:
        taken(t, x - 20, y - 44, x + 20, y + 14)


def people(t):
    x, y = on(SHORE, 112, 26)
    t.person("Lake Fisherman", x, y)
    taken(t, x - 20, y - 30, x + 20, y + 20)
    x, y = on(SHORE, 58, 28)
    t.person("Duck Counter", x, y)
    taken(t, x - 20, y - 30, x + 20, y + 20)
    for i, (x, y) in enumerate(((1120, 1376), (1200, 1400), (1370, 1384), (1450, 1410)), 1):
        t.marker("Gang_%d" % i, x, y)
        taken(t, x - 20, y - 34, x + 20, y + 20)
    t.person("Lake Jogger", *on(PATH, 180))


def soft(im):
    """The bright green and the black edges of the drawn plants, brought down to the colours of these lawns."""
    return recolour(im, lambda c: (38, 66, 64) if sum(c) < 130 else (c[0] * 0.72, c[1] * 0.9, c[2] * 0.95 + 26) if c[1] > c[2] * 1.3 and c[1] >= c[0] * 0.95 else c)


def bed(t, cx, cy, w, h, *kinds):
    """A raised flower bed: a low stone edge, dark earth and the flowers in rows, a colour to a row."""
    x0, y0 = cx - w // 2, cy - h // 2
    t.ground.alpha_composite(Image.new("RGBA", (w - 6, 4), (30, 50, 60, 90)), (x0 + 5, y0 + h - 1))
    for inset, colour in enumerate(((92, 104, 112), (206, 210, 208), (160, 166, 168), (84, 72, 70), (112, 92, 82))):
        t.ground.paste(colour + (255,), (x0 + inset, y0 + inset), t.rounded(w - inset * 2, h - inset * 2, 9 - inset))
    rows = max(1, (h - 10) // 13)
    for row in range(rows):
        im = flower(kinds[row % len(kinds)])
        many = (w - 16) // 15 - row % 2
        for i in range(many):
            t.ground.alpha_composite(im, (cx - (many * 15 - 15) // 2 + i * 15 - im.width // 2, y0 + 6 + row * 13))
    t.solid(x0 + 2, y0 + 2, w - 4, h - 8)
    taken(t, x0 - 8, y0 - 8, x0 + w + 8, y0 + h + 8)


def gardens(t):
    """Four beds by the path, and a hedge with a bed in front of it on either side of the arch."""
    for a, kinds in zip(BEDS, ((3, 9, 3), (1, 9, 1), (6, 9, 6), (4, 9, 4))):
        x, y = on(PATH, a, 74)
        bed(t, x, y, 92, 50, *kinds)
        for side in (-1, 1):
            t.set("topiary_tall", x + side * 60, y + 24, depth=8, inset=3)
            taken(t, x + side * 60 - 10, y - 12, x + side * 60 + 10, y + 28)
    for side, kinds in ((-1, (6, 9)), (1, (3, 9))):
        middle = CX + side * 176
        t.hedge(middle - 56, 1506, middle + 56, 1530)
        t.solid(middle - 56, 1506, 112, 18)
        bed(t, middle, 1484, 104, 38, *kinds)
        taken(t, middle - 62, 1500, middle + 62, 1536)


def growing(t):
    """What grows by itself: lily pads, reeds and irises along the banks and round the islands, a few drifts of flowers."""
    w = t.where
    taken(t, *FISHING)
    pads = [soft(drawn("218_swamp", n, wide)) for n, wide in ((6, 38), (7, 28), (8, 22), (9, 28), (10, 15))]
    spots = [(on(SHORE, a, out), 7) for a, out in ((24, -54), (100, -46), (150, -58), (206, -54), (301, -46), (72, -48), (252, -48))]
    spots += [((ISLANDS[0][0] - 60, ISLANDS[0][1] + 84), 4), ((ISLANDS[0][0] + 128, ISLANDS[0][1] - 30), 3), ((ISLANDS[1][0] + 40, ISLANDS[1][1] + 72), 4)]
    for (cx, cy), count in spots:
        for _ in range(count):
            x, y = cx + round(t.rng.gauss(0, 34)), cy + round(t.rng.gauss(0, 13))
            im = t.rng.choice(pads)
            r, d = im.width // 2 + 3, im.height // 2 + 2
            if w["lake"][y - d - 6:y + d + 6, x - r - 6:x + r + 6].all() and free(t, x - r, y - d, x + r, y + d):
                t.flat(im, x, y)
                taken(t, x - r, y - d, x + r, y + d)
    reeds = [soft(drawn("218_swamp", n, wide)) for n, wide in ((3, 24), (4, 17), (5, 18))]
    for a in (12, 30, 80, 92, 102, 140, 156, 200, 214, 244, 290, 300, 322, 350):
        cx, cy = on(SHORE, a, -10)
        for k in range(-2, 3):
            x, y = cx + k * 15 + t.rng.randrange(-3, 4), cy + abs(k) * 2 + t.rng.randrange(-4, 9)
            im = reeds[0] if k == 0 else t.rng.choice(reeds[1:])
            if w["lake"][y - 5:y + 1, x - 5:x + 5].all() and free(t, x - 8, y - 22, x + 8, y + 2):
                t.ground.alpha_composite(im, (x - im.width // 2, y - im.height))
                if k in (-1, 2):      # an iris among them
                    t.ground.alpha_composite(flower(2), (x - 6, y - 17))
                taken(t, x - 6, y - 10, x + 6, y + 2)
    for a, out, n, wide in ((36, -42, 5, 40), (40, -60, 7, 20), (160, -40, 4, 48), (230, -40, 5, 38), (234, -58, 7, 20), (336, -44, 4, 46), (330, -62, 6, 26)):
        x, y = on(SHORE, a, out)
        im = drawn("10_rock_pools", n, wide)
        t.ground.alpha_composite(Image.new("RGBA", (wide - 6, 5), (30, 70, 106, 120)), (x - wide // 2 + 3, y - 2))
        t.ground.alpha_composite(im, (x - wide // 2, y - im.height))
    for i, (x, y, a, b) in enumerate(ISLANDS):
        t.tree(("silver_fir_dark", "teal_fir")[i], x - 8, y + 14, solid=False)
        taken(t, x - 40, y - 50, x + 30, y + 22)
        for _ in range(26):
            u, v = x + round(t.rng.uniform(-a, a) * 0.8), y + round(t.rng.uniform(-b, b) * 0.7)
            if w["land"][v - 4:v + 18, u - 4:u + 20].all() and free(t, u, v, u + 13, v + 13):
                t.ground.alpha_composite(flower((3, 5)[i]), (u, v))
                taken(t, u, v, u + 13, v + 13)
    grass = w["open"] & ~w["path"] & ~w["lake"] & ~w["stream"] & ~w["land"]
    for _ in range(3):
        grass = grass & shift(grass, 3, 0) & shift(grass, -3, 0) & shift(grass, 0, 3) & shift(grass, 0, -3)
    for x, y, kind in ((1010, 1420, 1), (1560, 1510, 5), (1830, 1300, 3), (2010, 1100, 1), (2060, 560, 5), (1640, 262, 3), (900, 262, 1), (470, 520, 5), (390, 990, 3), (640, 1270, 5), (880, 1500, 3),
                       (1930, 1010, 3), (640, 1040, 5), (690, 540, 3), (1880, 540, 1)):
        for _ in range(9):
            u, v = x + round(t.rng.gauss(0, 30)), y + round(t.rng.gauss(0, 17))
            if 0 < v < t.h - 18 and grass[v:v + 16, u:u + 16].all() and free(t, u, v, u + 14, v + 14):
                t.ground.alpha_composite(flower(kind), (u, v))
                taken(t, u, v, u + 14, v + 14)


def woods(t):
    """Firs shoulder to shoulder in staggered rows, the lower row always in front, blue ones and green ones in drifts."""
    shut = ~t.where["open"] & ~t.busy
    wet, drift = t.where["stream"], noise(t, 150, 21)
    feet, dim = np.zeros((t.h, t.w), dtype=bool), Image.new("L", (t.w, t.h), 0)
    d = ImageDraw.Draw(dim)
    for i, row in enumerate(range(-3, t.h // T, 2)):
        for col in range(-4 + i % 2 * 2, t.w // T, 4):
            x, y = col * T, row * T
            x0, x1, y1 = max(0, x + 6), min(t.w, x + 54), min(t.h, y + 62)
            if x1 <= x0 or not shut[max(0, y + 12):y1, x0:x1].all() or wet[max(0, y + 30):y1, x0:x1].any():
                continue
            v = drift[min(max(0, y + 40), t.h - 1), min(max(0, x + 30), t.w - 1)]
            t.trees.append(("silver_fir_dark" if v > 0.22 else "teal_fir", col, row, False))
            d.polygon(((x + 30, y), (x + 60, y + 58), (x, y + 58)), fill=255)
            d.ellipse((x - 4, y + 34, x + 64, y + 72), fill=255)
            feet[max(0, y + 26):min(t.h, y + 64), max(0, x):min(t.w, x + 60)] = True
    # the gaps between them are shut as well, and dark
    im = picture_of(feet).resize((t.w // 4, t.h // 4), Image.NEAREST).filter(ImageFilter.MaxFilter(11)).filter(ImageFilter.MinFilter(11))
    t.wood = np.asarray(im.resize((t.w, t.h), Image.NEAREST)) > 127
    dim = dim.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(5)).point(lambda v: 255 if v > 150 else 0)
    shade = ImageChops.darker(dim, picture_of(~wet & ~t.busy))
    t.fill("moss_dark", 0, 0, t.w, t.h, shade)


def hedge_ends(t):
    """Clipped bushes where the lawn runs out between the wood and the stream."""
    for x, base in ((2268, 778), (2296, 774)):
        im = soft(drawn("92_trees", 10, 30))
        t.build(im, x, base, depth=14)


def walls(t):
    """Where nobody can walk: the woods and the water, but not the wood laid over it."""
    w = t.where
    near = np.asarray(picture_of(w["open"]).resize((t.w // 4, t.h // 4), Image.NEAREST).filter(ImageFilter.MaxFilter(17)).resize((t.w, t.h), Image.NEAREST)) > 127
    shut = t.wood | ~near | w["lake"] | w["stream"] | w["land"]
    for x0, y0, x1, y1 in (t.pier, (JETTY[0] - 20, JETTY[1] + 8, JETTY[2] + 16, JETTY[3] - 6), t.bridge):
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    t.fishing.append(("Fish_Down", PIER[0], PIER[2] - 32, 44, 28))
    for side in (-1, 1):
        t.solid(CX + side * 70 - 32, H - 40, 64, 40)
    t.door("Port_Silver", CX, H - 24, "above", (76, 16))


def lap():
    """The jogger's way round, from where they start."""
    x0, y0 = on(PATH, 180)
    return [[on(PATH, 180 + a)[0] - x0, on(PATH, 180 + a)[1] - y0] for a in range(12, 360, 12)]


def lake():
    t = Town("Port_Silver_Lake", W // 16, H // 16, seed=5)
    shapes(t)
    ground(t)
    wood(t)
    fountain(t)
    t.take = lambda *box: taken(t, *box)
    furniture(t)
    people(t)
    gardens(t)
    growing(t)
    woods(t)
    hedge_ends(t)
    walls(t)
    t.spawn = (CX, 1700)
    return t


MAPS = {"Port_Silver_Lake": lake}
