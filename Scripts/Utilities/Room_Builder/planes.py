"""The League's planes, all made out of the one with Latias on its tail: door open with the steps down, or shut; in red,
or in blue for the one to Holon.

    python planes.py        the loose pictures the game flies with, into Image_Assets/Map_Objects/Plane
"""
import colorsys
import os

import numpy as np
from PIL import Image, ImageDraw

FOLDER = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../Image_Assets/Map_Objects/Plane"))
CROSSING = os.path.join(FOLDER, "../Train/Plane.webp")
INK, LILAC, RED = (15, 15, 15, 255), (198, 192, 224, 255), (222, 74, 82, 255)
# in original()'s pixels
STEPS = (37, 57, 55, 88)
HULL_FOOT = 69
DOOR = (40, 45, 51, 63)             # as tall as somebody going in with a bag on their head
BLUE_TURN = 0.61


def original():
    im = Image.open(os.path.join(FOLDER, "Latias.png")).convert("RGBA")
    small = im.crop((20, 40, 380, 260))
    return small.resize((small.width // 2, small.height // 2), Image.NEAREST)


def shut(im):
    """Without the steps, and with a door where they were."""
    px = np.array(im)
    x0, y0, x1, y1 = STEPS
    px[y0:y1, x0:x1] = 0
    for y in range(DOOR[1] + 6, HULL_FOOT):
        for x in range(x0, x1):
            px[y, x] = RED if x > 52 + max(0, y - 64) and y > 54 else LILAC
    px[HULL_FOOT, x0:x1] = INK
    out = Image.fromarray(px)
    d = ImageDraw.Draw(out)
    d.rounded_rectangle(DOOR, 2, fill=(236, 236, 246, 255), outline=(66, 66, 90, 255))
    d.rectangle((DOOR[0] + 3, DOOR[1] + 3, DOOR[0] + 8, DOOR[1] + 8), fill=(74, 148, 190, 255), outline=(66, 66, 90, 255))
    d.line((DOOR[0] + 8, DOOR[1] + 11, DOOR[0] + 9, DOOR[1] + 11), fill=(66, 66, 90, 255))
    return out


def opened(im):
    """With the doorway above the steps as tall as the shut door."""
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((DOOR[0], DOOR[1], DOOR[2], DOOR[3] + 4), 2, fill=(66, 66, 90, 255))
    d.rectangle((DOOR[0] + 1, DOOR[1] + 2, DOOR[2] - 1, DOOR[3] - 1), fill=(46, 44, 74, 255))
    d.rectangle((DOOR[0], DOOR[3], DOOR[2], DOOR[3] + 4), fill=(130, 130, 130, 255))
    d.line((DOOR[0], DOOR[3], DOOR[2], DOOR[3]), fill=(32, 32, 60, 255))
    return im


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
    im = opened(original()) if door_open else shut(original())
    if holon:
        im = blue(im)
    return im.crop(im.getbbox())


def seaplane():
    """The red one on two floats, lying at the pier in Port Silver."""
    im = plane(door_open=False)
    im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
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


if __name__ == "__main__":
    for name, holon in (("Red", False), ("Blue", True)):
        plane(True, holon).save(os.path.join(FOLDER, name + "_Open.png"))
        plane(False, holon).save(os.path.join(FOLDER, name + ".png"))
    flip = plane(False).transpose(Image.FLIP_LEFT_RIGHT)
    flip.save(CROSSING, lossless=True)
