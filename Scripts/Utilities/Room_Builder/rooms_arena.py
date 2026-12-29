"""The two tournaments: the Neo Tournament's hall and lobby, dark with silver and gold, and the playing tables that both
halls put in a ring round the commentator.

    py -3 Scripts/Utilities/Room_Builder/rooms_arena.py     draws the tables of the Gym Challenge Hall, a scene made by hand
"""
import colorsys
import os

from drawn import drawn, reduce, things
from halls import Hall, ev
from room_kit import PROJECT, SHEETS, T, Area, Image, carpet
from scene_art import picture
from town_kit import recolour

INSIDE, TABLES, STAGES, CHAIRS, OFFICE = "12_tournament_inside", "66_battle_tables", "4_arena", "183_chairs", "194_office"
CLOTH, GOLD = (37, 43, 72, 255), (222, 178, 78, 255)
RING = "Gym_Challenge_Ring"


def hsv(change):
    """A recolour from hue, saturation and brightness, each 0 to 1."""
    def by(c):
        return tuple(k * 255 for k in colorsys.hsv_to_rgb(*change(*colorsys.rgb_to_hsv(*(k / 255 for k in c)))))
    return by


def after_dark(im):
    """The Gym Challenge's hall with the lights down: gold rails, night-blue glass and stone."""
    def change(h, s, v):
        if s > 0.9 and v > 0.55 and 0.44 < h < 0.54:
            return 0.115, 0.68, min(1, v * 0.92)
        if 0.44 < h < 0.70 and s > 0.7 and v > 0.75:
            return 0.62, 0.42, v * 0.52
        if 0.44 < h < 0.70 and s > 0.05:
            return 0.635, 0.50, 0.15 + 0.17 * v
        return 0.64, 0.30, v * 0.44
    return recolour(im, hsv(change))


def paint(hue, saturation=1.0, value=1.0, only=None):
    """Turns the coloured parts of a table (only: the hues between two limits) to another colour."""
    def change(h, s, v):
        if s < 0.22 or (only and not only[0] < h < only[1]):
            return h, s, v
        return hue, min(1, s * saturation), min(1, v * value)
    return hsv(change)


BLUE = (0.55, 0.75)
LEADERS_TABLES = {  # leader -> (table on the sheet, its recolour)
    "Falkner": (1, paint(0.56, 0.72, 1.35, BLUE)), "Bugsy": (2, None), "Whitney": (8, hsv(lambda h, s, v: (0.94, 0.42, v) if s < 0.22 and 0.3 < v < 0.85 else (h, s, v))),
    "Morty": (7, None), "Chuck": (3, None), "Jasmine": (1, paint(0.60, 0.16, 1.05)), "Pryce": (4, None),
    "Brock": (3, paint(0.08, 0.45, 0.82)), "Misty": (6, None), "Lt. Surge": (8, paint(0.14, 1.1, 1.04)), "Erika": (2, None),
    "Koga": (7, paint(0.86, 0.9, 1.0)), "Sabrina": (7, paint(0.93, 0.72, 1.45)), "Blaine": (5, paint(0.02, 1.1, 1.0)),
    "Giovanni": (1, paint(0.07, 0.75, 0.62, BLUE)),
}


def playing_mat(w):
    """Two halves with a few cards on each."""
    return reduce(things(STAGES)[1].crop((135, 69, 366, 137)), (w, round(w * 0.3)))


