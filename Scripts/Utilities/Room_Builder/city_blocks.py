"""Port Silver's buildings: towers with as many floors as asked for and in the colours of an old port, shops with their
shutters down, the railings and walls that close a plot, and the white brick railway line of Celeste Harbour."""
import numpy as np
from PIL import ImageDraw

from drawn import drawn, reduce, things
from room_kit import Image, carpet
from town_kit import ch

T = 16
# sheet, number -> (top of the second row of windows, one floor, floors there are, box of the door), all in the sheet's own size
TOWERS = {
    "cream": ("06_flats", 1, 292, 61, 10, (150, 886, 244, 956)), "plain": ("06_flats", 2, 298, 61, 10, (146, 890, 244, 958)),
    "brick": ("06_flats", 3, 293, 61, 10, (150, 886, 246, 956)), "round": ("29_office_towers", 1, 362, 54, 10, (138, 908, 230, 977)),
    "stepped": ("29_office_towers", 2, 348, 55, 10, (152, 896, 252, 968)), "office": ("29_office_towers", 3, 318, 55, 10, (156, 866, 255, 938)),
    "garden": ("28_flats_low", 1, 254, 47, 5, (138, 470, 226, 520)), "tank": ("28_flats_low", 2, 266, 47, 5, (138, 482, 226, 532)),
    "flat": ("28_flats_low", 3, 245, 47, 5, (138, 461, 226, 511)), "tin": ("28_flats_low", 4, 245, 47, 5, (138, 461, 226, 511)),
    "terrace": ("28b_flats_low", 1, 280, 53, 5, (202, 436, 290, 487)), "drum": ("28b_flats_low", 2, 265, 50, 4, (156, 443, 238, 490)),
    "wings": ("28b_flats_low", 3, 221, 53, 4, (250, 410, 337, 469)), "twin": ("28b_flats_low", 4, 223, 54, 4, (249, 413, 328, 471)),
}
PAINTS = {
    None: None, "concrete": (0.86, 0.87, 0.88), "slate": (0.60, 0.66, 0.76), "steel": (0.76, 0.84, 0.94), "brown": (0.80, 0.63, 0.55),
    "sand": (0.98, 0.92, 0.80), "soot": (0.72, 0.70, 0.72), "sage": (0.76, 0.84, 0.78),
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


def tower(kind, wide, floors=None, colour=None, shut=True):
    key = (kind, wide, floors, colour, shut)
    if key not in _made:
        sheet, n, top, step, there, door = TOWERS[kind]
        im = things(sheet)[n - 1]
        floors = floors or there
        if floors != there:
            by = (floors - there) * step
            out = Image.new("RGBA", (im.width, im.height + by))
            if by > 0:
                out.paste(im.crop((0, 0, im.width, top)), (0, 0))
                for k in range(floors - there):
                    out.paste(im.crop((0, top, im.width, top + step)), (0, top + k * step))
                out.paste(im.crop((0, top, im.width, im.height)), (0, top + by))
            else:
                out.paste(im.crop((0, 0, im.width, top)), (0, 0))
                out.paste(im.crop((0, top - by, im.width, im.height)), (0, top))
            door = (door[0], door[1] + by, door[2], door[3] + by)
            im = out
        k = wide / im.width
        im = paint(reduce(im, (wide, round(im.height * k))), PAINTS[colour])
        if shut:
            shutter(im, [v * k for v in door])
        _made[key] = im
    return _made[key].copy()


SHOP_DOORS = {  # where the door is, in shares of the picture
    "30_city_shops": (0.38, 0.70, 0.62, 0.97), "30b_city_shops": (0.37, 0.70, 0.63, 0.965), "27b_hotel/3": (0.38, 0.74, 0.62, 0.975),
    "204_public_buildings/1": (0.38, 0.73, 0.62, 0.965), "204_public_buildings/3": (0.38, 0.77, 0.62, 0.965), "204_public_buildings/2": (0.38, 0.72, 0.62, 0.965),
    "204_public_buildings/5": (0.40, 0.75, 0.60, 0.965), "205_cafes/3": (0.36, 0.52, 0.64, 0.70), "205_cafes/5": (0.36, 0.50, 0.64, 0.68),
    "07_city_buildings/1": (0.37, 0.80, 0.63, 0.965),
}


def shop(sheet, n, wide, blind=None):
    """A drawn shop; with a colour for its blind it is shut."""
    im = drawn(sheet, n, wide)
    if blind:
        x0, y0, x1, y1 = SHOP_DOORS.get("%s/%d" % (sheet, n)) or SHOP_DOORS[sheet]
        shutter(im, (x0 * im.width, y0 * im.height, x1 * im.width, y1 * im.height), blind)
    return im


def doormat(colour):
    return carpet(36, 14, colour + (255,), (240, 238, 226, 255), pattern=False)


# -- what closes a plot --------------------------------------------------------------------------------
def _run(t, piece, gate, x0, x1, base, gates, deep, over):
    """A fence along a line from post to post, with closed gates in it; its pieces stretch a little so that they fit."""
    out = Image.new("RGBA", (x1 - x0, max(piece.height, gate.height)))
    spots = sorted((round(g - gate.width / 2) - x0, round(g + gate.width / 2) - x0) for g in gates)
    stops = [0] + [v for s in spots for v in s] + [out.width]
    for a, b in zip(stops[::2], stops[1::2]):
        n = max(1, round((b - a) / piece.width)) if b > a else 0
        for i in range(n):
            u, v = a + (b - a) * i // n, a + (b - a) * (i + 1) // n
            out.paste(piece.resize((v - u, piece.height), Image.NEAREST), (u, out.height - piece.height))
    for a, _ in spots:
        out.paste(gate, (a, out.height - gate.height), gate)
    (t.over if over else t.ground).alpha_composite(out, (x0, base - out.height))
    t.solid(x0, base - deep, x1 - x0, deep - 4)
    t.take(x0, base - out.height, x1, base + 2)


def railing(t, x0, x1, base, gates=(), over=False):
    """Black iron railings, from left to right."""
    whole = drawn("94_fences", 11, 64)
    _run(t, whole.crop((0, 0, 28, whole.height)), drawn("94_fences", 15, 62), x0, x1, base, gates, 14, over)


def concrete(t, x0, x1, base, over=False):
    """A plain concrete wall, from left to right."""
    whole = drawn("33_parking", 1, 60)
    _run(t, whole.crop((18, 0, 42, whole.height)), whole, x0, x1, base, (), 16, over)


def railing_down(t, x, y0, y1):
    """The same railings from top to bottom."""
    post = drawn("94_fences", 12, 11)
    step = post.height - 11
    y = y0
    while y < y1:
        t.ground.alpha_composite(post, (round(x - post.width / 2), min(y, y1 - post.height)))
        y += step
    t.solid(x - 4, y0 + 8, 8, y1 - y0 - 12)
    t.take(x - 7, y0, x + 7, y1)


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
