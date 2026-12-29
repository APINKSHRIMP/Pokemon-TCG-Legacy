"""Pictures of the hand-made maps' own tile layers, so that a room built here can use the very same pieces."""
import base64
import os
import re
import struct

from room_kit import PROJECT, SCENES, SHEETS, Image


def layers(scene):
    """[(name, position, scale, [(x, y, source, column, row, alternative)])]"""
    with open(os.path.join(PROJECT, SCENES, scene + ".tscn"), encoding="utf-8") as f:
        text = f.read()
    out = []
    for m in re.finditer(r'\[node name="([^"]+)" type="TileMapLayer"[^\]]*\]([\s\S]*?)(?=\n\[node)', text):
        data = re.search(r'PackedByteArray\("([^"]*)"\)', m[2])
        if not data:
            continue
        raw = base64.b64decode(data[1])
        cells = [struct.unpack_from("<hhHHHH", raw, 2 + i * 12) for i in range((len(raw) - 2) // 12)]

        def pair(key, plain):
            found = re.search(key + r" = Vector2\(([^)]*)\)", m[2])
            return tuple(float(v) for v in found[1].split(",")) if found else plain
        out.append((m[1], pair("position", (0, 0)), pair("scale", (1, 1)), cells))
    return out


def picture(scene, names, w, h, at=(0, 0), sheet="Event_Stadium_Interior"):
    """Those layers on a w x h picture, with the map's origin at `at`."""
    art = Image.open(os.path.join(PROJECT, SHEETS, sheet + ".png")).convert("RGBA")
    # twice the size, because half of the layers are drawn at half size
    out = Image.new("RGBA", (w * 2, h * 2))
    for name, pos, scale, cells in layers(scene):
        if name not in names:
            continue
        side = round(32 * abs(scale[0]))
        for x, y, _, ax, ay, alt in cells:
            tile = art.crop((ax * 16, ay * 16, ax * 16 + 16, ay * 16 + 16))
            if (scale[0] < 0) != bool(alt & 4096):
                tile = tile.transpose(Image.FLIP_LEFT_RIGHT)
            if alt & 8192:
                tile = tile.transpose(Image.FLIP_TOP_BOTTOM)
            left = pos[0] + (x * 16 * scale[0] if scale[0] > 0 else (x + 1) * 16 * scale[0])
            spot = (round((left + at[0]) * 2), round((pos[1] + y * 16 * scale[1] + at[1]) * 2))
            if -side < spot[0] < out.width and -side < spot[1] < out.height and spot[0] >= 0 and spot[1] >= 0:
                out.alpha_composite(tile.resize((side, side), Image.NEAREST), spot)
    return out.resize((w, h), Image.NEAREST)
