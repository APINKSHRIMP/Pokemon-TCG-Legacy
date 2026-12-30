"""The view from the plane in layers: a sky twice as wide as the drawing with nothing of the plane in it, the clouds close
by. The wing was cut out of the red picture by hand (Plane_Wing.webp). `python -B plane_view.py`; the drawing is
168_view_from_plane.png on D:."""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ART = r"D:\PKM TCG LEGACY\From ChatGPT\168_view_from_plane.png"
OUT = os.path.join(HERE, "..", "..", "..", "Image_Assets", "Backgrounds_And_Borders")
SOFT = 9
SKY_FROM = 480
HORIZON = 340
CLOUD_FADE = 90
SUN = (380, 620)
GLOW_FADE = 200
GLINTS = ((1120, 1215), (2110, 2205))
GLINT_ROWS = (335, 385)


def without(im, mask):
    """What was behind the wing: sky from further left, and below the horizon the other side of the picture, mirrored."""
    other = im.transpose(Image.FLIP_LEFT_RIGHT)
    other.paste(im.crop((0, 0, im.width - SKY_FROM, HORIZON)), (SKY_FROM, 0))
    zone = mask.filter(ImageFilter.MaxFilter(SOFT * 2 + 1)).filter(ImageFilter.GaussianBlur(SOFT * 0.4))
    a = np.asarray(zone).copy()
    a[np.asarray(mask.filter(ImageFilter.MaxFilter(7))) > 0] = 255
    return Image.composite(other, im, Image.fromarray(a))


def no_sun(im):
    """The mirrored half has the sky of the far right where its sun would be."""
    w, h = im.size
    left, right, low = w - 640, w - 340, 400
    patch = im.crop((left - 420, 0, right - 420, low))
    soft = Image.new("L", patch.size, 0)
    ImageDraw.Draw(soft).rectangle((30, 0, patch.width - 30, low - 30), fill=255)
    im.paste(patch, (left, 0), soft.filter(ImageFilter.GaussianBlur(14)))
    return im


def only_one_sun(wide):
    """Away from the sun nothing shines on the water or yellow in the sky."""
    a = np.asarray(wide).astype(float)
    x = np.arange(wide.width)
    away = (x > SUN[1]) & (x < wide.width - 260)
    evenly = np.clip(np.minimum(x - SUN[1], wide.width - 260 - x) / GLOW_FADE, 0, 1)[:, None]
    for x0, x1 in GLINTS:
        box = a[GLINT_ROWS[0]:GLINT_ROWS[1], x0:x1]
        warm = box[..., 0] > box[..., 2] * 0.62
        calm = np.median(box[~warm], axis=0)
        box[warm] = calm + (box[warm].mean(axis=1, keepdims=True) - box[warm].mean()) * 0.12
    for y in range(HORIZON - 70):
        glowing = a[y].copy()
        yellow = away & (a[y, :, 0] - a[y, :, 2] > np.median((a[y, :, 0] - a[y, :, 2])[away]) + 22)
        if yellow.any() and (away & ~yellow).any():
            a[y, yellow] = np.median(a[y, away & ~yellow], axis=0)
            a[y] = glowing + (a[y] - glowing) * evenly
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def close_clouds(wide):
    a = np.asarray(wide.convert("RGB")).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    y = np.arange(wide.height)[:, None]
    cloud = (r > 118) & (g > 130) & (b > 170) & (y > wide.height * 0.7)
    m = Image.fromarray((cloud * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(5)).filter(ImageFilter.MaxFilter(3))
    out = wide.convert("RGBA")
    a = np.asarray(m) * np.clip((y - wide.height * 0.7) / CLOUD_FADE, 0, 1)
    out.putalpha(Image.fromarray(a.astype(np.uint8)))
    return out.crop((0, int(wide.height * 0.7), wide.width, wide.height))


def main():
    im = Image.open(ART).convert("RGB")
    im = im.resize((1664, round(im.height * 1664 / im.width)), Image.LANCZOS) if im.width != 1664 else im
    wing = Image.open(os.path.join(OUT, "Plane_Wing.webp"))
    plain = without(im, wing.getchannel("A"))
    wide = Image.new("RGB", (im.width * 2, im.height))
    wide.paste(plain, (0, 0))
    wide.paste(no_sun(plain.transpose(Image.FLIP_LEFT_RIGHT)), (im.width, 0))
    wide = only_one_sun(wide)
    wide.save(os.path.join(OUT, "Plane_View.webp"), quality=90, method=6)
    close_clouds(wide).save(os.path.join(OUT, "Plane_Clouds.webp"), quality=88, method=6)


if __name__ == "__main__":
    main()
