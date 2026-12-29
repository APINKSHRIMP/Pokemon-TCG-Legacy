"""Port Silver's buildings: towers with as many floors as asked for and in the colours of an old port, shops with their
shutters down, the walls and gates that close a plot, and the white brick railway line of Celeste Harbour."""
import numpy as np
from PIL import ImageDraw

from drawn import drawn, reduce, things
from room_kit import Image, carpet
from town_kit import ch

T = 16
# sheet, number, height of one floor, box of the door (None: a closed wall or a loading bay), all in the sheet's own size.
# A floor of 0: the walls lean, so it is only ever shown whole.
TOWERS = {
    "cream": ("06_flats", 1, 61, (150, 886, 244, 956)), "round": ("29_office_towers", 1, 54, (138, 908, 230, 977)),
    "stepped": ("29_office_towers", 2, 55, (152, 896, 252, 968)), "office": ("29_office_towers", 3, 55, (156, 866, 255, 938)),
    "terrace": ("28b_flats_low", 1, 53, (202, 436, 290, 487)),
    "balconies": ("221_towers_flats_a", 1, 52, (131, 921, 206, 977)), "brick": ("221_towers_flats_a", 2, 54, (122, 912, 201, 968)),
    "white": ("221_towers_flats_a", 3, 52, (127, 906, 206, 960)), "gardens": ("221_towers_flats_a", 4, 60, (130, 914, 209, 983)),
    "old_sand": ("222_towers_flats_b", 1, 55, (117, 910, 178, 966)), "old_grey": ("222_towers_flats_b", 2, 55, (117, 908, 179, 964)),
    "old_red": ("222_towers_flats_b", 3, 55, (105, 908, 172, 964)), "old_green": ("222_towers_flats_b", 4, 55, (118, 908, 181, 964)),
    "glass": ("223_towers_office_a", 1, 53, (125, 850, 214, 916)), "glass_round": ("223_towers_office_a", 2, 50, (118, 871, 206, 939)),
    "leaning": ("223_towers_office_a", 3, 0, (130, 862, 234, 938)), "wave": ("223_towers_office_a", 4, 53, (129, 862, 213, 931)),
    "dark": ("224_towers_office_b", 1, 51, (117, 905, 201, 961)), "dark_stepped": ("224_towers_office_b", 2, 51, (108, 902, 193, 960)),
    "dark_round": ("224_towers_office_b", 3, 55, (110, 901, 198, 959)), "dark_twin": ("224_towers_office_b", 4, 52, (150, 888, 233, 946)),
    "vats": ("225_towers_no_door", 1, 44, None), "hoist": ("225_towers_no_door", 2, 44, None),
    "tanks": ("225_towers_no_door", 3, 44, None), "beacon": ("225_towers_no_door", 4, 44, None),
}
PAINTS = {
    None: None, "concrete": (0.86, 0.87, 0.88), "slate": (0.60, 0.66, 0.76), "steel": (0.76, 0.84, 0.94), "brown": (0.80, 0.63, 0.55),
    "sand": (0.98, 0.92, 0.80),
}
SHUTTER = (158, 166, 186)
_made = {}


def shutter(im, box, colour=SHUTTER):
    """A steel shutter pulled down over a doorway: `box` in the picture's own pixels."""
    x0, y0, x1, y1 = (round(v) for v in box)
    d = ImageDraw.Draw(im)
    dark, line, light = (tuple(round(v * k) for v in colour) + (255,) for k in (0.36, 0.74, 1.16))
    d.rectangle((x0, y0, x1, y1), fill=colour + (255,), outline=dark)
    for y in range(y0 + 3, y1, 3):
        d.line((x0 + 1, y, x1 - 1, y), fill=line)
    d.line((x0 + 1, y0 + 1, x1 - 1, y0 + 1), fill=tuple(min(255, v) for v in light))
    d.rectangle((x0 + 1, y1 - 2, x1 - 1, y1 - 1), fill=line)
    return im


def paint(im, by):
    """The walls in another colour; glass, outlines and plants stay."""
    if by is None:
        return im
    px = np.array(im).astype(float)
    r, g, b = (px[:, :, i] for i in range(3))
    wall = (px[:, :, 3] > 0) & (b < r + 44) & (px[:, :, :3].max(axis=2) > 84) & ~((g > r + 16) & (g > b + 16))
    px[wall, :3] = np.clip(px[wall, :3] * np.array(by), 0, 255)
    return Image.fromarray(np.round(px).astype(np.uint8))


def tower(kind, wide, tall=None, colour=None, shut=True):
    """A tower `wide` across and about `tall` high: floors are taken out or put in where the pattern fits best."""
    key = (kind, wide, tall, colour, shut)
    if key not in _made:
        sheet, n, step, door = TOWERS[kind]
        im = things(sheet)[n - 1]
        k = wide / im.width
        floors = round((tall / k - im.height) / step) if tall and step else 0
        if floors:
            im, by = _floors(im, step, floors)
            door = door and (door[0], door[1] + by, door[2], door[3] + by)
        im = paint(reduce(im, (wide, round(im.height * k)), 40, 36 if kind.startswith("dark") else 62), PAINTS[colour])
        if shut and door:
            shutter(im, [v * k for v in door])
        _made[key] = im
    return _made[key].copy()


