"""The EX League's space area: a pale bow of moon ground over the plaza, with the sky at its top and a sea so dark that the stars
are in it on both sides. The rocket stands in the north-west, the space centre in the middle, the observatory on its rock in the
north-east with a crater garden below it. In the west the dust turns into red sand, in the east into grass and pines.
"""
import math
import os

import numpy as np
from PIL import ImageDraw

import rocks
import town_kit
from city_kit import City, curve, drawn, lit_windows, noise, picture_of, shift, slabs
from drawn import things
from halls import MATS, Hall
from map_ex_hub import INK, blob, ellipse, lantern, paint
from map_goldridge import cover, night_glow
from room_kit import PROJECT, Image, carpet
from rooms_ex import floor_of
from town_kit import SHADOW, ramp, recolour, soften

W, H = 2112, 1504
HORIZON = 176
COASTS = ([(0, HORIZON), (560, HORIZON), (520, 220), (400, 256), (270, 290), (180, 360), (130, 480), (104, 640), (90, 800), (80, 960), (100, 1120), (84, 1280), (110, 1400), (90, H), (0, H)],
          [(W, HORIZON), (1640, HORIZON), (1690, 226), (1800, 256), (1900, 300), (1966, 380), (2000, 520), (2034, 680), (2046, 840), (2054, 1000), (2036, 1160), (2056, 1300), (2024, 1420), (2040, H), (W, H)])
MID = W // 2
BUMP = (MID, H + 260, 640, 500)       # the rocks round the plaza, which lies further down
WEST_WAY, EAST_WAY = 300, 1810
GATE = (MID, 1336)
CENTRE = (MID, 640)
ROCKET = (350, 590)
OFFICE = (724, 500)
OBSERVATORY = (1560, 400)
PLANETARIUM = (1850, 492)


def in_garden(x, y):
    return round(1480 + (x - 1478) * 0.86), round(664 + (y - 828) * 0.86)


