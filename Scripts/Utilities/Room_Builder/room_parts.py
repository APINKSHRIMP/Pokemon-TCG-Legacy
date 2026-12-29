"""Things the pack does not have, drawn or put together in its style: counters of any width, card packs on
shelves, luggage, a departure board, the train outside the station windows, match tables."""
import os

from room_kit import CAP, LINE, PROJECT, Image, cut, letters, on_top, shade, trim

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


def doll(name):
    return trim(Image.open(os.path.join(PROJECT, "Image_Assets", "Dolls", name + ".png")).convert("RGBA"))
