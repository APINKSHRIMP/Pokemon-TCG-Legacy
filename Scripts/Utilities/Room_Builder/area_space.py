"""The EX League's space area: a pale plateau of moon ground under a sky full of stars, with a sea so dark that the stars are in it
on both sides. The rocket, the space centre, the dishes and the observatory stand in one row along the high street; below it are
the domes and the moon garden, and at the bottom the field where things come down. One road runs from the plaza up to the centre.
"""
import math
import os

import numpy as np
from PIL import ImageDraw, ImageFilter

import rocks
import town_kit
from city_kit import drawn, picture_of, shift
from halls import MATS, Hall
from map_southern_island import sea as water
from room_kit import PROJECT, Image, carpet
from rooms_ex import floor_of
from tile_kit import INK, STREET as PAVING, Ground, Kit, marks, piece
from town_kit import ch, ramp, recolour

W, H = 1120, 832
HORIZON = 144
MID = W // 2
STREET, LANE = (408, 472), (600, 648)
ROW, HOMES = 400, 584                 # the feet of everything along the high street, and of the domes
COASTS = ([(0, HORIZON), (240, HORIZON), (240, 192), (160, 192), (160, 208), (104, 208), (104, 240), (76, 240), (76, 420), (60, 420), (60, 640), (72, 640), (72, 780), (60, 780), (60, H), (0, H)],
          [(W, HORIZON), (880, HORIZON), (880, 192), (968, 192), (968, 208), (1024, 208), (1024, 250), (1046, 250), (1046, 440), (1060, 440), (1060, 640), (1048, 640), (1048, 770), (1060, 770), (1060, H), (W, H)])
ROCKET, LIFT, PAD = 158, 254, 392      # the rocket, the tower with the lift in it, and where they stand
OFFICE, CENTRE, OBSERVATORY, PLANETARIUM = 368, MID, 880, 984
DISHES = (692, 748, 804)
DOMES, AIRLOCK = (156, 238, 402, 484), 320
GARDEN_MID = 816
BIG_CRYSTAL = (GARDEN_MID, 582)
STALL = (430, 738)
METEORITE = (250, 740)
PICTURES = "Image_Assets/Map_Objects"
SPACE, BASE, SITE, MOON_THINGS, GLOWING = "21_space", "77_space_base", "79_rocket_site", "76_moon_ground", "258b"
FAR_HILLS, NEAR_HILLS = (92, 88, 128), (134, 130, 160)
MOON = ramp((0, (44, 42, 62)), (60, (74, 72, 98)), (105, (112, 109, 136)), (150, (152, 149, 172)), (195, (192, 190, 208)), (255, (232, 231, 242)))
CLIFF = recolour(ch(15, 21, 19, 26, False), MOON)
NIGHT_SEA = {
    "lagoon": ramp((0, (124, 154, 230)), (163, (124, 154, 230)), (180, (138, 168, 238)), (193, (160, 186, 246)), (206, (200, 218, 253))),
    "shallows": ramp((0, (78, 98, 192)), (163, (78, 98, 192)), (180, (88, 110, 204)), (193, (106, 130, 218)), (206, (140, 164, 236))),
    "reef": ramp((0, (52, 62, 148)), (129, (52, 62, 148)), (163, (68, 82, 172)), (180, (88, 104, 194))),
    "ocean": ramp((0, (36, 40, 112)), (129, (36, 40, 112)), (163, (48, 54, 134)), (180, (64, 72, 156))),
    "moss": ramp((0, (34, 92, 104)), (120, (52, 124, 130)), (150, (72, 150, 148)), (190, (98, 178, 168)), (255, (150, 214, 196))),
    "tarn": ramp((0, (44, 50, 128)), (112, (44, 50, 128)), (128, (70, 82, 168)), (140, (150, 170, 236))),
}
PALE = Ground(recolour(PAVING.pic, ramp((0, (120, 116, 140)), (170, (196, 193, 210)), (220, (226, 224, 234)), (255, (240, 239, 246)))), (112, 108, 136, 255), (246, 245, 251, 255), (212, 209, 224, 255))
MOSS_EDGE = ((74, 72, 104, 255), (232, 230, 240, 255), (62, 104, 116, 255))