GARDEN = [in_garden(*at) for at in ((1478, 1004), (1512, 892), (1628, 838), (1784, 862), (1916, 828), (2008, 916), (1996, 1060), (1912, 1146), (1846, 1218), (1712, 1244), (1584, 1196), (1490, 1112))]
GARDEN_WAY = [in_garden(*at) for at in ((1440, 1030), (1560, 1034), (1632, 960), (1770, 950), (1856, 1020), (1826, 1100), (1740, 1150), (1730, 1330))]
POOL = in_garden(1910, 936) + (54, 34)
BIG_CRYSTAL = in_garden(1704, 1086)
SCONE = (1630, 1296)
PATH = 74
PICTURES = "Image_Assets/Map_Objects"
FAR_HILLS, NEAR_HILLS = (92, 88, 128), (134, 130, 160)
MOON = ramp((0, (44, 42, 62)), (60, (74, 72, 98)), (105, (112, 109, 136)), (150, (152, 149, 172)), (195, (192, 190, 208)), (255, (232, 231, 242)))
PALE = lambda c: tuple(0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2] + k for k in (4, 4, 10))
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
def regolith(t, land):
    """Moon ground: flat, in three close greys, whiter towards the water."""
    from map_southern_island import away
    grain = noise(t, 46, 4) + noise(t, 18, 5) * 0.5
    px = np.array(t.ground)
    small = np.asarray(picture_of(~land).resize((t.w // 4, t.h // 4), Image.BOX)) > 127
    small[:HORIZON // 4 + 2] = False
    far = np.asarray(Image.fromarray(away(small, 40).astype(np.float32)).resize((t.w, t.h), Image.BICUBIC)) * 4
    px[land] = (182, 179, 199, 255)
    px[land & (grain > 0.42)] = (190, 187, 206, 255)
    px[land & (grain < -0.42)] = (173, 170, 191, 255)
    edge = far + noise(t, 15, 9) * 7 + noise(t, 40, 6) * 12
    for reach, colour in ((92, (200, 198, 215)), (66, (216, 215, 229)), (40, (234, 234, 244))):
        px[land & (edge < reach)] = colour + (255,)
    px[land & (edge < 9)] = (206, 212, 236, 255)
    px[rocks.edge_of(land)] = (150, 160, 206, 255)
    t.ground = Image.fromarray(px)
    t.white = land & (edge < 40)


def specks(t, where):
    """Pebbles and pocks, in loose groups, never on a path."""
    d = ImageDraw.Draw(t.ground)
    rng = t.rng
    light, body, dark, shade = (214, 212, 228, 255), (152, 149, 172, 255), (128, 125, 150, 255), (160, 157, 180, 255)
    for _ in range(300):
        cx, cy = rng.randrange(20, t.w - 20), rng.randrange(HORIZON + 40, t.h - 20)
        for _ in range(rng.randint(1, 4)):
            x, y = cx + rng.randint(-26, 26), cy + rng.randint(-18, 18)
            if not (12 < x < t.w - 12 and 12 < y < t.h - 12) or not where[y - 8:y + 8, x - 10:x + 10].all():
                continue
            kind = rng.random()
            if kind < 0.5:
                d.rectangle((x, y, x + 2, y + 1), fill=body)
                d.point((x, y), fill=light)
                d.line((x, y + 2, x + 3, y + 2), fill=shade)
            elif kind < 0.8:
                d.ellipse((x - 2, y - 1, x + 4, y + 4), fill=shade)
                d.ellipse((x - 3, y - 2, x + 3, y + 2), fill=body, outline=dark)
                d.line((x - 1, y - 1, x + 1, y - 1), fill=light)
            else:
                w = rng.choice((5, 7, 9))
                d.ellipse((x - w, y - w * 0.6, x + w, y + w * 0.6), fill=shade, outline=body)
                d.arc((x - w, y - w * 0.6, x + w, y + w * 0.6), 180, 360, fill=dark)
                d.arc((x - w, y - w * 0.6 + 1, x + w, y + w * 0.6 + 1), 10, 170, fill=light)


def path_tile():
    """The League's paving in the white of this place."""
    im = Image.new("RGBA", (32, 32), (228, 226, 232, 255))
    d = ImageDraw.Draw(im)
    for y in (0, 16):
        off = 0 if y == 0 else 8
        for x in range(-16, 32, 16):
            d.rectangle((x + off, y, x + off + 15, y + 15), fill=(234, 232, 236, 255) if (x // 16 + y // 16) % 2 else (225, 223, 230, 255))
            d.line((x + off, y + 15, x + off + 15, y + 15), fill=(202, 199, 212, 255))
            d.line((x + off + 15, y, x + off + 15, y + 15), fill=(212, 209, 220, 255))
    return im


def high_rock(t, top, tall):
    """High ground of the moon's own grey rock. Gives back its face."""
    face = rocks.raise_rock(t, top, tall)
    px = np.array(t.ground)
    grey = np.array(recolour(t.ground, MOON))
    ours = top | face
    px[ours] = grey[ours]
    t.ground = Image.fromarray(px)
    return face


def ridge(x, k):
    if k == 0:
        return 34 + 15 * math.sin(x / 97 + 1) + 9 * math.sin(x / 41) + 4 * math.sin(x / 13)
    return 14 + 12 * math.sin(x / 143 + 2.6) + 7 * math.sin(x / 59 + 1) + 2 * math.sin(x / 17)


def sky(t):
    """Nearly night all day: stars, a ringed planet, and the hills at the back."""
    px = np.array(t.ground)
    stops = ((0, (20, 20, 62)), (70, (34, 32, 92)), (130, (58, 48, 126)), (176, (98, 72, 158)), (HORIZON, (158, 112, 186)))
    ys, xs = np.indices((HORIZON, t.w))
    step = np.clip((ys + ((xs + ys) % 2) * 5) // 11 * 11, 0, HORIZON)
    for i in range(3):
        px[:HORIZON, :, i] = np.interp(step, [s[0] for s in stops], [s[1][i] for s in stops])
    px[:HORIZON, :, 3] = 255
    mist = (noise(t, 60, 21) + noise(t, 22, 22) * 0.6)[:HORIZON]
    band = np.abs(ys - (60 + 40 * np.sin(xs / 420))) < 46
    for cut, add in ((0.25, 9), (0.62, 10)):
        px[:HORIZON][band & (mist > cut)] += np.array((add, add - 3, add + 6, 0), dtype=np.uint8)
    t.ground = Image.fromarray(px)
    moon = Image.new("L", (400, 100), 0)
    ImageDraw.Draw(moon).ellipse((330, 40, 382, 92), fill=255)
    ImageDraw.Draw(moon).ellipse((346, 34, 396, 84), fill=0)
    for im in (t.ground, t.glow_ground):
        d = ImageDraw.Draw(im)
        t.rng.seed(77)
        for _ in range(430):
            x, y = t.rng.randrange(t.w), int(t.rng.random() ** 1.4 * (HORIZON - 20))
            c = t.rng.choice(((255, 255, 255, 255), (206, 214, 255, 255), (255, 236, 200, 255), (170, 170, 226, 255)))
            big = t.rng.random()
            d.point((x, y), fill=c)
            if big > 0.86:
                d.line((x - 1, y, x + 1, y), fill=c)
                d.line((x, y - 1, x, y + 1), fill=c)
            elif big > 0.7:
                d.rectangle((x, y, x + 1, y + 1), fill=c)
        planet(d, 1330, 70)
        im.paste((246, 240, 222, 255), (0, 0), moon)
    d = ImageDraw.Draw(t.ground)
    for k, colour, base, start, stop in ((0, FAR_HILLS, HORIZON + 6, 548, 1650), (1, NEAR_HILLS, HORIZON + 30, 528, 1676)):
        line = [(x, base - ridge(x, k) * min(1.0, (x - start) / 90 + 0.2, (stop - x) / 90 + 0.2)) for x in range(start, stop + 1, 4)]
        d.polygon(line + [(stop, base + 1), (start, base + 1)], fill=colour + (255,))
        d.line(line, fill=tuple(c + 26 for c in colour) + (255,), width=2)
        d.line([(x, y - 2) for x, y in line], fill=(44, 40, 74, 255))
        for i in range(13):
            x = start + 60 + i * 76 + t.rng.randint(-20, 20)
            y = base - ridge(x, k) * 0.45
            w = t.rng.choice((8, 11, 15))
            d.ellipse((x - w, y - w * 0.32, x + w, y + w * 0.32), fill=tuple(c - 14 for c in colour) + (255,))
            d.arc((x - w, y - w * 0.32 + 1, x + w, y + w * 0.32 + 1), 0, 180, fill=tuple(c + 18 for c in colour) + (255,))
    d.line((528, HORIZON + 30, 1676, HORIZON + 30), fill=(112, 108, 138, 255))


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
def lamp(t, x, base):
    """White globe lamps, one kind everywhere."""
    im = drawn("200_lamps", 1, 17)
    px = np.asarray(im).astype(int)
    glow = np.zeros(px.shape, dtype=np.uint8)
    glow[(px[:, :, 3] > 200) & (px[:, :, 0] > 200) & (px[:, :, 0] > px[:, :, 2] + 26)] = (255, 240, 184, 255)
    t.build(im, x, base, depth=9, inset=4, glow=Image.fromarray(glow))
    t.take(x - 11, base - 14, x + 11, base + 4)
    t.light(x, base - im.height + 14, 2.5, 0.66)


def green_glow(im):
    """What is green on a crystal or a mushroom shines in its own colour."""
    px = np.asarray(im).astype(int)
    out = np.zeros(px.shape, dtype=np.uint8)
    on = (px[:, :, 3] > 200) & (px[:, :, 1] > px[:, :, 0] + 34) & (px[:, :, 1] > px[:, :, 2] + 20) & (px[:, :, 1] > 120)
    out[on] = px[on]
    return Image.fromarray(out)


def crystal(t, n, wide, x, base, reach=1.6):
    im = drawn("76_moon_ground", n, wide)
    t.thing(im, x, base, depth=round(im.height * 0.36), glow=green_glow(im))
    t.light(x, base - im.height * 0.45, reach, 0.5)


def lit(t, sheet, n, wide, x, base, night="", target=None, depth=None, size=(30, 14), glass=""):
    """A white building; its panes are green by day and yellow at night. `glass`: the sheet that shows which ones."""
    im = drawn(sheet, n, wide, colours=40)
    glow = night_glow(sheet, night, n, im.size) if night else panes(im)
    t.ground.alpha_composite(Image.new("RGBA", (im.width, 9), SHADOW), (round(x - im.width / 2) + 5, base - 5))
    t.build(im, x, base, depth=depth or round(im.height * 0.62), inset=3, glow=glow)
    t.take(x - im.width / 2 - 6, base - im.height - 2, x + im.width / 2 + 6, base + 8)
    if target:
        t.door(target, x, base - 6, "below", size)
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


def rock(t, n, wide, x, base):
    im = drawn("76_moon_ground", n, wide)
    t.ground.alpha_composite(Image.new("RGBA", (im.width - 4, 5), SHADOW), (round(x - im.width / 2) + 4, base - 3))
    t.thing(im, x, base, depth=max(9, round(im.height * 0.6)))


def ring_of_rocks(t, mask, gaps):
    """Boulders shoulder to shoulder round a shape, but for its gaps (boxes)."""
    ys, xs = np.nonzero(rocks.edge_of(mask))
    cx, cy = xs.mean(), ys.mean()
    spots, last = [], None
    for i in np.argsort(np.arctan2(ys - cy, xs - cx)):
        x, y = int(xs[i]), int(ys[i])
        if any(x0 < x < x1 and y0 < y < y1 for x0, y0, x1, y1 in gaps):
            last = None
            continue
        if last is None or (x - last[0]) ** 2 + ((y - last[1]) * 1.25) ** 2 > 32 ** 2:
            spots.append((x, y))
            last = (x, y)
    for x, y in sorted(spots, key=lambda s: s[1]):
        n, wide = t.rng.choice(((4, 48), (4, 44), (5, 42), (5, 38)))
        im = drawn("76_moon_ground", n, wide)
        t.ground.alpha_composite(Image.new("RGBA", (im.width - 6, 6), SHADOW), (round(x - im.width / 2) + 5, y + 9))
        t.thing(im, x, y + 13, depth=max(12, round(im.height * 0.7)), inset=2)


def solar(t, x, base):
    t.thing(drawn("77_space_base", 8, 92), x, base, depth=26)


def flower_bed(t, *spots):
    for n, x, y in spots:
        t.ground.alpha_composite(drawn("93_flowers", n, 26), (x - 13, y - 9))


# -- the map -----------------------------------------------------------------------------------------------
def oct_line(*points):
    return ("line", list(points), PATH)


def space():
    t = Space("EX_Space", W // 16, H // 16, seed=8)
    t.spawn = (GATE[0], GATE[1] + 60)
    t.start()
    t.open = []
    ys, xs = np.indices((H, W))
    sea = picture_of(t.drawing(*(("shape", coast) for coast in COASTS)))
    from map_silver_lake import rough
    sea = rough(sea, noise(t, 30, 3), 7, 0.24)
    sea[:HORIZON] = False
    sea[HORIZON:HORIZON + 34, :524] = True
    sea[HORIZON:HORIZON + 34, 1680:] = True
    land = ~sea & (ys >= HORIZON)
    t.where.update(land=land)
    from map_southern_island import sea as water
    water(t)
    regolith(t, land)
    sky(t)
    # rocks close the south; the ways out go through them
    wander = noise(t, 60, 12) * 14 + noise(t, 24, 13) * 6
    x, y, rx, ry = BUMP
    away = 1 - np.sqrt(((xs - x) / rx) ** 2 + ((ys - y) / ry) ** 2) + wander / 500      # above 0 inside, 1 in its middle
    foot = (ys > H - 74 + wander) & ((xs < WEST_WAY - 70) | (xs > EAST_WAY + 70) | (np.abs(xs - MID) < 760))
    gaps = (np.abs(xs - MID) < 98 + wander * 0.4) | (np.abs(xs - WEST_WAY) < 70) | (np.abs(xs - EAST_WAY) < 70)
    rim = land & ((away > 0) | foot) & ~gaps
    hill = blob(t, OBSERVATORY[0], OBSERVATORY[1] - 36, 206, 100, 9) & (ys > 256)
    garden = rocks.rough_shape(t, GARDEN, 0.2, 9, 6)
    pad = t.drawing(("shape", [(198, 374), (250, 322), (580, 322), (632, 374), (632, 636), (590, 678), (250, 678), (198, 626)]))
    street = t.drawing(
        oct_line((MID, H), (MID, 700)),
        oct_line((MID, 740), (420, 740), (WEST_WAY, 860), (WEST_WAY, H)),
        oct_line((530, 640), (530, 740)),
        oct_line((OFFICE[0], OFFICE[1]), (OFFICE[0], 740)),
        oct_line((WEST_WAY, 1000), (1400, 1000), (1500, 1100), (EAST_WAY, 1100), (EAST_WAY, H)),
        oct_line((MID, 740), (1340, 740), (1432, 832), (1500, 832)),
        oct_line((1380, 760), (1380, 660), (1440, 600), (1850, 600), (1850, 500)),
        oct_line((OBSERVATORY[0], 600), (OBSERVATORY[0], 530)),
        ("line", [(WEST_WAY, 1236), (690, 1236), (870, 1056), (870, 1000)], 56),
        oct_line((1850, 600), (1910, 600), (1980, 670), (1980, 1030), (1910, 1100), (EAST_WAY, 1100)),
        *(("line", [(x, 910), (x, 980)], 40) for x in (390, 530, 674, 814, 936, 1230, 1345)),
        ("shape", [(910, 694), (938, 666), (1174, 666), (1202, 694), (1202, 798), (1174, 826), (938, 826), (910, 798)]),
        ("shape", [(948, 1108), (980, 1076), (1132, 1076), (1164, 1108), (1164, 1202), (1132, 1234), (980, 1234), (948, 1202)]))
    street &= land & ~garden & ~pad
    plain = land & ~rim & ~hill & ~garden & ~pad & ~street
    borders(t, land)
    specks(t, plain & ~t.white & (ys < 1240))
    t.busy |= street | pad
    paint(t, pad, soften(slabs(t.rng), 0.8), rim=(92, 90, 112, 255), light=(214, 212, 224, 255))
    garden_floor(t, garden)
    paint(t, street | t.where["way"], path_tile(), rim=(108, 110, 138, 255), light=(250, 249, 252, 255))
    faces = high_rock(t, hill, 44)
    paint(t, t.drawing(("line", [OBSERVATORY, (OBSERVATORY[0], OBSERVATORY[1] + 106)], 44)) & hill, path_tile(), rim=(120, 117, 142, 255), light=(250, 249, 252, 255))
    t.open.append(steps(t, OBSERVATORY[0], OBSERVATORY[1] + 158))
    t.where.update(rim=rim, hill=hill, garden=garden, pad=pad, street=street, faces=faces)
    stars_in_the_sea(t, sea)
    launch_site(t)
    middle(t)
    dishes(t)
    domes(t)
    lookout(t)
    moon_garden(t)
    craters(t)
    training(t)
    gateway(t)
    lamps(t)
    edges(t, rim)
    crossings(t)
    walls(t, sea)
    marks(t)
    t.phone = {"land": land, "path": street | t.where["way"], "pad": pad, "rim": rim, "hill": hill, "garden": garden, "white": t.white, "sand": t.where["sand"], "green": t.where["green"]}
    return t


def borders(t, land):
    """Towards the neighbours the dust turns into the desert's red sand, and into the camp's grass."""
    ys, xs = np.indices((H, W))
    ragged = noise(t, 44, 31) * 34 + noise(t, 15, 32) * 14
    px = np.array(t.ground)
    west, east = land & (xs < MID), land & (xs > MID)
    ragged = ragged - np.maximum(0, xs - 520) * 0.8 * (xs < MID) - np.maximum(0, 1600 - xs) * 0.8 * (xs > MID)
    for low, colour in ((1236, (204, 186, 184)), (1280, (226, 184, 154)), (1326, (247, 190, 138))):
        px[west & (ys + ragged > low)] = colour + (255,)
    px[west & (ys > 1340) & (noise(t, 30, 33) > 0.6) & (ys + ragged > 1340)] = (238, 174, 122, 255)
    green = east & (ys + ragged > 1296)
    px[east & (ys + ragged > 1250) & ~green] = (176, 188, 182, 255)
    t.ground = Image.fromarray(px)
    t.fill("grass", 0, 0, t.w, t.h, picture_of(green))
    px = np.array(t.ground)
    px[rocks.edge_of(green)] = (104, 148, 104, 255)
    t.ground = Image.fromarray(px)
    t.where.update(sand=west & (ys + ragged > 1326), green=green)


def steps(t, cx, foot):
    im = recolour(drawn(rocks.CLIFFS, 13, 104), MOON)
    x, y = round(cx - im.width / 2), foot - im.height
    t.ground.alpha_composite(im, (x, y))
    side = round(im.width * 0.24)
    for sx in (x, x + im.width - side):
        t.solid(sx, y + 6, side, im.height - 10)
    t.take(x - 6, y - 10, x + im.width + 6, foot + 10)
    return x + side, y - 32, x + im.width - side, foot + 12


def garden_floor(t, garden):
    """The bottom of the crater: blue grass, a pale path through it and a pool with the sky in it."""
    t.fill("moss", 0, 0, t.w, t.h, picture_of(garden))
    px = np.array(t.ground)
    px[garden & ~shift(garden, 0, 12)] = (46, 74, 104, 255)
    t.ground = Image.fromarray(px)
    way = t.drawing(("line", curve(GARDEN_WAY), 58))
    way &= garden | t.drawing(("box", *in_garden(1440, 980), *in_garden(1540, 1090)), ("box", *in_garden(1680, 1200), *in_garden(1780, 1330)))
    pool = blob(t, *POOL, 11)
    t.fill("tarn", 0, 0, t.w, t.h, picture_of(pool))
    px = np.array(t.ground)
    px[pool & ~shift(pool, 0, 5)] = (26, 28, 84, 255)
    for k in range(1, 5):
        px[(shift(pool, k, 0) | shift(pool, -k, 0) | shift(pool, 0, k) | shift(pool, 0, -k)) & ~pool & (px[:, :, 0] != 232)] = (232, 230, 240, 255) if k > 1 else (74, 72, 104, 255)
    t.ground = Image.fromarray(px)
    t.where.update(way=way, pool=pool)
    t.busy |= way | pool


def launch_site(t):
    x, base = ROCKET
    d = ImageDraw.Draw(t.ground)
    d.ellipse((x - 92, base - 44, x + 92, base + 30), fill=(140, 138, 158, 255), outline=(82, 80, 102, 255), width=2)
    d.ellipse((x - 80, base - 37, x + 80, base + 23), outline=(236, 196, 84, 255), width=4)
    d.ellipse((x - 64, base - 28, x + 64, base + 14), fill=(112, 110, 132, 255), outline=(82, 80, 102, 255), width=2)
    rocket = drawn("79_rocket_site", 1, 150, colours=40)
    rocket.save(os.path.join(PROJECT, PICTURES, "EX_Space_Rocket.png"), optimize=True)
    puff = Image.new("RGBA", (16, 16))
    d = ImageDraw.Draw(puff)
    d.ellipse((0, 0, 15, 15), fill=(214, 212, 226, 255))
    d.ellipse((1, 0, 13, 11), fill=(255, 255, 255, 255))
    puff.save(os.path.join(PROJECT, PICTURES, "EX_Space_Puff.png"), optimize=True)
    t.images.append(("Rocket", "res://%s/EX_Space_Rocket.png" % PICTURES, x, base - rocket.height / 2, 1, 9))
    t.solid(x - 78, base - 78, 156, 84)
    t.take(x - 96, base - rocket.height, x + 96, base + 34)
    tower = drawn("79_rocket_site", 2, 206, colours=40)
    tx = x + 176
    t.ground.alpha_composite(Image.new("RGBA", (96, 8), SHADOW), (tx - 2, base - 24))
    t.build(tower, tx, base - 18, depth=40, solid=False)
    t.solid(tx - 6, base - 58, 106, 34)
    t.take(tx - 104, base - 18 - tower.height, tx + 106, base - 8)
    t.thing(drawn("79_rocket_site", 6, 100), x - 88, base + 78, depth=26)
    t.light(x, base - 40, 4.2, 0.85)
    t.light(x, base - 190, 3.4, 0.6)
    u, v = OFFICE
    lit(t, "79_rocket_site", 5, 176, u, v)
    t.read("Launch_Office", "A window for launches. It's shut. There's a note. \"BACK IN 10, 9, 8, 7...\"", u, v - 4, 80)
    t.thing(drawn("79_rocket_site", 3, 116), x - 92, base - 136, depth=52)
    t.read("Tanks", "Two huge tanks. One says \"FUEL\". The other one says \"TEA\". They're the same size.", x - 92, base - 140, 90)
    bench = drawn("200_lamps", 18, 46)
    for bx in (232, 290, 348):
        t.thing(bench, bx, 706, depth=10)


DISHES = ((912, 396), (MID, 372), (1200, 396))
DISH = (88, 122)


def dishes(t):
    """Three big ears that turn. They are put in by Living_Maps/EX_Space.json; here is only the ground they stand on."""
    frames = [drawn("131_frames_dish", n, round(im.width * 76 / 336)) for n, im in enumerate(things("131_frames_dish"), 1)]
    strip = Image.new("RGBA", (DISH[0] * len(frames), DISH[1]))
    for i, im in enumerate(frames):
        foot = np.nonzero(np.asarray(im)[-8, :, 3])[0]
        strip.alpha_composite(im, (round(i * DISH[0] + DISH[0] / 2 - (foot[0] + foot[-1]) / 2), DISH[1] - im.height))
    strip.save(os.path.join(PROJECT, PICTURES, "Living", "EX_Space_Dish.png"), optimize=True)
    for x, base in DISHES:
        t.ground.alpha_composite(Image.new("RGBA", (80, 8), SHADOW), (x - 38, base - 5))
        t.solid(x - 38, base - 62, 76, 62)
        t.take(x - 44, base - DISH[1], x + 44, base + 6)
    t.read("Dishes", "Three dishes, listening to space. So far they've got the shipping forecast, and somebody called Geoffrey.", DISHES[1][0], DISHES[1][1] - 2, 90)


STALL = (1272, 676)
SUNBED = (196, 1040)


def middle(t):
    x, base = CENTRE
    lit(t, "21_space", 1, 276, x, base, "106_night_space", target="EX_Space_Centre", size=(34, 14))
    for side in (-1, 1):
        t.thing(drawn("77_space_base", 11, 40), x + side * 146, 694, depth=9)
    stall = drawn("278_ex_stalls", 1, 74)
    t.thing(stall, *STALL, depth=36, glow=night_glow("278_ex_stalls", "298_night_ex_stalls", 1, stall.size))
    t.read("Toffee_Apples", "Toffee apples. \"LITTLE RED PLANETS ON A STICK\", it says. One's got a bite out of it. \"DISCOVERED\", it says.", STALL[0], STALL[1] - 2, 60)
    x, base = SUNBED
    t.thing(drawn("49_beach", 3, 46), x - 18, base, depth=10)
    t.thing(drawn("49_beach", 5, 28), x + 20, base + 6, depth=30)
    t.read("Moonbathing", "A sunbed and a parasol. A note says \"BACK SOON. DON'T MOVE THE MOON.\"", x + 4, base + 4, 80)


HOUSES = 920


def domes(t):
    """Where the people who work here live: a house and domes on one long corridor, and two more across the road."""
    y = HOUSES
    tube, dome = drawn("77_space_base", 5, 84), 108
    for x in (458, 602, 746, 878):
        t.thing(tube, x, y - 14, depth=30)
    for n, x in ((3, 390), (3, 814), (4, 936), (4, 1230), (3, 1345)):
        lit(t, "77_space_base", n, dome, x, y, depth=70)
    t.thing(drawn("77_space_base", 7, 98), 674, y, depth=56)
    lit(t, "77_space_base", 1, 172, 530, y + 4)
    t.read("Airlock", "An airlock. It's got two doors, so the space can't get in. The cat got in.", 674, y - 4, 70)
    for x, base in ((432, 1118), (532, 1118), (432, 1182), (532, 1182)):
        solar(t, x, base)
    t.read("Solar_Panels", "Solar panels. It's nearly night here all day. They're doing their best.", 482, 1182, 150)
    t.thing(drawn("79_rocket_site", 4, 108), 660, 1150, depth=60)
    t.thing(drawn("77_space_base", 9, 48), 752, 1096, depth=34)


def lookout(t):
    x, base = OBSERVATORY
    lit(t, "21_space", 4, 150, x, base + 4, "106_night_space")
    t.read("Observatory", "The biggest telescope for miles. It's pointed at the hotel. \"They've got toast,\" says a note.", x, base, 90)
    crystal(t, 7, 38, x - 132, base + 14)
    rock(t, 4, 60, x + 134, base - 4)
    x, base = PLANETARIUM
    house = drawn("135_frames_machine", 1, 132)
    t.ground.alpha_composite(Image.new("RGBA", (120, 9), SHADOW), (x - 56, base - 6))
    t.build(house, x, base, depth=80, inset=4, glow=lit_windows(house, t.rng, 0.8))
    t.take(x - 70, base - house.height, x + 70, base + 8)
    t.light(x, base - 20, 2.2, 0.6)
    t.read("Planetarium", "A planetarium. You go indoors, in the dark, and look at a picture of outside.", x, base - 4, 70)


def moon_garden(t):
    g = in_garden
    ring_of_rocks(t, t.where["garden"], ((*g(1400, 976), *g(1540, 1090)), (*g(1668, 1180), *g(1794, 1330))))
    crystal(t, 6, 96, *BIG_CRYSTAL, 3.4)
    for n, wide, x, y in ((7, 38, 1560, 930), (8, 26, 1592, 950), (7, 36, 1930, 1084), (8, 26, 1896, 1112), (8, 26, 1640, 1190)):
        crystal(t, n, wide, *g(x, y))
    for n, wide, x, y in ((5, 32, 1846, 922), (9, 36, 1814, 912), (5, 28, 1562, 1130), (9, 32, 1592, 1152), (5, 30, 1966, 990)):
        im, lit_up = drawn("258b", n, wide), drawn("259b", n, wide)
        x, y = g(x, y)
        t.thing(im, x, y, depth=12, glow=lit_up)
        t.light(x, y - 14, 1.2, 0.45)
    for x, y in ((1690, 914), (1752, 912)):
        t.plant("silver_round", *g(x, y))
    flower_bed(t, *((n, *g(x, y)) for n, x, y in ((5, 1540, 978), (10, 1576, 986), (5, 1620, 902), (10, 1884, 1000), (5, 1918, 1014), (5, 1540, 1096), (10, 1624, 1126), (5, 1790, 1186), (10, 1824, 1170), (10, 1756, 1040), (5, 1784, 1060))))
    t.read("Crystal", "A big green crystal. It hums, very quietly. It's the theme from a programme about cooking.", *BIG_CRYSTAL, 90)
    t.read("Pool", "The pool's full of stars. Somebody's thrown a coin in, for luck. Somebody else has thrown in a sock.", POOL[0], POOL[1] + 30, 90)


def craters(t):
    """The field where things come down: the meteorite, an old crater that still glows, and small ones between them."""
    x, base = SCONE
    t.thing(drawn("76_moon_ground", 12, 168), x, base, depth=92)
    t.read("Meteorite", "A meteorite. It's round, it's grey, and it's got holes in where the raisins were.", x, base - 2, 110)
    old = drawn("21_space", 3, 146)
    t.thing(old, 1400, 1196, depth=82, glow=green_glow(old))
    t.light(1400, 1146, 1.7, 0.5)
    for n, wide, u, v in ((2, 88, 1268, 1130), (3, 66, 1706, 1184), (3, 60, 1500, 1256)):
        crater = drawn("76_moon_ground", n, wide)
        t.thing(crater, u, v, depth=round(crater.height * 0.74))


def training(t):
    """Where astronauts practise."""
    for n, wide, x, base, depth in ((5, 76, 386, 1376, 18), (2, 84, 478, 1370, 14), (4, 70, 566, 1338, 14)):
        t.thing(drawn("196_playground", n, wide), x, base, depth=depth)
    t.read("Training", "The astronauts' training ground. Swings for floating, a climbing frame for ladders. The see-saw's just for fun.", 440, 1374, 130)


def gateway(t):
    x, base = GATE
    gate = drawn("18_gates", 3, 148)
    x0, y0, low = round(x - gate.width / 2), base - gate.height, round(gate.height * 0.62)
    glow = night_glow("18_gates", "105_night_gates", 3, gate.size)
    t.ground.alpha_composite(gate.crop((0, low, gate.width, gate.height)), (x0, y0 + low))
    t.over.alpha_composite(gate.crop((0, 0, gate.width, low)), (x0, y0))
    t.glow_ground.alpha_composite(glow.crop((0, low, gate.width, gate.height)), (x0, y0 + low))
    t.glow_over.alpha_composite(glow.crop((0, 0, gate.width, low)), (x0, y0))
    for side in (-1, 1):
        t.solid(x + side * 56 - 19, base - 44, 38, 40)
    t.take(x - 90, base - gate.height - 4, x + 90, base + 60)
    t.door("EX_Hub", x, H - 14, "above", (100, 16))
    t.open.append((x - 36, base - 60, x + 36, H))


def crossings(t):
    """The ways into the desert and the camp, each with a little of what is on the other side."""
    for target, x in (("EX_Desert", WEST_WAY), ("EX_Camp", EAST_WAY)):
        t.door(target, x, H - 14, "above", (100, 16))
        t.open.append((x - 36, H - 90, x + 36, H))
    for n, wide, x, base in ((1, 34, 214, 1336), (11, 44, 184, 1356), (2, 26, 232, 1366), (7, 30, 150, 1330)):
        im = drawn("67_desert_nature", n, wide)
        t.thing(im, x, base, depth=max(9, round(im.height * 0.4)))
    for name, x, base in (("pine_slim", 1882, 1326), ("pine", 1924, 1356), ("pine_slim", 1972, 1316)):
        t.plant(name, x, base)
    flower_bed(t, (10, 1868, 1360), (5, 1900, 1380))
    for row, base in enumerate(range(WOOD_TOP, H + 40, 30)):
        for x in range(WOOD[0] + row % 2 * 22, WOOD[1], 44):
            if t.where["rim"][min(H - 1, base - 8), x] and abs(x - EAST_WAY) > 58:
                t.tree(t.rng.choice(("pine", "pine_broad", "pine_tall", "pine_wide")), x, base, solid=False)


WOOD, WOOD_TOP = (1600, 2050), 1440


LAMPS = ((948, 1066), (1164, 1066), (948, 1256), (1164, 1256), (1010, 880), (1102, 880), (1210, 850), (902, 850), (680, 590), (768, 640), (484, 700), (604, 700), (344, 830), (252, 900), (254, 1060), (346, 1070), (254, 1220), (350, 1290),
         (600, 1056), (780, 1280), (560, 1292), (1300, 1056), (1440, 1010), (1536, 1156), (1760, 1156), (1760, 1050), (1866, 1160), (1426, 730), (1330, 650), (1500, 650), (1606, 650), (1512, 566), (1608, 566), (1760, 566), (1900, 560),
         (1944, 800), (1944, 960), (1490, 420), (1444, 880), (1250, 1210), (1350, 1290))


def lamps(t):
    for x, base in LAMPS:
        if t.free(x - 8, base - 8, x + 8, base):
            lamp(t, x, base)


SAND_STONE = ramp((0, (72, 30, 36)), (60, (120, 48, 44)), (105, (166, 74, 54)), (150, (204, 106, 70)), (195, (232, 146, 96)), (255, (252, 196, 142)))


def edges(t, rim):
    """The wall of rocks round the plaza: boulders, darker the further back, red ones where the desert begins."""
    for x, y in ((620, 268), (1320, 262)):
        for n, wide, dx, dy in ((4, 60, 0, 0), (5, 38, 42, 10), (5, 28, -26, 14)):
            rock(t, n, wide, x + dx, y + dy)
    ys, xs = np.nonzero(rocks.edge_of(rim))
    front = []
    for i in np.argsort(ys, kind="stable"):
        x, y = int(xs[i]), int(ys[i])
        if y < H - 4 and all((x - u) ** 2 + ((y - v) * 1.4) ** 2 > 46 ** 2 for u, v in front[-60:]):
            front.append((x, y))
    wall = [(x, y + 24, t.rng.choice(((4, 72), (4, 64), (5, 54))), 1.0) for x, y in front]
    deep = [np.pad(rim, 140, mode="edge")]       # it goes on beyond the picture
    for _ in range(2):
        deep.append(deep[-1] & shift(deep[-1], 40, 0) & shift(deep[-1], -40, 0) & shift(deep[-1], 0, 36))
    deep = [d[140:-140, 140:-140] for d in deep]
    for row, y in enumerate(range(HORIZON + 62, H + 60, 38)):
        for x in range(18 + row % 2 * 32, W + 40, 64):
            u, v = x + t.rng.randint(-8, 8), y + t.rng.randint(-5, 5)
            at = min(H - 1, v), min(W - 1, max(0, u))
            if deep[1][at]:
                wall.append((u, v + 24, (4, t.rng.choice((84, 92))), 0.84 if not deep[2][at] else 0.68))
    for x, y, (n, wide), dim in sorted((b for b in wall if b[0] < WOOD[0]), key=lambda b: b[1]):
        boulder(t, n, wide, x, y, dim, x < 560 + t.rng.randint(-60, 60))


def boulder(t, n, wide, x, y, dim, red):
    im = drawn("76_moon_ground", n, wide)
    if red:
        im = recolour(im, SAND_STONE)
    if dim < 1:
        im = recolour(im, lambda c: (c[0] * dim, c[1] * dim, c[2] * (dim + 0.06)))
    x, y = round(x - im.width / 2), round(y - im.height)
    for on, box, to in ((t.ground, (0, im.height // 3, im.width, im.height), y + im.height // 3), (t.over, (0, 0, im.width, im.height // 3), y)):
        part, u = im.crop(box), x
        x0, y1 = max(0, -u), min(part.height, t.h - to)
        x1 = min(part.width, t.w - u)
        if x1 > x0 and y1 > 0:
            on.alpha_composite(part.crop((x0, 0, x1, y1)), (u + x0, to))
    t.take(x, y, x + im.width, y + im.height)


def walls(t, sea):
    w = t.where
    ys, xs = np.indices((H, W))
    beside = np.min([np.abs(xs - x) for x in (WEST_WAY, MID, EAST_WAY)], axis=0) > 46
    shut = (ys > H - 56) & beside | sea | w["faces"] | (ys < HORIZON + 70) | w["rim"]
    lip = w["hill"] & ~shift(w["hill"], 0, -8)
    side = w["hill"] & (~shift(w["hill"], 9, 0) | ~shift(w["hill"], -9, 0) | ~shift(w["hill"], 0, 9))
    shut |= lip | side
    for x0, y0, x1, y1 in t.open:
        shut[round(y0):round(y1), round(x0):round(x1)] = False
    t.block(picture_of(shut), 8)
    for x in (-10, W - 6):
        t.solid(x, 0, 16, H)


SPOTS = ((470, 706), (790, 566), (822, 566), (854, 566), (886, 566), (950, 722), (1160, 722), (1002, 808), (1110, 808), (460, 958),
         (602, 958), (744, 958), (878, 958), (968, 432), (1144, 432), (966, 1124), (1146, 1124), (966, 1194), (1146, 1194), (1290, 806),
         (1480, 584), (1660, 584), (1790, 540), (1924, 516), (2002, 744), (1960, 900), (1290, 1184), (1320, 1240), (1496, 1180), (1430, 1240),
         (1540, 1230), (1720, 1240), (1740, 1290), (1560, 1330), (430, 1296), (500, 1288), (620, 1284), (690, 1276), (230, 760), (206, 1140), (1890, 1200), (1950, 1240))
MARKS = {"Welcome": (MID, 1280), "Countdown": (530, 716), "Rocket_View": (400, 740), "Plaza": (MID, 760), "Scone_Mark": (1640, 1340), "Coast": (WEST_WAY, 940), "Garden_Mark": in_garden(1730, 1190), "Hill_Mark": (OBSERVATORY[0], 484),
         "Twins_Mark": in_garden(1800, 966), "Tate": in_garden(1690, 952), "Liza": in_garden(1750, 946), "Visitor": in_garden(1838, 1090), "Flags": (884, 716), "Cat": (640, 958), "Tickets": (758, 552), "Telescope": (1606, 422), "Stall": (STALL[0], STALL[1] + 12),
         "Postcards": (1400, 812), "Meteorite_Prof": (1736, 1330),
         "Garden_One": in_garden(1600, 1012), "Garden_Two": in_garden(1770, 1140), "Bedside": (1290, 966)}


def marks(t):
    for i, at in enumerate(SPOTS, 1):
        t.marker("Spot_%d" % i, *at)
    for name, at in MARKS.items():
        t.marker(name, *at)
    t.person("MR.DEBUG", 1940, 420)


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
