"""What makes the old town of Goldridge lived in: painted houses, shop fronts, gardens, washing, stalls, falling water."""
from random import Random
import numpy as np
from PIL import Image, ImageDraw
from town_kit import flower, prop, windows
from room_kit import sign
import goldridge_art as a

# Wall, its seams and its light: the planks of the timber houses in other paints.
PAINTS = {'honey':('#bf8350','#865045','#e8ad64'),'cream':('#ecdcb6','#dcc79c','#f6ead0'),
          'rust':('#a4503f','#7a3535','#c8745a'),'slate':('#7389a0','#566a80','#97afc4'),
          'sage':('#93a67c','#6f8362','#b0c398'),'mint':('#7fb8a8','#58907f','#a6d8c6'),
          'rose':('#c98f86','#a06a68','#e2b3a6')}
AWNINGS = (('#c5483c',a.CREAM),('#3f7f86',a.CREAM),('#d9973a','#fff3cf'),('#5d7d4c',a.CREAM),('#7a5a8c',a.CREAM))
CLOTHES = ('#d8584c','#f4efe0','#5c8fc0','#e9b84c','#7ab07a','#b77fb4','#f4efe0','#4c5f86')


def rgba(c):
    return tuple(int(c[i:i+2],16) for i in (1,3,5))+(255,)


def tiled(d,rows,colours):
    """Roof tiles between a left and a right edge that change from row to row."""
    dark,mid,high=colours
    for k,(y,l,r) in enumerate(rows):
        d.rectangle((l,y,r,y+3),mid)
        d.line((l,y,r,y),high)
        for u in range(l+3+k%2*4,r,8):
            d.line((u,y+1,u,y+3),dark)


