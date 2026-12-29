"""Outdoor kit: sea, streets, paving, trees, buildings and street furniture for the maps built here.

Art comes from the game's own sheets and from the tile collections on the Desktop and in Downloads
(credited in Credits.json); anything drawn at twice the size is halved, so a pixel is always a pixel.
Needs numpy.
"""
import os
import random

import numpy as np
from PIL import ImageChops, ImageDraw

from drawn import reduce, things
from room_kit import T, Area, Image, sheet, sign, trim

HOME = os.path.expanduser("~")
CELESTE = "own:Celeste_Harbour"
ASPHALT = (88, 96, 104, 255)
PAINT = (205, 224, 242, 255)
SHADOW = (40, 32, 64, 80)

_files = {}
FILES = {
    "gen5": ("Desktop/GEN5BUILDINGS.png", 2), "gen4": ("Desktop/GEN4.png", 1), "gen5basic": ("Desktop/GEN5BASIC.png", 2),
    "boats": ("Downloads/big_boats_small_boats_ferry_yacht_and_more_by_terriblejared_dmhfmtk-pre.png", 1),
    "bikes": ("Downloads/bicycles.png", 1), "alola": ("Downloads/alola_tile_dump_3_check_description__by_kingtapir_ddjc4y8.png", 1),
    "alola_town": ("Downloads/alola_tile_dump_1_6_revamped__by_kingtapir_de2bmli.png", 1),
    "gen5tiles": ("Desktop/RPG Maker Friendly Tileset 5.0 generation 5 tiles by dirtywiggles on DeviantArt .png", 1),
}
ON_CHECKERS = ("alola_town",)     # sheets whose background is a painted chequerboard

BUILDINGS = {
    "clinic": (400, 121, 495, 259), "blue_cottage": (9, 136, 103, 222), "ivy_block": (118, 146, 229, 297), "farmhouse": (245, 147, 394, 274),
    "blue_house": (23, 236, 100, 339), "townhouse": (353, 274, 447, 415), "flats": (240, 282, 334, 412), "flats_plain": (122, 304, 215, 428),
    "olive_house": (318, 422, 397, 510), "restaurant": (9, 450, 132, 609), "nursery": (154, 520, 268, 631),
    "sandpit": (384, 536, 472, 599), "pergola": (105, 628, 193, 734), "workshop_green": (293, 641, 372, 758),
    "workshop_blue": (204, 643, 287, 756), "station_old": (9, 742, 184, 882), "lantern_shop": (200, 760, 276, 816), "office": (317, 761, 440, 925),
    "office_back": (317, 944, 440, 1102), "hut": (3, 898, 82, 987), "mart": (78, 978, 218, 1150), "station": (218, 1114, 436, 1342),
    "office_dark": (2, 1165, 133, 1334), "arch": (79, 1527, 149, 1579), "club": (316, 1790, 472, 1953), "radio": (101, 1939, 203, 2120),
    "silver_drum": (329, 1969, 424, 2092), "silver_pillar": (257, 1996, 286, 2087), "warehouse": (361, 2101, 484, 2251),
    "cottage_orange": (7, 2126, 99, 2203), "kiosk": (140, 2268, 195, 2343), "lodge": (6, 2271, 121, 2360),
    "bungalow": (33, 2370, 145, 2461), "arena": (1, 2468, 243, 2689), "green_glass": (244, 2649, 336, 2762), "crane": (17, 2701, 290, 2900),
    "round_tower": (168, 2893, 282, 3016), "museum": (331, 2907, 463, 3034), "works": (293, 3037, 407, 3147), "crimson_house": (176, 3041, 257, 3157),
    "harbour_office": (13, 3051, 143, 3188), "pavilion": (8, 3198, 192, 3361), "big_hall": (277, 3360, 477, 3523), "stone_cottage": (16, 6022, 104, 6116),
    "roof_garden": (117, 6025, 205, 6129), "cream_flat": (299, 6203, 390, 6312), "beach_house": (300, 6501, 484, 6627),
    "pool_house": (61, 6523, 272, 6641), "skyscraper": (183, 6666, 253, 6796), "gift_shop": (167, 6972, 315, 7102), "lamp_post": (352, 7130, 371, 7179),
    "fountain": (353, 7195, 488, 7300), "purple_house": (150, 7408, 230, 7524), "lamp": (274, 7671, 315, 7730), "teal_house": (323, 7853, 422, 7971),
    "green_stone": (322, 7990, 421, 8116), "civic_hall": (138, 8060, 268, 8202), "timber_house": (11, 8083, 97, 8193), "cream_tower": (305, 8125, 397, 8237),
    "inn": (12, 8208, 114, 8293), "garage": (123, 8221, 217, 8330), "purple_twin": (122, 8334, 209, 8462), "blue_store": (235, 8354, 322, 8480),
    "purple_store": (361, 8355, 449, 8481), "anchor_house": (14, 8422, 102, 8546), "glasshouse": (16, 8915, 141, 9047), "theatre": (250, 9020, 386, 9160),
    "town_small": (17, 9075, 113, 9204), "cafe": (395, 9168, 487, 9290), "orange_shop": (279, 9184, 369, 9282), "grocer": (143, 9187, 236, 9271),
    "lime_house": (144, 9290, 237, 9408), "bakery": (16, 9330, 106, 9436), "hotel": (237, 9746, 377, 9939),
    "food_hall": (6, 7430, 137, 7530), "roof_pool": (16, 1353, 134, 1512),
}

NEON = ("club",)
SEE_THROUGH = ("crane", "arch", "pergola", "radio")

