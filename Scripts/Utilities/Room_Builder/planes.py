"""The League's planes, all made out of the one with Latias on its tail: door open with the steps down, or shut; in red,
or in blue for the one to Holon.

    python planes.py        the loose pictures the game flies with, into Image_Assets/Map_Objects/Plane
"""
import colorsys
import os

import numpy as np
from PIL import Image, ImageDraw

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


def red_wing(im):
    """The view out of the window has the plane's own wing in it."""
    px = np.array(im.convert("RGB")).astype(float)
    h, w = px.shape[:2]
    ys, xs = np.indices((h, w))
    grey = (px.max(2) - px.min(2) < 74) & (px[:, :, 2] + 6 >= px[:, :, 0])
    edge_top = np.interp(np.arange(w), [w * 0.635, w * 0.665, w * 0.71, w], [h * 0.21, h * 0.22, h * 0.335, h * 0.435])
    edge_low = np.interp(np.arange(w), [w * 0.635, w * 0.66, w * 0.705, w * 0.80, w], [h * 0.24, h * 0.36, h * 0.54, h * 0.67, h * 0.80])
    wing = grey & (xs > w * 0.635) & (ys > edge_top[None, :]) & (ys < edge_low[None, :])
    light = px.mean(2, keepdims=True) / 255
    tint = np.clip(np.concatenate([light * 175 + 88, light * 118 - 2, light * 118 + 8], 2), 0, 255)
    px[wing] = tint[wing]
    return Image.fromarray(px.astype(np.uint8)), wing


if __name__ == "__main__":
    for name, holon in (("Red", False), ("Blue", True)):
        plane(True, holon).save(os.path.join(FOLDER, name + "_Open.png"))
        plane(False, holon).save(os.path.join(FOLDER, name + ".png"))
