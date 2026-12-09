"""Generates the match status badges (Image_Assets/Icons/Status_Icons).

Spectrum Night style: 3-stop left->right gradient pill, glossy top sheen, darker
rim, a dark glyph well on the left and a Baloo 2 ExtraBold label on the right.

EVERY badge is the same width (the width the longest label needs), because they sit
side by side in one row on the match board and mixed widths look ragged.

The glyph well's centre sits WELL_CX_H * H from the left edge and is 0.8 * H across.
Main_Match_Core_Gameplay_Script._add_status_energy_overlay() draws the Energy icon for
status_type / status_weak / status_resist at exactly that spot
(STATUS_ENERGY_ICON_CENTRE_X_H / STATUS_ENERGY_ICON_SCALE) - change both together.

usage: py -3 Scripts/Utilities/make_status_icons.py [out_dir] [--sheet <sheet.png>]
       (out_dir defaults to Image_Assets/Icons/Status_Icons)
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 4                      # supersample factor
H = 96                     # final badge height
MIN_W = 304                # narrowest a badge may be
# Widest a badge may be: two side by side must fit the match's 284px status row at
# 28.5px tall (2 x 139 + 6px gap). A label too long for this sets in smaller type.
MAX_W = 468
ROOT = Path(__file__).resolve().parents[2]
FONT = str(ROOT / "UI_Themes" / "Baloo2-ExtraBold.ttf")
DEFAULT_OUT = ROOT / "Image_Assets" / "Icons" / "Status_Icons"
FONT_PX = 50               # final label size
RADIUS = 26                # final corner radius
RIM = 3                    # final rim thickness
WELL_CX_H = 0.5225          # well centre x as a fraction of H (match script mirrors this)
WELL_CX = WELL_CX_H * H
WELL_D = 0.8 * H
TEXT_PAD_R = 18

def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))

def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c)

# ── Badge definitions ─────────────────────────────────────────────────────────
# file stem, label, glyph, three gradient stops (left -> right)
BADGES = [
    ("asleep",          "ASLEEP",    "moon",     ["2B2F8F", "5446C8", "8C78EE"]),
    ("poisoned",        "POISONED",  "drop",     ["6A1FA6", "A234C9", "D86BE6"]),
    ("toxic",           "TOXIC",     "skull",    ["2E0B4E", "5E1784", "9B2392"]),
    ("burned",          "BURNED",    "flame",    ["B30F2A", "E3342A", "FF7A2E"]),
    ("paralyzed",       "PARALYZED", "bolt",     ["D98A06", "F2B81A", "FFE05A"]),
    ("confused",        "CONFUSED",  "spiral",   ["D4541A", "F08A32", "FFC46E"]),
    ("freeze",          "FROZEN",    "snow",     ["1F6FD6", "3AB0EE", "9EEBFF"]),
    # Effect markers, named for what they DO rather than the move that set them:
    ("blind",           "MAY MISS",     "eye",     ["262B38", "434B5E", "707B94"]),   # must flip to attack
    ("destiny_bond",    "DESTINY BOND", "ghost",   ["3B1F6E", "6E2A8E", "C2366A"]),   # KO it and the attacker goes too
    ("invincible",      "INVINCIBLE",   "sparkle", ["7B3FD4", "E8459B", "F5793B"]),   # no damage AND no effects
    ("no_damage",       "UNDAMAGEABLE", "shield",  ["2F5A9E", "4F82C8", "92BDEB"]),   # no damage
    ("shielded_damage", "HARDENED",     "hexwall", ["0F8C80", "22B59E", "7EE0C4"]),   # Harden: hits of 20/30 or less blocked
    ("type",            "TYPE",         None,      ["B0237A", "E64B9F", "FF96CC"]),
    ("weak",            "WEAKNESS",     None,      ["9E1030", "D8243A", "FF6A5C"]),
    ("resist",          "RESISTANCE",   None,      ["138F5C", "2FB85E", "A9DE3A"]),
    # 2026-12-05 effect badges - hidden "next turn" effects aimed at one Pokémon
    ("cant_retreat",    "RETREAT",      "SIGN",    ["2A2730", "47424F", "6E6878"]),
    ("cant_attack",     "ATTACK",       "SIGN",    ["2A2730", "47424F", "6E6878"]),
    ("cant_evolve",     "EVOLVE",       "SIGN",    ["2A2730", "47424F", "6E6878"]),
    ("disabled",        "DISABLED",     "lock",    ["3A3448", "5E5670", "948CA8"]),
    ("focused",         "FOCUSED",      "target",  ["B0174F", "E8455E", "FFA46B"]),
    ("damage_down",     "DAMAGE DOWN",  "down",    ["6B4426", "9C6638", "D3A066"]),
    ("weakened",        "WEAKENED",     "crack",   ["56620C", "8E9A1A", "D2DC52"]),
    ("counter",         "COUNTER",      "rebound", ["136B3A", "3E9E3A", "E2C23A"]),
    ("may_evade",       "MAY EVADE",    "evade",   ["3D5566", "6B8C99", "B8D4DB"]),
    ("endure",          "ENDURE",       "heart",   ["6E1030", "B8224A", "F06A7A"]),
    ("effect_proof",    "EFFECT PROOF", "bubble",  ["5A4A90", "9A84D0", "E6DCFF"]),
    ("condition_proof", "CONDITION PROOF", "bubble_plus", ["0E7C6A", "2EC49A", "B4F2D6"]),
]

# The three CAN'T badges carry one warning sign instead of their own glyph, drawn red on a white
# well so it reads like the emoji. "ban" = 🚫 (circle + slash), "cross" = ❌.
CANT_STYLE = "ban"
SIGN_RED = (214, 34, 52)

# Labels allowed to set in smaller type instead of widening every badge. Every other
# label is set at FONT_PX and the shared width is whatever the longest of THEM needs.
SHRINK_TO_FIT = {"DESTINY BOND", "EFFECT PROOF", "CONDITION PROOF", "DAMAGE DOWN"}

# ── Geometry helpers (all in supersampled px) ────────────────────────────────
def bezier(p0, p1, p2, p3, n=24):
    pts = []
    for i in range(n + 1):
        t = i / n
        a = (1 - t) ** 3
        b = 3 * (1 - t) ** 2 * t
        c = 3 * (1 - t) * t ** 2
        d = t ** 3
        pts.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0],
                    a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return pts

def U(cx, cy, r):
    """unit -> pixel mapper"""
    return lambda x, y: (cx + x * r, cy + y * r)

W_ = (255, 255, 255, 255)
CLR = (0, 0, 0, 0)

def g_moon(d, cx, cy, r, font):
    p = U(cx, cy, r)
    x, y = p(-0.12, 0.08)
    R = 0.78 * r
    d.ellipse([x - R, y - R, x + R, y + R], fill=W_)
    x2, y2 = p(0.28, -0.22)
    R2 = 0.68 * r
    d.ellipse([x2 - R2, y2 - R2, x2 + R2, y2 + R2], fill=CLR)
    # two small z's
    for (ux, uy, sz) in ((0.42, -0.12, 0.62), (0.78, -0.62, 0.44)):
        f = ImageFont.truetype(FONT, int(sz * r))
        d.text(p(ux, uy), "z", font=f, fill=W_, anchor="mm")

def g_drop(d, cx, cy, r, font):
    p = U(cx, cy, r)
    left = bezier(p(0, -0.98), p(-0.15, -0.6), p(-0.68, -0.15), p(-0.68, 0.28))
    bot = bezier(p(-0.68, 0.28), p(-0.68, 0.72), p(-0.36, 0.95), p(0, 0.95))
    bot2 = bezier(p(0, 0.95), p(0.36, 0.95), p(0.68, 0.72), p(0.68, 0.28))
    right = bezier(p(0.68, 0.28), p(0.68, -0.15), p(0.15, -0.6), p(0, -0.98))
    d.polygon(left + bot + bot2 + right, fill=W_)
    # glint
    hl = bezier(p(-0.42, 0.22), p(-0.44, 0.52), p(-0.26, 0.7), p(-0.05, 0.74), 12)
    d.line(hl, fill=CLR, width=int(0.14 * r), joint="curve")
    # bubble beside it
    bx, by = p(0.78, -0.62)
    br = 0.17 * r
    d.ellipse([bx - br, by - br, bx + br, by + br], fill=W_)

def g_skull(d, cx, cy, r, font):
    p = U(cx, cy, r)
    a, b = p(-0.78, -0.92), p(0.78, 0.5)
    d.ellipse([a[0], a[1], b[0], b[1]], fill=W_)
    a, b = p(-0.46, 0.1), p(0.46, 0.9)
    d.rounded_rectangle([a[0], a[1], b[0], b[1]], radius=0.16 * r, fill=W_)
    for sx in (-1, 1):
        ex, ey = p(sx * 0.33, -0.18)
        d.ellipse([ex - 0.22 * r, ey - 0.25 * r, ex + 0.22 * r, ey + 0.22 * r], fill=CLR)
    d.polygon([p(0, 0.12), p(-0.1, 0.3), p(0.1, 0.3)], fill=CLR)
    for tx in (-0.17, 0.0, 0.17):
        d.line([p(tx, 0.58), p(tx, 0.92)], fill=CLR, width=int(0.08 * r))

def g_flame(d, cx, cy, r, font):
    p = U(cx, cy, r)
    def flame(sc, oy):
        q = lambda x, y: p(x * sc, y * sc + oy)
        pts = []
        pts += bezier(q(0, 1.0), q(-0.62, 1.0), q(-0.82, 0.45), q(-0.62, -0.02))
        pts += bezier(q(-0.62, -0.02), q(-0.5, -0.3), q(-0.36, -0.36), q(-0.34, -0.6))
        pts += bezier(q(-0.34, -0.6), q(-0.12, -0.42), q(-0.08, -0.25), q(-0.1, -0.12))
        pts += bezier(q(-0.1, -0.12), q(0.12, -0.42), q(0.12, -0.78), q(0.02, -1.0))
        pts += bezier(q(0.02, -1.0), q(0.5, -0.66), q(0.82, -0.18), q(0.66, 0.4))
        pts += bezier(q(0.66, 0.4), q(0.58, 0.8), q(0.34, 1.0), q(0, 1.0))
        return pts
    d.polygon(flame(1.0, 0), fill=W_)
    d.polygon(flame(0.46, 0.5), fill=CLR)

def g_bolt(d, cx, cy, r, font):
    p = U(cx, cy, r)
    pts = [(0.22, -1.0), (-0.58, 0.14), (-0.06, 0.14), (-0.3, 1.0),
           (0.6, -0.2), (0.08, -0.2), (0.42, -1.0)]
    d.polygon([p(x, y) for x, y in pts], fill=W_)

def g_spiral(d, cx, cy, r, font):
    p = U(cx, cy, r)
    turns = 2.25
    pts = []
    n = 220
    for i in range(n + 1):
        t = i / n
        ang = t * turns * 2 * math.pi - math.pi / 2
        rad = 0.1 + 0.82 * t
        pts.append(p(math.cos(ang) * rad, math.sin(ang) * rad))
    w = int(0.19 * r)
    d.line(pts, fill=W_, width=w, joint="curve")
    for (x, y) in (pts[0], pts[-1]):
        d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=W_)

def g_eye(d, cx, cy, r, font):
    p = U(cx, cy, r)
    top = bezier(p(-0.95, 0.02), p(-0.5, -0.66), p(0.5, -0.66), p(0.95, 0.02))
    bot = bezier(p(0.95, 0.02), p(0.5, 0.66), p(-0.5, 0.66), p(-0.95, 0.02))
    d.polygon(top + bot, fill=W_)
    R = 0.38 * r
    d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=CLR)
    R = 0.2 * r
    d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=W_)
    # slash: cut a channel, then draw the bar
    a, b = p(-0.78, 0.78), p(0.78, -0.78)
    d.line([a, b], fill=CLR, width=int(0.36 * r))
    d.line([p(-0.72, 0.72), p(0.72, -0.72)], fill=W_, width=int(0.16 * r))

def g_snow(d, cx, cy, r, font):
    p = U(cx, cy, r)
    w = int(0.14 * r)
    for k in range(6):
        a = k * math.pi / 3 - math.pi / 2
        ca, sa = math.cos(a), math.sin(a)
        d.line([p(0, 0), p(ca * 0.95, sa * 0.95)], fill=W_, width=w)
        for t, ln in ((0.5, 0.3), (0.74, 0.2)):
            bx, by = ca * t, sa * t
            for s in (-1, 1):
                b = a + s * math.pi / 3.2
                d.line([p(bx, by), p(bx + math.cos(b) * ln, by + math.sin(b) * ln)], fill=W_, width=w)
        ex, ey = p(ca * 0.95, sa * 0.95)
        d.ellipse([ex - w / 2, ey - w / 2, ex + w / 2, ey + w / 2], fill=W_)
    hexa = [p(math.cos(k * math.pi / 3) * 0.2, math.sin(k * math.pi / 3) * 0.2) for k in range(6)]
    d.polygon(hexa, fill=W_)

def g_ghost(d, cx, cy, r, font):
    p = U(cx, cy, r)
    pts = []
    pts += bezier(p(-0.72, 0.3), p(-0.72, -0.5), p(-0.42, -0.95), p(0, -0.95))
    pts += bezier(p(0, -0.95), p(0.42, -0.95), p(0.72, -0.5), p(0.72, 0.3))
    pts += bezier(p(0.72, 0.3), p(0.72, 0.62), p(0.78, 0.82), p(0.86, 0.94))
    # scalloped hem, right to left
    hem = [(0.86, 0.94), (0.52, 0.66), (0.26, 0.94), (0.0, 0.66), (-0.26, 0.94), (-0.52, 0.66), (-0.86, 0.94)]
    for i in range(len(hem) - 1):
        (x0, y0), (x1, y1) = hem[i], hem[i + 1]
        mx = (x0 + x1) / 2
        pts += bezier(p(x0, y0), p(x0 - 0.06, y0 - 0.2), p(mx + 0.06, (y0 + y1) / 2 - 0.12), p(mx, (y0 + y1) / 2 - 0.12), 8)
        pts += bezier(p(mx, (y0 + y1) / 2 - 0.12), p(mx - 0.06, (y0 + y1) / 2 - 0.12), p(x1 + 0.06, y1 - 0.2), p(x1, y1), 8)
    pts += bezier(p(-0.86, 0.94), p(-0.78, 0.82), p(-0.72, 0.62), p(-0.72, 0.3))
    d.polygon(pts, fill=W_)
    for sx in (-1, 1):
        ex, ey = p(sx * 0.27, -0.25)
        d.ellipse([ex - 0.15 * r, ey - 0.22 * r, ex + 0.15 * r, ey + 0.22 * r], fill=CLR)
    # grin
    d.arc([*p(-0.34, -0.1), *p(0.34, 0.38)], 20, 160, fill=CLR, width=int(0.1 * r))

def g_sparkle(d, cx, cy, r, font):
    def star(ox, oy, R, inner):
        pts = []
        for k in range(4):
            a = k * math.pi / 2 - math.pi / 2
            tip = (ox + math.cos(a) * R, oy + math.sin(a) * R)
            nxt = a + math.pi / 2
            mid = a + math.pi / 4
            nt = (ox + math.cos(nxt) * R, oy + math.sin(nxt) * R)
            ctrl = (ox + math.cos(mid) * R * inner, oy + math.sin(mid) * R * inner)
            pts += bezier(tip, ctrl, ctrl, nt, 14)
        return pts
    d.polygon(star(cx - 0.1 * r, cy + 0.08 * r, 0.9 * r, 0.14), fill=W_)
    d.polygon(star(cx + 0.62 * r, cy - 0.6 * r, 0.32 * r, 0.14), fill=W_)

def _shield_pts(p, s, oy=0.0):
    q = lambda x, y: p(x * s, y * s + oy)
    pts = []
    pts += bezier(q(0, -0.95), q(0.25, -0.78), q(0.55, -0.74), q(0.8, -0.76), 10)
    pts += bezier(q(0.8, -0.76), q(0.84, 0.0), q(0.55, 0.62), q(0, 0.98), 20)
    pts += bezier(q(0, 0.98), q(-0.55, 0.62), q(-0.84, 0.0), q(-0.8, -0.76), 20)
    pts += bezier(q(-0.8, -0.76), q(-0.55, -0.74), q(-0.25, -0.78), q(0, -0.95), 10)
    return pts

def g_shield(d, cx, cy, r, font):
    p = U(cx, cy, r)
    d.polygon(_shield_pts(p, 1.0), fill=W_)
    d.polygon(_shield_pts(p, 0.7, 0.0), fill=CLR)
    d.polygon(_shield_pts(p, 0.5, 0.0), fill=W_)

def g_hexwall(d, cx, cy, r, font):
    p = U(cx, cy, r)
    def hexa(R, rot=math.pi / 6):
        return [p(math.cos(k * math.pi / 3 + rot) * R, math.sin(k * math.pi / 3 + rot) * R) for k in range(6)]
    d.polygon(hexa(0.98), fill=W_)
    d.polygon(hexa(0.74), fill=CLR)
    d.polygon(hexa(0.5), fill=W_)

def _cap_line(d, a, b, w):
    d.line([a, b], fill=W_, width=int(w))
    for (x, y) in (a, b):
        d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=W_)

def g_ban(d, cx, cy, r, font):
    p = U(cx, cy, r)
    w = 0.24 * r
    R = 0.98 * r
    d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=W_, width=int(w))
    k = 0.98 * 0.7071 - 0.04
    d.line([p(-k, -k), p(k, k)], fill=W_, width=int(w))

def g_cross(d, cx, cy, r, font):
    p = U(cx, cy, r)
    _cap_line(d, p(-0.68, -0.68), p(0.68, 0.68), 0.36 * r)
    _cap_line(d, p(-0.68, 0.68), p(0.68, -0.68), 0.36 * r)

def g_lock(d, cx, cy, r, font):
    p = U(cx, cy, r)
    w = 0.22 * r
    a, b = p(-0.5, -1.0), p(0.5, 0.0)
    d.arc([a[0], a[1], b[0], b[1]], 180, 360, fill=W_, width=int(w))
    d.line([p(-0.5 + 0.11, -0.5), p(-0.5 + 0.11, -0.1)], fill=W_, width=int(w))
    d.line([p(0.5 - 0.11, -0.5), p(0.5 - 0.11, -0.1)], fill=W_, width=int(w))
    a, b = p(-0.78, -0.2), p(0.78, 0.95)
    d.rounded_rectangle([a[0], a[1], b[0], b[1]], radius=0.18 * r, fill=W_)
    kx, ky = p(0, 0.25)
    kr = 0.15 * r
    d.ellipse([kx - kr, ky - kr, kx + kr, ky + kr], fill=CLR)
    d.polygon([p(-0.07, 0.28), p(0.07, 0.28), p(0.1, 0.62), p(-0.1, 0.62)], fill=CLR)

def g_target(d, cx, cy, r, font):
    p = U(cx, cy, r)
    w = 0.16 * r
    R = 0.66 * r
    d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=W_, width=int(w))
    for (x0, y0, x1, y1) in ((0, -1.0, 0, -0.36), (0, 0.36, 0, 1.0), (-1.0, 0, -0.36, 0), (0.36, 0, 1.0, 0)):
        _cap_line(d, p(x0, y0), p(x1, y1), w)
    R = 0.17 * r
    d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=W_)

def g_down(d, cx, cy, r, font):
    p = U(cx, cy, r)
    a, b = p(-0.27, -0.95), p(0.27, 0.12)
    d.rounded_rectangle([a[0], a[1], b[0], b[1]], radius=0.08 * r, fill=W_)
    d.polygon([p(-0.78, 0.02), p(0.78, 0.02), p(0, 0.98)], fill=W_)

def g_crack(d, cx, cy, r, font):
    p = U(cx, cy, r)
    d.polygon(_shield_pts(p, 1.0), fill=W_)
    zig = [p(0.08, -1.0), p(-0.16, -0.42), p(0.16, -0.12), p(-0.12, 0.32), p(0.06, 1.05)]
    d.line(zig, fill=CLR, width=int(0.17 * r), joint="curve")

def g_rebound(d, cx, cy, r, font):
    ox, oy, R = 0.12, 0.08, 0.6
    pts = []
    for i in range(61):
        ang = math.radians(180 + 270 * i / 60)
        pts.append((cx + (ox + math.cos(ang) * R) * r, cy + (oy + math.sin(ang) * R) * r))
    w = 0.24 * r
    d.line(pts, fill=W_, width=int(w), joint="curve")
    x, y = pts[0]
    d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=W_)
    ex, ey = pts[-1]
    d.polygon([(ex - 0.42 * r, ey), (ex + 0.06 * r, ey - 0.36 * r), (ex + 0.06 * r, ey + 0.36 * r)], fill=W_)

def g_evade(d, cx, cy, r, font):
    """A cat-eared blob mid-leap, side-on, past three speed lines: a tall oval body
    leaning into the jump, two sharp ears, a short leg kicked up behind and a long
    leg stretched down. Pure silhouette - it has to read at 28px."""
    p = U(cx, cy, r)
    # body: tall oval tilted forward
    bx, by, rx, ry, tilt = 0.36, -0.06, 0.34, 0.5, math.radians(18)
    body = []
    for i in range(48):
        t = 2 * math.pi * i / 48
        x, y = math.cos(t) * rx, math.sin(t) * ry
        body.append(p(bx + x * math.cos(tilt) - y * math.sin(tilt),
                      by + x * math.sin(tilt) + y * math.cos(tilt)))
    d.polygon(body, fill=W_)
    # ears: sharp, swept back with the leap
    d.polygon([p(0.12, -0.38), p(0.06, -0.94), p(0.36, -0.5)], fill=W_)
    d.polygon([p(0.5, -0.5), p(0.86, -0.8), p(0.7, -0.3)], fill=W_)
    # short leg kicked up behind
    d.polygon([p(0.08, -0.16), p(-0.34, 0.4), p(0.12, 0.14)], fill=W_)
    # long leg stretched down
    d.polygon([p(0.26, 0.32), p(0.18, 1.04), p(0.5, 0.3)], fill=W_)
    # speed lines, clear of the body, the middle one longest
    w = 0.12 * r
    for (y, x0, x1) in ((-0.36, -0.66, -0.14), (0.0, -1.02, -0.12), (0.38, -0.84, -0.52)):
        _cap_line(d, p(x0, y), p(x1, y), w)

def g_heart(d, cx, cy, r, font):
    p = U(cx, cy, r)
    pts = []
    pts += bezier(p(0, 0.95), p(-0.35, 0.62), p(-0.98, 0.2), p(-0.92, -0.32))
    pts += bezier(p(-0.92, -0.32), p(-0.86, -0.9), p(-0.18, -0.98), p(0, -0.5))
    pts += bezier(p(0, -0.5), p(0.18, -0.98), p(0.86, -0.9), p(0.92, -0.32))
    pts += bezier(p(0.92, -0.32), p(0.98, 0.2), p(0.35, 0.62), p(0, 0.95))
    d.polygon(pts, fill=W_)
    # glint
    d.arc([*p(-0.72, -0.72), *p(-0.12, -0.12)], 190, 250, fill=CLR, width=int(0.12 * r))

def g_bubble(d, cx, cy, r, font):
    p = U(cx, cy, r)
    R = 0.92 * r
    d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=W_, width=int(0.15 * r))
    d.arc([*p(-0.62, -0.62), *p(0.62, 0.62)], 200, 260, fill=W_, width=int(0.13 * r))
    # sparkle in the middle
    pts = []
    for k in range(4):
        a = k * math.pi / 2 - math.pi / 2
        tip = (cx + 0.1 * r + math.cos(a) * 0.42 * r, cy + 0.12 * r + math.sin(a) * 0.42 * r)
        nt = (cx + 0.1 * r + math.cos(a + math.pi / 2) * 0.42 * r, cy + 0.12 * r + math.sin(a + math.pi / 2) * 0.42 * r)
        ctl = (cx + 0.1 * r + math.cos(a + math.pi / 4) * 0.06 * r, cy + 0.12 * r + math.sin(a + math.pi / 4) * 0.06 * r)
        pts += bezier(tip, ctl, ctl, nt, 10)
    d.polygon(pts, fill=W_)

def g_bubble_plus(d, cx, cy, r, font):
    p = U(cx, cy, r)
    R = 0.92 * r
    d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=W_, width=int(0.15 * r))
    d.arc([*p(-0.62, -0.62), *p(0.62, 0.62)], 200, 260, fill=W_, width=int(0.13 * r))
    a, b = p(-0.14, -0.5), p(0.14, 0.5)
    d.rounded_rectangle([a[0], a[1], b[0], b[1]], radius=0.05 * r, fill=W_)
    a, b = p(-0.5, -0.14), p(0.5, 0.14)
    d.rounded_rectangle([a[0], a[1], b[0], b[1]], radius=0.05 * r, fill=W_)

GLYPHS = {
    "moon": g_moon, "drop": g_drop, "skull": g_skull, "flame": g_flame, "bolt": g_bolt,
    "spiral": g_spiral, "eye": g_eye, "snow": g_snow, "ghost": g_ghost,
    "sparkle": g_sparkle, "shield": g_shield, "hexwall": g_hexwall,
    "ban": g_ban, "cross": g_cross, "lock": g_lock, "target": g_target, "down": g_down,
    "crack": g_crack, "rebound": g_rebound, "evade": g_evade, "heart": g_heart,
    "bubble": g_bubble, "bubble_plus": g_bubble_plus,
}

# ── Badge builder ─────────────────────────────────────────────────────────────
def h_gradient(w, h, stops):
    xs = np.linspace(0.0, 1.0, w)
    cols = np.array([hexc(s) for s in stops], dtype=np.float32)
    seg = np.clip(xs * (len(stops) - 1), 0, len(stops) - 1 - 1e-6)
    i = seg.astype(int)
    f = (seg - i)[:, None]
    # smoothstep the blend so the stops read as bands of colour, not a flat ramp
    f = f * f * (3 - 2 * f)
    row = cols[i] * (1 - f) + cols[i + 1] * f
    img = np.repeat(row[None, :, :], h, axis=0)
    a = np.full((h, w, 1), 255, dtype=np.float32)
    return Image.fromarray(np.concatenate([img, a], axis=2).astype(np.uint8), "RGBA")

def v_alpha(w, h, top_a, bot_a, start=0.0, end=1.0, rgb=(255, 255, 255)):
    ys = np.linspace(0, 1, h)
    t = np.clip((ys - start) / max(end - start, 1e-6), 0, 1)
    a = top_a + (bot_a - top_a) * t
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    arr[..., 0], arr[..., 1], arr[..., 2] = rgb
    arr[..., 3] = (a[:, None] * 255).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")

def mask_rr(w, h, box, rad):
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle(box, radius=rad, fill=255)
    return m

def clip(layer, mask):
    out = layer.copy()
    a = np.array(out.getchannel("A"), dtype=np.float32) * (np.array(mask, dtype=np.float32) / 255.0)
    out.putalpha(Image.fromarray(a.astype(np.uint8)))
    return out

TEXT_X0 = WELL_CX + WELL_D / 2 + 10                # final px where the label area starts

def badge_width():
    """One width for every badge: whatever the longest label needs."""
    font = ImageFont.truetype(FONT, FONT_PX * S)
    need = max(font.getlength(label) / S for _, label, _, _ in BADGES if label not in SHRINK_TO_FIT)
    return int(min(MAX_W, max(MIN_W, math.ceil(TEXT_X0 + need + TEXT_PAD_R + 8))))

def make_badge(stem, label, glyph, stops, W):
    text_x0 = TEXT_X0
    # a label too long for the shared width steps its size down until it fits
    room = (W - TEXT_PAD_R - 8 - text_x0) * S
    px = FONT_PX
    while px > 20 and ImageFont.truetype(FONT, px * S).getlength(label) > room:
        px -= 1
    font = ImageFont.truetype(FONT, px * S)
    w, h = W * S, H * S
    rad, rim = RADIUS * S, RIM * S
    pad = 1 * S                                    # leave 1px for AA at the edges
    outer = mask_rr(w, h, [pad, pad, w - pad - 1, h - pad - 1], rad)
    inner = mask_rr(w, h, [pad + rim, pad + rim, w - pad - rim - 1, h - pad - rim - 1], rad - rim)

    dark = shade(hexc(stops[0]), 0.45)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    # rim: the gradient's own darkest shade, so it belongs to the badge
    rim_layer = h_gradient(w, h, [f"{shade(hexc(s), 0.5)[0]:02x}{shade(hexc(s), 0.5)[1]:02x}{shade(hexc(s), 0.5)[2]:02x}" for s in stops])
    img.alpha_composite(clip(rim_layer, outer))
    body = h_gradient(w, h, stops)
    img.alpha_composite(clip(body, inner))
    # gloss: white wash on the top half, a soft shade at the foot
    img.alpha_composite(clip(v_alpha(w, h, 0.34, 0.0, 0.0, 0.52), inner))
    img.alpha_composite(clip(v_alpha(w, h, 0.0, 0.22, 0.55, 1.0, (0, 0, 0)), inner))
    # thin inner highlight along the top edge
    hi = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(hi).rounded_rectangle([pad + rim, pad + rim, w - pad - rim - 1, h - pad - rim - 1],
                                         radius=rad - rim, outline=(255, 255, 255, 120), width=int(1.5 * S))
    img.alpha_composite(clip(hi, v_alpha(w, h, 1.0, 0.0, 0.0, 0.5).getchannel("A")))

    # glyph well
    cx, cy = WELL_CX * S, h / 2
    R = WELL_D * S / 2
    well = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    wd = ImageDraw.Draw(well)
    sign = glyph == "SIGN"
    if sign:
        glyph = CANT_STYLE
        wd.ellipse([cx - R, cy - R, cx + R, cy + R], fill=(248, 246, 250, 255))
        well.alpha_composite(clip(v_alpha(w, h, 0.0, 0.14, 0.3, 1.0, (60, 40, 70)),
                                  mask_ellipse(w, h, cx, cy, R)))
    else:
        wd.ellipse([cx - R, cy - R, cx + R, cy + R], fill=dark + (150,))
        well.alpha_composite(clip(v_alpha(w, h, 0.0, 0.18, 0.2, 0.9),
                                  mask_ellipse(w, h, cx, cy, R)))
    wd = ImageDraw.Draw(well)
    wd.ellipse([cx - R, cy - R, cx + R, cy + R], outline=(255, 255, 255, 90), width=int(1.5 * S))
    img.alpha_composite(well)

    gl = None
    if glyph:
        gl = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        GLYPHS[glyph](ImageDraw.Draw(gl), cx, cy, R * (0.74 if sign else 0.68), font)
        if sign:
            red = Image.new("RGBA", (w, h), SIGN_RED + (255,))
            red.putalpha(gl.getchannel("A"))
            img.alpha_composite(red)
            gl = None
    if glyph and gl is not None:
        sh = Image.new("RGBA", (w, h), dark + (0,))
        sh.putalpha(gl.getchannel("A").point(lambda v: int(v * 0.7)))
        sh = sh.filter(ImageFilter.GaussianBlur(1.2 * S))
        img.alpha_composite(sh, (0, int(1.5 * S)))
        img.alpha_composite(gl)

    # label: centred in the area right of the well, dark stroke + drop shadow
    tx = ((text_x0 + (W - TEXT_PAD_R)) / 2) * S
    ty = h / 2 + 1 * S
    stroke = int(2.4 * S)
    shl = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(shl).text((tx, ty + 2.5 * S), label, font=font, anchor="mm",
                             fill=dark + (200,), stroke_width=stroke, stroke_fill=dark + (200,))
    shl = shl.filter(ImageFilter.GaussianBlur(1.0 * S))
    img.alpha_composite(shl)
    tl = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(tl).text((tx, ty), label, font=font, anchor="mm", fill=(255, 255, 255, 255),
                            stroke_width=stroke, stroke_fill=dark + (255,))
    img.alpha_composite(tl)

    return img.resize((W, H), Image.LANCZOS)

def mask_ellipse(w, h, cx, cy, R):
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).ellipse([cx - R, cy - R, cx + R, cy + R], fill=255)
    return m

def main():
    global CANT_STYLE
    args = [a for a in sys.argv[1:]]
    for flag in ("--sheet", "--cant-style"):
        if flag in args:
            i = args.index(flag); del args[i:i + 2]
    if "--cant-style" in sys.argv:
        CANT_STYLE = sys.argv[sys.argv.index("--cant-style") + 1]
    out_dir = args[0] if args else str(DEFAULT_OUT)
    sheet_path = sys.argv[sys.argv.index("--sheet") + 1] if "--sheet" in sys.argv else None
    imgs = []
    W = badge_width()
    for stem, label, glyph, stops in BADGES:
        im = make_badge(stem, label, glyph, stops, W)
        im.save(f"{out_dir}/status_{stem}.png")
        imgs.append((stem, im))
        print(stem, im.size)
    if sheet_path:
        # preview: full size on the left, in-game size (28.5px tall) on the right, dark board ground
        colw = max(im.width for _, im in imgs) + 20
        rowh = H + 14
        sheet = Image.new("RGBA", (colw * 2 + 260, rowh * ((len(imgs) + 1) // 2) + 20), (24, 20, 36, 255))
        for i, (_, im) in enumerate(imgs):
            x = 10 + (i % 2) * colw
            y = 10 + (i // 2) * rowh
            sheet.alpha_composite(im, (x, y))
        # small row: in-game size
        sx = colw * 2 + 10
        sy = 10
        for _, im in imgs:
            sm = im.resize((max(1, round(im.width * 28.5 / H)), 29), Image.LANCZOS)
            sheet.alpha_composite(sm, (sx, sy))
            sy += 36
        sheet.save(sheet_path)

if __name__ == "__main__":
    main()
