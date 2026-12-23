"""Medal art builder.

    python Scripts/Utilities/medal_art_build.py               # render Image_Assets/Medals/*.png from Medals.json

Medals.json is the single list the game reads (Scripts/Global_Scripts/Medal_Data.gd). Add a medal = add one entry.
The PNGs rendered here are pixel-art coins (32x32, one metal each, symbol engraved). Every symbol is a hand-drawn
20x20 pixel grid in medal_emblems.py (2026-11-22) - edit the grid, not this file. Drop a hand-drawn 32x32 PNG with
the same file name into Image_Assets/Medals/ to replace a whole coin instead - no code change. Naming:
    single-grade medal      <id>.png
    tiered medal            <id>_<n>.png   (n = 1 .. number of tiers; the game shades the locked slot itself)
Re-running this script overwrites EVERY png - copy your own art elsewhere first or pass --only-missing.
"""
import json, math, os, sys
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from medal_emblems import E as EMBLEMS

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
JSON_PATH = os.path.join(ROOT, "NPC_and_Opponent_Data", "Medals.json")
OUT_DIR = os.path.join(ROOT, "Image_Assets", "Medals")
SET_ICONS = os.path.join(ROOT, "Image_Assets", "Icons", "Set_Icons")
ENERGY_ICONS = os.path.join(ROOT, "Image_Assets", "Icons", "Energy_Icons")
S = 32

METALS = {
    "slate":    ["#2a313a", "#46505c", "#657282", "#8996a6", "#b6c1cd"],
    "bronze":   ["#3f230f", "#74401d", "#a5642c", "#cb8847", "#ebb680"],
    "silver":   ["#434850", "#747a84", "#a2a8b1", "#c9ced5", "#f0f3f6"],
    "gold":     ["#4a3708", "#7a5f12", "#b08a1f", "#dcb934", "#f8e785"],
    "platinum": ["#34545b", "#638a92", "#93b9c0", "#c2dfe3", "#f0fbfc"],
}


def _boost(h, sat=1.1, val=1.1):
    import colorsys
    r, g, b = [int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)]
    hh, ss, vv = colorsys.rgb_to_hsv(r, g, b)
    r, g, b = colorsys.hsv_to_rgb(hh, min(1.0, ss * sat), min(1.0, vv * val))
    return "#%02x%02x%02x" % (round(r * 255), round(g * 255), round(b * 255))


# +10% saturation and brightness on every medal (2026-11-20 pass). MedalSparkle.gd's colours match these.
METALS = {k: [_boost(c) for c in v] for k, v in METALS.items()}
TIER_METALS = {
    1: ["gold"],
    4: ["bronze", "silver", "gold", "platinum"],
    5: ["slate", "bronze", "silver", "gold", "platinum"],
    6: ["slate", "bronze", "silver", "gold", "platinum", "platinum+"],   # + = studded rim
}

def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def ink_from_image(path, box=18, dark_only=False):
    im = Image.open(path).convert("RGBA")
    a, lum = im.getchannel("A"), im.convert("L")
    w, h = im.size
    pa, pl = a.load(), lum.load()
    ink = Image.new("L", (w, h))
    pi = ink.load()
    for y in range(h):
        for x in range(w):
            if dark_only:
                pi[x, y] = 255 if (pa[x, y] > 128 and pl[x, y] < 50) else 0
            else:
                pi[x, y] = int(255 * (pa[x, y] / 255.0) * (1 - pl[x, y] / 255.0))
    bb = ink.point(lambda v: 255 if v > 90 else 0).getbbox()
    if bb:
        ink = ink.crop(bb)
    w, h = ink.size
    k = box / max(w, h)
    nw, nh = max(1, round(w * k)), max(1, round(h * k))
    ink = ink.resize((nw, nh), Image.LANCZOS)
    m = Image.new("L", (S, S), 0)
    m.paste(ink, ((S - nw) // 2, (S - nh) // 2 + 1))
    return m.point(lambda v: 255 if v > 105 else 0)


def grid_mask(rows):
    """A hand-drawn medal_emblems.E grid ("#" = engraved) placed in the middle of the 32x32 coin."""
    h, w = len(rows), len(rows[0])
    ox, oy = (S - w) // 2, (S - h) // 2
    m = Image.new("L", (S, S), 0)
    px = m.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == "#":
                px[ox + x, oy + y] = 255
    return m


def emblem_mask(spec):
    """Every emblem is a hand-drawn pixel grid in medal_emblems.py. Only a NEW set / energy that has no grid yet
    falls back to tracing its icon (rough - draw it a grid)."""
    if spec in EMBLEMS:
        return grid_mask(EMBLEMS[spec])
    kind, _, name = spec.partition(":")
    print("  ! no hand-drawn grid for %s in medal_emblems.py - %s" % (spec, "tracing its icon" if kind in ("set", "energy") else "cannot draw it"))
    if kind == "set":
        return ink_from_image(os.path.join(SET_ICONS, "icon_%s.png" % name))
    if kind == "energy":
        return ink_from_image(os.path.join(ENERGY_ICONS, "icon_%s.png" % name), box=19, dark_only=True)
    raise ValueError("medal emblem %s needs a grid in Scripts/Utilities/medal_emblems.py" % spec)


def render(metal, mask):
    studs = metal.endswith("+")
    r = [rgb(c) for c in METALS[metal.rstrip("+")]]
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    px, mp = im.load(), mask.load()
    for y in range(S):
        for x in range(S):
            dx, dy = x - 15.5, y - 15.5
            d = math.hypot(dx, dy)
            if d > 15.3 or abs(dx) + abs(dy) > 21.5:
                continue
            nd = (-dx - dy) / (d * 1.414) if d else 0
            if d > 14.2:
                c = r[0]
            elif d > 12.9:
                c = r[4] if nd > 0.15 else (r[1] if nd < -0.2 else r[3])
            elif d > 11.8:
                c = r[1]
            else:
                t = (-dx - dy) / 24
                c = r[2]
                if t > 0.28 or (t > 0.18 and (x + y) % 2 == 0):
                    c = r[3]
                if t < -0.38 or (t < -0.28 and (x + y) % 2 == 0):
                    c = r[1]
                if mp[x, y]:
                    c = r[0]
                elif x > 0 and y > 0 and mp[x - 1, y - 1]:
                    c = r[4]
            if studs and 12.9 < d <= 14.2:
                ang = math.degrees(math.atan2(dy, dx)) % 360
                if int(ang / 22.5) % 2 == 0:
                    c = r[0]
            px[x, y] = c + (255,)
    return im


def build(only_missing=False):
    with open(JSON_PATH, encoding="utf8") as f:
        defs = json.load(f)
    os.makedirs(OUT_DIR, exist_ok=True)
    n = 0
    for m in defs:
        tiers = m.get("tiers", [])
        mask = emblem_mask(m["emblem"])
        if len(tiers) <= 1:
            files = [(m["id"] + ".png", m.get("metal", "gold"))]
        else:
            metals = TIER_METALS[len(tiers)]
            files = [("%s_%d.png" % (m["id"], i + 1), metals[i]) for i in range(len(tiers))]
        for fname, metal in files:
            path = os.path.join(OUT_DIR, fname)
            if only_missing and os.path.exists(path):
                continue
            render(metal, mask).save(path)
            n += 1
    print("rendered", n, "medal PNGs into", OUT_DIR)


if __name__ == "__main__":
    build("--only-missing" in sys.argv)
