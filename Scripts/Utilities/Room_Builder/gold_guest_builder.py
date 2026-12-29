"""Goldridge's people, and 20 more for the Town Hall club: battle sprite and walking sheet of each out of the same kit as guest_builder.

    python gold_guest_builder.py BATTLE_FOLDER WALK_FOLDER      (needs Pillow and the kit on D:)
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw
import guest_builder as g

KIT = g.KIT
K = g.INK

# sex, hair style, hair colour, top, colour, bottoms, colour, skin, hat, thing in the hand, pose (a guest_builder number, odd = he, even = she)
GUESTS = [
 # miners and people of the old town
 "m 1 white|vest brown|pants and boots beige|light|mining|pickaxe 1", "f 1 ginger|jumpsuit yellow|jumpsuit yellow|pale|mining|pan 2",
 "m 2 brown|scarf brown|jeans blue|medium|mining|lantern 3", "f 2 white|scarf red|long skirt black|light|mining|sieve 14",
 "m 3 black|jumpsuit blue|jumpsuit blue|dark|mining|pickaxe 5", "f 3 brown|vest black|pants and boots grey|medium|mining|lantern 12",
 "m 4 ginger|tank white|jumpsuit alt green|pale|mining|sieve 23", "f 4 black|open jacket brown|jeans black|dark|mining|pickaxe 24",
 "m 1 brown|trench black|formal grey|pale|fedora|newspaper 11", "f 1 blond|trench red|pants and boots black|light|fedora|notebook 10",
 "m 2 white|classy blue|formal navy|pale|fedora|stick 9", "f 2 black|classy red|long skirt navy|medium|bonnet|basket 16",
 "m 3 red|turtleneck grey|jeans navy|light||mug 15", "f 4 white|collared purple|long skirt grey|pale|glasses red|teapot 20",
 "m 4 black|collared red|formal black|dark||tray 7", "f 3 red|v-neck green|jeans blue|light|straw hat|flowers 28",
 "m 1 black|hoodie red|shorts beige|medium|youngster yellow|cards 13", "f 2 pink|hoodie yellow|shorts blue|pale|hair band|cards 30",
 "m 2 blond|vest wine|formal black|light|glasses blue|scales 17", "f 1 white|scarf black|pencil skirt black|light|glasses blue|scales 4",
 "m 3 white|jumpsuit red|jumpsuit red|medium||broom 19", "f 4 blond|jumpsuit green|jumpsuit green|medium|headband|spade 6",
 "m 4 brown|open jacket navy|pants and boots grey|light|beret|bread 27", "f 3 purple|shirt combo red|pants and boots navy|dark|beret|bread 34",
 # the aquarium
 "m 1 cyan|jumpsuit blue|jumpsuit blue|light||bucket 5", "f 1 blue|t-shirt blue|shorts navy|medium|youngster blue|bucket 22",
 "m 2 blue|beach|beach bottom|dark||goggles 7", "f 2 cyan|tank blue|shorts black|pale|hair band|net 32",
 "m 3 blond|t-shirt green|shorts beige|medium|sun hat|ice cream 21", "f 3 blond|v-neck pink|capri white|light|sun hat|ice cream 36",
 "m 4 purple|collared blue|jeans black|pale|glasses blue|clipboard 11", "f 4 cyan|collared green|pencil skirt grey|light|glasses red|clipboard 10",
 "m 1 red|open jacket yellow|capri grey|light||camera 23", "f 1 purple|shirt combo green|ribbon skirt blue|pale|flower blue|camera 38",
 "m 2 ginger|hoodie blue|jeans aqua|pale||net 29", "f 2 black|vest blue|jeans black|dark||shell 2",
 "m 3 cyan|jumpsuit green|jumpsuit green|light|youngster blue|net 25", "f 3 green|jumpsuit blue|jumpsuit blue|medium|ribbon|goggles 40",
 "m 4 white|classy red|classy black|light|glasses red|map 39", "f 4 brown|scarf blue|jeans navy|pale|beret|shell 26",
 "m 1 pink|t-shirt yellow|shorts blue|dark|sun hat|umbrella 13", "f 1 green|trench blue|pants and boots light blue|pale|bonnet|umbrella 12",
 # the ridge and the mine
 "m 2 black|scarf blue|pants and boots navy|light|beanie black|rope 9", "f 2 red|scarf yellow|pants and boots black|medium|beanie purple|rope 6",
 "m 3 brown|open jacket red|pants and boots beige|pale|beanie purple|flag 15", "f 3 white|turtleneck black|pants and boots beige|pale|beanie black|flag 18",
 "m 4 blond|formal black|formal black|light|glasses blue|reader 17", "f 4 purple|formal white|pencil skirt black|medium|glasses blue|reader 20",
 "m 1 blue|collared white|formal navy|dark|glasses red|laptop 3", "f 1 black|collared pink|pencil skirt navy|light||laptop 14",
 "m 2 green|hoodie green|jeans grey|medium|headband|flask 31", "f 2 blond|hoodie purple|jeans grey|light|beanie black|flask 24",
 "m 3 purple|trench beige|formal beige|light|feather hat|telescope 5", "f 3 ginger|trench red|pants and boots grey|dark|feather hat|telescope 16",
 "m 4 red|tank black|pants and boots black|dark|headband|dumbbell 19", "f 4 red|tank red|shorts black|medium|headband|dumbbell 28",
 "m 1 ginger|turtleneck red|jeans navy|light|glasses blue|microphone 21", "f 1 pink|classy black|evening red|light|flower red|microphone 34",
 "m 2 red|lord|lord|pale|crown silver|cards 27", "f 2 cyan|formal black|evening black|pale|crown silver|cards 44",
 # finalists
 "m 3 ginger|scarf black|formal black|medium|fedora|cards 35", "f 3 blue|trench white|pants and boots black|light|beret|cards 30", "m 4 green|classy black|classy black|dark|glasses red|cards 13",
 # the Town Hall club's fifth evening
 "m 1 green|collared green|formal beige|pale||mug 11", "f 1 red|classy purple|classy|medium|glasses red|teapot 10", "m 2 pink|shirt combo blue|jeans black|light|beret|cards 33",
 "f 2 ginger|school|school|pale|ribbon|notebook 22", "m 3 blue|school|school|light||notebook 41", "f 3 pink|v-neck white|ribbon skirt red|pale|flower red|flowers 48",
 "m 4 cyan|vest grey|formal white|medium|glasses blue|scales 37", "f 4 green|turtleneck blue|capri black|dark|hair band|dumbbell 42", "m 1 purple|jumpsuit black|jumpsuit black|pale|headband|microphone 45",
 "f 1 brown|jumpsuit red|jumpsuit red|light|youngster yellow|spade 32", "m 2 purple|tank red|jeans grey|dark|youngster yellow|dumbbell 43", "f 4 blue|open jacket green|shorts white|light|straw hat|basket 36",
 "m 3 pink|v-neck black|capri beige|pale|sun hat|umbrella 47", "f 3 cyan|open jacket black|jeans aqua|medium||newspaper 50", "m 4 pink|hoodie yellow|shorts black|medium|cat|bread 49",
 "f 4 pink|hoodie red|jeans blue|pale|cat|tray 46", "f 3 blond|collared pink|long skirt blue|light|bonnet|teapot 52", "m 3 black|vest blue|formal grey|dark|feather hat|stick 53", "f 1 cyan|scarf yellow|jeans red|light|sun hat|map 54", "m 1 blond|formal white|classy white|light|flower red|flowers 51",
 # Goldridge's staff: Silph Co, the cable car, the shops, the inn, the aquarium, the arena
 "f 3 black|formal white|pencil skirt black|light|flower blue|clipboard 14", "m 1 black|jumpsuit yellow|jumpsuit yellow|medium|youngster yellow|flag 5", "f 1 black|jumpsuit yellow|jumpsuit yellow|dark|youngster yellow|flag 10",
 "m 2 brown|jumpsuit yellow|jumpsuit yellow|pale|beanie black|flag 9", "m 4 white|vest black|formal black|light|fedora|scales 21", "f 4 red|vest red|long skirt black|pale|glasses red|cards 20",
 "f 2 white|collared pink|long skirt red|light|bonnet|lantern 6", "m 3 ginger|classy red|formal white|medium||tray 13", "f 3 cyan|shirt combo blue|ribbon skirt blue|dark|ribbon|shell 24",
 "m 1 blond|collared blue|formal navy|pale|youngster blue|clipboard 17", "f 2 purple|formal white|long skirt navy|light|glasses blue|reader 28", "m 2 cyan|formal white|formal navy|dark|glasses blue|cards 31",
 "m 1 white|tank white|jumpsuit alt blue|light|mining|lantern 27", "m 3 white|turtleneck blue|pants and boots navy|medium|beanie black|rope 19", "m 4 blond|classy yellow|classy black|light|feather hat|microphone 7",
 "f 1 ginger|collared red|pencil skirt navy|light|youngster red|map 22", "m 2 pink|shirt combo red|capri white|medium|sun hat|ice cream 23", "m 4 purple|formal navy|formal navy|pale|glasses red|stick 29",
]

# costumes for the player, sold for E-Points
COSTUMES = {
 "Gold_Miner_M": "m 3 brown|jumpsuit yellow|jumpsuit yellow|light|mining|pickaxe 5", "Gold_Miner_F": "f 1 red|jumpsuit yellow|jumpsuit yellow|light|mining|pickaxe 10",
 "Gold_Diver_M": "m 1 cyan|beach|beach bottom|medium||goggles 9", "Gold_Diver_F": "f 2 blue|tank blue|shorts navy|medium|ribbon|goggles 20",
 "Gold_Climber_M": "m 2 ginger|scarf red|pants and boots black|light|beanie black|rope 13", "Gold_Climber_F": "f 4 purple|scarf red|pants and boots black|light|beanie purple|rope 24",
}

def thing(d, x, y, what):
    """What they hold, drawn round the hand at x, y on the 80 grid."""
    W, S, D, R, O, Y, B, G, M = '#fff3cd', '#b3c7d3', '#526078', '#db4b45', '#ed8841', '#f4cf53', '#4a86d8', '#4aa25a', '#a06a3c'
    r = lambda a, b, c, e, f, o=K: d.rectangle((x+a, y+b, x+c, y+e), f, o)
    o = lambda a, b, c, e, f, k=K: d.ellipse((x+a, y+b, x+c, y+e), f, k)
    l = lambda a, b, c, e, f, w=1: d.line((x+a, y+b, x+c, y+e), f, w)
    p = lambda pts, f, k=K: d.polygon([(x+a, y+b) for a, b in pts], f, k)
    def shaft(a, b, c, e, f=M):
        l(a, b, c, e, K, 4); l(a, b, c, e, f, 2)
    if what == 'pickaxe':
        shaft(4, 10, -7, -12); p([(-17, -5), (-12, -12), (-5, -15), (3, -14), (8, -10), (1, -11), (-5, -11), (-11, -8)], S); l(-10, -11, -4, -14, W)
    elif what == 'pan':
        o(-19, -5, 1, 4, D); o(-17, -4, -1, 2, S); [l(a, b, a+1, b, Y) for a, b in ((-13, -1), (-9, 0), (-6, -2), (-11, -3), (-4, 0))]
    elif what == 'lantern':
        d.arc((x-7, y-2, x+1, y+6), 180, 360, K, 1); r(-7, 3, 1, 5, D); r(-6, 5, 0, 12, Y); l(-3, 7, -3, 10, W, 2); r(-7, 12, 1, 14, D)
    elif what == 'sieve':
        o(-20, -6, 1, 3, M); o(-18, -5, -1, 1, W); [l(a, -4, a, 0, S) for a in range(-15, -2, 3)]; l(-17, -2, -2, -2, S)
    elif what == 'newspaper':
        p([(-15, -11), (-2, -13), (0, 3), (-13, 5)], W); l(-12, -8, -4, -9, K, 2); [l(-12, a, -3, a-1, S) for a in (-4, -1, 2)]
    elif what == 'notebook':
        r(-12, -9, -1, 4, R); r(-10, -7, -3, 2, W); [l(-9, a, -4, a, S) for a in (-5, -3, -1)]; l(-3, -12, 2, -4, Y, 2)
    elif what == 'stick':
        shaft(0, -2, -2, 32); o(-3, -7, 3, -1, Y)
    elif what == 'basket':
        d.arc((x-14, y-3, x+2, y+13), 180, 360, M, 2); p([(-15, 5), (3, 5), (1, 14), (-13, 14)], M); l(-13, 8, 1, 8, Y); l(-12, 11, 0, 11, Y); o(-11, 1, -6, 6, R); o(-5, 1, 0, 6, O)
    elif what == 'mug':
        d.arc((x-12, y-5, x-6, y+2), 90, 270, K, 2); r(-9, -7, -1, 3, W); l(-8, -5, -2, -5, M, 2); l(-6, -13, -5, -10, S); l(-3, -14, -4, -10, S)
    elif what == 'teapot':
        o(-15, -8, -2, 3, B); l(-14, -2, -19, -7, B, 3); r(-10, -11, -7, -8, Y); l(-12, -5, -7, -6, W); o(-3, -6, 3, 1, None)
    elif what == 'tray':
        o(-21, -5, 3, 0, S); r(-17, -11, -12, -3, W); r(-9, -13, -5, -3, O); o(-3, -8, 1, -3, R)
    elif what == 'flowers':
        [l(0, 5, a, b, G, 2) for a, b in ((-7, -7), (-2, -9), (-11, -3))]
        for a, b, c in ((-8, -9, R), (-2, -11, Y), (-12, -5, '#e58ac0'), (-5, -14, W)): o(a-3, b-3, a+3, b+3, c); l(a, b, a, b, K)
    elif what == 'cards':
        for a, c in ((-14, R), (-9, B), (-4, Y)): p([(a, -14+abs(a+9)//3), (a+7, -15+abs(a+9)//3), (a+7, -3), (a+2, -2)], c); 
        [l(a+2, -11, a+5, -11, W) for a in (-14, -9, -4)]
    elif what == 'scales':
        l(-8, -15, -8, 2, K, 3); l(-8, -14, -8, 1, Y); l(-17, -12, 1, -14, Y, 2); d.pieslice((x-21, y-10, x-12, y-2), 0, 180, Y, K); d.pieslice((x-4, y-12, x+5, y-4), 0, 180, Y, K); l(-17, -11, -17, -6, K); l(0, -13, 0, -8, K); r(-12, 2, -4, 4, M)
    elif what == 'broom':
        shaft(6, -16, -6, 16); p([(-9, 15), (-2, 17), (-4, 27), (-15, 24)], Y); [l(a, 19, a-3, 24, M) for a in (-7, -4)]
    elif what == 'spade':
        shaft(4, -10, -4, 10); r(1, -14, 8, -10, R); p([(-8, 9), (0, 10), (-2, 20), (-6, 22), (-10, 17)], S)
    elif what == 'bread':
        l(-15, -9, 4, 2, K, 7); l(-15, -9, 4, 2, O, 5); [l(a, a//2-2, a+2, a//2-4, W) for a in (-12, -7, -2)]
    elif what == 'bucket':
        d.arc((x-10, y-3, x+4, y+12), 180, 360, S, 1); p([(-11, 4), (5, 4), (3, 16), (-9, 16)], B); o(-11, 2, 5, 6, '#9fe0f2'); p([(-8, 3), (-3, -3), (0, 2)], O); l(-3, 0, -3, 0, K)
    elif what == 'goggles':
        l(-17, -4, 3, -4, R, 3); o(-15, -8, -7, 1, '#9fe0f2'); o(-6, -8, 2, 1, '#9fe0f2'); l(-13, -5, -11, -6, W); l(-4, -5, -2, -6, W); shaft(3, -2, 5, -16, Y)
    elif what == 'net':
        shaft(5, 12, -5, -9); o(-17, -23, 0, -7, None); o(-16, -22, -1, -8, '#d7eef2'); [l(-15+a, -20, -9+a, -9, S) for a in (0, 4, 8)]; [l(-14, b, -3, b, S) for b in (-18, -14, -11)]
    elif what == 'ice cream':
        p([(-5, -4), (3, -4), (-1, 7)], O); o(-7, -13, 0, -4, W); o(-2, -13, 5, -4, '#e58ac0'); o(-4, -18, 3, -10, M)
    elif what == 'clipboard':
        r(-13, -11, -1, 5, M); r(-11, -8, -3, 3, W); r(-9, -13, -5, -9, S); [l(-9, a, -5, a, D) for a in (-5, -2, 1)]
    elif what == 'camera':
        r(-15, -9, 1, 1, D); r(-11, -12, -5, -9, D); o(-12, -8, -3, 1, '#9fe0f2'); o(-10, -6, -5, -1, B); r(-2, -8, 0, -6, R)
    elif what == 'shell':
        p([(-6, 3), (-15, -5), (-11, -12), (-5, -14), (2, -11), (4, -4)], '#f3b7a0'); [l(-6, 2, a, b, O) for a, b in ((-12, -7), (-8, -11), (-3, -11), (1, -7))]
    elif what == 'map':
        p([(-19, -9), (-12, -11), (-6, -8), (1, -10), (1, 3), (-6, 5), (-12, 2), (-19, 4)], W); l(-12, -10, -12, 2, S); l(-6, -7, -6, 4, S); l(-16, -4, -9, -1, G, 2); l(-9, -1, -3, -5, R, 1); l(-3, -4, -1, -6, R)
    elif what == 'umbrella':
        shaft(1, 6, -3, -12, D); d.pieslice((x-22, y-26, x+14, y), 180, 360, R, K); [l(a, -14, -4, -25, W) for a in (-13, 4)]
    elif what == 'rope':
        for a in (0, 3, 6): o(-13+a, -7+a//2, 0+a//2, 9-a//2, None, K if a == 0 else Y)
        d.ellipse((x-12, y-6, x-1, y+8), None, O, 3); l(-6, 8, -4, 17, O, 2)
    elif what == 'flag':
        shaft(2, 8, -4, -17); p([(-4, -18), (-20, -14), (-15, -10), (-19, -5), (-3, -8)], R); l(-14, -13, -7, -14, W)
    elif what == 'reader':
        r(-14, -10, 0, 5, W); r(-12, -8, -2, -2, '#58d6c8'); l(-10, -6, -5, -6, W); r(-16, 1, 2, 3, D); [r(a, 0, a, 0, R, R) for a in (-10, -7)]; r(-9, -17, -4, -10, Y)
    elif what == 'laptop':
        p([(-18, -11), (-4, -12), (-3, -2), (-17, -1)], D); p([(-16, -9), (-6, -10), (-5, -4), (-15, -3)], '#58d6c8'); p([(-17, -1), (-3, -2), (3, 2), (-13, 4)], S)
    elif what == 'flask':
        r(-8, -10, -1, 4, G); r(-7, -14, -2, -10, S); l(-6, -7, -6, 1, W); l(-8, -3, -1, -3, W)
    elif what == 'telescope':
        l(3, 1, -7, -4, K, 6); l(3, 1, -7, -4, Y, 4); l(-7, -4, -18, -10, K, 9); l(-7, -4, -18, -10, M, 6); l(-17, -13, -20, -6, Y, 2)
    elif what == 'dumbbell':
        l(-13, -2, 5, -2, K, 4); l(-13, -2, 5, -2, S, 2); [r(a, -7, a+4, 3, D) for a in (-17, 4)]; [r(a, -5, a+2, 1, D) for a in (-12, 1)]
    elif what == 'microphone':
        l(2, 4, -3, -4, K, 5); l(2, 4, -3, -4, D, 3); o(-8, -12, 0, -4, S); l(-6, -10, -3, -7, W)

def pick(folder, words, only=None):
    """The one picture in a kit folder whose path has all the words; a colour the kit lacks falls back to the folder's first."""
    L = sorted(q for q in (KIT/folder).rglob('*.png'))
    kind, colour = words
    L = [q for q in L if kind in str(q.relative_to(KIT/folder)).lower().replace('\\', '/')]
    if only: L = [q for q in L if only(str(q.relative_to(KIT/folder)).lower().replace('\\', '/'))]
    best = [q for q in L if colour and colour in q.stem.lower()]
    assert best or L, (folder, words)
    return (best or L)[0]

