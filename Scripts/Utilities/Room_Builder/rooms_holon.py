"""Indoors in Holon: the institute's lab with the domed machine in the middle, the guest house, and the card shop."""
from PIL import ImageDraw

from drawn import drawn
from halls import MATS, Hall
from room_kit import Image, beside, carpet
from town_kit import recolour

MACHINE, LAB, CARDS, HOME, BEDS, STOVE, PLANTS, OFFICE = "89_research_inside", "78_lab", "43_card_shop", "39_hotel_room", "97_bedroom", "16_inn_and_mine", "190_plants_inside", "194_office"
INK = (62, 44, 58, 255)
CLAY, CLAY_LIGHT = (206, 108, 84, 255), (236, 150, 116, 255)
ROSE, ROSE_EDGE, SKY, SKY_EDGE = (222, 142, 170, 255), (250, 214, 224, 255), (96, 158, 196, 255), (206, 234, 244, 255)


def holon_room(name, cols, rows, floor="planks", mat="red"):
    """Cream walls with a clay band along the foot and a scalloped one along the top, as on every house in the village."""
    r = Hall(name, cols, rows, "cream", floor, wall_rows=3)
    d = ImageDraw.Draw(r.ground)
    d.rectangle((0, r.wall - 9, r.w, r.wall - 2), fill=CLAY, outline=INK)
    d.line((0, r.wall - 8, r.w, r.wall - 8), fill=CLAY_LIGHT)
    for x in range(0, r.w, 24):
        d.pieslice((x, 4, x + 24, 26), 0, 180, fill=CLAY, outline=INK)
        d.arc((x + 3, 6, x + 21, 23), 20, 160, fill=CLAY_LIGHT)
    d.rectangle((0, 6, r.w, 14), fill=CLAY, outline=INK)
    r.way_out("Holon_Village", MATS[mat])
    return r


def clay(im):
    """The space lab's furniture with its red stripes in Holon's clay and its white gone cream."""
    return recolour(im, lambda c: (206, 108, 84) if c[0] > c[1] + 80 and c[0] > c[2] + 60 else (min(255, c[0] * 1.02), c[1] * 0.97, c[2] * 0.89) if min(c) > 120 else c)