# Bits of the next picture along that reach into a building's box.
STRAY = {"arena": ((205, 0, 243, 48),), "crane": ((226, 0, 273, 56),), "restaurant": ((0, 150, 40, 159), (84, 150, 123, 159))}

# Street furniture, by tile box on Celeste's sheet.
PROPS = {
    "lamp": (44, 32, 45, 35), "lamp_small": (43, 32.5, 44, 35), "bench": (52, 70, 54, 72), "bench_side": (56, 72, 57, 75),
    "bench_iron": (47, 57, 50, 59), "bench_iron_small": (45, 58, 47, 60), "bench_long": (47, 40, 50, 41), "seat": (48, 37.3, 50, 39),
    "bin": (38, 28, 39, 30), "bin_green": (39, 28, 40, 30), "bin_red": (49, 78.4, 50, 80), "post_ball": (36, 30, 37, 32),
    "pot": (50, 87, 51, 87.9), "box_pink": (51, 84, 52, 85), "box_purple": (51, 85, 52, 86), "box_red": (52, 84, 53, 85),
    "box_teal": (52, 83, 53, 84), "box_orange": (52, 85, 53, 86), "planter": (46, 51, 50, 53), "seedlings": (46, 53.4, 50, 55),
    "planter_empty": (46, 55.4, 50, 57), "flower_box": (55, 17, 56, 19), "hedge_down": (55, 12.5, 57, 17), "hedge_long": (50, 65, 56, 67),
    "table_grey": (35, 111, 37, 113), "chair_left": (33, 111, 34, 112.2), "chair_right": (34, 111, 35, 112.2),
    "table_yellow": (48, 35.2, 50, 37), "crate_tall": (37, 17, 38, 19), "crate": (38, 17.5, 39, 19), "crates_brown": (39, 17, 40, 19),
    "crate_brown": (40, 17.5, 41, 19), "flowers": (41, 17, 42, 19), "balloons": (42, 17, 43, 19), "stall_pink": (50, 33, 56.3, 37),
    "stall_blue": (50, 37, 56.3, 41), "stall_red": (32, 17, 36, 21), "juice": (50, 51, 55, 55), "cart_drinks": (23, 109.6, 25, 111),
    "cart_sweets": (25, 109.6, 27, 111), "rock_statue": (41, 25, 43, 28), "bird_statue": (50, 59, 53, 64), "fountain_small": (18, 94.8, 22, 99),
    "gate": (24, 98, 31, 102), "cone": (33, 29, 34, 30), "hydrant": (35, 28, 36, 30), "sign_green": (43, 35, 45, 36.7),
    "banner_b": (39, 107.8, 40, 111), "banner_fish": (40, 107.8, 41, 111), "banner_moon": (41, 107.8, 42, 111), "sunflowers": (12, 34, 15, 37),
    "sunflower": (8, 32, 9, 34), "log": (10, 27, 12, 28), "stump": (14, 28, 15, 29), "umbrella": (26, 10, 28, 12.6), "umbrella_red": (28, 10, 30, 12.6),
    "rock": (41, 32, 43, 33.5), "rock_big": (45, 25, 47, 27), "rock_grey": (47, 25, 49, 27), "rock_dark": (43, 29, 45, 31),
    "rock_sand": (38, 6, 40, 8), "car_blue": (23, 102.7, 27, 106), "car_dark": (27, 102, 31, 105), "car_gold": (27, 105, 31, 108),
    "car_red": (23, 106, 27, 109), "car_navy": (27, 108, 31, 111), "car_teal": (31, 108, 35, 111), "car_white": (35, 108, 39, 111),
    "truck_open": (31, 102.7, 37, 107), "truck": (37, 102.7, 43, 107), "billboard": (22, 95.2, 26, 98), "well": (50, 70, 52, 73.2),
    "topiary": (8, 30, 9, 32), "topiary_leaf": (9, 30, 10, 32), "topiary_tall": (12, 30, 13, 32), "bush": (13, 30, 15, 32),
    "scooter": (54, 24, 56, 25.5), "yacht_black": (34, 32, 41, 36), "yacht_blue": (31, 36, 38, 40), "yacht_gold": (38, 36, 45, 40),
    "yacht_right": (31, 40, 39, 43), "yacht_left": (39, 40, 47, 43), "yacht_up": (45, 33, 48, 40), "sail": (50, 28, 55, 33),
    "lily": (11, 28, 12, 29), "lily_blue": (12, 28, 13, 29), "pads": (12, 29, 13, 30),
}
FLOWERS = [(42, 81 + i, 43, 82 + i) for i in range(13)]


