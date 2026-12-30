"""The EX League's space area: a pale plateau of moon ground under a sky full of stars, with a sea so dark that the stars are in
it on both sides. Everything stands along straight roads: the launch pad, the space centre, the dishes and the observatory in one
row along the high street, the domes and the moon garden below it, the craters and the training ground at the bottom. A low cliff
closes the north and the south; three stairs lead down it, to the plaza, the desert and the camp.
"""
import math
import os

import numpy as np
from PIL import ImageDraw, ImageFilter

import rocks
import town_kit
from city_kit import City, drawn, lit_windows, picture_of, shift, slabs
from drawn import things
from halls import MATS, Hall
from map_ex_hub import INK, paint
from map_goldridge import cover, night_glow
from map_southern_island import SAND
from map_southern_island import sea as water
from room_kit import PROJECT, Image, carpet
from rooms_ex import floor_of
from town_kit import SHADOW, ch, ramp, recolour, soften

W, H = 1504, 1120
HORIZON = 144
MID = W // 2
WEST, EAST = 208, W - 208             # the two outer roads, down to the desert and up to the camp
HALF = 32                             # half a road
HIGH_STREET, DOME_LANE, LOW_STREET = (416, 480), (624, 672), (768, 832)
EDGE = 1008                           # where the plateau ends; its face is below
FACE = 24
SQUARE = (672, 816, 832, 936)
ROW = 400                             # the feet of everything along the high street
COASTS = ([(0, HORIZON), (352, HORIZON), (352, 192), (256, 192), (256, 208), (176, 208), (176, 224), (128, 224), (128, 288), (112, 288), (112, 480), (96, 480), (96, 720), (112, 720), (112, 880), (96, 880), (96, H), (0, H)],
          [(W, HORIZON), (1152, HORIZON), (1152, 192), (1264, 192), (1264, 208), (1344, 208), (1344, 240), (1376, 240), (1376, 304), (1392, 304), (1392, 520), (1408, 520), (1408, 760), (1392, 760), (1392, 900), (1408, 900), (1408, H), (W, H)])
PAD = (144, 224, 432, 414)
ROCKET, TOWER, TANKS = (262, 368), (364, 360), (182, 316)
OFFICE, CENTRE = (500, ROW), (MID, ROW)
STALL = (892, ROW)
DISHES = ((950, 392), (1002, 392), (1054, 392))
DISH = (56, 78)
HILL = (1088, 240, 1248, ROW)
OBSERVATORY = (1168, 344)
PLANETARIUM = (EAST, ROW)
HOMES = 600
DOMES, HOUSE, AIRLOCK = (282, 587, 676), 392, 500
GARDEN = (848, 504, 1232, 744)
GARDEN_MID = (1040, 628)
BIG_CRYSTAL = (1040, 588)
POOL = (1150, 556, 40, 22)
METEORITE = (1040, 944)
GATE = (MID, 1004)
SUNBED = (142, 860)
PICTURES = "Image_Assets/Map_Objects"
FAR_HILLS, NEAR_HILLS = (92, 88, 128), (134, 130, 160)
MOON = ramp((0, (44, 42, 62)), (60, (74, 72, 98)), (105, (112, 109, 136)), (150, (152, 149, 172)), (195, (192, 190, 208)), (255, (232, 231, 242)))
SAND_STONE = ramp((0, (72, 30, 36)), (60, (120, 48, 44)), (105, (166, 74, 54)), (150, (204, 106, 70)), (195, (232, 146, 96)), (255, (252, 196, 142)))
CLIFF = recolour(ch(15, 21, 19, 26, False), MOON)
STAIRS = ch(32, 0, 36, 3)
NIGHT_SEA = {
    "lagoon": ramp((0, (124, 154, 230)), (163, (124, 154, 230)), (180, (138, 168, 238)), (193, (160, 186, 246)), (206, (200, 218, 253))),
    "shallows": ramp((0, (78, 98, 192)), (163, (78, 98, 192)), (180, (88, 110, 204)), (193, (106, 130, 218)), (206, (140, 164, 236))),
    "reef": ramp((0, (52, 62, 148)), (129, (52, 62, 148)), (163, (68, 82, 172)), (180, (88, 104, 194))),
    "ocean": ramp((0, (36, 40, 112)), (129, (36, 40, 112)), (163, (48, 54, 134)), (180, (64, 72, 156))),
    "tarn": ramp((0, (44, 50, 128)), (112, (44, 50, 128)), (128, (70, 82, 168)), (140, (150, 170, 236))),
    "moss": ramp((0, (34, 92, 104)), (120, (52, 124, 130)), (150, (72, 150, 148)), (190, (98, 178, 168)), (255, (150, 214, 196))),
}