class Space(Kit):
    """A town whose sea has the colours of this place. It stays on the fixed tiles, so it still moves."""
    def __init__(self, *args, **more):
        super().__init__(*args, **more)
        _, places = town_kit.first_tiles()
        for name, change in NIGHT_SEA.items():
            x, y, _, _ = (v * 16 for v in places[name])
            self.bank.paste(recolour(ch(*(town_kit.WATERS[name][0] if name in town_kit.WATERS else town_kit.GRASSES[name]), False), change), (x, y))


# -- the ground ------------------------------------------------------------------------------------------
def moon_tile():
    """The quiet grey patch from Celeste's sheet, in the lilac of this place, with its little marks further apart."""
    marked = recolour(ch(9, 51, 11, 53, False), lambda c: (c[0] + 4, c[1] + 1, c[2] + 14))
    out = Image.new("RGBA", (128, 128), marked.getpixel((0, 0)))
    for x, y in ((8, 16), (72, 0), (40, 56), (96, 72), (0, 96), (56, 104)):
        out.paste(marked.crop((0, 0, 16, 16) if (x + y) % 32 else (16, 16, 32, 32)), (x, y))
    return out


def moss(t, mask):
    """The beds of the garden, each with a low kerb."""
    t.fill("moss", 0, 0, t.w, t.h, picture_of(mask))
    px = np.array(t.ground)
    for k in range(len(MOSS_EDGE), 0, -1):
        px[mask & ~t._inside(mask, k)] = MOSS_EDGE[k - 1]
    t.ground = Image.fromarray(px)
    return mask


