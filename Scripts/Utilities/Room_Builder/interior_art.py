"""Hand-drawn interior finishes in game pixels. Preserve the room kit's walkable floor."""
from random import Random
from PIL import Image, ImageDraw

def tone(rgb,n):
    return tuple(max(0,min(255,c+n)) for c in rgb)

def boards(r,base,w,h,stagger=True):
    rng=Random(r.w)
    patch=Image.new("RGBA",(r.w-32,r.h-7-r.wall))
    d=ImageDraw.Draw(patch)
    for y in range(0,patch.height,h):
        for x in range(-w+(y//h%2)*(w//2 if stagger else 0),patch.width,w):
            c=tone(base,rng.randint(-6,6))
            d.rectangle((x,y,x+w-1,y+h-1),tone(c,-21))
            d.rectangle((x+1,y+1,x+w-1,y+h-1),c)
            d.line((x+1,y+1,x+w-2,y+1),tone(c,12))
            if w>h:
                for _ in range(w//6):
                    a,b=x+rng.randrange(w-5),y+rng.randrange(2,h)
                    d.line((a,b,a+4,b),tone(c,rng.choice([-6,6])))
    for i in range(7):
        d.line((0,i,patch.width,i),fill=tone(base,-27+3*i))
    r.put(patch,16,r.wall)

def panel(r,base,step,edge):
    d=ImageDraw.Draw(r.ground)
    for x in range(12,r.w-12):
        n=x%step
        d.line((x,6,x,r.wall-2),tone(base,-24 if n==0 else 13 if n==1 else 0))
    for y,c in [(6,-18),(7,14),(r.wall-6,23),(r.wall-5,-7),(r.wall-1,-30)]:
        d.line((12,y,r.w-13,y),tone(edge,c))

def pool(r,x,y,rx,ry,col=(255,205,109),strength=48):
    im=Image.new('RGBA',(2*rx+1,2*ry+1))
    d=ImageDraw.Draw(im)
    for i in range(20,0,-1):
        u,v=rx*i//20,ry*i//20
        d.ellipse((rx-u,ry-v,rx+u,ry+v),col+(int(strength*(1-i/21)**2),))
    r.put(im,x-rx,y-ry)

def silver_cards(r):
    boards(r,(104,75,63),48,8)
    panel(r,(31,55,66),12,(145,100,61))
    d=ImageDraw.Draw(r.ground)
    for x in (20,127,241,354):
        d.rectangle((x,12,x+10,34),'#e3bd72')
        d.rectangle((x+1,13,x+9,33),'#183144')
        d.ellipse((x+1,17,x+9,25),'#e45b40')
        d.rectangle((x+1,21,x+9,21),'#11172a')
        d.ellipse((x+4,20,x+6,22),'#f0ecca')
    for x in (80,192,304):
        d.rectangle((x-43,111,x+42,119),'#442d30')
        d.line((x-40,113,x+40,113),'#d79653')
        d.line((x-40,117,x+40,117),'#be8e59')
    for x in (24,329):
        for y in (123,188):
            d.rectangle((x-4,y-2,x+36,y+47),'#472e2a')
            d.rectangle((x-2,y,x+34,y+45),'#c19352')
            d.rectangle((x,y+2,x+32,y+43),'#273648')

def collectibles(r):
    for i,x in enumerate((80,192,304)):
        d=ImageDraw.Draw(r.ground)
        d.rectangle((x-41,94,x+40,105),'#242436')
        d.rectangle((x-39,95,x+38,103),'#4a787e')
        for k in range([7,5,3][i]):
            u=x-34+k*10
            d.rectangle((u,96,u+5,102),'#ffe5a0')
            d.rectangle((u+1,97,u+4,100),['#bb5440','#65528b','#43989a'][(i+k)%3])
        for u in range(x-37,x+31,18):
            d.line((u,103,u+7,95),'#a8dbd4')
        d.line((x-40,94,x+39,94),'#ebfafa')
        pool(r,x,94,49,28,strength=77)
    for x,y,c in [(199,166,'#c85a41'),(182,175,'#556fb0'),(203,175,'#559760')]:
        d.rectangle((x,y,x+4,y+6),'#ffd978')
        d.rectangle((x+1,y+1,x+3,y+3),c)
    for x in [42,342]:
        for y in [123,189]:
            d.rectangle((x-21,y-2,x+20,y),'#eac26b')
            pool(r,x,y+11,32,34,strength=80)
