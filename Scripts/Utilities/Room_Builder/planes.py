"""The League's planes, all made out of the one with Latias on its tail: door open with the steps down, or shut; in red,
or in blue for the one to Holon.

    python planes.py        the loose pictures the game flies with, into Image_Assets/Map_Objects/Plane
"""
import colorsys
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

FOLDER = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../Image_Assets/Map_Objects/Plane"))
VIEW = os.path.join(FOLDER, "../../Backgrounds_And_Borders/Plane_View.webp")
CROSSING = os.path.join(FOLDER, "../Train/Plane.webp")
INK, LILAC, RED = (15, 15, 15, 255), (198, 192, 224, 255), (222, 74, 82, 255)
STEPS = (37, 27, 55, 58)            # in the picture's own (doubled) pixels, from its left top corner
HULL_FOOT = 39
DOOR = (41, 20, 51, 35)
BLUE_TURN = 0.61
WING_FROM = 0.60


def original():
    im = Image.open(os.path.join(FOLDER, "Latias.png")).convert("RGBA")
    small = im.crop((20, 40, 380, 260))
    return small.resize((small.width // 2, small.height // 2), Image.NEAREST)


def shut(im):
    """Without the steps, and with a door where they were."""
    px, top = np.array(im), 30
    x0, y0, x1, y1 = STEPS
    px[y0 + top:y1 + top, x0:x1] = 0
    for y in range(DOOR[1], HULL_FOOT):
        for x in range(x0, x1):
            px[y + top, x] = RED if x > 52 + max(0, y - 34) and y > 24 else LILAC
    px[HULL_FOOT + top, x0:x1] = INK
    out = Image.fromarray(px)
    d = ImageDraw.Draw(out)
    d.rounded_rectangle((DOOR[0], DOOR[1] + top, DOOR[2], DOOR[3] + top), 2, fill=(236, 236, 246, 255), outline=(66, 66, 90, 255))
    d.rectangle((DOOR[0] + 3, DOOR[1] + 3 + top, DOOR[0] + 7, DOOR[1] + 7 + top), fill=(74, 148, 190, 255), outline=(66, 66, 90, 255))
    d.line((DOOR[0] + 7, DOOR[1] + 10 + top, DOOR[0] + 8, DOOR[1] + 10 + top), fill=(66, 66, 90, 255))
    return out


def blue(im):
    """Latios's."""
    px = np.array(im)
    for y, x in zip(*np.nonzero(px[:, :, 3])):
        r, g, b = (int(v) / 255 for v in px[y, x, :3])
        h, s, v = colorsys.rgb_to_hsv(r, g, b)
        if s > 0.35 and (h < 0.06 or h > 0.92):
            px[y, x, :3] = [round(c * 255) for c in colorsys.hsv_to_rgb((h + BLUE_TURN) % 1, s * 0.95, v * 0.92)]
    return Image.fromarray(px)


def plane(door_open=True, holon=False):
    im = original()
    if not door_open:
        im = shut(im)
    if holon:
        im = blue(im)
    im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
    return im.crop(im.getbbox())


def seaplane():
    """The red one on two floats, lying at the pier in Port Silver."""
    im = plane(door_open=False)
    out = Image.new("RGBA", (im.width, im.height + 12))
    d = ImageDraw.Draw(out)
    for x0, x1, y in ((60, 230, 136), (104, 196, 178)):
        for x in (x0 + 34, x1 - 30) if y < 150 else ():
            d.line((x, y - 26, x, y), fill=INK, width=6)
            d.line((x, y - 26, x, y), fill=(206, 206, 220, 255), width=2)
        d.rounded_rectangle((x0, y - 2, x1, y + 16), 8, fill=(240, 240, 248, 255), outline=INK, width=2)
        d.rectangle((x0 + 8, y + 8, x1 - 8, y + 11), fill=RED)
    out.alpha_composite(im)
    return out


## The wing and what hangs under it, along the outline.
WING = ((1058, 210), (1108, 212), (1133, 235), (1169, 291), (1206, 315), (1431, 360), (1664, 405), (1664, 727), (1616, 689), (1531, 623), (1381, 621), (1327, 612), (1326, 581), (1423, 545),
        (1349, 499), (1244, 502), (1178, 494), (1176, 473), (1258, 438), (1108, 336), (1108, 328), (1093, 323), (1093, 314))
WING_TINTS = ((0.0, (12, 8, 14)), (0.25, (58, 18, 34)), (0.6, (188, 58, 66)), (0.75, (222, 74, 82)), (0.86, (255, 100, 100)), (1.0, (255, 206, 196)))


def red_wing(im):
    """The view out of the window has the plane's own wing in it. Done once: afterwards it is red."""
    px = np.array(im.convert("RGB")).astype(float)
    shape = Image.new("L", im.size)
    ImageDraw.Draw(shape).polygon(WING, fill=255)
    wing = np.asarray(shape.filter(ImageFilter.MinFilter(3))) > 0
    light = px.mean(2) / 255
    red = np.stack([np.interp(light, [k for k, _ in WING_TINTS], [c[i] for _, c in WING_TINTS]) for i in range(3)], 2)
    px[wing] = red[wing]
    return Image.fromarray(px.round().astype(np.uint8))


if __name__ == "__main__":
    for name, holon in (("Red", False), ("Blue", True)):
        plane(True, holon).save(os.path.join(FOLDER, name + "_Open.png"))
        plane(False, holon).save(os.path.join(FOLDER, name + ".png"))
    flip = plane(False).transpose(Image.FLIP_LEFT_RIGHT)
    flip.resize((flip.width // 2, flip.height // 2), Image.NEAREST).save(CROSSING, lossless=True)
    view = Image.open(VIEW)
    if view.convert("RGB").getpixel((1500, 470))[2] > 150:
        red_wing(view).save(VIEW, quality=95)
