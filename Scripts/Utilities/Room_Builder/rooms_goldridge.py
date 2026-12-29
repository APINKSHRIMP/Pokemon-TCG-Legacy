"""Goldridge's rooms: the inn and its bunks, the card shop with the barred windows, the aquarium, the tunnel under
the water and the arena."""
import numpy as np
from PIL import ImageDraw

from drawn import drawn
from halls import MATS, Hall, ev, inn as inn_tile
from room_kit import T, Area, Image, beside, carpet, flip, sea_window
from room_props import P
from scene_art import picture
from town_kit import recolour

LODGE, BUNK, CARDS, TANKS, REEF = "60_inn_inside", "16_inn_and_mine", "43_card_shop", "61_aquarium_more", "51_reef"
INK = (44, 36, 66, 255)


def lights(r, *spots):
    for x, y in spots:
        r.light(x, y)


# -- the inn -------------------------------------------------------------------------------------------
def pan():
    return recolour(drawn(BUNK, 10, 24), lambda c: (min(255, c[0] * 1.45 + 30), c[1] * 1.15 + 14, c[2] * 0.45))


def inn():
    r = Hall("Goldridge_Inn", 25, 19, "log", "red_brown", wall_rows=3)
    r.way_out("Goldridge_Harbour", MATS["red"])
    # the bar, with the mugs behind it and stools in front
    r.hang(drawn(LODGE, 4, 38), 30, 20)
    for x in (66, 94, 122):
        r.hang(pan(), x, 30)
    r.counter(drawn(BUNK, 2, 138, 31), 80, 112, (("Innkeeper", -34), ("Food_Seller", 34)))
    stool = drawn(BUNK, 3, 15)
    for x in (24, 80, 136):
        r.put(stool, x - 7, 146)
    # the fire, with a rug to sit round
    r.lay(drawn(LODGE, 13, 74), 226, 118)
    r.stand(drawn(LODGE, 2, 54), 226, 86, depth=18)
    r.stand(drawn(LODGE, 9, 28), 286, 98, depth=12)
    r.hang(drawn(LODGE, 10, 34), 286, 20)
    r.wall_door(drawn("57_mine_inside", 11, 23), "Goldridge_Inn_Room", 358)
    # barrels to sit at, a stool on each side
    barrel, cloth = drawn(LODGE, 6, 76), drawn(LODGE, 7, 76)
    for x, y, im in ((66, 228, barrel), (166, 228, cloth), (330, 208, barrel)):
        r.put(im, x - 38, y - im.height)
        r.solid(x - 14, y - 26, 28, 22)
    for name, x, y in (("Table_Player", 37, 199), ("Table_Olly", 95, 199), ("Table_Ellie", 137, 199), ("Table_Alexander", 195, 199), ("Bill", 301, 179), ("By_The_Fire", 226, 110)):
        r.marker(name, x, y)
    r.stand(drawn(LODGE, 8, 20), 380, 290, depth=9)
    for i, at in enumerate(((176, 140), (352, 130), (270, 170), (250, 250), (130, 262)), 1):
        r.marker("Spot_%d" % i, *at)
    r.signs.append(("Fire", "The fire's been lit since the inn opened. Nobody's ever found out how to put it out.", 226, 92, 50, 20))
    lights(r, (80, 80), (358, 70), (66, 200), (166, 200), (330, 180))
    r.light(226, 84, 2.2, 0.8)
    return r


def bunks():
    r = Hall("Goldridge_Inn_Room", 16, 13, "log", "planks", wall_rows=3)
    r.way_out("Goldridge_Inn", MATS["red"])
    bed = drawn(BUNK, 1, 50)
    for x in (34, 90, 222):
        r.stand(bed, x, 60 + bed.height, depth=bed.height - 16, tall=False)
    r.hang(sea_window(46, 28), 158, 22)
    r.stand(inn_tile(224, 192, 256, 224), 158, 92, depth=18)
    r.signs.append(("TV", "There's nothing on.", 158, 104, 34, 22))
    r.lay(drawn(LODGE, 11, 84), 128, 150)
    for name, x, y in (("Bed", 86, 60 + bed.height - 14), ("Olly", 34, 134), ("Ellie", 222, 134), ("Alexander", 190, 132), ("Bill", 128, 124), ("Pokemon_Bed", 62, 172)):
        r.marker(name, x, y)
    r.stand(drawn(LODGE, 8, 20), 238, 190, depth=9)
    lights(r, (90, 80), (190, 80), (128, 150))
    return r


