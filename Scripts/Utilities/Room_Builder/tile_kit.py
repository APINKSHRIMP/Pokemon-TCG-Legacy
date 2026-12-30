"""What the outdoor maps are made with: trees that sit on the fixed tiles (sheets 701 to 706), ground and water out of the game's
own tiles, jetties, and painted buildings that light up like their night pictures."""
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import rocks
import town_kit
from city_kit import City, lit_windows, night_glow, picture_of, shift
from drawn import drawn, quarter, things
from room_kit import T
from town_kit import ch, ramp, recolour

INK = (52, 40, 48, 255)
SHADE = (40, 32, 64, 80)
SLOTS = ["pine" + k for k in town_kit.MOUNTAIN] + ["frost" + k for k in town_kit.MOUNTAIN]      # each three tiles wide and five tall
GREEN, PINES, BLOSSOM, PALMS = "701_trees_green_v2", "702_trees_pine_v2", "703_trees_blossom", "704_trees_palm"
BUSHES, ROCKS = "706_bushes_hedges", "99_rocks"
LAMPS = "200_lamps"
LAMP = {"city": 2, "harbour": 6, "camp": 3, "paper": 5, "modern": 1}
BENCH = {"front": 7, "back": 7, "right": 17, "left": 17, "stone": 8, "stone_back": 8, "stone_right": 14, "stone_left": 14}
## how wide each thing of the painted sheets is on a map
WIDE = {
    "200_lamps": {**{n: 15 for n in range(1, 5)}, 5: 19, 6: 14, 7: 30, 8: 30, 9: 30, 13: 16, 14: 16, 17: 17},
    "276_lilies": {1: 28, 2: 28, 3: 28, 4: 26, 5: 26, 6: 25, 10: 56}, "99_rocks": {1: 14, 2: 24, 3: 42, 4: 14, 5: 24, 6: 42, 7: 14, 8: 24, 9: 42},
    "25_holon_village": {1: 114, 2: 58, 3: 202, 4: 25, 5: 86, 6: 25, 7: 38, 8: 25}, "36_lake_things": {1: 84, 5: 52, 6: 56, 7: 32, 9: 56},
    "198_market_boxes": {**{n: 26 for n in range(1, 5)}, **{n: 20 for n in range(5, 12)}, 12: 17, 13: 17}, "94_fences": {6: 44, 7: 8, 10: 44},
    "20_camp": {1: 58, 2: 58, 8: 26}, "74_camp_things": {6: 62, 9: 38, 10: 44}, "72_red_base": {9: 30}, "73_blue_base": {11: 30}, "216_caves": {5: 84},
    "22_old_city": {1: 82, 2: 96, 3: 100, 4: 104, 5: 17, 6: 17}, "80_old_city_more": {1: 98, 2: 108, 3: 98, 4: 84, 5: 60, 6: 100}, "83_red_bridges": {1: 72, 2: 72},
    "35_warehouses": {1: 132, 2: 132, 3: 132, 5: 30, 6: 32, 7: 26, 9: 24}, "207_towers": {1: 66, 2: 62, 3: 66}, "208_stations": {4: 184},
    "80b_old_city_more": {4: 80, 5: 44, 6: 98}, "81_garden": {20: 80}, "65_festival": {3: 14, 14: 46}, "37_bridges": {2: 86}, "278_ex_stalls": {1: 50, 3: 50}, "258b": {1: 17, 2: 17, 3: 17, 4: 18, 5: 18}, "26_crystal_island": {1: 78, 2: 40, 6: 120},
    "86_holon_houses": {1: 92, 2: 104, 3: 92, 4: 94, 5: 98, 6: 100}, "86b_holon_houses": {1: 80, 2: 78, 3: 84, 4: 86, 5: 84, 7: 64, 8: 84}, "88_holon_farm": {1: 96, 2: 42, 3: 56, 4: 56, 17: 22, 18: 22, 19: 22},
    "21_space": {1: 168, 4: 94}, "77_space_base": {1: 104, 2: 98, 3: 66, 4: 66, 7: 62, 10: 46, 11: 26}, "79_rocket_site": {1: 80, 2: 116, 3: 66, 5: 104},
    "76_moon_ground": {1: 46, 2: 34, 3: 28, 4: 34, 5: 22, 6: 30, 7: 18, 8: 15, 12: 74}, "91_crystal_cave": {1: 32, 3: 28},
    "202_houses_country": {n: 98 for n in range(1, 7)}, "275_castle_garden": {5: 60, 6: 60, 7: 60, 8: 22, 9: 22, 10: 30, 12: 24, 13: 52, 14: 46},
}
## the picture of a sheet after dark
AFTER_DARK = {"25_holon_village": "108_night_holon_village", "86_holon_houses": "120_night_holon_houses", "21_space": "106_night_space", "35_warehouses": "113_night_warehouses"}


WOOD = ch(32, 4.6, 38, 9, False).crop((0, 1, 96, 70))


