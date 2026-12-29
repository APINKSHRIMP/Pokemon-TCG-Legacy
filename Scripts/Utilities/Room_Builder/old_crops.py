"""What grows in an allotment."""
from PIL import ImageDraw

from room_kit import Image
from town_kit import ch, flower, prop


def crop(t, x0, y0, kind):
    """What grows in one allotment."""
    if kind == 0:
        t.build(prop("sunflowers"), x0 + 24, y0 + 46, depth=10, solid=False)
    elif kind == 1:
        for y in (16, 30, 44):
            for x in (8, 22, 36):
                t.ground.alpha_composite(strawberry(), (x0 + x - 2, y0 + y - 10))
    elif kind == 2:
        for y in (18, 34):
            t.build(ch(25, 32, 27, 34), x0 + 24, y0 + y + 10, depth=8, solid=False)
    elif kind == 3:
        for y in (14, 28, 42):
            for x in (6, 20, 34):
                t.ground.alpha_composite(ch(8, 21, 9, 22), (x0 + x - 1, y0 + y - 10))
    elif kind == 4:
        for y in (16, 32, 46):
            for x in range(4, 44, 14):
                t.ground.alpha_composite(flower(6 + (x + y) % 5), (x0 + x - 2, y0 + y - 14))
    else:
        t.build(prop("topiary_tall"), x0 + 14, y0 + 40, depth=8, solid=False)
        t.build(prop("topiary_leaf"), x0 + 34, y0 + 40, depth=8, solid=False)
    t.solid(x0 + 4, y0 + 4, 40, 34)


def strawberry():
    im = Image.new("RGBA", (13, 11))
    d = ImageDraw.Draw(im)
    d.ellipse((0, 1, 12, 9), fill=(58, 128, 62, 255))
    d.ellipse((1, 1, 9, 6), fill=(92, 172, 84, 255))
    for x, y in ((2, 5), (7, 3), (9, 7)):
        im.paste((214, 48, 56, 255), (x, y, x + 2, y + 3))
        im.putpixel((x, y), (255, 170, 150, 255))
    return im


