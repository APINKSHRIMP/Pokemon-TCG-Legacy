"""The desert on the phone, drawn from its real map: Image_Assets/Map_Maps/EX_Desert.png, half a picture pixel for each world pixel.

    python phone_desert.py
"""
from PIL import Image, ImageChops, ImageDraw

import area_desert as real
from phone_maps import Sheet, grown

HALF = 0.25
OUT = str(real.ROOT / "Image_Assets/Map_Maps") + "/"
INK = (72, 40, 48)
SAND, DUNE = (246, 212, 146), (232, 188, 118)
ROCK, ROCK_TOP, DEEP = (206, 88, 66), (240, 168, 118), (74, 24, 50)
ROAD, ROAD_EDGE = (252, 238, 206), (196, 156, 108)
GREEN, POOL = (128, 196, 96), (92, 176, 224)
MOON = {"sand": (214, 210, 214), "rim": (140, 140, 166), "mesas": (190, 192, 210), "crown": (140, 140, 166)}
ICONS = (("stage", *real.SUN, (240, 166, 40)), ("stage", *real.RAIN, (72, 120, 200)), ("basket", 650, 520, None), ("pick", 520, 900, None), ("stall", 960, 1490, None),
         ("oars", 330, 1390, None), ("bird", 1610, 640, None), ("cards", real.COURT[0], 1030, None), ("jets", 1270, 1520, (226, 74, 66)), ("home", 1226, 360, None))
TOMB_COLOURS = {"EX_Tomb_Rock": (196, 132, 74), "EX_Tomb_Steel": (120, 128, 148), "EX_Tomb_Ice": (110, 186, 232)}


def desert():
    t = real.desert()
    s = Sheet("EX_Desert", round(real.W * HALF), round(real.H * HALF), HALF)

    def shape(name, least=110):
        return Image.fromarray(t.phone[name].astype("uint8") * 255).resize((s.w, s.h), Image.BOX).point(lambda v: 255 * (v > least))

    def lay(mask, colour, edge=INK):
        s.im.paste(edge, (0, 0), grown(mask, 1))
        s.im.paste(colour, (0, 0), mask)
    land = shape("land")
    s.shore(land, INK)
    s.im.paste(SAND, (0, 0), land)
    for _ in range(260):
        x, y = s.rng.randrange(s.w - 6), s.rng.randrange(s.h)
        if land.getpixel((x, y)) and land.getpixel((x + 5, y)):
            s.d.line((x, y, x + 4, y), fill=DUNE)
    moon = Image.new("L", (s.w, s.h))
    ImageDraw.Draw(moon).ellipse((*s.at(real.SPACE_ROAD - 250, -260), *s.at(real.SPACE_ROAD + 250, 250)), fill=255)
    s.im.paste(MOON["sand"], (0, 0), moon)
    lay(shape("green"), GREEN, (84, 140, 64))
    lay(shape("pool"), POOL, (48, 104, 160))
    lay(shape("road", 90), ROAD, ROAD_EDGE)
    lay(shape("hole"), DEEP)
    for name, colour in (("rim", ROCK), ("mesas", ROCK_TOP), ("crown", ROCK)):
        lay(shape(name), colour)
        s.im.paste(MOON[name], (0, 0), ImageChops.multiply(shape(name), moon))
    bridge(s)
    tower(s)
    for name, (x, base) in real.TOMBS.items():
        tomb(s, name, x, base)
    for what, x, y, paint in ICONS:
        s.icon(what, x, y, paint=paint)
    return s


def bridge(s):
    x0, x1, y = real.BRIDGE
    s.d.rectangle((*s.at(x0, y - 28), *s.at(x1, y + 24)), fill=(200, 140, 84), outline=INK)
    for x in range(s.at(x0)[0] + 5, s.at(x1)[0], 5):
        s.d.line((x, s.at(y - 28)[0] + 1, x, s.at(y + 24)[0] - 1), fill=(160, 104, 60))


def tower(s):
    x, base = s.at(*real.TOWER)
    s.d.polygon([(x - 10, base), (x - 8, base - 34), (x - 8, base - 40), (x - 4, base - 36), (x, base - 38), (x + 4, base - 42), (x + 8, base - 40), (x + 10, base)], fill=(226, 222, 208), outline=INK)
    s.d.rectangle((x - 2, base - 8, x + 2, base - 1), fill=INK)
    for y in (base - 28, base - 18):
        s.d.line((x, y, x, y + 3), fill=INK)


def tomb(s, name, x, base):
    x, base = s.at(x, base)
    s.d.polygon([(x - 17, base), (x - 16, base - 12), (x - 9, base - 23), (x + 9, base - 23), (x + 16, base - 12), (x + 17, base)], fill=TOMB_COLOURS[name], outline=INK)
    s.d.rectangle((x - 5, base - 13, x + 5, base), fill=(236, 226, 204), outline=INK)
    s.d.line((x, base - 12, x, base - 1), fill=INK)
    s.pins.append((name, x * 2, base * 2))


if __name__ == "__main__":
    desert().save(OUT)