def planks(w, h):
    """The dock's own boards: every row is one plank, right to its ends."""
    left, middle, right = WOOD.crop((0, 0, 8, 64)), WOOD.crop((8, 0, 72, 64)), WOOD.crop((WOOD.width - 8, 0, WOOD.width, 64))
    out = Image.new("RGBA", (w, h))
    for y in range(0, h, 64):
        for x in range(8, w - 8, 64):
            out.paste(middle.crop((0, 0, min(64, w - 8 - x), 64)), (x, y))
        out.paste(left, (0, y))
        out.paste(right, (w - 8, y))
    return out


def piece(sheet, n):
    """A plant from the sheets that are drawn on the tiles, or a painted thing at its own width."""
    return quarter(sheet, n) if sheet[:3] in ("701", "702", "703", "704", "705", "706") else drawn(sheet, n, WIDE[sheet][n], colours=40)


def glass(im, colour=(255, 236, 168, 255)):
    """The warm panes of a drawn lamp."""
    px = np.asarray(im).astype(int)
    out = np.zeros(px.shape, dtype=np.uint8)
    out[(px[:, :, 3] > 200) & (px[:, :, 0] > 220) & (px[:, :, 1] > 180) & (px[:, :, 0] > px[:, :, 2] + 18)] = colour
    return Image.fromarray(out)


def lit(im, colour=(255, 206, 120)):
    """The way in of a tent with a lamp on inside."""
    px = np.asarray(im).astype(int)
    dark = (px[:, :, 3] > 200) & (px[:, :, :3].max(axis=2) < 100) & (px[:, :, :3].max(axis=2) - px[:, :, :3].min(axis=2) < 60)
    ys, xs = np.indices(dark.shape)
    dark &= (abs(xs - im.width / 2) < im.width * 0.22) & (ys > im.height * 0.4) & (ys < im.height - 2)
    out = np.zeros(px.shape, dtype=np.uint8)
    out[dark] = (*colour, 255)
    return Image.fromarray(out)


def paper_windows(im):
    """The paper windows and lanterns of an old wooden house."""
    out = np.array(glass(im))
    out[:round(im.height * 0.3)] = 0
    return Image.fromarray(out)


def small_windows(sheet, n, size):
    """The blue panes of a cottage. They are found on the big drawing: at its size on a map their blue is nearly gone."""
    px = np.asarray(things(sheet)[n - 1]).astype(int)
    blue = (px[:, :, 3] > 200) & (px[:, :, 2] > px[:, :, 0] + 40) & (px[:, :, 2] > 140)
    blue[:round(len(px) * 0.55)] = False
    small = np.asarray(picture_of(blue).convert("L").resize(size, Image.BOX)) > 90
    out = np.zeros((*small.shape, 4), dtype=np.uint8)
    out[small] = (255, 226, 140, 255)
    return Image.fromarray(out)


def green_panes(im):
    """The green windows in the lower half of a white building."""
    px = np.asarray(im).astype(int)
    on = (px[:, :, 3] > 200) & (px[:, :, 1] > px[:, :, 0] + 22) & (px[:, :, 1] > px[:, :, 2] + 14)
    on[:round(im.height * 0.5)] = False
    out = np.zeros(px.shape, dtype=np.uint8)
    out[on] = (255, 226, 140, 255)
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


class Ground:
    """What a path or a street is made of: a picture that repeats, and the colours of its edge from the outside in. With `water`
    it is that water of the fixed tiles, and the colours are those of its bank: the edge, the top and the side you look at."""
    def __init__(self, pic, *edge, water=None):
        self.pic, self.edge, self.water = pic, edge, water


EARTH = Ground(recolour(ch(24, 26, 26, 28, False), lambda c: (min(255, c[0] * 1.38), c[1] * 1.3, c[2] * 1.02)), (142, 108, 66, 255), (238, 212, 158, 255), (190, 154, 102, 255))
STREET = Ground(recolour(ch(21, 64, 23, 66, False), ramp((0, (120, 104, 90)), (140, (196, 178, 150)), (190, (232, 218, 190)), (255, (250, 242, 224)))),
                (120, 104, 92, 255), (250, 244, 226, 255), (226, 212, 186, 255))
COBBLES = Ground(ch(4, 52, 8, 54, False), (120, 104, 92, 255), (250, 244, 226, 255), (226, 212, 186, 255))
LAKE = Ground(None, (132, 112, 72, 255), (222, 206, 158, 255), (150, 124, 84, 255), water="tarn")
CANAL = Ground(None, (112, 100, 96, 255), (250, 246, 232, 255), (214, 200, 174, 255), water="tarn_mid")


def softened(mask, by=4):
    """The same shape with its corners taken off."""
    big = np.pad(mask, 16, mode="edge")
    return np.asarray(picture_of(big).filter(ImageFilter.GaussianBlur(by)))[16:-16, 16:-16] > 127


## what shines on a building that has no picture for the night
SHINES = {"22_old_city": paper_windows, "80_old_city_more": paper_windows, "80b_old_city_more": paper_windows, "20_camp": lit, "74_camp_things": lit, "77_space_base": green_panes}