def art(name):
    if name not in _files:
        path, by = FILES[name]
        im = Image.open(os.path.join(HOME, path)).convert("RGBA")
        if name in ON_CHECKERS:
            im = off_checkers(im)
        _files[name] = im.resize((im.width // by, im.height // by), Image.NEAREST) if by > 1 else im
    return _files[name]


def off_checkers(im):
    """The sprites without the chequerboard they were painted on; the grey under them becomes a real shadow."""
    px = np.array(im)
    rgb = px[:, :, :3].astype(int)
    squares, dim = (rgb == 174).all(2) | (rgb == 204).all(2), (rgb == 120).all(2)
    free = squares | dim
    out = np.zeros_like(free)
    out[0], out[-1], out[:, 0], out[:, -1] = free[0], free[-1], free[:, 0], free[:, -1]
    while True:
        more = out.copy()
        more[1:] |= out[:-1]
        more[:-1] |= out[1:]
        more[:, 1:] |= out[:, :-1]
        more[:, :-1] |= out[:, 1:]
        more &= free
        if (more == out).all():
            break
        out = more
    px[out & squares] = 0
    px[out & dim] = SHADOW
    return Image.fromarray(px)


_built = {}


def building(name):
    if name not in _built:
        im = art("gen5").crop(BUILDINGS[name])
        for box in STRAY.get(name, ()):
            im.paste((0, 0, 0, 0), box)
        _built[name] = whole_thing(im, fill=name not in SEE_THROUGH)
    return _built[name]


def whole_thing(im, scraps=0.03, hole=(176, 178, 160, 255), fill=True):
    """A sprite cut out of a crowded sheet: its neighbours' scraps go and see-through holes in its roof are filled."""
    w, h = im.size
    px = im.load()
    seen, parts = {}, []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] > 200 and (x, y) not in seen:
                part, stack = [], [(x, y)]
                seen[x, y] = len(parts)
                while stack:
                    cx, cy = stack.pop()
                    part.append((cx, cy))
                    for n in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1), (cx + 1, cy + 1), (cx - 1, cy - 1), (cx + 1, cy - 1), (cx - 1, cy + 1)):
                        if 0 <= n[0] < w and 0 <= n[1] < h and n not in seen and px[n][3] > 200:
                            seen[n] = len(parts)
                            stack.append(n)
                parts.append(part)
    biggest = max(len(p) for p in parts)
    out = im.copy()
    to = out.load()
    for part in parts:
        if len(part) < biggest * scraps and any(x in (0, w - 1) or y in (0, h - 1) for x, y in part):
            for p in part:
                to[p] = (0, 0, 0, 0)
    if not fill:
        return out
    outside, stack = set(), [(x, y) for x in range(w) for y in (0, h - 1)] + [(x, y) for y in range(h) for x in (0, w - 1)]
    while stack:
        p = stack.pop()
        if p in outside or not (0 <= p[0] < w and 0 <= p[1] < h) or to[p][3] > 200:
            continue
        outside.add(p)
        stack += [(p[0] + 1, p[1]), (p[0] - 1, p[1]), (p[0], p[1] + 1), (p[0], p[1] - 1)]
    for y in range(h):
        for x in range(w):
            if to[x, y][3] <= 200 and (x, y) not in outside:
                a = to[x, y][3] / 255
                to[x, y] = tuple(round(c * a + d * (1 - a)) for c, d in zip(to[x, y][:3], hole)) + (255,)
    return out


def piece(name, x0, y0, x1, y1):
    """A piece of one of FILES by pixel box."""
    return trim(art(name).crop((x0, y0, x1, y1)))


def ch(x0, y0, x1, y1, trimmed=True):
    """A piece of Celeste Harbour's sheet by tile coordinates (fractions allowed)."""
    im = sheet(CELESTE).crop(tuple(round(v * T) for v in (x0, y0, x1, y1)))
    return trim(im) if trimmed else im


def prop(name):
    if name not in _built:
        im = ch(*PROPS[name])
        _built[name] = trim(whole_thing(im, 0.2, fill=False)) if name.startswith("yacht") else im
    return _built[name]


def flower(i):
    return ch(*FLOWERS[i % len(FLOWERS)])


def split_shadow(im):
    """(the thing itself, its see-through shadow)."""
    alpha = im.getchannel("A")
    solid = alpha.point(lambda a: 255 if a > 200 else 0)
    thing, dim = Image.new("RGBA", im.size), Image.new("RGBA", im.size)
    thing.paste(im, (0, 0), solid)
    dim.paste(im, (0, 0), ImageChops.invert(solid))
    return thing, dim


def windows(im, rng, share=0.7, top=0.28):
    """What glows at night: the pale panes of a building, some of them lit."""
    w, h = im.size
    px = im.load()
    out = Image.new("RGBA", (w, h))
    to = out.load()
    seen = set()

    def glass(x, y):
        r, g, b, a = px[x, y]
        return a > 250 and min(r, g, b) > 140 and r + g + b > 540 and b >= r + 2 and b >= g - 4

    for y0 in range(int(h * top), h):
        for x0 in range(w):
            if (x0, y0) in seen or not glass(x0, y0):
                continue
            pane, stack = [], [(x0, y0)]
            seen.add((x0, y0))
            while stack:
                x, y = stack.pop()
                pane.append((x, y))
                for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= n[0] < w and int(h * top) <= n[1] < h and n not in seen and glass(*n):
                        seen.add(n)
                        stack.append(n)
            xs, ys = [p[0] for p in pane], [p[1] for p in pane]
            wide, tall = max(xs) - min(xs) + 1, max(ys) - min(ys) + 1
            if len(pane) < 8 or wide > 26 or tall > 22 or len(pane) < wide * tall * 0.45 or min(wide, tall) < 3:
                continue
            if rng.random() > share:
                continue
            for x, y in pane:
                to[x, y] = (255, 236, 168, 255) if (x + y) % 9 < 3 else (250, 208, 108, 255)
    return out


def neon(im, brightest=205, strength=95):
    """The brightly coloured parts of a picture, to glow at night."""
    out = Image.new("RGBA", im.size)
    out.putdata([c if c[3] > 250 and max(c[:3]) >= brightest and max(c[:3]) - min(c[:3]) >= strength else (0, 0, 0, 0) for c in im.getdata()])
    return out


def soften(im, by):
    """The same picture with less contrast."""
    px = list(im.getdata())
    mean = [sum(p[i] for p in px) / len(px) for i in range(3)]
    return recolour(im, lambda c: tuple(m + (v - m) * by for v, m in zip(c, mean)))


def recolour(im, change):
    """change((r, g, b)) -> (r, g, b) for every opaque colour."""
    out = im.copy()
    px = out.load()
    seen = {}
    for y in range(out.height):
        for x in range(out.width):
            c = px[x, y]
            if c[3]:
                if c not in seen:
                    seen[c] = tuple(max(0, min(255, round(v))) for v in change(c[:3])) + (c[3],)
                px[x, y] = seen[c]
    return out