def moon_ground(t, land):
    """Moon ground with a strip of white dust along the sea, each with a clean edge."""
    px, tile = np.array(t.ground), np.array(t.pattern(moon_tile(), t.w, t.h))
    px[land] = tile[land]
    inner = land.copy()
    for k in range(1, 16):
        inner &= shift(land, k, 0) & shift(land, -k, 0) & shift(land, k // 2, k // 2) & shift(land, -k // 2, k // 2)
    white = land & ~inner
    white[:HORIZON + 40] = False
    px[white] = (222, 221, 234, 255)
    px[white & shift(inner, 1, 0) | white & shift(inner, -1, 0)] = (206, 204, 221, 255)
    px[rocks.edge_of(land, 3)] = (240, 240, 248, 255)
    shore = rocks.edge_of(land) & ~rocks.edge_of(np.ones_like(land))
    px[shore] = (128, 136, 188, 255)
    foam = rocks.edge_of(~land, 2)
    foam[:HORIZON + 2] = foam[-2:] = foam[:, :2] = foam[:, -2:] = False
    px[foam] = (216, 226, 252, 255)
    t.ground = Image.fromarray(px)
    t.where["white"] = white


def block(t, x0, y0, x1, y1):
    """High ground with straight sides, out of the cliff tiles of Celeste Harbour. Gives back all it covers."""
    for y in range(y0, y1, 16):
        row = 0 if y == y0 else 64 if y == y1 - 16 else 48 if y == y1 - 32 else 16 + (y - y0) // 16 % 2 * 16
        for x in range(x0, x1, 16):
            column = 0 if x == x0 else 48 if x == x1 - 16 else 16 + (x - x0) // 16 % 2 * 16
            t.ground.alpha_composite(CLIFF.crop((column, row, column + 16, row + 16)), (x, y))
    return t.drawing(("box", x0, y0, x1 - 1, y1 - 1))


def ridge(x, k):
    if k == 0:
        return 26 + 12 * math.sin(x / 83 + 1) + 7 * math.sin(x / 37) + 3 * math.sin(x / 11)
    return 10 + 9 * math.sin(x / 119 + 2.6) + 5 * math.sin(x / 53 + 1) + 2 * math.sin(x / 15)


def sky(t):
    """Nearly night all day: stars, a ringed planet, a thin moon, and the hills at the back."""
    px = np.array(t.ground)
    stops = ((0, (20, 20, 62)), (56, (34, 32, 92)), (106, (58, 48, 126)), (HORIZON, (128, 92, 174)))
    ys, xs = np.indices((HORIZON, t.w))
    step = np.clip((ys + ((xs + ys) % 2) * 5) // 11 * 11, 0, HORIZON)
    for i in range(3):
        px[:HORIZON, :, i] = np.interp(step, [s[0] for s in stops], [s[1][i] for s in stops])
    px[:HORIZON, :, 3] = 255
    t.ground = Image.fromarray(px)
    moon = Image.new("L", (300, 90), 0)
    ImageDraw.Draw(moon).ellipse((226, 30, 262, 66), fill=255)
    ImageDraw.Draw(moon).ellipse((237, 26, 271, 60), fill=0)
    for im in (t.ground, t.glow_ground):
        d = ImageDraw.Draw(im)
        t.rng.seed(77)
        for _ in range(180):
            x, y = t.rng.randrange(2, t.w - 2), 2 + int(t.rng.random() ** 1.4 * (HORIZON - 20))
            c = t.rng.choice(((255, 255, 255, 255), (206, 214, 255, 255), (255, 236, 200, 255), (170, 170, 226, 255)))
            big = t.rng.random()
            d.point((x, y), fill=c)
            if big > 0.88:
                d.line((x - 1, y, x + 1, y), fill=c)
                d.line((x, y - 1, x, y + 1), fill=c)
        planet(d, 760, 54)
        im.paste((246, 240, 222, 255), (0, 0), moon)
    d = ImageDraw.Draw(t.ground)
    for k, colour, base, start, stop in ((0, FAR_HILLS, HORIZON + 4, 250, 870), (1, NEAR_HILLS, HORIZON + 16, 240, 880)):
        line = [(x, base - ridge(x, k) * min(1.0, (x - start) / 90 + 0.2, (stop - x) / 90 + 0.2)) for x in range(start, stop + 1, 4)]
        d.polygon(line + [(stop, base + 1), (start, base + 1)], fill=colour + (255,))
        d.line(line, fill=tuple(c + 22 for c in colour) + (255,), width=2)
        d.line([(x, y - 2) for x, y in line], fill=(44, 40, 74, 255))


def planet(d, x, y):
    d.ellipse((x - 30, y - 30, x + 30, y + 30), fill=(236, 164, 118, 255), outline=(120, 66, 92, 255))
    d.chord((x - 29, y - 29, x + 29, y + 29), 200, 340, fill=(250, 198, 146, 255))
    d.chord((x - 29, y - 29, x + 29, y + 29), 20, 160, fill=(204, 118, 110, 255))
    d.line((x - 27, y - 2, x + 27, y - 2), fill=(214, 138, 108, 255), width=3)
    d.arc((x - 54, y - 14, x + 54, y + 14), 330, 210, fill=(120, 66, 92, 255), width=6)
    d.arc((x - 52, y - 12, x + 52, y + 12), 332, 208, fill=(250, 224, 178, 255), width=3)


def stars_in_the_sea(t, sea):
    """The sky once more, in the water: they lie still while it moves under them."""
    layer = t.layer("Stars", -2)
    glow = t.extra["Stars"][2]
    for _ in range(300):
        x, y = t.rng.randrange(2, t.w - 4), t.rng.randrange(HORIZON + 8, t.h - 4)
        if not sea[y - 1:y + 2, x - 2:x + 4].all():
            continue
        c = t.rng.choice(((255, 255, 255, 255), (190, 206, 255, 255), (255, 236, 196, 255)))
        size = t.rng.random()
        for im in (layer, glow):
            d = ImageDraw.Draw(im)
            if size > 0.9:
                d.line((x - 2, y, x + 2, y), fill=c)
                d.line((x, y - 1, x, y + 1), fill=c)
            elif size > 0.5:
                d.line((x, y, x + 1, y), fill=c)
            else:
                d.point((x, y), fill=c)


# -- what stands on it -------------------------------------------------------------------------------------
def launch_site(t):
    """The rocket on its round of paving, and the grey tower with the lift."""
    base = PAD
    tower, rocket = piece(SITE, 2), piece(SITE, 1)
    t.shadow(64, LIFT + 26, base)
    t.build(tower, LIFT, base, depth=30, inset=1)
    t.shadow(rocket.width, ROCKET, base)
    t.solid(ROCKET - 40, base - 40, 80, 42)
    t.take(ROCKET - 46, base - rocket.height, LIFT + 62, base + 6)
    rocket.save(os.path.join(PROJECT, PICTURES, "EX_Space_Rocket.png"), optimize=True)
    t.images.append(("Rocket", "res://%s/EX_Space_Rocket.png" % PICTURES, ROCKET, base - rocket.height / 2, 1, 9))
    puff = Image.new("RGBA", (16, 16))
    d = ImageDraw.Draw(puff)
    d.ellipse((0, 0, 15, 15), fill=(214, 212, 226, 255))
    d.ellipse((1, 0, 13, 11), fill=(255, 255, 255, 255))
    puff.save(os.path.join(PROJECT, PICTURES, "EX_Space_Puff.png"), optimize=True)
    t.light(ROCKET, base - 30, 2.8, 0.7)
    t.light(ROCKET, base - 130, 2.4, 0.5)
    t.read("Rocket_Pad", "The launch pad. There are two buttons. One says \"UP\" and one says \"TEA\". The \"TEA\" one's nearly worn away.", (ROCKET + LIFT) // 2, base - 2, 90)


def house(t, sheet, n, x, base, name=None, words="", target=None, reach=1.6):
    t.home(sheet, n, x, base, target)
    t.light(x, base - 16, reach, 0.4)
    if name:
        t.read(name, words, x, base - 4, 44)


def high_street(t):
    launch_site(t)
    house(t, SITE, 5, OFFICE, ROW, "Launch_Office", "A window for launches. It's shut. There's a note. \"BACK IN 10, 9, 8, 7...\"")
    house(t, SPACE, 1, CENTRE, ROW, target="EX_Space_Centre", reach=2.2)
    for side in (-1, 1):
        t.stand(BASE, 11, CENTRE + side * 97, ROW + 2, 8)
    for x in DISHES:
        t.stand(BASE, 10, x, ROW - 4, 14)
    t.read("Dishes", "Three dishes, listening to space. So far they've got the shipping forecast, and somebody called Geoffrey.", DISHES[1], ROW - 6, 160)
    house(t, SPACE, 4, OBSERVATORY, ROW, "Observatory", "The biggest telescope for miles. It's pointed at the hotel. \"They've got toast,\" says a note.", reach=2.0)
    house(t, BASE, 2, PLANETARIUM, ROW, "Planetarium", "A planetarium. You go indoors, in the dark, and look at a picture of outside.")


def homes(t):
    """Where the people who work here live."""
    for x in DOMES:
        house(t, BASE, 3, x, HOMES)
    house(t, BASE, 7, AIRLOCK, HOMES, "Airlock", "An airlock. It's got two doors, so the space can't get in. The cat got in.")


def grow(t, sheet, n, x, base):
    """A plant or a crystal that shines a little in the dark."""
    im = piece(sheet, n)
    t.shadow(im.width * 0.7, x, base)
    glow = np.array(im)
    glow[np.asarray(im)[:, :, :3].max(axis=2) < 150] = 0
    glow[:, :, 3] = glow[:, :, 3] * 0.6
    t.build(im, x, base, depth=6, inset=4, glow=Image.fromarray(glow))
    t.take(x - im.width / 2, base - im.height, x + im.width / 2, base + 2)


def moon_garden(t):
    """Beds in rows, on moss, with the big crystal at the end of the path."""
    x, base = BIG_CRYSTAL
    grow(t, "26_crystal_island", 2, x, base)
    t.light(x, base - 24, 3.0, 0.5)
    for side in (-1, 1):
        for n, far, y in ((7, 40, 582), (8, 62, 588)):
            grow(t, MOON_THINGS, n, x + side * far, y)
        for row, y in enumerate((526, 562, 690, 720)):
            for k in range(3):
                grow(t, GLOWING, 1 + (row * 2 + k + (side > 0)) % 5, x + side * (100 + k * 30 if y < 600 else 56 + k * 32), y)
    t.read("Crystal", "A big blue crystal. It hums, very quietly. It's the theme from a programme about cooking.", *BIG_CRYSTAL, 50)


def landing_field(t):
    """The field where things come down: hollows, and the meteorite in the biggest."""
    x, y = METEORITE
    t.stand(MOON_THINGS, 12, x, y, 30)
    for n, u, v in ((2, 346, 794), (3, 172, 722), (1, 724, 812), (3, 816, 800), (2, 956, 786)):
        t.stand(MOON_THINGS, n, u, v, 14)
    t.read("Meteorite", "A meteorite. It's round, it's grey, and it's got holes in where the raisins were.", *METEORITE, 60)
    for n, x, y in ((4, 100, 800), (5, 128, 806), (5, 290, 812), (4, 1012, 806), (5, 880, 812)):
        t.stand(MOON_THINGS, n, x, y, 10)
    for n, x, y in ((6, 104, 730), (7, 176, 812), (8, 396, 812), (7, 664, 812), (6, 1000, 728), (8, 930, 812)):
        grow(t, MOON_THINGS, n, x, y)


def walls(t, sea):
    ys = np.indices((H, W))[0]
    t.block(picture_of(sea | t.where["cliffs"] | (ys < HORIZON + 48)), 8)
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)


LAMPS = [(x, 488) for x in (116, 280, 442, 640, 1010)] + [(x, 664) for x in (116, 200, 520, 600)] + [(476, 780), (644, 780)]
BENCHES = ((198, 490), (362, 490), (690, 490), (958, 490))
SPOTS = {1: (140, 440), 2: (388, 434), 3: (416, 434), 4: (444, 434), 5: (472, 434), 6: (506, 434), 7: (614, 434), 8: (716, 440), 9: (290, 440), 11: (196, 612), 12: (280, 612), 13: (150, 632), 14: (700, 420), 15: (762, 420),
         16: (508, 704), 17: (612, 704), 18: (508, 756), 19: (612, 756), 21: (850, 438), 22: (814, 420), 23: (1000, 424), 24: (1028, 506), 25: (1026, 620), 26: (1024, 720), 27: (296, 776), 28: (196, 752), 29: (380, 776),
         31: (150, 744), 32: (440, 776), 33: (1030, 770), 35: (690, 760), 36: (770, 790), 37: (860, 772), 38: (356, 690), 39: (88, 560), 40: (92, 660), 41: (740, 744), 42: (950, 626)}
MARKS = {"Welcome": (MID, 760), "Countdown": (212, 448), "Plaza": (MID, 440), "Scone_Mark": (METEORITE[0], 772), "Coast": (86, 500), "Garden_Mark": (GARDEN_MID, 690), "Twins_Mark": (GARDEN_MID, 644), "Tate": (GARDEN_MID - 24, 606),
         "Liza": (GARDEN_MID + 24, 606), "Visitor": (700, 616), "Flags": (650, 436), "Cat": (AIRLOCK, 612), "Tickets": (346, 420), "Telescope": (938, 420), "Stall": (STALL[0] - 40, STALL[1]), "Postcards": (660, 700), "Meteorite_Prof": (300, 740),
         "Garden_One": (900, 612), "Garden_Two": (904, 744), "Bedside": (444, 612)}


# -- the map -----------------------------------------------------------------------------------------------
def space():
    t = Space("EX_Space", W // 16, H // 16, seed=8)
    t.spawn = (MID, H - 54)
    t.start()
    ys, xs = np.indices((H, W))
    sea = picture_of(t.drawing(*(("shape", coast) for coast in COASTS)))
    sea = np.asarray(sea.convert("L").filter(ImageFilter.GaussianBlur(5))) > 127
    sea[:HORIZON] = False
    land = ~sea & (ys >= HORIZON)
    t.where.update(land=land)
    water(t)
    moon_ground(t, land)
    sky(t)
    path = t.lay_ground(PALE, t.drawing(("round", ROCKET - 62, PAD - 34, ROCKET + 62, PAD + 24), ("box", 104, STREET[0], 1016, STREET[1]), ("box", 104, LANE[0], 1000, LANE[1]), ("box", MID - 24, STREET[0], MID + 24, H + 40), ("box", 488, 680, 632, 776), ("box", GARDEN_MID - 24, LANE[0], GARDEN_MID + 24, 728)))
    garden = moss(t, t.drawing(("box", 648, 504, 984, 584), ("box", 680, 664, 776, 728), ("box", 856, 664, 952, 728)))
    north = block(t, 240, 160, 880, 208) | block(t, 432, 176, 688, 224)
    t.where["cliffs"] = north
    stars_in_the_sea(t, sea)
    high_street(t)
    homes(t)
    moon_garden(t)
    t.stand("278_ex_stalls", 1, *STALL, 24)
    t.read("Toffee_Apples", "Toffee apples. \"LITTLE RED PLANETS ON A STICK\", it says. One's got a bite out of it. \"DISCOVERED\", it says.", *STALL, 40)
    t.read("Pool", "The sea's full of stars. Somebody's thrown a coin in, for luck. Somebody else has thrown in a sock.", 1040, 560, 24)
    landing_field(t)
    t.door("EX_Hub", MID, H - 12, "above", (44, 14))
    for x, y in LAMPS:
        t.lamp_post(x, y, "modern")
    for x, y in BENCHES:
        t.bench(x, y, "back")
    walls(t, sea)
    marks(t, MARKS, {"Spot_%d" % n: at for n, at in SPOTS.items()})
    t.person("MR.DEBUG", 1000, 276)
    t.gather_lights()
    t.phone = {"land": land, "path": path, "cliff": north, "garden": garden}
    return t


# -- the space centre ----------------------------------------------------------------------------------------
def star_window(w, h):
    """A window with the usual weather in it."""
    out = Image.new("RGBA", (w, h), (52, 46, 70, 255))
    d = ImageDraw.Draw(out)
    d.rectangle((1, 1, w - 2, h - 2), fill=(236, 232, 226, 255))
    d.rectangle((3, 3, w - 4, h - 5), fill=(52, 46, 70, 255))
    for y in range(4, h - 5):
        k = (y - 4) / (h - 10)
        d.line((4, y, w - 5, y), fill=(round(26 + 96 * k), round(26 + 54 * k), round(78 + 88 * k), 255))
    for i in range(w * h // 70):
        x, y = 5 + i * i * 37 % (w - 10), 5 + (i * i * 11 + i * 23) % (h - 14)
        d.point((x, y), fill=(255, 255, 255, 255) if i % 3 else (255, 232, 180, 255))
    d.line((w // 2, 3, w // 2, h - 5), fill=(236, 232, 226, 255), width=2)
    d.line((1, h - 3, w - 2, h - 3), fill=(196, 190, 190, 255), width=2)
    return out


def centre():
    r = Hall("EX_Space_Centre", 42, 27, "cream", "stone", wall_rows=5)
    mid = r.w // 2
    d = ImageDraw.Draw(r.ground)
    d.rectangle((5, 16, r.w - 6, r.wall - 1), fill=(222, 222, 232, 255))
    for x in range(5, r.w - 5, 48):
        d.line((x, 16, x, r.wall - 1), fill=(200, 200, 214, 255), width=2)
    d.rectangle((5, r.wall - 26, r.w - 6, r.wall - 19), fill=(206, 62, 58, 255))
    d.line((5, r.wall - 27, r.w - 6, r.wall - 27), fill=INK)
    d.line((5, r.wall - 18, r.w - 6, r.wall - 18), fill=INK)
    d.rectangle((5, r.wall - 8, r.w - 6, r.wall - 1), fill=(150, 150, 170, 255))
    d.line((5, r.wall - 9, r.w - 6, r.wall - 9), fill=INK)
    r.ground.paste(floor_of((214, 216, 226), r.w - 10, r.h - r.wall - 3), (5, r.wall + 3))
    r.way_out("EX_Space", MATS["blue"])
    r.lay(carpet(60, r.h - 300, (58, 92, 176, 255)), mid, 300 + (r.h - 300) // 2)
    r.lay(carpet(240, 130, (58, 92, 176, 255)), mid, 244)
    screen = drawn("21_space", 5, 210, colours=40)
    r.stand(screen, mid, r.wall + 36, depth=30)
    console = drawn("21_space", 6, 124)
    r.stand(console, mid, 268, depth=70)
    r.marker("Octavia", mid, 284)
    for side in (-1, 1):
        r.stand(drawn("21_space", 7, 36), mid + side * 128, r.wall + 32, depth=16)
        r.hang(star_window(66, 42), mid + side * 186, 24)
        r.hang(star_window(66, 42), mid + side * 272, 24)
        for y in (206, 282):
            r.stand(drawn("78_lab", 1, 92), mid + side * 184, y, depth=40)
    for x in (56, 142):
        r.stand(drawn("78_lab", 2, 84), x, r.wall + 26, depth=22)
    r.stand(drawn("78_lab", 6, 84), r.w - 130, r.wall + 34, depth=12)
    r.stand(drawn("194_office", 8, 24), r.w - 50, r.wall + 24, depth=14)
    r.stand(drawn("78_lab", 4, 92), 70, 330, depth=30)
    r.stand(drawn("78_lab", 9, 56), 156, 332, depth=18)
    for x in (r.w - 74, r.w - 150):
        r.stand(drawn("194_office", 1, 66), x, 352, depth=24)
        r.stand(drawn("194_office", 12, 20), x - 16, 322, depth=8)
        r.stand(drawn("194_office", 12, 20), x + 16, 322, depth=8)
    for x in (24, r.w - 24):
        r.stand(drawn("190_plants_inside", 9, 26), x, r.h - 8, depth=12)
    r.signs += [("Big_Screen", "The big screen. It shows the rocket, very large. In the corner there's a film about otters. Everybody's watching the corner.", mid, r.wall + 50, 200, 24),
                ("Whiteboard", "\"REASONS WE HAVEN'T GONE YET.\" It's a long list. Number 6 is \"Tuesday\".", r.w - 130, r.wall + 48, 80, 24),
                ("Robot_Arm", "A robot arm. It can land a spoon on the moon. They use it for the biscuits on the top shelf.", 156, 346, 60, 24)]
    for name, at in {"Desk_Left": (mid - 122, 226), "Desk_Right": (mid + 122, 226), "Arm": (196, 344), "Desk_Left_2": (mid - 122, 296), "Desk_Right_2": (mid + 122, 296), "Door_Inside": (mid, 384), "Meet": (mid, 330)}.items():
        r.marker(name, *at)
    for i, at in enumerate(((60, 150), (r.w - 80, 150), (r.w - 60, 250), (60, 236), (110, 376), (mid - 90, 372), (mid + 100, 372), (r.w - 112, 376)), 1):
        r.marker("Spot_%d" % i, *at)
    for x, y in ((mid, 120), (110, 120), (r.w - 110, 120), (mid, 250), (110, 270), (r.w - 110, 270), (110, 380), (mid, 380), (r.w - 110, 380)):
        r.light(x, y)
    return r


MAPS = {"EX_Space": space, "EX_Space_Centre": centre}
