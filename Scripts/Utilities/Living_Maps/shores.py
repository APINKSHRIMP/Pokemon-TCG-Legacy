"""What the water of every outdoor map does, a pixel for a pixel: Map_Data/Living/<map>_Shore.png and .json, read by
Living_Shores.gd and drawn by the LIVING WATER part of World_Time_Grade.gdshader.

    python Scripts/Utilities/Living_Maps/shores.py SURVEY_FOLDER [MAP ...]

SURVEY_FOLDER holds what Dev_Check --survey saved: do that again first after a map has changed, then run this and import.

The picture is grey and alpha. Alpha is what the spot is (KINDS), grey how far it lies from the edge that matters to it:
from land for water, from water for sand, from the splash in a basin. Only blocks with something in them are kept; the
.json says which block of the map lies where.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

PROJECT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
SHEETS = os.path.join(PROJECT, "Image_Assets", "Map_Sheets", "Image_Sheets")
OUT = os.path.join(PROJECT, "Map_Data", "Living")
BLOCK = 64
ACROSS = 32
REACH = 15
KINDS = {"pond": 40, "wall": 80, "beach": 100, "sand": 120, "river": 160, "fall": 200, "foam": 220, "basin": 240}
FAR = {"pond": 8, "wall": 8, "beach": -8, "sand": 8, "river": 8, "fall": 8, "foam": 8, "basin": 4}   # grey steps a pixel

SEA = [(56, 109, 139), (60, 132, 166), (52, 99, 126), (81, 145, 177), (120, 176, 214), (136, 194, 221), (157, 205, 227), (175, 216, 237),
       (137, 194, 219), (152, 206, 239), (205, 233, 245), (133, 222, 219), (160, 233, 227), (112, 208, 210), (200, 245, 237), (90, 197, 213),
       (118, 211, 223), (72, 182, 206), (160, 229, 235), (54, 160, 200), (89, 186, 215), (111, 202, 223), (42, 134, 186), (69, 158, 202),
       (91, 177, 213), (0, 88, 200), (0, 112, 200), (0, 128, 200)]
POND = [(48, 176, 240), (64, 184, 240), (72, 200, 240), (59, 159, 198), (86, 175, 209), (40, 128, 240), (32, 152, 240), (24, 168, 240),
        (61, 120, 157), (80, 142, 176), (105, 165, 193), (81, 145, 178), (100, 164, 191), (125, 185, 206), (115, 179, 198), (136, 195, 208),
        (160, 210, 219), (67, 192, 185), (54, 177, 168), (37, 159, 154)]

# Falling water, spray and basins are boxes: left, top, right, bottom on the map. The colours inside decide what is water.
MAPS = {
    "Celeste_Harbour": {"box": (-1700, 0, 4300, 3500), "beach": True},
    "Verdant_Forest": {"box": (-1500, 300, 3500, 2500)},
    "DeepOceanFishing": {"beach": True},
    "ColdWaterFishing": {},
    "Southern_Island": {"surf": True},
    "Holon_Crystal_Island": {"beach": True},
    "EX_Airfield": {"beach": True},
    "EX_Camp": {"beach": True},
    "EX_Desert": {"beach": True},
    "EX_City": {"beach": True},
    "Goldridge_Harbour": {
        "river": [(1650, 0, 1760, 1660)],
        "fall": [(1672, 0, 1729, 122), (1679, 144, 1737, 268), (1662, 313, 1720, 437), (1672, 653, 1729, 716), (1680, 970, 1738, 1032),
                 (1665, 1262, 1723, 1326), (1667, 1572, 1725, 1641)],
        "foam": [(1662, 114, 1739, 140), (1670, 260, 1746, 286), (1653, 429, 1729, 455), (1662, 708, 1738, 734), (1671, 1025, 1748, 1050),
                 (1656, 1318, 1732, 1343), (1658, 1633, 1734, 1658)],
    },
    "Port_Silver": {
        "basin": [(1690, 1200, 1832, 1328)],
        "fall": [(1753, 1225, 1769, 1247), (1753, 1265, 1769, 1290), (1721, 1243, 1738, 1270), (1783, 1243, 1800, 1270)],
        "foam": [(1746, 1243, 1776, 1258), (1708, 1260, 1736, 1284), (1785, 1260, 1813, 1284), (1740, 1284, 1781, 1306)],
    },
    "Port_Silver_Lake": {
        "basin": [(1190, 800, 1370, 945)],
        "fall": [(1271, 818, 1290, 847), (1271, 867, 1290, 908), (1231, 841, 1250, 878), (1311, 841, 1332, 878)],
        "foam": [(1262, 840, 1301, 857), (1210, 862, 1247, 892), (1316, 862, 1351, 892), (1255, 898, 1307, 922)],
    },
}


def close(rgb, colours, by=2):
    out = np.zeros(rgb.shape[:2], bool)
    for c in colours:
        out |= (np.abs(rgb - np.array(c)) <= by).all(axis=2)
    return out


def shift(m, dx, dy, edge=False):
    out = np.full_like(m, edge)
    h, w = m.shape
    out[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = m[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
    return out


def away(mask, reach):
    """How far every spot is from the nearest one in `mask`, up to `reach`."""
    far = np.full(mask.shape, float(reach), dtype=np.float32)
    far[mask] = 0.0
    rows = np.flatnonzero(mask.any(axis=1))
    if rows.size == 0:
        return far
    edge = mask & ~(shift(mask, 1, 0, True) & shift(mask, -1, 0, True) & shift(mask, 0, 1, True) & shift(mask, 0, -1, True))
    ys, xs = np.nonzero(edge)
    h, w = mask.shape
    spots = sorted((dx * dx + dy * dy, dx, dy) for dx in range(-reach, reach + 1) for dy in range(-reach, reach + 1) if 0 < dx * dx + dy * dy < reach * reach)
    for d2, dx, dy in reversed(spots):
        x, y = xs + dx, ys + dy
        ok = (x >= 0) & (y >= 0) & (x < w) & (y < h)
        d = d2 ** 0.5
        x, y = x[ok], y[ok]
        far[y, x] = np.minimum(far[y, x], d)
    return far


def boxes(shape, at, wanted):
    out = np.zeros(shape, bool)
    for x0, y0, x1, y1 in wanted:
        out[max(0, y0 - at[1]):max(0, y1 - at[1]), max(0, x0 - at[0]):max(0, x1 - at[0])] = True
    return out


def bluish(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    return (b > r + 24) & (b > 90) & (g > r - 8)


def is_sand(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    return (r > 222) & (g > 208) & (b > 150) & (b < 236) & (r >= b + 8) & (np.abs(r - g) < 22)


def kinds_of(name, rgb, at):
    """Every spot's kind (a number of KINDS, 0 for nothing) and its grey."""
    rules = MAPS[name]
    shape = rgb.shape[:2]
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    sea, pond = close(rgb, SEA), close(rgb, POND)
    for _ in range(2):   # the odd pixel in between: a glint, a line of dither, the shadow under a quay
        for mask in (sea, pond):
            grown = shift(mask, 1, 0) | shift(mask, -1, 0) | shift(mask, 0, 1) | shift(mask, 0, -1)
            mask |= grown & bluish(rgb)
    sand = is_sand(rgb) & ~sea & rules.get("beach", False)
    water = sea | pond
    white = (r > 205) & (g > 222) & (b > 232)
    fall = boxes(shape, at, rules.get("fall", [])) & (bluish(rgb) | white)
    foam = boxes(shape, at, rules.get("foam", [])) & (white | (np.minimum(np.minimum(r, g), b) > 222) | bluish(rgb) & (b > 190))
    if rules.get("basin"):   # the pool lies in the same boxes: only what is paler than it falls or foams
        fall &= r > 128
        foam &= r > 196
    basin = boxes(shape, at, rules.get("basin", [])) & bluish(rgb) & (b > 170) & ~fall & ~foam
    river = boxes(shape, at, rules.get("river", [])) & pond & ~fall & ~foam
    fall &= ~foam
    kind = np.zeros(shape, np.uint8)
    grey = np.zeros(shape, np.float32)

    def put(mask, what, far):
        kind[mask] = KINDS[what]
        grey[mask] = (128 if what in ("beach", "sand") else 0) + (far[mask] - 0.5) * FAR[what]

    moving = fall | foam | basin
    dry = ~(water | moving)
    from_dry = away(dry, REACH)
    from_sand = away(sand, REACH)
    from_water = away(water, REACH)
    near = water & (from_dry < REACH - 1)
    put(near & pond, "pond", from_dry)
    put(near & sea, "wall", from_dry)
    weed = away(dry & (g > r + 18) & (g > b + 18), REACH)
    put(near & sea & (weed < REACH - 1) & (weed <= from_dry), "pond", from_dry)
    put(sea & (from_sand < REACH - 1) & (from_sand <= from_dry + 3), "beach", from_sand)
    put(sand & (from_water < REACH - 1), "sand", from_water)
    if rules.get("surf"):   # its waves on sand are Southern_Island_Surf.png's
        kind[(kind == KINDS["wall"]) & (away(is_sand(rgb) & ~sea, REACH) <= from_dry + 3)] = 0
    put(river, "river", from_dry)
    top = np.zeros(shape, np.float32)
    for y in range(shape[0]):
        top[y] = np.where(fall[y], (top[y - 1] if y else 0) + 1, 0)
    put(fall, "fall", np.minimum(top, 31))
    put(foam, "foam", away(~foam, REACH))
    put(basin, "basin", away(foam | fall, 60) if basin.any() else from_dry)
    return kind, np.clip(np.round(grey), 0, 255).astype(np.uint8)


