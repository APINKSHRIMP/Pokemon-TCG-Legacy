"""Builds the holo masks behind CardFoil (Scripts/Global_Scripts/Card_Foil.gd): which part of each holo card's
picture is foil. One greyscale sheet per set in Image_Assets/Card_Foil_Masks/, plus Foil_Index.json.

    python Scripts/Utilities/card_foil_build.py WORK_FOLDER [--proof] [set_id ...]

Nearly every holo prints its foil BEHIND the Pokemon (or the person, or the Energy symbol). Shining cards and the
Dragon Frontiers ex and Stars print it ON the Pokemon. Other Stars are foil all over.
The Pokemon is cut out by BiRefNet (pip install rembg "onnxruntime-gpu[cuda,cudnn]" scipy; the models download
themselves into U2NET_HOME). Cut-outs are kept in WORK_FOLDER, so a second run only packs.
--proof also saves a picture of every card there with the plain (not foil) part painted out.

A NEW SET: measure its picture window into WINDOWS (left, top, right, bottom on a 600 x 825 card), run this and look
at the proof. A Pokemon that came out wrong goes in TRICKY (another model or a calmed-down picture), and in
WHOLE_PICTURE if nothing finds it. Then import in Godot.
"""
import glob
import json
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "Image_Assets" / "Card_Foil_Masks"
CARD = (600, 825)
COLUMNS = 6
SCALE = 0.5   # mask pixels per card pixel

