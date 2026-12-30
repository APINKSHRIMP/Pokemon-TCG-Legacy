"""Goldridge's rooms: the inn and its bunks, the card shop with the barred windows, the aquarium, the dark room
with the big tank in it and the arena."""
import numpy as np
from PIL import ImageDraw

from drawn import drawn
from halls import FLOORS, MATS, Hall, ev, inn as inn_tile
from room_kit import T, Area, Image, beside, carpet, sea_window, sheet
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


def bar(w, back):
    """The inn's bar, its right-hand end running `back` pixels to the wall; the left-hand one stands against the room's side."""
    whole = drawn("255b", 3, 150)
    side, top = 17, whole.height - 34
    out = Image.new("RGBA", (w, back + 34))
    front = whole.crop((0, top, whole.width, whole.height))
    out.paste(front.crop((side, 0, 60, 34)), (0, back))
    for x in range(43, w - 60, 40):
        out.paste(front.crop((56, 0, 96, 34)), (x, back))
    out.paste(front.crop((whole.width - 60, 0, whole.width, 34)), (w - 60, back))
    d, wood, ink = ImageDraw.Draw(out), front.getpixel((75, 6)), front.getpixel((75, 33))
    d.rectangle((w - side, 0, w - 1, back + 6), fill=wood)
    d.line((w - side, 0, w - side, back + 1), fill=ink)
    d.line((w - 1, 0, w - 1, back + 12), fill=ink)
    d.line((w - 2, 0, w - 2, back + 10), fill=front.getpixel((75, 13)))
    return out


def inn():
    r = Hall("Goldridge_Inn", 25, 19, "log", "red_brown", wall_rows=3)
    r.way_out("Goldridge_Harbour", MATS["red"])
    # the bar stands right by the back wall, shut in at both ends, with the bottles and the pans behind it
    top, right = 98, 180
    for x in (36, 135):
        shelf = drawn("255b", 2, 56)
        r.put(shelf, x - 28, r.wall + 3 - shelf.height)
    for x in (75, 97):
        r.hang(pan(), x, 30)
    im = bar(right - 5, top - r.wall)
    r.put(im, 5, r.wall)
    r.solid(5, top, right - 5, 15)
    r.solid(right - 14, r.wall - 20, 14, top - r.wall + 30)
    for name, x in (("Innkeeper", 56), ("Food_Seller", 126)):
        r.marker(name, x, top - 15)
    taps = drawn("255b", 6, 30)
    r.put(taps, 91 - 15, top + 7 - taps.height, over=True)
    stool = drawn(BUNK, 3, 15)
    for x in (24, 91, 160):
        r.put(stool, x - 7, 128)
    # the fire, with a rug to sit round
    r.lay(drawn(LODGE, 13, 74), 252, 122)
    r.stand(drawn(LODGE, 2, 54), 252, 86, depth=18)
    r.stand(drawn(LODGE, 9, 28), 308, 100, depth=12)
    r.hang(drawn(LODGE, 10, 34), 312, 20)
    r.wall_door(drawn("57_mine_inside", 11, 23), "Goldridge_Inn_Room", 358)
    # barrels to sit at, a stool on each side
    barrel, cloth = drawn(LODGE, 6, 76), drawn(LODGE, 7, 76)
    for x, y, im in ((66, 228, barrel), (166, 228, cloth), (330, 214, barrel)):
        r.put(im, x - 38, y - im.height)
        r.solid(x - 14, y - 26, 28, 22)
    for name, x, y in (("Table_Player", 37, 199), ("Table_Olly", 95, 199), ("Table_Ellie", 137, 199), ("Table_Alexander", 195, 199), ("Bill", 301, 185), ("By_The_Fire", 252, 112)):
        r.marker(name, x, y)
    r.stand(drawn(LODGE, 8, 20), 380, 290, depth=9)
    for i, at in enumerate(((200, 136), (352, 130), (262, 176), (250, 250), (118, 262)), 1):
        r.marker("Spot_%d" % i, *at)
    r.signs.append(("Fire", "The fire's been lit since the inn opened. Nobody's ever found out how to put it out.", 252, 92, 50, 20))
    lights(r, (90, 70), (358, 70), (66, 200), (166, 200), (330, 186))
    r.light(252, 84, 2.2, 0.8)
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
        r.counter(beside(case, till), x, 88, ((who, 13),), lift=5)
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


