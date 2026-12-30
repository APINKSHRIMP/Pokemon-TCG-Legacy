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
from map_ex_hub import INK
from map_southern_island import sea as water
from room_kit import PROJECT, Image, carpet
from rooms_ex import floor_of
from tile_kit import ROCKS, Ground, Kit, marks, quarter, turned
from town_kit import ch, ramp, recolour

W, H = 1120, 832
HORIZON = 144
MID = W // 2
STREET, LANE = (408, 472), (600, 648)
ROW, HOMES = 400, 584                 # the feet of everything along the high street, and of the domes
COASTS = ([(0, HORIZON), (240, HORIZON), (240, 192), (160, 192), (160, 208), (104, 208), (104, 240), (76, 240), (76, 420), (60, 420), (60, 640), (72, 640), (72, 780), (60, 780), (60, H), (0, H)],
          [(W, HORIZON), (880, HORIZON), (880, 192), (968, 192), (968, 208), (1024, 208), (1024, 250), (1046, 250), (1046, 440), (1060, 440), (1060, 640), (1048, 640), (1048, 770), (1060, 770), (1060, H), (W, H)])
PAD = (108, 408)                      # the left end and the foot of the launch pad
ROCKET = PAD[0] + 97                  # the middle of the rocket itself
OFFICE, CENTRE, OBSERVATORY, PLANETARIUM = 368, MID, 880, 984
DISHES = (668, 730, 792)
DOMES, AIRLOCK = (156, 238, 402, 484), 320
GARDEN_MID = 816
BIG_CRYSTAL = (GARDEN_MID, 582)
STALL = (430, 738)
METEORITE = (250, 740)
PICTURES = "Image_Assets/Map_Objects"
BUILDINGS, NIGHT = "773_space_buildings", "810_night_773_space_buildings"
PLANTS, GEMS, BIG_GEMS, THINGS = "775_space_plants", "762_crystals_small", "761_crystals_big", "772_hub_things"
FAR_HILLS, NEAR_HILLS = (92, 88, 128), (134, 130, 160)
MOON = ramp((0, (44, 42, 62)), (60, (74, 72, 98)), (105, (112, 109, 136)), (150, (152, 149, 172)), (195, (192, 190, 208)), (255, (232, 231, 242)))
CLIFF = recolour(ch(15, 21, 19, 26, False), MOON)
NIGHT_SEA = {
    "lagoon": ramp((0, (124, 154, 230)), (163, (124, 154, 230)), (180, (138, 168, 238)), (193, (160, 186, 246)), (206, (200, 218, 253))),
    "shallows": ramp((0, (78, 98, 192)), (163, (78, 98, 192)), (180, (88, 110, 204)), (193, (106, 130, 218)), (206, (140, 164, 236))),
    "reef": ramp((0, (52, 62, 148)), (129, (52, 62, 148)), (163, (68, 82, 172)), (180, (88, 104, 194))),
    "ocean": ramp((0, (36, 40, 112)), (129, (36, 40, 112)), (163, (48, 54, 134)), (180, (64, 72, 156))),
    "tarn": ramp((0, (44, 50, 128)), (112, (44, 50, 128)), (128, (70, 82, 168)), (140, (150, 170, 236))),
}
GROUNDS = "776_space_ground_tiles"
SAND = Ground(GROUNDS, 1)
STONE, MOSS = Ground(GROUNDS, 2, like=SAND), Ground(GROUNDS, 3)
POCKS = 49                            # the first of the hollows


class Space(Kit):
    """A town whose sea has the colours of this place. It stays on the fixed tiles, so it still moves."""
    def __init__(self, *args, **more):
        super().__init__(*args, **more)
        _, places = town_kit.first_tiles()
        for name, change in NIGHT_SEA.items():
            x, y, _, _ = (v * 16 for v in places[name])
            self.bank.paste(recolour(ch(*town_kit.WATERS[name][0], False), change), (x, y))


