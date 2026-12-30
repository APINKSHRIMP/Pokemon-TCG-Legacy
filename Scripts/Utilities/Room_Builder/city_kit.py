"""Streets that bend, drawn buildings with lit windows, quays and whatever else a town of drawn pieces needs."""
import math

import numpy as np
from PIL import ImageDraw

from drawn import drawn, things
from map_silver_lake import noise, picture_of, rough, shift
from room_kit import Image, flip
from town_kit import ASPHALT, PAINT, Town, ch, soften, split_shadow

PAVING = soften(ch(24, 44, 26, 46, False), 0.6)
HALF, WALK = 40, 28         # half a road, and the pavement along it
STREET = "31_city_street"


def curve(points, rounds=4):
    """The same line without its corners."""
    for _ in range(rounds):
        out = [points[0]]
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            out += [(x0 * 0.75 + x1 * 0.25, y0 * 0.75 + y1 * 0.25), (x0 * 0.25 + x1 * 0.75, y0 * 0.25 + y1 * 0.75)]
        points = out + [points[-1]]
    return points


def along(line, every, start=0):
    """Spots each `every` pixels along a line: (x, y, dx, dy) with the way it goes."""
    out, left = [], start
    for (x0, y0), (x1, y1) in zip(line, line[1:]):
        far = math.hypot(x1 - x0, y1 - y0)
        while far and left <= far:
            k = left / far
            out.append((x0 + (x1 - x0) * k, y0 + (y1 - y0) * k, (x1 - x0) / far, (y1 - y0) / far))
            left += every
        left -= far
    return out


def night_glow(day, night, n, size):
    """What shines on the night copy of a drawn building: the warm yellow in it that is another colour by day."""
    a, b = (np.asarray(things(sheet)[n - 1].resize(size, Image.BOX)).astype(int) for sheet in (day, night))
    warm = (a[:, :, 3] > 128) & (b[:, :, 0] > 185) & (b[:, :, 0] > b[:, :, 2] + 60) & (a[:, :, 2] > a[:, :, 0] - 40)
    out = np.zeros(b.shape, dtype=np.uint8)
    out[warm] = (255, 224, 140, 255)
    out[warm & (b[:, :, 1] > 215)] = (255, 240, 184, 255)
    return Image.fromarray(out)


def slabs(rng):
    """The big grey flags of the quays, the squares and the car parks."""
    size = 32
    out = Image.new("RGBA", (size * 6, size * 6))
    for j in range(6):
        for i in range(6):
            im = drawn("34_quay_set", rng.choice((12, 12, 13, 14, 15, 16, 17, 18)), size, size).convert("RGB").convert("RGBA")
            out.paste(im, (i * size, j * size))
    return soften(out, 0.55)


def lit_windows(im, rng, share=0.6, top=0.2, least=110):
    """What glows at night: the blue panes of a drawn building, some of them. `least`: how blue a pane has to be."""
    px = np.asarray(im).astype(int)
    r, g, b, a = (px[:, :, i] for i in range(4))
    pane = (a > 200) & (b > r + 60) & (b > least) & (g < b - 6)
    pane[:round(im.height * top)] = False
    out = np.zeros(px.shape, dtype=np.uint8)
    seen = np.zeros(pane.shape, dtype=bool)
    for y0, x0 in zip(*np.nonzero(pane)):
        if seen[y0, x0]:
            continue
        stack, part = [(y0, x0)], []
        seen[y0, x0] = True
        while stack:
            y, x = stack.pop()
            part.append((y, x))
            for v, u in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= v < pane.shape[0] and 0 <= u < pane.shape[1] and pane[v, u] and not seen[v, u]:
                    seen[v, u] = True
                    stack.append((v, u))
        ys, xs = [p[0] for p in part], [p[1] for p in part]
        wide, tall = max(xs) - min(xs) + 1, max(ys) - min(ys) + 1
        if len(part) < 6 or wide > 46 or tall > 26 or len(part) < wide * tall * 0.4 or rng.random() > share:
            continue
        for y, x in part:
            out[y, x] = (255, 236, 168, 255) if (x + y) % 9 < 3 else (250, 208, 108, 255)
    return Image.fromarray(out)


