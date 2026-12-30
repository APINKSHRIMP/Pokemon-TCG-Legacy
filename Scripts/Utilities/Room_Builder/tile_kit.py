"""The art that was drawn for these maps in one style (sheets 701 and up): trees on the fixed tiles, ground laid from
corner tiles, jetties, and buildings that light up like their own night pictures."""
import math

import numpy as np
from PIL import Image, ImageDraw

import rocks
import town_kit
from city_kit import City, picture_of, shift
from drawn import quarter
from room_kit import T
from town_kit import recolour

INK = (52, 40, 48, 255)
SHADE = (40, 32, 64, 80)
SLOTS = ["pine" + k for k in town_kit.MOUNTAIN] + ["frost" + k for k in town_kit.MOUNTAIN]      # each three tiles wide and five tall
GREEN, PINES, BLOSSOM, PALMS = "701_trees_green_v2", "702_trees_pine_v2", "703_trees_blossom", "704_trees_palm"
BUSHES, ROCKS, LAMPS, BENCHES = "706_bushes_hedges", "707_rocks", "708_lamps", "709_benches"
LAMP = {"city": 1, "harbour": 2, "camp": 3, "paper": 4, "modern": 5}
BENCH = {"front": 1, "back": 2, "right": 3, "left": 4, "stone": 5, "stone_back": 6, "stone_right": 7, "stone_left": 8}


def glass(im, colour=(255, 236, 168, 255)):
    """The warm panes of a drawn lamp."""
    px = np.asarray(im).astype(int)
    out = np.zeros(px.shape, dtype=np.uint8)
    out[(px[:, :, 3] > 200) & (px[:, :, 0] > 220) & (px[:, :, 1] > 180) & (px[:, :, 0] > px[:, :, 2] + 18)] = colour
    return Image.fromarray(out)


def paper(im):
    """The whole of a paper lantern, but not the post it hangs on."""
    px = np.array(im)
    red = (px[:, :, 3] > 200) & (px[:, :, 0].astype(int) > 180)
    red[round(im.height * 0.55):] = False
    px[~red] = 0
    px[red, :3] = np.round(px[red, :3] * 0.6 + np.array((255, 214, 150)) * 0.4)
    return Image.fromarray(px)


def greener(c):
    """The drawn grass, in the green of the rest of the game."""
    return (c[0] * 0.84, c[1], c[2] * 0.76) if c[1] >= c[0] and c[1] > c[2] + 14 else c


def paint(t, mask, pic, rim=(150, 132, 112, 255), light=(250, 242, 224, 255)):
    px, stone = np.array(t.ground), np.array(t.pattern(pic, t.w, t.h))
    px[mask] = stone[mask]
    inner = mask & ~(shift(mask, 3, 0) & shift(mask, -3, 0) & shift(mask, 0, 3) & shift(mask, 0, -3))
    px[inner] = light
    px[rocks.edge_of(mask)] = rim
    t.ground = Image.fromarray(px)


def ellipse(t, cx, cy, rx, ry):
    ys, xs = np.indices((t.h, t.w))
    return ((xs - cx) / rx) ** 2 + ((ys - cy) / ry) ** 2 < 1


def blob(t, cx, cy, rx, ry, seed):
    return rocks.rough_shape(t, [(cx + rx * math.cos(k), cy + ry * math.sin(k)) for k in np.linspace(0, 6.28, 24)], 0.22, 7, seed)


def run_on(t, way):
    """A street that leaves the map has no kerb across its end."""
    px = np.array(t.ground)
    for edge, inside in (((slice(0, 3)), slice(32, 35)), (slice(t.h - 3, t.h), slice(t.h - 35, t.h - 32))):
        part = way[edge]
        px[edge][part] = px[inside][part]
    t.ground = Image.fromarray(px)


def keep_clear(t, spots):
    """No tree in front of anybody."""
    for x, y in spots:
        t.take(x - 16, y - 20, x + 16, y + 70)


def marks(t, *places):
    for group in places:
        for name, at in group.items():
            t.marker(name, *at)


def corners_of(tile, a, b):
    """Which corners of a tile (top left, top right, bottom left, bottom right) are of the second ground."""
    px = np.asarray(tile.convert("RGB")).astype(int)
    found = []
    for ys, xs in ((0, 0), (0, 1), (1, 0), (1, 1)):
        part = px[ys * 13:ys * 13 + 3, xs * 13:xs * 13 + 3].reshape(-1, 3).mean(axis=0)
        found.append(bool(abs(part - b).sum() < abs(part - a).sum()))
    return tuple(found)