def pitched(d,colours):
    """A roof along the street with two little windows in it."""
    d.rectangle((66,1,75,16),'#98503d',a.INK); a.joist(d,64,0,14,4)
    d.polygon([(10,8),(78,8),(88,41),(0,41)],colours[0],a.INK)
    tiled(d,[(y,10-(y-8)*10//33+1,78+(y-8)*10//33-1) for y in range(9,40,4)],colours)
    a.joist(d,8,5,73,5)
    for x in (24,64):
        d.rectangle((x-9,20,x+9,38),a.PINE,a.INK)
        a.sash(d,x-5,23,11,13)
        d.polygon([(x-13,21),(x,11),(x+13,21)],colours[1],a.INK)
        d.line((x-11,20,x,12,x+11,20),colours[2])
    a.joist(d,0,39,88,5)


def false_front(d,colours,wall):
    """The boards of the front go up past the roof, in steps, under a heavy cornice."""
    d.polygon([(7,42),(7,22),(22,22),(22,9),(66,9),(66,22),(81,22),(81,42)],wall[0],a.INK)
    for y in range(12,42,5):
        l,r=(23,65) if y<22 else (8,80)
        d.line((l,y,r,y),wall[1]); d.line((l,y+1,r,y+1),wall[2])
    a.sash(d,37,18,13,16)
    for l,w,y in ((18,52,5),(3,21,18),(64,21,18)):
        a.joist(d,l,y,w,6)
        for u in range(l+3,l+w-3,6):
            d.rectangle((u,y+6,u+2,y+8),colours[1],a.INK)
    a.joist(d,3,39,82,5)


def half_hip(d,colours):
    """A steep roof with its point cut off."""
    d.rectangle((13,6,22,30),'#98503d',a.INK); a.joist(d,11,4,14,5)
    d.polygon([(0,40),(26,7),(62,7),(88,40)],colours[0],a.INK)
    tiled(d,[(y,27-(y-8)*26//32,61+(y-8)*26//32) for y in range(9,39,4)],colours)
    d.line((0,40,26,7,62,7,88,40),a.EDGE,2)
    d.rectangle((33,16,55,38),a.PINE,a.INK)
    a.sash(d,37,20,15,15)
    a.joist(d,30,13,29,5)
    a.joist(d,0,39,88,5)


def workshop_door(im):
    """Two leaves wide enough for a cart, and a lamp over them."""
    d=ImageDraw.Draw(im)
    h=im.height
    d.rectangle((10,h-34,78,h-11),a.PINE,a.INK)
    for x in (24,45):
        d.rectangle((x,h-32,x+19,h-3),'#5b7a6c',a.INK)
        for u in range(x+4,x+19,4):
            d.line((u,h-31,u,h-4),'#46604f')
        d.line((x+2,h-5,x+17,h-30),a.EDGE,2)
        d.rectangle((x+1,h-31,x+18,h-29),a.EDGE)
    for x in (12,68):
        a.sash(d,x,h-29,8,14)
    d.rectangle((20,h-2,68,h-1),'#bca687',a.INK)
    return im


ROOF_COLOURS=(('#24485b',a.COPPER,a.MINT),('#783c3b','#b95139','#ed9560'),('#394158','#576283','#9da7b4'))


def painted(style,floors,paint,roof='g'):
    """A timber house in one of the paints. Roofs: g gable, p pitched, f false front, h half hip."""
    im=a.tenement(style,floors)
    if roof!='g':
        im.paste((0,0,0,0),(0,0,89,42))
        d=ImageDraw.Draw(im)
        colours=ROOF_COLOURS[style%3]
        if roof=='f': false_front(d,colours,PAINTS['honey'])
        else: (pitched if roof=='p' else half_hip)(d,colours)
    px=np.array(im)
    was=[(px==rgba(c)).all(axis=2) for c in PAINTS['honey']]
    for there,c in zip(was,PAINTS[paint]):
        px[there]=rgba(c)
    return Image.fromarray(px)


def flower_boxes(im,floors,seed):
    """Something red and yellow on every balcony."""
    d=ImageDraw.Draw(im)
    r=Random(seed)
    for k in range(floors-1):
        y=im.height-49-32*k
        for x in (6,62):
            for u in range(x,x+22,4):
                d.rectangle((u,y,u+3,y+2),'#4d7d46')
                d.point((u+r.randrange(3),y),r.choice(('#e9554d','#f4c542','#f6f1e4','#d77fc0')))
                d.point((u+1,y-1),'#64944d')


def shop_front(im,colours,goods):
    """The ground floor becomes a shop: two wide windows full of something under a striped awning."""
    d=ImageDraw.Draw(im)
    h=im.height
    r=Random(goods)
    for x0,x1 in ((9,32),(56,79)):
        d.rectangle((x0,h-29,x1,h-11),a.PINE,a.INK)
        d.rectangle((x0+2,h-27,x1-2,h-13),'#cfe4e6')
        d.rectangle((x0+2,h-17,x1-2,h-13),'#8a5540')
        for u in range(x0+3,x1-4,5):
            c=r.choice(CLOTHES)
            v=h-r.randrange(20,25)
            d.rectangle((u,v,u+3,h-17),c,a.INK)
    for j in range(11):
        c=colours[j%2]
        d.rectangle((1+j*8,h-42,min(87,8+j*8),h-32),c)
        d.pieslice((1+j*8,h-36,min(87,8+j*8),h-28),0,180,c,a.INK)
    d.rectangle((0,h-44,88,h-41),a.PINE,a.INK)
    d.line((1,h-43,87,h-43),a.EDGE)
    return im


def hanging_sign(d,x,y,icon):
    """A painted board on an iron arm."""
    d.line((x,y,x+16,y),a.INK,2)
    d.rectangle((x+4,y+2,x+19,y+16),a.CREAM,a.INK)
    ink={'fish':'#4c86b0','bread':'#c58a3c','boot':'#7a4a34','cup':'#a8483c','key':'#d9a13a','leaf':'#5d8d4c'}[icon]
    if icon=='fish':
        d.ellipse((x+6,y+6,x+14,y+12),ink); d.polygon([(x+13,y+9),(x+17,y+5),(x+17,y+13)],ink)
    elif icon=='bread':
        d.rounded_rectangle((x+6,y+6,x+17,y+12),3,ink); d.line((x+9,y+7,x+9,y+11),a.CREAM); d.line((x+13,y+7,x+13,y+11),a.CREAM)
    elif icon=='boot':
        d.rectangle((x+7,y+4,x+11,y+13),ink); d.rectangle((x+7,y+10,x+16,y+14),ink)
    elif icon=='cup':
        d.rectangle((x+7,y+6,x+13,y+13),ink); d.arc((x+11,y+7,x+17,y+12),270,90,ink)
    elif icon=='key':
        d.ellipse((x+6,y+6,x+11,y+11),None,ink); d.line((x+11,y+9,x+17,y+9),ink); d.line((x+15,y+9,x+15,y+12),ink)
    else:
        d.ellipse((x+7,y+5,x+16,y+13),ink); d.line((x+8,y+13,x+14,y+7),a.CREAM)


def washing(w,seed):
    r=Random(seed)
    im,d=a.canvas(w,46)
    for x in (0,w-6):
        a.joist(d,x,2,6,42)
    d.line((5,8,w//2,12,w-5,8),a.INK)
    x=11
    while x<w-20:
        c=r.choice(CLOTHES)
        k=r.randrange(8,15)
        v=9+round(3*(1-abs(x+k/2-w/2)/(w/2)))
        if r.random()<.45:
            d.rectangle((x,v,x+k,v+r.randrange(12,19)),c,a.INK)
        else:
            d.polygon([(x-2,v+1),(x+3,v),(x+k-3,v),(x+k+2,v+1),(x+k+1,v+6),(x+k-2,v+5),(x+k-2,v+16),(x+2,v+16),(x+2,v+5),(x-1,v+6)],c,a.INK)
        x+=k+r.randrange(5,9)
    return im


def barrel():
    im,d=a.canvas(18,22)
    d.ellipse((2,17,17,21),(48,32,58,75))
    d.rounded_rectangle((1,2,15,20),4,'#a4683c',a.INK)
    d.line((5,4,5,18),'#c98e54',2)
    for y in (6,15):
        d.line((1,y,15,y),'#55526a',2)
    d.ellipse((2,0,14,6),'#c98e54',a.INK)
    return im


def log_pile():
    im,d=a.canvas(58,32)
    for row,(n,y) in enumerate(((5,20),(4,11),(3,2))):
        for k in range(n):
            x=2+k*11+row*5
            d.ellipse((x,y,x+10,y+10),'#e0b071',a.INK)
            d.ellipse((x+3,y+3,x+7,y+7),None,'#a4683c')
    return im


def bed(w,h,seed):
    """A garden bed: dark soil in a stone edge, thick with flowers."""
    r=Random(seed)
    im,d=a.canvas(w,h)
    d.rounded_rectangle((0,0,w-1,h-1),4,'#8d8290',a.INK)
    d.line((3,1,w-4,1),'#cbbfae')
    d.rounded_rectangle((3,3,w-4,h-5),3,'#5d4540',a.INK)
    for y in range(6,h-8,6):
        for x in range(6+y%4,w-9,7):
            d.ellipse((x-2,y-1,x+3,y+4),r.choice(('#4d7d46','#64944d','#3f6d48')))
            if r.random()<.7:
                c=r.choice(('#e9554d','#f4c542','#f6f1e4','#d77fc0','#f08b3c'))
                d.rectangle((x-1,y-1,x+1,y+1),c); d.point((x,y),'#fff3cf')
    return im


# -- putting it all down ------------------------------------------------------------------------------

ICONS=('bread','boot','cup','key','leaf','fish')


def house(t,x,base,what):
    """'cream3' a painted house of so many floors, with a letter behind it for the roof; '+' a shop below, '=' a workshop."""
    shop,works=what[-1]=='+',what[-1]=='='
    name=what.rstrip('+=')
    roof=name[-1] if name[-1].isalpha() else 'gphf'[(x//9)%4]
    name=name.rstrip('gphf')
    floors=int(name[-1])
    im=painted((x//7)%3,floors,name[:-1],roof)
    if shop:
        shop_front(im,AWNINGS[(x//11)%5],x)
    elif works:
        workshop_door(im)
    if x%3==0:
        flower_boxes(im,floors,x)
    t.build(im,x,base,depth=64,glow=windows(im,t.rng,.6,.05))
    t.ground.alpha_composite(a.steps(30,10),(x-15,base))
    if shop:
        hanging_sign(ImageDraw.Draw(t.over),x+24,base-62,ICONS[(x//13)%6])
    elif x%2:
        t.build(a.yucca(x),x+31,base+8,depth=6)


def garden(t,x0,x1,f,seed):
    """Grass in a low stone edge, a tree or two and beds of flowers."""
    r=Random(seed)
    top=f-58
    t.lawn(x0,top,x1,f-14)
    t.solid(x0+2,top+8,x1-x0-4,f-22-top)
    for k in range((x1-x0)//13):
        t.flat(flower(r.randrange(13)),r.randrange(x0+12,x1-12),r.randrange(top+12,f-24))
    n=max(1,(x1-x0)//110)
    for k in range(n):
        x=x0+(x1-x0)*(2*k+1)//(2*n)
        if (seed+k)%3==0:
            t.build(a.pine(seed+k),x,f-22,solid=False)
        else:
            t.tree(('small','round','oak','pink_small','birch')[(seed+k)%5],x,f-20,solid=False)


def beds(t,x0,x1,f,seed):
    for k,x in enumerate(range(x0,x1-40,62)):
        t.build(bed(52,32,seed+k),x+26,f-20,depth=26)


def allotment(t,x0,x1,f,seed):
    """Rows of vegetables, a barrel of rain and somebody's washing."""
    t.nine_dirt(x0//16*16,(f-60)//16*16,x1//16*16,(f-60)//16*16+48)
    for x in range(x0+34,x1-22,58):
        t.build(prop('seedlings'),x,f-34,depth=14,solid=False)
        t.build(prop('planter'),x,f-15,depth=14,solid=False)
    t.solid(x0+4,f-54,x1-x0-8,38)
    t.build(barrel(),x1-8,f-20,depth=10)


def drying(t,x0,x1,f,seed):
    t.build(washing(x1-x0,seed),(x0+x1)//2,f-24,depth=8)


def market(t,x0,x1,f,seed):
    """Stalls with their backs to the drop."""
    for k,x in enumerate(range(x0+46,x1-30,104)):
        t.set(('stall_red','stall_blue','stall_pink')[(seed+k)%3],x,f-18,depth=22)
        t.set(('flowers','crates_brown','crate')[(seed+k)%3],x+50,f-20,depth=10)


def yard(t,x0,x1,f,seed):
    """A mason's corner: logs, barrels, crates and a cart."""
    x=x0+30
    for k,im in enumerate((log_pile(),barrel(),prop('crates_brown'),a.ore_cart(True),barrel(),prop('crate'))):
        if x+im.width//2>x1: break
        t.build(im,x,f-20,depth=12)
        x+=im.width//2+26


def cafe(t,x0,x1,f,seed):
    """Tables under umbrellas."""
    for k,x in enumerate(range(x0+30,x1-20,66)):
        t.set('table_yellow',x,f-20,depth=14)
        t.over.alpha_composite(prop('umbrella_red' if k%2 else 'umbrella'),(x-16,f-68))


def spout(t,x,f,seed):
    t.set('well' if seed%2 else 'fountain_small',x,f-14,depth=30)


def waterfall(t,x0,x1,top,foot):
    """Mountain water coming down a cleft, into a stone basin at the foot."""
    d=ImageDraw.Draw(t.ground)
    r=Random(x0)
    d.rectangle((x0-6,top,x1+6,foot),'#3b3548')
    d.rectangle((x0,top,x1,foot),'#5a9cc4')
    for _ in range((x1-x0)*(foot-top)//150):
        x=r.randrange(x0,x1-1)
        y=r.randrange(top,foot-8)
        d.line((x,y,x,min(foot,y+r.randrange(8,30))),r.choice(('#86c3de','#a9dbea','#dff4f6','#4584ae')),r.choice((1,1,2)))
    for side in (x0-6,x1):
        for y in range(top,foot,18):
            d.polygon([(side-4,y),(side+6,y+3),(side+8,y+13),(side-3,y+17)],'#82615d',a.INK)
            d.line((side-2,y+2,side+4,y+4),'#c79673')


def basin(t,x0,x1,y0,y1):
    im,d=a.canvas(x1-x0,y1-y0)
    w,h=im.size
    d.rounded_rectangle((0,0,w-1,h-1),8,'#8d8290',a.INK)
    d.rounded_rectangle((2,1,w-3,h-7),7,'#cbbfae')
    d.rounded_rectangle((6,4,w-7,h-11),6,'#4584ae',a.INK)
    r=Random(w)
    for _ in range(w//4):
        x,y=r.randrange(9,w-18),r.randrange(6,h-14)
        d.line((x,y,x+r.randrange(4,9),y),'#a9dbea')
    for x in range(10,w-14,9):
        d.ellipse((x,2,x+10,9),'#dff4f6')
    t.ground.alpha_composite(im,(x0,y0))
    t.solid(x0,y0,w,h-4)


def calm(im,by=.42,to=(122,96,94)):
    """Less glare in the rock, so that the houses stand out against it."""
    px=np.array(im).astype(float)
    px[:,:,:3]=px[:,:,:3]*(1-by)+np.array(to)*by
    return Image.fromarray(px.astype('uint8'))


def shade_rock(t,l,r,top,foot):
    """Light on the shoulder of the rock, dark at its foot, and scrub where the dirt gathers."""
    h=foot-top
    a_=np.zeros((h,r-l,4),'uint8')
    down=np.linspace(0,1,h)[:,None]
    a_[:,:,0:3]=(38,28,52)
    a_[:,:,3]=(np.clip(down*1.5-.55,0,1)*105+np.clip(.16-down,0,1)*560).astype('uint8')
    t.ground.alpha_composite(Image.fromarray(a_),(l,top))
    rng=Random(l+top)
    for x in range(l+14,r-14,23):
        if rng.random()<.55:
            t.flat(prop(rng.choice(('bush','bush','rock_grey','rock'))),x+rng.randrange(-6,7),foot-rng.randrange(2,9))
        if rng.random()<.22:
            t.flat(prop('bush'),x,rng.randrange(top+34,foot-30))


def front(t,f,plan):
    kinds=dict(garden=garden,beds=beds,plot=allotment,wash=drying,market=market,yard=yard,cafe=cafe)
    for k,(kind,x0,x1) in enumerate(plan):
        kinds[kind](t,x0,x1,f,k*7+x0//50)


def rounded_off(points,times=3):
    """The corners of an outline, worn down."""
    for _ in range(times):
        out=[]
        for (x0,y0),(x1,y1) in zip(points,points[1:]+points[:1]):
            out+=[(x0*.75+x1*.25,y0*.75+y1*.25),(x0*.25+x1*.75,y0*.25+y1*.75)]
        points=out
    return points


def clouds_below(w,h,seed):
    """The tops of the clouds, seen from above: soft heaps, lit from the top left, in a handful of colours."""
    rng=np.random.default_rng(seed)
    total=np.zeros((h//2,w//2))
    for cell,weight in ((150,1.),(75,.55),(36,.3),(17,.16)):
        grid=Image.fromarray((rng.random((h//2//cell+3,w//2//cell+3))*255).astype('uint8'))
        big=grid.resize((grid.width*cell,grid.height*cell),Image.BICUBIC).crop((0,0,w//2,h//2))
        total+=np.asarray(big)/255*weight
    total=(total-total.min())/(total.max()-total.min())
    light=total-np.roll(total,(5,5),(0,1))
    light[:5]=light[5]; light[:,:5]=light[:,5:6]
    tone=np.clip(total*.85+light*1.5+.24,0,.999)
    ramp=[rgba(c) for c in ('#8fb0d6','#a5c2e2','#bcd3ec','#d2e2f3','#e4eef9','#f1f6fc','#fbfdff')]
    px=np.array(ramp,'uint8')[(tone*len(ramp)).astype(int)]
    return Image.fromarray(px).resize((w,h),Image.NEAREST)


def snow(t,x,y,seed):
    """What's left of the winter."""
    r=Random(seed)
    im,d=a.canvas(220,110)
    spots=[(110+r.randrange(-62,63),52+r.randrange(-22,23),r.randrange(14,36)) for _ in range(12)]
    for dy,c in ((4,'#8aa0b8'),(2,'#c9d8ea'),(0,'#f5f9ff')):
        for u,v,w in spots:
            d.ellipse((u-w,v-w//2+dy,u+w,v+w//2+dy),c)
    t.flat(im,x,y)


def meadow(t,inside,seed,count,trees=()):
    """Flowers, stones and bushes wherever `inside(x, y)` says there is open grass."""
    r=Random(seed)
    laid=0
    while laid<count:
        x,y=r.randrange(24,t.w-24),r.randrange(24,t.h-24)
        if not inside(x,y): continue
        laid+=1
        k=r.random()
        if k<.72:
            i=r.randrange(13)
            for _ in range(r.randrange(1,5)):
                u,v=x+r.randrange(-22,23),y+r.randrange(-14,15)
                if inside(u,v): t.flat(flower(i),u,v)
        elif k<.86:
            t.flat(prop('bush'),x,y)
        else:
            t.flat(prop(r.choice(('rock','rock_grey'))),x,y)