def ramp(*stops):
    """A colour from its brightness: stops are (0..255, (r, g, b))."""
    def change(c):
        v = 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]
        for (a, ca), (b, cb) in zip(stops, stops[1:]):
            if v <= b:
                k = max(0, (v - a) / (b - a))
                return tuple(p + (q - p) * k for p, q in zip(ca, cb))
        return stops[-1][1]
    return change


BLOSSOM = ramp((0, (52, 24, 44)), (60, (122, 58, 92)), (110, (206, 112, 152)), (160, (240, 164, 192)), (215, (255, 214, 226)), (255, (255, 236, 242)))
SILVER = ramp((0, (18, 34, 50)), (55, (44, 78, 98)), (95, (76, 120, 136)), (135, (118, 164, 172)), (175, (170, 208, 208)), (215, (222, 240, 236)), (255, (246, 253, 250)))
TEAL = ramp((0, (14, 32, 40)), (55, (32, 72, 78)), (95, (52, 104, 104)), (135, (82, 140, 130)), (175, (126, 180, 158)), (215, (180, 216, 188)), (255, (226, 244, 220)))
BIRCH = ramp((0, (40, 62, 44)), (55, (78, 116, 74)), (95, (118, 160, 98)), (135, (160, 200, 124)), (175, (198, 226, 152)), (215, (230, 244, 190)), (255, (250, 254, 226)))
SNOWY = ramp((0, (52, 44, 66)), (55, (112, 104, 136)), (95, (164, 160, 190)), (135, (208, 204, 224)), (175, (236, 232, 242)), (215, (252, 248, 252)), (255, (255, 255, 255)))
BARK = ramp((0, (48, 46, 54)), (50, (112, 108, 112)), (90, (196, 192, 186)), (130, (232, 230, 222)), (255, (252, 250, 244)))


PINE = ramp((0, (14, 30, 36)), (55, (28, 64, 66)), (95, (42, 92, 88)), (135, (66, 122, 108)), (175, (102, 156, 132)), (215, (150, 194, 164)), (255, (204, 228, 206)))
FROST = ramp((0, (16, 34, 46)), (55, (34, 74, 82)), (95, (54, 104, 108)), (150, (84, 138, 138)), (188, (168, 200, 212)), (214, (230, 239, 248)), (255, (250, 252, 255)))


def leaves(im, colours, trunk=None):
    """A green tree in other colours; the trunk keeps its brown unless it gets colours too."""
    return recolour(im, lambda c: colours(c) if c[1] > c[0] * 0.98 or c[1] > 120 and c[1] > c[2] * 1.4 and c[1] > c[0] * 0.8 else trunk(c) if trunk else c)


MOUNTAIN = {"": 1, "_slim": 3, "_broad": 5, "_short": 7, "_tall": 8, "_wide": 10}      # which of the ten drawn pines