class Ground:
    """One row of sixteen tiles: the first ground, the second, and every way they meet. Two grounds of nearly one colour can't be
    told apart by looking, so such a row takes its order from another one (`like`). `swap`: the first one is laid on the second."""
    def __init__(self, sheet, row, change=None, like=None, swap=False):
        tiles = [quarter(sheet, (row - 1) * 16 + n) for n in range(1, 17)]
        if swap:
            tiles[:2] = tiles[1], tiles[0]
        self.tiles = [recolour(im, change) if change else im for im in tiles]
        a, b = (np.asarray(im.convert("RGB")).reshape(-1, 3).mean(axis=0) for im in self.tiles[:2])
        self.order = like.order if like else [corners_of(im, a, b) for im in self.tiles[2:]]
        self.by_corner = dict(zip(self.order, self.tiles[2:]))
        self.colours = a, b

    def second(self, tile):
        """The part of a tile that is the second ground."""
        px = np.asarray(tile.convert("RGB")).astype(int)
        a, b = self.colours
        return abs(px - b).sum(axis=2) < abs(px - a).sum(axis=2)


def turned(tile):
    """Four ways to lay the same tile, two of them with fewer specks, so that no pattern shows."""
    out = Image.new("RGBA", (32, 32))
    plain = max(tile.getcolors())[1]
    for i, im in enumerate((tile, tile.transpose(Image.ROTATE_180), tile.transpose(Image.FLIP_LEFT_RIGHT), tile.transpose(Image.FLIP_TOP_BOTTOM))):
        im = im.copy()
        if i > 1:
            for y in range(4 if i == 2 else 0, 16, 8):
                im.paste(plain, (0, y, 16, y + 5))
        out.paste(im, (i % 2 * T, i // 2 * T))
    return out


class Kit(City):
    """A map made from the 701 sheets. `trees`: name -> (sheet, number); `lays`: fixed ground -> Ground, and which of its two."""
    trees_of, lays, tint = {}, {}, {}

    def __init__(self, *args, **more):
        super().__init__(*args, **more)
        first, places = town_kit.first_tiles()
        self.bank, self.slot, self.wood = first.copy(), {}, {}
        for name, (ground, which) in self.lays.items():
            x, y, _, _ = places[name]
            self.bank.paste(turned(ground.tiles[which]), (x * T, y * T))
        for slot, (name, what) in zip(SLOTS, self.trees_of.items()):
            x, y, w, h = (v * T for v in places[slot])
            im = quarter(*what)
            im = recolour(im, self.tint[name]) if name in self.tint else im
            art = Image.new("RGBA", (w, h))
            ImageDraw.Draw(art).ellipse((w // 2 - im.width // 2 + 5, h - 13, w // 2 + im.width // 2 - 5, h - 1), fill=SHADE)
            art.alpha_composite(im, ((w - im.width) // 2, h - 4 - im.height))
            self.bank.paste(art, (x, y))
            self.slot[name], self.wood[name] = slot, im.size

    def _ours(self, do, *args):
        theirs = town_kit._first["picture"]
        town_kit._first["picture"] = self.bank
        try:
            return do(*args)
        finally:
            town_kit._first["picture"] = theirs

    def fill(self, *args):
        self._ours(super().fill, *args)

    def peel(self):
        return self._ours(super().peel)

    def more_layers(self):
        return self._ours(super().more_layers)

    def first_tiles(self):
        return self.bank

    # -- things ----------------------------------------------------------------------------------------------
    def tree(self, name, cx, base, behind=False, solid=True):
        col, row = round((cx - 24) / T), round((base - 76) / T)
        self.trees.append((self.slot[name], col, row, behind))
        if solid:
            self.solid(col * T + 24 - 9, row * T + 76 - 11, 18, 9)

    def wood_of(self, kinds, where, across=34, down=26, gap=0.0, start=(6, 30)):
        """A wood in rows that lean into each other, wherever `where` says and no crown would hang over something."""
        for n, y in enumerate(range(start[1], self.h + 70, down)):
            for x in range(start[0] + (across // 2 if n % 2 else 0), self.w + 20, across):
                u, v = x + self.rng.randint(-3, 3), y + self.rng.randint(-3, 3)
                name = kinds[(n * 3 + x // across) % len(kinds)]
                wide, tall = self.wood[name]
                if where[min(self.h - 1, v), min(self.w - 1, max(0, u))] and self.rng.random() >= gap and self.free(u - wide // 2 + 4, v - tall, u + wide // 2 - 4, v + 6):
                    self.tree(name, u, v)

    def stand(self, sheet, n, x, base, depth=None, solid=True, change=None):
        """A thing with its shadow, and room kept round it."""
        im = quarter(sheet, n)
        im = change(im) if change else im
        self.shadow(im.width, x, base)
        self.build(im, x, base, depth=depth or max(8, round(im.height * 0.42)), inset=2, solid=solid)
        self.take(x - im.width / 2 - 2, base - im.height * 0.7, x + im.width / 2 + 2, base + 4)
        return im

    def shadow(self, wide, cx, base):
        self.ground.alpha_composite(Image.new("RGBA", (max(4, round(wide) - 4), 6), SHADE), (round(cx - wide / 2) + 4, round(base) - 3))

    def home(self, sheet, n, cx, base, night=None, target=None, share=0.6, size=(20, 12)):
        """A building, lit after dark the way its night picture is. Its door is in the middle."""
        im = quarter(sheet, n)
        glow = night_panes(im, quarter(sheet, n, night)) if night else None
        self.shadow(im.width, cx, base)
        self.build(im, cx, base, depth=round(im.height * share), inset=3, glow=glow)
        self.take(cx - im.width / 2 - 4, base - im.height, cx + im.width / 2 + 4, base + 14)
        if target:
            self.door(target, cx, base - 6, "below", size)
        return im

    def lamp_post(self, x, base, kind="camp", reach=2.0, energy=0.6):
        im = quarter(LAMPS, LAMP[kind])
        self.shadow(im.width, x, base)
        self.build(im, x, base, depth=7, inset=1, glow=paper(im) if kind == "paper" else glass(im))
        self.take(x - 8, base - 12, x + 8, base + 4)
        self.light(x, base - im.height + 12, reach, energy)

    def gather_lights(self, near=84):
        """Lamps that stand close together share one light: a piece of the map can only take 15 of them."""
        groups = []
        for light in sorted(self.lights, key=lambda k: -k[2]):
            home = next((g for g in groups if np.hypot(g[0][0] - light[0], g[0][1] - light[1]) < near), None)
            home.append(light) if home else groups.append([light])
        self.lights = [(sum(k[0] for k in g) / len(g), sum(k[1] for k in g) / len(g), max(g[0][2], min(2.5, g[0][2] + 0.1 * (len(g) - 1))),
                        max(g[0][3], min(0.8, g[0][3] + 0.05 * (len(g) - 1)))) for g in groups]

    def bench(self, x, base, way="front"):
        self.stand(BENCHES, BENCH[way], x, base, depth=10)

    # -- ground ----------------------------------------------------------------------------------------------
    def lay_ground(self, ground, mask):
        """Lay the second ground of a row wherever `mask` says, with the tiles where it meets the first. Gives back where it lies."""
        rows, cols = self.h // T, self.w // T
        big = np.pad(mask, T, mode="edge")
        at = big[T // 2 + T // 2::T, T // 2 + T // 2::T][:rows + 1, :cols + 1]
        lies = np.zeros((self.h, self.w), dtype=bool)
        for r in range(rows):
            for c in range(cols):
                key = (bool(at[r, c]), bool(at[r, c + 1]), bool(at[r + 1, c]), bool(at[r + 1, c + 1]))
                if not any(key):
                    continue
                if all(key):
                    k = self.rng.randrange(4)
                    if not hasattr(ground, "whole"):
                        ground.whole = turned(ground.tiles[1])
                    tile, part = ground.whole.crop((k % 2 * T, k // 2 * T, k % 2 * T + T, k // 2 * T + T)), True
                else:
                    tile = ground.by_corner[key]
                    part = ground.second(tile)
                self.ground.paste(tile, (c * T, r * T))
                lies[r * T:r * T + T, c * T:c * T + T] = part
        return lies

    def lay_shore(self, by_grass, by_stone, water, stone):
        """Water that has grass on some sides and paving on others: each edge gets the row that belongs to it."""
        big, hard = np.pad(water, T, mode="edge"), np.pad(stone, T, mode="edge")
        lies = np.zeros((self.h, self.w), dtype=bool)
        for y in range(0, self.h, T):
            for x in range(0, self.w, T):
                at = [(y + v + T, x + u + T) for v in (0, T) for u in (0, T)]
                key = tuple(bool(big[k]) for k in at)
                if not any(key):
                    continue
                row = by_stone if any(hard[k] and not big[k] for k in at) else by_grass
                tile = row.tiles[1] if all(key) else row.by_corner[key]
                self.ground.paste(tile, (x, y))
                lies[y:y + T, x:x + T] = True if all(key) else row.second(tile)
        return lies

    def bridge(self, sheet, n, x, y):
        """People go over it from left to right, behind its near railing."""
        im = quarter(sheet, n)
        wide, tall = im.size
        x0, y0, rail = x - wide // 2, y - tall // 2, tall - 17
        self.ground.alpha_composite(im, (x0, y0))
        self.over.alpha_composite(im.crop((0, rail, wide, tall)), (x0, y0 + rail))
        self.solid(x0, y0, wide, 13)
        self.solid(x0, y0 + tall - 8, wide, 8)
        self.open.append((x0 - 6, y0 + 13, x0 + wide + 6, y0 + tall - 8))
        self.take(x0 - 4, y0 - 4, x0 + wide + 4, y0 + tall + 4)

    def jetty(self, boxes, posts=()):
        """Planks on legs over the water: across the way you walk, posts along both sides."""
        whole = np.zeros((self.h, self.w), dtype=bool)
        for x0, y0, x1, y1 in boxes:
            whole[y0:y1, x0:x1] = True
        px, xs = np.array(self.ground), np.indices(whole.shape)[1]
        under = shift(whole, 0, 14) & ~whole
        px[under, :3] = np.round(px[under, :3] * 0.7 + np.array((40, 50, 80)) * 0.3)
        front = shift(whole, 0, 6) & ~whole
        px[front] = (134, 88, 56, 255)
        px[front & ~shift(whole, 0, 5) | front & (xs % 16 == 0)] = (72, 46, 40, 255)
        across, along = planks()
        for x0, y0, x1, y1 in boxes:
            tile = np.array(self.pattern(across if y1 - y0 > x1 - x0 else along, x1 - x0, y1 - y0))
            px[y0:y1, x0:x1] = tile
        rim = whole & ~(shift(whole, 1, 0) & shift(whole, -1, 0) & shift(whole, 0, 1) & shift(whole, 0, -1))
        px[rim] = (72, 46, 40, 255)
        self.ground = Image.fromarray(px)
        self.decks = whole
        pole = quarter("713_lake_jetty_v2", 7)
        for x, base in posts:
            self.build(pole, x, base, depth=6, inset=1)
        for x0, y0, x1, y1 in boxes:
            self.take(x0 - 4, y0 - 6, x1 + 4, y1 + 14)
        return whole


def planks():
    """The boards of the drawn jetty without its posts: for walking up and down, and for walking left and right."""
    im = quarter("713_lake_jetty_v2", 1).crop((7, 16, 25, 31))       # three boards, five high
    wide = Image.new("RGBA", (36, 15))
    wide.paste(im, (0, 0))
    wide.paste(im.crop((0, 5, 18, 15)), (18, 0))
    wide.paste(im.crop((0, 0, 18, 5)), (18, 10))
    return wide, wide.transpose(Image.TRANSPOSE)


def night_panes(day, night):
    """What shines in the night picture of a building: warm and brighter than anything dark about it."""
    px = np.asarray(night).astype(int)
    warm = (px[:, :, 3] > 200) & (px[:, :, 0] > 190) & (px[:, :, 1] > 140) & (px[:, :, 0] > px[:, :, 2] + 40)
    out = np.zeros(px.shape, dtype=np.uint8)
    out[warm] = px[warm]
    return Image.fromarray(out)


__all__ = ["BENCHES", "BLOSSOM", "BUSHES", "GREEN", "Ground", "Kit", "LAMPS", "PALMS", "PINES", "ROCKS", "glass", "greener", "keep_clear", "marks", "picture_of", "quarter", "recolour", "run_on", "shift"]