WINDOWS = {
    "base1": (63, 98, 537, 426), "base2": (64, 94, 535, 422), "base3": (61, 91, 538, 421), "base5": (64, 94, 536, 422),
    "gym1": (64, 94, 536, 421), "gym2": (65, 97, 535, 423),
    "neo1": (66, 95, 534, 421), "neo2": (67, 96, 535, 422), "neo3": (65, 95, 534, 422), "neo4": (64, 95, 535, 424), "vs1": (66, 103, 575, 403),
    "ecard1": (59, 98, 580, 401), "ecard2": (59, 98, 578, 401), "ecard3": (60, 97, 579, 400),
    "ex1": (47, 79, 557, 388), "ex2": (43, 77, 555, 384), "ex3": (54, 84, 548, 384), "ex4": (45, 76, 558, 385),
    "ex5": (44, 77, 556, 384), "ex6": (54, 86, 546, 385), "ex7": (42, 74, 556, 382), "ex8": (42, 75, 555, 382),
    "ex9": (43, 76, 555, 382), "ex10": (44, 76, 555, 382), "ex11": (44, 76, 557, 384), "ex12": (43, 77, 555, 384),
    "ex13": (44, 76, 559, 383), "ex14": (43, 77, 556, 384), "ex15": (44, 73, 558, 383), "ex16": (43, 76, 556, 383),
}
# Cards laid out differently from the Pokemon of their set.
OTHER_WINDOWS = {
    "base5-15": (55, 187, 556, 459), "base5-16": (55, 187, 556, 459), "base5-17": (19, 111, 580, 606),
    "gym2-14": (65, 99, 532, 366), "neo1-19": (24, 117, 578, 597), "neo4-16": (19, 118, 577, 604), "ex7-111": (58, 117, 541, 400),
    **{f"gym1-{n}": (56, 187, 555, 459) for n in range(15, 20)}, **{f"gym2-{n}": (56, 189, 553, 460) for n in range(17, 21)},
    **{f"ex9-{n}": (15, 76, 584, 795) for n in range(101, 107)}, **{f"ex13-{n}": (17, 77, 584, 796) for n in range(105, 111)},
    **{f"ex16-{n}": (14, 76, 587, 795) for n in range(103, 109)},
}
# The "evolves from" badge that covers a corner of the picture on a Stage 1 or 2: centre x, y, radius x, y.
BADGES = {"base": (81, 86, 60, 58), "neo": (55, 77, 52, 50), "ex": (60, 403, 47, 42)}
# The curve on the left of an e-Card picture: how far it cuts in, across and down.
ECARD_CORNER = (140, 82)
# The leader in the bottom right corner of a Pokemon VS picture: centre x, y, radius x, y.
LEADER = (537, 405, 40, 50)
# Cards the usual model gets wrong: the model that gets them right, and how to show it the picture ("filled" = badge
# and corners covered up, "calm" = that and the foil sparkle smoothed away).
TRICKY = {
    ("birefnet-general", "calm"): (
        "base1-8 base2-3 gym2-2 gym2-11 neo4-7 ecard1-16 ecard1-22 ecard2-H2 ecard2-H4 ecard2-H9 ecard2-H31 "
        "ecard3-H9 ecard3-H20 ecard3-146 ecard3-149 ex8-11 ex9-3 ex9-5 ex10-17 ex11-3 ex11-10"
    ),
    ("birefnet-general", "filled"): (
        "ecard2-150 ecard3-H3 ex15-12"
    ),
    ("birefnet-massive", "calm"): (
        "ecard1-8 ex2-7 ex9-1 ex10-16 ex13-8 ex13-16 ex14-4 vs1-13 vs1-90"
    ),
    ("birefnet-massive", "filled"): (
        "ecard1-15 ecard2-149 ecard3-H13 ecard3-H26 ecard3-145 ex2-11 ex3-100 ex10-1 ex10-3 ex10-19 ex12-13 "
        "ex13-5 ex15-6 ex15-8"
    ),
    ("birefnet-dis", "calm"): (
        "ecard1-11 ecard2-H21"
    ),
    ("birefnet-dis", "filled"): (
        "neo4-1 ex15-9"
    ),
    ("birefnet-massive", "plain"): (
        "vs1-43"
    ),
    ("birefnet-dis", "plain"): (
        "vs1-7"
    ),
}
TRICKY = {card_id: way for way, ids in TRICKY.items() for card_id in ids.split()}
# Cards no model finds alone: Segment Anything, told where the Pokemon is and where it is not (points on a
# 500 x 300 copy of the picture).
POINTED_AT = {
    "gym2-6": ([(265, 110), (270, 185), (60, 70), (100, 190), (440, 190), (240, 260), (40, 250)],
        [(370, 60), (160, 130), (380, 250)]),
    "gym2-10": ([(100, 220), (200, 120), (350, 100), (420, 220), (370, 60)],
        [(40, 60)]),
    "gym2-13": ([(200, 45), (150, 140), (200, 210), (330, 40), (380, 90), (330, 230), (60, 90), (60, 230), (290, 120), (410, 205), (120, 275)],
        [(230, 140), (300, 250), (470, 120)]),
    "ecard1-5": ([(270, 60), (350, 60), (430, 110), (460, 180), (400, 210), (270, 190), (390, 240), (260, 168), (425, 275)],
        [(100, 200), (200, 250)]),
    "ecard1-9": ([(240, 70), (200, 140), (420, 200), (290, 230), (100, 190), (410, 100), (410, 20), (60, 150)],
        [(50, 60), (70, 240), (200, 250)]),
    "ecard1-14": ([(250, 60), (70, 170), (450, 160), (340, 90), (220, 180), (345, 25), (290, 20)],
        [(220, 220), (350, 280)]),
    "ecard1-26": ([(250, 130), (330, 70), (190, 190), (320, 210)],
        [(100, 60), (470, 80)]),
    "ecard2-H5": ([(400, 110), (450, 110), (420, 150), (350, 230), (450, 230), (355, 85)],
        [(200, 100), (200, 230), (410, 280)]),
    "ecard2-H17": ([(100, 200), (200, 220), (370, 90), (460, 80), (400, 190), (250, 280), (30, 170)],
        [(150, 80), (300, 180)]),
    "ecard2-148": ([(320, 90), (250, 100), (310, 200), (280, 220), (350, 260), (430, 270), (315, 30)],
        [(100, 150), (450, 50)]),
    "ecard3-H15": ([(100, 150), (200, 50), (330, 60), (400, 60), (100, 250), (250, 200), (360, 190), (270, 130), (180, 20), (150, 260)],
        [(470, 200), (50, 50), (300, 20)]),
    "ex5-93": ([(100, 100), (200, 130), (300, 150), (420, 60), (100, 230)],
        [(350, 270), (20, 200)]),
    "ex5-95": ([(250, 60), (250, 130), (110, 180), (440, 130), (300, 170), (130, 60), (410, 60), (50, 260), (440, 230)],
        [(200, 250), (40, 50), (380, 270)]),
    "ex5-98": ([(100, 80), (250, 100), (320, 180), (380, 220), (150, 230)],
        [(100, 200), (20, 100), (450, 60)]),
    "ex8-5": ([(300, 180), (290, 80), (180, 110), (390, 80), (290, 230)],
        [(50, 70), (440, 250)]),
    "ex8-9": ([(290, 90), (240, 160), (250, 220), (370, 180), (60, 190), (180, 100), (50, 260)],
        [(400, 60), (340, 250), (130, 60)]),
    "ex12-86": ([(250, 140), (130, 100), (390, 170), (260, 50), (350, 60), (120, 240), (430, 250), (20, 60), (480, 150), (240, 260), (300, 265)],
        [(30, 200), (420, 40), (200, 20)]),
}
# The round symbol on these sets' Energy: centre x, y and radius on the card.
ENERGY_SYMBOLS = {"ex9": (298, 505, 146), "ex13": (301, 517, 175), "ex16": (302, 518, 175)}
# Nothing to cut out: the whole picture is foil.
WHOLE_PICTURE = {"base5-17", "ex9-99"}
# Bits smaller than this share of the picture are specks, not Pokemon.
SPECK = 0.004