class Space(City):
    """A town whose sea and grass have the colours of this place. They stay on the fixed tiles, so they still move."""

    def __init__(self, *args, **more):
        super().__init__(*args, **more)
        first, places = town_kit.first_tiles()
        self.bank = first.copy()
        for name, change in NIGHT_SEA.items():
            x, y, w, h = (v * 16 for v in places[name])
            box = town_kit.WATERS[name][0] if name in town_kit.WATERS else town_kit.GRASSES[name]
            self.bank.paste(recolour(town_kit.ch(*box, False), change), (x, y))

    def _ours(self, do, *args):
        theirs = town_kit._first["picture"]
        town_kit._first["picture"] = self.bank
        try:
            return do(*args)
        finally:
            town_kit._first["picture"] = theirs

    def fill(self, *args):
        self._ours(super().fill, *args)

    def peel(self):
        return self._ours(super().peel)

    def first_tiles(self):
        return self.bank


# -- the ground ------------------------------------------------------------------------------------------
def moon_tile():
    """The quiet grey patch from Celeste's sheet, in the lilac of this place, with its little marks further apart."""
    marked = recolour(ch(9, 51, 11, 53, False), lambda c: (c[0] + 4, c[1] + 1, c[2] + 14))
    plain = marked.getpixel((0, 0))
    out = Image.new("RGBA", (128, 128), plain)
    for x, y in ((8, 16), (72, 0), (40, 56), (96, 72), (0, 96), (56, 104)):
        out.paste(marked.crop((0, 0, 16, 16) if (x + y) % 32 else (16, 16, 32, 32)), (x, y))
    return out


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


def pock(t, x, y, w):
    """A flat little hollow in the ground."""
    d = ImageDraw.Draw(t.ground)
    h = round(w * 0.55)
    d.ellipse((x - w, y - h, x + w, y + h), fill=(164, 161, 184, 255), outline=(144, 141, 166, 255))
    d.arc((x - w, y - h + 1, x + w, y + h + 1), 20, 160, fill=(214, 212, 228, 255))


def pocks(t):
    for x, y, w in ((470, 246, 6), (486, 256, 3), (580, 236, 4), (912, 250, 6), (930, 260, 3), (1040, 236, 4), (614, 734, 5), (632, 744, 3), (560, 860, 4), (640, 984, 5), (624, 974, 3), (268, 980, 4),
                    (864, 984, 4), (880, 992, 3), (1240, 860, 5), (1348, 330, 5), (1360, 342, 3), (1352, 700, 4), (152, 716, 4), (420, 1078, 6), (440, 1090, 3), (604, 1072, 5), (906, 1084, 6), (924, 1072, 3), (1090, 1070, 5)):
        pock(t, x, y, w)


