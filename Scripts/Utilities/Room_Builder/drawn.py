"""Pieces cut out of the picture sheets drawn for this game: every sheet is separate things on magenta, and a thing
is asked for by the sheet's name, its number in reading order and how wide it has to be on the map.

    py -3 Scripts/Utilities/Room_Builder/drawn.py FOLDER [sheet ...]     numbered previews
"""
import os

import numpy as np
from PIL import Image, ImageDraw

WHERE = "D:/PKM TCG LEGACY/From ChatGPT"
OWN = os.path.join(os.path.dirname(os.path.abspath(__file__)), "Own_Sheets")      # those that came by themselves
_sheets, _cut = {}, {}


def _parts(solid, step=4):
    """Every separate thing: a picture of numbers, and [(number, its box)]."""
    h, w = solid.shape[0] // step * step, solid.shape[1] // step * step
    coarse = solid[:h, :w].reshape(h // step, step, w // step, step).any(axis=(1, 3))
    marks, boxes = np.zeros(coarse.shape, dtype=int), []
    for y0, x0 in zip(*np.nonzero(coarse)):
        if marks[y0, x0]:
            continue
        k, stack, seen = len(boxes) + 1, [(y0, x0)], []
        marks[y0, x0] = k
        while stack:
            y, x = stack.pop()
            seen.append((y, x))
            for v in range(max(0, y - 1), min(coarse.shape[0], y + 2)):
                for u in range(max(0, x - 1), min(coarse.shape[1], x + 2)):
                    if coarse[v, u] and not marks[v, u]:
                        marks[v, u] = k
                        stack.append((v, u))
        ys, xs = [p[0] for p in seen], [p[1] for p in seen]
        boxes.append((k, (slice(min(ys) * step, max(ys) * step + step), slice(min(xs) * step, max(xs) * step + step))))
    full = np.zeros(solid.shape, dtype=int)
    full[:h, :w] = marks.repeat(step, 0).repeat(step, 1)
    return full, [(k, s) for k, s in boxes if (solid[s] & (full[s] == k)).sum() > 600]


def things(name):
    """The separate things on a sheet, row by row, each in its full size."""
    if name not in _sheets:
        own = "%s/%s.png" % (OWN, name)
        px = np.array(Image.open(own if os.path.exists(own) else "%s/%s.png" % (WHERE, name)).convert("RGBA"))
        r, g, b = (px[:, :, i].astype(int) for i in range(3))
        back = (r - g > 96) & (b - g > 96) & (abs(r - b) < 90)
        px[back] = 0
        labels, boxes = _parts(~back)
        rows = []
        for k, s in sorted(boxes, key=lambda b: (b[1][0].start + b[1][0].stop) / 2):
            middle = (s[0].start + s[0].stop) / 2
            for row in rows:
                if row[0][1][0].start < middle < row[0][1][0].stop:
                    row.append((k, s))
                    break
            else:
                rows.append([(k, s)])
        found = []
        for row in rows:
            for k, s in sorted(row, key=lambda b: b[1][1].start):
                im = px[s].copy()
                im[labels[s] != k] = 0
                im = Image.fromarray(im)
                found.append(im.crop(im.getbbox()))
        _sheets[name] = found
    return _sheets[name]


def reduce(im, size, colours=28, black=62):
    """Smaller, with hard edges and few colours, like everything else on the maps. `black`: how dark an outline is."""
    a = np.asarray(im, dtype=np.float32)
    solid = a[:, :, 3:] / 255
    small = np.dstack([np.asarray(Image.fromarray(ch).resize(size, Image.BOX)) for ch in np.moveaxis(np.dstack([a[:, :, :3] * solid, solid]), 2, 0)])
    cover = small[:, :, 3]
    rgb = np.clip(small[:, :, :3] / np.maximum(cover, 0.01)[:, :, None], 0, 255)
    # the dark outline must survive the shrinking
    grey = Image.fromarray(np.where(a[:, :, 3] > 0, a[:, :, :3].mean(axis=2), 255).astype(np.float32))
    dark = np.asarray(Image.fromarray((np.asarray(grey) < black).astype(np.float32)).resize(size, Image.BOX)) > 0.42
    ink = a[:, :, :3][(np.asarray(grey) < black) & (a[:, :, 3] > 0)]
    if len(ink):
        rgb[dark] = np.median(ink, axis=0)
    out = Image.fromarray(np.round(rgb).astype(np.uint8)).quantize(colours, Image.MEDIANCUT, dither=Image.NONE).convert("RGBA")
    out.putalpha(Image.fromarray(((cover > 0.5) * 255).astype(np.uint8)))
    return out


def drawn(name, number, width, height=None, colours=28):
    key = (name, number, width, height, colours)
    if key not in _cut:
        im = things(name)[number - 1]
        _cut[key] = reduce(im, (width, height or round(im.height * width / im.width)), colours)
    return _cut[key].copy()


def quarter(name, number, night=None):
    """A thing from one of the sheets drawn at exactly four times its size (701 and up, and the cottages), or its night copy."""
    key = (night or name, number, "quarter")
    if key not in _cut:
        im = things(night or name)[number - 1]
        _cut[key] = im.resize((round(im.width / 4), round(im.height / 4)), Image.NEAREST)
    return _cut[key].copy()


def crop(im, x0=0, y0=0, x1=None, y1=None):
    return im.crop((x0, y0, im.width if x1 is None else x1, im.height if y1 is None else y1))


if __name__ == "__main__":
    import sys
    for name in sys.argv[2:] or sorted(f[:-4] for f in os.listdir(WHERE) if f.endswith(".png")):
        parts = things(name)
        page = Image.new("RGB", (1500, 1100), (150, 170, 150))
        d, x, y, tall = ImageDraw.Draw(page), 6, 16, 0
        for i, im in enumerate(parts, 1):
            j = im.resize((max(1, im.width // 2), max(1, im.height // 2)), Image.LANCZOS)
            if x + j.width > 1490:
                x, y, tall = 6, y + tall + 18, 0
            page.paste(j, (x, y), j)
            d.text((x, y - 13), "%d  %dx%d" % (i, im.width, im.height), fill=(20, 0, 60))
            x, tall = x + max(j.width, 60) + 10, max(tall, j.height)
        page.crop((0, 0, 1500, min(1100, y + tall + 10))).save("%s/%s.png" % (sys.argv[1], name))
        print(name, len(parts))
