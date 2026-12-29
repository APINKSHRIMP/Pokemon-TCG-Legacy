"""Wallpaper, panelling and floors that belong to one room each, in game pixels. halls.Hall takes them by name, like
Celeste Harbour's own walls and floors."""
from random import Random

from PIL import ImageDraw

from room_kit import T, Image

HIGH = 2 * T     # a wall's height
PAPERS = {       # name -> (wall, width of a board or strip, skirting)
    "midnight": ((31, 55, 66), 12, (145, 100, 61)), "roses": ((198, 135, 140), 14, (104, 65, 57)), "market": ((120, 68, 54), 6, (69, 58, 48)),
    "pier": ((43, 90, 99), 8, (180, 131, 73)), "sage": ((135, 156, 122), 24, (94, 80, 67)), "civic": ((106, 114, 108), 18, (66, 82, 82)),
    "umber": ((132, 98, 72), 10, (58, 116, 116)), "turquoise": ((53, 158, 161), 10, (224, 102, 67)), "slate": ((69, 96, 102), 10, (144, 108, 62)),
    "sky": ((158, 200, 202), 10, (240, 242, 212)), "tiles": ((153, 196, 200), 16, (100, 132, 138)),
}
BOARDS = {       # name -> (colour, width, height, every second row shifted)
    "walnut": ((104, 75, 63), 48, 8, True), "cherry": ((169, 113, 78), 13, 48, True), "flagstones": ((117, 129, 133), 24, 16, True),
    "oak": ((158, 121, 90), 9, 36, True), "olive": ((151, 149, 126), 18, 18, False), "sandstone": ((189, 178, 154), 24, 24, False),
    "driftwood": ((172, 132, 90), 42, 9, True), "peach": ((208, 157, 112), 42, 9, True), "wet_slate": ((99, 102, 93), 42, 9, True),
    "bleached": ((224, 200, 162), 42, 9, True),
}
CHECKS = {"washroom": ((191, 219, 210), (161, 193, 193), 10), "kitchen": ((206, 226, 220), (153, 196, 200), 8)}


def tone(rgb, n):
    return tuple(max(0, min(255, c + n)) for c in rgb)


def _roses(d, w):
    for x in range(7, w, 14):
        for y in (6, 17):
            d.line((x, y, x + 2, y + 7), "#777947")
            d.line((x + 2, y + 4, x + 4, y + 2), "#57634a")
            d.ellipse((x - 2, y - 2, x + 2, y + 2), "#a94758")
            d.point((x, y), "#ffe79e")


def _stones(d, w):
    for y in range(3, 25, 7):
        for x in range(-9 * (y // 7 % 2), w, 18):
            d.rectangle((x, y, x + 16, y + 5), "#b9b49e")
            d.line((x, y, x + 16, y), "#cbc6b0")


def _glazed(d, w):
    for y in range(2, HIGH - 5, 8):
        for x in range(0, w, 8):
            d.rectangle((x, y, x + 6, y + 6), "#cee2dc" if (x + y) % 16 == 2 else "#99c4c8")


def paper(name):
    """(one repeat of the wall, the colour of its edges)."""
    base, step, edge = PAPERS[name]
    out = Image.new("RGBA", (step * 4, HIGH), base + (255,))
    d = ImageDraw.Draw(out)
    if name == "civic":
        _stones(d, out.width)
    elif name == "tiles":
        d.rectangle((0, 0, out.width, HIGH), edge)
        _glazed(d, out.width)
    else:
        for x in range(0, out.width, step):
            d.line((x, 0, x, HIGH), tone(base, -24))
            d.line((x + 1, 0, x + 1, HIGH), tone(base, 13))
    if name == "roses":
        _roses(d, out.width)
    d.line((0, 0, out.width, 0), tone(base, -18))
    d.line((0, 1, out.width, 1), tone(base, 16))
    d.rectangle((0, HIGH - 5, out.width, HIGH), edge)
    d.line((0, HIGH - 6, out.width, HIGH - 6), tone(edge, -30))
    d.line((0, HIGH - 5, out.width, HIGH - 5), tone(edge, 23))
    d.line((0, HIGH - 1, out.width, HIGH - 1), tone(edge, -30))
    return out, tone(base, -26)


def ground(name, w, h):
    """A whole floor, no two boards quite the same colour."""
    out = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(out)
    if name in CHECKS:
        light, dark, size = CHECKS[name]
        for y in range(0, h, size):
            for x in range(0, w, size):
                c = dark if (x + y) // size % 2 else light
                d.rectangle((x, y, x + size - 1, y + size - 1), tone(c, -24))
                d.rectangle((x, y, x + size - 2, y + size - 2), c)
        return out
    base, wide, high, shifted = BOARDS[name]
    rng = Random(w)
    for y in range(0, h, high):
        for x in range(-wide + (y // high % 2) * (wide // 2 if shifted else 0), w, wide):
            c = tone(base, rng.randint(-6, 6))
            d.rectangle((x, y, x + wide - 1, y + high - 1), tone(c, -21))
            d.rectangle((x + 1, y + 1, x + wide - 1, y + high - 1), c)
            d.line((x + 1, y + 1, x + wide - 2, y + 1), tone(c, 12))
            if wide > high:
                for _ in range(wide // 6):
                    a, b = x + rng.randrange(wide - 5), y + rng.randrange(2, high)
                    d.line((a, b, a + 4, b), tone(c, rng.choice([-6, 6])))
    return out
