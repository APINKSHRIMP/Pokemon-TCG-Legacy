"""Small environmental details. Fixed local seeds keep other map art stable."""
from random import Random
from PIL import ImageDraw


def tide_marks(t):
    d=ImageDraw.Draw(t.ground)
    rng=Random(908)
    w=t.where
    bare=w['land'] & ~w['jungle'] & ~w['terrace'] & ~w['way'] & ~t.busy
    # Wind scoops leave the ridges bright on one side and damp on the other.
    for _ in range(850):
        x,y=rng.randrange(300,1730),rng.randrange(325,1140)
        if not bare[y-10:y+10,x-18:x+18].all():
            continue
        for j in range(rng.randrange(2,6)):
            u,v=x+rng.randrange(-11,9),y+rng.randrange(-6,6)
            length=rng.randrange(3,9)
            d.line((u,v,u+length,v-1),'#ddb874')
            d.line((u+1,v+1,u+length,v),'#ffeda2')
    # Two sets of sandals, a dropped sunhat and prints to the water.
    for x,y in ((1368,1096),(1452,1048)):
        for u,v in ((x,y),(x+6,y-3)):
            d.rounded_rectangle((u,v,u+4,v+8),2,'#c96651','#764938')
            d.line((u,v+2,u+2,v+5,u+4,v+2),'#ffeabd')
        d.ellipse((x-8,y-20,x+8,y-12),'#eab866','#8b542f')
        d.ellipse((x-5,y-23,x+5,y-14),'#f9d88a','#925c37')
        d.line((x-5,y-16,x+5,y-16),'#bf4b48',2)
        for j in range(13):
            u,v=x+8+j*4+(j%2)*5,y+11+j*5-(j%2)*3
            if bare[v-2:v+5,u-2:u+4].all():
                d.ellipse((u,v,u+2,v+3),'#ce995d')
                d.point((u+2,v+5),'#ba8955')
    # A fort and a broken moat beside the last towel.
    x,y=1124,1105
    d.arc((x-29,y-12,x+29,y+14),20,327,'#bf955c',3)
    d.arc((x-31,y-14,x+31,y+16),20,327,'#ffe598')
    for dx,dy in ((-14,0),(12,-2),(-2,-6),(-9,6),(7,6)):
        u,v=x+dx,y+dy
        d.polygon([(u-7,v),(u-5,v-12),(u+4,v-12),(u+6,v)],'#daa557','#a47248')
        d.ellipse((u-5,v-14,u+4,v-10),'#ffe69d','#b98752')
        d.rectangle((u-2,v-6,u,v),'#875e48')
    d.line((x-2,y-19,x-2,y-31),'#834336')
    d.polygon([(x-1,y-31),(x+8,y-28),(x-1,y-25)],'#e25445')
    d.arc((1152,1094,1164,1106),180,360,'#714334')
    d.rectangle((1153,1100,1163,1108),'#409ca4','#364965')
    d.line((1154,1102,1162,1102),'#7ad5ca',2)


def flood_and_picnic(t,on,path):
    d=ImageDraw.Draw(t.ground)
    rng=Random(75)
    # Muddy waterline and reed fragments break up the gravel near the flood.
    for _ in range(90):
        a=rng.uniform(119,144)
        x,y=(round(k) for k in on(path,a,rng.choice((-1,1))*rng.uniform(13,24)))
        if t.where['path'][y,x] and not t.busy[y,x]:
            d.line((x,y,x+rng.randint(1,5),y-1),rng.choice(('#967959','#b9a990','#c6b794')))
    x,y=(round(k) for k in on(path,134,15))
    # The missing boot mentioned on the notice.
    d.ellipse((x-8,y-1,x+7,y+4),'#7e7362')
    d.polygon([(x-4,y-11),(x+3,y-11),(x+1,y-3),(x+6,y-2),(x+6,y+2),(x-5,y+2)],'#cca034','#504b44')
    d.ellipse((x-4,y-12,x+3,y-9),'#50453d','#f2ca56')
    d.line((x-3,y-8,x-3,y-2),'#f4cd62')
    # Crumbs and three-toed tracks leaving the picnic blanket.
    for j in range(13):
        x,y=2000-j*4,1764-j*3+4*(j%2)
        for k in (-2,0,2):
            d.line((x,y,x+k,y-2),'#8b724f')
        d.point((x+5,y-3),'#ffdc78')
    for x,y in ((2056,1793),(2066,1794)):
        d.rectangle((x,y-8,x+6,y),'#ae4b41','#654444')
        d.ellipse((x,y-9,x+6,y-6),'#693c2b','#fff2d6')
        d.arc((x+5,y-6,x+9,y-1),270,90,'#823635')
    for x,y in ((708,1098),(754,1109)):
        d.line((x-17,y+6,x+12,y-6),'#62422e',3)
        d.polygon([(x+7,y-7),(x+20,y-11),(x+22,y-6),(x+11,y-2)],'#bf8b52','#704832')
    # A handful of leaves where the woodland path is in shade.
    for j in range(33):
        a=rng.uniform(193,342)
        cx,cy=(round(k) for k in on(path,a,rng.choice((-22,19))))
        for k in range(rng.randint(3,11)):
            x,y=cx+rng.randrange(-15,16),cy+rng.randrange(-9,10)
            if t.where['path'][y,x] and not t.busy[y,x]:
                d.line((x,y,x+2,y+rng.choice((-1,1))),rng.choice(('#aa733e','#b5ad55','#887a43','#bc9259')),2)
