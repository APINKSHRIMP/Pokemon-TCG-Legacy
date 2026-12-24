"""Port Silver street elevations. All dimensions are in native map pixels."""
from PIL import Image, ImageDraw, ImageChops
from town_kit import windows, piece

INK = '#373446'
STONE = '#ead5b1'
SLATE = '#49526a'
FLOOR = 32
ROOFS = [('#444a65', '#626d87', '#8592a3'), ('#71454a', '#a65b4b', '#d17d58'),
         ('#344957', '#436778', '#65929a')]


def panel(d, x, y, w, h, fill, outline=None):
    d.rectangle((x, y, x+w-1, y+h-1), fill, outline)


def pane(d, x, y, curtain, balcony=False):
    panel(d, x-10, y-2, 20, 23, '#865c57')
    panel(d, x-9, y-2, 18, 22, STONE, INK)
    panel(d, x-7, y, 14, 18, '#567287')
    panel(d, x-6, y+2, 12, 15, '#a4cedd')
    for side in (-1, 1):
        edge = x-6 if side == -1 else x+5
        d.polygon([(edge,y+1),(edge-side*3,y+1),(edge,y+13)], curtain)
    d.line((x-4,y+14,x+3,y+7), '#d5f1ef')
    panel(d,x-1,y,2,18,'#f6e3bf')
    panel(d,x-7,y+5,14,2,'#f6e3bf')
    panel(d,x-10,y+19,20,2,'#fff0cd')
    if balcony:
        for i in range(-12,13,4):
            panel(d,x+i,y+13,2,9,INK)
        for j in (12,21):
            panel(d,x-13,y+j,28,3,INK)
            panel(d,x-13,y+j,28,1,'#9295a2')


def door(d, x, bottom, public=False):
    y = bottom-28
    panel(d,x-12,y-2,24,30,STONE,INK)
    panel(d,x-9,y,18,28,'#38576a' if not public else '#25293b',INK)
    if not public:
        for dx in (-6,1):
            panel(d,x+dx,y+3,5,10,'#accddb','#263850')
            panel(d,x+dx,y+16,5,9,'#54778a','#263850')
        panel(d,x-6,y+14,3,2,'#ffd16d')
        panel(d,x+12,y+7,4,8,SLATE,INK)
        d.point((x+13,y+9),'#ff8d61')
    else:
        for dx in (-8,5):
            panel(d,x+dx,y+1,3,26,'#90b9c6')
        panel(d,x-8,y+25,16,3,'#8b827a')
    panel(d,x-12,y-3,24,2,'#fff1ce')


