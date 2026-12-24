"""Port Silver Lake: a wide, cold lake in a forest of silver firs, with a path all the way round."""
import math
import lakeside

import numpy as np
from PIL import ImageDraw, ImageFilter

from room_kit import Image
from town_kit import T, Town, building, ch, flower, piece, prop, ramp, recolour, sheet, whole_thing

CX, CY = 1600, 1090
SHORE, PATH, WOODS = (905, 575), (1035, 660), (1150, 775)      # half the width and height of each ring
DECK = (1260, 464, 1908, 530)
JETTY = (676, 1076, 868, 1124)
STREAM = [(3260, 950), (3060, 985), (2900, 955), (2770, 990), (2640, 1000), (2440, 1010)]
FOUNTAIN = (1600, 1100)
ISLANDS = [(1090, 1000, 150, 74), (2130, 860, 104, 54), (1880, 1330, 66, 36)]

GRAVEL = recolour(ch(24, 26, 26, 28, False), ramp((0, (150, 148, 152)), (105, (166, 164, 168)), (124, (186, 184, 186)), (135, (200, 198, 198)), (150, (216, 215, 214))))
FOAM, SAND, WET, LIP = (208, 236, 238), (206, 200, 180), (170, 170, 158), (78, 130, 110)


def ring(size, waves=((3, 0.018, 1.1), (5, 0.014, 2.0), (8, 0.008, 0.4)), grow=0):
    """Points round the lake: an ellipse that wanders a little."""
    out = []
    for i in range(720):
        a = i * math.pi / 360
        k = 1 + sum(by * math.sin(n * a + at) for n, by, at in waves)
        out.append((CX + (size[0] * k + grow) * math.cos(a), CY + (size[1] * k + grow) * math.sin(a)))
    return out


def on(size, degrees, out=0):
    """A spot on one of the rings, `out` pixels further from the lake. 0 is east, 90 south."""
    return ring(size, grow=out)[round(degrees * 2) % 720]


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
    """Where the water, the paths and the clearing are, as arrays of yes and no."""
    blank = lambda: Image.new("L", (t.w, t.h), 0)
    fine, coarse = noise(t, 14, 3), noise(t, 44, 5)
    im = blank()
    ImageDraw.Draw(im).polygon(ring(SHORE), fill=255)
    lake = rough(im, coarse, 9, 0.3)
    im = blank()
    d = ImageDraw.Draw(im)
    for x, y, a, b in ISLANDS:
        d.ellipse((x - a, y - b, x + a, y + b), fill=255)
    land = rough(im, coarse, 7, 0.3)
    im = blank()
    ImageDraw.Draw(im).line(STREAM, fill=255, width=42, joint="curve")
    stream = rough(im, fine, 5, 0.22) & ~lake
    im = blank()
    d = ImageDraw.Draw(im)
    line = ring(PATH)
    d.line(line + line[:3], fill=255, width=60, joint="curve")
    d.rectangle((1562, 1700, 1638, t.h), fill=255)
    d.ellipse((1490, 1710, 1710, 1850), fill=255)
    path = rough(im, fine, 5, 0.2)
    im = blank()
    d = ImageDraw.Draw(im)
    d.polygon(ring(WOODS), fill=255)
    d.ellipse((1260, 1720, 1940, 1950), fill=255)
    d.rectangle((1530, 1800, 1670, t.h), fill=255)
    open_ = rough(im, coarse, 8, 0.3)
    t.where = {"lake": lake & ~land, "land": land, "stream": stream, "path": path & ~stream & ~lake, "open": open_}
    t.busy = np.zeros((t.h, t.w), dtype=bool)


