"""The Neo Tournament's two rooms: the Gym Challenge's own hall and lobby, in silver and gold."""
import colorsys

from drawn import drawn
from halls import Hall, ev
from room_kit import T, Area, Image, carpet
from scene_art import picture
from town_kit import recolour

INSIDE = "12_tournament_inside"
CLOTH, GOLD = (88, 94, 114, 255), (222, 178, 78, 255)


def silver_and_gold(im):
    """The bright rails turn to gold and every other blue to silver."""
    def change(c):
        h, s, v = colorsys.rgb_to_hsv(*(k / 255 for k in c))
        if 0.44 < h < 0.70 and s > 0.12:
            if s > 0.9 and v > 0.55 and h < 0.54:
                return tuple(k * 255 for k in colorsys.hsv_to_rgb(0.115, 0.68, min(1, v * 0.96)))
            return tuple(k * 255 for k in colorsys.hsv_to_rgb(0.64, 0.10, min(1, v * 0.86 + 0.06 if s > 0.5 else v)))
        return c
    return recolour(im, change)


def rope(length):
    """Gold posts with a rope between them, `length` posts long."""
    post = drawn(INSIDE, 6, 46)
    out = Image.new("RGBA", ((length - 1) * 38 + 8, post.height))
    for i in range(length - 1):
        out.alpha_composite(post, (i * 38, 0))
    return out


def reception():
    r = Hall("Neo_Tournament_Reception", 24, 16, "cream", "stone")
    r.way_out("Port_Silver", carpet(36, 18, CLOTH, GOLD, pattern=False))
    # the arena's open doors in the middle of the back wall, a runner all the way to them and a guard beside them
    middle = r.w // 2
    r.lay(carpet(52, 176, CLOTH, GOLD), middle, 50 + 88)
    r.wall_door(ev(384, 6, 423, 40), "Neo_Tournament_Hall", middle)
    r.person("Neo Security", middle + 40, 66)
    for side in (-1, 1):
        r.hang(drawn(INSIDE, 4, 28), middle + side * 48, 14)
        r.stand(rope(2), middle + side * 54, 122, depth=9)
        r.stand(rope(2), middle + side * 54, 172, depth=9)
    # the desk in the back corner, and somewhere to sit in the other
    r.counter(drawn(INSIDE, 1, 88, 28), 58, 86, (("Desk", 0),))
    r.lay(carpet(92, 60, CLOTH, GOLD), 318, 104)
    seat = silver_and_gold(ev(160, 270, 208, 302))
    r.stand(seat, 318, 96, tall=False, depth=20)
    r.stand(silver_and_gold(ev(256, 296, 304, 318)), 318, 134, tall=False)
    for x in (18, 366):
        r.stand(ev(128, 164, 144, 206), x, 72, depth=12)
        r.stand(ev(128, 164, 144, 206), x, 246, depth=12)
    for x, y in ((68, 60), (middle, 70), (318, 80), (middle, 180)):
        r.light(x, y)
    return r


W, H = 784, 736
MIDDLE = W // 2
# Falkner to Morty at the front, then Bugsy's elders, and Clair at the back on the stage. (name, from the middle, y)
LEADERS = (("Clair", 0, 343), ("Chuck", -116, 446), ("Jasmine", 0, 446), ("Pryce", 116, 446),
           ("Falkner", -132, 536), ("Bugsy", -56, 536), ("Whitney", 56, 536), ("Morty", 132, 536))


def hall():
    r = Area("Neo_Tournament_Hall", W // T, H // T)
    # the Gym Challenge hall's floor, glass wall and three stands
    stone = ev(0, 0, 16, 16)
    for y in range(176, H, 16):
        for x in range(0, W, 16):
            r.ground.paste(stone, (x, y))
    for names, at in ((("Wall", "Windows", "Windows2", "Stand_Left", "Stand_Right"), 216), (("Stand_Top",), 200)):
        r.ground.alpha_composite(silver_and_gold(picture("Gym_Challenge_Hall", names, W, H, (at, 224))))
    r.solid(0, 0, W, 170)
    r.solid(MIDDLE - 194, 160, 388, 106)
    for x in (0, W - 150):
        r.solid(x, 240, 150, 372)
    r.solid(-T, 0, T + 6, H)
    r.solid(W - 6, 0, T + 6, H)
    r.solid(0, H, W, T)
    # the carpet and the long way in
    r.put(carpet(344, 300, CLOTH, GOLD), MIDDLE - 172, 306)
    walk = carpet(76, 160, CLOTH, GOLD)
    r.put(walk.crop((0, 8, 76, 160)), MIDDLE - 38, 596)
    r.ground.paste(CLOTH, (MIDDLE - 33, 590, MIDDLE + 33, 606))
    for x in range(MIDDLE - 175, MIDDLE + 160, 38):
        r.put(rope(2), x, 290)
    r.solid(MIDDLE - 172, 304, 344, 6)
    for side in (-1, 1):
        for i in range(3):
            r.put(rope(2), MIDDLE + side * 60 - 23 + side * i * 38, 588)
        r.solid(MIDDLE + side * 105 - 62, 600, 124, 7)
        for y in range(630, 730, 34):
            r.stand(rope(2).crop((0, 0, 9, 22)), MIDDLE + side * 44, y + 8, depth=8)
    r.door("Neo_Tournament_Reception", MIDDLE, H - 4)
    r.spawn = (MIDDLE, H - 34)
    # Clair's stage, and a table for each of the others
    stage = drawn(INSIDE, 3, 112)
    r.put(stage, MIDDLE - 56, 400 - stage.height + 14)
    table = drawn(INSIDE, 2, 52, 28)
    for name, dx, y in LEADERS:
        x = MIDDLE + dx
        if name == "Clair":
            r.solid(x - 54, 400 - 40, 26, 40)
            r.solid(x + 28, 400 - 40, 26, 40)
            r.solid(x - 28, y + 6, 56, 10)
        else:
            r.put(table, x - 26, y + 15)
            r.solid(x - 26, y + 15, 52, 15)
        r.marker(name, x, y)
    r.marker("Announcer", MIDDLE - 84, 366)
    n = 0
    for row in range(3):
        for i in range(10):
            n += 1
            r.marker("Top_%d" % n, MIDDLE - 157 + i * 35, 240 - row * 28, "Seats")
    for side, mirror in (("Left", False), ("Right", True)):
        n = 0
        for col, x in enumerate((125, 91, 58, 25)):
            for i in range(9):
                n += 1
                y = 324 - col * 15 + i * 28
                r.marker("%s_%d" % (side, n), W - x if mirror else x, y, "Seats")
    plant = ev(128, 164, 144, 206)
    for x in (70, W - 70):
        r.stand(plant, x, 226, depth=12)
        r.stand(plant, x, 680, depth=12)
    for x in (MIDDLE - 130, MIDDLE, MIDDLE + 130):
        for y in (350, 450, 550):
            r.light(x, y)
    r.light(MIDDLE, 680)
    for x in (70, W - 70):
        for y in (330, 480):
            r.light(x, y)
    r.light(MIDDLE, 220, 2.2)
    return r


ROOMS = {"Neo_Tournament_Reception": reception, "Neo_Tournament_Hall": hall}