def cards_of(set_id):
    data = json.loads((ROOT / "Card_Set_Data" / f"{set_id}.json").read_text(encoding="utf-8"))
    return data if isinstance(data, list) else data.get("data", data.get("cards", []))


def is_holo(card):
    rarity = card.get("rarity", "")
    return "Holo" in rarity or rarity in ("Rare Shining", "Rare Secret")


def foil_part(card):
    set_id = set_of(card)
    if card["id"] in WHOLE_PICTURE:
        return "all"
    if card["rarity"] == "Rare Shining" or (set_id == "ex15" and card["rarity"] in ("Rare Holo EX", "Rare Holo Star")):
        return "pokemon"
    return "all" if card["rarity"] == "Rare Holo Star" else "background"


def set_of(card):
    return card["id"].split("-")[0]


def window_of(card):
    return OTHER_WINDOWS.get(card["id"], WINDOWS[set_of(card)])


def picture(card):
    set_id = set_of(card)
    path = ROOT / "Image_Assets" / "Card_Image_Library" / set_id / "Large" / (card["id"].replace("?", "question") + ".webp")
    image = Image.open(path).convert("RGB")
    return (image if image.size == CARD else image.resize(CARD, Image.LANCZOS)).crop(window_of(card))


def shown_as(card, how):
    """The picture as the model gets to see it."""
    art = picture(card)
    if how == "plain":
        return art
    pixels = np.asarray(art)
    clear = window_shape(card) > 0.5
    clear[:3] = clear[-3:] = clear[:, :3] = clear[:, -3:] = False
    nearest = ndimage.distance_transform_edt(~clear, return_distances=False, return_indices=True)
    spread = pixels[nearest[0], nearest[1]]
    soft = np.asarray(Image.fromarray(spread).filter(ImageFilter.GaussianBlur(8)))
    pixels = np.where(clear[..., None], spread, soft)
    if how == "calm":
        pixels = np.stack([ndimage.median_filter(pixels[..., c], 7) for c in range(3)], -1)
    return Image.fromarray(pixels.astype(np.uint8))


_sessions = {}


def model(name):
    if name not in _sessions:
        import onnxruntime
        from rembg import new_session
        if hasattr(onnxruntime, "preload_dlls"):
            onnxruntime.preload_dlls()
        # Without these the model outgrows a 16 GB card after the first picture and crawls.
        lean = {"arena_extend_strategy": "kSameAsRequested", "cudnn_conv_use_max_workspace": "0"}
        _sessions.clear()
        _sessions[name] = new_session(name, providers=[("CUDAExecutionProvider", lean), "CPUExecutionProvider"])
    return _sessions[name]


def cut_out(card, work):
    """The Pokemon in white on black, at the picture's own size."""
    if card.get("supertype") == "Energy" and set_of(card) in ENERGY_SYMBOLS:
        return symbol(card)
    name, how = TRICKY.get(card["id"], ("birefnet-general", "plain"))
    if card["id"] in POINTED_AT:
        name, how = "sam", "filled"
    kept = work / "cutouts" / f"{card['id'].replace('?', 'question')}_{name}_{how}.png"
    if not kept.exists():
        from rembg import remove
        kept.parent.mkdir(parents=True, exist_ok=True)
        art = shown_as(card, how)
        points = [{"type": "point", "label": label, "data": [x * art.width / 500, y * art.height / 300]}
                  for label, group in zip((1, 0), POINTED_AT.get(card["id"], ((), ()))) for x, y in group]
        remove(art, session=model(name), only_mask=True, sam_prompt=points).save(kept)
    cut = np.asarray(Image.open(kept).convert("L")).astype(np.float32) / 255.0
    if name == "sam":
        whole = ndimage.binary_fill_holes(ndimage.binary_closing(np.pad(cut > 0.5, 12, mode="edge"), iterations=5))[12:-12, 12:-12]
        cut = ndimage.gaussian_filter(ndimage.median_filter(whole.astype(np.float32), 9), 1.2)
    solid = cut > 0.5
    labels, count = ndimage.label(solid)
    if count:
        sizes = ndimage.sum(solid, labels, range(1, count + 1))
        specks = np.isin(labels, [i + 1 for i, size in enumerate(sizes) if size < SPECK * solid.size])
        cut[ndimage.binary_dilation(specks, iterations=4)] = 0.0
    return cut


