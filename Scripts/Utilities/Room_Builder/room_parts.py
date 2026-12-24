"""Things the pack does not have, drawn or put together in its style: counters of any width, card packs on
shelves, luggage, a departure board, the train outside the station windows, match tables."""
import os

from room_kit import CAP, LINE, PROJECT, Image, cut, letters, on_top, shade, trim

PACK_COLOURS = [(206, 66, 58), (66, 112, 196), (74, 156, 92), (226, 168, 52), (134, 84, 168), (72, 168, 176), (214, 116, 152)]


def widen(im, w, left=6, right=6):
    """The same thing at another width: both ends kept, the middle repeated."""
    if w <= left + right:
        return im
    out = Image.new("RGBA", (w, im.height))
    middle = im.crop((left, 0, im.width - right, im.height))
    x = left
    while x < w - right:
        out.paste(middle, (x, 0))
        x += middle.width
    out.paste(im.crop((0, 0, left, im.height)), (0, 0))
    out.paste(im.crop((im.width - right, 0, im.width, im.height)), (w - right, 0))
    return out


COUNTERS = {"weave": (2, 27.2, 5, 29), "wood": (1, 29.2, 4, 31), "tile": (1, 31.2, 4, 33)}


def counter(w, style="wood", *things):
    """A shop counter seen from the customer's side, with things standing on it."""
    base = widen(cut("Grocery_store", *COUNTERS[style]), w, 5, 4)
    return on_top(base, *things) if things else base


def reception(w, row=0.3):
    """The curved front desk, wide enough for a lobby."""
    whole = cut("Hospital", 5, row, 9, row + 2.6, trimmed=False)
    left, right = whole.crop((0, 0, 14, whole.height)), whole.crop((50, 0, 64, whole.height))
    middle = whole.crop((14, 0, 50, whole.height))
    middle.paste((0, 0, 0, 0), (0, 0, 36, 17))
    out = Image.new("RGBA", (w, whole.height))
    for x in range(14, w - 14, 36):
        out.paste(middle, (x, 0))
    out.paste((0, 0, 0, 0), (w - 14, 0, w, whole.height))
    out.paste(left, (0, 0))
    out.paste(right, (w - 14, 0))
    return trim(out)


def booster(colour):
    """A booster pack, 7x10."""
    c = colour + (255,)
    out = Image.new("RGBA", (7, 10), LINE)
    out.paste(c, (1, 1, 6, 9))
    out.paste(shade(c, 1.45), (1, 1, 6, 2))
    out.paste(shade(c, 0.72), (1, 8, 6, 9))
    out.paste(shade(c, 1.25), (2, 3, 5, 6))
    out.putpixel((3, 4), CAP)
    return out


def deck_box(colour):
    c = colour + (255,)
    out = Image.new("RGBA", (10, 9), LINE)
    out.paste(c, (1, 1, 9, 8))
    out.paste(shade(c, 1.35), (1, 1, 9, 3))
    out.paste(CAP, (4, 4, 6, 6))
    return out