def doorway(w, h):
    """The way into the dark room: the same white frame as the tanks, open at the bottom, with the light of the big tank behind."""
    out = tank(w, h + 12).crop((0, 0, w, h))
    d = ImageDraw.Draw(out)
    d.rectangle((16, 15, w - 17, h), (26, 34, 66, 255))
    d.rectangle((16, 15, w - 17, 52), (44, 112, 166, 255))
    d.rectangle((16, 15, w - 17, 30), (70, 160, 200, 255))
    d.rectangle((16, 53, w - 17, 57), (196, 202, 222, 255))
    d.rectangle((16, 58, w - 17, 62), (40, 62, 104, 255))
    out.alpha_composite(carpet(62, h - 62, (40, 80, 128, 255)), (w // 2 - 31, 64))
    return out


def aquarium():
    r = Hall("Goldridge_Aquarium", 60, 21, "blue", "stone", wall_rows=6)
    middle = r.w // 2
    r.way_out("Goldridge_Harbour", MATS["blue"])
    r.lay(carpet(62, 208, (52, 104, 158, 255)), middle, 216)
    r.put(doorway(100, 98), middle - 50, 14)
    r.door("Goldridge_Aquarium_Tunnel", middle, 104, "below", (40, 16))
    r.arrivals.add("Goldridge_Aquarium_Tunnel")
    for i, x in enumerate((84, 226, 368, 592, 734, 876), 1):
        im = tank(*TANK, *LIVING[i])
        r.put(im, x - TANK[0] // 2, 28)
        r.solid(x - TANK[0] // 2, 100, TANK[0], 18)
        r.marker("Tank_%d" % i, x, 28 + 15 + 30)
        r.signs.append(("Tank_%d" % i, SAYS[i - 1], x, 124, 90, 20))
        r.light(x, 84, 1.7, 0.45)
    bench = drawn("256_aquarium_viewing", 5, 62, 24)        # without a back: they are there for the tanks
    for x in (155, 297, 663, 805):
        r.stand(bench, x, 206, depth=10, tall=False)
    # the fishing desk on the left, the presents on the right
    case, till = drawn("44_gift_shop", 5, 32, 25), drawn(CARDS, 4, 34, 30)
    r.counter(beside(drawn("44_gift_shop", 4, 30, 25), till), 96, 270, (("Rod_Desk", 11),), lift=5)
    r.counter(beside(case, till), 864, 270, (("Gift_Seller", 12),), lift=5)
    fern = drawn("40_corridor", 9, 20)
    for x in (18, 942):
        r.stand(fern, x, 318, depth=12)
    for name, x, y in (("Keeper", 540, 160), ("Olly", 214, 152), ("Ellie", 240, 152)):
        r.marker(name, x, y)
    for i, at in enumerate(((60, 160), (196, 170), (348, 160), (592, 156), (720, 158), (880, 164), (300, 250), (600, 280), (350, 300)), 1):
        r.marker("Spot_%d" % i, *at)
    lights(r, (middle, 100), (middle, 240), (96, 260), (864, 260), (240, 300), (720, 300))
    return r


def wide_tank(w, h, *inside):
    """A whole wall of water in a dark steel frame: (the tank, the posts that stand in front of it). inside: (sheet, thing on it, x, width)."""
    left, middle = (drawn("256_aquarium_viewing", n, wide, h) for n, wide in ((1, 131), (2, 124)))
    lid, foot, post = 26, 32, 18
    out, posts = Image.new("RGBA", (w, h)), Image.new("RGBA", (w, h))
    water = sand(sea_water(w, h - lid - foot), 10)
    for sheet_name, n, x, wide in inside:
        im = drawn(sheet_name, n, wide)
        water.alpha_composite(im, (round(x - im.width / 2), water.height - 3 - im.height))
    out.paste(water, (0, lid))
    bays, line = 4, middle.crop((60, 0, 61, h))
    for x in range(w):
        out.paste(line.crop((0, 0, 1, lid)), (x, 0))
        out.paste(line.crop((0, h - foot, 1, h)), (x, h - foot))
    d = ImageDraw.Draw(out)
    for x in range(w // 24, w, w // 12):
        d.line((x, h - foot + 10, x, h - 3), fill=(24, 24, 52, 255))
    side = left.crop((0, lid, post, h - foot))
    for x in range(bays + 1):
        posts.paste(side, (min(w - post, max(0, w * x // bays - post // 2)), lid))
    return out, posts


def viewing_room():
    """Dark, with one enormous tank for a back wall and benches to sit and look at it."""
    w, h, top, low = 800, 320, 10, 168
    r = Area("Goldridge_Aquarium_Tunnel", w // T, h // T)
    navy = recolour(sheet(FLOORS["navy"][0]).crop(FLOORS["navy"][1]), lambda c: (c[0] * 0.8 + 14, c[1] * 0.8 + 16, c[2] * 0.72 + 16))
    for y in range(0, h, navy.height):
        for x in range(0, w, navy.width):
            r.ground.paste(navy, (x, y))
    d = ImageDraw.Draw(r.ground)
    d.rectangle((0, 0, w, top + 6), (30, 36, 66, 255))
    # the light of the water on the floor
    glow = Image.new("RGBA", (w, h))
    gd = ImageDraw.Draw(glow)
    for deep, by in ((64, 26), (42, 28), (20, 32)):
        gd.rectangle((0, low, w, low + deep), (96, 206, 226, by + 0))
        r.ground.alpha_composite(glow)
        glow.paste((0, 0, 0, 0), (0, 0, w, h))
    big, posts = wide_tank(w - 12, low - top, ("257b", 1, 74, 92), ("257b", 9, 142, 34), ("257b", 11, 28, 18), ("257b", 4, 262, 116), ("257b", 10, 338, 18), ("257b", 7, 362, 42),
                           ("257b", 2, 474, 96), ("257b", 11, 536, 18), ("257b", 6, 566, 48), ("257b", 9, 620, 34), ("257b", 3, 690, 86), ("257b", 8, 754, 38), ("257b", 10, 648, 18))
    r.put(big, 6, top)
    # posts, and the shine on the glass, go in front of whoever swims by
    r.put(posts, 6, top, over=True)
    shine = Image.new("RGBA", (w, h))
    sd = ImageDraw.Draw(shine)
    for x in (54, 250, 446, 640):
        for off, wide in ((0, 16), (24, 6)):
            u = x + off
            sd.polygon([(u + 34, top + 18), (u + 34 + wide, top + 18), (u + wide, top + 84), (u, top + 84)], (255, 255, 255, 34))
    r.over.alpha_composite(shine)
    for x in (0, w - 5):
        d.rectangle((x, 0, x + 4, h), (30, 36, 66, 255))
    r.solid(0, 0, w, low - 8)
    for x in (-T, w - 5):
        r.solid(x, 0, T + 5, h)
    r.solid(0, h, w, T)
    r.put(MATS["blue"], 384, h - 18)
    r.door("Goldridge_Aquarium", 400, h - 4, "above", (48, 12))
    r.spawn = (400, h - 36)
    long = drawn("256_aquarium_viewing", 5, 82, 29)
    for x in (280, 520):
        r.stand(long, x, 238, depth=10, tall=False)
    for x in (140, 660):
        r.stand(long, x, 276, depth=10, tall=False)
    for name, x in (("Player", 261), ("Olly", 299), ("Ellie", 501), ("Alexander", 539)):
        r.marker("Bench_" + name, x, 222)
    r.marker("Tank_1", 400, top + 70)
    for i, at in enumerate(((150, 206), (330, 200), (596, 206), (690, 200)), 1):
        r.marker("Spot_%d" % i, *at)
    fern = drawn("40_corridor", 9, 20)
    for x in (18, w - 18):
        r.stand(fern, x, h - 8, depth=12)
    r.signs.append(("Glass", "A Lapras goes past on the other side of the glass, and has a good look at you.", 200, low + 10, 60, 24))
    r.signs.append(("Glass_2", "There's a nose print on the glass. It's on the other side.", 640, low + 10, 60, 24))
    for x in range(60, w, 136):
        r.light(x, 120, 1.6, 0.35)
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


ROOMS = {"Goldridge_Inn": inn, "Goldridge_Inn_Room": bunks, "Goldridge_Card_Shop": card_shop, "Goldridge_Aquarium": aquarium, "Goldridge_Aquarium_Tunnel": viewing_room, "Goldridge_Arena": arena}