def pink_window(w=46, h=30):
    """What's outside: a pink meadow, a turquoise tree, and a sky doing its best."""
    im = Image.new("RGBA", (w, h), (188, 226, 244, 255))
    d = ImageDraw.Draw(im)
    d.rectangle((0, h * 0.6, w, h), fill=(240, 184, 204, 255))
    d.ellipse((w * 0.56, h * 0.26, w * 0.88, h * 0.74), fill=(92, 192, 188, 255), outline=(36, 116, 130, 255))
    d.ellipse((w * 0.14, h * 0.4, w * 0.36, h * 0.7), fill=(248, 214, 116, 255), outline=(190, 138, 50, 255))
    d.rectangle((0, 0, w - 1, h - 1), outline=INK)
    d.rectangle((1, 1, w - 2, h - 2), outline=(255, 248, 232, 255))
    d.line((w // 2, 1, w // 2, h - 2), fill=(255, 248, 232, 255))
    return im


def metal_sign(size=30):
    """Holon's sign, off the Metal Energy, in a round frame."""
    im = Image.new("RGBA", (size, size))
    d = ImageDraw.Draw(im)
    d.ellipse((0, 0, size - 1, size - 1), fill=(172, 182, 198, 255), outline=INK)
    d.ellipse((2, 2, size - 3, size - 3), outline=(232, 238, 244, 255))
    m, low, k = size / 2, size * 0.68, size * 0.3
    for p, q in (((m, size * 0.16), (m - k, low)), ((m - k, low), (m + k, low)), ((m + k, low), (m, size * 0.16))):
        d.line((*p, *q), fill=(70, 78, 98, 255), width=3)
    d.ellipse((m - 4, size * 0.46 - 3, m + 4, size * 0.46 + 5), fill=(240, 244, 248, 255), outline=(70, 78, 98, 255))
    return im


def plant(r, n, x, base, wide=22):
    r.stand(drawn(PLANTS, n, wide), x, base, depth=11)


def read(r, name, text, cx, base, wide):
    r.signs.append((name, text, cx, base + 14, wide, 22))


def lab():
    r = holon_room("Holon_Lab", 34, 22, "stone")
    mid = r.w // 2
    r.lay(carpet(220, 150, ROSE, ROSE_EDGE), mid, 206)
    im = drawn(MACHINE, 1, 118)
    r.stand(im, mid, 226, depth=62)
    for x, y in ((mid, 130), (mid - 44, 150), (mid + 44, 150)):
        r.light(x, y, 1.8, 0.5)
    for x in (120, r.w - 120):
        r.stand(clay(drawn(MACHINE, 2, 66)), x, r.wall + 34, depth=22)
        r.light(x, r.wall + 6, 1.7, 0.45)
    for x in (44, 198, r.w - 198):
        r.stand(drawn(MACHINE, 3, 60), x, r.wall + 26, depth=16)
    r.stand(drawn(MACHINE, 7, 62), r.w - 42, r.wall + 26, depth=16)
    for x in (84, r.w - 84):
        r.hang(metal_sign(28), x, 18)
    r.stand(clay(drawn(LAB, 6, 66)), mid, r.wall + 24, depth=10)
    r.stand(clay(drawn(LAB, 4, 74)), 60, 170, depth=24)
    r.stand(clay(drawn(LAB, 3, 32)), 30, 236, depth=16)
    r.stand(clay(drawn(LAB, 3, 32)), 70, 236, depth=16)
    for x in (30, 70):
        r.light(x, 214, 1.4, 0.5)
    r.stand(clay(drawn(LAB, 9, 50)), r.w - 54, 176, depth=18)
    r.stand(drawn(MACHINE, 4, 40), r.w - 40, 246, depth=18)
    r.stand(drawn(MACHINE, 6, 104), 78, 318, depth=24)
    r.stand(drawn(CARDS, 11, 60), r.w - 74, 318, depth=26)
    for x in (36, 120):
        r.stand(drawn(CARDS, 13, 16), x, 336, depth=9)
    for x in (r.w - 118, r.w - 30):
        r.stand(drawn(CARDS, 13, 16), x, 312, depth=9)
    for n, x in ((12, mid - 60), (12, mid + 60)):
        plant(r, n, x, r.h - 10)
    for x in (120, 270, r.w - 120):
        r.light(x, 290, 2.0, 0.45)
    read(r, "Whiteboard", "Six theories. Five are crossed out. The sixth says \"MILK?\"", mid, r.wall + 24, 60)
    read(r, "Machine", "The machine measures types. It's never wrong. It says the kettle's Dragon.", mid, 228, 90)
    read(r, "Tubes", "Two tubes of something green. It's lime cordial. They wanted the place to look busy.", 50, 238, 60)
    read(r, "Robot_Arm", "A robot arm. It shuffles. It's been asked to stop bridging, it's showing off.", r.w - 54, 178, 50)
    for name, at in {"Table_Left": (mid - 76, 262), "Table_Right": (mid + 76, 262), "Meet": (mid, 286), "Board": (mid - 66, 112), "Desk_Left": (120, 114), "Desk_Right": (r.w - 120, 114)}.items():
        r.marker(name, *at)
    for i, at in enumerate(((120, 118), (r.w - 120, 118), (96, 196), (r.w - 96, 210), (150, 316), (r.w - 140, 336), (mid + 84, 122), (170, 260), (r.w - 170, 260)), 1):
        r.marker("Spot_%d" % i, *at)
    return r


def guest_house():
    r = holon_room("Holon_Guest_House", 26, 18, "planks", "blue")
    mid = r.w // 2
    r.lay(carpet(118, 70, ROSE, ROSE_EDGE), mid, 206)
    for x, n in ((40, 2), (96, 1)):
        bed = drawn(BEDS, n, 38)
        r.stand(bed, x, 60 + bed.height, depth=bed.height - 16, tall=False)
    bed = drawn(BEDS, 2, 38)
    r.marker("Bed", 38, 60 + bed.height - 14)
    r.marker("Pokemon_Bed", 40, 164)
    r.stand(drawn(HOME, 3, 24), 68, 84, depth=14)
    r.stand(drawn(BEDS, 6, 54), r.w - 40, r.wall + 34, depth=22)
    r.stand(drawn(BEDS, 5, 38), r.w - 96, r.wall + 20, depth=15)
    r.hang(pink_window(), 160, 24)
    r.hang(pink_window(), 262, 24)
    r.stand(drawn(STOVE, 4, 36), mid + 6, r.wall + 26, depth=16)
    r.light(mid + 6, r.wall + 10, 1.8, 0.55)
    r.stand(drawn(CARDS, 12, 66), r.w - 64, 196, depth=28)
    for x, base in ((r.w - 108, 190), (r.w - 20, 190), (r.w - 64, 218)):
        r.stand(drawn(CARDS, 13, 16), x, base, depth=9)
    r.stand(drawn(HOME, 6, 32), mid - 46, 196, depth=18, tall=False)
    r.stand(drawn(HOME, 6, 32), mid + 46, 196, depth=18, tall=False)
    r.stand(drawn(CARDS, 14, 18), mid, 204, depth=10)
    r.stand(drawn(BEDS, 10, 56), 44, 250, depth=18)
    plant(r, 12, 92, r.h - 10)
    plant(r, 9, r.w - 26, r.h - 10)
    read(r, "Stove", "The stove. It's Grass type today, so it's a bit damp. Breakfast is salad.", mid + 6, r.wall + 26, 40)
    read(r, "Trophies", "Three cups for \"Best Guest\". They're all the same guest. He owns the house.", 60, 246, 50)
    for name, at in {"Host": (132, 122), "Meet": (mid, 236)}.items():
        r.marker(name, *at)
    for i, at in enumerate(((mid - 74, 214), (mid + 78, 226), (r.w - 118, 214), (150, 150), (r.w - 112, 118)), 1):
        r.marker("Spot_%d" % i, *at)
    for x, y in ((66, 90), (mid, 180), (r.w - 64, 170), (r.w - 60, 80)):
        r.light(x, y)
    return r


def card_shop():
    r = holon_room("Holon_Card_Shop", 26, 17, "tan", "red")
    mid = r.w // 2
    r.lay(carpet(150, 86, SKY, SKY_EDGE), mid, 182)
    case, till = drawn(CARDS, 1, 40, 28), drawn(CARDS, 4, 38, 32)
    for who, x in (("Pack_Seller", 118), ("Deck_Seller", r.w - 118)):
        r.counter(beside(beside(case, till), drawn(CARDS, 7, 40, 28)), x, 106, ((who, 0),), lift=5)
        for side in (-1, 1):
            r.stand(drawn(CARDS, 5, 30), x + side * 44, 84, depth=14)
    r.stand(drawn(CARDS, 5, 30), mid - 17, 84, depth=14)
    r.stand(drawn(CARDS, 5, 30), mid + 17, 84, depth=14)
    r.hang(metal_sign(28), mid, 16)
    r.hang(pink_window(40, 28), 24, 26)
    r.hang(pink_window(40, 28), r.w - 24, 26)
    r.stand(drawn(CARDS, 11, 56), 62, 214, depth=28, tall=False)
    r.stand(drawn(CARDS, 11, 56), r.w - 62, 214, depth=28, tall=False)
    for x in (22, 102, r.w - 102, r.w - 22):
        r.stand(drawn(CARDS, 13, 17), x, 208, depth=10, tall=False)
    r.stand(drawn(CARDS, 10, 44), 30, 152, depth=20, tall=False)
    r.stand(drawn(CARDS, 10, 44), r.w - 30, 152, depth=20, tall=False)
    for n, x in ((12, mid - 58), (12, mid + 58)):
        plant(r, n, x, r.h - 10)
    read(r, "Card_Table", "Cards by type. There's a Bulbasaur in every pile.", 30, 154, 44)
    for i, at in enumerate(((mid - 44, 160), (mid + 48, 176), (62, 236), (r.w - 62, 236), (mid, 214), (118, 146), (r.w - 118, 146)), 1):
        r.marker("Spot_%d" % i, *at)
    for x, y in ((118, 80), (r.w - 118, 80), (mid, 170), (62, 206), (r.w - 62, 206)):
        r.light(x, y)
    return r