TOPS = {'scarf': ('scarf', 'scarf'), 'trench': ('trench', 'trench'), 'jumpsuit': ('jumpsuit top/', 'jumpsuit top/'), 'classy': ('classy', 'classy'), 'tank': ('tank', 'tank'),
        'lord': ('lord', 'lord'), 'school': ('school', 'school'), 'beach': ('beach', 'beach')}
LEGS = {'jumpsuit': 'jumpsuit pants/', 'jumpsuit alt': 'jumpsuit pants alt/', 'classy': 'classy', 'formal': 'formal', 'capri': 'capri', 'beach bottom': 'beach', 'evening': 'evening', 'lord': 'lord', 'school': 'school'}
HATS = {'mining': ('mining', 'miner'), 'cat': ('cat', 'cat'), 'youngster': ('youngster', 'youngster')}

def split(words):
    a = words.split()
    names = ('white', 'black', 'blue', 'brown', 'red', 'yellow', 'green', 'grey', 'navy', 'beige', 'purple', 'pink', 'aqua', 'wine', 'silver', 'light blue', 'orange', 'magenta')
    if words.endswith('light blue'): return words[:-11], 'light blue'
    return (' '.join(a[:-1]), a[-1]) if a[-1] in names and len(a) > 1 else (words, '')

def layers(spec, walking):
    head, top, legs, skin, hat, _ = spec.split('|')
    sex, style, hair = head.split()
    male = sex == 'm'
    front = 'overworld walk' if walking else 'trainer front ' + ('male' if male else 'female')
    who = (lambda s: not (' f/' in s or s.startswith('girl') if male else ' m/' in s or s.startswith('boy')))
    t, tc = split(top); b, bc = split(legs)
    if walking:
        out = [pick('overworld walk/bases mf', (('m' if male else 'f') + ' base', skin), lambda s: s.startswith('m ' if male else 'f '))]
    else:
        out = [pick(front + '/base', ('base', skin))]
    if b in ('evening', 'classy', 'formal') and walking and b == 'evening': b = 'long skirt'
    if not male and b == 'formal' and not walking: b = 'classy'
    out.append(pick(front + '/bottoms', (LEGS.get(b, b), bc), who))
    out.append(pick(front + '/tops', (TOPS.get(t, (t, t))[0], tc), who))
    h = [q for q in sorted((KIT/front/'hair').rglob('*.png')) if (('boy ' if male else 'girl ') if walking else 'hair ') in q.parent.name.lower() and q.parent.name.split()[-1] == style]
    out.append(next(q for q in h if hair in q.stem.lower() or hair == 'purple' and 'violet' in q.stem))
    if hat:
        n, c = split(hat)
        if n == 'beret' and not male and not walking: n = 'baguette'
        out.append(pick(front + '/hats', (HATS.get(n, (n, n))[1 if walking else 0], c)))
    return out