# -- the card shop -------------------------------------------------------------------------------------
def barred():
    """The windows of the days when gold was weighed in here."""
    im = sea_window(48, 28)
    d = ImageDraw.Draw(im)
    for x in range(6, 46, 7):
        d.rectangle((x, 1, x + 1, 27), (62, 58, 74, 255))
        d.line((x, 1, x, 27), (132, 130, 146, 255))
    return im


def card_shop():
    r = Hall("Goldridge_Card_Shop", 22, 15, "log", "planks")
    r.way_out("Goldridge_Harbour", MATS["gold"])
    case, till = drawn(CARDS, 1, 34, 25), drawn(CARDS, 4, 34, 30)
    for who, x in (("Pack_Seller", 66), ("Deck_Seller", 176), ("Card_Buyer", 286)):
        r.counter(beside(case, till), x, 88, ((who, -17),), lift=5)
        r.hang(barred(), x, 17)
    for x in (18, 121, 231, 334):
        r.stand(drawn(CARDS, 5, 28), x, 70, depth=16)
    r.lay(drawn(LODGE, 12, 120), 176, 164)
    for x in (56, 296):
        r.stand(drawn(CARDS, 11, 40), x, 190, tall=False, depth=26)
        for side in (-1, 1):
            r.stand(drawn(CARDS, 13, 16), x + side * 32, 186, tall=False, depth=14)
    r.marker("Trainee", 226, 142)
    for i, at in enumerate(((100, 150), (142, 196), (250, 200)), 1):
        r.marker("Spot_%d" % i, *at)
    lights(r, (66, 60), (176, 60), (286, 60), (56, 180), (296, 180))
    return r