def _pine(kind, frost=False):
    """A dark mountain pine, three tiles across and five tall, and its shadow. frost: with a dusting of snow."""
    n = MOUNTAIN[kind]
    whole = things("242b" if frost else "241b")[n - 1]
    im = reduce(whole, (round(whole.width * 0.168), round(whole.height * 0.168)), 18)
    foot = round(im.height * 0.885)
    crown = recolour(im, FROST if frost else PINE)
    crown.paste(recolour(im.crop((0, foot, im.width, im.height)), lambda c: (c[0] * 0.86, c[1] * 0.84, c[2] * 0.86)), (0, foot))
    out = Image.new("RGBA", (48, 80))
    ImageDraw.Draw(out).ellipse((24 - im.width // 2 + 3, 67, 24 + im.width // 2 - 2, 79), fill=(40, 32, 64, 80))
    out.alpha_composite(crown, ((48 - im.width) // 2, 77 - im.height))
    return out


# -- tiles with a fixed place at the top of every sheet made here (World_Tile_FX.gd moves them) ---------
# Trees: name -> (picture, columns, rows, trunk width, trunk depth)
def _tree_art():
    big = ch(7, 14, 11, 18, False)
    return {
        "round": (ch(0, 9, 3, 12, False), 26, 12), "round_dark": (ch(3, 9, 6, 12, False), 26, 12),
        "large": (big, 28, 14), "large_dark": (ch(11, 14, 15, 18, False), 28, 14),
        "pink": (leaves(big, BLOSSOM), 28, 14), "palm": (ch(0, 17, 4, 20, False), 14, 10), "bottle": (ch(4, 17, 7, 20, False), 26, 12),
        "cone": (ch(7, 18, 11, 21, False), 30, 14), "root": (ch(0, 21, 3, 24, False), 26, 12), "cloud": (ch(11, 21, 15, 24, False), 26, 12),
        "fir": (ch(6, 0, 10, 5, False), 26, 14), "fir_dark": (ch(10, 0, 14, 5, False), 26, 14),
        "shag": (ch(14, 0, 18, 5, False), 30, 14), "shag_dark": (ch(18, 0, 22, 4, False), 30, 14),
        "oak": (ch(6, 9, 10, 14, False), 18, 12), "oak_dark": (ch(10, 9, 14, 14, False), 18, 12),
        "plaza": (ch(19, 73, 24, 78, False), 22, 14), "olive": (ch(0, 27, 3, 30, False), 30, 12), "night": (ch(3, 27, 6, 30, False), 30, 12),
        "pear": (ch(0, 30, 3, 34, False), 26, 12), "small": (ch(0, 3, 3, 6, False), 24, 12), "small_dark": (ch(3, 3, 6, 6, False), 24, 12),
        "pink_small": (leaves(ch(0, 9, 3, 12, False), BLOSSOM), 26, 12), "blossom": (leaves(ch(11, 14, 15, 18, False), BLOSSOM), 28, 14),
        "silver_fir": (leaves(ch(6, 0, 10, 5, False), SILVER), 26, 14), "silver_fir_dark": (leaves(ch(10, 0, 14, 5, False), SILVER), 26, 14),
        "teal_fir": (leaves(ch(10, 0, 14, 5, False), TEAL), 26, 14), "teal_shag": (leaves(ch(18, 0, 22, 4, False), TEAL), 30, 14),
        "teal_round": (leaves(ch(3, 9, 6, 12, False), TEAL), 26, 12), "silver_round": (leaves(ch(0, 3, 3, 6, False), SILVER), 24, 12),
        "birch": (leaves(ch(6, 9, 10, 14, False), BIRCH, BARK), 18, 12), "snowy": (leaves(big, SNOWY), 28, 14), "snowy_small": (leaves(ch(0, 9, 3, 12, False), SNOWY), 26, 12),
        "palm_tall": (_palm(160, 272, 208, 352), 14, 10), "palm_mid": (_palm(112, 288, 160, 352), 14, 10), "palm_low": (_palm(64, 304, 112, 352), 14, 10),
        **{"pine" + kind: (_pine(kind), 20, 12) for kind in MOUNTAIN}, **{"frost" + kind: (_pine(kind, True), 20, 12) for kind in MOUNTAIN},
    }


def _palm(x0, y0, x1, y1):
    """A palm whose shadow suits sand as well as grass."""
    im = art("alola_town").crop((x0, y0, x1, y1))
    px = im.load()
    for y in range(im.height - 12, im.height):
        for x in range(im.width):
            dim = {(95, 177, 119): 46, (86, 136, 92): 76, (69, 107, 75): 104}.get(px[x, y][:3])
            if dim and px[x, y][3]:
                px[x, y] = (40, 32, 64, dim)
    return im


WATERS = {  # name -> (Celeste tile box, kind, amounts)
    "deep": ((1, 35, 3, 37), "sea", (1.0,)), "mid": ((5, 35, 7, 37), "sea", (0.75,)), "light": ((24, 46, 26, 48), "sea", (0.5,)),
    "pond": ((9, 55, 11, 57), "pond", ()), "pool": ((17, 51, 19, 53), "pond", ()), "lake": ((1, 63, 3, 65), "pond", ()),
    "tarn": ((1, 63, 3, 65), "pond", ()), "tarn_mid": ((1, 63, 3, 65), "pond", ()), "tarn_light": ((1, 63, 3, 65), "pond", ()),
    "lagoon": ((24, 46, 26, 48), "sea", (0.35,)), "shallows": ((24, 46, 26, 48), "sea", (0.5,)),
    "reef": ((5, 35, 7, 37), "sea", (0.75,)), "ocean": ((5, 35, 7, 37), "sea", (1.0,)),
}
GRASSES = {"grass": (16, 27, 18, 29), "meadow": (28, 6, 30, 8), "moss": (16, 27, 18, 29), "moss_dark": (16, 27, 18, 29), "jungle": (28, 6, 30, 8), "jungle_dark": (28, 6, 30, 8)}
# The fixed tiles that wear other colours than on Celeste's sheet.
OTHER_COLOURS = {
    "tarn": ramp((0, (58, 116, 154)), (112, (58, 116, 154)), (128, (84, 146, 180)), (140, (138, 194, 214))),
    "tarn_mid": ramp((0, (78, 142, 176)), (112, (78, 142, 176)), (128, (104, 168, 194)), (140, (158, 210, 224))),
    "tarn_light": ramp((0, (112, 176, 196)), (112, (112, 176, 196)), (128, (140, 198, 210)), (140, (190, 228, 232))),
    "moss": lambda c: (c[0] * 0.74, c[1] * 0.91, c[2] * 1.08), "moss_dark": lambda c: (c[0] * 0.47, c[1] * 0.67, c[2] * 0.86),
    "lagoon": ramp((0, (112, 208, 210)), (163, (112, 208, 210)), (180, (134, 222, 219)), (193, (160, 233, 227)), (206, (200, 245, 237))),
    "shallows": ramp((0, (72, 182, 206)), (163, (72, 182, 206)), (180, (90, 197, 213)), (193, (118, 211, 223)), (206, (160, 229, 235))),
    "reef": ramp((0, (54, 160, 200)), (129, (54, 160, 200)), (163, (88, 186, 215)), (180, (112, 202, 223))),
    "ocean": ramp((0, (42, 134, 186)), (129, (42, 134, 186)), (163, (68, 158, 202)), (180, (92, 177, 213))),
    "jungle": lambda c: (c[0] * 0.78, c[1] * 0.90, c[2] * 0.62), "jungle_dark": lambda c: (c[0] * 0.42, c[1] * 0.62, c[2] * 0.46),
}
ACROSS = 64
_first = {}


def first_tiles():
    """The fixed picture, and where each water, grass and tree sits on it."""
    if _first:
        return _first["picture"], _first["places"]
    places, x = {}, 0
    out = Image.new("RGBA", (ACROSS * T, 40 * T))
    for name, box in [(n, w[0]) for n, w in WATERS.items()] + list(GRASSES.items()):
        places[name] = (x, 0, 2, 2)
        im = ch(*box, False)
        out.paste(recolour(im, OTHER_COLOURS[name]) if name in OTHER_COLOURS else im, (x * T, 0))
        x += 2
    x, y, tall = 0, 2, 0
    for name, (im, _, _) in _tree_art().items():
        w, h = im.width // T, im.height // T
        if x + w > ACROSS:
            x, y, tall = 0, y + tall, 0
        places[name] = (x, y, w, h)
        out.paste(im, (x * T, y * T))
        x, tall = x + w, max(tall, h)
    out = out.crop((0, 0, out.width, (y + tall) * T))
    _first.update(picture=out, places=places)
    return out, places


def tile_shows(i, j):
    """Whether there is anything on this tile of the fixed picture."""
    return first_tiles()[0].crop((i * T, j * T, i * T + T, j * T + T)).getchannel("A").getbbox() is not None


class Town(Area):
    def __init__(self, name, cols, rows, seed=7):
        super().__init__(name, cols, rows)
        self.rng = random.Random(seed)
        self.trees = []          # (name, column, row of its top left tile, behind the buildings)
        self.glow_ground = Image.new("RGBA", (self.w, self.h))
        self.glow_over = Image.new("RGBA", (self.w, self.h))
        self.extra = {}          # more pictures: name -> [z, picture, glow]
        self.over_late = []      # fruit hanging in the trees
        self.turf = {}           # cell -> (column, row) of the grass tile it was laid with

    # -- ground ------------------------------------------------------------------------------------
    def fill(self, name, x0, y0, x1, y1, mask=None):
        """Water or grass from the fixed tiles, picked at random so no pattern shows."""
        first, places = first_tiles()
        px, py, w, h = places[name]
        tiles = [(px + i, py + j) for i in range(w) for j in range(h)]
        art_of = {at: first.crop((at[0] * T, at[1] * T, at[0] * T + T, at[1] * T + T)) for at in tiles}
        patch = Image.new("RGBA", (x1 - x0, y1 - y0))
        for y in range(y0 // T * T, y1, T):
            for x in range(x0 // T * T, x1, T):
                tile = self.rng.choice(tiles)
                patch.paste(art_of[tile], (x - x0, y - y0))
                if name in GRASSES:
                    cell = (x // T, y // T)
                    covered = x >= x0 and y >= y0 and x + T <= x1 and y + T <= y1 and (
                        mask is None or mask.crop((x - x0, y - y0, x - x0 + T, y - y0 + T)).getextrema()[0] > 250)
                    if covered or cell not in self.turf:
                        self.turf[cell] = tile
        self.ground.paste(patch, (x0, y0), mask)

    def pave(self, tile, x0, y0, x1, y1, mask=None):
        """Any repeating picture, always lined up with the map so neighbours meet."""
        patch = Image.new("RGBA", (x1 - x0, y1 - y0))
        for y in range(y0 // tile.height * tile.height, y1, tile.height):
            for x in range(x0 // tile.width * tile.width, x1, tile.width):
                patch.paste(tile, (x - x0, y - y0))
        self.ground.paste(patch, (x0, y0), mask)

    def nine(self, block, x0, y0, x1, y1):
        """A square with its own edges (corner, edges, middle), stretched by repeating."""
        n = block.width // T
        for y in range(y0, y1, T):
            for x in range(x0, x1, T):
                i = 0 if x == x0 else n - 1 if x + T >= x1 else 1 + (x // T) % (n - 2)
                j = 0 if y == y0 else n - 1 if y + T >= y1 else 1 + (y // T) % (n - 2)
                self.ground.alpha_composite(block.crop((i * T, j * T, i * T + T, j * T + T)), (x, y))

    @staticmethod
    def pattern(tile, w, h):
        out = Image.new("RGBA", (w, h))
        for y in range(0, h, tile.height):
            for x in range(0, w, tile.width):
                out.paste(tile, (x, y))
        return out

    def nine_dirt(self, x0, y0, x1, y1):
        """A patch of dug earth with grass growing over its edge."""
        block = ch(23, 25, 27, 29, False)
        w, h = x1 - x0, y1 - y0
        out = Image.new("RGBA", (w, h))
        for y in range(0, h, 16):
            for x in range(0, w, 16):
                sx = 0 if x == 0 else 48 if x + 16 >= w else 16 + x % 32
                sy = 0 if y == 0 else 48 if y + 16 >= h else 16 + y % 32
                out.paste(block.crop((sx, sy, sx + 16, sy + 16)), (x, y))
        self.ground.alpha_composite(out, (x0, y0))

    def rounded(self, w, h, r):
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), r, fill=255)
        return mask

    def pavement(self, tile, x0, y0, x1, y1, r=10):
        """A block of pavement with its kerb."""
        for inset, colour in ((0, (70, 76, 86, 255)), (1, (160, 176, 184, 255)), (3, (120, 136, 144, 255))):
            self.ground.paste(colour, (x0 + inset, y0 + inset), self.rounded(x1 - x0 - inset * 2, y1 - y0 - inset * 2, r - inset))
        self.pave(tile, x0 + 4, y0 + 4, x1 - 4, y1 - 4, self.rounded(x1 - x0 - 8, y1 - y0 - 8, r - 4))

    def lawn(self, x0, y0, x1, y1, r=6, grass="grass", edge=((104, 112, 112, 255), (216, 216, 204, 255), (168, 170, 158, 255))):
        """Grass with a low stone edge."""
        for inset, colour in enumerate(edge):
            self.ground.paste(colour, (x0 + inset, y0 + inset), self.rounded(x1 - x0 - inset * 2, y1 - y0 - inset * 2, max(1, r - inset)))
        n = len(edge)
        self.fill(grass, x0 + n, y0 + n, x1 - n, y1 - n, self.rounded(x1 - x0 - n * 2, y1 - y0 - n * 2, max(1, r - n)))

    def hedge(self, x0, y0, x1, y1):
        """A clipped hedge of any size, thicker than it looks: it stands on the ground."""
        block = ch(50, 88, 53, 91, False)
        self.ground.alpha_composite(Image.new("RGBA", (x1 - x0, 5), (40, 32, 64, 80)), (x0 + 3, y1 - 2))
        w, h = x1 - x0, y1 - y0
        out = Image.new("RGBA", (w, h))
        for y in range(0, h, 16):
            for x in range(0, w, 16):
                out.paste(block.crop((16, 16, 32, 32)), (x, y))
        for x in range(0, w, 16):
            out.paste(block.crop((16, 0, 32, 6)), (x, 0))
            out.paste(block.crop((16, 40, 32, 48)), (x, h - 8))
        for y in range(0, h, 16):
            out.paste(block.crop((0, 16, 4, 32)), (0, y))
            out.paste(block.crop((44, 16, 48, 32)), (w - 4, y))
        for sx, sy, x, y in ((0, 0, 0, 0), (40, 0, w - 8, 0), (0, 40, 0, h - 8), (40, 40, w - 8, h - 8)):
            out.paste(block.crop((sx, sy, sx + 8, sy + 8)), (x, y))
        self.ground.alpha_composite(out, (x0, y0))

    def dashes(self, x0, y0, x1, y1):
        """A road's middle line."""
        if x1 - x0 > y1 - y0:
            for x in range(x0, x1 - 15, 40):
                self.ground.paste(PAINT, (x, y0, x + 18, y0 + 3))
        else:
            for y in range(y0, y1 - 15, 40):
                self.ground.paste(PAINT, (x0, y, x0 + 3, y + 18))

    def crossing(self, x0, y0, x1, y1, across=True):
        """Zebra stripes; across: people walk up and down over them."""
        if across:
            for x in range(x0 + 4, x1 - 6, 16):
                self.ground.paste(PAINT, (x, y0, x + 9, y1))
        else:
            for y in range(y0 + 4, y1 - 6, 16):
                self.ground.paste(PAINT, (x0, y, x1, y + 9))

    # -- things ------------------------------------------------------------------------------------
    def lamp(self, x, base, name="lamp", light=True, reach=1.5, energy=0.5):
        """A street lamp and the pool of light under it at night."""
        im = prop(name) if name in PROPS else building(name)
        self.build(im, x, base, depth=9, inset=max(2, im.width // 2 - 6))
        if light:
            self.light(x, base - 14, reach, energy)

    def set(self, name, cx, base, depth=None, **more):
        """A piece of street furniture by name."""
        return self.build(prop(name), cx, base, depth, **more)

    def sign(self, text, cx, y, board=(38, 98, 112, 255), over=True):
        """A name board on a building, centred, its top at y."""
        im = sign(text, board)
        (self.over if over else self.ground).alpha_composite(im, (round(cx - im.width / 2), y))

    def build(self, im, cx, base, depth=None, solid=True, inset=3, over=True, glow=None):
        """A building or anything else that stands: its shadow lies on the ground, what rises above its solid part
        is drawn over people behind it."""
        thing, dim = split_shadow(im)
        x, y = round(cx - im.width / 2), round(base - im.height)
        self.ground.alpha_composite(dim, (x, y))
        box = thing.getbbox()
        foot = box[3]
        depth = depth or max(10, round((box[3] - box[1]) * 0.55))
        line = max(0, foot - depth)
        self.ground.alpha_composite(thing.crop((0, line if over else 0, im.width, im.height)), (x, y + (line if over else 0)))
        if over and line > 0:
            self.over.alpha_composite(thing.crop((0, 0, im.width, line)), (x, y))
        if glow is not None:
            self.glow_ground.alpha_composite(glow.crop((0, line, im.width, im.height)), (x, y + line))
            self.glow_over.alpha_composite(glow.crop((0, 0, im.width, line)), (x, y))
        if solid:
            self.solid(x + box[0] + inset, y + line, box[2] - box[0] - inset * 2, max(4, depth - 8))
        return x, y

    def house(self, name, cx, base, depth=None, share=0.7, **more):
        """A building by name, with some of its windows lit at night."""
        im = building(name)
        glow = windows(im, self.rng, share)
        if name in NEON:
            glow.alpha_composite(neon(im))
        return self.build(im, cx, base, depth, glow=glow, **more)

    def read(self, name, text, cx, base, w=70, h=24):
        """Something to read, from just below the line `base`."""
        self.signs.append((name, text, cx, base + 4 + h / 2, w, h))

    def post(self, name, text, cx, base):
        """A little green sign to walk up to."""
        self.set("sign_green", cx, base, depth=8, inset=8)
        self.read(name, text, cx, base - 6, 34, 22)

    def flat(self, im, cx, cy):
        """Lying on the ground, centred."""
        self.ground.alpha_composite(im, (round(cx - im.width / 2), round(cy - im.height / 2)))

    def tree(self, name, cx, base, behind=False, solid=True):
        """A tree from the fixed tiles, on the nearest tiles to where it is asked for."""
        _, places = first_tiles()
        _, _, w, h = places[name]
        im, wide, deep = _tree_art_cached()[name]
        thing, _ = split_shadow(im)
        box = thing.getbbox()
        col = round((cx - (box[0] + box[2]) / 2) / T)
        row = round((base - box[3]) / T)
        self.trees.append((name, col, row, behind))
        if solid:
            foot = row * T + box[3]
            mid = col * T + (box[0] + box[2]) / 2
            self.solid(mid - wide / 2, foot - deep, wide, max(4, deep - 4))

    def peel(self):
        """The ground without its grass, and the cells where grass shows. The grass gets a layer of its own, so
        the wind can run over whole tiles of it, right up to whatever lies on top."""
        first, _ = first_tiles()
        grass = Image.new("RGBA", self.ground.size)
        for (c, r), (i, j) in self.turf.items():
            if 0 <= c < self.w // T and 0 <= r < self.h // T:
                grass.paste(first.crop((i * T, j * T, i * T + T, j * T + T)), (c * T, r * T))
        px, under = np.array(self.ground), np.asarray(grass)
        same = (px == under).all(axis=2) & (under[:, :, 3] > 0)
        px[same] = 0
        shows = same.reshape(self.h // T, T, self.w // T, T).any(axis=(1, 3))
        cells = [(c, r, j * ACROSS + i) for (c, r), (i, j) in sorted(self.turf.items()) if 0 <= c < self.w // T and 0 <= r < self.h // T and shows[r, c]]
        return Image.fromarray(px), cells

    def pictures(self):
        found = [("Ground", -3, self.peel()[0], self.glow_ground), ("Overhead", 10, self.over, self.glow_over)]
        found += [(name, z, im, glow) for name, (z, im, glow) in self.extra.items()]
        if self.over_late:
            found.append(("Fruit", 12, self.fruit(), None))
        return sorted(found, key=lambda p: p[1])

    def layer(self, name, z):
        """Another picture over or under the usual two."""
        if name not in self.extra:
            self.extra[name] = [z, Image.new("RGBA", (self.w, self.h)), Image.new("RGBA", (self.w, self.h))]
        return self.extra[name][1]

    def boat(self, im, cx, base, layer="Moored"):
        """A boat afloat: it rocks, and must not touch the next one."""
        self.layer("Boats/" + layer, -1).alpha_composite(im, (round(cx - im.width / 2), round(base - im.height)))

    def block(self, mask, step=16):
        """Solids from a picture of where nobody can walk (white), in rows `step` high that merge where they can."""
        open_rows = {}
        for y in range(0, self.h, step):
            row = mask.crop((0, y, self.w, min(self.h, y + step))).resize((self.w // 4, 1), Image.BOX)
            runs, start = set(), None
            for i, v in enumerate(list(row.getdata()) + [0]):
                if v > 127 and start is None:
                    start = i * 4
                elif v <= 127 and start is not None:
                    runs.add((start, i * 4))
                    start = None
            for run in [r for r in open_rows if r not in runs]:
                self.solid(run[0], open_rows[run], run[1] - run[0], y - open_rows.pop(run))
            for run in runs:
                open_rows.setdefault(run, y)
        for run, y in open_rows.items():
            self.solid(run[0], y, run[1] - run[0], self.h - y)

    def fruit(self):
        im = Image.new("RGBA", (self.w, self.h))
        for x, y in self.over_late:
            im.paste((150, 30, 36, 255), (x - 2, y - 1, x + 3, y + 3))
            im.paste((214, 54, 48, 255), (x - 1, y - 2, x + 2, y + 2))
            im.putpixel((x - 1, y - 1), (255, 190, 170, 255))
        return im

    def first_tiles(self):
        return first_tiles()[0]

    def more_layers(self):
        """Each tree's foot goes under people, its crown over them. Trees that overlap share as few layers as they can:
        every tile of a tree goes one layer above whatever is in its cell already."""
        _, places = first_tiles()
        layers = [("Grass", -4, self.peel()[1])]
        for behind in (True, False):
            low, high = [], []
            for name, col, row, back in sorted(self.trees, key=lambda t: (t[2] + places[t[0]][3], t[1])):
                if back != behind:
                    continue
                px, py, w, h = places[name]
                for i in range(w):
                    for j in range(h):
                        into, cell = low if j == h - 1 else high, (col + i, row + j)
                        if not tile_shows(px + i, py + j):
                            continue
                        at = next((k for k, taken in enumerate(into) if cell not in taken), len(into))
                        if at == len(into):
                            into.append({})
                        into[at][cell] = (py + j) * ACROSS + px + i
            for parts, z, word in ((low, -2, "Trunks"), (high, 9 if behind else 11, "Crowns")):
                for k, taken in enumerate(parts, 1):
                    cells = [(c, r, i) for (c, r), i in sorted(taken.items()) if 0 <= c < self.w // T and 0 <= r < self.h // T]
                    layers.append(("%s%s%d" % ("Back" if behind else "", word, k), z, cells))
        return layers


_cached = {}


def _tree_art_cached():
    if not _cached:
        _cached.update(_tree_art())
    return _cached


def picture(town, people=()):
    """The whole map as one picture, with a pink body at every marker and person's spot."""
    first, places = first_tiles()
    whole = Image.new("RGBA", (town.w, town.h), (24, 24, 32, 255))
    whole.alpha_composite(town.ground)
    layers = [part for part in town.more_layers() if part[0] != "Grass"]

    def lay(z0, z1):
        for _, z, cells in layers:
            if z0 <= z < z1:
                for c, r, i in cells:
                    tile = first.crop((i % ACROSS * T, i // ACROSS * T, i % ACROSS * T + T, i // ACROSS * T + T))
                    whole.alpha_composite(tile, (c * T, r * T))
    lay(-9, 0)
    body = Image.new("RGBA", (16, 24), (226, 60, 120, 170))
    for x, y in people:
        whole.alpha_composite(body, (max(0, round(x) - 8), max(0, round(y) - 10)))
    for z, im, _ in sorted(town.extra.values(), key=lambda e: e[0]):
        if z < 10:
            whole.alpha_composite(im)
    lay(0, 10)
    whole.alpha_composite(town.over)
    lay(10, 99)
    if town.over_late:
        whole.alpha_composite(town.fruit())
    return whole