def battle(spec):
    male = spec[0] == 'm'
    base, legs, top, hair, *hat = layers(spec, False)
    what, pose = spec.rsplit('|', 1)[1].rsplit(' ', 1)
    pose = int(pose)
    assert pose % 2 == male
    g.PARTS[str(pose)] = [str(q.relative_to(KIT)) for q in (hair, top, legs, base)]
    keep, g.equipment = g.equipment, lambda canvas, i, x, y: thing(ImageDraw.Draw(canvas), x, y, what)
    im = g.build(pose)
    g.equipment = keep
    for q in hat: im.alpha_composite(Image.open(q).convert('RGBA'))
    return im

def walk(spec):
    im = Image.new('RGBA', (256, 256))
    for q in layers(spec, True): im.alpha_composite(Image.open(q).convert('RGBA'))
    return im

if __name__ == '__main__':
    a, b = Path(sys.argv[1]), Path(sys.argv[2])
    for f in (a, b): f.mkdir(parents=True, exist_ok=True)
    for i, spec in enumerate(GUESTS, 1):
        battle(spec).save(a/f'GoldGuest_{i:02d}.webp', lossless=True)
        walk(spec).save(b/f'GoldGuest_{i:02d}.webp', lossless=True)
    for name, spec in COSTUMES.items():
        battle(spec).save(a/f'{name}.webp', lossless=True)
        walk(spec).save(b/f'{name}.webp', lossless=True)
    print(len(GUESTS))