# -- the aquarium --------------------------------------------------------------------------------------
def sea_water(w, h, light=(92, 200, 226), dark=(26, 104, 168)):
    """Lighter at the top, in broad bands, with a few slanting rays."""
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[:, :, 3] = 255
    for y in range(h):
        k = (y * 7 // max(1, h)) / 6
        out[y, :, :3] = [round(a + (b - a) * k) for a, b in zip(light, dark)]
    ys, xs = np.indices((h, w))
    ray = ((xs + ys // 2) % 94 < 9) & (ys < h * 0.6)
    out[ray, :3] = np.minimum(255, out[ray, :3].astype(int) + 14)
    return Image.fromarray(out)


def sand(im, deep, bumps=((0, 0),)):
    d = ImageDraw.Draw(im)
    d.rectangle((0, im.height - deep, im.width, im.height), (226, 206, 154, 255))
    d.line((0, im.height - deep, im.width, im.height - deep), (246, 232, 190, 255))
    for x in range(5, im.width, 23):
        d.line((x, im.height - deep // 2, x + 6, im.height - deep // 2), (202, 178, 126, 255))
    return im


def tank(w, h, *inside):
    """A window onto the water in a heavy white frame. inside: (thing from the reef sheet, x, width)."""
    frame = drawn("3_aquarium", 2, 150)
    top, bottom, side = 15, 12, 16
    out = Image.new("RGBA", (w, h))
    water = sand(sea_water(w - side * 2 + 2, h - top - bottom + 2), 8)
    for n, x, wide in inside:
        im = drawn(REEF, n, wide)
        water.alpha_composite(im, (round(x - im.width / 2), water.height - 3 - im.height))
    out.paste(water, (side - 1, top - 1))
    middle = frame.crop((20, 0, 130, frame.height))
    for x in range(side, w - side, middle.width):
        part = middle.crop((0, 0, min(middle.width, w - side - x), frame.height))
        out.paste(part.crop((0, 0, part.width, top)), (x, 0))
        out.paste(part.crop((0, frame.height - bottom, part.width, frame.height)), (x, h - bottom))
    for x, box in ((0, (0, side)), (w - side, (frame.width - side, frame.width))):
        post = frame.crop((box[0], 0, box[1], frame.height))
        out.paste(post.crop((0, top, side, frame.height - bottom)).resize((side, h - top - bottom)), (x, top))
        out.paste(post.crop((0, 0, side, top)), (x, 0))
        out.paste(post.crop((0, frame.height - bottom, side, frame.height)), (x, h - bottom))
    return out


TANK = (132, 92)
LIVING = {1: ((1, 22, 24), (10, 80, 26)), 2: ((7, 18, 18), (7, 82, 18), (7, 66, 14)), 3: ((10, 24, 30), (6, 82, 22)), 4: ((3, 20, 24), (5, 78, 26)), 5: ((8, 52, 62),), 6: ((9, 50, 22), (2, 18, 22), (4, 84, 24))}
SAYS = ("\"MAGIKARP AND FRIENDS. The Magikarp is the one in charge. Nobody knows why.\"", "\"HORSEA. They hold on to things with their tails so that they don't float off. So does the keeper.\"",
        "\"TENTACOOL. They're 99% water. The other 1% is why there's a lid.\"", "\"LUVDISC. If you see two of them together, please be quiet and walk away slowly.\"",
        "\"MANTINE. The little ones underneath are Remoraid. They think it's a bus.\"", "\"SEAKING. King of this tank. The Qwilfish didn't vote.\"")


def aquarium():
    r = Hall("Goldridge_Aquarium", 60, 21, "blue", "stone", wall_rows=6)
    middle = r.w // 2
    r.way_out("Goldridge_Cliff", MATS["blue"])
    r.lay(carpet(62, 206, (52, 104, 158, 255)), middle, 216)
    # the way into the tunnel is the tunnel itself: its first two ribs come right into the room
    tube = drawn("3_aquarium", 4, 112)
    mouth = tube.crop((0, tube.height - 122, 112, tube.height))
    r.put(mouth, middle - 56, 0)
    r.door("Goldridge_Aquarium_Tunnel", middle, 104, "below", (40, 16))
    r.arrivals.add("Goldridge_Aquarium_Tunnel")
    for i, x in enumerate((84, 226, 368, 592, 734, 876), 1):
        im = tank(*TANK, *LIVING[i])
        r.put(im, x - TANK[0] // 2, 28)
        r.solid(x - TANK[0] // 2, 100, TANK[0], 18)
        r.marker("Tank_%d" % i, x, 28 + 15 + 30)
        r.signs.append(("Tank_%d" % i, SAYS[i - 1], x, 124, 90, 20))
        r.light(x, 84, 1.7, 0.45)
    bench = drawn(TANKS, 6, 42)
    for x in (155, 297, 663, 805):
        r.stand(bench, x, 206, depth=12)
    # the fishing desk on the left, the presents on the right
    case, till = drawn("44_gift_shop", 5, 32, 25), drawn(CARDS, 4, 34, 30)
    r.counter(beside(drawn("44_gift_shop", 4, 30, 25), till), 96, 270, (("Rod_Desk", -17),), lift=5)
    r.counter(beside(case, till), 864, 270, (("Gift_Seller", -16),), lift=5)
    fern = drawn("40_corridor", 9, 20)
    for x in (18, 942):
        r.stand(fern, x, 318, depth=12)
    for name, x, y in (("Keeper", 540, 160), ("Olly", 214, 152), ("Ellie", 240, 152)):
        r.marker(name, x, y)
    for i, at in enumerate(((60, 160), (196, 170), (348, 160), (592, 156), (720, 158), (880, 164), (300, 250), (600, 280), (350, 300)), 1):
        r.marker("Spot_%d" % i, *at)
    lights(r, (middle, 100), (middle, 240), (96, 260), (864, 260), (240, 300), (720, 300))
    return r


def tunnel():
    """A glass tube along the sea bed. Water above it, water below it, and the way back in the middle."""
    w, h, top, low = 800, 288, 96, 176
    r = Area("Goldridge_Aquarium_Tunnel", w // T, h // T)
    r.ground.paste(sea_water(w, h, (64, 172, 210), (22, 86, 150)), (0, 0))
    reef = ((60, 86, 10, 44), (150, 88, 1, 30), (232, 86, 7, 20), (318, 88, 10, 38), (470, 88, 5, 32), (556, 86, 7, 20), (640, 88, 3, 30), (736, 88, 10, 46),
            (44, 282, 7, 24), (120, 284, 10, 48), (214, 284, 4, 34), (290, 284, 7, 22), (520, 284, 6, 34), (610, 284, 10, 46), (690, 284, 2, 34), (762, 284, 7, 24))
    d = ImageDraw.Draw(r.ground)
    for y in (86, h - 11):
        d.rectangle((0, y, w, y + 11), (214, 200, 156, 255))
        d.line((0, y, w, y), (240, 230, 194, 255))
        for x in range(9, w, 31):
            d.line((x, y + 5, x + 7, y + 5), (188, 170, 128, 255))
    for x, y, n, wide in reef:
        im = drawn(REEF, n, wide)
        r.put(im, x - wide // 2, y - im.height + 3)
    # the stub of tube back to the hall, then the long one across it
    white, grey, glass = (240, 242, 248, 255), (176, 182, 206, 255), (150, 224, 238, 255)
    slab = drawn("3_aquarium", 4, 224).crop((86, 60, 138, 100)).convert("RGB")
    lay = Image.new("RGBA", (w, h))
    for x in range(0, w, 52):
        for y in range(0, h, 40):
            lay.paste(slab, (x, y))
    seams = ImageDraw.Draw(lay)
    for x in range(20, w, 40):
        if not 366 < x < 434:
            seams.line((x, 0, x, h), (198, 202, 214, 255))
    d.rectangle((362, low, 438, h), glass, INK)
    r.ground.paste(lay.crop((374, low - 20, 426, h)), (374, low - 20))
    d.rectangle((-2, top, w + 2, low), glass, INK)
    r.ground.paste(lay.crop((0, top + 14, w, low - 14)), (0, top + 14))
    r.ground.paste(lay.crop((374, low - 20, 426, low + 6)), (374, low - 20))
    for y in (top + 12, low - 16):
        d.rectangle((0, y, w, y + 3), grey)
        d.line((0, y, w, y), INK)
    r.ground.paste(lay.crop((374, low - 20, 426, low + 6)), (374, low - 20))
    for x in (371, 427):
        d.rectangle((x - 1, low - 16, x + 2, h), grey)
    shine = Image.new("RGBA", (w, h))
    sd = ImageDraw.Draw(shine)
    for x in range(20, w, 80):
        sd.polygon([(x, top + 10), (x + 7, top + 2), (x + 26, top + 2), (x + 19, top + 10)], (255, 255, 255, 110))
        if not 330 < x < 440:
            sd.polygon([(x + 20, low - 3), (x + 28, low - 11), (x + 40, low - 11), (x + 32, low - 3)], (255, 255, 255, 80))
    r.ground.alpha_composite(shine)
    # the ribs: bowed, because they go over your head
    band = (INK, white, white, white, white, grey, grey, INK)
    over = r.over.load()
    for x in [k for k in range(0, w, 80) if k != 400]:
        for y in range(top - 6, low + 7):
            u = round(x - 11 * (1 - ((y - (top + low) / 2) / (low - top + 14) * 2) ** 2))
            for i, c in enumerate(band):
                if 0 <= u + i < w:
                    over[u + i, y] = c if top - 6 < y < low + 6 else INK
    for y in (low + 46, low + 92):
        for x in range(356, 445):
            v = round(y - 11 * (1 - ((x - 400) / 45) ** 2))
            for i, c in enumerate(band):
                if v + i < h:
                    over[x, v + i] = c if 356 < x < 444 else INK
    r.solid(0, 0, w, top + 4)
    for x0, x1 in ((0, 374), (426, w)):
        r.solid(x0, low - 6, x1 - x0, h - low + 6)
    for x in (-T, w):
        r.solid(x, 0, T + 2, h)
    r.door("Goldridge_Aquarium", 400, h - 6, "above", (48, 12))
    r.spawn = (400, 206)
    for name, x in (("Player", 261), ("Olly", 299), ("Ellie", 501), ("Alexander", 539)):
        r.marker("Bench_" + name, x, 132)
    for x in (280, 520):
        r.stand(beside(P["bench_museum"], P["bench_museum"]), x, 146, depth=10, tall=False)
    for name, x, y in (("Tank_1", 400, 46), ("Tank_2", 180, 234), ("Tank_3", 620, 234)):
        r.marker(name, x, y)
    for i, x in enumerate((116, 196, 596, 676), 1):
        r.marker("Spot_%d" % i, x, 130)
    r.signs.append(("Glass", "A Lapras goes past on the other side of the glass, and has a good look at you.", 200, top + 12, 60, 18))
    r.signs.append(("Glass_2", "There's a nose print on the glass. It's on the outside.", 600, top + 12, 60, 18))
    for x in range(60, w, 136):
        r.light(x, 136, 1.6, 0.35)
    return r


# -- the arena -----------------------------------------------------------------------------------------
def red(im):
    """The Gym Challenge's stands in the arena's own red."""
    return recolour(im, lambda c: (max(c) * 0.86, max(c) * 0.24, max(c) * 0.24) if c[2] > c[0] + 34 else c)


def arena():
    w, h = 784, 672
    mid, view = w // 2, 200
    r = Area("Goldridge_Arena", w // T, h // T)
    stone = ev(0, 0, 16, 16)
    for y in range(176, h, 16):
        for x in range(0, w, 16):
            r.ground.paste(stone, (x, y))
    r.ground.paste((52, 58, 92, 255), (0, 0, w, 178))
    for x in range(0, w, 56):
        r.ground.paste((66, 74, 114, 255), (x, 0, x + 3, 178))
    r.ground.paste((214, 218, 230, 255), (0, 172, w, 180))
    r.ground.paste(INK, (0, 180, w, 181))
    r.ground.alpha_composite(red(picture("Gym_Challenge_Hall", ("Stand_Left", "Stand_Right"), w, h, (216, 200))))
    # the big screen
    frame = drawn("4_arena", 3, 476)
    top = frame.crop((0, 0, 476, 12))
    foot = frame.height - round(frame.height * 0.21)
    r.put(frame.crop((0, 0, 476, 24)), mid - 238, 8)
    body = frame.crop((0, 24, 476, 60))
    for y in range(32, 152, 36):
        r.put(body.crop((0, 0, 476, min(36, 152 - y))), mid - 238, y)
    r.put(frame.crop((0, foot - 14, 476, frame.height)), mid - 238, 152)
    r.solid(0, 0, w, 172)
    for x in (0, w - 150):
        r.solid(x, 216, 150, 372)
    r.solid(-T, 0, T + 6, h)
    r.solid(w - 6, 0, T + 6, h)
    r.solid(0, h, w, T)
    r.marker("Board", mid, 92)
    # the stage and its table, up three steps
    stage = drawn("4_arena", 2, 300)
    x0, y0 = mid - 150, 262
    r.put(carpet(74, h - y0 - stage.height + 20, (176, 48, 56, 255)), mid - 37, y0 + stage.height - 12)
    r.put(stage, x0, y0)
    k = 300 / 500
    r.solid(x0 + 60, y0 - 4, 180, 16)
    for side in (-1, 1):
        r.solid(mid + side * 141 - 8, y0 + 40, 16, 84)
        for i in range(5):
            r.solid(mid + side * (88 + i * 12) - 7, y0 + 4 + i * 9, 14, 12)
            r.solid(mid + side * (88 + i * 12) - 7, y0 + 158 - i * 9, 14, 12)
        r.solid(mid + side * 66 - 26, y0 + 146, 52, 38)
    r.solid(mid - 78, y0 + 40, 156, 60)
    for name, x, y in (("Announcer", mid + 104, y0 + 34), ("President", mid - 100, y0 + 34), ("Table_Left", mid - 94, y0 + 66), ("Table_Right", mid + 94, y0 + 66), ("Stage_Alexander", mid - 16, y0 + 122), ("Stage_Bill", mid + 50, y0 + 122),
                       ("Waiting_Player", mid - 70, 520), ("Waiting_Olly", mid - 104, 520), ("Waiting_Ellie", mid - 104, 488), ("Waiting_Alexander", mid - 70, 488), ("Mum", mid + 84, 490), ("Dad", mid + 116, 490),
                       ("Giovanni", mid + 96, 560), ("Silver", mid + 132, 560)):
        r.marker(name, x, y)
    for side, mirror in (("Left", False), ("Right", True)):
        n = 0
        for col, x in enumerate((125, 91, 58, 25)):
            for i in range(9):
                n += 1
                r.marker("%s_%d" % (side, n), w - x if mirror else x, 300 - col * 15 + i * 28, "Seats")
    r.door("Goldridge_Ridge", mid, h - 4)
    r.put(MATS["red"], mid - 16, h - 18)
    r.spawn = (mid, h - 34)
    r.signs.append(("Table", "It's the big table. There's a tiny card reader on each side, and a tiny sign. \"NO SOUP.\"", mid, y0 + 104, 90, 18))
    r.signs.append(("Microphone", "You tap the microphone. All the way up at the top of the stands, somebody drops their lunch.", mid + 104, y0 + 60, 24, 20))
    r.stand(P["microphone"], mid + 118, y0 + 74, depth=8)
    for x in (20, w - 20):
        r.stand(ev(128, 164, 144, 206), x, 650, depth=12)
    r.light(mid, y0 + 80, 3.2, 0.7)
    for x, y in ((200, 260), (584, 260), (200, 480), (584, 480), (mid, 560), (70, 330), (714, 330), (70, 480), (714, 480)):
        r.light(x, y)
    return r


ROOMS = {"Goldridge_Inn": inn, "Goldridge_Inn_Room": bunks, "Goldridge_Card_Shop": card_shop, "Goldridge_Aquarium": aquarium, "Goldridge_Aquarium_Tunnel": tunnel, "Goldridge_Arena": arena}