def row_of(things, w, gap=1):
    """Things side by side along a shelf w wide, repeated until it is full."""
    out = Image.new("RGBA", (w, max(t.height for t in things)))
    x, i = 0, 0
    while x + things[i % len(things)].width <= w:
        t = things[i % len(things)]
        out.alpha_composite(t, (x, out.height - t.height))
        x += t.width + gap
        i += 1
    used = trim(out)
    even = Image.new("RGBA", (w, out.height))
    even.alpha_composite(used, ((w - used.width) // 2, out.height - used.height))
    return even


def shelves(w, *rows):
    """A standing shelf unit w wide with a row of things on every shelf (from the top)."""
    deep = [max(9, max(t.height for t in r)) + 2 for r in rows]
    h = sum(deep) + 2 * len(rows) + 6
    wood, inside = (199, 137, 84, 255), (112, 78, 72, 255)
    out = Image.new("RGBA", (w, h), LINE)
    out.paste(wood, (1, 1, w - 1, h - 3))
    out.paste(shade(wood, 1.18), (1, 1, w - 1, 4))
    y = 5
    for r, d in zip(rows, deep):
        out.paste(LINE, (2, y - 1, w - 2, y + d + 1))
        out.paste(inside, (3, y, w - 3, y + d))
        out.paste(shade(inside, 0.8), (3, y, w - 3, y + 2))
        goods = row_of(r, w - 8)
        out.alpha_composite(goods, (4, y + d - goods.height))
        y += d + 2
        out.paste(shade(wood, 1.1), (1, y - 1, w - 1, y))
    for x in (3, w - 7):
        out.paste(LINE, (x, h - 3, x + 4, h))
    out.paste((0, 0, 0, 0), (1, h - 2, 3, h))
    out.paste((0, 0, 0, 0), (7, h - 2, w - 7, h))
    out.paste((0, 0, 0, 0), (w - 3, h - 2, w - 1, h))
    out.putpixel((0, h - 1), (0, 0, 0, 0))
    out.putpixel((w - 1, h - 1), (0, 0, 0, 0))
    out.putpixel((0, h - 2), (0, 0, 0, 0))
    out.putpixel((w - 1, h - 2), (0, 0, 0, 0))
    return out


def wall_shelf(w, things):
    """One shelf fixed to the wall."""
    goods = row_of(things, w - 4)
    out = Image.new("RGBA", (w, goods.height + 4))
    out.alpha_composite(goods, (2, 0))
    out.alpha_composite(shelf_board(w), (0, goods.height))
    return out


def shelf_board(w):
    out = Image.new("RGBA", (w, 4), LINE)
    out.paste((214, 156, 96, 255), (1, 1, w - 1, 2))
    out.paste((176, 116, 74, 255), (1, 2, w - 1, 3))
    return out


def suitcase(colour, w=15, h=10):
    c = colour + (255,)
    out = Image.new("RGBA", (w, h + 3))
    out.paste(LINE, (w // 2 - 3, 0, w // 2 + 4, 3))
    out.paste((0, 0, 0, 0), (w // 2 - 2, 1, w // 2 + 3, 3))
    out.paste(LINE, (0, 3, w, h + 3))
    out.paste(c, (1, 4, w - 1, h + 2))
    out.paste(shade(c, 1.3), (1, 4, w - 1, 5))
    out.paste(shade(c, 0.72), (1, h + 1, w - 1, h + 2))
    for x in (3, w - 5):
        out.paste(shade(c, 0.6), (x, 4, x + 2, h + 2))
        out.putpixel((x, 7), (236, 206, 116, 255))
        out.putpixel((x + 1, 7), (236, 206, 116, 255))
    return out


TUBA = """
..KKKKKKKKKK....
.KYWWYYYYYYDK...
KKKKKKKKKKKKKK..
.KYYYYYYYYDDK...
..KKYYYYYDKK....
....KYYYDK......
.....KYDK.KKK...
..KKKKYDKKYYDK..
.KYYYYYDKYDKYDK.
KYDKKKYDKYK.KYK.
KYK..KYDKYK.KYK.
KYK..KYDKYK.KYK.
KYK..KYDKYDKYDK.
KYK..KYDKKYYDK..
KYDKKYYDK.KKK...
.KYYYYYDK.......
..KDDDDK........
...KKKK.........
"""


def tuba():
    inks = {"K": LINE, "Y": (240, 190, 74, 255), "W": (255, 236, 168, 255), "D": (188, 130, 56, 255)}
    rows = TUBA.split()
    out = Image.new("RGBA", (len(rows[0]), len(rows)))
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c in inks:
                out.putpixel((x, y), inks[c])
    return out


def soap_trolley():
    """The chambermaid's trolley: towels and little soaps on top, a sack of washing below."""
    metal, light = (150, 160, 186, 255), (214, 222, 236, 255)
    out = Image.new("RGBA", (30, 30))
    for x in (1, 27):
        out.paste(LINE, (x - 1, 6, x + 3, 27))
        out.paste(metal, (x, 7, x + 2, 26))
        out.paste(LINE, (x - 1, 26, x + 3, 30))
        out.paste((96, 96, 118, 255), (x, 27, x + 2, 29))
    for y in (12, 23):
        out.paste(LINE, (0, y, 30, y + 4))
        out.paste(light, (1, y + 1, 29, y + 2))
        out.paste(metal, (1, y + 2, 29, y + 3))
    out.paste((120, 126, 156, 255), (3, 16, 27, 23))
    for i, c in enumerate(((250, 250, 252, 255), (150, 196, 232, 255), (250, 250, 252, 255))):
        out.paste(LINE, (3, 2 + i * 3, 14, 6 + i * 3))
        out.paste(c, (4, 3 + i * 3, 13, 5 + i * 3))
    for i, c in enumerate(((246, 164, 190), (250, 222, 130), (160, 222, 176), (246, 164, 190))):
        x, y = 16 + i % 2 * 6, 9 - i // 2 * 4
        out.paste(LINE, (x, y - 1, x + 5, y + 3))
        out.paste(c + (255,), (x + 1, y, x + 4, y + 2))
        out.putpixel((x + 1, y), CAP)
    out.paste(LINE, (6, 15, 24, 23))
    out.paste((236, 228, 212, 255), (7, 16, 23, 23))
    out.paste((206, 194, 178, 255), (7, 20, 23, 23))
    return out


def hatbox(colour, band=(250, 244, 230)):
    c = colour + (255,)
    out = Image.new("RGBA", (12, 11))
    out.paste(LINE, (1, 0, 11, 11))
    out.paste(LINE, (0, 1, 12, 10))
    out.paste(c, (1, 4, 11, 10))
    out.paste(shade(c, 1.25), (1, 1, 11, 3))
    out.paste(LINE, (1, 3, 11, 4))
    for x in range(2, 11, 3):
        out.paste(band + (255,), (x, 5, x + 1, 9))
    return out


def led_board(lines, w, ink=(255, 184, 60, 255), late=(255, 96, 72, 255)):
    """A dark board of lit words: each line is (left text, right text, is it bad news)."""
    out = Image.new("RGBA", (w, 7 + len(lines) * 10), LINE)
    out.paste((92, 98, 122, 255), (1, 1, w - 1, out.height - 1))
    out.paste(LINE, (2, 2, w - 2, out.height - 2))
    out.paste((26, 26, 40, 255), (3, 3, w - 3, out.height - 3))
    for i, (left, right, bad) in enumerate(lines):
        out.alpha_composite(letters(left, ink), (6, 5 + i * 10))
        r = letters(right, late if bad else (120, 226, 130, 255))
        out.alpha_composite(r, (w - 6 - r.width, 5 + i * 10))
    return out


def led_number(n):
    """A lit number in a little black box."""
    out = Image.new("RGBA", (17, 13), LINE)
    out.paste((26, 26, 40, 255), (1, 1, 16, 12))
    out.alpha_composite(letters("%d" % n, (255, 96, 72, 255)), (10 if n > 1 else 11, 3))
    out.alpha_composite(letters("0", (255, 96, 72, 255)), (3, 3))
    return out


def on_ice(fish):
    """Fish laid out on a counter of ice."""
    w, h = fish.width + 6, fish.height + 14
    out = Image.new("RGBA", (w, h), LINE)
    out.paste((236, 246, 252, 255), (1, 1, w - 1, fish.height + 3))
    for x in range(2, w - 2, 5):
        for y in range(4, fish.height + 2, 6):
            out.putpixel((x + y % 3, y), (196, 222, 240, 255))
    out.paste((206, 216, 232, 255), (1, fish.height + 4, w - 1, h - 3))
    out.paste((166, 180, 206, 255), (1, h - 5, w - 1, h - 3))
    out.paste((0, 0, 0, 0), (0, h - 2, w, h))
    for x in (4, w - 9):
        out.paste(LINE, (x, h - 2, x + 5, h))
    out.alpha_composite(fish, (3, 2))
    return out


def train_side(w, h):
    """The Celeste Express standing at the platform: white, blue stripe, slightly dented."""
    out = Image.new("RGBA", (w, h), (178, 222, 248, 255))
    top, bottom = 4, h - 7
    out.paste((196, 190, 196, 255), (0, h - 5, w, h))
    out.paste((236, 200, 84, 255), (0, h - 4, w, h - 3))
    out.paste((92, 92, 112, 255), (0, bottom, w, h - 5))
    long = 118
    for x0 in range(-40, w, long + 4):
        x1 = x0 + long
        a, b = max(0, x0), min(w, x1)
        if b <= a:
            continue
        out.paste(LINE, (a, top - 1, b, bottom))
        out.paste((198, 206, 224, 255), (a, top, b, top + 2))
        out.paste((240, 244, 252, 255), (a, top + 2, b, bottom - 1))
        out.paste((54, 122, 204, 255), (a, bottom - 6, b, bottom - 3))
        for wx in range(x0 + 16, x1 - 18, 13):
            if a <= wx and wx + 9 <= b:
                out.paste(LINE, (wx, top + 4, wx + 9, top + 11))
                out.paste((104, 150, 196, 255), (wx + 1, top + 5, wx + 8, top + 10))
                out.paste((188, 224, 244, 255), (wx + 1, top + 5, wx + 4, top + 7))
        for dx in (x0 + 5, x1 - 12):
            if a <= dx and dx + 7 <= b:
                out.paste(LINE, (dx, top + 3, dx + 7, bottom - 1))
                out.paste((214, 222, 236, 255), (dx + 1, top + 4, dx + 6, bottom - 1))
                out.paste((104, 150, 196, 255), (dx + 2, top + 5, dx + 5, top + 10))
    for x, y in ((150, 9), (151, 10), (152, 10), (153, 9), (151, 11)):
        if x < w:
            out.putpixel((x, top + y), (172, 180, 204, 255))
    return out


def view_window(view, x, w, h, frame=(248, 248, 248, 255), panes=2):
    """A window looking at the part of `view` behind it."""
    out = Image.new("RGBA", (w, h), LINE)
    out.paste(frame, (1, 1, w - 1, h - 1))
    out.paste(LINE, (2, 2, w - 2, h - 3))
    glass = view.crop((x + 3, 0, x + w - 3, h - 7))
    out.paste(glass, (3, 3))
    for i in range(1, panes):
        px = 3 + (w - 6) * i // panes
        out.paste(LINE, (px - 1, 3, px + 2, h - 4))
        out.paste(frame, (px, 3, px + 1, h - 4))
    out.paste(shade(frame, 0.82), (1, h - 2, w - 1, h - 1))
    return out


def match_table(cloth, w=52, h=30, legs=True):
    """A table laid for a match: a mat, two decks and the cards in play."""
    wood = (214, 158, 100, 255)
    out = Image.new("RGBA", (w, h + 6), LINE)
    out.paste(wood, (1, 1, w - 1, h - 1))
    out.paste(shade(wood, 1.15), (1, 1, w - 1, 2))
    out.paste(shade(wood, 0.72), (1, h - 1, w - 1, h + 3))
    out.paste(shade(wood, 0.55), (1, h + 3, w - 1, h + 4))
    out.paste((0, 0, 0, 0), (0, h + 4, w, h + 6))
    for x in (3, w - 7):
        out.paste(LINE, (x, h + 4, x + 4, h + 6))
    c = cloth + (255,)
    out.paste(shade(c, 0.6), (4, 4, w - 4, h - 4))
    out.paste(c, (5, 5, w - 5, h - 5))
    mid = (h - 1) // 2
    out.paste(shade(c, 1.4), (5, mid, w - 5, mid + 1))
    back, face = (70, 104, 178, 255), (250, 240, 206, 255)

    def card(x, y, colour):
        out.paste(LINE, (x, y, x + 5, y + 6))
        out.paste(colour, (x + 1, y + 1, x + 4, y + 5))

    card(w // 2 - 2, mid - 7, face)
    card(w // 2 - 2, mid + 2, face)
    for i in range(3):
        card(w // 2 - 15 + i * 4 - 2, 5, back)
    card(8, 5, back)
    card(w - 13, h - 11, back)
    return out


def ball(size, top=(214, 62, 62, 255), low=(248, 244, 240, 255), rim=LINE):
    """A Poke Ball emblem for floors and walls."""
    out = Image.new("RGBA", (size, size))
    r = size / 2
    for y in range(size):
        for x in range(size):
            d = ((x + 0.5 - r) ** 2 + (y + 0.5 - r) ** 2) ** 0.5
            if d <= r:
                band = abs(y + 0.5 - r) < size * 0.05
                c = rim if d > r - max(1, size * 0.04) or band else top if y < r else low
                if d < size * 0.17:
                    c = rim
                if d < size * 0.115:
                    c = low
                out.putpixel((x, y), c)
    return out


def doll(name):
    return trim(Image.open(os.path.join(PROJECT, "Image_Assets", "Dolls", name + ".png")).convert("RGBA"))


def banner(w, h, cloth, emblem=None):
    """A long flag hanging on the wall."""
    c = cloth + (255,)
    out = Image.new("RGBA", (w, h), LINE)
    out.paste(c, (1, 2, w - 1, h - 1))
    out.paste((214, 172, 84, 255), (0, 0, w, 2))
    out.paste(shade(c, 1.2), (1, 2, 3, h - 1))
    out.paste(shade(c, 0.8), (w - 3, 2, w - 1, h - 1))
    for i in range(w // 2):
        for x in (i, w - 1 - i):
            out.paste((0, 0, 0, 0), (x, h - (w // 2 - i) // 2, x + 1, h))
            out.putpixel((x, max(2, h - (w // 2 - i) // 2 - 1)), LINE)
    if emblem:
        out.alpha_composite(emblem, ((w - emblem.width) // 2, (h - emblem.height) // 2 - 1))
    return out