class Kit(City):
    """A map whose trees and bushes are the ones drawn on the tiles (sheets 701 to 706). `trees_of`: name -> (sheet, number)."""
    trees_of, tint = {}, {}

    def __init__(self, *args, **more):
        super().__init__(*args, **more)
        first, places = town_kit.first_tiles()
        self.bank, self.slot, self.wood = first.copy(), {}, {}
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
        im = piece(sheet, n)
        im = change(im) if change else im
        self.shadow(im.width, x, base)
        self.build(im, x, base, depth=depth or max(8, round(im.height * 0.42)), inset=2, solid=solid)
        self.take(x - im.width / 2 - 2, base - im.height * 0.7, x + im.width / 2 + 2, base + 4)
        return im

    def shadow(self, wide, cx, base):
        self.ground.alpha_composite(Image.new("RGBA", (max(4, round(wide) - 4), 6), SHADE), (round(cx - wide / 2) + 4, round(base) - 3))

    def home(self, sheet, n, cx, base, target=None, share=0.6, size=(20, 12)):
        """A building, lit after dark the way its night picture is. Its door is in the middle."""
        im = piece(sheet, n)
        if sheet in AFTER_DARK:
            glow = night_glow(sheet, AFTER_DARK[sheet], n, im.size)
        elif sheet == "202_houses_country":
            glow = small_windows(sheet, n, im.size)
        elif sheet in SHINES:
            glow = SHINES[sheet](im)
        else:
            glow = lit_windows(im, self.rng, 0.9, least=70)
        self.shadow(im.width, cx, base)
        self.build(im, cx, base, depth=round(im.height * share), inset=3, glow=glow)
        self.take(cx - im.width / 2 - 4, base - im.height, cx + im.width / 2 + 4, base + 14)
        if target:
            self.door(target, cx, base - 6, "below", size)
        return im

    def lamp_post(self, x, base, kind="camp", reach=2.0, energy=0.6):
        im = piece(LAMPS, LAMP[kind])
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
        self.stand(LAMPS, BENCH[way], x, base, depth=10)

    # -- ground ----------------------------------------------------------------------------------------------
    def lay_ground(self, ground, mask):
        """Lay a ground wherever `mask` says, with its edge. Gives back where it lies."""
        mask = softened(mask)
        if ground.water:
            return self._water(ground, mask)
        px, pic = np.array(self.ground), np.array(self.pattern(ground.pic, self.w, self.h))
        px[mask] = pic[mask]
        for k in range(len(ground.edge), 0, -1):
            px[mask & ~self._inside(mask, k)] = ground.edge[k - 1]
        self.ground = Image.fromarray(px)
        return mask

    @staticmethod
    def _inside(mask, k):
        """What is left of a shape with `k` pixels off all round. The edge of the map is no edge."""
        big = np.pad(mask, k + 1, mode="edge")
        out = big.copy()
        for dx, dy in ((k, 0), (-k, 0), (0, k), (0, -k), (k - 1, k - 1), (1 - k, k - 1), (k - 1, 1 - k), (1 - k, 1 - k)):
            out &= shift(big, dx, dy)
        return out[k + 1:-k - 1, k + 1:-k - 1]

    def _water(self, ground, mask):
        rim, top, side = ground.edge
        self.fill(ground.water, 0, 0, self.w, self.h, picture_of(mask))
        px = np.array(self.ground)
        dry = ~mask
        px[dry & ~self._inside(dry, 5)] = rim
        px[dry & ~self._inside(dry, 4)] = top
        px[dry & ~self._inside(dry, 1)] = rim
        big = np.pad(mask, 12, mode="edge")
        below = lambda k: shift(big, 0, k)[12:-12, 12:-12]
        px[mask & ~below(7)] = side
        px[mask & below(7) & ~below(8)] = rim
        px[mask & below(8) & ~below(10)] = (196, 228, 240, 255)
        self.ground = Image.fromarray(px)
        return mask

    def bridge(self, sheet, n, x, y):
        """People go over it from left to right, behind its near railing."""
        im = piece(sheet, n)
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
        for x0, y0, x1, y1 in boxes:
            wide, tall = x1 - x0, y1 - y0
            px[y0:y1, x0:x1] = np.array(planks(wide, tall) if tall > wide else planks(tall, wide).transpose(Image.TRANSPOSE))
        rim = whole & ~(shift(whole, 1, 0) & shift(whole, -1, 0) & shift(whole, 0, 1) & shift(whole, 0, -1))
        px[rim] = (72, 46, 40, 255)
        self.ground = Image.fromarray(px)
        self.decks = whole
        pole = piece("94_fences", 7).crop((0, 0, 8, 16))
        for x, base in posts:
            self.build(pole, x, base, depth=6, inset=1)
        for x0, y0, x1, y1 in boxes:
            self.take(x0 - 4, y0 - 6, x1 + 4, y1 + 14)
        return whole


__all__ = ["BLOSSOM", "BUSHES", "GREEN", "CANAL", "COBBLES", "EARTH", "Ground", "Kit", "LAKE", "LAMPS", "PALMS", "PINES", "ROCKS", "STREET", "glass", "greener", "keep_clear", "lit", "marks", "picture_of", "piece", "quarter", "recolour", "run_on", "shift"]