def ground(t):
    w = t.where
    water = w["lake"] | w["stream"]
    t.fill("moss", 0, 0, t.w, t.h)
    deep_woods = np.asarray(picture_of(~w["open"]).filter(ImageFilter.GaussianBlur(9)), dtype=np.float32) / 255 + noise(t, 10, 8) * 0.2 > 0.78
    t.fill("moss_dark", 0, 0, t.w, t.h, picture_of(deep_woods & ~water))
    px = np.array(t.ground)

    def paint(m, colour):
        px[m] = tuple(colour) + (255,)

    # the path: gravel with a darker rim and the grass's edge round it
    path = w["path"]
    inner = path & shift(path, 2, 0) & shift(path, -2, 0) & shift(path, 0, 2) & shift(path, 0, -2)
    edge = (shift(path, 1, 0) | shift(path, -1, 0) | shift(path, 0, 1) | shift(path, 0, -1)) & ~path
    gravel = np.array(t.pattern(GRAVEL, t.w, t.h))
    px[path] = gravel[path]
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
        dry = ~water & ~w["land"]
        paint(rim & dry, (120, 164, 138))
        paint(beach & dry, SAND)
        wet = shift(body, 0, 3) | shift(body, 2, 1) | shift(body, -2, 1)
        paint(wet & dry, WET)
    t.ground = Image.fromarray(px)
    # the water, deeper towards the middle
    near = np.asarray(picture_of(w["lake"]).filter(ImageFilter.GaussianBlur(20)), dtype=np.float32) / 255
    far = np.asarray(picture_of(w["lake"]).filter(ImageFilter.GaussianBlur(56)), dtype=np.float32) / 255
    grain = noise(t, 26, 11)
    t.fill("tarn_light", 0, 0, t.w, t.h, picture_of(water))
    t.fill("tarn_mid", 0, 0, t.w, t.h, picture_of(w["lake"] & (near + grain * 0.05 > 0.84)))
    t.fill("tarn", 0, 0, t.w, t.h, picture_of(w["lake"] & (far + grain * 0.06 > 0.9)))
    px = np.array(t.ground)
    foam = water & ~(shift(water, 1, 0) & shift(water, -1, 0) & shift(water, 0, -1) & shift(water, 0, 1))
    paint(foam, FOAM)
    # the bank above the water, and the islands' own banks
    grain = noise(t, 6, 12)
    for top in (~water & ~w["land"], w["land"]):
        for k, colour in enumerate([LIP, (62, 104, 96), (138, 120, 102), (128, 110, 94), (120, 102, 88), (112, 94, 84), (102, 86, 80), (92, 78, 76), (74, 72, 84), FOAM], 1):
            row = shift(top, 0, k) & water & ~(shift(top, 0, k - 1) if k > 1 else np.zeros_like(top))
            paint(row & (grain > -0.5) if k == 10 else row, colour)
    t.ground = Image.fromarray(px)


def planks(im, w, h, left=16, right=16, foot=0):
    """A wooden floor of any size out of a small one."""
    mid = im.width - left - right
    row = Image.new("RGBA", (w, im.height))
    row.paste(im.crop((0, 0, left, im.height)), (0, 0))
    for x in range(left, w - right, mid):
        row.paste(im.crop((left, 0, left + min(mid, w - right - x), im.height)), (x, 0))
    row.paste(im.crop((im.width - right, 0, im.width, im.height)), (w - right, 0))
    if not foot:
        return row.crop((0, 0, w, h))
    out = Image.new("RGBA", (w, h))
    out.paste(row.crop((0, 0, w, h - foot)), (0, 0))
    out.paste(row.crop((0, im.height - foot, w, im.height)), (0, h - foot))
    return out


def wood(t):
    """The fishing deck, the jetty and the bridge over the stream."""
    x0, y0, x1, y1 = DECK
    floor = planks(ch(32, 4.6, 38, 9, False).crop((0, 1, 96, 70)), x1 - x0, y1 - y0, foot=8)
    t.ground.alpha_composite(Image.new("RGBA", (x1 - x0 - 8, 9), (20, 40, 70, 90)), (x0 + 4, y1))
    for x in range(x0 + 14, x1 - 8, 124):
        t.ground.paste((92, 62, 46, 255), (x, y1, x + 7, y1 + 14))
        t.ground.paste((124, 86, 62, 255), (x + 1, y1, x + 4, y1 + 13))
        t.ground.paste(FOAM + (255,), (x - 3, y1 + 13, x + 10, y1 + 15))
    t.ground.alpha_composite(floor, (x0, y0))
    for x in range(x0 + 14, x1 - 8, 124):          # nails
        for y in range(y0 + 4, y1 - 4, 8):
            t.ground.paste((92, 62, 46, 255), (x + 3, y, x + 4, y + 1))
    x0, y0, x1, y1 = JETTY
    t.ground.alpha_composite(Image.new("RGBA", (x1 - x0 - 6, 6), (20, 40, 70, 90)), (x0 + 6, y1))
    boards = ch(44, 10, 48, 13, False)
    for x in range(x0, x1, 64):
        t.ground.alpha_composite(boards, (x, y0))
    # the bridge lies where the path meets the stream
    ys, xs = np.nonzero(t.where["stream"][:, 2560:2720])
    top, bottom = ys.min(), ys.max()
    x = round(on(PATH, 360 - 8)[0])
    t.bridge = (x - 34, top - 6, x + 34, bottom + 8)
    boards = planks(ch(41, 10, 44, 13, False), 68, 48, 20, 20)
    for y in range(top - 6, bottom + 8, 48):
        t.ground.alpha_composite(boards.crop((0, 0, 68, min(48, bottom + 8 - y))), (x - 34, y))
    for box in (DECK, JETTY, t.bridge):
        t.busy[box[1]:box[3], box[0]:box[2]] = True


