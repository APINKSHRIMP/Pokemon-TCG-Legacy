"""Rooms laid with Celeste Harbour's own interior tiles, and the counters that go in them.

The top row of every room stays empty so that tall things can stand against the wall; the wall is the two rows under it.
A keeper stands with their feet on the back edge of a counter: counter() puts both down together."""
from PIL import ImageDraw

import finishes
from drawn import drawn
from room_kit import HEAD_ROOM, LINE, T, Area, Image, Room, beside, carpet, shade, sheet, trim

INN, EVENT, HOME = "half:Hotel_Bar_Interior", "half:Event_Stadium_Interior", "half:Starting_Areas_Interiors"
WALLS = {  # name -> (sheet, box of one repeat, colour of the rim)
    "wood": (EVENT, (256, 48, 304, 80), (160, 112, 56)), "glass": (EVENT, (128, 48, 208, 80), (0, 148, 214)),
    "grey": (EVENT, (128, 128, 144, 160), (172, 182, 180)), "cream": (EVENT, (0, 176, 16, 208), (224, 208, 184)),
    "log": (INN, (160, 0, 208, 32), (150, 104, 54)), "log_dark": (INN, (208, 64, 256, 96), (96, 48, 28)),
    "blue": (HOME, (88, 64, 104, 80), (120, 150, 190)),
}
FLOORS = {
    "navy": (EVENT, (320, 304, 336, 320)), "slab": (EVENT, (0, 64, 16, 80)), "stone": (EVENT, (0, 0, 16, 16)), "mint": (HOME, (16, 32, 32, 48)),
    "planks": (INN, (192, 112, 224, 128)), "brown": (INN, (192, 96, 224, 112)), "tan": (INN, (160, 112, 192, 128)), "red_brown": (INN, (224, 112, 256, 128)),
    "dark": (INN, (160, 96, 192, 112)), "cobble": (INN, (208, 128, 240, 142)),
}
DESKS = {  # name -> (sheet, a straight piece, a whole desk with both sides)
    "brown": (EVENT, (16, 392, 64, 414), (0, 328, 48, 382)), "blue": (EVENT, (336, 160, 384, 182), (384, 144, 432, 198)),
    "crimson": (EVENT, (464, 176, 512, 198), (448, 112, 496, 166)),
}


def ev(x0, y0, x1, y1):
    return trim(sheet(EVENT).crop((x0, y0, x1, y1)))


def inn(x0, y0, x1, y1):
    return trim(sheet(INN).crop((x0, y0, x1, y1)))


def home(x0, y0, x1, y1):
    return trim(sheet(HOME).crop((x0, y0, x1, y1)))