class City(Town):
    """A town made of masks: where the roads, the pavements and the land are, as arrays of yes and no."""
    paving = PAVING

    def start(self):
        none = np.zeros((self.h, self.w), dtype=bool)
        self.where = {k: none.copy() for k in ("land", "road", "walk", "slab", "shut")}
        self.busy = none.copy()
        self.roads = []
        self.fronts = []
        self.shoals = []

    def drawing(self, *draws):
        """Yes where any of these is: ("line", points, width), ("box", x0, y0, x1, y1), ("round", x0, y0, x1, y1), ("shape", points)."""
        im = Image.new("L", (self.w, self.h), 0)
        d = ImageDraw.Draw(im)
        for kind, *what in draws:
            if kind == "line":
                points, wide = what
                # a round brush all the way along: joined-up straight pieces leave cracks on the outside of a bend
                for x, y, _, _ in along(points, 3) + [(*points[-1], 0, 0)]:
                    d.ellipse((x - wide / 2, y - wide / 2, x + wide / 2, y + wide / 2), fill=255)
            elif kind == "box":
                d.rectangle(what, fill=255)
            elif kind == "round":
                d.ellipse(what, fill=255)
            else:
                d.polygon(what[0], fill=255)
        return np.asarray(im) > 0

    def road(self, points, half=HALF, walk=WALK, dashes=True):
        line = curve(points)
        self.roads.append((line, half, dashes))
        self.where["road"] |= self.drawing(("line", line, half * 2))
        self.where["walk"] |= self.drawing(("line", line, (half + walk) * 2))

    def lay_streets(self, slab):
        """Paint the pavements, the slabs and the roads, each with its kerb."""
        w = self.where
        w["walk"] &= ~w["road"]
        w["slab"] &= ~w["road"]
        w["walk"] &= ~w["slab"]
        px = np.array(self.ground)
        stone, big = np.array(self.pattern(self.paving, self.w, self.h)), np.array(self.pattern(slab, self.w, self.h))
        px[w["walk"]] = stone[w["walk"]]
        px[w["slab"]] = big[w["slab"]]
        px[w["road"]] = ASPHALT
        hard = w["walk"] | w["slab"]
        both = hard | w["road"]

        def ring(m, by):
            return m & ~(shift(m, by, 0) & shift(m, -by, 0) & shift(m, 0, by) & shift(m, 0, -by))
        kerb = ring(hard, 1)
        by_road = shift(w["road"], 1, 0) | shift(w["road"], -1, 0) | shift(w["road"], 0, 1) | shift(w["road"], 0, -1)
        px[kerb & ~by_road] = (112, 118, 116, 255)
        near = np.zeros_like(kerb)
        for k in range(1, 5):
            near |= shift(w["road"], k, 0) | shift(w["road"], -k, 0) | shift(w["road"], 0, k) | shift(w["road"], 0, -k)
        px[near & hard] = (206, 212, 214, 255)
        px[by_road & hard] = (92, 98, 108, 255)
        px[ring(w["road"], 2) & shift(hard, 0, 1) | ring(w["road"], 2) & shift(hard, 0, 2)] = (72, 78, 88, 255)
        self.ground = Image.fromarray(px)
        d = ImageDraw.Draw(self.ground)
        for line, half, dashes in self.roads:
            if dashes:
                for x, y, dx, dy in along(line, 44, 30):
                    if not self.junction(x, y, line):
                        d.line((x - dx * 9, y - dy * 9, x + dx * 9, y + dy * 9), fill=PAINT, width=3)
        self.hard = both

    def junction(self, x, y, line, reach=96):
        """Is another road's middle line near here?"""
        return any(other is not line and min((x - u) ** 2 + (y - v) ** 2 for u, v in other[::3] + [other[-1]]) < reach ** 2 for other, _, _ in self.roads)

    def zebra(self, n, x, half=HALF):
        """A crossing over road `n` where it passes x (its stripes lie along the road)."""
        line = self.roads[n][0]
        at = min(along(line, 4), key=lambda p: abs(p[0] - x))
        cx, cy, dx, dy = at
        d = ImageDraw.Draw(self.ground)
        for k in range(-half + 9, half - 4, 14):
            mx, my = cx - dy * k, cy + dx * k
            d.polygon([(mx - dx * 15 - dy * 4, my - dy * 15 + dx * 4), (mx + dx * 15 - dy * 4, my + dy * 15 + dx * 4),
                       (mx + dx * 15 + dy * 4, my + dy * 15 - dx * 4), (mx - dx * 15 + dy * 4, my - dy * 15 - dx * 4)], fill=PAINT)
        self.take(cx - 30, cy - half - WALK, cx + 30, cy + half + WALK)

    # -- room for things -----------------------------------------------------------------------------
    def take(self, x0, y0, x1, y1):
        self.busy[max(0, round(y0)):max(0, round(y1)), max(0, round(x0)):max(0, round(x1))] = True

    def free(self, x0, y0, x1, y1):
        return not self.busy[max(0, round(y0)):round(y1), max(0, round(x0)):round(x1)].any()

    def front(self, im, cx, base, depth=None, target=None, share=0.6, top=0.2, size=(30, 14), path=30, glow=None):
        """A building with a path from its door to the pavement."""
        x0, y0 = round(cx - path / 2), base - 6
        column = self.hard_later[base:base + 160, x0 + path // 2] if path else np.zeros(0)
        hits = np.nonzero(column)[0]
        if path and len(hits):
            self.paths.append((x0, y0, x0 + path, base + int(hits[0]) + 2))
        self.fronts.append((im, cx, base, depth or round(im.height * 0.8), glow or lit_windows(im, self.rng, share, top)))
        self.take(cx - im.width / 2 - 6, base - im.height - 4, cx + im.width / 2 + 6, base + 12)
        if path:
            self.take(x0 - 4, base, x0 + path + 4, base + 60)
        if target:
            self.door(target, cx, base - 6, "below", size)

    def put_up(self):
        """The buildings, from the back to the front: each hides whatever stands behind it, copings, lights and all."""
        for im, cx, base, depth, glow in sorted(self.fronts, key=lambda f: f[2]):
            shade = Image.new("RGBA", (im.width + 8, 12), (0, 0, 0, 0))
            ImageDraw.Draw(shade).rounded_rectangle((4, 0, im.width + 7, 8), 4, fill=(40, 32, 64, 80))
            self.ground.alpha_composite(shade, (round(cx - im.width / 2), base - 5))
            body, at = split_shadow(im)[0].getchannel("A").point(lambda v: 255 * (v > 0)), (round(cx - im.width / 2), round(base - im.height))
            for behind in (self.over, self.glow_ground, self.glow_over):
                behind.paste((0, 0, 0, 0), at, body)
            self.build(im, cx, base, depth, inset=2, glow=glow)

    def thing(self, im, cx, base, depth=None, **more):
        x, y = self.build(im, cx, base, depth or max(8, round(im.height * 0.5)), **more)
        self.take(x - 2, y + im.height * 0.3, x + im.width + 2, base + 4)

    def street_lamp(self, x, base, double=False, reach=2.3, energy=0.62):
        im = drawn(STREET, 2 if double else 1, 34 if double else 14)
        px = np.asarray(im).astype(int)
        glass = (px[:, :, 3] > 200) & (px[:, :, 2] > 150) & (px[:, :, 2] > px[:, :, 0] + 14)
        glow = np.zeros(px.shape, dtype=np.uint8)
        glow[glass] = (255, 240, 184, 255)
        self.build(im, x, base, depth=8, inset=im.width // 2 - 4, glow=Image.fromarray(glow))
        self.take(x - 8, base - 12, x + 8, base + 3)
        self.light(x, base - im.height + 16, reach, energy)

    def light_streets(self, every=172):
        """Lamps down both sides of every road, turn and turn about."""
        for line, half, _ in self.roads:
            for i, (x, y, dx, dy) in enumerate(along(line, every, 60)):
                side = 1 if i % 2 else -1
                far = half + 9
                u, v = x - dy * far * side, y + dx * far * side
                if v < y and abs(dx) > 0.5:
                    v -= 2
                else:
                    v += 6
                if 12 < u < self.w - 12 and 60 < v < self.h and self.where["walk"][min(self.h - 1, round(v)), round(u)] and self.free(u - 7, v - 8, u + 7, v + 2):
                    self.street_lamp(u, round(v))

    def grow(self, kinds, x0, y0, x1, y1, across=70, down=60, chance=1.0, keep=26, loose=9, tall=58):
        """Trees over a stretch of grass, never into each other or anything else. tall: how much room one needs behind its foot."""
        row = 0
        y = y0
        while y <= y1:
            x = x0 + (across // 2 if row % 2 else 0)
            while x <= x1:
                u, v = x + self.rng.randint(-loose, loose), y + self.rng.randint(-loose, loose)
                if self.rng.random() < chance and self.green(u - 14, v - 10, u + 14, v + 4) and self.free(u - keep, v - tall, u + keep, v + 6):
                    self.tree(self.rng.choice(kinds), u, v)
                    self.take(u - keep, v - tall, u + keep, v + 6)
                x += across
            y += down
            row += 1

    def green(self, x0, y0, x1, y1):
        ys, xs = slice(max(0, round(y0)), round(y1)), slice(max(0, round(x0)), round(x1))
        return self.grass[ys, xs].all() and self.grass[ys, xs].size > 0

    def plant(self, name, x, y, keep=26):
        self.tree(name, x, y)
        self.take(x - keep, y - 58, x + keep, y + 6)


def quay_wall(t, top, tall=26, level=None):
    """The stone face of high ground that was built, not grown. Gives back where it is. `level`: ground as high that
    has no wall of this kind."""
    whole = top if level is None else top | level
    face = drawn("34_quay_set", 5, 94)
    strip = face.crop((4, face.height - tall - 2, 90, face.height - 2))
    rim = face.crop((4, 1, 90, 9))
    wall = np.array(t.pattern(strip, t.w, tall))
    lip = np.array(t.pattern(rim, t.w, 8))
    px = np.array(t.ground)
    dark = shift(top, 0, tall + 5) & ~whole
    px[dark] = np.round(px[dark] * 0.72 + np.array((40, 32, 64, 255)) * 0.28)
    done = np.zeros_like(top)
    for k in range(1, tall + 1):
        here = shift(top, 0, k) & ~whole & ~done
        ys, xs = np.nonzero(here)
        px[ys, xs] = wall[k - 1, xs]
        done |= here
    for k in range(8):
        here = top & shift(~whole, 0, -(k + 1)) & ~(shift(~whole, 0, -k) if k else np.zeros_like(top))
        ys, xs = np.nonzero(here)
        px[ys, xs] = lip[7 - k, xs]
    for dx in (1, -1):
        for k in range(1, 7):
            here = top & shift(~whole, dx * k, 0)
            px[here & (px[:, :, 3] > 0) & ~shift(~whole, dx * (k - 1), 0)] = (222, 226, 236, 255) if k > 1 else (52, 48, 74, 255)
    t.ground = Image.fromarray(px)
    return done


__all__ = ["City", "HALF", "WALK", "PAVING", "along", "curve", "drawn", "flip", "lit_windows", "noise", "picture_of", "quay_wall", "rough", "shift", "slabs", "split_shadow"]