def woods(t):
    """Silver firs in stands, with birches and white blossom where the light gets in."""
    stands, spots = noise(t, 210, 21), noise(t, 60, 22)
    open_, wet = t.where["open"], t.where["stream"]
    for row, base in enumerate(range(30, t.h + 60, 34)):
        x = 6 + (row % 2) * 21
        while x < t.w:
            bx, by = x + t.rng.randrange(-6, 7), base + t.rng.randrange(-6, 7)
            x += t.rng.choice((40, 42, 46))
            sx, sy = min(max(bx, 0), t.w - 1), min(max(by, 0), t.h - 1)
            left, right = max(0, sx - 20), min(t.w, sx + 20)
            if open_[max(0, sy - 46):sy + 4, left:right].any() or wet[max(0, sy - 8):sy + 22, left:right].any():
                continue
            a, b = stands[sy, sx], spots[sy, sx]
            if a > 0.3:
                kinds = ("silver_fir", "silver_fir", "silver_fir_dark", "silver_round", "teal_fir")
            elif a < -0.42:
                kinds = ("birch", "teal_round", "teal_round", "silver_round", "snowy_small" if b > 0.3 else "birch")
            else:
                kinds = ("teal_fir", "teal_shag", "teal_round", "teal_fir", "silver_fir_dark", "silver_fir" if b > 0 else "teal_shag")
            t.tree(t.rng.choice(kinds), bx, by, solid=False)


def taken(t, cx, cy, w, h):
    t.busy[max(0, round(cy - h / 2)):round(cy + h / 2), max(0, round(cx - w / 2)):round(cx + w / 2)] = True