# -- the ground ------------------------------------------------------------------------------------------
def moon_ground(t, land):
    """Moon ground with a strip of white dust along the sea, each with a clean edge."""
    px, tile = np.array(t.ground), np.array(t.pattern(turned(SAND.tiles[0]), t.w, t.h))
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
def standing_alone(im):
    """The rocket, cut out of the picture of the whole launch pad, and the pad without it."""
    px = np.array(im)
    ys, xs = np.indices(px.shape[:2])
    blue = px[:, :, 2].astype(int) > px[:, :, 0].astype(int) + 24
    arm = (ys >= 34) & (ys < 41)
    rocket = (xs >= np.where(arm, 81, 79)) & (xs < 116) & (ys < 186)
    rocket |= (ys >= 88) & (ys < 186) & (xs >= np.where((ys >= 134) & (ys < 141), 65, 64)) & (xs < 131)
    rocket |= (ys >= 142) & (ys < 181) & (xs >= 54) & (xs < 142) & (blue | (ys < 176))
    for x0, x1, foot in ((67, 80, 192), (85, 110, 196), (115, 128, 192)):
        rocket |= (xs >= x0) & (xs < x1) & (ys >= 185) & (ys < foot)
    alone, pad = px.copy(), px.copy()
    alone[~rocket] = 0
    for y in range(px.shape[0]):
        pad[y, rocket[y]] = 0 if y < 176 else px[y, 143 if y < 186 else 60]
    return Image.fromarray(alone), Image.fromarray(pad)


def launch_site(t):
    whole = quarter("774_space_rocket", 1)
    rocket, pad = standing_alone(whole)
    x, base = PAD[0] + whole.width // 2, PAD[1]
    t.shadow(whole.width, x, base)
    t.build(pad, x, base, depth=36, inset=1)
    t.take(PAD[0] - 4, base - whole.height, PAD[0] + whole.width + 4, base + 6)
    rocket.save(os.path.join(PROJECT, PICTURES, "EX_Space_Rocket.png"), optimize=True)
    t.images.append(("Rocket", "res://%s/EX_Space_Rocket.png" % PICTURES, x, base - whole.height / 2, 1, 9))
    puff = Image.new("RGBA", (16, 16))
    d = ImageDraw.Draw(puff)
    d.ellipse((0, 0, 15, 15), fill=(214, 212, 226, 255))
    d.ellipse((1, 0, 13, 11), fill=(255, 255, 255, 255))
    puff.save(os.path.join(PROJECT, PICTURES, "EX_Space_Puff.png"), optimize=True)
    t.light(ROCKET, base - 30, 2.8, 0.7)
    t.light(ROCKET, base - 130, 2.4, 0.5)
    t.read("Rocket_Pad", "The launch pad. There are two buttons. One says \"UP\" and one says \"TEA\". The \"TEA\" one's nearly worn away.", x, base - 2, 90)


def house(t, n, x, base, name=None, words="", target=None, reach=1.6):
    t.home(BUILDINGS, n, x, base, NIGHT, target)
    t.light(x, base - 16, reach, 0.4)
    if name:
        t.read(name, words, x, base - 4, 44)


def high_street(t):
    launch_site(t)
    house(t, 4, OFFICE, ROW, "Launch_Office", "A window for launches. It's shut. There's a note. \"BACK IN 10, 9, 8, 7...\"")
    house(t, 2, CENTRE, ROW, target="EX_Space_Centre", reach=2.2)
    for side, n in ((-1, 9), (1, 10)):
        t.stand(THINGS, n, CENTRE + side * 82, ROW + 2, 8)
    for x in DISHES:
        t.stand(BUILDINGS, 1, x, ROW - 4, 14)
    t.read("Dishes", "Three dishes, listening to space. So far they've got the shipping forecast, and somebody called Geoffrey.", DISHES[1], ROW - 6, 160)
    house(t, 3, OBSERVATORY, ROW, "Observatory", "The biggest telescope for miles. It's pointed at the hotel. \"They've got toast,\" says a note.", reach=2.0)
    house(t, 5, PLANETARIUM, ROW, "Planetarium", "A planetarium. You go indoors, in the dark, and look at a picture of outside.")


