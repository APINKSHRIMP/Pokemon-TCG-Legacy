"""The EX League's camp: a clearing between the wood and a lake. A chalk line runs through the middle of it. Team Magma's red
tents stand to the west of the line, Team Aqua's blue ones to the east by the water, each round its own fire. South of the road
is the big fire that everybody shares."""
import numpy as np
from PIL import Image, ImageDraw

from city_kit import curve, drawn
from room_kit import flip
from rooms_camp import aqua_tent, magma_tent
from tile_kit import BUSHES, GREEN, ROCKS, Ground, Kit, keep_clear, marks, picture_of, quarter, recolour, run_on, shift

W, H, MID = 1120, 912, 500               # MID is the line
ROAD = 560
RED, BLUE = 290, 710                     # the middle of each camp
BIG_TENTS, FIRES, SOUTH = 214, 356, 700  # where the leaders' tents, the two fires and the big fire stand
CROSS = 250                              # the path from tent to tent and on to the jetty
TENT_ROWS, TENT_OUT = (344, 424), 110
VOLCANO = (150, 226)
BLACK_TENT, STALL = (MID, 212), (MID, 372)
BATH = (806, 214)
LIGHTHOUSE = (946, 536)
JETTY, JETTY_END = (872, 226, 1048, 274), (984, 226, 1064, 290)
SUBMARINE = (990, 372)
NEW_SEA = (704, 672, 768, 720)
SECRET = (836, 796)                      # Team Rocket's desk in the wood
LAKE = [(884, -20), (892, 120), (876, 240), (888, 360), (904, 436), (960, 466), (1010, 500), (1020, 566), (1000, 620), (960, 676), (980, 760), (1010, 830), (1020, 940), (1200, 940), (1200, -20)]
WAYS = (([(-16, ROAD), (300, ROAD), (640, ROAD), (944, ROAD)], 50), ([(RED, CROSS), (RED, ROAD)], 40), ([(BLUE, CROSS), (BLUE, ROAD)], 40), ([(RED - 8, CROSS), (904, CROSS)], 40),
        ([(MID, ROAD), (MID, SOUTH)], 44), ([(210, SOUTH - 6), (MID, SOUTH), (736, SOUTH + 40)], 40), ([(736, SOUTH + 40), (800, 780), (836, 816)], 40))
ROUNDS = ((RED, FIRES, 66, 46), (BLUE, FIRES, 66, 46), (MID, SOUTH + 6, 104, 62), (836, 816, 60, 34))
CHALK = (250, 248, 238, 255)
DEBUG_AT = (60, 616)


def greener(c):
    """The drawn grass, in the green of the rest of the game."""
    if c[1] >= c[0] and c[1] > c[2] + 14:
        return c[0] * 0.86, c[1], c[2] * 0.74
    return (c[0] * 0.74, c[1] * 0.97, min(255, c[2] * 1.14)) if c[2] >= c[0] + 8 else c


def softer(c):
    """The bright old drawings, in the quieter colours of everything round them."""
    grey = (c[0] + c[1] + c[2]) / 3
    return tuple(v * 0.74 + grey * 0.2 + 14 for v in c)


SHORE = Ground("711_lake_shore_tiles_v2", 1, greener)
PATH = Ground("712_lake_ground_tiles", 1, greener)
WOOD = ("oak_a", "oak_b", "oak_c", "oak_d", "oak_e", "oak_f")


class Camp(Kit):
    trees_of = {name: (GREEN, n) for n, name in enumerate(WOOD, 1)}
    lays = {"grass": (SHORE, 0), "tarn": (SHORE, 1)}