def path_tile():
    """The League's paving in the white of this place."""
    im = Image.new("RGBA", (32, 32))
    d = ImageDraw.Draw(im)
    for y in (0, 16):
        off = 0 if y == 0 else 8
        for x in range(-16, 32, 16):
            d.rectangle((x + off, y, x + off + 15, y + 15), fill=(232, 230, 236, 255) if (x // 16 + y // 16) % 2 else (227, 225, 232, 255))
            d.line((x + off, y + 15, x + off + 15, y + 15), fill=(210, 207, 219, 255))
            d.line((x + off + 15, y, x + off + 15, y + 15), fill=(216, 213, 224, 255))
    return im


def block(t, x0, y0, x1, y1):
    """High ground with straight sides, out of the cliff tiles of Celeste Harbour. Gives back all it covers."""
    for y in range(y0, y1, 16):
        row = 0 if y == y0 else 64 if y == y1 - 16 else 48 if y == y1 - 32 else 16 + (y - y0) // 16 % 2 * 16
        for x in range(x0, x1, 16):
            column = 0 if x == x0 else 48 if x == x1 - 16 else 16 + (x - x0) // 16 % 2 * 16
            t.ground.alpha_composite(CLIFF.crop((column, row, column + 16, row + 16)), (x, y))
    return t.drawing(("box", x0, y0, x1 - 1, y1 - 1))


def stairs(t, x, top):
    """Down a cliff, with the red rails of Celeste Harbour's."""
    x0 = round(x - STAIRS.width / 2)
    t.ground.alpha_composite(STAIRS, (x0, top))
    for side in (x0, x0 + STAIRS.width - 6):
        t.solid(side, top + 4, 6, STAIRS.height - 6)
    t.open.append((x0 + 6, top - 8, x0 + STAIRS.width - 6, top + STAIRS.height + 6))


def plateau_edge(t, land):
    """The low cliff along the south, and the lower ground beyond it with a little of the neighbours at their roads."""
    xs = np.indices((H, W))[1]
    ys = np.indices((H, W))[0]
    low = land & (ys >= EDGE + FACE)
    px = np.array(t.ground)
    px[low] = np.round(px[low] * np.array((0.9, 0.9, 0.93, 1.0)))
    px[low & (ys < EDGE + FACE + 5)] = (132, 129, 156, 255)
    strip = np.array(t.pattern(CLIFF.crop((16, 80 - FACE, 48, 80)), W, FACE))
    face = land & (ys >= EDGE) & ~low
    rows, columns = np.nonzero(face)
    px[rows, columns] = strip[rows - EDGE, columns]
    px[land & (ys == EDGE - 1)] = (108, 105, 132, 255)
    px[land & (ys < EDGE - 1) & (ys > EDGE - 5)] = (226, 224, 236, 255)
    t.ground = Image.fromarray(px)
    lower = low & (ys >= EDGE + FACE + 5)
    sand, green = lower & (xs < 344 - (ys // 16 % 3) * 8), lower & (xs > 1160 + (ys // 16 % 3) * 8)
    cover(t, sand, recolour(SAND, lambda c: (c[0], c[1] * 0.86, c[2] * 0.76)), rim=(214, 158, 112, 255), under=(150, 112, 104, 255))
    t.fill("grass", 0, 0, W, H, picture_of(green))
    px = np.array(t.ground)
    px[rocks.edge_of(green)] = (104, 148, 104, 255)
    t.ground = Image.fromarray(px)
    t.where.update(sand=sand, green=green, face=face, low=low)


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
        for _ in range(230):
            x, y = t.rng.randrange(2, t.w - 2), 2 + int(t.rng.random() ** 1.4 * (HORIZON - 20))
            c = t.rng.choice(((255, 255, 255, 255), (206, 214, 255, 255), (255, 236, 200, 255), (170, 170, 226, 255)))
            big = t.rng.random()
            d.point((x, y), fill=c)
            if big > 0.88:
                d.line((x - 1, y, x + 1, y), fill=c)
                d.line((x, y - 1, x, y + 1), fill=c)
        planet(d, 950, 54)
        im.paste((246, 240, 222, 255), (0, 0), moon)
    d = ImageDraw.Draw(t.ground)
    for k, colour, base, start, stop in ((0, FAR_HILLS, HORIZON + 4, 366, 1138), (1, NEAR_HILLS, HORIZON + 16, 352, 1152)):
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
    for _ in range(620):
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
BENCHES = [(MID + side * far, 492) for side in (-1, 1) for far in (208, 368)]
LAMPS = [(MID + side * far, 494) for side in (-1, 1) for far in (128, 288, 448)] + [(MID + side * 46, 742) for side in (-1, 1)] + [(MID + side * 70, 930) for side in (-1, 1)]


def lamp(t, x, base):
    """White globe lamps, one kind everywhere, and only along the main road."""
    im = drawn("200_lamps", 1, 13)
    px = np.asarray(im).astype(int)
    glow = np.zeros(px.shape, dtype=np.uint8)
    glow[(px[:, :, 3] > 200) & (px[:, :, 0] > 200) & (px[:, :, 0] > px[:, :, 2] + 22)] = (255, 240, 184, 255)
    t.build(im, x, base, depth=8, inset=3, glow=Image.fromarray(glow))
    t.light(x, base - im.height + 10, 2.3, 0.62)


def green_glow(im):
    """What is green on a crystal or a mushroom shines in its own colour."""
    px = np.asarray(im).astype(int)
    out = np.zeros(px.shape, dtype=np.uint8)
    on = (px[:, :, 3] > 200) & (px[:, :, 1] > px[:, :, 0] + 34) & (px[:, :, 1] > px[:, :, 2] + 20) & (px[:, :, 1] > 120)
    out[on] = px[on]
    return Image.fromarray(out)


def crystal(t, n, wide, x, base):
    im = drawn("76_moon_ground", n, wide)
    t.thing(im, x, base, depth=round(im.height * 0.4), glow=green_glow(im))


def lit(t, sheet, n, wide, x, base, night="", target=None, depth=None, size=(22, 12)):
    """A white building; its panes are green by day and yellow at night."""
    im = drawn(sheet, n, wide, colours=64)
    glow = night_glow(sheet, night, n, im.size) if night else panes(im)
    t.ground.alpha_composite(Image.new("RGBA", (im.width - 2, 7), SHADOW), (round(x - im.width / 2) + 4, base - 4))
    t.build(im, x, base, depth=depth or round(im.height * 0.62), inset=2, glow=glow)
    t.light(x, base - 14, 1.6, 0.4)
    if target:
        t.door(target, x, base - 5, "below", size)
    return im


def panes(im):
    """The green windows of the lower half."""
    px = np.asarray(im).astype(int)
    out = np.zeros(px.shape, dtype=np.uint8)
    on = (px[:, :, 3] > 200) & (px[:, :, 1] > px[:, :, 0] + 22) & (px[:, :, 1] > px[:, :, 2] + 14)
    on[:round(im.height * 0.5)] = False
    blue = (px[:, :, 3] > 200) & (px[:, :, 2] > px[:, :, 0] + 50)
    blue[round(im.height * 0.55):] = False
    out[on | blue] = (255, 226, 140, 255)
    return Image.fromarray(out)


def rock(t, n, wide, x, base, colours=None):
    im = drawn("76_moon_ground", n, wide)
    if colours:
        im = recolour(im, colours)
    t.ground.alpha_composite(Image.new("RGBA", (im.width - 4, 4), SHADOW), (round(x - im.width / 2) + 4, base - 2))
    t.thing(im, x, base, depth=max(8, round(im.height * 0.6)))


def launch_site(t):
    x, base = ROCKET
    d = ImageDraw.Draw(t.ground)
    d.ellipse((x - 52, base - 30, x + 52, base + 18), fill=(140, 138, 158, 255), outline=(82, 80, 102, 255))
    d.ellipse((x - 46, base - 26, x + 46, base + 14), outline=(236, 196, 84, 255), width=3)
    d.ellipse((x - 36, base - 20, x + 36, base + 8), fill=(112, 110, 132, 255), outline=(82, 80, 102, 255))
    rocket = drawn("79_rocket_site", 1, 80, colours=48)
    rocket.save(os.path.join(PROJECT, PICTURES, "EX_Space_Rocket.png"), optimize=True)
    puff = Image.new("RGBA", (16, 16))
    d = ImageDraw.Draw(puff)
    d.ellipse((0, 0, 15, 15), fill=(214, 212, 226, 255))
    d.ellipse((1, 0, 13, 11), fill=(255, 255, 255, 255))
    puff.save(os.path.join(PROJECT, PICTURES, "EX_Space_Puff.png"), optimize=True)
    t.images.append(("Rocket", "res://%s/EX_Space_Rocket.png" % PICTURES, x, base - rocket.height / 2, 1, 9))
    t.solid(x - 42, base - 46, 84, 50)
    tower = drawn("79_rocket_site", 2, 116, colours=48)
    x, base = TOWER
    t.ground.alpha_composite(Image.new("RGBA", (54, 6), SHADOW), (x + 6, base - 4))
    t.build(tower, x, base, depth=26, solid=False)
    t.solid(x - 2, base - 30, 60, 28)
    t.thing(drawn("79_rocket_site", 3, 66), *TANKS, depth=34)
    t.read("Tanks", "Two huge tanks. One says \"FUEL\". The other one says \"TEA\". They're the same size.", TANKS[0], TANKS[1] - 2, 60)
    for x in (182, 394):
        t.thing(drawn("79_rocket_site", 6, 56), x, 398, depth=16)
    t.light(ROCKET[0], ROCKET[1] - 20, 2.8, 0.8)
    t.light(ROCKET[0], ROCKET[1] - 110, 2.4, 0.6)
    lit(t, "79_rocket_site", 5, 108, *OFFICE)
    t.read("Launch_Office", "A window for launches. It's shut. There's a note. \"BACK IN 10, 9, 8, 7...\"", OFFICE[0], OFFICE[1] - 4, 50)


def dishes(t):
    """Three big ears that turn. They are put in by Living_Maps/EX_Space.json; here is only the ground they stand on."""
    frames = [drawn("131_frames_dish", n, round(im.width * 48 / 336)) for n, im in enumerate(things("131_frames_dish"), 1)]
    strip = Image.new("RGBA", (DISH[0] * len(frames), DISH[1]))
    for i, im in enumerate(frames):
        foot = np.nonzero(np.asarray(im)[-5, :, 3])[0]
        strip.alpha_composite(im, (round(i * DISH[0] + DISH[0] / 2 - (foot[0] + foot[-1]) / 2), DISH[1] - im.height))
    strip.save(os.path.join(PROJECT, PICTURES, "Living", "EX_Space_Dish.png"), optimize=True)
    for x, base in DISHES:
        t.ground.alpha_composite(Image.new("RGBA", (48, 6), SHADOW), (x - 22, base - 3))
        t.solid(x - 24, base - 36, 48, 34)
    t.read("Dishes", "Three dishes, listening to space. So far they've got the shipping forecast, and somebody called Geoffrey.", DISHES[1][0], DISHES[1][1] - 2, 140)


def middle(t):
    lit(t, "21_space", 1, 168, *CENTRE, "106_night_space", target="EX_Space_Centre", size=(26, 12))
    for side in (-1, 1):
        t.thing(drawn("77_space_base", 11, 26), MID + side * 98, 412, depth=8)
    stall = drawn("278_ex_stalls", 1, 48)
    t.thing(stall, *STALL, depth=24, glow=night_glow("278_ex_stalls", "298_night_ex_stalls", 1, stall.size))
    t.read("Toffee_Apples", "Toffee apples. \"LITTLE RED PLANETS ON A STICK\", it says. One's got a bite out of it. \"DISCOVERED\", it says.", STALL[0], STALL[1] - 2, 40)
    x, base = SUNBED
    t.thing(drawn("49_beach", 5, 18), x + 14, base + 2, depth=18)
    t.thing(drawn("49_beach", 3, 28), x - 8, base, depth=8)
    t.read("Moonbathing", "A sunbed and a parasol. A note says \"BACK SOON. DON'T MOVE THE MOON.\"", x + 4, base + 2, 50)


def homes(t):
    """Where the people who work here live: domes and a house on one long corridor. Behind their lane is what they look after."""
    y = HOMES
    for x in (326, 454, 542, 631):
        t.thing(drawn("77_space_base", 5, 46), x, y - 10, depth=16)
    for x in DOMES:
        lit(t, "77_space_base", 3, 66, x, y, depth=46)
    t.thing(drawn("77_space_base", 7, 62), AIRLOCK, y, depth=38)
    lit(t, "77_space_base", 1, 108, HOUSE, y)
    t.read("Airlock", "An airlock. It's got two doors, so the space can't get in. The cat got in.", AIRLOCK, y - 4, 40)
    for base in (716, 756):
        for x in (286, 354, 422):
            t.thing(drawn("77_space_base", 8, 58), x, base, depth=16)
    t.read("Solar_Panels", "Solar panels. It's nearly night here all day. They're doing their best.", 354, 756, 190)
    t.thing(drawn("79_rocket_site", 4, 66), 516, 752, depth=36)
    t.thing(drawn("77_space_base", 9, 32), 580, 752, depth=22)


def lookout(t):
    x, base = OBSERVATORY
    lit(t, "21_space", 4, 96, x, base, "106_night_space")
    t.read("Observatory", "The biggest telescope for miles. It's pointed at the hotel. \"They've got toast,\" says a note.", x, base - 4, 50)
    x, base = PLANETARIUM
    house = drawn("135_frames_machine", 1, 84, colours=48)
    t.ground.alpha_composite(Image.new("RGBA", (78, 7), SHADOW), (x - 36, base - 4))
    t.build(house, x, base, depth=50, inset=3, glow=lit_windows(house, t.rng, 0.8))
    t.light(x, base - 16, 1.8, 0.5)
    t.read("Planetarium", "A planetarium. You go indoors, in the dark, and look at a picture of outside.", x, base - 4, 50)


def garden_floor(t, garden, way):
    """Blue grass inside a square of boulders, two straight paths, and a pool with the sky in it."""
    t.fill("moss", 0, 0, t.w, t.h, picture_of(garden))
    x, y, rx, ry = POOL
    ys, xs = np.indices((H, W))
    pool = ((np.abs(xs - x) / rx) ** 3 + (np.abs(ys - y) / ry) ** 3) < 1
    t.fill("tarn", 0, 0, t.w, t.h, picture_of(pool))
    px = np.array(t.ground)
    px[pool & ~shift(pool, 0, 4)] = (26, 28, 84, 255)
    ring = np.zeros_like(pool)
    for k in range(1, 4):
        ring |= shift(pool, k, 0) | shift(pool, -k, 0) | shift(pool, 0, k) | shift(pool, 0, -k)
    ring &= ~pool
    px[ring] = (232, 230, 240, 255)
    px[rocks.edge_of(ring | pool)] = (74, 72, 104, 255)
    t.ground = Image.fromarray(px)
    t.where.update(pool=pool, garden=garden, way=way)


def boulders(t, *line):
    """Boulders shoulder to shoulder from corner to corner."""
    spots = []
    for (x0, y0), (x1, y1) in zip(line, line[1:]):
        n = max(1, round(max(abs(x1 - x0) / 21, abs(y1 - y0) / 15)))
        spots += [(x0 + (x1 - x0) * k / n, y0 + (y1 - y0) * k / n) for k in range(n + 1)]
    for x, y in sorted(set(spots), key=lambda s: s[1]):
        rock(t, 5, 26, round(x), round(y))


def moon_garden(t):
    x0, y0, x1, y1 = GARDEN
    y0, y1 = y0 + 14, y1 + 4
    left, right, up, down = GARDEN_MID[0] - 38, GARDEN_MID[0] + 38, GARDEN_MID[1] - 34, GARDEN_MID[1] + 44
    boulders(t, (x0, up), (x0, y0 + 26), (x0 + 28, y0), (x1 - 28, y0), (x1, y0 + 26), (x1, up))
    for side, inner in ((x0, left), (x1, right)):
        boulders(t, (side, down), (side, y1 - 26), (side + (28 if side == x0 else -28), y1), (inner, y1))
    crystal(t, 6, 58, *BIG_CRYSTAL)
    t.light(BIG_CRYSTAL[0], BIG_CRYSTAL[1] - 20, 3.2, 0.5)
    for side in (-1, 1):
        x = GARDEN_MID[0]
        crystal(t, 7, 24, x + side * 62, 590)
        crystal(t, 8, 17, x + side * 44, 696)
        crystal(t, 7, 24, x + side * 160, 724)
    for n, wide, x, y in ((9, 22, 884, 552), (5, 20, 904, 562), (9, 22, 1206, 584)):
        im, lit_up = drawn("258b", n, wide), drawn("259b", n, wide)
        t.thing(im, x, y, depth=8, glow=lit_up)
    t.plant("silver_round", 938, 566)
    t.plant("silver_round", 980, 740)
    t.plant("silver_round", 1100, 740)
    for side in (-1, 1):
        for n, far, y in ((5, 78, 664), (10, 98, 664), (5, 118, 664), (10, 138, 664)):
            t.ground.alpha_composite(drawn("93_flowers", n, 16), (GARDEN_MID[0] + side * far - 8, y))
    t.read("Crystal", "A big green crystal. It hums, very quietly. It's the theme from a programme about cooking.", *BIG_CRYSTAL, 50)
    t.read("Pool", "The pool's full of stars. Somebody's thrown a coin in, for luck. Somebody else has thrown in a sock.", POOL[0], POOL[1] + 20, 60)


def craters(t):
    """The field where things come down: the meteorite in the middle, and older craters on either side of it."""
    x, base = METEORITE
    crater = drawn("76_moon_ground", 12, 100)
    t.thing(crater, x, base, depth=56)
    t.read("Meteorite", "A meteorite. It's round, it's grey, and it's got holes in where the raisins were.", x, base - 2, 80)
    for n, wide, far, y in ((2, 64, 132, 916), (3, 42, 84, 890)):
        for side in (-1, 1):
            hole = drawn("76_moon_ground", n, wide)
            t.thing(hole, x + side * far, y, depth=round(hole.height * 0.74))


def training(t):
    """Where astronauts practise."""
    for n, wide, x, depth in ((5, 48, 336, 14), (2, 54, 456, 10), (4, 44, 576, 10)):
        t.thing(drawn("196_playground", n, wide), x, 920, depth=depth)
    t.read("Training", "The astronauts' training ground. Swings for floating, a climbing frame for ladders. The see-saw's just for fun.", 456, 918, 290)


def gateway(t):
    x, base = GATE
    gate = drawn("18_gates", 3, 96)
    x0, y0, low = round(x - gate.width / 2), base - gate.height, round(gate.height * 0.62)
    glow = night_glow("18_gates", "105_night_gates", 3, gate.size)
    for ground, over, im in ((t.ground, t.over, gate), (t.glow_ground, t.glow_over, glow)):
        ground.alpha_composite(im.crop((0, low, gate.width, gate.height)), (x0, y0 + low))
        over.alpha_composite(im.crop((0, 0, gate.width, low)), (x0, y0))
    for side in (-1, 1):
        t.solid(x + side * 35 - 12, base - 26, 24, 26)


def ways_out(t):
    for target, x in (("EX_Desert", WEST), ("EX_Hub", MID), ("EX_Camp", EAST)):
        stairs(t, x, EDGE - 6)
        t.door(target, x, H - 12, "above", (60, 14))
        t.open.append((x - 26, EDGE + FACE, x + 26, H))


def below(t):
    """What lies at the foot of the cliff: red rocks at the desert's road, craters in the middle, pines at the camp's road."""
    for x, base, n, wide in ((134, 1062, 5, 26), (154, 1092, 4, 40), (124, 1110, 4, 40), (262, 1064, 5, 26), (266, 1096, 4, 40), (304, 1080, 4, 40), (298, 1112, 5, 26)):
        rock(t, n, wide, x, base, SAND_STONE)
    for side in (-1, 1):
        for n, wide, far, base in ((2, 64, 288, 1108), (3, 42, 220, 1086), (5, 26, 100, 1068), (4, 40, 78, 1100), (4, 40, 366, 1080)):
            rock(t, n, wide, MID + side * far, base)
    for x, base in ((1190, 1086), (1238, 1086), (1354, 1086), (1396, 1086), (1214, 1118), (1254, 1118), (1340, 1118), (1376, 1118)):
        t.plant("pine", x, base)


def walls(t, sea):
    w = t.where
    ys = np.indices((H, W))[0]
    shut = sea | w["cliffs"] | (ys >= EDGE - 4) | (ys < HORIZON + 48)
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)


SPOTS = {1: (214, 440), 2: (556, 434), 3: (584, 434), 4: (612, 434), 5: (640, 436), 6: (680, 432), 7: (804, 432), 8: (936, 432), 9: (404, 440), 11: (337, 616), 12: (447, 616), 13: (330, 662), 14: (976, 410), 15: (1030, 410),
         16: (686, 846), 17: (818, 846), 18: (686, 886), 19: (818, 886), 21: (1100, 434), 22: (1112, 350), 23: (1258, 420), 24: (1366, 470), 25: (1366, 620), 26: (1370, 760), 27: (972, 940), 28: (868, 946), 29: (908, 944),
         31: (1200, 940), 32: (1144, 972), 33: (1370, 880), 35: (396, 944), 36: (296, 940), 37: (516, 944), 38: (614, 744), 39: (126, 610), 40: (148, 780), 41: (924, 706), 42: (1156, 696)}
MARKS = {"Welcome": (MID, 896), "Countdown": (276, 456), "Plaza": (MID, 446), "Scone_Mark": (1040, 968), "Coast": (146, 520), "Garden_Mark": (1040, 716), "Twins_Mark": (1040, 660), "Tate": (1016, 616), "Liza": (1064, 616),
         "Visitor": (912, 614), "Flags": (832, 436), "Cat": (543, 616), "Tickets": (528, 422), "Telescope": (1222, 350), "Stall": (892, 414), "Postcards": (816, 700), "Meteorite_Prof": (1108, 944),
         "Garden_One": (958, 590), "Garden_Two": (1120, 700), "Bedside": (632, 616)}


def marks(t):
    for i, at in SPOTS.items():
        t.marker("Spot_%d" % i, *at)
    for name, at in MARKS.items():
        t.marker(name, *at)
    t.person("MR.DEBUG", 1364, 280)


# -- the map -----------------------------------------------------------------------------------------------
def space():
    t = Space("EX_Space", W // 16, H // 16, seed=8)
    t.spawn = (MID, 1066)
    t.start()
    t.open = []
    ys, xs = np.indices((H, W))
    sea = picture_of(t.drawing(*(("shape", coast) for coast in COASTS)))
    sea = np.asarray(sea.convert("L").filter(ImageFilter.GaussianBlur(5))) > 127
    sea[:HORIZON] = False
    land = ~sea & (ys >= HORIZON)
    t.where.update(land=land)
    water(t)
    moon_ground(t, land)
    sky(t)
    plateau_edge(t, land)
    roads = [("box", WEST - HALF, HIGH_STREET[0], EAST + HALF - 1, HIGH_STREET[1] - 1), ("box", WEST - HALF, LOW_STREET[0], EAST + HALF - 1, LOW_STREET[1] - 1),
             ("box", WEST - HALF, DOME_LANE[0], MID, DOME_LANE[1] - 1), ("box", *SQUARE),
             ("box", CENTRE[0] - 88, 402, CENTRE[0] + 88, 420), ("box", HILL[0] + 48, HILL[3] - 4, HILL[2] - 49, 420)]
    roads += [("box", x - HALF, HIGH_STREET[0], x + HALF - 1, EDGE - 2) for x in (WEST, MID, EAST)]
    roads += [("box", x - 12, HOMES - 6, x + 11, DOME_LANE[0]) for x in DOMES + (HOUSE, AIRLOCK)]
    roads += [("box", x - 14, ROW - 6, x + 13, 420) for x in (OFFICE[0], PLANETARIUM[0])]
    street = t.drawing(*roads)
    trails = t.drawing(*(("box", x - HALF, EDGE + FACE + 2, x + HALF - 1, H) for x in (WEST, MID, EAST)))
    x0, y0, x1, y1 = GARDEN
    garden = t.drawing(("shape", [(x0, y0 + 32), (x0 + 28, y0 + 6), (x1 - 28, y0 + 6), (x1, y0 + 32), (x1, y1 - 24), (x1 - 28, y1), (x0 + 28, y1), (x0, y1 - 24)]))
    x, y = GARDEN_MID
    way = t.drawing(("box", MID, y - 24, EAST, y + 23), ("box", x - 24, y, x + 23, LOW_STREET[0] + 4), ("box", x - 48, y - 36, x + 47, y + 48))
    pad = t.drawing(("box", *PAD))
    garden_floor(t, garden, way)
    paint(t, pad, soften(slabs(t.rng), 0.5), rim=(108, 106, 130, 255), light=(214, 212, 224, 255))
    paint(t, street | way | trails, path_tile(), rim=(120, 120, 148, 255), light=(248, 247, 251, 255))
    pocks(t)
    north = block(t, 352, 160, 1152, 208) | block(t, 576, 176, 928, 224)
    hill = block(t, *HILL)
    paint(t, t.drawing(("box", OBSERVATORY[0] - 16, OBSERVATORY[1] - 6, OBSERVATORY[0] + 15, HILL[3] - FACE - 2)), path_tile(), rim=(120, 120, 148, 255), light=(248, 247, 251, 255))
    lip = np.zeros_like(hill)
    x0, y0, x1, y1 = HILL
    lip[y0:y1, x0:x0 + 10] = lip[y0:y1, x1 - 10:x1] = lip[y0:y0 + 12, x0:x1] = lip[y1 - FACE - 4:y1, x0:x1] = True
    t.where["cliffs"] = north | lip
    stairs(t, OBSERVATORY[0], HILL[3] - STAIRS.height + 6)
    stars_in_the_sea(t, sea)
    launch_site(t)
    dishes(t)
    middle(t)
    lookout(t)
    moon_garden(t)
    homes(t)
    craters(t)
    training(t)
    ways_out(t)
    gateway(t)
    below(t)
    for at in LAMPS:
        lamp(t, *at)
    for at in BENCHES:
        t.thing(drawn("200_lamps", 18, 28), *at, depth=8)
    walls(t, sea)
    marks(t)
    t.phone = {"land": land, "path": street | way | trails, "pad": pad, "cliff": north | t.where["face"], "hill": hill, "garden": garden & ~way, "pool": t.where["pool"], "low": t.where["low"], "sand": t.where["sand"], "green": t.where["green"]}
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