def _floors(im, step, n):
    """The same tower with n floors more, or fewer. Gives back how far its foot has moved."""
    px = np.asarray(im).astype(float)[:, round(im.width * 0.2):round(im.width * 0.8), :3]
    cut = round(im.height * 0.38)
    n = max(-((im.height - cut - 130) // step), min(n, (im.height - cut - 130) // step))
    by = min(range(abs(n) * step - 14, abs(n) * step + 15), key=lambda b: np.abs(px[cut:cut + 36] - px[cut + b:cut + b + 36]).mean())
    upper, lower = (cut + by, cut) if n > 0 else (cut, cut + by)
    out = Image.new("RGBA", (im.width, upper + im.height - lower))
    out.paste(im.crop((0, 0, im.width, upper)), (0, 0))
    out.paste(im.crop((0, lower, im.width, im.height)), (0, upper))
    return out, upper - lower


SHOPS = {  # sheet, number, and the box of the door, in the sheet's own size; without one its front is full of goods already
    "bakery": ("228_shops_bakery_toys", 1, (333, 483, 443, 653)), "toys": ("228_shops_bakery_toys", 2, None),
    "clothes": ("229_shops_clothes_flowers", 1, (363, 549, 456, 707)), "flowers": ("229_shops_clothes_flowers", 2, (309, 501, 411, 653)),
    "books": ("230_shops_books_fish", 1, None), "fish": ("230_shops_books_fish", 2, None),
    "coffee": ("231_shops_coffee_records", 1, (443, 448, 544, 601)), "records": ("231_shops_coffee_records", 2, (152, 448, 253, 597)),
    "arcade": ("232_shops_arcade_bikes", 1, (287, 459, 416, 613)), "bikes": ("232_shops_arcade_bikes", 2, None),
    "noodles": ("233_shops_noodles_laundry", 1, (437, 445, 565, 601)), "laundry": ("233_shops_noodles_laundry", 2, (299, 475, 429, 659)),
}


def shop(kind, wide):
    """One of the twelve shops, its shutter down."""
    sheet, n, door = SHOPS[kind]
    im = drawn(sheet, n, wide, colours=44)
    k = wide / things(sheet)[n - 1].width
    return shutter(im, [v * k for v in door]) if door else im


def doormat(colour):
    return carpet(36, 14, colour + (255,), (240, 238, 226, 255), pattern=False)


# -- what closes a plot --------------------------------------------------------------------------------
WALLS = "226_walls_gates"
SCALE = 0.158             # of the walls, their gates and the hut
HIGH = 42                 # a city wall, foot to coping
COOL = (0.93, 0.95, 1.02)
_KINDS = {"concrete": (1, 64, 258), "brick": (2, 54, 252), "low": (5, 62, 178), "hoarding": (1, 54, 260)}      # number, and where the panel lies between its posts


def _piece(sheet, n, x0=0, x1=None):
    im = things(sheet)[n - 1]
    im = im.crop((x0, 0, im.width if x1 is None else x1, im.height))
    px = np.array(reduce(im, (max(1, round(im.width * SCALE)), round(im.height * SCALE)), 20)).astype(float)
    px[:, :, :3] *= COOL if sheet == WALLS else (1, 1, 1)
    return Image.fromarray(np.clip(np.round(px), 0, 255).astype(np.uint8))


def wall(t, x0, x1, base, kind="concrete", gates=(), gate=6, every=2):
    """A high wall from post to post, with closed gates in it. Whoever walks behind it is hidden up to its coping."""
    x0, x1 = round(x0), round(x1)
    sheet = "227_building_site" if kind == "hoarding" else WALLS
    n, a, b = _KINDS[kind]
    whole = things(sheet)[n - 1]
    post, panel, last = _piece(sheet, n, 0, a), _piece(sheet, n, a, b), _piece(sheet, n, b, whole.width)
    shut = _piece(WALLS, gate)
    out = Image.new("RGBA", (x1 - x0, max(post.height, shut.height)))
    spots = sorted((round(g - shut.width / 2) - x0, round(g + shut.width / 2) - x0) for g in gates)
    stops = [0] + [v for s in spots for v in s] + [out.width]

    def put(im, x):
        out.alpha_composite(im.crop((0, 0, min(im.width, out.width - x), im.height)), (x, out.height - im.height))
    for u, v in zip(stops[::2], stops[1::2]):
        for x in range(u, v, panel.width):
            put(panel.crop((0, 0, min(panel.width, v - x), panel.height)), x)
        fields = max(1, round((v - u) / (panel.width * every + post.width)))
        for i in range(1, fields):
            put(post, u + (v - u) * i // fields - post.width // 2)
        if v - u > post.width * 2:
            put(post, u)
            put(last, v - last.width)
    for u, _ in spots:
        out.alpha_composite(shut, (u, out.height - shut.height))
    y, over = base - out.height, max(0, out.height - 26)
    t.ground.alpha_composite(Image.new("RGBA", (out.width, 5), (40, 32, 64, 80)), (x0 + 2, base - 2))
    t.ground.alpha_composite(out, (x0, y))
    t.over.alpha_composite(out.crop((0, 0, out.width, over)), (x0, y))
    t.solid(x0, base - 26, x1 - x0, 22)
    t.take(x0, y, x1, base + 2)


def wall_down(t, x, y0, y1, kind="concrete"):
    """The same wall going away from us, from the coping at y0 to the foot at y1: only its top is seen, and the end of it."""
    sheet = "227_building_site" if kind == "hoarding" else WALLS
    n, a, b = _KINDS[kind]
    post = _piece(sheet, n, 0, a)
    top = things(sheet)[n - 1].getpixel(((a + b) // 2, 34 if kind != "hoarding" else 32))
    tint = COOL if sheet == WALLS else (1, 1, 1)
    top = tuple(min(255, round(v * c)) for v, c in zip(top, tint)) + (255,)
    side, line = tuple(round(v * 0.78) for v in top[:3]) + (255,), (40, 34, 58, 255)
    wide = 8
    left, foot = round(x - wide / 2), y1 - post.height + 8
    d = ImageDraw.Draw(t.ground)
    d.rectangle((left + wide, y0 + 8, left + wide + 3, y1 - 6), fill=(92, 98, 116, 255))
    d.rectangle((left, y0, left + wide - 1, foot + 4), fill=top, outline=line)
    d.line((left + wide - 2, y0 + 1, left + wide - 2, foot + 3), fill=side)
    cap = post.crop((0, 0, post.width, 8))
    for y in range(y0 + 60, foot - 30, 64):
        t.ground.alpha_composite(cap, (round(x - post.width / 2), y))
    t.ground.alpha_composite(cap, (round(x - post.width / 2), y0))
    t.ground.alpha_composite(post, (round(x - post.width / 2), y1 - post.height))
    t.solid(x - 5, y0 + 14, 10, y1 - y0 - 18)
    t.take(x - 8, y0, x + 8, y1)


def kerb_wall(t, x0, x1, base):
    """The low concrete wall round a car park."""
    whole = drawn("33_parking", 1, 60)
    piece = whole.crop((18, 0, 42, whole.height))
    for x in range(x0, x1, piece.width):
        t.ground.alpha_composite(piece.crop((0, 0, min(piece.width, x1 - x), piece.height)), (x, base - piece.height))
    t.solid(x0, base - 16, x1 - x0, 12)
    t.take(x0, base - piece.height, x1, base + 2)


# -- the railway ---------------------------------------------------------------------------------------
def viaduct(t, x0, top, x1, wall=5):
    """Celeste Harbour's line, tile for tile: both tracks between two white parapets, on a wall of white brick.
    `wall`: rows of brick. Gives back (y of the rails' lower edge on the front track, y of the wall's foot)."""
    deck, front = Image.new("RGBA", (x1 - x0, 11 * T)), Image.new("RGBA", (x1 - x0, 3 * T))
    for k, x in enumerate(range(0, x1 - x0, T)):
        i, j = 37 + k % 7, 32 + k % 6
        for row, tile in enumerate((43, 44, 45, 46, 46, 47, 46, 47, 48, 49, 50)):
            im = ch(i, tile, i + 1, tile + 1, False)
            deck.alpha_composite(im, (x, row * T))
            if row > 7:
                front.alpha_composite(im, (x, (row - 8) * T))
        for row in (3, 6):
            deck.alpha_composite(ch(j, 21, j + 1, 23, False), (x, row * T))
    t.ground.paste((206, 198, 192, 255), (x0, top + 14, x1, top + 10 * T))
    t.ground.alpha_composite(deck, (x0, top))
    foot = top + 10 * T + 6
    for k, x in enumerate(range(x0, x1, T)):
        for row in range(wall):
            tile = 67 if row == 0 else 70 if row == wall - 1 else 68 + row % 2
            t.ground.alpha_composite(ch(28, tile, 29, tile + 1, False), (x, foot + row * T))
    # the near parapet stands in front of whatever comes along the rails
    t.ground.alpha_composite(front, (x0, top + 8 * T))
    t.over.alpha_composite(front, (x0, top + 8 * T))
    foot += wall * T
    for im in (t.ground, t.over):      # Celeste's has turf along it
        px = np.array(im.crop((x0, top, x1, foot)))
        c = px.astype(int)
        px[(c[:, :, 1] > c[:, :, 0] + 8) & (c[:, :, 1] > c[:, :, 2] + 14)] = (214, 210, 202, 255)
        im.paste(Image.fromarray(px), (x0, top))
    t.solid(x0, top, x1 - x0, foot - top - 8)
    t.take(x0, top - 8, x1, foot + 4)
    return top + 8 * T, foot
