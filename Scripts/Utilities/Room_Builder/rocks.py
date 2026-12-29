"""Natural rock from the drawn cliff set: high ground of any shape with a rocky face, steps up it, and pools."""
import numpy as np

from drawn import drawn
from map_silver_lake import noise, shift
from room_kit import Image, flip

CLIFFS = "55_cliff_set"
STEP = 31                 # how tall one step up is
_art = {}


def _mirrored(im, down=False):
    out = Image.new("RGBA", (im.width * 2, im.height * (2 if down else 1)))
    out.paste(im, (0, 0))
    out.paste(flip(im), (im.width, 0))
    if down:
        out.paste(out.crop((0, 0, out.width, im.height)).transpose(Image.FLIP_TOP_BOTTOM), (0, im.height))
    return out


def art():
    if not _art:
        whole = drawn(CLIFFS, 1, 90)
        _art["top"] = _mirrored(whole.crop((13, 5, 77, 26)), True)
        _art["face"] = _mirrored(whole.crop((12, 29, 78, 29 + STEP)))
        _art["edge"] = whole.getpixel((45, whole.height - 1))
    return _art


def edge_of(m, by=1):
    return m & ~(shift(m, by, 0) & shift(m, -by, 0) & shift(m, 0, by) & shift(m, 0, -by))


def raise_rock(t, top, tall=STEP, paint_top=True, shade=True):
    """`top` (yes and no) becomes high ground `tall` above what is south of it. Gives back where its face is."""
    a = art()
    px = np.array(t.ground)
    if paint_top:
        flat = np.array(t.pattern(a["top"], t.w, t.h))
        px[top] = flat[top]
    face = np.array(a["face"])
    steps = max(1, round(tall / STEP))
    if shade:
        dark = (shift(top, 5, tall + 5) | shift(top, 0, tall + 4) | shift(top, 5, tall // 2)) & ~top
        px[dark] = np.round(px[dark] * 0.74 + np.array((40, 32, 64, 255)) * 0.26)
    done = np.zeros_like(top)
    for k in range(1, tall + 1):
        here = shift(top, 0, k) & ~top & ~done
        ys, xs = np.nonzero(here)
        band = min(steps - 1, (k - 1) * steps // tall)
        row = (k - 1 - band * tall // steps) * STEP // max(1, tall // steps)
        px[ys, xs] = face[min(STEP - 1, row), (xs + band * 37) % face.shape[1]]
        done |= here
    whole = top | done
    px[edge_of(whole) & (done | paint_top)] = a["edge"][:3] + (255,)
    if paint_top:
        rim = edge_of(top, 2) & ~edge_of(whole) & ~shift(done, 0, -2)
        px[rim] = (226, 200, 170, 255)
    t.ground = Image.fromarray(px)
    return done


def steps_up(t, cx, foot, wide=97, narrow=False):
    """Stone steps whose lowest tread is at `foot`. Gives back the box to leave open."""
    im = drawn(CLIFFS, 14 if narrow else 13, wide)
    x, y = round(cx - im.width / 2), round(foot - im.height)
    t.ground.alpha_composite(im, (x, y))
    side = round(im.width * (0.24 if not narrow else 0.27))
    for sx in (x, x + im.width - side):
        t.solid(sx, y + 6, side, im.height - 10)
    return x + side, y - 4, x + im.width - side, foot + 4


def boulder(t, n, cx, base, width):
    """A loose rock: 4 to 7 on the rock pool sheet, biggest first."""
    im = drawn("10_rock_pools", n, width)
    return t.build(im, cx, base, depth=max(8, round(im.height * 0.6)), inset=2)


def big_pool(t, mask, water="pool"):
    """A pool of any shape with a ring of stones round it."""
    t.fill(water, 0, 0, t.w, t.h, Image.fromarray((mask * 255).astype("uint8")))
    px = np.array(t.ground)
    a = art()
    lip = shift(mask, 0, 9) & ~shift(mask, 0, 0)
    inner = mask & ~shift(mask, 0, 9)
    px[inner] = (28, 118, 124, 255)
    px[mask & shift(mask, 0, 9) & ~shift(mask, 0, 11)] = (176, 236, 232, 255)
    px[edge_of(mask)] = a["edge"][:3] + (255,)
    t.ground = Image.fromarray(px)
    # stones round the edge, back ones first
    ys, xs = np.nonzero(edge_of(mask))
    cx, cy = xs.mean(), ys.mean()
    order = np.argsort(np.arctan2(ys - cy, xs - cx))
    spots, last = [], None
    for i in order:
        x, y = int(xs[i]), int(ys[i])
        if last is None or (x - last[0]) ** 2 + ((y - last[1]) * 1.3) ** 2 > 27 ** 2:
            spots.append((x, y))
            last = (x, y)
    for x, y in sorted(spots, key=lambda s: s[1]):
        n, w = t.rng.choice(((5, 36), (6, 30), (5, 32), (6, 34)))
        im = drawn("10_rock_pools", n, w)
        t.ground.alpha_composite(im, (x - w // 2, y - im.height // 2))
    return lip


def rough_shape(t, points, by=0.3, blur=7, seed=5):
    from map_southern_island import blob
    return blob(t, points, noise(t, 40, seed), blur, by)