def camp():
    t = Camp("EX_Camp", W // 16, H // 16, seed=17)
    t.start()
    t.spawn = (90, ROAD)
    t.fill("grass", 0, 0, W, H)
    water = t.drawing(("shape", curve(LAKE)))
    way = t.lay_ground(PATH, t.drawing(*[("line", points, wide) for points, wide in WAYS], *[("round", x - a, y - b, x + a, y + b) for x, y, a, b in ROUNDS]))
    t.water = t.lay_ground(SHORE, water) | t.lay_ground(SHORE, t.drawing(("box", *NEW_SEA)))
    t.fill("tarn", 0, 0, W, H, picture_of(whole_tiles(t.water)))
    run_on(t, way)
    chalk(t)
    t.busy |= way
    t.grass = ~way & ~t.water & ~shift(t.water, 0, -8)
    t.jetty((JETTY, JETTY_END), [(x, y) for x, y in ((912, 230), (952, 230), (984, 230), (1064, 230), (912, 278), (952, 278), (984, 294), (1064, 294))])
    t.phone = {"way": way, "water": t.water, "decks": t.decks}
    between(t)
    magma(t)
    aqua(t)
    lakeside(t)
    shared(t)
    rockets(t)
    t.door("EX_Hub", 8, ROAD, "right", (14, 52))
    for x, y in LAMP_SPOTS:
        t.lamp_post(x, y)
    growing(t)
    keep_clear(t, [DEBUG_AT, *PEOPLE.values()])
    t.busy |= t.water
    woods(t)
    walls(t)
    marks(t, MARKS, PEOPLE)
    t.person("MR.DEBUG", *DEBUG_AT)
    t.gather_lights()
    return t


def whole_tiles(water):
    """Only the tiles that are water from edge to edge."""
    rows, cols = H // 16, W // 16
    full = water[:rows * 16, :cols * 16].reshape(rows, 16, cols, 16).all(axis=(1, 3))
    return np.kron(full, np.ones((16, 16), dtype=bool))


def chalk(t):
    """One line, drawn by somebody walking backwards with a stick of chalk."""
    d = ImageDraw.Draw(t.ground)
    for n, y in enumerate(range(BLACK_TENT[1] + 6, ROAD - 26, 3)):
        x = round(MID + 0.8 * np.sin(n / 9) + 0.6 * np.sin(n / 3.1))
        if n % 19 != 7:
            d.rectangle((x - 1, y, x + 1, y + 2), fill=CHALK)


def lit(im, colour=(255, 206, 120)):
    """The way in of a tent with a lamp on inside."""
    px = np.asarray(im).astype(int)
    dark = (px[:, :, 3] > 200) & (px[:, :, :3].max(axis=2) < 100) & (px[:, :, :3].max(axis=2) - px[:, :, :3].min(axis=2) < 60)
    ys, xs = np.indices(dark.shape)
    dark &= (abs(xs - im.width / 2) < im.width * 0.22) & (ys > im.height * 0.4) & (ys < im.height - 2)
    out = np.zeros(px.shape, dtype=np.uint8)
    out[dark] = (*colour, 255)
    return Image.fromarray(out)


def standing(t, im, cx, base, glow=None, target=None, size=(20, 12), depth=None):
    """A tent or a hut with its shadow and the room it needs."""
    t.shadow(im.width, cx, base)
    t.build(im, cx, base, depth=depth or round(im.height * 0.5), inset=3, glow=glow)
    t.take(cx - im.width / 2 - 4, base - im.height, cx + im.width / 2 + 4, base + 10)
    if target:
        t.door(target, cx, base - 4, "below", size)


def burning(im):
    """What of a drawn fire shines at night."""
    px = np.asarray(im).astype(int)
    hot = (px[:, :, 3] > 200) & (px[:, :, 0] > 214) & (px[:, :, 0] > px[:, :, 2] + 70)
    out = np.zeros(px.shape, dtype=np.uint8)
    out[hot] = np.asarray(im)[hot]
    return Image.fromarray(out)


def fire(t, n, x, base, reach, energy=0.8):
    """A camp fire in its ring of stones; number 2 has the pot over it."""
    im = quarter("732_camp_fires", n)
    t.build(im, x, base, depth=20, inset=2, glow=burning(im))
    t.take(x - im.width / 2 - 4, base - im.height, x + im.width / 2 + 4, base + 6)
    t.light(x, base - 14, reach, energy)


def thing(t, n, x, base, depth=None):
    t.stand("734_camp_things", n, x, base, depth)


def logs(t, x, y, out):
    for side in (-1, 1):
        im = quarter("734_camp_things", 5)
        t.shadow(im.width, x + side * out, y)
        t.build(im if side < 0 else flip(im), x + side * out, y, depth=9, inset=1)
        t.take(x + side * out - 20, y - 12, x + side * out + 20, y + 4)


def between(t):
    """What belongs to both sides or to neither: the black tent and the stall."""
    tent = recolour(drawn("20_camp", 3, 60), softer)
    standing(t, tent, *BLACK_TENT, glow=lit(tent))
    t.read("Black_Tent", "A black tent, exactly on the line. Both sides say it belongs to the other side. Somebody inside is doing sums.", *BLACK_TENT, 44)
    red, blue = (drawn("98_market", n, 54) for n in (6, 2))
    stall, half, roof = red.copy(), red.width // 2, round(red.height * 0.47)
    stall.paste(blue.crop((half, 0, blue.width, roof)), (half, 0))
    standing(t, recolour(stall, softer), *STALL, depth=24)
    t.light(STALL[0], STALL[1] - 16, 1.6, 0.6)


def camp_of(t, middle, row, seat, big, target):
    """The leader's tent, four small ones and a fire: the same on both sides, since nobody would have less than the others."""
    marquee = recolour(drawn("20_camp", big, 100), softer)
    standing(t, marquee, middle, BIG_TENTS, glow=lit(marquee), target=target, size=(28, 12))
    t.light(middle, BIG_TENTS - 10, 1.6, 0.5)
    for i, base in enumerate(TENT_ROWS):
        for side in (-1, 1):
            n = 3 * row + 1 + (i + (side > 0)) % 3
            im = quarter("731_camp_tents", n)
            standing(t, im, middle + side * TENT_OUT, base, glow=lit(quarter("731_camp_tents", 3 * row + 2)) if (middle + side * TENT_OUT, base) == LOUD else None)
    logs(t, middle, FIRES + 4, seat)


def magma(t):
    camp_of(t, RED, 0, 58, 4, "EX_Camp_Magma_Tent")
    fire(t, 2, RED, FIRES, 2.8)
    t.read("Saucepan", "A pot of beans. \"PROPERTY OF MAXIE\", it says on the handle. Under that, in blue, \"IS IT?\"", RED, FIRES, 44)
    x, base = VOLCANO
    standing(t, quarter("735_camp_cave", 4), x, base, depth=52)
    t.read("Volcano", "Team Magma's volcano. It's a heap of stones with a kettle in it. Inside is their secret hideout: two brooms, and a rota.", x, base, 44)
    for n, u, v in ((2, 236, 462), (3, 206, 462)):
        thing(t, n, u, v, 12)


def aqua(t):
    camp_of(t, BLUE, 1, 58, 5, "EX_Camp_Aqua_Tent")
    fire(t, 1, BLUE, FIRES, 2.8)
    t.light(LOUD[0], LOUD[1] - 14, 1.8, 0.55)
    t.read("Loud_Tent", "Somebody in there is trying to get to sleep by counting Mareep. Out loud. They've lost one, and they've gone back for it.", *LOUD, 40)
    standing(t, recolour(drawn("73_blue_base", 12, 44), softer), *BATH, depth=24)
    t.read("Bath", "A bath, out in the open. \"ARCHIE'S\", it says on the side. Under that, in red, \"HALF ARCHIE'S\".", *BATH, 46)
    for n, u, v in ((2, 770, 462), (4, 798, 462), (4, 822, 462)):
        thing(t, n, u, v, 12)
    x, base = WASHING
    line = quarter("734_camp_things", 10)
    for side in (-1, 1):
        t.solid(x + side * (line.width / 2 - 3) - 3, base - 6, 6, 6)
    t.build(line, x, base, depth=6, inset=0, solid=False)
    t.take(x - line.width / 2, base - line.height, x + line.width / 2, base + 4)
    t.read("Washing_Line", "A washing line. Half of it's Magma's and half of it's Aqua's, and all of it has run.", x, base, 60)


def lakeside(t):
    """The first submarine, moored by the jetty, and the lighthouse at the end of the road."""
    sub = recolour(drawn("20_camp", 9, 140), softer)
    t.boat(sub, *SUBMARINE)
    t.take(SUBMARINE[0] - 74, SUBMARINE[1] - sub.height, SUBMARINE[0] + 74, SUBMARINE[1] + 8)
    t.read("Submarine", "Team Aqua's submarine. It's a pedalo. There's a bell on the handlebars.", SUBMARINE[0] + 10, JETTY_END[3] - 22, 40)
    t.boat(quarter("715_lake_things", 1), 1052, 676, "Moored_2")
    px = np.array(recolour(drawn("207_towers", 1, 66), softer))
    low = px[round(len(px) * 0.5):]
    stripe = (low[..., 3] > 200) & (low[..., 0] > 130) & (low[..., 0] > low[..., 2] * 1.4)
    low[stripe] = np.stack([low[..., 2] * 0.8, low[..., 1] * 0.6 + 70, np.minimum(255, low[..., 0] * 1.02), low[..., 3]], axis=-1).astype("uint8")[stripe]
    glow, lamp = np.zeros_like(px), px[:round(len(px) * 0.42)].astype(int)
    glow[:len(lamp)][(lamp[..., 3] > 200) & (lamp[..., 2] > lamp[..., 0] + 30)] = (255, 232, 140, 255)
    x, base = LIGHTHOUSE
    standing(t, Image.fromarray(px), x, base, glow=Image.fromarray(glow), depth=34)
    t.light(x, base - len(px) * 0.72, 3.4, 0.45)
    t.read("Lighthouse", "A lighthouse. Magma painted the top half and Aqua painted the bottom half. They both say that theirs is the half that works.", x, base, 40)


def shared(t):
    """The big fire everybody uses, the scouts to the west of it, and to the east the sea that Team Aqua has made so far."""
    fire(t, 1, MID, SOUTH, 4.2, 0.95)
    logs(t, MID, SOUTH - 2, 64)
    for n, x in ((1, 240), (2, 314), (1, 388)):
        im = quarter("784_desert_things", n)
        standing(t, im, x, 666, glow=lit(im))
    thing(t, 7, 160, 666, 10)
    t.read("Knots", "A board of knots, with their names. The last one's called \"HELP\".", 160, 666, 40)
    for n, x in ((1, 112), (2, 82)):
        thing(t, n, x, 668, 12)
    x0, y0, x1, y1 = NEW_SEA
    thing(t, 4, x1 + 20, y0 + 6, 10)
    t.solid(x0 + 4, y0 + 6, x1 - x0 - 8, y1 - y0 - 12)
    t.take(x0 - 8, y0 - 8, x1 + 8, y1 + 8)
    t.read("New_Sea", "A hole with water in it. It's Team Aqua's new sea. They've been carrying it over in a bucket since March.", (x0 + x1) // 2, y1 - 4, 60)
    t.stand(BUSHES, 6, 150, 520, 10)
    t.read("Big_Bush", "A bush. Somebody turned left at it. It's not even that big.", 150, 520, 40)


def rockets(t):
    """A clearing in the wood where nobody is meant to look. There's a path to it, with a lamp."""
    x, y = SECRET
    standing(t, recolour(drawn("75_hideout", 4, 62), softer), x, y)
    t.read("Boardroom", "A desk, in a wood. There's a bell on it, and a bowl of mints. This is what the nine percent pays for.", x, y, 56)


LOUD = (BLUE + TENT_OUT, TENT_ROWS[1])
WASHING = (616, 516)
LAMP_SPOTS = ((70, 530), (250, 530), (400, 530), (600, 598), (760, 530), (880, 530), (120, 598), (408, 598), (850, 598), (240, 222), (340, 222), (660, 222), (760, 222), 
              (448, 638), (552, 638), (888, 806), (862, 222))
STONES = ((78, 262, 4), (842, 480, 3), (870, 640, 4), (930, 740, 5), (600, 780, 3), (900, 150, 4), (430, 330, 2), (572, 440, 2), (660, 660, 2))
SHRUBS = ((372, 236, 2), (636, 236, 4), (842, 150, 6), (900, 690, 2), (420, 800, 6), (200, 800, 4), (560, 800, 2), (440, 500, 4), (92, 470, 2))


def growing(t):
    for what, spots in ((ROCKS, STONES), (BUSHES, SHRUBS)):
        for x, y, n in spots:
            if t.free(x - 12, y - 10, x + 12, y + 2):
                t.stand(what, n, x, y, 8)
    for x, y in ((924, 100), (930, 420), (1070, 440), (1040, 560), (1030, 760), (1080, 120)):
        for k, (dx, dy) in enumerate(((0, 0), (22, 8), (-14, 14))):
            t.flat(quarter("715_lake_things", 6 + k), x + dx, y + dy)


def woods(t):
    ys, xs = np.indices((H, W))
    t.thicket = ((ys < 168) | (xs < 60) & (abs(ys - ROAD) > 90) | (ys > 806) | (xs > 680) & (ys > 756) | (xs < 130) & (ys < 480)) & t.grass
    t.wood_of(WOOD, t.thicket, 34, 26)


def walls(t):
    ys, xs = np.indices((H, W))
    shut = t.water & ~t.decks | (xs < 16) & (abs(ys - ROAD) > 26) | (ys < 130) | (ys > H - 20)
    land = ~t.water
    rim = t.decks & ~(shift(t.decks, 5, 0) & shift(t.decks, -5, 0) & shift(t.decks, 0, 4) & shift(t.decks, 0, -4))
    near = shift(land, 14, 0) | shift(land, -14, 0)
    shut |= rim & ~land & ~(near & shift(t.decks, 0, 5) & shift(t.decks, 0, -5))
    t.block(picture_of(shut), 8)
    t.fishing.append(("Fish_Right", JETTY_END[2] - 12, 252, 20, 26))


MARKS = {"Welcome": (250, ROAD), "Stall": (MID - 38, 370), "Stall_Front": (MID, 398), "Line": (MID, 460), "Meet": (MID, SOUTH + 40), "Black_Tent_Front": (MID, 234),
         "Archie": (BLUE, 242), "Maxie": (RED, 242), "Red_Giver": (330, ROAD - 16), "Blue_Giver": (330, ROAD + 16),
         "Boss_Giovanni": (MID, 270), "Boss_Archie": (MID + 46, 286), "Boss_Maxie": (MID - 46, 286), "Pan": (RED, FIRES + 22), "Tub": (BATH[0], BATH[1] + 20), "Loud": (LOUD[0], LOUD[1] + 22)}
# where everybody stands: r is Magma's half, b is Aqua's, l is along the line and the road, s is the south, k are Team Rocket's places
PEOPLE = {"r1": (366, 544), "r2": (330, 490), "r3": (238, 390), "r4": (346, 392), "r5": (206, 262), "r6": (120, 262), "r7": (140, 420), "r8": (400, 262),
          "b1": (366, 582), "b2": (764, 256), "b3": (866, 420), "b4": (930, 254), "b5": (770, 500), "b6": (640, 440), "b7": (660, 392), "b8": (1000, 256),
          "l1": (446, 420), "l2": (554, 420), "l3": (430, 380), "l4": (420, 284), "l5": (590, 644), "l6": (584, 262), "l7": (476, 500), "l8": (560, 330), "l11": (640, 586), "l12": (230, 586), "l13": (720, 586),
          "s1": (384, 694), "s2": (180, 740), "s3": (236, 694), "s4": (310, 694), "s5": (118, 540), "s6": (400, 740), "s7": (902, 566), "s8": (790, 716), "s9": (300, 750), "s10": (650, 770),
          "s12": (540, 588), "s14": (640, 690), "s15": (690, 736), "s16": (916, 640), "s16b": (752, 752),
          "k1": (806, 830), "k2": (866, 830), "k3": (770, 780), "k4": (536, 384), "fire": (596, 720), "tent": (100, 700)}


MAPS = {"EX_Camp": camp, "EX_Camp_Aqua_Tent": aqua_tent, "EX_Camp_Magma_Tent": magma_tent}
