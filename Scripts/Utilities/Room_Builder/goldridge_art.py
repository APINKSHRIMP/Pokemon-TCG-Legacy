"""Goldridge. Split slate, pitch pine, oxidised copper and yellow ore."""
from random import Random
from PIL import Image, ImageDraw

INK = '#332c41'
PINE = '#804634'
EDGE = '#f5bc66'
MINT = '#87d4be'
COPPER = '#397676'
CREAM = '#ffe4a0'


def canvas(w,h):
    im = Image.new('RGBA',(w,h))
    return im,ImageDraw.Draw(im)


def joist(d,x,y,w,h):
    d.rectangle((x,y,x+w-1,y+h-1),PINE,INK)
    d.line((x+1,y+h-2,x+1,y+1,x+w-2,y+1),'#d88b48')
    for u,v in ((x+2,y+2),(x+w-3,y+h-3)):
        d.point((u,v),INK)


def sash(d,x,y,w=15,h=19):
    d.rectangle((x-2,y-2,x+w+1,y+h+2),PINE,INK)
    d.rectangle((x,y,x+w-1,y+h-1),'#3e536a')
    d.rectangle((x+1,y+1,x+w-2,y+h-4),'#a2c8dc')
    d.line((x+2,y+8,x+8,y+2),'#d8efdc',2)
    d.line((x+w//2,y,x+w//2,y+h-1),PINE)
    d.line((x,y+6,x+w-1,y+6),PINE,2)
    d.line((x-2,y+h,x+w+1,y+h),CREAM,2)


def gable(d,x,y,r,h,style):
    dark,mid,high=[('#24485b',COPPER,MINT),('#783c3b','#b95139','#ed9560'),
                   ('#394158','#576283','#9da7b4')][style%3]
    d.polygon([(x-r,y+h),(x,y),(x+r,y+h)],dark,INK)
    for v in range(4,h-1,4):
        a=(v-2)*r//h
        d.rectangle((x-a,y+v-2,x+a,y+v),mid)
        d.line((x-a,y+v-2,x+a,y+v-2),high)
        for u in range(x-a+4,x+a,9):
            d.line((u,y+v-1,u,y+v),dark)
    for off,c in ((3,INK),(1,EDGE),(0,INK)):
        d.line((x-r,y+h+off,x,y+off,x+r,y+h+off),c,2)
    d.rectangle((x-r,y+h,x+r,y+h+4),PINE,INK)
    d.line((x-r+1,y+h+1,x+r-1,y+h+1),EDGE)


def cottage(style=0):
    im,d=canvas(89,108)
    d.rectangle((7,37,81,107),'#bf8350',INK)
    for y in range(39,98,5):
        d.line((8,y,80,y),'#865045')
        d.line((8,y+1,80,y+1),'#e8ad64')
    for j in range(2):
        for x in range(7-6*j,81,13):
            u=max(7,x)
            d.rectangle((u,98+4*j,min(81,x+12),102+4*j),'#827878',INK)
            d.point((u+2,99+4*j),'#cbc1a3')
    for x in (7,28,56,77):
        joist(d,x,40,5,63)
    for x in (13,37,62):
        sash(d,x,48,13,16)
    for x in (13,62):
        sash(d,x,79,13,16)
    joist(d,4,68,81,6)
    d.rectangle((34,76,54,106),INK)
    for x in range(36,54,4):
        d.rectangle((x,78,x+2,104),('#5b4640','#754339',COPPER)[style%3])
    d.rectangle((38,80,50,87),CREAM,INK)
    d.line((44,80,44,87),PINE)
    d.rectangle((48,94,50,96),EDGE)
    d.rectangle((30,104,58,107),'#bca687',INK)
    u=13 if style%2 else 66
    d.rectangle((u,10,u+9,38),'#98503d',INK)
    for v in range(13,35,4):
        d.line((u+1,v,u+8,v),'#d68556')
    joist(d,u-2,8,14,5)
    gable(d,44,2,44,37,style)
    d.ellipse((36,18,52,34),EDGE,INK)
    d.ellipse((38,20,50,32),'#426179',INK)
    d.line((44,20,44,32),CREAM)
    d.line((38,26,50,26),CREAM)
    for x in (2,58):
        joist(d,x,61,29,4)
        for u in range(x+1,x+29,6):
            joist(d,u,62,4,10)
    return im


def crag(w,h,seed):
    im,d=canvas(w,h)
    r=Random(seed)
    d.rectangle((0,0,w,h),'#40364a')
    for y in range(h-1,-28,-23):
        x=-r.randrange(32)
        while x<w:
            a=r.randrange(18,52)
            b=r.randrange(4,11)
            v=y+r.randrange(-3,4)
            u=x+a
            d.polygon([(x,v-21),(u-5,v-27),(u,v-13),(u-b,v),(x+5,v+4),(x-3,v-4)],
                      r.choice(('#82615d','#91695e','#745560','#82585a')),INK)
            d.polygon([(x+3,v-19),(u-5,v-24),(u-2,v-16),(x+b,v-11)],'#bf8866')
            d.polygon([(x,v-14),(x+b,v-10),(x+7,v+1),(x,v-5)],'#584459')
            d.line((x+b,v-10,u-5,v-15),'#e0a779')
            if r.random()<.18:
                d.line((x+8,v-9,x+11,v-5,u-8,v-9,u-5,v-4),'#e89b34',3)
                d.line((x+11,v-6,u-8,v-10),CREAM)
            x=u-2
    return im


def track(w):
    im,d=canvas(w,22)
    for x in range(1,w,10):
        joist(d,x,1,6,20)
    for y in (4,15):
        d.rectangle((0,y,w,y+3),INK)
        d.line((0,y+1,w,y+1),'#bbc3bf')
        for x in range(4,w,10):
            d.point((x,y+2),'#948186')
    return im


def ore_cart(load=True):
    im,d=canvas(38,32)
    if load:
        for x,y in ((11,6),(23,5),(16,2),(29,8)):
            d.polygon([(x-6,13),(x-4,y+3),(x,y),(x+5,y+4),(x+6,13)],'#c07a2b',INK)
            d.line((x-4,y+4,x,y+1,x+3,y+3),'#ffe674',2)
    for x in (10,28):
        d.ellipse((x-5,21,x+5,31),INK)
        d.ellipse((x-3,23,x+3,29),'#85848b')
        d.point((x,26),INK)
    d.polygon([(1,11),(36,11),(31,24),(6,24)],'#53526a',INK)
    for x in (8,18,28):
        d.line((x,12,x,23),'#92959d',2)
        d.point((x,20),INK)
    joist(d,0,9,38,5)
    return im


def steps(w,h):
    im,d=canvas(w,h)
    for y in range(0,h,8):
        d.rectangle((0,y,w-1,y+7),'#716174',INK)
        d.rectangle((1,y+1,w-2,y+4),'#c6a480')
        d.line((2,y+1,w-3,y+1),'#ffe1ab')
        x=w//2+(y//8%2*12-6)
        d.line((x,y+1,x,y+6),'#796570')
    for x in (0,w-6):
        joist(d,x,0,6,h)
        for y in range(0,h,24):
            d.rectangle((x,y,x+5,y+5),EDGE,INK)
    return im


def lamp():
    im,d=canvas(24,50)
    joist(d,3,4,6,44)
    joist(d,1,46,10,4)
    d.line((8,16,17,6),INK,3)
    joist(d,0,3,22,5)
    d.rectangle((12,13,21,26),EDGE,INK)
    d.rectangle((14,14,19,23),'#fff5b5')
    d.polygon([(10,14),(16,7),(23,14)],COPPER,INK)
    d.line((11,24,22,24),INK,2)
    d.point((16,26),CREAM)
    return im


def yucca(seed):
    r=Random(seed)
    im,d=canvas(30,30)
    d.ellipse((3,24,26,29),(55,32,46,72))
    for k in range(11):
        x=15+(-1 if k%2 else 1)*r.randint(4,15)
        y=r.randrange(6,21)
        u=(x+15)//2
        d.polygon([(12,26),(u-3,y+2),(x,y),(u+4,y+5),(18,26)],'#487764',INK)
        d.line((15,24,u,y+4,x,y),'#a8ba66')
    for x,y in ((13,3),(18,8),(9,6)):
        d.line((15,22,x,y),'#59724d',2)
        d.ellipse((x-2,y-2,x+2,y+2),'#d65b35',PINE)
        d.point((x,y-1),CREAM)
    return im


def gondola():
    im,d=canvas(68,76)
    d.line((25,8,37,9,37,24,30,30),INK,5)
    d.line((25,8,36,9,36,24,30,30),'#949194',2)
    for x in (23,43):
        d.ellipse((x-5,0,x+5,10),'#74808a',INK)
        d.ellipse((x-2,3,x+2,7),INK)
    d.rectangle((16,7,50,10),'#515369',INK)
    d.rounded_rectangle((4,28,63,74),8,'#a73532',INK,2)
    d.rounded_rectangle((1,26,66,35),5,'#e87538',INK)
    d.line((6,28,61,28),CREAM,2)
    for x in (8,26,44):
        sash(d,x,38,15,17)
    d.line((6,59,61,59),EDGE,3)
    d.rectangle((24,56,43,71),'#cb4933',INK)
    d.polygon([(33,57),(40,63),(33,69),(26,63)],EDGE,INK)
    d.line((11,72,56,72),PINE,2)
    return im


def cable_house():
    im,d=canvas(181,148)
    d.rectangle((6,65,174,146),'#987359',INK)
    for x in range(9,174,8):
        d.line((x,65,x,143),PINE,2)
        d.line((x+2,65,x+2,143),'#dba360')
    for x in (11,49,126,164):
        joist(d,x,52,7,96)
    d.rectangle((58,69,123,146),'#302837',INK)
    for x in (16,131):
        gable(d,x+16,50,31,24,0)
        sash(d,x+5,86,21,29)
        joist(d,x+1,119,32,6)
    for x in (62,118):
        joist(d,x,40,6,104)
    gable(d,90,0,68,57,1)
    for r,c in ((22,INK),(20,EDGE),(17,INK),(15,COPPER)):
        d.ellipse((90-r,39-r,90+r,39+r),c)
    for x,y in ((0,16),(16,0),(11,11),(11,-11)):
        d.line((90-x,39-y,90+x,39+y),EDGE,2)
    d.ellipse((85,34,95,44),PINE,INK)
    joist(d,0,72,181,8)
    for x in (6,46,127,165):
        im.alpha_composite(lamp(),(x-4,97))
    im.alpha_composite(steps(64,16),(59,132))
    return im


def tenement(style,floors):
    im= cottage(style)
    out,d=canvas(89,108+32*(floors-2))
    out.paste(im.crop((0,0,89,42)))
    for i in range(floors-2):
        out.paste(im.crop((0,42,89,74)),(0,42+32*i))
    out.paste(im.crop((0,42,89,108)),(0,42+32*(floors-2)))
    return out


def pine(style):
    r=Random(style)
    h=68+style%4*11
    im,d=canvas(66,h)
    d.ellipse((6,h-11,63,h-1),(48,32,58,75))
    joist(d,29,15,8,h-19)
    for y in range(h-20,12,-10):
        width=round(10+21*y/h)
        x=32+(h-y)//9
        for j,c in enumerate((INK,'#225052','#326c5b','#50865f','#86a45e')):
            w=width-j*3
            if w<2: break
            pts=[(x,y-17-j),(x+w,y-j*2)]
            for u in range(x+w-2,x-w,-4):
                pts.append((u,y-j*2+r.randint(-3,3)))
            d.polygon(pts,c)
    return im


def cobbles(seed=0):
    r=Random(seed)
    im,d=canvas(128,128)
    d.rectangle((0,0,127,127),'#837774')
    for y in range(0,128,8):
        for x in range(-8 if y%16 else 0,128,16):
            c=r.choice(('#b29b85','#b8a48e','#b19a83','#b29e90','#c1aa8d'))
            d.rounded_rectangle((x,y,x+14,y+6),2,c)
            d.line((x+2,y,x+11,y),'#d3bda2')
            d.point((x+13,y+5),'#8c807c')
    return im


def arch(w,h):
    im,d=canvas(w,h)
    for k,c in ((0,INK),(3,'#c89e72'),(7,'#8b6656'),(17,INK),(21,'#231f34')):
        d.rounded_rectangle((k,k,w-1-k,2*h-k),w//2-k,c)
    for y in range(w//2,h,12):
        for x in (0,w-17):
            d.line((x,y,x+16,y),INK)
    for x in (7,w-13):
        joist(d,x,h//2,7,h//2)
    return im
