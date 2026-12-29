"""Room kit: composes an indoor map from native 16x16 pixel art and writes its tile sheet and scene.

    py -3 Scripts/Utilities/Room_Builder/build_rooms.py [room ...]

Art comes from the game's own sheets and from the bought LimeZu "Modern Interiors" pack. The pack
itself may not be shared, so it stays in the PACK folder and only finished rooms go in the project.
"""
import base64
import json
import os
import re
import struct
import sys

from PIL import Image

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from shared_file import alone

PROJECT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
PACK = os.path.join(os.path.expanduser("~"), "Downloads", "PAID_FOR_INTERIORS", "1_Interiors", "16x16")
SHEETS = "Image_Assets/Map_Sheets/Image_Sheets"
SCENES = "Scenes/Map_Scenes"
T = 16
LINE = (58, 58, 80, 255)
CAP = (248, 248, 248, 255)
FRAME = 7
SIDE = 16
HEAD_ROOM = 9      # how far a head may overlap the front of the thing the player stands before

_sheets = {}


def sheet(name):
    """name: a pack theme sheet, "singles:Folder/12", "own:File" (project) or "half:File" (project, 2x art)."""
    if name in _sheets:
        return _sheets[name]
    kind, _, rest = name.partition(":")
    if kind == "own" or kind == "half":
        im = Image.open(os.path.join(PROJECT, SHEETS, rest + ".png")).convert("RGBA")
        if kind == "half":
            im = im.resize((im.width // 2, im.height // 2), Image.NEAREST)
    elif kind == "singles":
        folder, number = rest.split("/")
        where = os.path.join(PACK, "Theme_Sorter_Singles", folder)
        file = next(f for f in os.listdir(where) if f.endswith("_%s.png" % number))
        im = Image.open(os.path.join(where, file)).convert("RGBA")
    elif kind == "room":
        im = Image.open(os.path.join(PACK, "Room_Builder_subfiles", "Room_Builder_%s_16x16.png" % rest)).convert("RGBA")
    else:
        where = os.path.join(PACK, "Theme_Sorter")
        file = next(f for f in os.listdir(where) if re.sub(r"^\d+_|(_16x16)?\.png$", "", f) == name)
        im = Image.open(os.path.join(where, file)).convert("RGBA")
    _sheets[name] = im
    return im


def trim(im):
    box = im.getbbox()
    return im.crop(box) if box else im


def cut(name, x0, y0, x1, y1, trimmed=True):
    """A piece by tile coordinates (fractions allowed)."""
    im = sheet(name).crop(tuple(round(v * T) for v in (x0, y0, x1, y1)))
    return trim(im) if trimmed else im


def pick(name, x, y):
    """The whole separate sprite that covers tile coordinate (x, y)."""
    im = sheet(name)
    px = im.load()
    start = (int(x * T), int(y * T))
    if not px[start][3]:
        near = [(abs(dx) + abs(dy), start[0] + dx, start[1] + dy) for dx in range(-10, 11) for dy in range(-10, 11)
                if 0 <= start[0] + dx < im.width and 0 <= start[1] + dy < im.height and px[start[0] + dx, start[1] + dy][3]]
        start = min(near)[1:]
    seen, stack = {start}, [start]
    while stack:
        cx, cy = stack.pop()
        for nx in (cx - 1, cx, cx + 1):
            for ny in (cy - 1, cy, cy + 1):
                if (nx, ny) not in seen and 0 <= nx < im.width and 0 <= ny < im.height and px[nx, ny][3]:
                    seen.add((nx, ny))
                    stack.append((nx, ny))
    xs, ys = [p[0] for p in seen], [p[1] for p in seen]
    out = Image.new("RGBA", (max(xs) - min(xs) + 1, max(ys) - min(ys) + 1))
    to = out.load()
    for p in seen:
        to[p[0] - min(xs), p[1] - min(ys)] = px[p]
    return out


def single(folder, number):
    return trim(sheet("singles:%s/%d" % (folder, number)))


def carpet(w, h, cloth, band=(214, 172, 84, 255), pattern=True):
    """A plain carpet of any size: dark edge, a border band and a faint weave."""
    out = Image.new("RGBA", (w, h), LINE)
    out.paste(shade(cloth, 0.86), (1, 1, w - 1, h - 1))
    out.paste(band, (3, 3, w - 3, h - 3))
    out.paste(cloth, (5, 5, w - 5, h - 5))
    if pattern:
        for y in range(9, h - 9):
            for x in range(9, w - 9):
                if (x + y) % 8 == 0 and (x - y) % 8 == 0:
                    out.putpixel((x, y), shade(cloth, 1.22))
                elif (x + y) % 8 == 4 and (x - y) % 8 == 4:
                    out.putpixel((x, y), shade(cloth, 0.84))
    return out


def on_top(base, *things):
    """Small things standing on furniture: (image, x, y) with y as the line they stand on, both from the top left."""
    lift = max([0] + [i.height - y for i, x, y in things])
    out = Image.new("RGBA", (base.width, base.height + lift))
    out.alpha_composite(base, (0, lift))
    for i, x, y in things:
        out.alpha_composite(i, (x, y + lift - i.height))
    return out


def flip(im):
    return im.transpose(Image.FLIP_LEFT_RIGHT)


def shade(colour, by):
    return tuple(max(0, min(255, round(c * by))) for c in colour[:3]) + (colour[3] if len(colour) > 3 else 255,)


def stack(*rows):
    """Images laid under each other, centred."""
    w = max(i.width for i in rows)
    out = Image.new("RGBA", (w, sum(i.height for i in rows)))
    y = 0
    for i in rows:
        out.alpha_composite(i, ((w - i.width) // 2, y))
        y += i.height
    return out


def beside(*parts, gap=0):
    """Images laid side by side, standing on the same line."""
    h = max(i.height for i in parts)
    out = Image.new("RGBA", (sum(i.width for i in parts) + gap * (len(parts) - 1), h))
    x = 0
    for i in parts:
        out.alpha_composite(i, (x, h - i.height))
        x += i.width + gap
    return out


GLYPHS = {
    "A": "01110 10001 10001 11111 10001 10001 10001", "B": "11110 10001 10001 11110 10001 10001 11110",
    "C": "01111 10000 10000 10000 10000 10000 01111", "D": "11110 10001 10001 10001 10001 10001 11110",
    "E": "11111 10000 10000 11110 10000 10000 11111", "F": "11111 10000 10000 11110 10000 10000 10000",
    "G": "01111 10000 10000 10011 10001 10001 01111", "H": "10001 10001 10001 11111 10001 10001 10001",
    "I": "111 010 010 010 010 010 111", "J": "00111 00001 00001 00001 00001 10001 01110",
    "K": "10001 10010 10100 11000 10100 10010 10001", "L": "10000 10000 10000 10000 10000 10000 11111",
    "M": "10001 11011 10101 10101 10001 10001 10001", "N": "10001 11001 10101 10101 10011 10001 10001",
    "O": "01110 10001 10001 10001 10001 10001 01110", "P": "11110 10001 10001 11110 10000 10000 10000",
    "Q": "01110 10001 10001 10001 10101 10010 01101", "R": "11110 10001 10001 11110 10100 10010 10001",
    "S": "01111 10000 10000 01110 00001 00001 11110", "T": "11111 00100 00100 00100 00100 00100 00100",
    "U": "10001 10001 10001 10001 10001 10001 01110", "V": "10001 10001 10001 10001 10001 01010 00100",
    "W": "10001 10001 10001 10101 10101 11011 10001", "X": "10001 10001 01010 00100 01010 10001 10001",
    "Y": "10001 10001 01010 00100 00100 00100 00100", "Z": "11111 00001 00010 00100 01000 10000 11111",
    "0": "01110 10001 10011 10101 11001 10001 01110", "1": "010 110 010 010 010 010 111",
    "2": "01110 10001 00001 00110 01000 10000 11111", "3": "11110 00001 00001 01110 00001 00001 11110",
    "4": "10010 10010 10010 11111 00010 00010 00010", "5": "11111 10000 11110 00001 00001 10001 01110",
    "6": "01110 10000 10000 11110 10001 10001 01110", "7": "11111 00001 00010 00100 00100 01000 01000",
    "8": "01110 10001 10001 01110 10001 10001 01110", "9": "01110 10001 10001 01111 00001 00001 01110",
    "&": "01100 10010 10100 01000 10101 10010 01101", "'": "1 1 0 0 0 0 0", "-": "000 000 000 111 000 000 000",
    ".": "0 0 0 0 0 0 1", "/": "001 001 010 010 010 100 100", "$": "00100 01111 10100 01110 00101 11110 00100", ":": "0 0 1 0 1 0 0", "!": "1 1 1 1 1 0 1",
    ">": "1000 0100 0010 0001 0010 0100 1000", "<": "0001 0010 0100 1000 0100 0010 0001", " ": "000 000 000 000 000 000 000",
}


def letters(text, ink):
    """Text in the 5x7 sign alphabet."""
    grids = [GLYPHS[c].split() for c in text]
    out = Image.new("RGBA", (sum(len(g[0]) + 1 for g in grids) - 1, 7))
    x = 0
    for g in grids:
        for y, row in enumerate(g):
            for i, bit in enumerate(row):
                if bit == "1":
                    out.putpixel((x + i, y), ink)
        x += len(g[0]) + 1
    return out


def sign(text, board=(38, 98, 112, 255), ink=(255, 246, 214, 255), pad=5):
    """A name board: dark outline, a lighter top edge, light letters."""
    words = letters(text, ink)
    out = Image.new("RGBA", (words.width + pad * 2 + 2, 15), LINE)
    out.paste(board, (1, 1, out.width - 1, 14))
    out.paste(shade(board, 1.35), (1, 1, out.width - 1, 2))
    out.paste(shade(board, 0.75), (1, 13, out.width - 1, 14))
    out.alpha_composite(words, (pad + 1, 4))
    return out


def sea_window(w, h, frame=(248, 248, 248, 255), panes=2, sill=True):
    """A window on the harbour: sky, a cloud, the sea and its glitter."""
    out = Image.new("RGBA", (w, h), LINE)
    out.paste(frame, (1, 1, w - 1, h - 1))
    gx0, gy0, gx1, gy1 = 3, 3, w - 3, h - (4 if sill else 3)
    out.paste(LINE, (gx0 - 1, gy0 - 1, gx1 + 1, gy1 + 1))
    sea = gy0 + round((gy1 - gy0) * 0.58)
    for y in range(gy0, gy1):
        if y < sea:
            k = (y - gy0) / max(1, sea - gy0 - 1)
            c = tuple(round(a + (b - a) * k) for a, b in zip((112, 184, 240), (196, 232, 250)))
        else:
            k = (y - sea) / max(1, gy1 - sea - 1)
            c = tuple(round(a + (b - a) * k) for a, b in zip((62, 142, 204), (44, 112, 178)))
        out.paste(c + (255,), (gx0, y, gx1, y + 1))
    for cx, cy, cw in ((gx0 + (gx1 - gx0) // 5, gy0 + 3, 9), (gx0 + (gx1 - gx0) * 3 // 5, gy0 + 6, 12)):
        for dx in range(cw):
            for dy, inset in ((0, 3), (1, 1), (2, 0)):
                if inset <= dx < cw - inset and cx + dx < gx1 and cy + dy < sea - 1:
                    out.putpixel((cx + dx, cy + dy), (246, 251, 255, 255))
    for i, x in enumerate(range(gx0 + 2, gx1 - 3, 7)):
        y = sea + 2 + (i * 5) % max(1, gy1 - sea - 3)
        out.paste((150, 206, 238, 255), (x, y, x + 3, y + 1))
    for i in range(1, panes):
        x = gx0 + (gx1 - gx0) * i // panes
        out.paste(LINE, (x - 1, gy0, x + 2, gy1))
        out.paste(frame, (x, gy0, x + 1, gy1))
    if sill:
        out.paste(shade(frame, 0.82), (1, h - 2, w - 1, h - 1))
    return out


class Area:
    """A composed map: two pictures (under and over the people) with its solids, doors, lights and markers.
    Everything is in pixels from the top left corner."""

    def __init__(self, name, cols, rows, script=None):
        self.name, self.w, self.h = name, cols * T, rows * T
        self.script = script or name
        self.ground = Image.new("RGBA", (self.w, self.h))
        self.over = Image.new("RGBA", (self.w, self.h))
        self.solids, self.markers, self.lights, self.doors, self.people, self.fishing = [], [], [], [], [], []
        self.signs = []          # (name, text, x, y, w, h): what can be read, and where you stand to read it
        self.arrivals = set()
        self.images = []         # (name, res:// path, x, y, scale, z): pictures that stay pictures, such as a ship
        self.spawn = (self.w // 2, self.h - 40)

    # -- things ------------------------------------------------------------------------------------
    def put(self, im, x, y, over=False):
        """Flat, by its top left corner."""
        (self.over if over else self.ground).alpha_composite(im, (round(x), round(y)))

    def lay(self, im, cx, cy):
        """On the floor, centred: rugs and mats."""
        self.put(im, cx - im.width // 2, cy - im.height // 2)

    def stand(self, im, cx, base, solid=True, depth=None, width=None, tall=True):
        """Furniture standing on the line `base`. What rises above its solid part is drawn over anyone behind it."""
        x, y = round(cx - im.width / 2), round(base - im.height)
        depth = min(im.height, depth or max(12, round(im.height * 0.62)))
        cut_at = im.height - depth
        if solid and tall and cut_at > 0:
            self.put(im.crop((0, cut_at, im.width, im.height)), x, y + cut_at)
            self.put(im.crop((0, 0, im.width, cut_at)), x, y, over=True)
        else:
            self.put(im, x, y)
        if solid:
            wide = width or im.width
            self.solid(cx - wide / 2, base - depth, wide, max(4, depth - HEAD_ROOM))
        return x, y

    def solid(self, x, y, w, h):
        self.solids.append((x + w / 2, y + h / 2, w, h))

    def marker(self, name, x, y, parent="."):
        self.markers.append((name, x, y, parent))

    def person(self, name, x, y):
        """Somebody with a fixed spot of their own in Characters/<map>.json: build_rooms moves it there."""
        self.people.append((name, x, y, "."))

    def light(self, x, y, scale=1.4, energy=0.33):
        self.lights.append((x, y, scale, energy))

    def door(self, target, x, y, side="above", size=None):
        """side: "above" for the way out at the bottom, "below" for a door in the back wall."""
        self.doors.append((target, x, y, side, size or ((36, 10) if side == "above" else (28, 12))))

    # -- output ------------------------------------------------------------------------------------
    def pictures(self):
        """(layer, z, picture, the same picture with only what glows at night or None), bottom first."""
        return [("Ground", -3, self.ground, None), ("Overhead", 10, self.over, None)]

    def first_tiles(self):
        """Tiles that must keep a fixed place at the top of the sheet: a picture as wide as the sheet, or None."""
        return None

    def more_layers(self):
        """Layers laid tile by tile from first_tiles(): (layer, z, [(column, row, tile number)])."""
        return []

    def save(self, across=64):
        atlas, glow, index, layers = [], [], {}, []
        dark = Image.new("RGBA", (T, T))
        first = self.first_tiles()
        if first:
            for i in range(across * (first.height // T)):
                tile = first.crop((i % across * T, i // across * T, i % across * T + T, i // across * T + T))
                atlas.append(tile)
                glow.append(dark)
                index.setdefault((tile.tobytes(), dark.tobytes()), i)
        for layer, z, im, lit in self.pictures():
            cells = []
            for cy in range(self.h // T):
                for cx in range(self.w // T):
                    box = (cx * T, cy * T, cx * T + T, cy * T + T)
                    tile = im.crop(box)
                    data = tile.tobytes()
                    if not any(data[3::4]):
                        continue
                    shine = lit.crop(box) if lit else dark
                    key = (data, shine.tobytes())
                    if key not in index:
                        index[key] = len(atlas)
                        atlas.append(tile)
                        glow.append(shine)
                    cells.append((cx, cy, index[key]))
            if cells:
                layers.append((layer, z, cells))
        layers += self.more_layers()
        # Preserve world FX coordinates in the fixed tile bank when a large
        # town needs a wider sheet. Remap both image layers and scene cells.
        if len(atlas) > across * (4096 // T):
            old = across
            fixed = first.height // T if first else 0
            across = 128
            gap = across - old

            def expand(tiles):
                head = []
                for row in range(fixed):
                    head.extend(tiles[row*old:(row+1)*old])
                    head.extend([dark]*gap)
                return head + tiles[fixed*old:]

            def slot(i):
                return i + min(fixed, i // old) * gap

            atlas, glow = expand(atlas), expand(glow)
            layers = [(name, z, [(x, y, slot(i)) for x, y, i in cells])
                      for name, z, cells in layers]
        rows = (len(atlas) + across - 1) // across
        if rows*T > 4096:
            raise ValueError(f"{self.name} needs a larger tile bank")
        for tiles, ending in ((atlas, ""), (glow, "_Open_Lights")):
            if ending and all(tile is dark or not tile.getbbox() for tile in glow):
                continue
            out = Image.new("RGBA", (across * T, rows * T))
            for i, tile in enumerate(tiles):
                out.paste(tile, (i % across * T, i // across * T))
            out.save(os.path.join(PROJECT, SHEETS, self.name + ending + ".png"), optimize=True)
        self._scene(layers, len(atlas), across)
        self._script()
        self._people()
        self._read()

    def _scene(self, layers, count, across):
        sub, body, shapes = [], [], {}

        def shape(w, h):
            key = (round(w, 1), round(h, 1))
            if key not in shapes:
                shapes[key] = "Box_%d" % (len(shapes) + 1)
                sub.append('[sub_resource type="RectangleShape2D" id="%s"]\nsize = Vector2(%g, %g)\n' % ((shapes[key],) + key))
            return shapes[key]

        solids, doors, lights = [], [], []
        for i, (x, y, w, h) in enumerate(self.solids, 1):
            solids.append('[node name="Solid%d" type="CollisionShape2D" parent="Collision"]\nposition = Vector2(%g, %g)\nshape = SubResource("%s")\n'
                          % (i, x, y, shape(w, h)))
        for target, x, y, side, size in self.doors:
            doors.append('[node name="DoorArea_%s" type="CollisionShape2D" parent="Door Areas"]\nposition = Vector2(%g, %g)\nshape = SubResource("%s")\n'
                         'metadata/target_scene = "res://Scenes/Map_Scenes/%s.tscn"\nmetadata/spawn_side = "%s"\n'
                         % (target, x, y, shape(*size), target, side))
            if target in self.arrivals:
                doors[-1] += "disabled = true\n"
        for i, (x, y, scale, energy) in enumerate(self.lights, 1):
            lights.append('[node name="Lantern%d" type="PointLight2D" parent="LIGHTS"]\nposition = Vector2(%g, %g)\ncolor = Color(1, 0.73, 0.42, 1)\n'
                          'energy = %g\ntexture = SubResource("Glow")\ntexture_scale = %g\n' % (i, x, y, energy, scale))
        head = ['[gd_scene format=4]\n',
                '[ext_resource type="Script" path="res://Scripts/Map_Scripts/%s.gd" id="1"]' % self.script,
                '[ext_resource type="Texture2D" path="res://%s/%s.png" id="2"]' % (SHEETS, self.name),
                '[ext_resource type="PackedScene" path="res://Scenes/Objects/Player_Object_Scene.tscn" id="3"]\n']
        if lights:
            sub.append('[sub_resource type="Gradient" id="Fade"]\noffsets = PackedFloat32Array(0, 0.42, 1)\n'
                       'colors = PackedColorArray(1, 1, 1, 1, 1, 1, 1, 0.48, 1, 1, 1, 0)\n')
            sub.append('[sub_resource type="GradientTexture2D" id="Glow"]\ngradient = SubResource("Fade")\nwidth = 128\nheight = 128\n'
                       'fill = 1\nfill_from = Vector2(0.5, 0.5)\nfill_to = Vector2(1, 0.5)\n')
        tiles = "\n".join("%d:%d/0 = 0" % (i % across, i // across) for i in range(count))
        sub.append('[sub_resource type="TileSetAtlasSource" id="Atlas"]\ntexture = ExtResource("2")\n%s\n' % tiles)
        sub.append('[sub_resource type="TileSet" id="Tiles"]\nsources/0 = SubResource("Atlas")\n')
        body.append('[node name="%s" type="Node2D"]\nscript = ExtResource("1")\n' % self.name)
        body.append('[node name="TILE_MAPS" type="Node2D" parent="."]\n')
        for group in dict.fromkeys(layer.split("/")[0] for layer, _, _ in layers if "/" in layer):
            body.append('[node name="%s" type="Node2D" parent="TILE_MAPS"]\n' % group)
        for layer, z, cells in layers:
            group, _, layer = layer.rpartition("/")
            raw = struct.pack("<H", 0) + b"".join(
                struct.pack("<hhHHHH", cx, cy, 0, i % across, i // across, 0) for cx, cy, i in cells)
            body.append('[node name="%s" type="TileMapLayer" parent="TILE_MAPS%s"]\nz_index = %d\ntile_map_data = PackedByteArray("%s")\n'
                        'tile_set = SubResource("Tiles")\n' % (layer, "/" + group if group else "", z, base64.b64encode(raw).decode()))
        for i, (name, path, x, y, scale, z) in enumerate(self.images):
            head[-1:] = [head[-1].rstrip("\n"), '[ext_resource type="Texture2D" path="%s" id="picture_%d"]\n' % (path, i)]
            body.append('[node name="%s" type="Sprite2D" parent="TILE_MAPS"]\nz_index = %d\nposition = Vector2(%g, %g)\nscale = Vector2(%g, %g)\n'
                        'texture = ExtResource("picture_%d")\n' % (name, z, x, y, scale, scale, i))
        body.append('[node name="Collision" type="StaticBody2D" parent="."]\n')
        body += solids
        body.append('[node name="LIGHTS" type="Node2D" parent="."]\n')
        body += lights
        if self.fishing:
            head[-1:] = [head[-1].rstrip("\n"),
                         '[ext_resource type="Script" path="res://Scripts/Objects_And_Classes/Fishing/Fishing_Zone.gd" id="4"]\n']
            body.append('[node name="FishingAreas" type="Area2D" parent="."]\nscript = ExtResource("4")\n')
            for name, x, y, w, h in self.fishing:
                body.append('[node name="%s" type="CollisionShape2D" parent="FishingAreas"]\nposition = Vector2(%g, %g)\nshape = SubResource("%s")\n'
                            % (name, x, y, shape(w, h)))
        if self.signs:
            head[-1:] = [head[-1].rstrip("\n"),
                         '[ext_resource type="Script" path="res://Scripts/Map_Scripts/Interactables_Script.gd" id="5"]\n']
            body.append('[node name="Interactables" type="Area2D" parent="."]\nscript = ExtResource("5")\n')
            for name, _, x, y, w, h in self.signs:
                body.append('[node name="%s" type="CollisionShape2D" parent="Interactables"]\nposition = Vector2(%g, %g)\nshape = SubResource("%s")\n'
                            % (name, x, y, shape(w, h)))
        for parent in dict.fromkeys(m[3] for m in self.markers if m[3] != "."):
            body.append('[node name="%s" type="Node2D" parent="."]\n' % parent)
        for name, x, y, parent in self.markers:
            body.append('[node name="%s" type="Marker2D" parent="%s"]\nposition = Vector2(%g, %g)\n' % (name, parent, x, y))
        body.append('[node name="NPCS" type="Node2D" parent="."]\n')
        body.append('[node name="OPPONENTS" type="Node2D" parent="."]\n')
        body.append('[node name="Player" parent="." instance=ExtResource("3")]\nposition = Vector2(%g, %g)\n' % self.spawn)
        body.append('[node name="Door Areas" type="Area2D" parent="."]\n')
        body += doors
        body.append('[node name="UILAYER" type="CanvasLayer" parent="."]\n')
        with open(os.path.join(PROJECT, SCENES, self.name + ".tscn"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(head + sub + body))

    def _people(self):
        path = os.path.join(PROJECT, "NPC_and_Opponent_Data", "Characters", self.name + ".json")
        if not self.people:
            return
        with open(path, encoding="utf-8", newline="") as f:
            text = f.read()
        for name, x, y, _ in self.people:
            text, found = re.subn(r'("%s": \{.*?"at": )\[[^\]]*\]' % re.escape(name), r"\g<1>[%d, %d]" % (x, y), text, count=1, flags=re.S)
            if not found:
                raise SystemExit("%s: nobody called %s" % (self.name, name))
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(text)

    def _read(self):
        """What the signs say goes into the game's list of things to read."""
        if not self.signs:
            return
        path = os.path.join(PROJECT, "Map_Data", "Interactables_Data.json")
        with alone(path):
            with open(path, encoding="utf-8") as f:
                data = json.load(f)
            data[self.name] = {name: text for name, text, *_ in self.signs}
            with open(path, "w", encoding="utf-8", newline="\n") as f:
                f.write(json.dumps(data, ensure_ascii=False, indent="\t") + "\n")

    def _script(self):
        """The map script keeps the spawn point, so it is moved with the room."""
        path = os.path.join(PROJECT, "Scripts", "Map_Scripts", self.script + ".gd")
        with open(path, encoding="utf-8", newline="") as f:
            text = f.read()
        new = re.sub(r"(func get_default_spawn\(\) -> Vector2: return Vector2\()[^)]*\)",
                     lambda m: "%s%g, %g)" % ((m.group(1),) + self.spawn), text)
        if new != text:
            with open(path, "w", encoding="utf-8", newline="") as f:
                f.write(new)


class Room(Area):
    """One room; the floor starts at (SIDE, wall)."""

    def __init__(self, name, cols, rows, wall, floor, wall_rows=3, script=None):
        super().__init__(name, cols, rows, script)
        self.wall = wall_rows * T
        self._shell(wall, floor)

    # -- the shell ---------------------------------------------------------------------------------
    def _shell(self, wall, floor):
        w, h, face = self.w, self.h, self.wall
        g = self.ground
        fx, fy = floor
        tiles = {(i, j): sheet("room:Floors").crop(((fx + i) * T, (fy + j) * T, (fx + i + 1) * T, (fy + j + 1) * T))
                 for i in range(3) for j in range(2)}
        for y in range(face, h, T):
            for x in range(SIDE, w - SIDE, T):
                first_col, first_row = x == SIDE, y == face
                g.paste(tiles[(0, 0) if first_col and first_row else (0, 1) if first_col else (1, 0) if first_row else (1, 1)], (x, y))
        wx, wy = wall
        strip = sheet("room:Walls").crop(((wx + 1) * T, wy * 2 * T, (wx + 2) * T, (wy * 2 + 2) * T))
        self.strip = strip
        middle = Image.new("RGBA", (T, T))
        for y in range(T):
            row = 10 if self._plain(strip) else 16 + y if y < 10 else y
            middle.paste(strip.crop((0, row, T, row + 1)), (0, y))
        for x in range(0, w, T):
            g.paste(strip.crop((0, 0, T, T)), (x, 0))
            for y in range(T, face - T, T):
                g.paste(middle, (x, y))
            g.paste(strip.crop((0, T, T, T * 2)), (x, face - T))
        self._side(0, 0.80)
        self._side(1, 0.90)
        # Mitred timber or metal coping, matched to the interior finish.
        trim = {
            'Port_Silver_Hotel': (121,74,52), 'Port_Silver_Hotel_Corridor': (97,59,54),
            'Port_Silver_Restaurant': (54,93,94), 'Port_Silver_Food_Hall': (110,73,52),
            'Port_Silver_Flats': (107,107,79), 'Port_Silver_Station': (86,100,110),
            'Port_Silver_Card_Mart': (61,76,98), 'Port_Silver_Gift_Shop': (153,86,75),
            'Port_Silver_Town_Hall': (133,114,87), 'Southern_Island_Lodge': (155,117,75),
            'Southern_Island_Gift_Hut': (51,129,131), 'Southern_Island_Card_Hut': (134,99,67),
            'Southern_Island_Bait_Hut': (68,101,97),
        }.get(self.name, (55,70,98) if self.name.startswith("Neo_") else (89,74,68))
        for i,k in enumerate((0, .68, 1.48, 1.12, .94, .58, 0)):
            c = shade(trim,k) if k else LINE
            g.paste(c,(i,i,w-i,i+1))
            g.paste(c,(i,h-i-1,w-i,h-i))
            for x in (i,w-1-i):
                g.paste(c,(x,i,x+1,h-i))
        for x in range(26,w-20,48):
            for y in (2,h-5):
                g.paste(shade(trim,.52),(x,y,x+1,y+3))
                g.paste(shade(trim,1.52),(x+1,y,x+2,y+3))
        self.solid(0, 0, w, face - HEAD_ROOM)
        self.solid(0, 0, SIDE, h)
        self.solid(w - SIDE, 0, SIDE, h)
        self.solid(0, h - FRAME, w, FRAME + 9)

    @staticmethod
    def _plain(strip):
        return all(len({strip.getpixel((x, y)) for x in range(T)}) == 1 for y in (10, 16, 22))

    def _side(self, right, by):
        """A side wall seen from inside: the back wall's colours turned on their side, slanting out of the corner."""
        g, w = self.ground, self.w
        inner = SIDE - FRAME - 1
        if self._plain(self.strip):
            tones = [self.strip.getpixel((8, 8 + round(i * 22 / (inner - 1)))) for i in range(inner)]
        else:
            face = [self.strip.getpixel((x, y)) for x in range(T) for y in range(8, 24)]
            mean = tuple(round(sum(p[i] for p in face) / len(face)) for i in range(3)) + (255,)
            tones = [mean] * (inner - 1) + [self.strip.getpixel((8, 29))]
        for y in range(6, self.h):
            reach = inner if y >= self.wall - 1 else max(0, round(inner * (y - 6) / (self.wall - 7)))
            for i in range(reach):
                g.putpixel((w - FRAME - 1 - i if right else FRAME + i, y), shade(tones[i], by))
        x = w - SIDE if right else SIDE - 1
        g.paste(LINE, (x, self.wall - 1, x + 1, self.h))

    # -- on the walls ------------------------------------------------------------------------------
    def hang(self, im, cx, y):
        """On the back wall, centred on cx with its top at y."""
        self.put(im, cx - im.width // 2, y)

    def way_out(self, target, x=None, mat=None):
        """A gap in the front wall with a mat in it."""
        x = x or self.w // 2
        gap = 34
        g, h = self.ground, self.h
        g.paste((0, 0, 0, 0), (x - gap // 2, h - FRAME, x + gap // 2, h))
        for ex in (x - gap // 2 - 1, x + gap // 2):
            g.paste(LINE, (ex, h - FRAME, ex + 1, h))
        if mat:
            self.put(mat, x - mat.width // 2, h - mat.height - 1)
        self.door(target, x, h - 4)
        self.spawn = (x, h - 38)

    def wall_door(self, im, target, cx):
        """A door in the back wall."""
        self.put(im, cx - im.width // 2, self.wall - im.height)
        self.door(target, cx, self.wall - 3, "below")


class TimberRoom(Area):
    """A room built from Celeste Harbour's own hotel tiles: planks to the edge, a timber and plaster wall,
    a doormat lying on the last row of the floor. The top row stays empty for a chimney."""

    def __init__(self, name, cols, rows, script=None):
        super().__init__(name, cols, rows, script)
        self.wall = 3 * T
        inn = sheet("half:Hotel_Bar_Interior")
        planks = inn.crop((192, 112, 224, 128))
        for y in range(self.wall, self.h, T):
            for x in range(-(y // T % 2) * T, self.w, planks.width):
                self.ground.paste(planks, (x, y))
        panel, post = inn.crop((20, 0, 28, 32)), inn.crop((33, 0, 39, 32))
        for x in range(0, self.w, panel.width):
            self.ground.paste(panel, (x, T))
        for x in range(2 * T - T // 2, self.w, 3 * T):
            self.ground.paste(post, (x - post.width // 2, T))
        self.solid(0, 0, self.w, self.wall - HEAD_ROOM)
        self.solid(-T, 0, T, self.h)
        self.solid(self.w, 0, T, self.h)
        self.solid(0, self.h, self.w, T)

    hang = Room.hang
    wall_door = Room.wall_door

    def way_out(self, target, mat, x=None):
        x = x or self.w // 2
        self.put(mat, x - mat.width // 2, self.h - mat.height)
        self.door(target, x, self.h - 4)
        self.spawn = (x, self.h - 34)