def residence(w, floors, style, public=False):
    h = floors*FLOOR+36
    im = Image.new('RGBA',(w,h))
    d = ImageDraw.Draw(im)
    dark, tile, light = ROOFS[style%3]
    panel(d,0,5,w,31,dark,INK)
    for y in range(7,33,5):
        panel(d,1,y,w-2,4,tile)
        panel(d,1,y,w-2,1,light)
        for x in range(3+y%2*5,w-1,10):
            panel(d,x,y,1,4,dark)
    panel(d,0,5,w,2,light)
    panel(d,9,0,11,16,'#b67254',INK)
    panel(d,7,0,15,5,STONE,INK)
    panel(d,11,1,7,2,INK)
    if style%5 == 1:
        d.line((w-16,17,w-16,4),INK,2)
        d.pieslice((w-24,1,w-9,14),15,195,'#d6dbdb',INK)
        d.line((w-16,10,w-11,3),SLATE,2)
    panel(d,0,35,w,h-35,'#ae6955',INK)
    for y in range(36,h-1,4):
        for x in range(-4 if y%8 else 0,w,9):
            panel(d,x,y,8,3,('#ca8766','#d99670','#ce8965')[(x+y)%3 if y%8 else (x+y//4)%3])
    for i in range(floors):
        y = h-(i+1)*FLOOR
        panel(d,0,y,w,4,'#91594c')
        panel(d,0,y,w,2,STONE)
        for k in range(-(w//48),w//48+1):
            x = w//2+k*24
            if not k and not i:
                door(d,x,h,public)
            else:
                pane(d,x,y+7,('#e57561','#f2bc68','#62978f')[(style+k+i)%3],
                     i>0 and not k and (w>90 or style%2==0))
    if floors>=7:
        panel(d,w-31,14,21,12,'#939b9d',INK)
        for y in range(17,25,3):
            panel(d,w-28,y,15,1,SLATE)
        if style%3==0:
            panel(d,w-10,0,2,24,INK)
            panel(d,w-11,0,4,3,'#ff8050')
    for x in (0,w-4):
        panel(d,x,33,4,h-33,SLATE,INK)
        panel(d,x+1,35,1,h-37,'#a1b0b3')
        for y in range(50,h,32):
            panel(d,x,y,4,2,INK)
    panel(d,0,32,w,5,SLATE,INK)
    panel(d,0,33,w,1,'#b8c6c7')
    return im


def boundary(t, left, right, y, gates, entrance=None):
    """Stone wall with timber gates and optional walk-through opening."""
    im = Image.new('RGBA',(right-left,22))
    d = ImageDraw.Draw(im)
    panel(d,0,6,im.width,16,'#afa99e',INK)
    for j in (9,14,19):
        for x in range(-5 if j%2 else 0,im.width,12):
            panel(d,x,j,11,4,'#e3d9bd')
    panel(d,0,5,im.width,4,'#fff1cf','#746b70')
    posts = [3,im.width-4]
    for cx in gates:
        x = cx-left
        posts.extend([x-15,x+15])
        if cx == entrance:
            panel(d,x-12,0,25,22,(0,0,0,0))
        else:
            panel(d,x-12,4,25,18,INK)
            for u in range(x-11,x+12,4):
                panel(d,u,5,3,16,'#a46743')
                panel(d,u,5,1,16,'#d4955b')
            for j in (7,17):
                panel(d,x-11,j,23,2,'#613e35')
            panel(d,x-2,11,5,4,'#f1c472',INK)
    for x in posts:
        panel(d,x-3,2,7,20,STONE,'#736871')
        panel(d,x-4,1,9,5,'#fbf0d8','#736871')
    t.build(im,(left+right)//2,y,depth=12,solid=False)
    for a,b in ([(left,entrance-13),(entrance+13,right)] if entrance else [(left,right)]):
        t.solid(a,y-10,b-a,10)


def row(t, start, count, style, flats=False):
    stride, width, base, fence = (126,126,884,916) if flats else (80,80,414,448)
    centres = [start+i*stride for i in range(count)]
    left, right = start-stride//2, centres[-1]+stride//2
    t.lawn(left,718 if flats else 268,right,fence)
    if not flats:
        for i in range(count):
            t.tree('palm' if start>3300 else ('pear','round_dark')[i%2],centres[i],303,behind=True)
    for i,cx in enumerate(centres):
        active = flats and i==1
        floors = 11 if flats else 7+(style+i//2)%2
        im = residence(width,floors,style+i//2,active)
        highrise(t,im,cx,base,76 if flats else 58)
        t.ground.paste((204,193,168,255),(cx-12,base,cx+13,fence))
        for y in range(base+4,fence,8):
            t.ground.paste((161,152,144,255),(cx-12,y,cx+13,y+1))
        for u in (cx-29,cx+28):
            t.set('bush',u,base+21,depth=9)
        if i%3==0:
            t.build(piece("bikes",0,0,40,32),cx+25,base+17,depth=9)
        else:
            t.set(('bin_green','box_pink','box_red')[i%3],cx-26,base+12,depth=8)
    boundary(t,left,right,fence,centres,578 if flats else None)
    for x in (left,right-4):
        t.solid(x,base-12,4,fence-base+12)
        for y in range(base+4,fence-5,8):
            t.ground.paste((235,222,192,255),(x,y-7,x+4,y))


def hotel(t):
    """The pool and dining room share a continuous colonnade and cornice."""
    im = Image.new('RGBA',(440,226))
    d = ImageDraw.Draw(im)
    for left,right,top in [(0,440,98),(136,304,34)]:
        w = right-left
        panel(d,left,top-24,w,25,'#67838b',INK)
        panel(d,left+4,top-21,w-8,17,'#92acac','#486773')
        panel(d,left,top,w,226-top,'#cfab80',INK)
        for y in range(top,225,32):
            panel(d,left+2,y,w-4,29,'#f9ddb1')
            panel(d,left,y,w,4,SLATE,INK)
            panel(d,left,y,w,1,'#fff3d1')
            for x in range(left+18,right-10,26):
                if y>=162 and abs(x-220)<46:
                    continue
                pane(d,x,y+8,'#bd5651',y in (98,162))
        for x in (left+2,right-11):
            panel(d,x,top,9,226-top,'#ae886b',INK)
            panel(d,x+1,top,5,225-top,'#fff0c7')
            for y in range(top,226,32):
                panel(d,x-1,y,11,4,STONE,INK)
        panel(d,left,top-3,w,6,'#456e78',INK)
        panel(d,left,top-2,w,2,'#82c4bd')
    panel(d,10,76,116,18,'#60c8de','#f9eccf')
    for k in range(16):
        x,y = 13+k*7,80+(k*7)%11
        panel(d,x,y,5,1,'#d5ffff')
    for x in (22,30):
        panel(d,x,72,3,13,'#eff5ea',SLATE)
    for x in range(316,430,26):
        panel(d,x,79,18,12,'#f5e4cb',SLATE)
        panel(d,x+3,81,12,5,'#627587')
    for x in range(312,428,24):
        for k in range(4):
            panel(d,x+k*6,193,6,9,'#bd4b43' if k%2 else '#fff0cf')
    panel(d,172,162,96,64,'#417580',INK)
    for x in (174,186,246,258):
        panel(d,x,166,7,60,STONE,INK)
        panel(d,x+1,167,2,58,'#fff6d9')
    panel(d,194,192,52,34,'#223649')
    door(d,220,226,True)
    panel(d,165,186,110,10,'#a33842',INK)
    panel(d,166,193,108,2,'#ffce75')
    d.polygon([(173,9),(220,0),(267,9)],'#47787b',INK)
    tall=Image.new("RGBA",(452,354))
    for x,w,dy in ((0,136,32),(136,168,0),(304,136,32)):
        section=im.crop((x,0,x+w,226))
        tall.paste(section.crop((0,0,w,130)),(x+6,dy))
        for y in range(130+dy,258,32):
            tall.paste(section.crop((0,98 if y%64==2 else 130,w,130 if y%64==2 else 162)),(x+6,y))
        tall.paste(section.crop((0,130,w,226)),(x+6,258))
    d=ImageDraw.Draw(tall)
    for x in (0,440):
        panel(d,x,110,12,244,'#b89573',INK)
        panel(d,x+2,111,5,242,STONE)
        for v in range(130,354,32):
            panel(d,x,v,12,4,SLATE,INK)
    for x in (168,259):
        panel(d,x,6,24,13,STONE,INK)
        for v in (9,12,15):
            panel(d,x+4,v,16,1,SLATE)
    highrise(t,tall,1184,890,98)
    t.sign("SILVER QUAY",1184,842,over=False)


def booth(t,cx,base=840):
    im = Image.new('RGBA',(58,57))
    d = ImageDraw.Draw(im)
    panel(d,4,13,50,44,'#516084',INK)
    panel(d,7,19,44,22,'#add6de',INK)
    for x in (8,28,48):
        panel(d,x,19,3,22,SLATE)
    panel(d,2,39,54,5,'#eac587',INK)
    for i in range(7):
        panel(d,1+8*i,8,8,10,'#c0495e' if i%2 else STONE)
    panel(d,0,5,58,4,SLATE,INK)
    t.build(im,cx,base,depth=28,glow=windows(im,t.rng))
    t.set("banner_moon",cx-38,base+1,depth=8)
    for x in (cx-21,cx+21):
        for y in (base+10,base+28,base+46):
            panel(ImageDraw.Draw(t.ground),x-1,y-9,3,18,'#963947')
            t.set("cone",x,y,depth=7)


def bandstand(t):
    im = Image.new('RGBA',(124,94))
    d = ImageDraw.Draw(im)
    panel(d,8,69,108,25,'#ae815b',INK)
    for y in range(71,94,5):
        panel(d,9,y,106,2,'#dfb988')
    for x in (12,29,91,108):
        panel(d,x,33,5,46,STONE,INK)
    for start in (9,79):
        for x in range(start,start+34,6):
            panel(d,x,64,4,17,'#fbebcb',SLATE)
        panel(d,start-2,62,39,4,STONE,INK)
    for k,c in enumerate(('#355265','#488282','#69ada0','#47767b')):
        d.polygon([(61,2),(k*16,39),(123-k*16,39)],c,INK)
    panel(d,0,37,124,6,'#467272',INK)
    panel(d,59,0,6,7,'#ffce6d',INK)
    t.build(im,2166,1326,depth=40)


def civic(t, cx, base, museum=False):
    """Twin limestone public buildings with copper roofs and recessed porticos."""
    # Offset porticoes leave the existing thresholds on their original axes.
    w,h=208,308
    left=2370 if museum else 2164
    x=cx-left
    im = Image.new('RGBA',(w,h))
    d = ImageDraw.Draw(im)
    panel(d,3,19,w-6,h-19,'#d7bf99',INK)
    for y in range(48,h,6):
        panel(d,4,y,w-8,1,'#bda887')
        for u in range(8+y%12,w-5,16):
            panel(d,u,y,1,6,'#c4a987')
    for y in range(19,48):
        margin = 4+(48-y)//2
        panel(d,margin,y,w-2*margin,1,('#40606a','#50777a','#649696','#50777a')[y%4])
    for u in (5,w-14):
        panel(d,u,45,9,h-45,STONE,INK)
        for j in range(48,h,7):
            panel(d,u,j,9,2,'#fff1cd')
    for j in range(50,h-12,42):
        for u in range(26,w-15,26):
            if j>h-96 and abs(u-x)<50:
                continue
            pane(d,u,j+8,'#674858' if museum else '#a66755')
            d.arc((u-10,j+2,u+10,j+15),180,360,SLATE,2)
            panel(d,u-9,j+31,18,3,STONE,INK)
        panel(d,2,j,w-4,4,STONE,SLATE)
    if museum:
        d.pieslice((x-32,2,x+32,56),180,360,'#54898a',INK)
        for r in (10,20,28):
            d.arc((x-r,3,x+r,56),180,360,'#b2d1b7',2)
        panel(d,x-33,28,66,4,STONE,SLATE)
    else:
        panel(d,x-19,15,38,34,STONE,INK)
        d.polygon([(x-24,17),(x,0),(x+24,17)],'#38545f',INK)
        d.ellipse((x-12,20,x+12,44),'#fff0ca',INK,2)
        d.line((x,23,x,32,x+6,35),INK,2)
    panel(d,x-35,h-55,70,51,'#7c6c66',INK)
    for u in (x-34,x-20,x+12,x+26):
        panel(d,u,h-50,9,46,'#bfaa91',INK)
        panel(d,u+1,h-49,4,44,'#fff1cb')
        for j in (h-52,h-10):
            panel(d,u-2,j,13,6,STONE,SLATE)
    for r,c in ((39,INK),(36,'#f1dab0'),(29,'#bd9568')):
        d.polygon([(x-r,h-55),(x,h-55-r//2),(x+r,h-55)],c)
    panel(d,x-40,h-56,80,7,STONE,INK)
    door(d,x,h-5,not museum)
    for j in range(3):
        panel(d,x-24-j*2,h-6+2*j,48+j*4,2,'#9c8d83')
        panel(d,x-24-j*2,h-6+2*j,48+j*4,1,'#f6e4bc')
    highrise(t,im,left+w//2,base,72)
    t.sign("CARD MUSEUM" if museum else "TOWN HALL",cx,base-53,over=False)


def market(t, cx, base, name, colour, public=False):
    w = 148
    im = Image.new('RGBA',(w,102))
    d = ImageDraw.Draw(im)
    panel(d,1,6,w-2,96,'#e1bf8e',INK)
    panel(d,2,8,w-4,30,SLATE,INK)
    for y in range(9,36,5):
        panel(d,4,y,w-8,4,'#68798a')
        panel(d,4,y,w-8,1,'#96a7b1')
    for u in (15,39,109,133):
        pane(d,u,43,'#9c5f54')
    for u in (7,92):
        panel(d,u,74,49,26,colour,INK)
        for j in range(3):
            panel(d,u+2+j*15,75,14,17,'#a6cbd9',SLATE)
            d.line((u+4+j*15,86,u+10+j*15,80),'#e6f7f5',2)
        panel(d,u,91,49,3,STONE,SLATE)
    door(d,74,102,public)
    for j in range(18):
        u=2+j*8
        c=colour if j%2 else '#fff1ce'
        panel(d,u,63,8,10,c)
        d.pieslice((u,69,u+7,76),0,180,c,INK)
    panel(d,0,60,148,4,colour,INK)
    panel(d,0,34,148,5,colour,INK)
    panel(d,0,35,148,1,'#fff0b8')
    highrise(t,upper(im,6 if name in ("FOOD HALL","GIFTS") else 5,colour),cx,base,56)
    t.sign(name,cx,base-55,tuple(bytes.fromhex(colour[1:]))+(255,),over=False)


def shade_tower(im):
    w,h=im.size
    veil=Image.new('RGBA',im.size)
    d=ImageDraw.Draw(veil)
    for y in range(h//2,h):
        d.line((0,y,w,y),(29,32,62,12*(1+(y-h//2)//80)))
    veil.putalpha(ImageChops.multiply(veil.getchannel('A'),im.getchannel('A')))
    return Image.alpha_composite(im,veil)


def highrise(t,im,cx,base,depth):
    x=cx+im.width//2
    shadow=Image.new('RGBA',(44,im.height//3))
    ImageDraw.Draw(shadow).polygon([(0,0),(41,0),(41,shadow.height-40),(0,shadow.height-1)],(40,38,60,55))
    t.ground.alpha_composite(shadow,(x,base-shadow.height))
    im=shade_tower(im)
    t.build(im,cx,base,depth=depth,glow=windows(im,t.rng,.52,.06))


def upper(im,n,colour):
    w,h=im.size
    out=Image.new('RGBA',(w,h+32*n))
    out.paste(im.crop((0,0,w,37)))
    out.paste(im.crop((0,37,w,h)),(0,37+32*n))
    d=ImageDraw.Draw(out)
    for u in (14,98):
        panel(d,u,6,26,17,'#93a1a0',INK)
        for v in range(9,21,3):
            panel(d,u+3,v,20,1,SLATE)
    for k in range(n):
        y=37+32*k
        panel(d,1,y,w-2,32,'#e0b482',INK)
        panel(d,3,y+1,w-6,27,'#e0b796' if n==6 else '#d5d2bb')
        for x in range(19,w-9,27):
            pane(d,x,y+4,colour,k%3==1 and x in (46,100))
        panel(d,1,y+28,w-2,4,colour,INK)
    return out


def crown(im,name):
    """Add independent wings behind the original ground floor and entrance."""
    w,h={
        'station':(324,248),'arena':(384,282),'theatre':(176,248),
        'club':(160,227),'restaurant':(160,239),'harbour_office':(152,204),
        'warehouse':(160,150)
    }[name]
    out=Image.new('RGBA',(w,h))
    d=ImageDraw.Draw(out)
    hall=name in ('station','arena')
    colour={'club':'#604174','restaurant':'#9e534a','theatre':'#36716d',
            'arena':'#375585','station':'#657580'}.get(name,'#53748b')
    start=78 if hall else 28
    panel(d,2,start,w-4,h-start-6,colour,INK)
    if hall:
        for y in range(8,start+1):
            margin=int((1-((1-((start-y)/70)**2)**.5))*(w/2-3))+2
            panel(d,margin,y,w-2*margin,1,'#93c9d6' if y%8 else '#52748a')
            for x in range(margin,w-margin,24):
                panel(d,x,y,4,1,'#e4e2cf')
                panel(d,x+4,y,2,1,SLATE)
        panel(d,2,start-3,w-4,8,colour,INK)
    else:
        panel(d,2,14,w-4,20,SLATE,INK)
        panel(d,6,16,w-12,12,'#869aaa')
        for u in range(14,w-28,45):
            panel(d,u,8,22,14,STONE,INK)
            for v in range(12,20,3):
                panel(d,u+3,v,16,1,SLATE)
    for y in range(start+6,h-35,32):
        panel(d,3,y,w-6,3,STONE,INK)
        for x in range(12,w-18,24):
            if hall or name=='warehouse':
                panel(d,x,y+6,18,22,'#aaceda',INK)
                panel(d,x+7,y+6,3,22,SLATE)
                panel(d,x,y+14,18,2,SLATE)
            else:
                pane(d,x+7,y+7,colour)
    for x in (3,w-10):
        panel(d,x,start,7,h-start-5,STONE,INK)
    out.alpha_composite(im,((w-im.width)//2,h-im.height))
    return out


def offices(t,cx,base,accent):
    im=Image.new('RGBA',(132,416))
    d=ImageDraw.Draw(im)
    panel(d,2,16,128,400,accent,INK)
    panel(d,5,18,122,15,'#a8aca5',INK)
    for x in (14,41,78):
        panel(d,x,10,22,15,'#bed1c8',INK)
        for y in range(13,23,3):
            panel(d,x+4,y,14,1,SLATE)
    panel(d,115,1,2,25,INK)
    panel(d,114,0,4,4,'#ff5442')
    for y in range(34,416,32):
        panel(d,2,y,128,4,STONE,SLATE)
        for x in range(10,125,19):
            panel(d,x,y+6,17,22,'#53758b',INK)
            panel(d,x+1,y+8,15,16,'#a6ccdc')
            d.line((x+2,y+18,x+11,y+9),'#e3f0ef',2)
            panel(d,x,y+12,17,2,SLATE)
    for x in (4,63,123):
        panel(d,x,32,5,383,accent,INK)
    for x in (24,90):
        panel(d,x,405,19,10,SLATE,INK)
    highrise(t,im,cx,base,66)


def gantry(im):
    w,h=im.size
    out=Image.new('RGBA',(w,h+64))
    out.paste(im.crop((0,0,w,h-27)))
    d=ImageDraw.Draw(out)
    for y in range(h-27,h+37,16):
        panel(d,62,y,74,16,'#a99d8b',INK)
        for x in (62,123):
            panel(d,x,y,13,16,'#b36045',INK)
            panel(d,x+2,y,3,16,'#d99063')
        d.line((77,y+1,121,y+14),'#814539',3)
        d.line((121,y+1,77,y+14),'#da855c',3)
    out.alpha_composite(im.crop((0,h-27,w,h)),(0,h+37))
    return out