class Hall(Area):
    hang = Room.hang
    wall_door = Room.wall_door

    def __init__(self, name, cols, rows, wall, floor, script=None, wall_rows=2):
        super().__init__(name, cols, rows, script)
        self.wall = (wall_rows + 1) * T
        self.floor(floor, 0, self.wall, self.w, self.h)
        if wall in WALLS:
            where, box, rim = WALLS[wall]
            face = sheet(where).crop(box)
        else:
            face, rim = finishes.paper(wall)
        if face.height < 2 * T:
            tall = Image.new("RGBA", (face.width, 2 * T))
            tall.paste(face.resize((face.width, 2 * T), Image.NEAREST))
            face = tall
        if wall_rows > 2:   # a higher wall is the same one with more of its plain part
            tall = Image.new("RGBA", (face.width, wall_rows * T))
            tall.paste(face.crop((0, 4, face.width, 5)).resize((face.width, tall.height)))
            tall.paste(face.crop((0, 16, face.width, 32)), (0, tall.height - 16))
            face = tall
        for x in range(0, self.w, face.width):
            self.ground.paste(face, (x, T))
        rim = rim + (255,)
        d = ImageDraw.Draw(self.ground)
        d.rectangle((0, T - 4, self.w - 1, T - 1), rim)
        d.line((0, T - 5, self.w - 1, T - 5), LINE)
        for x0, x1, edge in ((0, 3, 4), (self.w - 4, self.w - 1, self.w - 5)):
            d.rectangle((x0, T - 4, x1, self.h - 1), rim)
            d.line((edge, T, edge, self.h - 1), shade(rim, 0.6))
        # the wall's shadow on the floor
        self.ground.alpha_composite(Image.new("RGBA", (self.w - 10, 3), (30, 24, 50, 60)), (5, self.wall))
        self.solid(0, 0, self.w, self.wall - HEAD_ROOM)
        self.solid(-T, 0, T + 5, self.h)
        self.solid(self.w - 5, 0, T + 5, self.h)
        self.solid(0, self.h, self.w, T)

    def pave(self, tile, x0, y0, x1, y1):
        """A floor, always in step with the room, with every second row shifted when it is boards."""
        patch = Image.new("RGBA", (x1 - x0, y1 - y0))
        for y in range(y0 // tile.height * tile.height, y1, tile.height):
            shift = y // tile.height % 2 * tile.width // 2 if tile.width > tile.height else 0
            for x in range(x0 // tile.width * tile.width - shift, x1, tile.width):
                patch.paste(tile, (x - x0, y - y0))
        self.ground.paste(patch, (x0, y0))

    def floor(self, name, x0, y0, x1, y1):
        """One of FLOORS or finishes.BOARDS, over the whole room or a part of it."""
        if name in FLOORS:
            where, box = FLOORS[name]
            self.pave(sheet(where).crop(box), x0, y0, x1, y1)
        else:
            self.ground.paste(finishes.ground(name, x1 - x0, y1 - y0), (x0, y0))

    def paper(self, name, x0, x1):
        """Another wall over part of the back wall."""
        face = finishes.paper(name)[0]
        for x in range(x0, x1, face.width):
            self.ground.paste(face.crop((0, 0, min(face.width, x1 - x), face.height)), (x, T))

    def way_out(self, target, mat=None, x=None):
        x = x or self.w // 2
        mat = mat or MATS["blue"]
        self.put(mat, x - mat.width // 2, self.h - mat.height)
        self.door(target, x, self.h - 4)
        self.spawn = (x, self.h - 34)

    def counter(self, im, cx, top, keepers=(), lift=0):
        """A counter with its back edge at `top` and whoever works there behind it: [(marker, how far from the middle)].
        lift: how far things on it rise above the back edge."""
        x = round(cx - im.width / 2)
        self.put(im, x, top - lift)
        self.solid(x, top, im.width, min(im.height - lift, 24) - 9)
        for name, dx in keepers:
            self.marker(name, cx + dx, top - 15)
        return top + im.height - lift


    def serve(self, im, x0, top, keepers=(), left=False, right=False):
        """A counter from worktop() with its back edge at `top` and its ends run back to the wall: nobody gets behind it.
        keepers: [(marker, x)]."""
        back = top - self.wall
        self.put(im, x0, self.wall)
        self.solid(x0, top, im.width, 15)
        for x, there in ((x0, left), (x0 + im.width - 14, right)):
            if there:
                self.solid(x, self.wall - HEAD_ROOM, 14, back + HEAD_ROOM + 4)
        for name, x in keepers:
            self.marker(name, x, top - 15)

    def close(self, im, cx, foot, depth=16):
        """A shelf that fills the gap between a counter's end and the wall."""
        self.stand(im, cx, foot, depth=depth)
        self.solid(cx - im.width / 2, self.wall - HEAD_ROOM, im.width, foot - self.wall + HEAD_ROOM)


WORKTOPS = {"steel": "177_counters_modern", "wood": "178_counters_wood", "stone": "179_counters_stone"}


def a_till():
    """A till by itself, without the counter round it."""
    till = drawn(WORKTOPS["wood"], 2, 56).crop((37, 3, 52, 18))
    till.putdata([c if c[0] - c[2] < 44 else (0, 0, 0, 0) for c in till.getdata()])
    return till


def worktop(kind, w, back, left=False, right=False, tills=()):
    """A counter of any width, `back` pixels away from the wall, with an end that runs back to it on either side.
    tills: where the middle of each till stands."""
    front, till = drawn(WORKTOPS[kind], 1, 56), a_till()
    out = Image.new("RGBA", (w, back + front.height))
    for x in range(14, w - 14, 28):
        out.paste(front.crop((14, 0, 14 + min(28, w - 14 - x), front.height)), (x, back))
    out.paste(front.crop((0, 0, 14, front.height)), (0, back))
    out.paste(front.crop((42, 0, 56, front.height)), (w - 14, back))
    for x in tills:
        out.alpha_composite(till, (x - 8, back + 2))
    for x, there in ((0, left), (w - 14, right)):
        if there:
            row = Image.new("RGBA", (14, 1))
            row.paste(front.crop((0, 8, 7, 9)), (0, 0))
            row.paste(front.crop((49, 8, 56, 9)), (7, 0))
            for y in range(back + 3):
                out.paste(row, (x, y))
            inner = x + 13 if x == 0 else x
            out.paste(front.crop((20, 2, 21, 5)), (inner, back + 3))
    return out


def desk(w, colour="brown", sides=0):
    """One of Celeste's counters at any width; with sides, its ends run back `sides` pixels to the wall."""
    where, bar, block = DESKS[colour]
    bar, block = trim(sheet(where).crop(bar)), sheet(where).crop(block)
    out = Image.new("RGBA", (w, bar.height + sides))
    for x in range(8, w - 8, 24):
        out.paste(bar.crop((12, 0, 12 + min(24, w - 8 - x), bar.height)), (x, sides))
    out.paste(bar.crop((0, 0, 8, bar.height)), (0, sides))
    out.paste(bar.crop((bar.width - 8, 0, bar.width, bar.height)), (w - 8, sides))
    if sides:
        post = block.crop((0, 0, 16, 32))
        for x in (0, w - 16):
            leg = Image.new("RGBA", (16, sides + 8))
            for y in range(0, sides + 8, 12):
                leg.paste(post.crop((0, 12, 16, 24)), (0, y))
            leg.paste(post.crop((0, 0, 16, 4)), (0, 0))
            out.paste(leg, (x, 0))
    return out


def lamp_on(table, lamp, dy=5):
    """A lamp standing in the middle of a small table."""
    out = Image.new("RGBA", (max(table.width, lamp.width), table.height + lamp.height - dy))
    out.alpha_composite(table, ((out.width - table.width) // 2, lamp.height - dy))
    out.alpha_composite(lamp, ((out.width - lamp.width) // 2, 0))
    return out


def _mat(cloth):
    return carpet(32, 18, cloth, (232, 236, 240, 255), pattern=False)


MATS = {"blue": _mat((92, 128, 176, 255)), "red": _mat((196, 74, 62, 255)), "green": _mat((92, 146, 104, 255)), "gold": _mat((206, 166, 74, 255))}


def covered(room):
    """Who has something drawn over them, and how much of them: [(name, percent)]."""
    out = []
    for name, x, y, parent in room.markers + room.people:
        x, y = round(x), round(y)
        body = room.over.crop((x - 7, y - 5, x + 7, y + 15)).getchannel("A")
        hidden = sum(1 for a in body.getdata() if a > 200) * 100 // (14 * 20)
        if hidden > 8:
            out.append((name, hidden))
    return out


def standing_in(room):
    """Who has their feet inside something solid that is not the counter they work at."""
    out = []
    for name, x, y, _ in room.markers + room.people:
        for sx, sy, sw, sh in room.solids:
            if abs(x - sx) < sw / 2 + 4 and sy - sh / 2 + 3 < y + 13 < sy + sh / 2:
                out.append(name)
                break
    return out