def symbol(card):
    x, y, radius = ENERGY_SYMBOLS[set_of(card)]
    left, top, right, bottom = window_of(card)
    ys, xs = np.mgrid[top:bottom, left:right].astype(np.float32)
    return np.clip(radius - np.hypot(xs - x, ys - y) + 0.5, 0.0, 1.0)


def window_shape(card):
    """1 where the picture really shows: not under the evolution badge, not outside an e-Card's curve."""
    era = set_of(card).rstrip("0123456789")
    left, top, right, bottom = window_of(card)
    ys, xs = np.mgrid[top:bottom, left:right].astype(np.float32)
    shape = np.ones(xs.shape, np.float32)
    if era in ("ecard", "vs"):
        wide, high = ECARD_CORNER
        for corner_y, inward in ((top + high, ys < top + high), (bottom - high, ys > bottom - high)):
            curve = ((left + wide - xs) / wide) ** 2 + ((ys - corner_y) / high) ** 2 > 1.0
            shape[curve & inward & (xs < left + wide)] = 0.0
    badge = BADGES.get({"gym": "base"}.get(era, era))
    if badge and any(stage in card.get("subtypes", []) for stage in ("Stage 1", "Stage 2")):
        x, y, across, down = badge
        shape[((xs - x) / across) ** 2 + ((ys - y) / down) ** 2 < 1.0] = 0.0
    if era == "vs":
        x, y, across, down = LEADER
        shape[((xs - x) / across) ** 2 + ((ys - y) / down) ** 2 < 1.0] = 0.0
    return shape


def mask_of(card, work):
    part = foil_part(card)
    foil = np.ones(window_shape(card).shape, np.float32)
    if part != "all":
        cut = cut_out(card, work)
        foil = cut if part == "pokemon" else 1.0 - cut
    return foil * window_shape(card)


def main():
    work = Path(sys.argv[1])
    proof = "--proof" in sys.argv
    wanted = [a for a in sys.argv[2:] if not a.startswith("--")]
    OUT.mkdir(parents=True, exist_ok=True)
    index_path = OUT / "Foil_Index.json"
    index = json.loads(index_path.read_text(encoding="utf-8")) if index_path.exists() else {}
    for set_id, window in WINDOWS.items():
        if wanted and set_id not in wanted:
            continue
        cards = sorted((c for c in cards_of(set_id) if is_holo(c)), key=lambda c: TRICKY.get(c["id"], ("", ""))[0])
        cell = (round((window[2] - window[0]) * SCALE), round((window[3] - window[1]) * SCALE))
        rows = -(-len(cards) // COLUMNS)
        sheet = Image.new("L", (cell[0] * COLUMNS, cell[1] * rows))
        proofs = []
        for i, card in enumerate(cards):
            mask = Image.fromarray((mask_of(card, work) * 255).astype(np.uint8))
            sheet.paste(mask.resize(cell, Image.LANCZOS), (i % COLUMNS * cell[0], i // COLUMNS * cell[1]))
            if proof:
                art = picture(card)
                shown = Image.composite(art, Image.blend(art, Image.new("RGB", art.size, (255, 0, 255)), 0.75), mask)
                ImageDraw.Draw(shown).text((6, 6), card["id"] + " " + foil_part(card), fill=(255, 255, 0))
                proofs.append(shown.resize(cell))
        sheet.save(OUT / f"{set_id}.png", optimize=True)
        index[set_id] = {"window": window, "columns": COLUMNS, "cards": [c["id"] for c in cards],
                         "other_windows": {c["id"]: OTHER_WINDOWS[c["id"]] for c in cards if c["id"] in OTHER_WINDOWS}}
        if proof:
            page = Image.new("RGB", (cell[0] * COLUMNS, cell[1] * rows))
            for i, shown in enumerate(proofs):
                page.paste(shown, (i % COLUMNS * cell[0], i // COLUMNS * cell[1]))
            page.save(work / f"proof_{set_id}.png")
        print(set_id, len(cards), sheet.size, flush=True)
    index_path.write_text(json.dumps(index, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