def layers_of(cells, basin):
    """The layers with water or a beach in them: ten tiles or more that are a third water or sand. The top of a fountain's
    basin is drawn over people's heads."""
    out, wet, sheets = [], {}, {}
    for layer in cells["layers"]:
        count = 0
        for _, _, ax, ay, _, sheet in layer["cells"]:
            if (sheet, ax, ay) not in wet:
                if sheet not in sheets:
                    path = os.path.join(SHEETS, sheet)
                    sheets[sheet] = np.asarray(Image.open(path).convert("RGBA")).astype(np.int16) if os.path.exists(path) else None
                tile = sheets[sheet][ay * 16:ay * 16 + 16, ax * 16:ax * 16 + 16] if sheets[sheet] is not None else None
                wet[sheet, ax, ay] = tile is not None and tile.size > 0 and \
                    ((close(tile[..., :3], SEA + POND) | is_sand(tile[..., :3])) & (tile[..., 3] > 200)).mean() > 0.33
            count += wet[sheet, ax, ay]
        if count >= 10 or basin and layer["name"].endswith("/Overhead"):
            out.append(layer["name"])
    return out


def build(survey, name):
    cells = json.load(open(os.path.join(survey, name + "_cells.json"), encoding="utf-8"))
    raw = Image.open(os.path.join(survey, name + "_raw.png")).convert("RGB")
    left, top = round(cells["bounds"][0]), round(cells["bounds"][1])
    box = MAPS[name].get("box", (left, top, left + raw.width, top + raw.height))
    at = (max(box[0], left), max(box[1], top))
    raw = raw.crop((at[0] - left, at[1] - top, min(box[2] - left, raw.width), min(box[3] - top, raw.height)))
    kind, grey = kinds_of(name, np.asarray(raw).astype(np.int16), at)
    across, down = -(-raw.width // BLOCK), -(-raw.height // BLOCK)
    kept, index = [], []
    for by in range(down):
        for bx in range(across):
            part = np.s_[by * BLOCK:(by + 1) * BLOCK, bx * BLOCK:(bx + 1) * BLOCK]
            if kind[part].any():
                index.append([bx, by])
                kept.append(part)
    sheet = np.zeros((-(-len(kept) // ACROSS) * BLOCK, ACROSS * BLOCK, 2), np.uint8)
    for i, part in enumerate(kept):
        x, y = i % ACROSS * BLOCK, i // ACROSS * BLOCK
        h, w = kind[part].shape
        sheet[y:y + h, x:x + w, 0] = grey[part]
        sheet[y:y + h, x:x + w, 1] = kind[part]
    Image.fromarray(sheet, "LA").save(os.path.join(OUT, name + "_Shore.png"), optimize=True)
    with open(os.path.join(OUT, name + "_Shore.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump({"at": at, "size": [across, down], "layers": layers_of(cells, "basin" in MAPS[name]), "blocks": index}, f, separators=(",", ":"))
    print(name, raw.size, "%d blocks of %d" % (len(kept), across * down), {k: int((kind == v).sum()) for k, v in KINDS.items()})
    return kind, grey


if __name__ == "__main__":
    for one in sys.argv[2:] or MAPS:
        build(sys.argv[1], one)