def homes(t):
    """Where the people who work here live."""
    for i, x in enumerate(DOMES):
        house(t, 4 + i % 2, x, HOMES)
    house(t, 5, AIRLOCK, HOMES, "Airlock", "An airlock. It's got two doors, so the space can't get in. The cat got in.")


def grow(t, sheet, n, x, base):
    """A plant or a crystal that shines a little in the dark."""
    im = quarter(sheet, n)
    t.shadow(im.width * 0.7, x, base)
    glow = np.array(im)
    glow[np.asarray(im)[:, :, :3].max(axis=2) < 150] = 0
    t.build(im, x, base, depth=6, inset=4, glow=Image.fromarray(glow))
    t.take(x - im.width / 2, base - im.height, x + im.width / 2, base + 2)


def moon_garden(t):
    """Beds in rows, on moss, with the big crystal at the end of the path."""
    x, base = BIG_CRYSTAL
    t.stand(BIG_GEMS, 2, x, base, 20)
    t.light(x, base - 24, 3.0, 0.5)
    for side in (-1, 1):
        for n, far, y in ((9, 48, 582), (11, 70, 590)):
            grow(t, GEMS, n, x + side * far, y)
        for row, y in enumerate((526, 562, 690, 720)):
            for k in range(3):
                grow(t, PLANTS, 1 + (row * 5 + k * 2 + (side > 0)) % 12, x + side * (100 + k * 30 if y < 600 else 56 + k * 32), y)
    t.read("Crystal", "A big blue crystal. It hums, very quietly. It's the theme from a programme about cooking.", *BIG_CRYSTAL, 50)


def landing_field(t):
    """The field where things come down: hollows, and the meteorite in the biggest."""
    for n, x, y in ((8, METEORITE[0], METEORITE[1] - 6), (3, 170, 716), (2, 330, 712), (4, 136, 770), (3, 356, 790), (1, 226, 800), (2, 420, 780), (6, 96, 560), (5, 680, 330), (6, 460, 330), (5, 1018, 440),
                    (3, 690, 790), (4, 810, 780), (2, 890, 800), (7, 976, 770)):
        t.ground.alpha_composite(quarter(GROUNDS, POCKS - 1 + n), (x - 16, y - 16))
    t.stand(ROCKS, 5, *METEORITE, 10)
    t.read("Meteorite", "A meteorite. It's round, it's grey, and it's got holes in where the raisins were.", *METEORITE, 60)
    for n, x, y in ((4, 100, 800), (2, 126, 806), (3, 290, 812), (5, 1012, 806), (3, 740, 768), (4, 850, 812)):
        t.stand(ROCKS, n, x, y, 8)
    for n, x, y in ((12, 100, 730), (10, 122, 736), (11, 176, 812), (12, 460, 660), (11, 392, 812), (10, 660, 812), (12, 984, 720), (9, 1008, 728), (11, 930, 812)):
        grow(t, GEMS, n, x, y)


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
         "Liza": (GARDEN_MID + 24, 606), "Visitor": (700, 616), "Flags": (650, 436), "Cat": (AIRLOCK, 612), "Tickets": (346, 420), "Telescope": (938, 420), "Stall": (STALL[0], STALL[1] - 6), "Postcards": (660, 700), "Meteorite_Prof": (300, 740),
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
    path = t.lay_ground(SAND, t.drawing(("box", 104, STREET[0], 1016, STREET[1]), ("box", 104, LANE[0], 1000, LANE[1]), ("box", MID - 24, STREET[0], MID + 24, H + 40), ("box", 488, 680, 632, 776), ("box", GARDEN_MID - 24, LANE[0], GARDEN_MID + 24, 728)))
    garden = t.lay_ground(MOSS, t.drawing(("box", 648, 504, 984, 584), ("box", 680, 664, 776, 728), ("box", 856, 664, 952, 728)))
    north = block(t, 240, 160, 880, 208) | block(t, 432, 176, 688, 224)
    t.where["cliffs"] = north
    stars_in_the_sea(t, sea)
    high_street(t)
    homes(t)
    moon_garden(t)
    t.stand("784_desert_things", 12, *STALL, 8)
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
    t.person("MR.DEBUG", 1000, 270)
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