def island(t):
    """The islands, with the big old tree, and the fountain that Ellie asks about."""
    for name, dx, dy in (("plaza", -30, 22), ("silver_round", 62, 18), ("snowy_small", 26, 44), ("silver_round", -96, 24), ("teal_round", 100, 38)):
        t.tree(name, ISLANDS[0][0] + dx, ISLANDS[0][1] + dy, solid=False)
    for name, dx, dy in (("silver_fir", -52, 8), ("teal_fir", -10, 20), ("silver_fir", 36, 4), ("silver_fir_dark", 64, 24)):
        t.tree(name, ISLANDS[1][0] + dx, ISLANDS[1][1] + dy, solid=False)
    t.tree("birch", ISLANDS[2][0] + 6, ISLANDS[2][1] + 12, solid=False)
    x, y = ISLANDS[0][:2]
    t.build(prop("bird_statue"), x + 58, y - 10, depth=10, solid=False)
    cx, cy = FOUNTAIN
    d = ImageDraw.Draw(t.ground)
    for r, dy, colour in ((44, 9, (44, 92, 128)), (42, 7, FOAM), (40, 5, (96, 102, 118)), (40, 1, (132, 140, 154)), (40, -3, (74, 82, 96)), (39, -4, (206, 212, 220)), (33, -4, (120, 130, 146)),
                          (32, -3, (112, 176, 196)), (24, -3, (150, 206, 220))):
        d.ellipse((cx - r, cy + dy - r // 2, cx + r, cy + dy + r // 2), fill=colour + (255,))
    for x, y, name in ((760, 930, "rock_dark"), (1420, 1500, "rock_grey"), (2350, 1130, "rock_dark"), (1010, 1480, "rock_dark"), (1480, 760, "rock_grey"), (2010, 660, "rock_dark"), (1720, 1560, "rock_dark")):
        t.build(prop(name), x, y, depth=10, solid=False)


def shoreline(t):
    """Reeds, lily pads and stones along the edge."""
    reeds = [ch(25, 32, 26, 34), ch(26, 32, 27, 34), ch(24, 33, 25, 34)]
    pads = [ch(24, 42, 25, 43), ch(25, 42, 26, 43), ch(24, 43, 25, 44), ch(25, 43, 26, 44)]
    lake_, busy = t.where["lake"], t.busy
    for a in (18, 31, 52, 74, 97, 108, 128, 141, 156, 171, 196, 209, 224, 303, 316, 331, 343):
        for _ in range(t.rng.choice((4, 6, 8))):
            x, y = on(SHORE, a + t.rng.random() * 5, t.rng.choice((-14, -10, -6)))
            x, y = round(x), round(y)
            if not busy[y - 16:y + 4, x - 10:x + 10].any():
                t.build(t.rng.choice(reeds), x, y + 6, depth=10, solid=False, over=False)
    for a, out in ((24, -60), (47, -48), (83, -44), (104, -56), (133, -50), (150, -70), (187, -52), (214, -56), (236, -40), (300, -44), (322, -58), (349, -50)):
        for _ in range(t.rng.choice((5, 7, 9))):
            x, y = on(SHORE, a + t.rng.random() * 6, out + t.rng.randrange(-24, 25))
            x, y = round(x), round(y)
            if lake_[y - 12:y + 12, x - 12:x + 12].all() and not busy[y - 10:y + 10, x - 10:x + 10].any():
                t.flat(t.rng.choice(pads), x, y)
                taken(t, x, y, 18, 18)


def furniture(t):
    """What people put there: lamps, benches, boats, signs and a picnic."""
    # the way in
    gate = prop("gate")
    t.build(gate, 1600, 1996, depth=18, solid=False)
    for side in (-1, 1):
        t.solid(1600 + side * 48 - 8, 1980, 16, 14)
        t.lamp(1600 + side * 62, 2090, "lamp_small")
    t.set("bench_iron", 1500, 1900, depth=12)
    t.read("Sign_Lake", "Silver Lake\nOnce round takes ten minutes. Twenty if you've brought somebody who likes birds.", 1500, 1900, 50)
    t.set("bin_green", 1700, 1908, depth=8)
    # lamps and benches round the path
    for a in (5, 23, 50, 73, 117, 129, 159, 191, 215, 242, 269, 283, 311, 331, 352):
        if a in (86, 106):
            continue
        x, y = on(PATH, a, 40 if (a // 20) % 2 else -40)
        if not t.busy[round(y) - 20:round(y) + 4, round(x) - 10:round(x) + 10].any():
            t.lamp(round(x), round(y), "lamp_small")
            taken(t, x, y - 8, 20, 34)
    for a in (222, 243, 285, 318):
        x, y = on(PATH, a, 52)
        t.set("bench", round(x), round(y), depth=10)
        taken(t, x, y - 8, 40, 30)
    for a in (46, 63, 113):
        x, y = on(PATH, a, 58)
        t.set("log", round(x), round(y), depth=9)
        taken(t, x, y - 8, 40, 24)
    # the boat hut and its boats
    t.house("hut", 646, 1062, share=1)
    taken(t, 646, 1020, 90, 100)
    t.read("Sign_Boats", "Boats for Hire\nShut. All the boats are out, and so is the man who minds them.", 646, 1062, 60)
    rowing = whole_thing(piece("boats", 0, 1788, 66, 1823), 0.2, fill=False)
    tender = whole_thing(piece("boats", 12, 2356, 80, 2388), 0.2, fill=False)
    t.boat(rowing, 768, 1064)
    t.boat(tender, 800, 1172)
    for x in (742, 838):
        t.ground.paste((74, 56, 46, 255), (x, 1070, x + 5, 1082))
        t.ground.paste((146, 112, 80, 255), (x + 1, 1070, x + 3, 1080))
    t.set("crate_brown", 600, 1064, depth=8)
    # the deck has its own bits and bobs
    x0, y0, x1, y1 = DECK
    for x, name in ((x0 + 12, "crates_brown"), (x0 + 30, "crate_brown"), (x1 - 14, "crate_tall")):
        t.set(name, x, y0 + 24, depth=8, inset=1)
    for x in (x0 + 170, x1 - 170):
        t.set("bench", x, y0 + 20, depth=10)
    for x in (x0 + 90, x0 + 324, x1 - 90):
        t.lamp(x, y0 + 14, "lamp_small")
    d = ImageDraw.Draw(t.ground)
    for x, y in ((x0 + 250, y0 + 22), (x1 - 60, y0 + 24)):      # coils of rope
        for r, colour in ((8, (116, 88, 56)), (7, (206, 176, 124)), (4, (150, 118, 76)), (3, (124, 86, 62))):
            d.ellipse((x - r, y - r // 2 - 1, x + r, y + r // 2 + 1), fill=colour + (255,))
    # somewhere to look from
    x, y = (round(v) for v in on(SHORE, 226, 34))
    t.build(ch(43, 13, 44, 16), x, y, depth=8, inset=2)
    t.read("Sign_Viewer", "It's pointing at the big island. You can see a statue, a tree and a bit of your own eyelash.", x, y - 4, 34, 22)
    taken(t, x, y, 40, 50)
    t.post("Sign_Fountain", "The Silver Fountain\nOn from breakfast until bedtime. Stand downwind for a free wash.", 1226, 520)
    t.post("Sign_Deck", "Fishing Deck\nPlease throw back anything bigger than you.", 1944, 520)
    x0, y0, x1, y1 = t.bridge
    t.post("Sign_Bridge", "Weak Bridge\nIt's doing its best.", x1 + 20, y1 + 26)
    x, y = (round(v) for v in on(SHORE, 74, 44))
    t.post("Sign_Swim", "No Swimming\nThe water's freezing and the Magikarp stare.", x, y)
    # where the flood was
    for i, a in enumerate((121, 124.5, 129, 132, 137, 141)):
        x, y = on(PATH, a, (-12, 10, -4, 14, 2, -10)[i])
        puddle(t, round(x), round(y), (26, 18, 34, 16, 28, 20)[i], (10, 8, 13, 7, 11, 8)[i])
    for a, out in ((118, 34), (126, -34), (135, 36), (144, -34)):
        x, y = on(PATH, a, out)
        t.set("cone", round(x), round(y), depth=8, inset=2)
        taken(t, x, y, 20, 20)
    x, y = (round(v) for v in on(PATH, 130, 52))
    t.post("Sign_Flood", "This path was under water last week.\nIf you find a left welly, it's ours.", x, y)
    for dx, dy in ((-40, 0), (-26, 0), (-33, -6)):
        sandbag(t, x + dx, y + dy + 4)
    taken(t, x - 14, y, 90, 40)
    # the picnic
    x, y = 2030, 1776
    blanket(t, x, y)
    taken(t, x, y, 70, 60)
    t.person("Picnic Planner", x + 52, y - 4)
    t.post("Sign_Picnic", "Picnic Area\nPlease take your crumbs home. The Psyduck don't share.", 1960, 1790)
    for x, y in ((2210, 1700), (2300, 1632)):
        t.set("table_yellow", x, y, depth=12)
        for side in (-1, 1):
            t.set("stump", x + side * 30, y - 2, depth=8)
        taken(t, x, y - 8, 90, 40)


def puddle(t, x, y, a, b):
    """What the flood left behind."""
    d = ImageDraw.Draw(t.ground)
    for grow, colour in ((2, (160, 158, 164)), (1, (118, 128, 142)), (0, (128, 184, 204))):
        d.ellipse((x - a - grow, y - b - grow, x + a + grow, y + b + grow), fill=colour + (255,))
        d.ellipse((x + a // 3 - grow, y - b - 4 - grow, x + a + 8 + grow, y + b - 4 + grow), fill=colour + (255,))
    d.line((x - a // 2, y - b // 2, x - 2, y - b // 2), fill=(196, 226, 236, 255))
    d.line((x + 4, y + b // 3, x + a // 2, y + b // 3), fill=(170, 212, 226, 255))


def sandbag(t, x, y):
    d = ImageDraw.Draw(t.ground)
    d.rounded_rectangle((x, y, x + 13, y + 7), 3, fill=(186, 164, 120, 255), outline=(98, 80, 58, 255))
    d.line((x + 3, y + 2, x + 9, y + 2), fill=(216, 198, 156, 255))


def blanket(t, x, y):
    """The very nice blanket."""
    im = Image.new("RGBA", (62, 44))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 61, 43), fill=(150, 40, 48, 255))
    d.rectangle((2, 2, 59, 41), fill=(206, 66, 66, 255))
    for i in range(6, 60, 12):
        d.rectangle((i, 2, i + 3, 41), fill=(232, 128, 112, 255))
    for i in range(6, 42, 12):
        d.rectangle((2, i, 59, i + 3), fill=(232, 128, 112, 255))
    for i in range(6, 60, 12):
        for j in range(6, 42, 12):
            d.rectangle((i, j, i + 3, j + 3), fill=(252, 226, 204, 255))
    t.ground.alpha_composite(Image.new("RGBA", (62, 3), (30, 50, 60, 90)), (x - 29, y + 22))
    t.flat(im, x, y)
    for px, py in ((x - 12, y - 6), (x + 10, y + 8)):      # empty plates
        d = ImageDraw.Draw(t.ground)
        d.ellipse((px - 6, py - 4, px + 6, py + 4), fill=(236, 240, 244, 255), outline=(150, 156, 170, 255))
        d.ellipse((px - 3, py - 2, px + 3, py + 2), outline=(204, 210, 220, 255))


def people(t):
    """The four who are always here, the biker gang's spots, and the wild Pokemon's."""
    x, y = (round(v) for v in on(SHORE, 117, 24))
    t.person("Lake Fisherman", x, y)
    d = ImageDraw.Draw(t.ground)
    d.line((x + 7, y - 6, x + 17, y - 34), fill=(92, 62, 46, 255), width=1)
    d.line((x + 17, y - 34, x + 21, y - 46), fill=(226, 232, 236, 255), width=1)
    d.ellipse((x + 19, y - 48, x + 23, y - 44), fill=(214, 60, 56, 255), outline=(250, 250, 250, 255))
    d.rectangle((x - 20, y + 2, x - 11, y + 10), fill=(86, 122, 158, 255), outline=(44, 60, 84, 255))
    d.line((x - 19, y + 3, x - 12, y + 3), fill=(150, 196, 222, 255))
    t.person("Duck Counter", *(round(v) for v in on(SHORE, 99, 26)))
    for i, (x, y) in enumerate(((1436, 1806), (1512, 1846), (1690, 1812), (1772, 1850)), 1):
        t.marker("Gang_%d" % i, x, y)


def lone_trees(t):
    """Trees and bushes that wandered out of the woods."""
    shrub = [recolour(prop("bush"), lambda c: (c[0] * 0.62, c[1] * 0.86, c[2] * 1.3)), recolour(prop("bush"), lambda c: (c[0] * 0.74, c[1] * 0.96, c[2] * 1.02))]
    kinds = ("birch", "silver_round", "teal_round", "snowy_small", "silver_fir", "birch", "teal_fir", "snowy")
    for i, a in enumerate(range(0, 360, 9)):
        x, y = (round(v) for v in on(PATH, a + t.rng.random() * 5, t.rng.choice((72, 80, 88))))
        if not t.where["open"][y - 6:y + 8, x - 20:x + 20].all() or t.busy[y - 60:y + 14, x - 30:x + 30].any() or t.where["stream"][y - 30:y + 20, x - 30:x + 30].any():
            continue
        if t.where["path"][y - 20:y + 8, x - 20:x + 20].any() or any(abs(px - x) < 44 and -14 < y - py < 70 for _, px, py, _ in t.people + t.markers):
            continue
        if i % 3 == 2:
            t.build(t.rng.choice(shrub), x, y, depth=12)
            taken(t, x, y - 8, 36, 28)
        else:
            t.tree(t.rng.choice(kinds), x, y)
            taken(t, x, y - 20, 56, 66)
    for a, name in ((34, "rock_big"), (157, "rock_grey"), (203, "rock_big"), (338, "rock_grey"), (277, "rock_grey")):
        x, y = (round(v) for v in on(PATH, a, 62))
        if not t.busy[y - 20:y + 6, x - 18:x + 18].any():
            t.set(name, x, y, depth=12)
            taken(t, x, y - 8, 40, 34)


def growing(t):
    """Flowers, tufts, stones and toadstools wherever there's still room."""
    w = t.where
    verge = w["open"] & ~w["path"] & ~w["lake"] & ~w["stream"] & ~w["land"] & ~t.busy
    for _ in range(9):
        verge = verge & shift(verge, 1, 0) & shift(verge, -1, 0) & shift(verge, 0, 1) & shift(verge, 0, -1)
    for x, y, bw, bh in t.solids:
        verge[max(0, round(y - bh / 2) - 12):round(y + bh / 2) + 12, max(0, round(x - bw / 2) - 12):round(x + bw / 2) + 12] = False
    for _, x, y, _ in t.people + t.markers:
        verge[max(0, y - 26):y + 26, max(0, x - 22):x + 22] = False
    spots = [(x, y) for y in range(0, t.h - 16, 16) for x in range(0, t.w - 16, 16) if verge[y + 2:y + 15, x + 1:x + 15].all()]
    t.rng.shuffle(spots)
    left = set(spots)
    tuft, stones = ch(20, 47, 21, 48, False), [ch(9, 32, 10, 33, False), ch(9, 33, 10, 34, False)]
    for x, y in spots[:57]:
        colours = t.rng.choice(((1, 5, 9), (2, 6, 9), (9, 9, 5), (10, 9, 0), (6, 1, 2)))
        for dx, dy in ((0, 0), (16, 0), (0, 16), (-16, 0), (16, 16), (0, -16)):
            at = (x + dx, y + dy)
            if at in left and t.rng.random() < 0.72:
                left.discard(at)
                t.ground.alpha_composite(flower(t.rng.choice(colours)), at)
    rest = [s for s in spots if s in left]
    for i, at in enumerate(rest):
        if i % 9 == 0:
            t.ground.alpha_composite(tuft, at)
        elif i % 61 == 1:
            t.ground.alpha_composite(t.rng.choice(stones), at)
    # toadstools and mushrooms in the shade
    shade = w["open"] & ~shift(w["open"], 0, 22) | w["open"] & ~shift(w["open"], 24, 0) | w["open"] & ~shift(w["open"], -24, 0)
    caps = [ch(6, 29, 7, 30, False), ch(7, 29, 8, 30, False), ch(8, 29, 9, 30, False), ch(10, 28.4, 11, 30), ch(13, 28, 14, 30)]
    placed = 0
    for x, y in rest:
        if shade[y:y + 16, x:x + 16].all() and placed < 26 and t.rng.random() < 0.3:
            im = t.rng.choice(caps)
            t.ground.alpha_composite(im, (x, y + 16 - im.height))
            placed += 1


def walls(t):
    """Where nobody can walk: the woods and the water, but not the wood laid over it."""
    w = t.where
    shut = ~w["open"] | w["lake"] | w["stream"] | w["land"]
    for x0, y0, x1, y1 in (DECK, (JETTY[0], JETTY[1] + 4, JETTY[2] - 4, JETTY[3] - 2), (t.bridge[0] + 3, t.bridge[1], t.bridge[2] - 3, t.bridge[3])):
        shut[y0:y1, x0:x1] = False
    t.block(picture_of(shut), 8)
    t.fishing.append(("Fish_Down", 1583, 509, 630, 27))
    t.door("Port_Silver", 1600, 2088, "above", (96, 16))


def lake():
    t = Town("Port_Silver_Lake", 200, 140, seed=5)
    shapes(t)
    ground(t)
    wood(t)
    island(t)
    furniture(t)
    people(t)
    shoreline(t)
    lone_trees(t)
    growing(t)
    lakeside.flood_and_picnic(t,on,PATH)
    woods(t)
    walls(t)
    t.spawn = (1600, 2048)
    return t


MAPS = {"Port_Silver_Lake": lake}