def table(leader, w):
    """A leader's playing table, with a mat and two hands of cards on it."""
    number, colour = LEADERS_TABLES[leader]
    out = drawn(TABLES, number, w)
    if colour:
        out = recolour(out, colour)
    mat = playing_mat(round(w * 0.56))
    out.alpha_composite(mat, ((w - mat.width) // 2, round(out.height * 0.16)))
    return out


def chair(cloth=None):
    out = drawn(CHAIRS, 6, 16)
    return recolour(out, cloth) if cloth else out


def commentator(w, cloth=None):
    """The commentator's desk, with a screen at each end and a microphone."""
    desk = drawn(INSIDE, 1, w)
    if cloth:
        desk = recolour(desk, cloth)
    screen = drawn(OFFICE, 5, 13)
    out = Image.new("RGBA", (w, desk.height + 4))
    out.alpha_composite(desk, (0, 4))
    for x in (7, w - 20):
        out.alpha_composite(screen, (x, 0))
    return out


def rope(length):
    """Gold posts with a rope between them, `length` posts long."""
    post = drawn(INSIDE, 6, 46)
    out = Image.new("RGBA", ((length - 1) * 38 + 8, post.height))
    for i in range(length - 1):
        out.alpha_composite(post, (i * 38, 0))
    return out


def reception():
    r = Hall("Neo_Tournament_Reception", 24, 16, "glass", "stone")
    r.ground = after_dark(r.ground)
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
    silver = hsv(lambda h, s, v: (0.115, 0.68, v) if s > 0.9 and h < 0.54 else (0.64, 0.10, v))
    seat = recolour(ev(160, 270, 208, 302), silver)
    r.stand(seat, 318, 96, tall=False, depth=20)
    r.stand(recolour(ev(256, 296, 304, 318), silver), 318, 134, tall=False)
    for x in (18, 366):
        r.stand(ev(128, 164, 144, 206), x, 72, depth=12)
        r.stand(ev(128, 164, 144, 206), x, 246, depth=12)
    for x, y in ((68, 60), (middle, 70), (318, 80), (middle, 180)):
        r.light(x, y)
    return r


W, H = 784, 784
MIDDLE = W // 2
# The stands on the sides, the carpet and the ring of leaders share one middle line, and Clair sits at the top of it.
STANDS, RING_TOP, CENTRE, RADIUS = 58, 292, 463, (158, 110)
AROUND = (("Clair", 0, -1), ("Pryce", 0.707, -0.707), ("Chuck", 1, 0), ("Whitney", 0.707, 0.707),
          ("Bugsy", 0, 1), ("Falkner", -0.707, 0.707), ("Morty", -1, 0), ("Jasmine", -0.707, -0.707))


def ropes(across, down, gap, aisle):
    """The Gym Challenge hall's rope barrier at another size, in posts: (all but the front, the front and the aisle)."""
    whole = picture("Gym_Challenge_Hall", ("Ropes_Bottom", "Ropes_Top"), 784, 660, (216, 224))
    whole = recolour(whole.crop(whole.getbbox()), paint(0.62, 0.55, 1.25, (-0.01, 0.045)))
    step = 32
    wide, high = across * step + 11, (down + aisle) * step + 22
    back, front = Image.new("RGBA", (wide, high)), Image.new("RGBA", (wide, high))
    beam, post, side = whole.crop((32, 0, 64, 22)), whole.crop((32, 0, 43, 22)), whole.crop((0, 32, 11, 64))
    for i in range(across):
        back.alpha_composite(beam, (i * step, 0))
    back.alpha_composite(post, (across * step, 0))
    for x in (0, across * step):
        for i in range(down):
            back.alpha_composite(side, (x, i * step))
    left = (across - gap) // 2
    for i in range(across):
        if not left <= i < left + gap:
            front.alpha_composite(beam.crop((0, 0, 32, 22)), (i * step, down * step))
            front.alpha_composite(post, ((i + 1) * step, down * step))
    for x in (left * step, (left + gap) * step):
        for i in range(aisle):
            front.alpha_composite(side, (x, (down + i) * step))
        front.alpha_composite(post, (x, (down + aisle) * step))
    return back, front


def hall():
    r = Area("Neo_Tournament_Hall", W // T, H // T)
    # the Gym Challenge hall's floor, glass wall and three stands
    stone = after_dark(ev(0, 0, 16, 16))
    for y in range(176, H, 16):
        for x in range(0, W, 16):
            r.ground.paste(stone, (x, y))
    for names, at in ((("Wall", "Windows", "Windows2"), (216, 224)), (("Stand_Left", "Stand_Right"), (216, 224 + STANDS)), (("Stand_Top",), (200, 224))):
        r.ground.alpha_composite(after_dark(picture("Gym_Challenge_Hall", names, W, H, at)))
    side_wall = r.ground.crop((0, 400, W, 401))
    for y in range(560, H):
        for box in ((0, 0, 8, 1), (W - 8, 0, W, 1)):
            r.ground.paste(side_wall.crop(box), (box[0], y))
    r.solid(0, 0, W, 170)
    r.solid(MIDDLE - 194, 160, 388, 106)
    for x in (0, W - 150):
        r.solid(x, 240 + STANDS, 150, 372)
    r.solid(-T, 0, T + 6, H)
    r.solid(W - 6, 0, T + 6, H)
    r.solid(0, H, W, T)
    for side in (-1, 1):
        for dx in (242, 338):
            r.put(drawn(INSIDE, 4, 44), MIDDLE + side * dx - 22, 62)
    # the carpet, the long way in and the ropes round both
    r.put(carpet(444, 384, CLOTH, GOLD), MIDDLE - 222, RING_TOP + 6)
    walk = carpet(112, 160, CLOTH, GOLD)
    foot = RING_TOP + 390
    r.put(walk.crop((0, 8, 112, 8 + H - foot)), MIDDLE - 56, foot)
    r.put(carpet(444, 384, CLOTH, GOLD).crop((60, 120, 162, 134)), MIDDLE - 51, foot - 10)
    back, front = ropes(13, 11, 3, 3)
    left = MIDDLE - back.width // 2
    r.put(back, left, RING_TOP)
    r.put(front, left, RING_TOP, over=True)
    r.solid(left, RING_TOP + 2, back.width, 8)
    low = RING_TOP + 11 * 32 + 14
    for side in (-1, 1):
        r.solid(MIDDLE + side * 208 - 4, RING_TOP, 8, low - RING_TOP + 6)
        r.solid(MIDDLE + side * 130 - 81, low, 162, 6)
        r.solid(MIDDLE + side * 48 - 4 + side * 2, low, 8, H - low)
    r.door("Neo_Tournament_Reception", MIDDLE, H - 4)
    r.spawn = (MIDDLE, H - 34)
    # the star in the middle, with the commentator on it
    star = picture("Gym_Challenge_Hall", ("STAR",), 784, 660, (216, 224))
    star = recolour(star.crop(star.getbbox()), hsv(lambda h, s, v: (0.115, 0.62, 0.80) if s > 0.42 or v < 0.8 else (0.64, 0.10, 0.80)))
    r.lay(star.resize((star.width * 4 // 5, star.height * 4 // 5), 0), MIDDLE, CENTRE + 26)
    r.marker("Announcer", MIDDLE, CENTRE + 8)
    desk = commentator(58)
    r.put(desk, MIDDLE - 29, CENTRE + 19)
    r.solid(MIDDLE - 29, CENTRE + 23, 58, 15)
    # Clair's stage, and a table for each of the others
    for name, dx, dy in AROUND:
        x, y = MIDDLE + round(dx * RADIUS[0]), CENTRE + round(dy * RADIUS[1])
        r.marker(name, x, y)
        if name == "Clair":
            stage = drawn(INSIDE, 3, 112)
            r.put(stage, x - 56, y + 71 - stage.height)
            r.put(playing_mat(34), x - 17, y + 19)
            for side in (-1, 1):
                r.solid(x + side * 41 - 13, y + 17, 26, 40)
            r.solid(x - 28, y + 6, 56, 10)
            continue
        im = table(name, 56)
        r.put(im, x - 28, y + 13)
        r.solid(x - 28, y + 15, 56, 15)
        r.put(chair(paint(0.63, 0.75, 1.0, (0.9, 1.01))), x - 8, y + 42)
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
                y = 324 + STANDS - col * 15 + i * 28
                r.marker("%s_%d" % (side, n), W - x if mirror else x, y, "Seats")
    plant = ev(128, 164, 144, 206)
    for x in (70, W - 70):
        r.stand(plant, x, 246, depth=12)
        r.stand(plant, x, 734, depth=12)
    r.light(MIDDLE, CENTRE + 18, 4.6, 0.9)
    for x in (MIDDLE - 130, MIDDLE + 130):
        for y in (CENTRE - 90, CENTRE + 110):
            r.light(x, y)
    r.light(MIDDLE, 720)
    for x in (70, W - 70):
        for y in (390, 560):
            r.light(x, y)
    r.light(MIDDLE, 220, 2.2)
    return r


def gym_challenge_ring():
    """The Gym Challenge Hall's tables on one sheet, 56 x 32 each, four across, then the chair and the commentator's desk."""
    out = Image.new("RGBA", (224, 96))
    for i, leader in enumerate(("Brock", "Misty", "Lt. Surge", "Erika", "Koga", "Sabrina", "Blaine", "Giovanni")):
        out.alpha_composite(table(leader, 50), (i % 4 * 56 + 3, i // 4 * 32 + 2))
    out.alpha_composite(chair(), (4, 66))
    out.alpha_composite(commentator(56, paint(0.985, 0.95, 1.1, BLUE)), (56, 64))
    out.save(os.path.join(PROJECT, SHEETS, RING + ".png"), optimize=True)


ROOMS = {"Neo_Tournament_Reception": reception, "Neo_Tournament_Hall": hall}

if __name__ == "__main__":
    gym_challenge_ring()
